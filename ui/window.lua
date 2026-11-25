-- The UI kit's containers: the window every suite addon uses, the card, the "Powered by
-- NorgannonDB" line in a window's header, and saving where a frame was left.

local Core = NorgannonCore
local UI = Core.UI
local C = UI.C
local tex = UI.Tex

local RADIUS = 10   -- the window's round corners

---A card: raised panel with an optional gold title. .title, .body (the area under the title).
function UI.Card(parent, title)
  local f = CreateFrame("Frame", nil, parent)
  f.box = UI.SoftBox(f, "BACKGROUND", 0, 6)
  f.gleam = UI.Tex(f, "BACKGROUND", 3)                  -- its top edge catches the light
  f.gleam:SetHeight(1)
  f.gleam:SetPoint("TOPLEFT", 6, 0)
  f.gleam:SetPoint("TOPRIGHT", -6, 0)
  f.gleam:SetColorTexture(1, 1, 1, .07)
  f.title = UI.Text(f, "title", 15, C.gold)
  -- a raised panel tinted with the window's accent, its title in it
  function f:ApplyAccent(c)
    self.accent = c
    self.box:Set(nil, UI.Mix({ .13, .105, .08 }, c, .06))
    local t = UI.Readable(c)
    self.title:SetTextColor(t[1], t[2], t[3])
  end
  f.title:SetPoint("TOPLEFT", 12, -10)
  f.title:SetText(title or "")
  f.body = CreateFrame("Frame", nil, f)
  f.body:SetPoint("TOPLEFT", 12, title and -32 or -10)
  f.body:SetPoint("BOTTOMRIGHT", -12, 10)
  UI.AttachAccent(f)
  return f
end

-------------------------------------------------------------------------------------------
-- "Powered by NorgannonDB"
-------------------------------------------------------------------------------------------

---"Powered by NorgannonDB": click it for what NorgannonDB is and how to contribute.
function UI.Powered(parent)
  local f = CreateFrame("Button", nil, parent)
  f:SetHeight(16)
  f.icon = UI.Icon(f, "star", 12, C.faint)
  f.icon:SetPoint("LEFT")
  f.text = UI.Text(f, "body", 11, C.faint)
  f.text:SetPoint("LEFT", f.icon, "RIGHT", 5, 0)
  local function paint(hover)
    local small, name = hover and C.muted or C.faint, hover and C.goldSoft or C.muted
    f.text:SetText(UI.Code(small) .. "POWERED BY|r " .. UI.Code(name) .. "NORGANNON|r")
    f.icon:SetVertexColor(small[1], small[2], small[3])
  end
  paint(false)
  f:SetWidth(math.floor(f.text:GetStringWidth() + 18))
  f:SetScript("OnEnter", function() paint(true) end)
  f:SetScript("OnLeave", function() paint(false) end)
  f:SetScript("OnClick", function(self) Core:ShowAbout(self) end)
  return f
end

-------------------------------------------------------------------------------------------
-- Window: the one container every suite addon uses
-------------------------------------------------------------------------------------------

---Remembers where a frame is, under key (NorgannonCoreDB.windows[key]).
function UI.SavePosition(f, key)
  local db = Core.db
  if not (db and key) then return end
  local point, _, relativePoint, x, y = f:GetPoint()
  local old = db.windows[key]
  db.windows[key] = { point = point, relativePoint = relativePoint, x = x, y = y, w = old and old.w, h = old and old.h }
end

---Puts a frame back where UI.SavePosition left it; a frame never saved stays where it is.
function UI.RestorePosition(f, key)
  local db = Core.db
  local saved = db and key and db.windows[key]
  if saved and saved.point then
    f:ClearAllPoints()
    f:SetPoint(saved.point, UIParent, saved.relativePoint or saved.point, saved.x or 0, saved.y or 0)
  end
end

---Keeps room on the screen for what hangs off a window's right and bottom edges, over any insets it has (1.39).
function UI.EdgeRoom(window, right, bottom)
  if not window.SetClampRectInsets then return end
  local l, r, t, b
  if window.GetClampRectInsets then l, r, t, b = window:GetClampRectInsets() end
  pcall(window.SetClampRectInsets, window, l or 0, math.max(r or 0, right), t or 0, math.min(b or 0, -bottom))
end

---What hangs off a window's edge goes away while it's folded to its header (1.39).
function UI.AtEdge(window, frame)
  window._edges = window._edges or {}
  table.insert(window._edges, frame)
end

---A suite window. opts = { name = "GlobalName", addon = "clairvoyance", title = "Clairvoyance",
---sub = "Durotar", width, height, footer = true }. Fields: .header .body .footer .footerText.
---Methods: :SetAccent(addonKey), :SetTitle(text), :SetSub(text). Esc closes it; its position is
---remembered. An addon can set .locked to stop the header dragging it.
function UI.Window(opts)
  local f = CreateFrame("Frame", opts.name, opts.parent or UIParent)
  f:SetSize(opts.width or 640, opts.height or 440)
  f:SetPoint("CENTER")
  f:SetFrameStrata(opts.strata or "HIGH")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f._norgWindow = true
  f._accentWidgets = {}
  f.saveKey = opts.name
  f.addon = opts.addon

  -- no border (1.31): a soft shadow, a rounded body tinted with the accent, and a wash of the accent at the top
  -- (suite.css .az-window)
  f.shadow = UI.Shadow(f, -8)
  f.bg = UI.Round(f, "BACKGROUND", -4, RADIUS)
  local washHeight = math.min(150, (opts.height or 440) * .5)
  f.wash = UI.Wash(f, "BACKGROUND", -3, RADIUS, washHeight)
  f.sheen = UI.Sheen(f, "BACKGROUND", -2)

  -- header
  local header = CreateFrame("Frame", nil, f)
  f.header = header
  header:SetPoint("TOPLEFT")
  header:SetPoint("TOPRIGHT")
  header:SetHeight(44)
  -- the line under the header: the accent, fading away to the right
  f.rule = tex(header, "ARTWORK", 0)
  f.rule:SetHeight(1)
  f.rule:SetPoint("BOTTOMLEFT")
  f.rule:SetPoint("BOTTOMRIGHT")
  f.mark = UI.Mark(header, opts.addon or "core", 28)
  f.mark:SetPoint("LEFT", 10, 0)
  f.title = UI.Text(header, "title", 20)
  f.title:SetPoint("LEFT", f.mark, "RIGHT", 10, 0)
  f.title:SetText(opts.title or "")
  f.sub = UI.Text(header, "body", 13, C.muted)
  f.sub:SetPoint("LEFT", f.title, "RIGHT", 10, -1)
  f.sub:SetText(opts.sub or "")
  f.close = UI.CloseButton(header, function() f:Hide() end)
  f.close:SetPoint("RIGHT", -10, 0)
  f.powered = UI.Powered(header)
  f.powered:SetPoint("RIGHT", f.close, "LEFT", -12, 0)

  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function() if not f.locked then f:StartMoving() end end)
  header:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    UI.SavePosition(f, f.saveKey)
  end)

  -- footer and body
  if opts.footer then
    local footer = CreateFrame("Frame", nil, f)
    f.footer = footer
    footer:SetPoint("BOTTOMLEFT")
    footer:SetPoint("BOTTOMRIGHT")
    footer:SetHeight(30)
    local top = UI.Rule(footer, { 1, 1, 1, .06 })
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    f.footerText = UI.Text(footer, "body", 12, C.faint)
    f.footerText:SetPoint("LEFT", 12, 0)
  end
  local body = CreateFrame("Frame", nil, f)
  f.body = body
  body:SetPoint("TOPLEFT", header, "BOTTOMLEFT")
  body:SetPoint("BOTTOMRIGHT", f.footer or f, f.footer and "TOPRIGHT" or "BOTTOMRIGHT")

  function f:SetAccent(key)
    self.addon = key
    self.accent = UI.Accent(key)
    local c, text = self.accent, UI.AccentText(key)
    self.title:SetTextColor(text[1], text[2], text[3])
    self.bg:SetColor(UI.Mix(C.stone, c, .05))
    -- a dark accent (Bulwark's blue) needs more of itself to show
    self.washAlpha = math.max(.16, math.min(.32, 1.6 / UI.Contrast(c, C.stone)))
    self.wash:SetColor(c, self.washAlpha)
    UI.GradientH(self.rule, c, .8)
    self.mark:SetTexture(UI.MarkPath(key))
    for _, widget in ipairs(self._accentWidgets) do widget:ApplyAccent(c) end
  end
  ---A place in the header, width wide, for a search box or a button (1.40). Each one asked for sits left of the last.
  function f:HeaderSlot(width)
    local slot = CreateFrame("Frame", nil, header)
    slot:SetSize(width or 160, 28)
    slot:SetPoint("RIGHT", self.lastSlot or self.powered, "LEFT", self.lastSlot and -8 or -14, 0)
    self.lastSlot = slot
    return slot
  end

  ---Lets the player fold the window to its header, with a button beside the close button (1.39).
  function f:AllowMinimize()
    if self.fold then return self.fold end
    local b = UI.HeaderButton(header, function() self:SetMinimized(not self.minimized) end)
    b:SetPoint("RIGHT", self.close, "LEFT", -4, 0)
    self.powered:ClearAllPoints()
    self.powered:SetPoint("RIGHT", b, "LEFT", -12, 0)
    b.bar = tex(b, "ARTWORK", 0)
    b.bar:SetSize(10, 2)
    b.bar:SetPoint("CENTER", 0, -3)
    b.box2 = UI.Round(b, "ARTWORK", 0, 3, "line", -6)      -- an open box: it unfolds
    function b:Paint()
      local c = self.hover and C.text or C.muted
      self.bar:SetColorTexture(c[1], c[2], c[3], 1)
      self.bar:SetShown(not f.minimized)
      self.box2:SetColor(c, 1)
      self.box2:SetShown(f.minimized or false)
    end
    b:Paint()
    self.fold = b
    return b
  end
  function f:SetMinimized(on)
    on = on and true or false
    if on == (self.minimized or false) then return end
    self.minimized = on
    -- it folds up to its header: the top left corner stays where it is
    local left, top = self:GetLeft(), self:GetTop()
    if on then self.openHeight = self:GetHeight() end
    if left and top then
      self:ClearAllPoints()
      self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
    self.body:SetShown(not on)
    if self.footer then self.footer:SetShown(not on) end
    if self.grip then self.grip:SetShown(not on) end
    for _, bar in ipairs(self._edges or {}) do bar:SetShown(not on) end
    -- too low for the window's shadow, whose corners would meet
    self.lowShadow = self.lowShadow or UI.ShadowRing(self, -8)
    self.lowShadow:SetShown(on)
    self.shadow:SetShown(not on)
    self.wash:SetHeight(on and header:GetHeight() - RADIUS - 2 or washHeight)
    self.rule:SetShown(not on)
    self:SetHeight(on and header:GetHeight() or self.openHeight)
    if self.fold then self.fold:Paint() end
    UI.SavePosition(self, self.saveKey)
    if self.onMinimize then self.onMinimize(on) end
  end

  ---Lets the player drag the window's corner to size it (1.39), kept with its position. opts = { minWidth, minHeight,
  ---maxWidth, maxHeight, onResize(w, h) (when the drag ends) }.
  function f:AllowResize(o)
    if self.grip then return self.grip end
    o = o or {}
    local minW, minH = o.minWidth or 320, o.minHeight or 240
    self:SetResizable(true)
    if self.SetResizeBounds then self:SetResizeBounds(minW, minH, o.maxWidth, o.maxHeight) end
    local g = CreateFrame("Button", nil, self)
    self.grip = g
    g:SetSize(16, 16)
    g:SetPoint("BOTTOMRIGHT", -3, 3)
    g:SetFrameLevel(self:GetFrameLevel() + 20)
    g.icon = UI.Icon(g, "grip", 14, C.faint)
    g.icon:SetPoint("CENTER")
    function g:Paint()
      local c = self.hover and self.accent or C.faint
      self.icon:SetVertexColor(c[1], c[2], c[3])
    end
    g.ApplyAccent = UI.ApplyAccent
    UI.RepaintOnHover(g)
    UI.AttachAccent(g)
    local function stop()
      if not self.sizing then return end
      self.sizing = nil
      self:StopMovingOrSizing()
      UI.SavePosition(self, self.saveKey)
      local saved = Core.db and self.saveKey and Core.db.windows[self.saveKey]
      if saved then saved.w, saved.h = self:GetWidth(), self:GetHeight() end
      if o.onResize then o.onResize(self:GetWidth(), self:GetHeight()) end
    end
    g:SetScript("OnMouseDown", function()
      if self.locked then return end
      -- by its top left corner: the client grows a window anchored at its centre both ways
      local left, top = self:GetLeft(), self:GetTop()
      if left and top then
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
      end
      self.sizing = true
      self:StartSizing("BOTTOMRIGHT")
    end)
    g:SetScript("OnMouseUp", stop)
    g:SetScript("OnHide", stop)
    Core:OnReady(function()
      local saved = self.saveKey and Core.db and Core.db.windows[self.saveKey]
      if saved and saved.w and saved.h then
        self:SetSize(math.max(minW, math.min(o.maxWidth or saved.w, saved.w)), math.max(minH, math.min(o.maxHeight or saved.h, saved.h)))
        if o.onResize then o.onResize(self:GetWidth(), self:GetHeight()) end
      end
    end)
    return g
  end

  ---The window's own colour y units below its top, its wash and shading included (1.36): for what joins on to its edge.
  function f:ToneAt(y)
    local c = UI.Mix(UI.Mix(C.stone, self.accent, .05), self.accent,
      self.washAlpha * math.max(0, math.min(1, 1 - (y - RADIUS) / washHeight)))
    local h = self:GetHeight() or 0
    return UI.Mix(c, C.black, h > 24 and .3 * math.max(0, math.min(1, (y - 12) / (h - 24))) or 0)
  end
  function f:SetSub(text) self.sub:SetText(text or "") end
  function f:SetTitle(text) self.title:SetText(text or "") end

  -- it fades in: the client's own animation, so nothing runs each frame here
  local fade = f.CreateAnimationGroup and f:CreateAnimationGroup()
  local step = fade and fade.CreateAnimation and fade:CreateAnimation("Alpha")
  if step then
    step:SetFromAlpha(0)
    step:SetToAlpha(1)
    step:SetDuration(.12)
    f:HookScript("OnShow", function() fade:Play() end)
  end

  if opts.name then
    table.insert(UISpecialFrames, opts.name)
    Core:OnReady(function() UI.RestorePosition(f, f.saveKey) end)
  end
  f:SetAccent(opts.addon or "norgannondb")
  f:Hide()
  return f
end
