-- UI.BottomTabs (1.39): named tabs hanging from a window's bottom edge, as on the game's merchant and character windows.
-- For the two to six views of one window. They wait tucked behind the edge, in the window's shadow; the one selected
-- slides out, in the window's own colour and lit by its accent (art: tools/brand/build_parts.py).
--
--   local tabs = UI.BottomTabs(win, { { key = "buy", label = "Merchant" }, { key = "back", label = "Buyback" } }, showPage)
--   tabs:Select("buy", true)      tabs:SetCount("back", 3)      tabs:SetEnabled("back", false)

local Core = NorgannonCore
local UI = Core.UI
local C, TEX = UI.C, UI.TEX

local H, SPARE, END = 30, 8, 20      -- a tab's height; the art's room for its shadow; a tab's end in the art
local TUCK, GAP, LEFT, PAD = 5, 3, 14, 17
local MIN_W, MIN_PAD = 34, 8
local SLIDE = .14
local CUT, FOOT = 40 / 128, 76 / 128

-- one of a tab's pieces of art: its two ends and a stretched middle
local function band(t, name, sub)
  local function part(left, right)
    local x = UI.Smooth(t:CreateTexture(nil, "BACKGROUND", nil, sub))
    x:SetTexture(TEX[name])
    x:SetTexCoord(left, right, 0, FOOT)
    return x
  end
  local a, b, mid = part(0, CUT), part(1 - CUT, 1), part(CUT, 1 - CUT)
  a:SetSize(END, H + SPARE)
  a:SetPoint("TOPLEFT", -SPARE, 0)
  b:SetSize(END, H + SPARE)
  b:SetPoint("TOPRIGHT", SPARE, 0)
  mid:SetPoint("TOPLEFT", a, "TOPRIGHT")
  mid:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT")
  local out = { pieces = { a, b, mid } }
  function out:SetColor(r, g, bl, alpha)
    for _, x in ipairs(self.pieces) do x:SetVertexColor(r, g, bl, alpha) end
  end
  return out
end

-- 0 tucked in, 1 all the way out
local function aim(t)
  if t.off then return 0 end
  local at = t.key == t.bar.selected and 1 or (t.hover and .5 or 0)
  return t.down and math.max(0, at - .2) or at
end

local function draw(t)
  local bar, at = t.bar, t.at
  local y = TUCK * (1 - at)
  if y ~= t.y or t.x ~= t.drawnX then
    t.y, t.drawnX = y, t.x
    t:SetPoint("TOPLEFT", bar.clip, "TOPLEFT", t.x + SPARE, y)
  end
  local base, lit = bar.tone, bar.lit
  local dark = 1 - .34 * (1 - at)
  local on = t.key == bar.selected
  t.fill:SetColor(base[1] * dark, base[2] * dark, base[3] * dark, 1)
  t.seam:SetColor(1, 1, 1, 1 - at)
  t.rim:SetColor(lit[1], lit[2], lit[3], .1 + .6 * at)
  t.glow:SetVertexColor(lit[1], lit[2], lit[3], on and .42 * at * at or .16 * at)
  t.line:SetVertexColor(lit[1], lit[2], lit[3], on and math.max(0, at * 2 - 1) or 0)
  local ink = t.off and C.faint or (on and bar.ink or UI.Mix(C.muted, C.text, math.min(1, at * 2)))
  t.label:SetTextColor(ink[1], ink[2], ink[3])
end

local function slide(t, elapsed)
  t.time = t.time + elapsed
  local share = math.min(1, t.time / SLIDE)
  t.at = t.from + (t.goal - t.from) * (1 - (1 - share) ^ 3)
  if share >= 1 then
    t.time = nil
    t:SetScript("OnUpdate", nil)
  end
  draw(t)
end

local function send(t, now)
  local goal = aim(t)
  if now or not t:IsVisible() then
    t.at, t.time = goal, nil
    t:SetScript("OnUpdate", nil)
    draw(t)
  elseif goal ~= t.at or t.time then
    if t.goal ~= goal or not t.time then t.from, t.goal, t.time = t.at, goal, 0 end
    t:SetScript("OnUpdate", slide)
  else
    draw(t)
  end
end

local function newTab(bar, item)
  local t = CreateFrame("Button", nil, bar.clip)
  t:SetHeight(H)
  t:SetHitRectInsets(0, 0, TUCK, 0)          -- not the part behind the window
  t.bar, t.item, t.key, t.at, t.x = bar, item, item.key, 0, 0
  t.fill = band(t, "bottomFill", 0)
  t.face = band(t, "bottomFace", 1)
  t.glow = UI.Smooth(t:CreateTexture(nil, "BACKGROUND", nil, 2))
  t.glow:SetTexture(TEX.tabGlow)
  t.glow:SetTexCoord(0, 1, 1, 0)             -- the top tabs' light, falling
  t.glow:SetPoint("TOPLEFT", 3, 0)
  t.glow:SetPoint("BOTTOMRIGHT", -3, 2)
  t.seam = band(t, "bottomSeam", 3)
  t.rim = band(t, "bottomRim", 4)
  t.line = t:CreateTexture(nil, "ARTWORK")
  t.line:SetTexture(TEX.tabLine)
  t.line:SetHeight(2)
  t.line:SetPoint("TOPLEFT", 0, 0)
  t.line:SetPoint("TOPRIGHT", 0, 0)
  t.label = UI.Text(t, "title", 14, C.muted, "OVERLAY")
  t.label:SetPoint("CENTER", 0, -2)
  t.label:SetJustifyH("CENTER")
  t.label:SetWordWrap(false)
  t.label:SetText(item.label)
  t:SetScript("OnEnter", function(self)
    self.hover = true
    send(self)
    local tip = item.tip
    if type(tip) == "function" then tip = tip() end
    -- a name that was cut short shows whole
    if tip or self.cut then
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:AddLine(item.label, 1, 1, 1)
      if tip then GameTooltip:AddLine(tip, C.muted[1], C.muted[2], C.muted[3], true) end
      GameTooltip:Show()
    end
  end)
  t:SetScript("OnLeave", function(self)
    self.hover, self.down = false, false
    send(self)
    GameTooltip:Hide()
  end)
  t:SetScript("OnMouseDown", function(self)
    self.down = true
    send(self)
  end)
  t:SetScript("OnMouseUp", function(self)
    self.down = false
    send(self)
  end)
  t:SetScript("OnClick", function(self) if not self.off then bar:Select(self.key) end end)
  t:SetScript("OnHide", function(self)
    self.hover, self.down = false, false
    send(self, true)
  end)
  return t
end

---Tabs along the bottom of a window. items = { { key, label, tip (text or fn) } }, onSelect(key).
---:Select(key, silent), :GetSelected(), :SetCount(key, n or text or nil), :SetEnabled(key, on), :SetHidden(key, on).
function UI.BottomTabs(window, items, onSelect)
  local bar = CreateFrame("Frame", nil, window)
  bar:SetPoint("TOPLEFT", window, "BOTTOMLEFT", LEFT, 0)
  bar:SetPoint("TOPRIGHT", window, "BOTTOMRIGHT", -LEFT, 0)
  bar:SetHeight(H)
  -- the window's edge cuts the tabs; their shadows may fall on the other sides
  bar.clip = CreateFrame("Frame", nil, bar)
  bar.clip:SetPoint("TOPLEFT", -SPARE, 0)
  bar.clip:SetPoint("BOTTOMRIGHT", SPARE, -SPARE)
  bar.clip:SetClipsChildren(true)
  bar.tabs, bar.byKey = {}, {}
  bar.accent, bar.lit, bar.ink, bar.tone = C.goldSoft, C.goldSoft, C.goldSoft, C.stone
  for _, item in ipairs(items) do
    local t = newTab(bar, item)
    bar.tabs[#bar.tabs + 1] = t
    bar.byKey[item.key] = t
  end
  UI.EdgeRoom(window, 0, H)
  UI.AtEdge(window, bar)

  -- side by side; names that don't fit the window give up their margins first, then their ends
  function bar:Layout()
    local widths, total, n = {}, 0, 0
    for _, t in ipairs(self.tabs) do
      if not t.hidden then
        n = n + 1
        t.want = math.ceil(t.label:GetStringWidth() or 0)
        widths[t] = math.max(MIN_W, t.want + PAD * 2)
        total = total + widths[t]
      end
    end
    local room = (window:GetWidth() or 0) - LEFT * 2 - GAP * math.max(0, n - 1)
    local squeeze = room > 0 and total > room and room / total or 1
    local x = 0
    for _, t in ipairs(self.tabs) do
      t:SetShown(not t.hidden)
      if not t.hidden then
        local w = math.floor(widths[t] * squeeze)
        t.x = x
        t:SetWidth(w)
        t.cut = w - MIN_PAD * 2 < t.want
        t.label:SetWidth(t.cut and math.max(1, w - MIN_PAD * 2) or 0)   -- 0: as wide as its text
        x = x + w + GAP
        draw(t)
      end
    end
    self.used = math.max(0, x - GAP)
  end

  function bar:ApplyAccent(c)
    self.accent, self.lit, self.ink = c, UI.Mix(c, UI.Readable(c), .6), UI.Readable(c)
    self.tone = window.ToneAt and window:ToneAt(window:GetHeight() or 0) or C.stone
    for _, t in ipairs(self.tabs) do
      if t.badge then t.badge:Paint(c) end
      draw(t)
    end
  end
  function bar:Select(key, silent)
    local t = self.byKey[key]
    if not t or t.off then return end
    self.selected = key
    for _, other in ipairs(self.tabs) do send(other, silent) end
    if not silent and onSelect then onSelect(key) end
  end
  function bar:GetSelected() return self.selected end
  function bar:SetCount(key, n)
    local t = self.byKey[key]
    if not t then return end
    if not t.badge and n and n ~= 0 and n ~= "" then
      t.badge = UI.Badge(t)
      t.badge:SetPoint("TOPRIGHT", t, "TOPRIGHT", 2, -7)
      t.badge:Paint(self.accent)
    end
    if t.badge then t.badge:SetCount(n) end
  end
  ---A tab that can't be picked now: dimmed, and tucked in.
  function bar:SetEnabled(key, on)
    local t = self.byKey[key]
    if not t then return end
    t.off = not on
    send(t)
  end
  function bar:SetHidden(key, on)
    local t = self.byKey[key]
    if not t then return end
    t.hidden = on and true or false
    self:Layout()
  end

  bar:Layout()
  window:HookScript("OnSizeChanged", function() bar:Layout() end)
  UI.AttachAccent(bar)
  return bar
end
