-- /norg ui: the UI kit in game. The marks along the top switch the accent; its pages (the tabs at the bottom) have every
-- control, the parts of the game's windows, settings and lists, and the windows and colours themselves. The first page's
-- list is the whole of NorgannonDB's quests, to check the look and the performance on the real client.

local Core = NorgannonCore
local UI = Core.UI
local C = UI.C

local gallery

local NO_LEVEL = 1000                -- sorts a quest with no level at all after every other

local function section(parent, text, anchor, y)
  local label = UI.Text(parent, "title", 15, C.goldSoft)
  if anchor == parent then
    label:SetPoint("TOPLEFT", anchor, "TOPLEFT", 16, y)
  else
    label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, y)
  end
  label:SetText(text)
  return label
end

-- a row of widgets under an anchor: each one sits to the right of the one before
local function placeInRow(widget, previous, anchor, gap, y)
  if previous then
    widget:SetPoint("TOPLEFT", previous, "TOPRIGHT", gap, 0)
  else
    widget:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, y)
  end
end

-- Every quest with its localized name and level, sorted by level then name (built once).
local quests
local function questList()
  if quests then return quests end
  quests = {}
  local DB = NorgannonDB
  if not (DB and DB.quests) then return quests end
  for id in pairs(DB.quests) do
    local q = DB:Peek("quests", id)
    if q and q.name and q.hidden ~= true then   -- hidden = not obtainable in the game (SPEC 1.2)
      local name = DB.L and DB:L("quests", id, "name") or q.name
      local level = q.level or 0
      -- -1 scales with the player: sort it by its minimum level
      local sortLevel = level > 0 and level or q.minLevel or NO_LEVEL
      table.insert(quests, { id = id, name = name, lower = string.lower(name), level = level, minLevel = q.minLevel, sortLevel = sortLevel })
    end
  end
  table.sort(quests, function(a, b)
    if a.sortLevel ~= b.sortLevel then return a.sortLevel < b.sortLevel end
    return a.name < b.name
  end)
  return quests
end

-------------------------------------------------------------------------------------------
-- Left column: the controls
-------------------------------------------------------------------------------------------

-- progress: yours in the accent, a party member's dimmer (suite.css .az-bar / .party)
local function progressRow(parent, anchor, name, current, total, kind, y)
  local label = UI.Text(parent, "body", 14, kind and C.muted or C.text)
  label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, y)
  label:SetText(name)
  local bar = UI.Bar(parent, kind)
  bar:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -5)
  bar:SetWidth(350)
  bar:SetProgress(current, total)
  local count = UI.Text(parent, "body", 13, C.muted)
  count:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 4)
  count:SetJustifyH("RIGHT")
  count:SetText(current .. "/" .. total)
  bar.label, bar.count = label, count
  return bar
end

local function buildControls(w, tabs)
  local left = CreateFrame("Frame", nil, w.body)
  left:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 0, -6)
  left:SetPoint("BOTTOMLEFT", 0, 8)
  left:SetWidth(380)

  local s = section(left, "Buttons", left, -8)
  local b1 = UI.Button(left, "Track", "primary")
  b1:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -8)
  local b2 = UI.Button(left, "Show on map", "quiet")
  b2:SetPoint("LEFT", b1, "RIGHT", 8, 0)
  local b3 = UI.Button(left, "Set as goal", "accent")
  b3:SetPoint("LEFT", b2, "RIGHT", 8, 0)

  s = section(left, "Filters", b1, -18)
  local chips = {}
  local chipDefs = { { "Quests", C.gold, true }, { "Herbs", { .55, .9, .45 } }, { "Ore", { .75, .78, .85 } }, { "Rares", { 1, .5, .3 } }, { "Services" } }
  for i, def in ipairs(chipDefs) do
    local chip = UI.Chip(left, def[1], def[2])
    chip:SetOn(def[3], true)
    placeInRow(chip, chips[i - 1], s, 6, -8)
    chips[i] = chip
  end

  s = section(left, "Settings", chips[1], -18)
  local prev = s
  for i, label in ipairs({ "Auto-accept quests", "Skip gossip for known NPCs", "Waypoint arrow" }) do
    local toggle = UI.Toggle(left)
    toggle:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, i == 1 and -10 or -8)
    toggle:SetOn(i == 3, true)
    local text = UI.Text(left, "body", 14, C.text)
    text:SetPoint("LEFT", toggle, "RIGHT", 10, 0)
    text:SetText(label)
    prev = toggle
  end

  s = section(left, "Choosing", prev, -18)
  local seg = UI.Segmented(left, { { key = "near", label = "Nearest" }, { key = "zone", label = "By zone" }, { key = "level", label = "By level" } }, nil, 22)
  seg:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -9)
  seg:Select("near", true)
  local drop = UI.Dropdown(left, { { "small", "Small" }, { "medium", "Medium" }, { "large", "Large" } })
  drop:SetPoint("LEFT", seg, "RIGHT", 14, 0)
  drop:SetWidth(120)
  drop:SetValue("medium", true)
  local slider = UI.Slider(left, 0, 100, 1)
  slider:SetPoint("TOPLEFT", seg, "BOTTOMLEFT", 0, -12)
  slider:SetWidth(350)
  slider:SetValue(60, true)

  s = section(left, "Difficulty at your level", slider, -18)
  local diff = UI.Text(left, "body", 14)
  diff:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -8)
  w.diff = diff

  s = section(left, "Progress", diff, -18)
  -- yours is live (Core.Player); the party row is a fixed sample
  w.bar = progressRow(left, s, "No quest objective with a count", 0, 1, nil, -8)
  w.partyBar = progressRow(left, w.bar, "Party member (sample)", 2, 10, "party", -10)

  function w:ShowLiveProgress()
    for _, id in ipairs(Core.Player:QuestIds()) do
      for _, o in ipairs(Core.Player:GetQuest(id).objectives) do
        if o.required and o.required > 0 then
          self.bar.label:SetText(o.name or o.text or "?")
          self.bar.count:SetText(o.current .. "/" .. o.required)
          self.bar:SetProgress(o.current, o.required)
          return id
        end
      end
    end
  end
  Core:Listen("NORGANNON_QUESTLOG_UPDATED", "gallery", function()
    if w:IsShown() then w:ShowLiveProgress() end
  end)
  return left
end

-------------------------------------------------------------------------------------------
-- Right column: search over all of NorgannonDB, and with no query every quest
-------------------------------------------------------------------------------------------

local KIND_LABEL = { quest = "Quest", npc = "NPC", object = "Object", item = "Item" }

local function levelBracket(sortLevel)
  if sortLevel >= NO_LEVEL then return "No level" end
  local from = math.floor(sortLevel / 10) * 10
  return string.format("Levels %d–%d", from, from + 9)
end

-- every quest, under a header per level bracket
local function questsByBracket()
  local shown, bracket = {}, nil
  for _, q in ipairs(questList()) do
    local b = levelBracket(q.sortLevel)
    if b ~= bracket then
      table.insert(shown, { group = b })
      bracket = b
    end
    table.insert(shown, q)
  end
  return shown
end

local function createBrowserRow(row, content)
  row.level = UI.Text(content, "body", 14)
  row.level:SetPoint("LEFT", 8, 0)
  row.level:SetWidth(34)
  row.level:SetJustifyH("RIGHT")
  row.name = UI.Text(content, "body", 14, C.text)
  row.name:SetPoint("LEFT", row.level, "RIGHT", 10, 0)
  row.name:SetPoint("RIGHT", -60, 0)
  row.id = UI.Text(content, "body", 12, C.faint)
  row.id:SetPoint("RIGHT", -8, 0)
  row.id:SetJustifyH("RIGHT")
end

local function updateResultRow(row, result)
  local quest = result.kind == "quest" and #result.ids == 1 and NorgannonDB:Peek("quests", result.ids[1])
  local level = quest and quest.level
  local c = (level and level > 0) and UI.Difficulty(level, UnitLevel("player") or 1) or C.faint
  row.level:SetTextColor(c[1], c[2], c[3])
  row.level:SetText((level and level > 0) and level or "")
  row.name:SetText(result.name)
  row.id:SetText(KIND_LABEL[result.kind] .. (#result.ids > 1 and (" ×" .. #result.ids) or ""))
end

local function updateQuestRow(row, q)
  local scales = q.level <= 0 and q.minLevel
  local c = scales and UI.C.muted or UI.Difficulty(q.level, UnitLevel("player") or 1)
  row.level:SetTextColor(c[1], c[2], c[3])
  -- a quest that scales with the player shows its minimum level with a "+"
  row.level:SetText(q.level > 0 and q.level or (scales and (q.minLevel .. "+")) or "–")
  row.name:SetText(q.name)
  row.id:SetText(q.id)
end

local function showResultTooltip(row, result)
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:AddLine(result.name, 1, 1, 1)
  local detail = #result.ids > 1 and (", " .. #result.ids .. " with this name") or (" " .. result.ids[1])
  GameTooltip:AddLine(KIND_LABEL[result.kind] .. detail, C.muted[1], C.muted[2], C.muted[3])
  GameTooltip:Show()
end

-- the game's own tooltip, with the suite's colours for its lines
local function showQuestTooltip(row, q, accent)
  local rec = NorgannonDB:Peek("quests", q.id) or {}
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:AddLine(q.name, 1, 1, 1)
  local level = q.level > 0 and ("Level " .. q.level) or "Scales with you"
  GameTooltip:AddLine(level .. (q.minLevel and ("  ·  requires " .. q.minLevel) or ""), C.muted[1], C.muted[2], C.muted[3])
  local objective = rec.text and rec.text.objectives and rec.text.objectives[1]
  if objective then GameTooltip:AddLine(objective, .81, .81, .81, true) end
  GameTooltip:AddLine("Quest " .. q.id, accent[1], accent[2], accent[3])
  GameTooltip:Show()
end

local function buildBrowser(w, left)
  local column = CreateFrame("Frame", nil, w.body)
  column:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, -8)
  column:SetPoint("BOTTOMRIGHT", -12, 10)
  local pane = UI.Pane(column)
  pane:SetAllPoints()

  local list
  local search = UI.Search(pane, "Search all of NorgannonDB", function(text)
    local all = questList()   -- built once, and not part of the time shown below
    local needle = string.lower(text or "")
    local start = debugprofilestop and debugprofilestop()
    if needle ~= "" then
      -- Core.DB:Search: every kind, ranked, same-named entities grouped
      local results, total = Core.DB:Search(needle, { limit = 200 })
      list:SetData(results)
      local ms = start and (debugprofilestop() - start)
      w.footerText:SetText(string.format("%d matches%s%s", total, total > #results and (", showing " .. #results) or "",
        ms and string.format("  ·  searched in %.1f ms", ms) or ""))
      return
    end
    list:SetData(questsByBracket())
    local ms = start and (debugprofilestop() - start)
    w.footerText:SetText(string.format("%d of %d quests%s", #all, #all, ms and string.format("  ·  filtered in %.1f ms", ms) or ""))
  end, nil, "/norg ui")
  search:SetPoint("TOPLEFT", 8, -8)
  search:SetPoint("TOPRIGHT", -8, -8)

  -- an item is a search result (it has a kind) or a quest from questList
  list = UI.List(pane, {
    rowHeight = 22,
    createRow = createBrowserRow,
    updateRow = function(row, item)
      if item.kind then updateResultRow(row, item) else updateQuestRow(row, item) end
    end,
    onClick = function(item) list:Select(item) end,
    onEnter = function(row, item)
      if item.kind then showResultTooltip(row, item) else showQuestTooltip(row, item, w.accent) end
    end,
    onLeave = function() GameTooltip:Hide() end,
  })
  list:SetPoint("TOPLEFT", search, "BOTTOMLEFT", -6, -8)
  list:SetPoint("BOTTOMRIGHT", -2, 2)
  return list, search, column
end

-------------------------------------------------------------------------------------------
-- The second page: the parts of the game's windows (1.39)
-------------------------------------------------------------------------------------------

local SAMPLE_ITEMS = { 2589, 2592, 6948, 19019 }   -- Linen Cloth, Wool Cloth, Hearthstone, Thunderfury

local function buildParts(w, page)
  local s = section(page, "Checkboxes and radio buttons", page, -8)
  local check = UI.Check(page, "Show completed")
  check:SetOn(true, true)
  check:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -10)
  local check2 = UI.Check(page, "Show hidden")
  check2:SetPoint("LEFT", check, "RIGHT", 18, 0)
  local radio = UI.Radio(page, { { key = "near", label = "Nearest first" }, { key = "level", label = "By level" } })
  radio:Select("near", true)
  radio:SetPoint("TOPLEFT", check, "BOTTOMLEFT", 0, -10)

  s = section(page, "Numbers and pages", radio, -18)
  local stepper = UI.Stepper(page, 1, 20, 1)
  stepper:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -8)
  local pager = UI.Pager(page)
  pager:SetPages(5)
  pager:SetPoint("LEFT", stepper, "RIGHT", 24, 0)

  s = section(page, "Money", stepper, -18)
  local money = UI.Text(page, "body", 15, C.text)
  money:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -10)
  money:SetText(UI.Money(12345678))
  local typed = UI.MoneyInput(page, function(copper) money:SetText(UI.Money(copper)) end)
  typed:SetPoint("TOPLEFT", money, "BOTTOMLEFT", 0, -10)

  s = section(page, "Items", typed, -18)
  local previous
  for _, id in ipairs(SAMPLE_ITEMS) do
    local slot = UI.ItemSlot(page, 34)
    slot:SetItem(id, id == 2589 and 20 or 1)
    placeInRow(slot, previous, s, 8, -10)
    previous = slot
    if id == 2592 then slot:SetNeed(7, 20) end
    page.slot = page.slot or slot
  end
  local empty = UI.ItemSlot(page, 34)
  placeInRow(empty, previous, s, 8, -10)

  s = section(page, "Questions, help and waiting", page.slot, -18)
  local answer = UI.Text(page, "body", 13, C.muted)
  local b = UI.Button(page, "Ask", "primary", function()
    UI.Confirm({ addon = w.addon, title = "Name this", text = "What should it be called?", yes = "Save", input = { max = 20 },
      onYes = function(text) answer:SetText("You typed " .. text) end, onNo = function() answer:SetText("Cancelled") end })
  end)
  b:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -8)
  local b2 = UI.Button(page, "Delete", "quiet", function()
    UI.Confirm({ addon = w.addon, title = "Delete it?", text = "This only shows what the question looks like.", yes = "Delete", danger = true,
      onYes = function() answer:SetText("Deleted (not really)") end, onNo = function() answer:SetText("Kept") end })
  end)
  b2:SetPoint("LEFT", b, "RIGHT", 8, 0)
  local b3 = UI.Button(page, "Copy", "quiet", function() UI.CopyBox("Some text to copy", "Copy this", w.addon) end)
  b3:SetPoint("LEFT", b2, "RIGHT", 8, 0)
  local help = UI.Help(page, "Help", "Says what's beside it.")
  help:SetPoint("LEFT", b3, "RIGHT", 12, 0)
  answer:SetPoint("LEFT", help, "RIGHT", 12, 0)
  local spinner = UI.Spinner(page, "Loading")
  spinner:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 14, -18)
  local hole = UI.Pane(page)
  hole:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 90, -14)
  hole:SetSize(270, 84)
  UI.Empty(hole, "Nothing here yet.", "Fill it", function() answer:SetText("Filled") end)

  -- column heads over a list, sorted by clicking them
  local right = UI.Pane(page)
  right:SetPoint("TOPLEFT", 400, -8)
  right:SetPoint("BOTTOMRIGHT", -12, 2)
  local rows = {}
  for i = 1, 40 do rows[i] = { name = "Sample " .. i, level = (i * 7) % 60 + 1, cost = (i * 7919) % 90000 } end
  local columns
  local list = UI.List(right, {
    rowHeight = 22,
    createRow = function(row, content)
      row.name = UI.Text(content, "body", 14, C.text)
      row.level = UI.Text(content, "body", 14, C.muted)
      row.cost = UI.Text(content, "body", 14, C.text)
      for _, key in ipairs({ "name", "level", "cost" }) do columns:Place(content, key, row[key]) end
    end,
    updateRow = function(row, item)
      row.name:SetText(item.name)
      row.level:SetText(item.level)
      row.cost:SetText(UI.Money(item.cost))
    end,
  })
  columns = UI.Columns(right, { { key = "name", label = "Name" }, { key = "level", label = "Level", width = 80, align = "RIGHT" },
    { key = "cost", label = "Cost", width = 130, align = "RIGHT", desc = true } }, function(key, desc)
    table.sort(rows, function(x, y)
      if x[key] == y[key] then return x.name < y.name end
      if desc then return x[key] > y[key] end
      return x[key] < y[key]
    end)
    list:SetData(rows)
  end, { list = list })
  columns:SetPoint("TOPLEFT", 4, -4)
  columns:SetPoint("TOPRIGHT", -4, -4)
  list:SetPoint("TOPLEFT", 4, -32)
  list:SetPoint("BOTTOMRIGHT", -4, 4)
  columns:Sort("level")
  page.columns, page.list, page.pager = columns, list, pager
end

-------------------------------------------------------------------------------------------
-- The third page: settings, lists and cards
-------------------------------------------------------------------------------------------

local function buildPages(w, page)
  local left = UI.Pane(page)
  left:SetPoint("TOPLEFT", 14, -8)
  left:SetPoint("BOTTOMLEFT", 14, 2)
  left:SetWidth(440)
  local holder = CreateFrame("Frame", nil, left)
  holder:SetPoint("TOPLEFT", 4, -4)
  holder:SetPoint("BOTTOMRIGHT", -8, 4)
  local store = { show = true, hide = false, scale = 1, sort = "near" }
  local function get(key) return function() return store[key] end end
  local function set(key) return function(v) store[key] = v end end
  local settings = UI.SettingsList(holder)
  settings:Header("Tracker")
  settings:Toggle("Show the tracker", "A description takes a second line, and wraps when it runs past the end of the first one.", get("show"), set("show"))
  settings:Toggle("Hide in combat", nil, get("hide"), set("hide"))
  settings:Slider("Scale", nil, .6, 1.6, .05, get("scale"), set("scale"), "%.0f%%", 100)
  settings:Header("Order")
  settings:Dropdown("Sort quests by", "Its options open in the suite's own panel.", { { "near", "Nearest" }, { "zone", "Zone" }, { "level", "Level" } }, get("sort"), set("sort"))
  settings:Buttons("Start over", "Puts everything back as it came.", { { "Reset", function() settings:Refresh() end } })
  settings:Refresh()

  local card = UI.Card(page, "A card")
  card:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, 0)
  card:SetPoint("TOPRIGHT", page, "TOPRIGHT", -14, -8)
  card:SetHeight(104)
  local text = UI.Text(card.body, "body", 13, C.text)
  text:SetPoint("TOPLEFT")
  text:SetText("A raised panel, tinted with the accent.")
  local bar = UI.Bar(card.body, nil, 7)
  bar:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -12)
  bar:SetWidth(300)
  bar:SetProgress(6, 10)
  bar:SetMarker(.35)

  local pane = UI.Pane(page)
  pane:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -12)
  pane:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -14, 2)
  local list = UI.ActionList(pane)
  list:SetPoint("TOPLEFT", 4, -4)
  list:SetPoint("BOTTOMRIGHT", -4, 4)
  local said = function(what) return function() w.footerText:SetText("You pressed " .. what) end end
  local items = { { group = "Items" } }
  for _, id in ipairs(SAMPLE_ITEMS) do
    items[#items + 1] = { id = id, title = Core.In("C_Item", "GetItemInfo", id) or "Item " .. id, sub = "A line under the title", right = "x3",
      actions = { { text = "Keep", run = said("Keep") } } }
  end
  items[#items + 1] = { group = "People" }
  for i = 1, 12 do
    items[#items + 1] = { title = "Applicant " .. i, sub = "Level " .. 10 + i * 3, actions = { { text = "Invite", run = said("Invite") }, { text = "Ignore", run = said("Ignore"), off = i % 3 == 0 } } }
  end
  list:SetData(items)
  page.settings, page.list = settings, list
end

-------------------------------------------------------------------------------------------
-- The fourth page: windows, colours and type
-------------------------------------------------------------------------------------------

local SIDE_ICONS = { { "quests", "Quests", "INV_Misc_Book_09" }, { "bags", "Bags", "INV_Misc_Bag_08" }, { "mail", "Mail", "INV_Letter_15" },
  { "craft", "Crafting", "Trade_Engineering" }, { "map", "Map", "INV_Misc_Map_01" } }

-- a small window with everything a window can have
local function sampleWindow(w)
  if w.sample then return w.sample end
  local f = UI.Window({ name = "NorgannonCoreSampleWindow", addon = w.addon, title = "A window", sub = "drag its corner", width = 420, height = 340, footer = true })
  f:AllowMinimize()
  f:AllowResize({ minWidth = 360, minHeight = 300, maxWidth = 800, maxHeight = 700 })
  f.footerText:SetText("Right-click a side tab to move or hide it")
  local text = UI.Text(f.body, "body", 14, C.text)
  text:SetPoint("TOPLEFT", 16, -14)
  local items = {}
  for i, d in ipairs(SIDE_ICONS) do
    items[i] = { key = d[1], label = d[2], divider = i == 4, caption = i == 4 and "186" or nil, icon = "Interface\\Icons\\" .. d[3], tip = "A page of this window" }
  end
  f.side = UI.SideTabs(f, items, function(key) text:SetText("Side tab: " .. key) end, { saved = {} })
  f.side:Select("quests", true)
  f.side:SetCount("mail", 3)
  f.side:SetProgress("craft", .62)
  f.side:SetDot("bags", true)
  local find = UI.Search(f:HeaderSlot(110), "Find")
  find:SetPoint("LEFT")
  find:SetPoint("RIGHT")
  f.powered:Hide()
  f.bottom = UI.BottomTabs(f, { { key = "buy", label = "Merchant" }, { key = "back", label = "Buyback" }, { key = "off", label = "Turned off" } },
    function(key) text:SetText("Bottom tab: " .. key) end)
  f.bottom:Select("buy", true)
  f.bottom:SetCount("back", 2)
  f.bottom:SetEnabled("off", false)
  text:SetText("Side tabs, bottom tabs, a footer,\nfolding and sizing.")
  local flash = UI.Button(f.body, "Flash a tab", "accent", function() f.side:Flash("craft") end)
  flash:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -14)
  w.sample = f
  return f
end

local function buildWindows(w, page)
  local s = section(page, "Windows", page, -8)
  local b = UI.Button(page, "Open a window", "primary", function()
    local f = sampleWindow(w)
    f:SetAccent(w.addon)
    f:SetShown(not f:IsShown())
  end)
  b:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -8)
  local dock
  local b2 = UI.Button(page, "Dock under this one", "quiet", function()
    dock = dock or UI.Dock({ addon = "core", frame = "NorgannonCoreGallery", title = "A dock", width = 280, height = 160 })
    page.dock = dock
    if dock:IsShown() then dock:Clear() else dock:Set({ text = "3 things to sell", action = "Sell", run = function() dock:Clear() end, tip = "What an add-on says at a game window" }) end
  end)
  b2:SetPoint("LEFT", b, "RIGHT", 8, 0)
  local b3 = UI.Button(page, "About", "quiet", function(self) Core:ShowAbout(self) end)
  b3:SetPoint("LEFT", b2, "RIGHT", 8, 0)
  local menu = UI.Button(page, "Menu", "quiet", function(self)
    Core:ShowActionMenu(self, "quest", 788, { title = "The game's own menu", items = { { text = "Something", func = function() end }, "-", { text = "Not now", disabled = true } } })
  end)
  menu:SetPoint("LEFT", b3, "RIGHT", 8, 0)

  s = section(page, "Top tabs", b, -18)
  local top = UI.Tabs(page, { { key = "a", label = "Bosses" }, { key = "b", label = "Loot" }, { key = "c", label = "Quests" } })
  top:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -2)
  top:SetWidth(400)
  top:SetCount("b", 24)

  s = section(page, "Every add-on's colour", top, -18)
  local row, n = {}, 0
  for _, key in ipairs(w.accentKeys) do
    local f = CreateFrame("Frame", nil, page)
    f:SetSize(132, 34)
    f:SetPoint("TOPLEFT", s, "BOTTOMLEFT", n % 3 * 140, -10 - math.floor(n / 3) * 42)
    local c = UI.Accent(key)
    f.face = UI.Face(f, "BACKGROUND", 0)
    f.face:Set(c)
    f.text = UI.Text(f, "title", 13, UI.OnColor(c))
    f.text:SetPoint("CENTER")
    f.text:SetText((Core:GetAddonInfo(key) or {}).name or key)
    f.text:SetShadowColor(0, 0, 0, UI.OnColor(c)[1] > .5 and .9 or 0)
    n = n + 1
    row[n] = f
  end

  -- right: the colours with a meaning, and the type
  local right = UI.Pane(page)
  right:SetPoint("TOPLEFT", 460, -8)
  right:SetPoint("BOTTOMRIGHT", -14, 2)
  local y = -14
  local function line(role, size, c, words, gap)
    local t = UI.Text(right, role, size, c)
    t:SetPoint("TOPLEFT", 16, y)
    t:SetText(words)
    y = y - size - (gap or 8)
    return t
  end
  line("title", 24, C.gold, "Marcellus for titles", 10)
  line("title", 16, C.goldSoft, "A heading inside a page", 10)
  line("body", 14, C.text, "Alegreya Sans for text: the words people read.")
  line("bold", 14, C.text, "Its bold, for numbers and emphasis.")
  line("body", 13, C.muted, "Muted, for what explains.")
  line("body", 12, C.faint, "Faint, for what's hardly there.", 18)
  for _, d in ipairs({ { "good", "done, gained, ready, joined" }, { "bad", "failed, lost, refused, urgent" }, { "warn", "waiting, getting close, old" }, { "info", "a neutral notice" } }) do
    line("body", 14, C[d[1]], d[1]:gsub("^%l", string.upper) .. ": " .. d[2])
  end
  y = y - 14
  for _, d in ipairs({ { 60, "A slim bar", 5 }, { 25, "A taller one", 9 } }) do
    local label = line("body", 13, C.muted, d[2], 6)
    local bar = UI.Bar(right, nil, d[3])
    bar:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -6)
    bar:SetWidth(300)
    bar:SetProgress(d[1], 100)
    y = y - 22
  end
  page.colours = row
end

-------------------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------------------

-- Every add-on's mark in a row, the one whose accent is on lit. :Select(key).
local MARK, MARK_GAP = 28, 10
local function accentPicker(w, onPick)
  local bar = CreateFrame("Frame", nil, w.body)
  bar:SetHeight(MARK + 8)
  bar.buttons = {}
  local function paint()
    for _, b in ipairs(bar.buttons) do
      local on = b.key == bar.selected
      b.mark:SetAlpha((on or b.hover) and 1 or .55)
      b.ring:SetShown(on)
      local c = UI.Accent(b.key)
      b.ring:SetVertexColor(c[1], c[2], c[3], .9)
    end
  end
  for i, key in ipairs(w.accentKeys) do
    local b = CreateFrame("Button", nil, bar)
    b.key = key
    b:SetSize(MARK, MARK)
    b:SetPoint("LEFT", 6 + (i - 1) * (MARK + MARK_GAP), 0)
    b.mark = UI.Mark(b, key, MARK)
    b.mark:SetPoint("CENTER")
    b.ring = UI.Tex(b, "ARTWORK", 0)
    b.ring:SetTexture(UI.TEX.tabLine)
    b.ring:SetSize(MARK + 8, 2)
    b.ring:SetPoint("TOP", b, "BOTTOM", 0, -2)
    b:SetScript("OnEnter", function(self)
      self.hover = true
      paint()
      local info = Core:GetAddonInfo(key)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      local c = UI.AccentText(key)
      GameTooltip:AddLine(info and info.name or key, c[1], c[2], c[3])
      if info and info.role then GameTooltip:AddLine(info.role, C.muted[1], C.muted[2], C.muted[3]) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
      self.hover = false
      paint()
      GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function() bar:Select(key) end)
    bar.buttons[i] = b
  end
  function bar:Select(key)
    self.selected = key
    paint()
    onPick(key)
  end
  return bar
end

local PAGES = {
  { key = "kit", label = "Controls" }, { key = "parts", label = "Window parts", build = buildParts },
  { key = "lists", label = "Settings and lists", build = buildPages }, { key = "windows", label = "Windows and colours", build = buildWindows },
}

local function build()
  local w = UI.Window({ name = "NorgannonCoreGallery", addon = "core", title = "UI kit", sub = "NorgannonDB_Core " .. Core:Version(),
    width = 940, height = 700, footer = true })

  -- the accent: the suite's add-ons, its family, then any other that's running
  local keys, have = {}, {}
  local function add(key)
    if not have[key] then
      have[key] = true
      keys[#keys + 1] = key
    end
  end
  for _, info in ipairs(Core.SUITE) do add(info.key) end
  for _, info in ipairs(Core.FAMILY) do add(info.key) end
  if Core.MinimapButton and Core.MinimapButton.Keys then
    for _, key in ipairs(Core.MinimapButton:Keys()) do add(key) end
  end
  w.accentKeys = keys
  local tabs = accentPicker(w, function(key)
    w:SetAccent(key)
    w:SetTitle(Core:GetAddonInfo(key).name)
    if w.sample then w.sample:SetAccent(key) end
    if Core.db then Core.db.galleryAccent = key end
  end)
  tabs:SetPoint("TOPLEFT", 8, -4)
  tabs:SetPoint("TOPRIGHT", -8, -4)

  local left = buildControls(w, tabs)
  local list, search, column = buildBrowser(w, left)
  -- a page is built when it's first wanted
  local frames = {}
  w.frames = frames
  w.pages = UI.BottomTabs(w, PAGES, function(key)
    for _, def in ipairs(PAGES) do
      if def.key == key and def.build and not frames[key] then
        local page = CreateFrame("Frame", nil, w.body)
        page:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 0, -6)
        page:SetPoint("BOTTOMRIGHT", w.body, "BOTTOMRIGHT", 0, 8)
        frames[key] = page
        def.build(w, page)
      end
    end
    left:SetShown(key == "kit")
    column:SetShown(key == "kit")
    for k, page in pairs(frames) do page:SetShown(k == key) end
    w.footerText:SetText("")
    if key == "kit" then search.edit:GetScript("OnTextChanged")(search.edit) end
    if Core.db then Core.db.galleryPage = key end
  end)
  w.pages:Select("kit", true)
  w:AllowMinimize()

  w:HookScript("OnShow", function()
    local level = UnitLevel("player") or 1
    local parts = {}
    for _, d in ipairs({ -12, -6, 0, 3, 5 }) do
      local l = math.max(1, level + d)
      table.insert(parts, UI.Code(UI.Difficulty(l, level)) .. "Level " .. l .. "|r")
    end
    w.diff:SetText(table.concat(parts, "   "))
    -- the first time: fill the list by running the empty search
    if #list.items == 0 then search.edit:GetScript("OnTextChanged")(search.edit) end
    w:ShowLiveProgress()
  end)
  w.tabs, w.list, w.search = tabs, list, search
  -- open on the accent last chosen, Clairvoyance's by default (as in design/suite/index.html)
  local saved = Core.db and Core.db.galleryAccent
  tabs:Select(saved and Core:GetAddonInfo(saved) and saved or "clairvoyance")
  -- and on the page last open
  local page = Core.db and Core.db.galleryPage
  if page and page ~= "kit" then w.pages:Select(page) end
  return w
end

function Core:ShowGallery()
  gallery = gallery or build()
  gallery:Show()
  self.gallery = gallery
  return gallery
end
