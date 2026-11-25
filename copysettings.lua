-- Settings from another character (1.37), for add-ons whose settings belong to each character.
--
-- The game loads only the logged-in character's own saved variables, so another character's settings can't be read
-- from where they're kept. Instead, each character leaves a copy in the add-on's account-wide saved variable when it logs
-- out (and when it logs in), under its GUID. Welcome screens and settings pages offer those copies.
--
--   Core:ShareSettings("clairvoyance", {
--     store = function() return ClairvoyanceDB end,      -- the account's table; copies go in its `characters`
--     get = function() return { settings = CV.db } end,  -- this character's settings, plain values and tables
--   })
--   local pick = UI.CopyFrom(parent, "clairvoyance", function(record) ... record.data ... end)
--   list:CopyFrom("clairvoyance", desc, function(record) ... end)     -- a settings row, which asks first

local Core = NorgannonCore
local UI = Core.UI
local C = UI.C

local MAX_KEPT = 40
local shared = {}
local Copy = {}
Core.CharSettings = Copy

local function plain(v, depth)
  if Core.IsSecret and Core.IsSecret(v) then return nil end
  local kind = type(v)
  if kind == "table" then
    depth = depth or 0
    if depth > 12 then return nil end
    local out = {}
    for k, x in pairs(v) do
      if type(k) == "string" or type(k) == "number" then out[k] = plain(x, depth + 1) end
    end
    return out
  end
  if kind == "string" or kind == "number" or kind == "boolean" then return v end
end

local function kept(key, make)
  local spec = shared[key]
  local db = spec and spec.store()
  if type(db) ~= "table" then return nil end
  if type(db.characters) ~= "table" then
    if not make then return nil end
    db.characters = {}
  end
  return db.characters
end

---Shares this character's settings for `key` with the account's other characters (see the top of the file).
function Core:ShareSettings(key, spec) shared[key] = spec end

---Leaves this character's copy. Runs at login and logout; an add-on needn't call it.
function Copy:Save(key)
  local me, all = Core.Character.Key(), kept(key, true)
  if not (me and all) then return false end
  local data = plain(shared[key].get())
  if type(data) ~= "table" then return false end
  local _, class = UnitClass("player")
  all[me] = { name = UnitName("player"), class = class, level = UnitLevel("player"), at = time(), data = data }
  local order = {}
  for guid, r in pairs(all) do order[#order + 1] = { guid, type(r) == "table" and tonumber(r.at) or 0 } end
  table.sort(order, function(a, b) return a[2] > b[2] end)
  for i = MAX_KEPT + 1, #order do
    if order[i][1] ~= me then all[order[i][1]] = nil end
  end
  return true
end

---The account's other characters with settings to copy, last played first: { guid, name, class, level, at, data }.
---data is a copy of its own.
function Copy:Others(key)
  local out, me = {}, Core.Character.Key()
  for guid, r in pairs(kept(key) or {}) do
    if guid ~= me and type(r) == "table" and type(r.data) == "table" and type(r.name) == "string" then
      out[#out + 1] = { guid = guid, name = r.name, class = r.class, level = tonumber(r.level), at = tonumber(r.at) or 0,
        data = plain(r.data) }
    end
  end
  table.sort(out, function(a, b)
    if a.at ~= b.at then return a.at > b.at end
    return tostring(a.guid) < tostring(b.guid)
  end)
  return out
end

---"Kuma, level 22", with the name in its class colour.
function Copy.Label(r)
  local name = r.name
  local colors = rawget(_G, "RAID_CLASS_COLORS")
  local c = colors and r.class and colors[r.class]
  if c and c.r then name = UI.Code({ c.r, c.g, c.b }) .. name .. "|r" end
  return (r.level and r.level > 0) and (name .. ", level " .. r.level) or name
end

local function saveAll()
  for key in pairs(shared) do Core.SafeCall(function() Copy:Save(key) end) end
end
Core:On("PLAYER_LOGOUT", "core.copysettings", saveAll)
-- a crash saves nothing at logout, so each login leaves a copy too
Core:OnLogin(function() C_Timer.After(5, saveAll) end)

-------------------------------------------------------------------------------------------
-- Widgets
-------------------------------------------------------------------------------------------

---A dropdown of the other characters: UI.CopyFrom(parent, key, onPick(record)). :Reload() reads them again and goes back
---to nothing picked; call it when its window opens. With none to offer it's greyed, and its tooltip says why.
function UI.CopyFrom(parent, key, onPick)
  local byGuid = {}
  local d = UI.Dropdown(parent, {}, function(guid)
    local r = byGuid[guid]
    if r then onPick(r) end
  end)
  d:SetWidth(190)
  function d:Reload()
    byGuid = {}
    local options, others = {}, Copy:Others(key)
    for i, r in ipairs(others) do
      byGuid[r.guid] = r
      options[i] = { r.guid, Copy.Label(r) }
    end
    self.options, self.count = options, #others
    self.value = ""
    self.label:SetText(#others > 0 and "Another character" or "No other characters yet")
    local c = #others > 0 and C.text or C.faint
    self.label:SetTextColor(c[1], c[2], c[3])
    self.chevron:SetShown(#others > 0)
  end
  d:SetScript("OnClick", function(self)
    if (self.count or 0) > 0 then UI.ToggleOptions(self) end
  end)
  d:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Copy from another character", 1, 1, 1)
    GameTooltip:AddLine((self.count or 0) > 0 and "Starts from that character's settings. Theirs don't change."
      or "Your other characters are listed here once each has logged in with this version.", nil, nil, nil, true)
    GameTooltip:Show()
  end)
  d:HookScript("OnLeave", function() GameTooltip:Hide() end)
  d:Reload()
  return d
end

StaticPopupDialogs["NORGANNON_COPY_SETTINGS"] = {
  text = "Use %s's settings on this character? They replace the ones it has now.",
  button1 = "Use them", button2 = "Cancel",
  OnAccept = function(_, data) if data then data() end end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

---Asks, then runs fn().
function Copy.Ask(record, fn)
  StaticPopup_Show("NORGANNON_COPY_SETTINGS", record.name, nil, fn)
end
