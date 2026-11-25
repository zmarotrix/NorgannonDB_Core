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
local FLASHES, FLASH_TIME = 3, .9
local WHITE = { 1, 1, 1 }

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
  t.icon:SetTexture(item.icon)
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

-- The number on a tab's corner, made when it first has one.
local function badge(t)
  local b = CreateFrame("Frame", nil, t)
  b:SetHeight(14)
  b:SetPoint("TOPRIGHT", t, "TOPRIGHT", -2, -1)
  b.ring = UI.Pill(b, 16, "ARTWORK", 0, -1)
  b.ring:SetColor({ .05, .04, .03 })
  b.fill = UI.Pill(b, 14, "ARTWORK", 1)
  b.text = UI.Text(b, "bold", 11, WHITE, "OVERLAY")
  b.text:SetPoint("CENTER", 0, 0)
  return b
end

local function paintBadge(t)
  local b, a = t.badge, t.bar.accent
  if not b then return end
  local on = UI.OnColor(a)
  b.fill:SetColor(a)
  b.text:SetTextColor(on[1], on[2], on[3])
  b.text:SetShadowColor(0, 0, 0, on[1] > .5 and .9 or 0)
end

---Icon tabs on the right of a window. items = { { key, label, icon (texture), tip (text or fn), mark (icon isn't a framed
---game icon) } }. onSelect(key). opts = { saved = a table to keep order and hidden tabs in }.
---:Select(key, silent), :GetSelected(), :SetCount(key, n or text or nil), :Flash(key), :SetHidden(key, on), :Move(key, by),
---:First() the first tab shown, :Keys() every key in order.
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
  for _, item in ipairs(items) do
    local t = newTab(bar, item)
    bar.tabs[#bar.tabs + 1] = t
    bar.byKey[item.key] = t
  end
  -- the tabs stay on the screen with their window (the window's own clamp insets, if it has any, are kept)
  if window.SetClampRectInsets then
    local left, right, top, bottom
    if window.GetClampRectInsets then left, right, top, bottom = window:GetClampRectInsets() end
    pcall(window.SetClampRectInsets, window, left or 0, math.max(right or 0, W), top or 0, bottom or 0)
  end

  local function hidden(key) return bar.saved and bar.saved.hidden and bar.saved.hidden[key] or false end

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
  local function spacing(n)
    local height = window:GetHeight() or 0
    local room = height - TOP - FOOT
    if height <= 0 or n * (H + GAP) <= room then return TOP, GAP end
    return TOP_MIN, math.max(GAP_MIN, math.min(GAP, math.floor((height - TOP_MIN - FOOT) / n) - H))
  end

  function bar:Layout()
    local keys, n = self:Keys(), 0
    for _, key in ipairs(keys) do if not hidden(key) then n = n + 1 end end
    local top, gap = spacing(n)
    self:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, -top)
    self:SetHeight(math.max(1, n * (H + gap) - gap))
    self.shown, self.top, self.gap = n, top, gap
    local i = 0
    for _, key in ipairs(keys) do
      local t = self.byKey[key]
      if not hidden(key) then
        t.y = -i * (H + gap)
        t.tone = window.ToneAt and window:ToneAt(top - t.y + H / 2)
        i = i + 1
        draw(t)
      end
      t:SetShown(not hidden(key))
    end
  end

  function bar:ApplyAccent(c)
    self.accent = c
    -- a dark accent (Bulwark's blue) is lifted to show on the tabs
    self.lit = UI.Mix(c, UI.Readable(c), .6)
    for _, t in ipairs(self.tabs) do
      t.tone = window.ToneAt and window:ToneAt(self.top - t.y + H / 2)
      if t.flare then t.flare:SetVertexColor(self.lit[1], self.lit[2], self.lit[3]) end
      paintBadge(t)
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
    local text = n and n ~= 0 and tostring(n) or ""
    if text ~= "" and not t.badge then
      t.badge = badge(t)
      paintBadge(t)
    end
    if not t.badge then return end
    t.badge.text:SetText(text)
    t.badge:SetWidth(math.max(14, math.floor((t.badge.text:GetStringWidth() or 0) + 9)))
    t.badge:SetShown(text ~= "")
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
