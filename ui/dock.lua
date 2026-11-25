-- The dock: what an add-on has to say at one of the game's windows (a vendor, the bank), as a small tab hung under that
-- window's lower right corner instead of a panel beside it. The tabs of every suite add-on at that window share one
-- tray, so they never cover each other. The tray drags anywhere and is remembered for that window; a right-click puts
-- it back. Clicking a tab opens its card, where the detail is; nothing else opens one.
--
--   local dock = UI.Dock({ addon = "dimension", frame = "MerchantFrame", title = "At a vendor", width = 320, height = 340 })
--   dock:Set({ text = "4s 20c", action = "Sell 3", run = fn, tip = "3 stacks, all can be bought back" })
--   dock:Set({ text = "Sold 3 for 4s 20c", rest = true })   -- nothing to click: folds to its mark after a moment
--   dock:Clear()
--   dock.card.body is where the detail goes; dock.card:IsShown(), dock:SetOpen(on)

local Core = NorgannonCore
local UI = Core.UI
local C = UI.C

local TAB_H, TAB_GAP, MARK = 28, 4, 18
local FOLDED_W = 28
local DROP_X, DROP_Y = -6, -6       -- the tray's corner, from the window's lower right
local REST_AFTER = 5                -- seconds before a tab with nothing to click folds
local REST_ALPHA = .55
local CARD_HEAD = 34
local CARD_GAP = 6

local trays = {}                    -- [game frame name] = tray

local function ownerOf(tray)
  local f = rawget(_G, tray.frameName)
  return type(f) == "table" and f.IsVisible and f:IsVisible() and f or nil
end

local function placeKey(tray) return "dock:" .. tray.frameName end

local place
function place(tray)
  local owner = ownerOf(tray)
  -- the event can come before the window shows
  local window = rawget(_G, tray.frameName)
  if type(window) == "table" and window.HookScript and not tray.hooked then
    tray.hooked = true
    window:HookScript("OnShow", function() if not tray.moving then place(tray) end end)
  end
  tray:SetParent(owner or UIParent)
  tray:SetFrameStrata("HIGH")
  tray:ClearAllPoints()
  local saved = Core.db and Core.db.windows[placeKey(tray)]
  if not owner then
    tray:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 220)   -- another add-on shows its own window there
  elseif saved and saved.x then
    tray:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", saved.x, saved.y)
  else
    tray:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", DROP_X, DROP_Y)
  end
end

-- the tabs that are up, one under the other, right edges in line
local function arrange(tray)
  local y, width = 0, FOLDED_W
  for _, dock in ipairs(tray.docks) do
    if dock.tab:IsShown() then
      dock.tab:ClearAllPoints()
      dock.tab:SetPoint("TOPRIGHT", tray, "TOPRIGHT", 0, -y)
      y = y + TAB_H + TAB_GAP
      width = math.max(width, dock.tab:GetWidth() or 0)
    end
  end
  tray:SetSize(width, math.max(TAB_H, y - TAB_GAP))
  tray:SetShown(y > 0)
end

local function stopDrag(tray)
  tray:StopMovingOrSizing()
  local owner = ownerOf(tray)
  local right, top = tray:GetRight(), tray:GetTop()
  local ownerRight, ownerBottom = owner and owner:GetRight(), owner and owner:GetBottom()
  -- the tray is the window's child, so both are in the same units
  if right and top and ownerRight and ownerBottom and Core.db then
    Core.db.windows[placeKey(tray)] = { x = right - ownerRight, y = top - ownerBottom }
  end
  place(tray)
end

local function trayFor(frameName)
  local tray = trays[frameName]
  if tray then return tray end
  tray = CreateFrame("Frame", nil, UIParent)
  tray.frameName = frameName
  tray.docks = {}
  tray:SetSize(FOLDED_W, TAB_H)
  tray:SetMovable(true)
  tray:SetClampedToScreen(true)
  tray:Hide()
  trays[frameName] = tray
  return tray
end

-- the window recipe (1.31) at the size of a tab or a card: stone, a wash of the accent, the light along the top
local function dress(f, accent, radius, washHeight, washAlpha)
  f.bg = UI.Round(f, "BACKGROUND", -4, radius)
  f.bg:SetColor(UI.Mix(C.stone, accent, .05))
  f.wash = UI.Wash(f, "BACKGROUND", -3, radius, washHeight)
  f.wash:SetColor(accent, washAlpha)
  UI.Sheen(f, "BACKGROUND", -2)
  f._norgWindow, f._accentWidgets, f.accent = true, {}, accent   -- what's put in it takes this accent
end

local function buildCard(dock, opts, accent)
  local card = CreateFrame("Frame", nil, dock.tray)
  card:SetSize(opts.width or 320, opts.height or 340)
  card:SetFrameStrata("DIALOG")
  card:SetClampedToScreen(true)
  card:EnableMouse(true)
  UI.Shadow(card, -8)
  dress(card, accent, 10, 90, .2)
  card.mark = UI.Mark(card, opts.addon, MARK)
  card.mark:SetPoint("TOPLEFT", 10, -8)
  card.title = UI.Text(card, "title", 15, UI.AccentText(opts.addon))
  card.title:SetPoint("LEFT", card.mark, "RIGHT", 7, 0)
  card.title:SetText(opts.title or "")
  card.close = UI.CloseButton(card, function() dock:SetOpen(false) end)
  card.close:SetPoint("TOPRIGHT", -8, -6)
  card.body = CreateFrame("Frame", nil, card)
  card.body:SetPoint("TOPLEFT", 0, -CARD_HEAD)
  card.body:SetPoint("BOTTOMRIGHT")
  card:Hide()
  return card
end

-- under the tray if there's room on the screen, else above its tabs
local function placeCard(dock)
  local card, tray = dock.card, dock.tray
  local bottom = tray:GetBottom()
  card:SetFrameStrata("DIALOG")   -- the tray's own strata reaches its children when it moves to a window
  card:ClearAllPoints()
  if bottom and bottom < card:GetHeight() + CARD_GAP then
    card:SetPoint("BOTTOMRIGHT", tray, "TOPRIGHT", 0, CARD_GAP)
  else
    card:SetPoint("TOPRIGHT", tray, "BOTTOMRIGHT", 0, -CARD_GAP)
  end
end

-- the tab's width and what's on it, folded or not
local function draw(dock)
  local tab, state = dock.tab, dock.state
  local folded = dock.folded
  local hasAction = not folded and state.action ~= nil
  tab.text:SetShown(not folded)
  tab.action:SetShown(hasAction)
  if folded then
    tab:SetWidth(FOLDED_W)
  else
    tab.text:SetText(state.text or "")
    local width = 5 + MARK + 7 + math.ceil(tab.text:GetStringWidth() or 0) + 10
    if hasAction then
      tab.action:SetLabel(state.action)
      width = width + tab.action:GetWidth()
    end
    tab:SetWidth(width)
  end
  tab:SetAlpha(folded and REST_ALPHA or 1)
  arrange(dock.tray)
end

-- folds later, unless something changes or the mouse comes first
local function restLater(dock)
  dock.turn = (dock.turn or 0) + 1
  local turn = dock.turn
  if not (dock.state and dock.state.rest) or dock.card:IsShown() then return end
  C_Timer.After(REST_AFTER, function()
    if dock.turn ~= turn or not (dock.state and dock.state.rest) or dock.card:IsShown() then return end
    dock.folded = true
    draw(dock)
  end)
end

local function unfold(dock)
  dock.turn = (dock.turn or 0) + 1
  if dock.folded then
    dock.folded = false
    draw(dock)
  end
end

local function showTip(dock)
  local state = dock.state
  if not state or dock.card:IsShown() then return end
  GameTooltip:SetOwner(dock.tab, "ANCHOR_TOP")
  GameTooltip:AddLine(dock.title, 1, 1, 1)
  if state.tip then GameTooltip:AddLine(state.tip, .8, .8, .8, true) end
  GameTooltip:AddLine("Click for the list. Drag to move, right-click to put it back.", C.muted[1], C.muted[2], C.muted[3], true)
  GameTooltip:Show()
end

local function buildTab(dock, opts, accent)
  local tray = dock.tray
  local tab = CreateFrame("Button", nil, tray)
  tab:SetHeight(TAB_H)
  UI.Slice(tab, "BACKGROUND", -8, UI.TEX.shadow, 31 / 128, 31, 22)
  dress(tab, accent, 9, TAB_H - 12, .155)
  tab.hl = UI.Round(tab, "BACKGROUND", -1, 9)
  tab.hl:SetColor(accent, .14)
  tab.hl:SetShown(false)
  tab.mark = UI.Mark(tab, opts.addon, MARK)
  tab.mark:SetPoint("LEFT", 5, 0)
  tab.text = UI.Text(tab, "bold", 12)
  tab.text:SetPoint("LEFT", tab.mark, "RIGHT", 7, 0)
  tab.action = UI.Button(tab, "", "accent", function()
    local run = dock.state and dock.state.run
    if run then run() end
  end)
  tab.action:SetHeight(20)
  tab.action:SetPoint("RIGHT", -4, 0)
  tab.action.label:SetFontObject(UI.Font("title", 12))
  tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  tab:RegisterForDrag("LeftButton")
  tab:SetScript("OnEnter", function()
    tab.hl:SetShown(true)
    unfold(dock)
    showTip(dock)
  end)
  tab:SetScript("OnLeave", function()
    tab.hl:SetShown(false)
    GameTooltip:Hide()
    restLater(dock)
  end)
  tab:SetScript("OnClick", function(_, button)
    GameTooltip:Hide()
    if button == "RightButton" then
      if Core.db then Core.db.windows[placeKey(tray)] = nil end
      place(tray)
    else
      dock:SetOpen(not dock.card:IsShown())
    end
  end)
  tab:SetScript("OnDragStart", function()
    if not ownerOf(tray) then return end   -- nothing to remember the place against
    GameTooltip:Hide()
    tray.moving = true
    tray:StartMoving()
  end)
  local function stop()
    if not tray.moving then return end
    tray.moving = nil
    stopDrag(tray)
    if dock.card:IsShown() then placeCard(dock) end
  end
  tab:SetScript("OnDragStop", stop)
  tab:SetScript("OnHide", stop)            -- the window closed mid-drag
  tab:Hide()
  return tab
end

local Dock = {}

---Shows the tab. state = { text, action, run, tip, rest }: action is a button's label and run what it does; rest says
---there's nothing to click, so it folds to its mark after a moment. The card stays as it is.
function Dock:Set(state)
  local old = self.state
  local same = old and old.text == state.text and old.action == state.action and old.rest == state.rest
  local fresh = not self.tab:IsShown()
  self.state = state
  if fresh then
    self.tab:Show()
    place(self.tray)
  elseif not self.tray.moving and self.tray:GetParent() ~= (ownerOf(self.tray) or UIParent) then
    place(self.tray)
  end
  if fresh or not same then
    self.folded = false
    draw(self)
    restLater(self)
  end
end

---Takes the tab and its card away.
function Dock:Clear()
  if not self.tab:IsShown() then return end
  self.state = nil
  self.folded = false
  self.turn = (self.turn or 0) + 1
  self.card:Hide()
  self.tab:Hide()
  arrange(self.tray)
end

---True while the tab is up.
function Dock:IsShown() return self.tab:IsShown() end

---Opens or closes the card; opening closes the others at that window.
function Dock:SetOpen(on)
  if on then
    if not self.tab:IsShown() then return end
    for _, other in ipairs(self.tray.docks) do
      if other ~= self then other:SetOpen(false) end
    end
    unfold(self)
    placeCard(self)
    self.card:Show()
    if self.onOpen then self.onOpen(self) end
  elseif self.card:IsShown() then
    self.card:Hide()
    restLater(self)
  end
end

---A tab at one of the game's windows (1.38). opts = { addon = "dimension", frame = "MerchantFrame", title, width,
---height (the card's), onOpen }. Make it once and keep it.
function UI.Dock(opts)
  local dock = { title = opts.title or "", onOpen = opts.onOpen }
  for name, method in pairs(Dock) do dock[name] = method end
  dock.tray = trayFor(opts.frame)
  local accent = UI.Accent(opts.addon)
  dock.tab = buildTab(dock, opts, accent)
  dock.card = buildCard(dock, opts, accent)
  table.insert(dock.tray.docks, dock)
  return dock
end
