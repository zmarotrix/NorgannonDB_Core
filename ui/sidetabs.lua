-- UI.SideTabs (1.36): icon tabs down a window's right edge, like the pages of the game's profession book. For a window
-- with many pages, where a row of words would not fit.
--
--   local tabs = UI.SideTabs(win, {
--     { key = "level", label = "Level", icon = 133745, tip = "The cheapest way to the next point" },
--     { key = "kits", label = "Kits", icon = "Interface\\Icons\\INV_Box_01" },
--   }, function(key) showPage(key) end, { saved = db.sideTabs })
--   tabs:Select("level", true)      tabs:SetCount("kits", 3)      tabs:Flash("kits")
--
-- Right-click a tab to move it or hide it. The order and what's hidden are kept in opts.saved = { order = {}, hidden = {} };
-- without it the tabs stay as they are given. A hidden page still opens with :Select.
--
-- An item may also have divider = true (a line above it) and a caption (a word or a number under its icon) (1.40).
--
-- The tabs wait tucked behind the window's edge, in its shadow; the one selected slides out, takes the window's own colour
-- at its height, and is lit by the accent (art: tools/brand/build_sidetabs.py).

local Core = NorgannonCore
local UI = Core.UI
local C, TEX = UI.C, UI.TEX

local W, H, ICON = 48, 44, 28
local TUCK = 6                       -- how far a waiting tab is behind the window
local SPARE = 8                      -- what the art has round the tab for its shadow
local GAP, GAP_MIN, TOP, TOP_MIN, FOOT = 3, -1, 58, 48, 12
local SLIDE = .14
local DIVIDER = 11                   -- the room a divider takes
local CAPTION_UP, RING = 5, ICON + 8
local FLASHES, FLASH_TIME = 3, .9

local function tooltip(self)
  local bar, item = self.bar, self.item
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  local c = UI.Readable(bar.accent)
  GameTooltip:AddLine(item.label, c[1], c[2], c[3])
  local tip = item.tip
  if type(tip) == "function" then tip = tip() end
  if tip then GameTooltip:AddLine(tip, 1, 1, 1, true) end
  if bar.saved then GameTooltip:AddLine("Right-click: move or hide", C.hint[1], C.hint[2], C.hint[3]) end
  GameTooltip:Show()
end

-- one of a tab's textures, the whole cell
local function cell(t, name, sub)
  local x = UI.Smooth(t:CreateTexture(nil, "BACKGROUND", nil, sub))
  x:SetTexture(TEX[name])
  x:SetTexCoord(0, .875, 0, .9375)
  x:SetPoint("TOPLEFT", 0, SPARE)
  x:SetSize(W + SPARE, H + SPARE * 2)
  return x
end

-- Where a tab is headed: 0 tucked in, 1 all the way out.
local function aim(t)
  local at = t.key == t.bar.selected and 1 or (t.hover and .5 or 0)
  return t.down and math.max(0, at - .2) or at
end

local function settle(t)
  t.at = aim(t)
  t.time = nil
end

-- Draws a tab at t.at.
local function draw(t)
  local bar, at = t.bar, t.at
  local x = TUCK * (at - 1)
  if x ~= t.x or t.y ~= t.drawnY then
    t.x, t.drawnY = x, t.y
    t:SetPoint("TOPLEFT", bar.clip, "TOPLEFT", x, t.y - SPARE)
  end
  local base, lit = t.tone or C.stone, bar.lit
  local dark = 1 - .34 * (1 - at)
  t.fill:SetVertexColor(base[1] * dark, base[2] * dark, base[3] * dark)
  t.seam:SetAlpha(1 - at)
  t.rim:SetVertexColor(lit[1], lit[2], lit[3], .1 + .6 * at)
  t.glow:SetVertexColor(lit[1], lit[2], lit[3], t.key == bar.selected and .42 * at * at or .16 * at)
  local k = .66 + .34 * at
  t.icon:SetVertexColor(k, k, k)
  if t.icon.SetDesaturation then t.icon:SetDesaturation(.5 * (1 - at)) end
  t.mark:SetVertexColor(lit[1], lit[2], lit[3], t.key == bar.selected and math.max(0, at * 2 - 1) or 0)
end

-- One script for the slide and the flash, taken off as soon as neither runs.
local function update(t, elapsed)
  if t.time then
    t.time = t.time + elapsed
    local share = math.min(1, t.time / SLIDE)
    t.at = t.from + (t.goal - t.from) * (1 - (1 - share) ^ 3)
    if share >= 1 then t.time = nil end
    draw(t)
  end
  if t.flash then
    t.flash = t.flash + elapsed
    if t.flash >= FLASHES * FLASH_TIME then
      t.flash = nil
      t.flare:Hide()
    else
      t.flare:SetAlpha(.4 * math.abs(math.sin(t.flash / FLASH_TIME * math.pi)))
    end
  end
  if not (t.time or t.flash) then t:SetScript("OnUpdate", nil) end
end

-- Sends a tab to where it belongs: sliding, or at once (out of sight it is simply there).
local function send(t, now)
  local goal = aim(t)
  if now or not t:IsVisible() then
    settle(t)
    draw(t)
  elseif goal ~= t.at or t.time then
    if t.goal ~= goal or not t.time then t.from, t.goal, t.time = t.at, goal, 0 end
    t:SetScript("OnUpdate", update)
  else
    draw(t)
  end
end

local function newTab(bar, item)
  local t = CreateFrame("Button", nil, bar.clip)
  t:SetSize(W, H)
  t:SetHitRectInsets(TUCK, 0, 0, 0)     -- not the part behind the window
  t.bar, t.item, t.key, t.at, t.y = bar, item, item.key, 0, 0
  t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  t.fill = cell(t, "sideFill", 0)
  t.face = cell(t, "sideFace", 1)
  t.glow = cell(t, "sideGlow", 2)
  t.seam = cell(t, "sideSeam", 3)
  t.rim = cell(t, "sideRim", 4)
  t.icon = UI.Smooth(t:CreateTexture(nil, "ARTWORK"))
  t.icon:SetSize(ICON, ICON)
  t.icon:SetPoint("CENTER", 3, 0)
  if not item.mark then
    t.icon:SetTexCoord(.07, .93, .07, .93)
    -- round corners, in a cut setting
    local mask = t.CreateMaskTexture and t:CreateMaskTexture()
    if mask and mask.SetTexture and t.icon.AddMaskTexture then
      mask:SetTexture(TEX.iconMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      mask:SetAllPoints(t.icon)
      t.icon:AddMaskTexture(mask)
    end
    t.setting = UI.Smooth(t:CreateTexture(nil, "ARTWORK", nil, 1))
    t.setting:SetTexture(TEX.iconFrame)
    t.setting:SetTexCoord(0, .5625, 0, .5625)
    t.setting:SetSize(ICON + 8, ICON + 8)
    t.setting:SetPoint("CENTER", t.icon, "CENTER")
  end
  t.mark = UI.Smooth(t:CreateTexture(nil, "OVERLAY"))        -- the selected tab's line, against the window
  t.mark:SetTexture(TEX.sideMark)
  t.mark:SetSize(3, H - 2)
  t.mark:SetPoint("LEFT", 0, 0)
  t.mark:SetVertexColor(1, 1, 1, 0)
  t:SetScript("OnEnter", function(self)
    self.hover = true
    send(self)
    tooltip(self)
  end)
  t:SetScript("OnLeave", function(self)
    self.hover, self.down = false, false
    send(self)
    GameTooltip:Hide()
  end)
  t:SetScript("OnMouseDown", function(self, button)
    if button == "RightButton" then return end
    self.down = true
    send(self)
  end)
  t:SetScript("OnMouseUp", function(self)
    self.down = false
    send(self)
  end)
  t:SetScript("OnClick", function(self, button)
    if button == "RightButton" then return bar:Menu(self) end
    bar:Select(self.key)
  end)
  t:SetScript("OnHide", function(self)
    self.hover, self.down, self.flash = false, false, nil
    if self.flare then self.flare:Hide() end
    self:SetScript("OnUpdate", nil)
    settle(self)
    draw(self)
  end)
  return t
end

-- what an item says that may change: its icon and its caption
local function dress(t, item)
  t.item = item
  t.icon:SetTexture(item.icon)
  local caption = item.caption and tostring(item.caption) or ""
  if caption ~= "" and not t.caption then
    t.caption = UI.Text(t, "bold", 10, C.muted, "OVERLAY")
    t.caption:SetPoint("BOTTOM", t, "BOTTOM", 3, 2)
    t.caption:SetJustifyH("CENTER")
    t.caption:SetWordWrap(false)
    t.caption:SetWidth(W - TUCK - 2)
  end
  if t.caption then t.caption:SetText(caption) end
  t.icon:ClearAllPoints()
  t.icon:SetPoint("CENTER", 3, caption ~= "" and CAPTION_UP or 0)
end

-- The ring of a tab's progress: the client's own swipe, stopped at a share, over a faint whole ring.
local function newRing(t)
  local r = CreateFrame("Frame", nil, t)
  r:SetSize(RING, RING)
  r:SetPoint("CENTER", t.icon, "CENTER")
  local art = t.item.mark and TEX.markRing or TEX.iconRing
  r.track = UI.Smooth(r:CreateTexture(nil, "ARTWORK"))
  r.track:SetTexture(art)
  r.track:SetAllPoints()
  r.sweep = CreateFrame("Cooldown", nil, r, "CooldownFrameTemplate")
  r.sweep:SetAllPoints()
  r.sweep:SetDrawEdge(false)
  r.sweep:SetDrawBling(false)
  r.sweep:SetHideCountdownNumbers(true)
  r.sweep:SetReverse(true)                 -- what's done is lit, not what's left
  r.sweep:EnableMouse(false)
  function r:Paint(c)
    self.sweep:SetSwipeTexture(art, c[1], c[2], c[3], 1)
    local whole = (self.share or 0) >= 1
    self.track:SetVertexColor(whole and c[1] or 0, whole and c[2] or 0, whole and c[3] or 0, whole and 1 or .6)
  end
  function r:SetShare(share)
    self.share = math.max(0, math.min(1, share))
    local part = self.share > 0 and self.share < 1
    self.sweep:SetShown(part)
    if part then
      self.sweep:Pause()
      self.sweep:SetCooldown(GetTime() - 100 * self.share, 100)
    end
  end
  return r
end

---Icon tabs on the right of a window. items = { { key, label, icon (texture), tip (text or fn), mark (icon isn't a framed
---game icon) } }. onSelect(key). opts = { saved = a table to keep order and hidden tabs in }.
---:Select(key, silent), :GetSelected(), :SetCount(key, n or text or nil), :Flash(key), :SetHidden(key, on), :Move(key, by),
---:First() the first tab shown, :Keys() every key in order. 1.40: :SetItems(items), :SetCaption(key, text), :SetDot(key, on),
---:SetProgress(key, 0 to 1, or nil for none).
function UI.SideTabs(window, items, onSelect, opts)
  opts = opts or {}
  local bar = CreateFrame("Frame", nil, window)
  bar:SetSize(W, 1)
  bar:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, -TOP)
  -- the window's edge cuts the tabs; their shadows may fall on the other sides
  bar.clip = CreateFrame("Frame", nil, bar)
  bar.clip:SetPoint("TOPLEFT", 0, SPARE)
  bar.clip:SetPoint("BOTTOMRIGHT", SPARE, -SPARE)
  bar.clip:SetClipsChildren(true)
  bar.tabs, bar.byKey, bar.saved = {}, {}, opts.saved
  bar.accent, bar.lit = C.goldSoft, C.goldSoft
  -- tabs made before for items not there now wait in pool, by key
  local pool = {}
  local function take(list)
    bar.tabs, bar.byKey = {}, {}
    for _, item in ipairs(list) do
      local t = pool[item.key]
      pool[item.key] = nil
      if t and (t.item.mark or false) ~= (item.mark or false) then   -- a mark has no setting round it
        t:Hide()
        t = nil
      end
      t = t or newTab(bar, item)
      dress(t, item)
      bar.tabs[#bar.tabs + 1] = t
      bar.byKey[item.key] = t
    end
  end
  take(items)
  UI.EdgeRoom(window, W, 0)
  UI.AtEdge(window, bar)

  -- the one shown when every tab a character has was hidden by others
  local kept
  local function hidden(key) return key ~= kept and bar.saved and bar.saved.hidden and bar.saved.hidden[key] or false end

  ---Every key in the player's order: keys saved before come first as saved, new ones keep their place after the one before.
  function bar:Keys()
    local out, have = {}, {}
    for _, key in ipairs(self.saved and self.saved.order or {}) do
      if self.byKey[key] and not have[key] then
        out[#out + 1], have[key] = key, true
      end
    end
    local previous
    for _, t in ipairs(self.tabs) do
      if not have[t.key] then
        local at = #out + 1
        for i, key in ipairs(out) do if key == previous then at = i + 1 end end
        if not previous then at = 1 end
        table.insert(out, at, t.key)
        have[t.key] = true
      end
      previous = t.key
    end
    return out
  end

  -- A window too short for its tabs brings them closer together and starts them higher.
  local function spacing(n, extra)
    local height = window:GetHeight() or 0
    local room = height - TOP - FOOT - extra
    if height <= 0 or n * (H + GAP) <= room then return TOP, GAP end
    return TOP_MIN, math.max(GAP_MIN, math.min(GAP, math.floor((height - TOP_MIN - FOOT - extra) / n) - H))
  end

  -- the line over a tab that asks for one
  local function divide(t, on)
    if on and not t.divider then
      t.divider = bar:CreateTexture(nil, "ARTWORK")
      t.divider:SetTexture(TEX.tabLine)
      t.divider:SetSize(30, 2)
    end
    if not t.divider then return end
    t.divider:SetShown(on)
    if not on then return end
    t.divider:SetPoint("TOPLEFT", bar, "TOPLEFT", 6, t.y + math.floor((DIVIDER + bar.gap) / 2) + 1)
    t.divider:SetVertexColor(bar.lit[1], bar.lit[2], bar.lit[3], .5)
  end

  function bar:Layout()
    kept = nil
    local keys, n, extra = self:Keys(), 0, 0
    for _, key in ipairs(keys) do
      if not hidden(key) then
        if n > 0 and self.byKey[key].item.divider then extra = extra + DIVIDER end
        n = n + 1
      end
    end
    if n == 0 and keys[1] then kept, n = keys[1], 1 end
    local top, gap = spacing(math.max(1, n), extra)
    self:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, -top)
    self.shown, self.top, self.gap = n, top, gap
    local y = 0
    for _, key in ipairs(keys) do
      local t = self.byKey[key]
      local divided = false
      if not hidden(key) then
        divided = y < 0 and t.item.divider or false       -- not over the first
        if divided then y = y - DIVIDER end
        t.y = y
        t.tone = window.ToneAt and window:ToneAt(top - t.y + H / 2)
        y = y - (H + gap)
        draw(t)
      end
      t:SetShown(not hidden(key))
      divide(t, divided)
    end
    self:SetHeight(math.max(1, -y - gap))
  end

  function bar:ApplyAccent(c)
    self.accent = c
    -- a dark accent (Bulwark's blue) is lifted to show on the tabs
    self.lit = UI.Mix(c, UI.Readable(c), .6)
    for _, t in ipairs(self.tabs) do
      t.tone = window.ToneAt and window:ToneAt(self.top - t.y + H / 2)
      if t.flare then t.flare:SetVertexColor(self.lit[1], self.lit[2], self.lit[3]) end
      if t.badge then t.badge:Paint(c) end
      if t.dot then t.dot.fill:SetColor(c) end
      if t.ring then t.ring:Paint(self.lit) end
      if t.divider then t.divider:SetVertexColor(self.lit[1], self.lit[2], self.lit[3], .5) end
      draw(t)
    end
  end

  function bar:Select(key, silent)
    if not self.byKey[key] then return end
    self.selected = key
    for _, t in ipairs(self.tabs) do send(t, silent) end
    if not silent and onSelect then onSelect(key) end
  end
  function bar:GetSelected() return self.selected end
  function bar:First()
    for _, key in ipairs(self:Keys()) do if not hidden(key) then return key end end
  end

  function bar:SetCount(key, n)
    local t = self.byKey[key]
    if not t then return end
    if not t.badge and n and n ~= 0 and n ~= "" then     -- made when it first has one
      t.badge = UI.Badge(t)
      t.badge:SetPoint("TOPRIGHT", t, "TOPRIGHT", -2, -1)
      t.badge:Paint(self.accent)
    end
    if t.badge then t.badge:SetCount(n) end
    if t.badge then t.badge:SetFrameLevel(t:GetFrameLevel() + 4) end
    if t.dot then t.dot:SetShown(t.dotted and not t.badge:IsShown()) end
  end

  ---Changes the list, for one that varies by character. A tab kept by its key keeps its count, dot, ring and place; the
  ---page selected stays selected, and if its tab is gone nothing is.
  function bar:SetItems(list)
    for _, t in ipairs(self.tabs) do pool[t.key] = t end
    take(list)
    for _, t in pairs(pool) do
      t:Hide()
      if t.divider then t.divider:Hide() end
    end
    if self.selected and not self.byKey[self.selected] then self.selected = nil end
    self:ApplyAccent(self.accent)
    self:Layout()
    for _, t in ipairs(self.tabs) do send(t, true) end
  end

  function bar:SetCaption(key, text)
    local t = self.byKey[key]
    if not t then return end
    t.item.caption = text
    dress(t, t.item)
  end

  ---A dot for something to see there; a count says more, so it stands in for the dot.
  function bar:SetDot(key, on)
    local t = self.byKey[key]
    if not t then return end
    t.dotted = on and true or false
    if t.dotted and not t.dot then
      t.dot = CreateFrame("Frame", nil, t)
      t.dot:SetSize(8, 8)
      t.dot:SetPoint("TOPRIGHT", t, "TOPRIGHT", -4, -4)
      t.dot:SetFrameLevel(t:GetFrameLevel() + 4)
      t.dot.ring = UI.Pill(t.dot, 10, "ARTWORK", 0, -1)
      t.dot.ring:SetColor({ .05, .04, .03 })
      t.dot.fill = UI.Pill(t.dot, 8, "ARTWORK", 1)
      t.dot.fill:SetColor(self.accent)
    end
    if t.dot then t.dot:SetShown(t.dotted and not (t.badge and t.badge:IsShown())) end
  end

  ---A ring round the icon, filled to share (0 to 1); nil takes it away.
  function bar:SetProgress(key, share)
    local t = self.byKey[key]
    if not t then return end
    if share and not t.ring then t.ring = newRing(t) end
    if not t.ring then return end
    t.ring:SetShown(share ~= nil)
    if share then
      t.ring:SetShare(share)
      t.ring:Paint(self.lit)
    end
  end

  ---Lights a tab a few times, for something that landed on its page.
  function bar:Flash(key)
    local t = self.byKey[key]
    if not (t and t:IsVisible()) then return end
    if not t.flare then
      t.flare = cell(t, "sideFill", 5)
      t.flare:SetBlendMode("ADD")
    end
    t.flare:SetVertexColor(self.lit[1], self.lit[2], self.lit[3])
    t.flare:SetAlpha(0)
    t.flare:Show()
    t.flash = 0
    t:SetScript("OnUpdate", update)
  end

  ---Hides a tab's icon (never the last one). Its page still opens with :Select.
  function bar:SetHidden(key, on)
    if not (self.saved and self.byKey[key]) then return false end
    if on and not hidden(key) and (self.shown or 0) <= 1 then return false end
    self.saved.hidden = self.saved.hidden or {}
    self.saved.hidden[key] = on and true or nil
    self:Layout()
    return true
  end

  ---Moves a tab up (by = -1) or down (1), past hidden ones.
  function bar:Move(key, by)
    if not self.saved then return end
    local keys, at = self:Keys(), nil
    for i, k in ipairs(keys) do if k == key then at = i end end
    if not at then return end
    local to = at + by
    while keys[to] and hidden(keys[to]) do to = to + by end
    if not keys[to] then return end
    table.remove(keys, at)
    table.insert(keys, to, key)
    -- tabs other characters have keep their place at the end
    for _, k in ipairs(self.saved.order or {}) do if not self.byKey[k] then keys[#keys + 1] = k end end
    self.saved.order = keys
    self:Layout()
  end

  function bar:Menu(t)
    if not (self.saved and MenuUtil and MenuUtil.CreateContextMenu) then return end
    GameTooltip:Hide()
    local key = t.key
    MenuUtil.CreateContextMenu(t, function(_, root)
      root:CreateTitle(t.item.label)
      root:CreateButton("Move up", function() bar:Move(key, -1) end)
      root:CreateButton("Move down", function() bar:Move(key, 1) end)
      if (bar.shown or 0) > 1 then root:CreateButton("Hide this tab", function() bar:SetHidden(key, true) end) end
      local any
      for _, other in ipairs(bar.tabs) do
        if hidden(other.key) then
          if not any then
            root:CreateDivider()
            any = true
          end
          root:CreateButton("Show " .. other.item.label, function() bar:SetHidden(other.key, false) end)
        end
      end
    end)
  end

  bar:Layout()
  window:HookScript("OnSizeChanged", function() bar:Layout() end)
  UI.AttachAccent(bar)
  return bar
end
