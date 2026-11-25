-- The rest of what the game's own windows have (1.39), in the suite's look:
--
--   UI.Check, UI.Radio        a checkbox with its label; one choice out of several
--   UI.Stepper, UI.Pager      a number with - and +; "Page 2 of 5" with arrows
--   UI.Columns                sortable column heads over a list
--   UI.Money, UI.MoneyInput   an amount with the game's coins; three fields to type one in
--   UI.ItemSlot               an item in a cut setting, its quality on the rim
--   UI.Help, UI.Spinner       a "?" that explains; a ring that turns while something loads
--   UI.Badge                  the small number on a corner
--   UI.Confirm                a question, with a text field if it needs one

local Core = NorgannonCore
local UI = Core.UI
local C, TEX = UI.C, UI.TEX

local WHITE = { 1, 1, 1 }

local function click(on)
  local kit = rawget(_G, "SOUNDKIT")
  if kit and PlaySound then pcall(PlaySound, on and kit.IG_MAINMENU_OPTION_CHECKBOX_ON or kit.IG_MAINMENU_OPTION_CHECKBOX_OFF) end
end

-------------------------------------------------------------------------------------------
-- Badge, checkbox, radio
-------------------------------------------------------------------------------------------

---A number on a corner. Place it with SetPoint. :SetCount(n or text; nil or 0 hides it), :Paint(colour).
function UI.Badge(parent)
  local b = CreateFrame("Frame", nil, parent)
  b:SetHeight(14)
  b.ring = UI.Pill(b, 16, "ARTWORK", 0, -1)
  b.ring:SetColor({ .05, .04, .03 })
  b.fill = UI.Pill(b, 14, "ARTWORK", 1)
  b.text = UI.Text(b, "bold", 11, WHITE, "OVERLAY")
  b.text:SetPoint("CENTER", 0, 0)
  function b:Paint(c)
    local on = UI.OnColor(c)
    self.fill:SetColor(c)
    self.text:SetTextColor(on[1], on[2], on[3])
    self.text:SetShadowColor(0, 0, 0, on[1] > .5 and .9 or 0)
  end
  function b:SetCount(n)
    local text = n and n ~= 0 and tostring(n) or ""
    self.text:SetText(text)
    self:SetWidth(math.max(14, math.floor((self.text:GetStringWidth() or 0) + 9)))
    self:SetShown(text ~= "")
  end
  b:Hide()
  return b
end

-- What a checkbox and a radio button share: a box, a label beside it, and the whole of it to click.
local function choice(parent, label, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetHeight(20)
  b.boxFrame = CreateFrame("Frame", nil, b)
  b.boxFrame:SetSize(size, size)
  b.boxFrame:SetPoint("LEFT")
  b.label = UI.Text(b, "body", 14, C.text)
  b.label:SetPoint("LEFT", b.boxFrame, "RIGHT", 8, 0)
  b.on, b.enabled = false, true
  function b:SetLabel(text)
    self.label:SetText(text or "")
    local w = self.label:GetStringWidth() or 0
    self:SetWidth(size + (w > 0 and 8 + math.ceil(w) or 0))
  end
  function b:SetChoosable(on)
    self.enabled = on and true or false
    self:EnableMouse(self.enabled)
    self:SetAlpha(self.enabled and 1 or .45)
  end
  b.ApplyAccent = UI.ApplyAccent
  UI.RepaintOnHover(b)
  b:SetLabel(label)
  return b
end

---A checkbox: UI.Check(parent, "Show completed", function(on) end). :SetOn(on, silent), .on, :SetLabel, :SetChoosable(on).
---For one of several things ticked together; a setting on its own is a UI.Toggle.
function UI.Check(parent, label, onChange)
  local b = choice(parent, label, 18)
  b.well = UI.Field(b.boxFrame, "BACKGROUND", 0)
  b.face = UI.Face(b.boxFrame, "BACKGROUND", 4)
  b.tick = UI.Icon(b.boxFrame, "check", 12, WHITE, "OVERLAY")
  b.tick:SetPoint("CENTER")
  function b:Paint()
    self.well:Set(self.hover and self.accent or UI.Mix(C.line, self.accent, .3), self.hover)
    self.face:SetShown(self.on)
    self.tick:SetShown(self.on)
    if self.on then
      local fill = self.hover and UI.Mix(self.accent, WHITE, .2) or self.accent
      local ink = UI.OnColor(fill)
      self.face:Set(fill)
      self.tick:SetVertexColor(ink[1], ink[2], ink[3])
    end
    local c = (self.hover or self.on) and C.text or C.muted
    self.label:SetTextColor(c[1], c[2], c[3])
  end
  function b:SetOn(on, silent)
    self.on = on and true or false
    self:Paint()
    if not silent and onChange then onChange(self.on) end
  end
  b:SetScript("OnClick", function(self)
    if not self.enabled then return end
    click(not self.on)
    self:SetOn(not self.on)
  end)
  UI.AttachAccent(b)
  return b
end

---Radio buttons, one under the other: UI.Radio(parent, { { key, label } }, function(key) end[, gap]). :Select(key, silent),
---:GetSelected(), .buttons. For a choice that needs its words; a short one is a UI.Segmented.
function UI.Radio(parent, items, onSelect, gap)
  local group = CreateFrame("Frame", nil, parent)
  group.buttons = {}
  local width, y = 0, 0
  for i, item in ipairs(items) do
    local b = choice(group, item.label, 18)
    b.key = item.key
    b.well = UI.Band(b.boxFrame, "BACKGROUND", 0, "pillWell", true)
    b.line = UI.Band(b.boxFrame, "BACKGROUND", 1, "pillLine", true)
    b.dot = CreateFrame("Frame", nil, b.boxFrame)
    b.dot:SetSize(10, 10)
    b.dot:SetPoint("CENTER")
    b.dot.face = UI.Face(b.dot, "ARTWORK", 0, true)
    function b:Paint()
      local on = group.selected == self.key
      self.line:SetColor((self.hover or on) and self.accent or UI.Mix(C.line, self.accent, .3))
      self.dot:SetShown(on)
      if on then self.dot.face:Set(self.accent) end
      local c = (self.hover or on) and C.text or C.muted
      self.label:SetTextColor(c[1], c[2], c[3])
    end
    b:SetPoint("TOPLEFT", 0, -y)
    b:SetScript("OnClick", function(self)
      if not self.enabled or group.selected == self.key then return end
      click(true)
      group:Select(self.key)
    end)
    group.buttons[i] = b
    width = math.max(width, b:GetWidth())
    y = y + 20 + (gap or 4)
    UI.AttachAccent(b)
  end
  group:SetSize(math.max(1, width), math.max(1, y - (gap or 4)))
  function group:Select(key, silent)
    self.selected = key
    for _, b in ipairs(self.buttons) do b:Paint() end
    if not silent and onSelect then onSelect(key) end
  end
  function group:GetSelected() return self.selected end
  return group
end

-------------------------------------------------------------------------------------------
-- Stepper, pager
-------------------------------------------------------------------------------------------

-- a small square button with a sign or an arrow on it
local function nudge(parent, size, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.face = UI.Face(b, "BACKGROUND", 0)
  b.enabled = true
  function b:Paint()
    self.face:Set(UI.Mix({ .165, .14, .115 }, self.accent, self.hover and self.enabled and .3 or .1))
    local c = self.hover and WHITE or C.quietText
    if self.icon then self.icon:SetVertexColor(c[1], c[2], c[3]) end
    if self.sign then self.sign:SetTextColor(c[1], c[2], c[3]) end
  end
  function b:SetUsable(on)
    self.enabled = on and true or false
    self:SetAlpha(on and 1 or .4)
    if not on then self.face:Press(false) end
    self:Paint()
  end
  b.ApplyAccent = UI.ApplyAccent
  UI.RepaintOnHover(b)
  b:SetScript("OnMouseDown", function(self) if self.enabled then self.face:Press(true) end end)
  b:SetScript("OnMouseUp", function(self) self.face:Press(false) end)
  b:SetScript("OnClick", function(self) if self.enabled then onClick() end end)
  return b
end

local function arrow(parent, rotation, onClick)
  local b = nudge(parent, 22, onClick)
  b.icon = UI.Icon(b, "chevron", 12)
  b.icon:SetPoint("CENTER")
  b.icon:SetRotation(rotation)
  UI.AttachAccent(b)
  return b
end

---A number with - and +: UI.Stepper(parent, min, max, step, function(v) end). The field can be typed in and takes the
---mouse wheel. :SetValue(v, silent), .value, :SetRange(min, max).
function UI.Stepper(parent, min, max, step, onChange)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(110, 24)
  f.min, f.max, f.step, f.value = min, max, step or 1, min
  f.less = nudge(f, 24, function() f:SetValue(f.value - f.step) end)
  f.more = nudge(f, 24, function() f:SetValue(f.value + f.step) end)
  for b, text in pairs({ [f.less] = "-", [f.more] = "+" }) do
    b.sign = UI.Text(b, "bold", 16)
    b.sign:SetPoint("CENTER", 0, 1)
    b.sign:SetText(text)
    UI.AttachAccent(b)
  end
  f.less:SetPoint("LEFT")
  f.more:SetPoint("RIGHT")
  f.input = UI.Input(f, { onSubmit = function(text) f:SetValue(tonumber(text) or f.value) end })
  f.input:SetPoint("TOPLEFT", f.less, "TOPRIGHT", 4, 0)
  f.input:SetPoint("BOTTOMRIGHT", f.more, "BOTTOMLEFT", -4, 0)
  f.input.edit:SetJustifyH("CENTER")
  f.input.edit:HookScript("OnEditFocusLost", function() f:SetValue(tonumber(f.input:GetText()) or f.value) end)

  function f:SetValue(v, silent)
    v = math.max(self.min, math.min(self.max, math.floor((v - self.min) / self.step + .5) * self.step + self.min))
    local changed = v ~= self.value
    self.value = v
    self.input:SetText(tostring(v))
    self.less:SetUsable(v > self.min)
    self.more:SetUsable(v < self.max)
    if changed and not silent and onChange then onChange(v) end
  end
  function f:SetRange(lo, hi)
    self.min, self.max = lo, math.max(lo, hi)
    self:SetValue(self.value)
  end
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, delta) self:SetValue(self.value + delta * self.step) end)
  f:SetValue(min, true)
  return f
end

---Page arrows: UI.Pager(parent, function(page) end). :SetPages(n), :SetPage(p, silent), .page, .pages. Hidden with one page.
function UI.Pager(parent, onPage)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(150, 22)
  f.page, f.pages = 1, 1
  f.back = arrow(f, -math.pi / 2, function() f:SetPage(f.page - 1) end)
  f.back:SetPoint("LEFT")
  f.next = arrow(f, math.pi / 2, function() f:SetPage(f.page + 1) end)
  f.next:SetPoint("RIGHT")
  f.text = UI.Text(f, "body", 13, C.muted)
  f.text:SetPoint("CENTER")
  function f:SetPage(p, silent)
    p = math.max(1, math.min(self.pages, p))
    local changed = p ~= self.page
    self.page = p
    self.text:SetText(string.format("Page %d of %d", p, self.pages))
    self.back:SetUsable(p > 1)
    self.next:SetUsable(p < self.pages)
    if changed and not silent and onPage then onPage(p) end
  end
  function f:SetPages(n)
    self.pages = math.max(1, n or 1)
    self:SetShown(self.pages > 1)
    self:SetPage(self.page)
  end
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, delta) self:SetPage(self.page - delta) end)
  f:SetPages(1)
  return f
end

-------------------------------------------------------------------------------------------
-- Column heads
-------------------------------------------------------------------------------------------

local COLUMN_PAD, SCROLL_ROOM = 8, 10     -- SCROLL_ROOM: what UI.List keeps clear for its scrollbar

---Column heads over a list. columns = { { key, label, width, align, tip, sort = false } }, one of them without a width
---(it takes what's left). onSort(key, descending). opts = { list = the UI.List under it }: the heads then stay over the
---rows when the list scrolls. :Place(row, key, region) puts a row's region in its column; :Sort(key, desc, silent),
---:GetSort() returns key, desc.
function UI.Columns(parent, columns, onSort, opts)
  opts = opts or {}
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(24)
  f.bg = UI.SoftBox(f, "BACKGROUND", 0, 5)
  f.heads, f.byKey = {}, {}
  f.accent = C.goldSoft

  -- columns before the flexible one are measured from the left, those after it from the right
  local flex
  for i, c in ipairs(columns) do if not c.width then flex = flex or i end end
  local x = 0
  for i = 1, flex or #columns do
    columns[i].left = x
    x = x + (columns[i].width or 0)
  end
  x = 0
  if flex then
    for i = #columns, flex, -1 do
      columns[i].right = x
      x = x + (columns[i].width or 0)
    end
  end

  local function anchor(region, owner, c, pad, inset)
    region:ClearAllPoints()
    if c.width and c.left then
      region:SetPoint("LEFT", owner, "LEFT", c.left + pad, 0)
      region:SetWidth(math.max(1, c.width - pad * 2))
    elseif c.width then
      region:SetPoint("RIGHT", owner, "RIGHT", -(c.right + pad + inset), 0)
      region:SetWidth(math.max(1, c.width - pad * 2))
    else
      region:SetPoint("LEFT", owner, "LEFT", c.left + pad, 0)
      region:SetPoint("RIGHT", owner, "RIGHT", -(c.right + pad + inset), 0)
    end
    if region.SetJustifyH then region:SetJustifyH(c.align or "LEFT") end
    if region.SetWordWrap then region:SetWordWrap(false) end
  end

  for i, c in ipairs(columns) do
    local h = CreateFrame("Button", nil, f)
    h:SetHeight(24)
    h.column, h.key = c, c.key
    h.label = UI.Text(h, "title", 12, C.muted)
    h.label:SetText(c.label or "")
    h.arrow = UI.Icon(h, "chevron", 9)
    h.arrow:Hide()
    if c.align == "RIGHT" then
      h.label:SetPoint("RIGHT", -COLUMN_PAD, 0)
      h.arrow:SetPoint("RIGHT", h.label, "LEFT", -4, 0)
    elseif c.align == "CENTER" then
      h.label:SetPoint("CENTER")
      h.arrow:SetPoint("LEFT", h.label, "RIGHT", 4, 0)
    else
      h.label:SetPoint("LEFT", COLUMN_PAD, 0)
      h.arrow:SetPoint("LEFT", h.label, "RIGHT", 4, 0)
    end
    h:SetScript("OnEnter", function(self)
      self.hover = true
      f:Paint()
      if c.tip then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(c.tip, 1, 1, 1, true)
        GameTooltip:Show()
      end
    end)
    h:SetScript("OnLeave", function(self)
      self.hover = false
      f:Paint()
      GameTooltip:Hide()
    end)
    h:SetScript("OnClick", function(self)
      if c.sort == false then return end
      -- again: the other way round
      local desc = c.desc or false
      if f.sortKey == self.key then desc = not f.sortDesc end
      f:Sort(self.key, desc)
    end)
    f.heads[i] = h
    f.byKey[c.key] = c
  end

  function f:Layout(inset)
    self.inset = inset
    for _, h in ipairs(self.heads) do anchor(h, self, h.column, 0, inset) end
  end
  function f:Paint()
    self.bg:Set(nil, UI.Mix({ .1, .08, .06 }, self.accent, .08))
    local lit = UI.Readable(self.accent)
    for _, h in ipairs(self.heads) do
      local on = h.key == self.sortKey
      local c = on and lit or (h.hover and h.column.sort ~= false and C.text or C.muted)
      h.label:SetTextColor(c[1], c[2], c[3])
      h.arrow:SetShown(on)
      h.arrow:SetVertexColor(lit[1], lit[2], lit[3])
      h.arrow:SetRotation(on and not self.sortDesc and math.pi or 0)   -- up: smallest first
    end
  end
  f.ApplyAccent = UI.ApplyAccent
  function f:Sort(key, desc, silent)
    self.sortKey, self.sortDesc = key, desc and true or false
    self:Paint()
    if not silent and onSort then onSort(key, self.sortDesc) end
  end
  function f:GetSort() return self.sortKey, self.sortDesc end
  function f:Place(row, key, region) anchor(region, row, self.byKey[key], COLUMN_PAD, 0) end

  f:Layout(0)
  local list = opts.list
  if list then
    local refresh = list.Refresh
    function list:Refresh(...)
      refresh(self, ...)
      local inset = self.track:IsShown() and SCROLL_ROOM or 0
      if inset ~= f.inset then f:Layout(inset) end
    end
  end
  UI.AttachAccent(f)
  return f
end

-------------------------------------------------------------------------------------------
-- Money
-------------------------------------------------------------------------------------------

local COINS = { "Gold", "Silver", "Copper" }

local function coinTexture(metal) return "Interface\\MoneyFrame\\UI-" .. metal .. "Icon" end

---An amount with the game's coin pictures, as bags and vendors show it: UI.Money(copper[, size]).
function UI.Money(copper, size)
  copper = math.floor((copper or 0) + .5)
  local sign, a = copper < 0 and "-" or "", math.abs(copper)
  local amounts = { math.floor(a / 10000), math.floor(a % 10000 / 100), a % 100 }
  local out = {}
  for i, n in ipairs(amounts) do
    if n > 0 or (i == 3 and #out == 0) then
      local text = string.format("%.0f", n)
      if i == 1 then
        local rest
        repeat text, rest = text:gsub("^(%d+)(%d%d%d)", "%1,%2") until rest == 0
      end
      out[#out + 1] = text .. "|T" .. coinTexture(COINS[i]) .. ":" .. (size or 0) .. ":" .. (size or 0) .. ":2:0|t"
    end
  end
  return sign .. table.concat(out, " ")
end

---Three fields to type an amount in: UI.MoneyInput(parent, function(copper) end). :GetCopper(), :SetCopper(n).
function UI.MoneyInput(parent, onChange)
  local f = CreateFrame("Frame", nil, parent)
  f.fields = {}
  local x = 0
  local function changed() if onChange then onChange(f:GetCopper()) end end
  for i, metal in ipairs(COINS) do
    local w = i == 1 and 68 or 44
    local input = UI.Input(f, { maxLetters = i == 1 and 7 or 2, onChange = changed })
    input:SetSize(w, 24)
    input:SetPoint("LEFT", x, 0)
    input.edit:SetTextInsets(6, 20, 4, 4)
    input.edit:SetJustifyH("RIGHT")
    if input.edit.SetNumeric then input.edit:SetNumeric(true) end
    input.coin = input.edit:CreateTexture(nil, "OVERLAY")
    input.coin:SetTexture(coinTexture(metal))
    input.coin:SetSize(13, 13)
    input.coin:SetPoint("RIGHT", input.edit, "RIGHT", -4, 0)
    input.edit:SetScript("OnTabPressed", function()
      local back = IsShiftKeyDown and IsShiftKeyDown()
      f.fields[(i - 1 + (back and -1 or 1)) % 3 + 1]:SetFocus()
    end)
    f.fields[i] = input
    x = x + w + 4
  end
  f:SetSize(x - 4, 24)
  function f:GetCopper()
    local function n(i) return tonumber(self.fields[i]:GetText() or "") or 0 end
    return n(1) * 10000 + n(2) * 100 + n(3)
  end
  function f:SetCopper(copper)
    copper = math.max(0, math.floor((copper or 0) + .5))
    for i, n in ipairs({ math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100 }) do
      self.fields[i]:SetText(n > 0 and string.format("%.0f", n) or "")
    end
  end
  return f
end

-------------------------------------------------------------------------------------------
-- Item slot, help, spinner
-------------------------------------------------------------------------------------------

---An item in a cut setting: UI.ItemSlot(parent[, size]). :SetItem(id or link, count), nil empties it; its quality lights
---the rim. Shows the item's tooltip; a click calls .onClick(button) or does what the game does with a shift- or
---ctrl-click. Not for using an item: that's Core.ItemButtons.
function UI.ItemSlot(parent, size)
  size = size or 34
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.ground = UI.Tex(b, "BACKGROUND", 0, { .03, .025, .02 })
  b.ground:SetPoint("TOPLEFT", 1, -1)
  b.ground:SetPoint("BOTTOMRIGHT", -1, 1)
  b.icon = UI.Smooth(b:CreateTexture(nil, "ARTWORK"))
  b.icon:SetAllPoints()
  b.icon:SetTexCoord(.07, .93, .07, .93)
  local mask = b.CreateMaskTexture and b:CreateMaskTexture()
  if mask and mask.SetTexture and b.icon.AddMaskTexture then
    mask:SetTexture(TEX.iconMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(b.icon)
    b.icon:AddMaskTexture(mask)
    b.mask = mask
  end
  local function over(name, layer, sub)
    local t = UI.Smooth(b:CreateTexture(nil, layer, nil, sub))
    t:SetTexture(TEX[name])
    t:SetTexCoord(0, .5625, 0, .5625)
    t:SetPoint("CENTER")
    t:SetSize(size * 36 / 28, size * 36 / 28)
    return t
  end
  b.setting = over("iconFrame", "ARTWORK", 1)
  b.rim = over("iconRim", "ARTWORK", 2)
  b.rim:Hide()
  b.light = over("iconRim", "OVERLAY", 0)
  b.light:SetBlendMode("ADD")
  b.light:SetVertexColor(1, 1, 1, .45)
  b.light:Hide()
  b.count = UI.Text(b, "bold", 12, WHITE, "OVERLAY")
  b.count:SetPoint("BOTTOMRIGHT", -2, 2)

  -- what's had so far, rising over a dimmed icon (1.40)
  local function fillTo(at)
    b.at = at
    b.full:SetHeight(math.max(.01, size * at))
    b.full:SetTexCoord(.07, .93, .93 - .86 * at, .93)
    b.full:SetShown(at > 0)
  end
  local function rise(self, elapsed)
    self.time = self.time + elapsed
    local share = math.min(1, self.time / .3)
    fillTo(self.from + (self.goal - self.from) * (1 - (1 - share) ^ 3))
    if share >= 1 then self:SetScript("OnUpdate", nil) end
  end
  ---What's had of what's needed: the icon fills from its foot, and have/need stands in its corner. nil takes it away.
  function b:SetNeed(have, need)
    self.need = need
    if not need then
      self:SetScript("OnUpdate", nil)
      if self.full then self.full:Hide() end
      self.icon:SetVertexColor(1, 1, 1)
      self.count:SetTextColor(1, 1, 1)
      self.count:SetText("")
      return
    end
    have = have or 0
    if not self.full then
      self.full = UI.Smooth(self:CreateTexture(nil, "ARTWORK", nil, 1))
      self.full:SetPoint("BOTTOMLEFT")
      self.full:SetPoint("BOTTOMRIGHT")
      if self.mask and self.full.AddMaskTexture then self.full:AddMaskTexture(self.mask) end
      self.setting:SetDrawLayer("ARTWORK", 2)
      self.rim:SetDrawLayer("ARTWORK", 3)
      fillTo(0)
    end
    self.full:SetTexture(self.item and Core.In("C_Item", "GetItemIconByID", self.item) or nil)
    self.icon:SetVertexColor(.36, .36, .36)
    local c = have >= need and C.good or C.text
    self.count:SetTextColor(c[1], c[2], c[3])
    self.count:SetText(have .. "/" .. need)
    local goal = need > 0 and math.max(0, math.min(1, have / need)) or 1
    if self:IsVisible() and goal ~= self.at then
      self.from, self.goal, self.time = self.at, goal, 0
      self:SetScript("OnUpdate", rise)
    else
      self:SetScript("OnUpdate", nil)
      fillTo(goal)
    end
  end
  b:SetScript("OnHide", function(self)
    if self:GetScript("OnUpdate") then
      self:SetScript("OnUpdate", nil)
      fillTo(self.goal)
    end
  end)

  local function paint(item)
    if b.item ~= item then return end
    local quality = item and Core.In("C_Item", "GetItemQualityByID", item)
    local c = quality and quality > 1 and rawget(_G, "ITEM_QUALITY_COLORS") and ITEM_QUALITY_COLORS[quality]
    b.rim:SetShown(c and true or false)
    if c then b.rim:SetVertexColor(c.r, c.g, c.b, .9) end
    b.icon:SetTexture(item and Core.In("C_Item", "GetItemIconByID", item) or nil)
  end
  function b:SetItem(item, count)
    if item ~= self.item and self.need then self:SetNeed(nil) end
    self.item = item
    self.count:SetText(count and count > 1 and tostring(count) or "")
    self.icon:SetShown(item ~= nil)
    paint(item)
    -- an item the client hasn't met yet says its quality later
    local Item = rawget(_G, "Item")
    if item and Item and not Core.In("C_Item", "GetItemQualityByID", item) then
      local maker = type(item) == "number" and Item.CreateFromItemID or Item.CreateFromItemLink
      local ok, it = pcall(function() return maker(Item, item) end)
      if ok and it and it.ContinueOnItemLoad then it:ContinueOnItemLoad(function() paint(item) end) end
    end
  end
  b:SetScript("OnEnter", function(self)
    self.light:Show()
    if not self.item then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if type(self.item) == "number" then GameTooltip:SetItemByID(self.item) else GameTooltip:SetHyperlink(self.item) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self)
    self.light:Hide()
    GameTooltip:Hide()
  end)
  b:SetScript("OnClick", function(self, button)
    if self.item and HandleModifiedItemClick then
      local link = type(self.item) == "string" and self.item or select(2, Core.In("C_Item", "GetItemInfo", self.item))
      if link and HandleModifiedItemClick(link) then return end
    end
    if self.onClick then self.onClick(button) end
  end)
  b:SetItem(nil)
  return b
end

---A "?" that explains what's beside it: UI.Help(parent, title, text or function).
function UI.Help(parent, title, text)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(18, 18)
  b.well = UI.Band(b, "BACKGROUND", 0, "pillWell", true)
  b.line = UI.Band(b, "BACKGROUND", 1, "pillLine", true)
  b.sign = UI.Text(b, "bold", 12)
  b.sign:SetPoint("CENTER", 0, 0)
  b.sign:SetText("?")
  function b:Paint()
    self.line:SetColor(self.hover and self.accent or UI.Mix(C.line, self.accent, .3))
    local c = self.hover and UI.Readable(self.accent) or C.muted
    self.sign:SetTextColor(c[1], c[2], c[3])
  end
  b.ApplyAccent = UI.ApplyAccent
  b:SetScript("OnEnter", function(self)
    self.hover = true
    self:Paint()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local c = UI.Readable(self.accent)
    GameTooltip:AddLine(title, c[1], c[2], c[3])
    local body = type(text) == "function" and text() or text
    if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self)
    self.hover = false
    self:Paint()
    GameTooltip:Hide()
  end)
  UI.AttachAccent(b)
  return b
end

---A ring that turns while it's shown (the client turns it), with words under it: UI.Spinner(parent[, text[, size]]).
function UI.Spinner(parent, text, size)
  local f = CreateFrame("Frame", nil, parent)
  size = size or 28
  f:SetSize(size, size)
  f.ring = UI.Smooth(f:CreateTexture(nil, "ARTWORK"))
  f.ring:SetTexture(TEX.loadRing)
  f.ring:SetAllPoints()
  f.text = UI.Text(f, "body", 13, C.muted)
  f.text:SetPoint("TOP", f, "BOTTOM", 0, -6)
  f.text:SetText(text or "")
  function f:ApplyAccent(c) self.ring:SetVertexColor(c[1], c[2], c[3]) end
  local group = f.ring.CreateAnimationGroup and f.ring:CreateAnimationGroup()
  local turn = group and group.CreateAnimation and group:CreateAnimation("Rotation")
  if turn then
    turn:SetDegrees(-360)
    turn:SetDuration(1)
    group:SetLooping("REPEAT")
    f:SetScript("OnShow", function() group:Play() end)
    f:SetScript("OnHide", function() group:Stop() end)
    group:Play()
  end
  UI.AttachAccent(f)
  return f
end

-------------------------------------------------------------------------------------------
-- Confirm
-------------------------------------------------------------------------------------------

local ASK_W, ASK_HEAD, ASK_FOOT = 340, 44, 50
local ask

local function buildAsk()
  local f = UI.Window({ name = "NorgannonCoreConfirm", addon = "core", width = ASK_W, height = 160, strata = "FULLSCREEN_DIALOG" })
  f.powered:Hide()
  f.text = UI.Text(f.body, "body", 14, C.text)
  f.text:SetPoint("TOPLEFT", 18, -14)
  f.text:SetWidth(ASK_W - 36)
  f.text:SetWordWrap(true)
  f.input = UI.Input(f.body, { onSubmit = function() f:Accept() end, onChange = function() f:Check() end })
  f.input:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -10)
  f.input:SetSize(ASK_W - 36, 26)
  f.yes = UI.Button(f.body, "", "primary", function() f:Accept() end)
  f.yes:SetPoint("BOTTOMRIGHT", -16, 14)
  f.no = UI.Button(f.body, "", "quiet", function() f:Hide() end)
  f.no:SetPoint("RIGHT", f.yes, "LEFT", -8, 0)

  function f:Check()
    local q = self.q
    local ok = not (q and q.input) or (q.input.empty or (self.input:GetText() or "") ~= "")
    self.ready = ok
    self.yes:SetAlpha(ok and 1 or .45)
  end
  function f:Accept()
    local q = self.q
    if not q or not self.ready then return end
    local text = q.input and self.input:GetText() or nil
    self.q = nil                   -- answered, so hiding it isn't a no
    self:Hide()
    if q.onYes then q.onYes(text) end
  end
  f:HookScript("OnHide", function(self)
    local q = self.q
    self.q = nil
    if q and q.onNo then q.onNo() end
  end)
  return f
end

---Asks something in a small window. q = { addon, title, text, yes, no, onYes(text typed), onNo, danger (the yes is red),
---input = { text, max, empty (may be left so) } }. One at a time: a second question answers the first with a no. Escape
---and the close button are a no too. Returns the window.
function UI.Confirm(q)
  ask = ask or buildAsk()
  local f = ask
  if f:IsShown() then f:Hide() end
  f.q = q
  f:SetAccent(q.addon or "core")
  local info = Core:GetAddonInfo(q.addon or "core")
  f:SetTitle(q.title or info and info.name or "")
  f.text:SetText(q.text or "")
  f.yes.accent = q.danger and C.redTop or f.accent
  f.yes:SetLabel(q.yes or "Yes")
  f.no:SetLabel(q.no or "Cancel")
  f.yes:Paint()
  f.input:SetShown(q.input ~= nil)
  if q.input then
    f.input.edit:SetMaxLetters(q.input.max or 0)
    f.input:SetText(q.input.text or "")
  end
  f:Check()
  f:SetHeight(math.floor(ASK_HEAD + 14 + (f.text:GetStringHeight() or 18) + (q.input and 36 or 0) + ASK_FOOT + 8))
  f:Show()
  if q.input then
    f.input:SetFocus()
    f.input.edit:HighlightText()      -- ready to be typed over
  end
  return f
end

-------------------------------------------------------------------------------------------
-- Empty, copy box
-------------------------------------------------------------------------------------------

---What an empty page says, with the button that does something about it (1.40): UI.Empty(parent, text[, button, onClick]).
---In the middle of parent; :Set(text[, button, onClick]), and Show and Hide it.
function UI.Empty(parent, text, button, onClick)
  local f = CreateFrame("Frame", nil, parent)
  f:SetPoint("CENTER")
  f:SetSize(280, 40)
  f.text = UI.Text(f, "body", 14, C.muted)
  f.text:SetPoint("TOP")
  f.text:SetWidth(280)
  f.text:SetWordWrap(true)
  f.text:SetJustifyH("CENTER")
  f.button = UI.Button(f, "", "accent", function() if f.run then f.run() end end)
  f.button:SetPoint("TOP", f.text, "BOTTOM", 0, -12)
  function f:Set(words, label, run)
    self.text:SetText(words or "")
    self.run = run
    self.button:SetShown(label ~= nil)
    if label then self.button:SetLabel(label) end
    self:SetHeight(math.floor((self.text:GetStringHeight() or 18) + (label and 36 or 0)))
  end
  f:Set(text, button, onClick)
  return f
end

local COPY_W, COPY_MIN, COPY_MAX = 440, 30, 220
local copy

local function buildCopy()
  local f = UI.Window({ name = "NorgannonCoreCopy", addon = "core", width = COPY_W, height = 160, strata = "FULLSCREEN_DIALOG" })
  f.powered:Hide()
  f.hint = UI.Text(f.body, "body", 13, C.muted)
  f.hint:SetPoint("TOPLEFT", 16, -12)
  f.hint:SetText("Press Ctrl+C to copy.")
  f.pane = UI.Pane(f.body)
  f.pane:SetPoint("TOPLEFT", 14, -34)
  f.pane:SetPoint("BOTTOMRIGHT", -14, 14)
  f.area = UI.ScrollArea(f.pane)
  f.area:SetPoint("TOPLEFT", 6, -6)
  f.area:SetPoint("BOTTOMRIGHT", -8, 6)
  local edit = CreateFrame("EditBox", nil, f.area.content)
  f.edit = edit
  edit:SetMultiLine(true)
  edit:SetAutoFocus(false)
  edit:SetFontObject(UI.Font("body", 13))
  edit:SetTextColor(C.text[1], C.text[2], C.text[3])
  edit:SetPoint("TOPLEFT")
  edit:SetWidth(COPY_W - 44)
  edit:SetScript("OnEscapePressed", function() f:Hide() end)
  -- it's for copying: what's typed is put back
  edit:SetScript("OnTextChanged", function(self, user)
    if not user then return end
    self:SetText(f.words or "")
    self:HighlightText()
  end)
  edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  -- copied: it goes away once the key is up, after the client has taken the text
  edit:SetScript("OnKeyUp", function(_, key)
    if key == "C" and (IsControlKeyDown() or f.ctrl) then f:Hide() end
    f.ctrl = nil
  end)
  edit:SetScript("OnKeyDown", function(_, key) if key == "C" then f.ctrl = IsControlKeyDown() and true or nil end end)
  return f
end

---Shows text ready to copy, all of it selected (1.40): UI.CopyBox(text[, title[, addon]]). Ctrl+C closes it.
function UI.CopyBox(text, title, addon)
  copy = copy or buildCopy()
  local f = copy
  f.words = tostring(text or "")
  f:SetAccent(addon or "core")
  local info = Core:GetAddonInfo(addon or "core")
  f:SetTitle(title or info and info.name or "Copy")
  local _, lines = f.words:gsub("\n", "\n")
  -- about 60 characters to a line
  local rows = lines + 1 + math.floor(#f.words / 60)
  local h = math.max(COPY_MIN, math.min(COPY_MAX, rows * 16 + 14))
  f:SetHeight(ASK_HEAD + 34 + h + 14)
  f.edit:SetText(f.words)
  f.area.content:SetHeight(math.max(h - 12, rows * 16))
  f.area:SetVerticalScroll(0)
  f:Show()
  f.edit:SetFocus()
  f.edit:HighlightText()
  return f
end
