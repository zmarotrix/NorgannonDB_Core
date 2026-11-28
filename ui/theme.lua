-- Design tokens (the same values as design/suite/suite.css) and fonts.
-- Fonts: Marcellus for titles, Alegreya Sans for text (SIL OFL, media/fonts). Marcellus has
-- Latin only and Alegreya Sans adds Cyrillic, so ruRU titles use Alegreya Sans and the CJK
-- locales use the game's own fonts throughout. Elsewhere each font is a family whose other
-- members are the game's Korean and Chinese fonts, for players' names in those alphabets.

local Core = NorgannonCore
local UI = {}
Core.UI = UI

local MEDIA = "Interface\\AddOns\\NorgannonDB_Core\\media\\"
UI.MEDIA = MEDIA
UI.TEX = {
  circle = MEDIA .. "ui\\circle", glow = MEDIA .. "ui\\glow", rivet = MEDIA .. "ui\\rivet",
  search = MEDIA .. "ui\\search", close = MEDIA .. "ui\\close", check = MEDIA .. "ui\\check",
  chevron = MEDIA .. "ui\\chevron", db = MEDIA .. "ui\\db", white = "Interface\\Buttons\\WHITE8X8",
  pin = MEDIA .. "ui\\pin", pinDiamond = MEDIA .. "ui\\pin-diamond", ring = MEDIA .. "ui\\ring",
  arrow = MEDIA .. "ui\\arrow", exclaim = MEDIA .. "ui\\exclaim", question = MEDIA .. "ui\\question",
  round = MEDIA .. "ui\\round", roundLine = MEDIA .. "ui\\round-line",
  viewDetailed = MEDIA .. "ui\\view-detailed", viewCompact = MEDIA .. "ui\\view-compact",
  gear = MEDIA .. "ui\\gear",
  -- the controls' art (tools/brand/build_controls.py), each twice its size on screen
  switchWell = MEDIA .. "ui\\switch-well", switchFill = MEDIA .. "ui\\switch-fill", switchGlow = MEDIA .. "ui\\switch-glow",
  knob = MEDIA .. "ui\\knob", dot = MEDIA .. "ui\\dot", field = MEDIA .. "ui\\field", line = MEDIA .. "ui\\line",
  halo = MEDIA .. "ui\\halo", fill = MEDIA .. "ui\\fill", face = MEDIA .. "ui\\face",
  pillFill = MEDIA .. "ui\\pill-fill", pillFace = MEDIA .. "ui\\pill-face", pillWell = MEDIA .. "ui\\pill-well",
  pillLine = MEDIA .. "ui\\pill-line", well = MEDIA .. "ui\\well", disc16 = MEDIA .. "ui\\disc16", disc8 = MEDIA .. "ui\\disc8",
  tabGlow = MEDIA .. "ui\\tab-glow", tabLine = MEDIA .. "ui\\tab-line",
  sheen = MEDIA .. "ui\\sheen", shadow = MEDIA .. "ui\\shadow", shadowRing = MEDIA .. "ui\\shadow-ring",
  star = MEDIA .. "ui\\star",
  sideFill = MEDIA .. "ui\\side-fill", sideFace = MEDIA .. "ui\\side-face", sideRim = MEDIA .. "ui\\side-rim",   -- build_sidetabs.py
  sideGlow = MEDIA .. "ui\\side-glow", sideSeam = MEDIA .. "ui\\side-seam", sideMark = MEDIA .. "ui\\side-mark",
  bottomFill = MEDIA .. "ui\\bottom-fill", bottomFace = MEDIA .. "ui\\bottom-face", bottomRim = MEDIA .. "ui\\bottom-rim",   -- build_parts.py
  bottomSeam = MEDIA .. "ui\\bottom-seam", iconRim = MEDIA .. "ui\\icon-rim", grip = MEDIA .. "ui\\grip",
  iconRing = MEDIA .. "ui\\icon-ring", markRing = MEDIA .. "ui\\mark-ring",
  loadRing = MEDIA .. "ui\\load-ring",
  iconMask = MEDIA .. "ui\\icon-mask", iconFrame = MEDIA .. "ui\\icon-frame",
  sword = MEDIA .. "ui\\sword", bag = MEDIA .. "ui\\bag",
}

---{r, g, b, a} from "rrggbb".
local function hex(s, a)
  return { tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255, tonumber(s:sub(5, 6), 16) / 255, a or 1 }
end
UI.Hex = hex

UI.C = {
  void = hex("050403"), stone = hex("17130e"), stone2 = hex("1f1912"), inset = hex("0d0a07"),
  line = hex("3d3220"), lineStrong = hex("5c4a2c"), frameGold = hex("9c7a3c"), frameDark = hex("2b1f10"),
  parch = hex("ead9ae"), parchInk = hex("3a250f"),
  gold = hex("ffd100"), goldSoft = hex("e7c66c"), text = hex("f0ead8"), muted = hex("a8a08a"), faint = hex("6e6552"),
  black = hex("000000"),
  -- quest difficulty, the game's own scale
  trivial = hex("8a8a8a"), easy = hex("40bf40"), fair = hex("ffd100"), hard = hex("ff8040"), impossible = hex("ff2a2a"),
  -- buttons
  redTop = hex("b0261d"), redBottom = hex("5c0d09"), redBorder = hex("e0b049"),
  quietTop = hex("3b302a"), quietBottom = hex("1d1714"), quietBorder = hex("8a7344"), quietText = hex("d8c79a"),
  -- the empty part of bars, sliders and switches
  track = { .165, .137, .102, 1 },
  -- states (1.20): the values the suite's add-ons already agreed on. Use these, never your own reds and greens
  good = hex("8fe08f"),   -- done, gained, ready, joined
  bad = hex("ff9478"),    -- failed, lost, refused, urgent
  warn = hex("e7b04f"),   -- waiting, getting close, old
  info = hex("9fd0ff"),   -- a neutral notice
}
-- click hints in tooltips ("Click: open"): muted reads on the tooltip's dark ground; faint is too dim for words (1.20)
UI.C.hint = UI.C.muted

---|cffrrggbb for a state: UI.State("good") .. "Ready|r".
function UI.State(name)
  return UI.Code(UI.C[name] or UI.C.text)
end

---The accent colour of a suite addon, by key (gold for anything unknown).
function UI.Accent(key)
  local info = key and Core:GetAddonInfo(key)
  return info and hex(info.accent) or UI.C.goldSoft
end

local function luminance(c)
  local function lin(v) return v <= .03928 and v / 12.92 or ((v + .055) / 1.055) ^ 2.4 end
  return .2126 * lin(c[1]) + .7152 * lin(c[2]) + .0722 * lin(c[3])
end

---The contrast ratio of two colours (1 to 21); text wants 4.5 or more.
function UI.Contrast(a, b)
  local la, lb = luminance(a), luminance(b)
  if la < lb then la, lb = lb, la end
  return (la + .05) / (lb + .05)
end

---An add-on's accent for text (1.20): the accent itself, lightened just enough to read on the window's stone when it is
---too dark for small text (Bulwark's blue). Use UI.Accent for marks, bars and fills.
function UI.AccentText(key)
  return UI.Readable(UI.Accent(key))
end

---White or near-black, whichever reads better on a colour (1.31): the label of a filled accent button.
function UI.OnColor(c)
  local dark, light = { .06, .05, .04, 1 }, { 1, 1, 1, 1 }
  return UI.Contrast(c, dark) >= UI.Contrast(c, light) and dark or light
end

---A colour lightened just enough to read as small text on the window's stone (1.31).
function UI.Readable(c)
  local t = 0
  local out = c
  while UI.Contrast(out, UI.C.stone) < 4.5 and t < 1 do
    t = t + .05
    out = UI.Mix(c, { 1, 1, 1, c[4] or 1 }, t)
  end
  return out
end

---Mix two colours: t = 0 gives a, 1 gives b.
function UI.Mix(a, b, t)
  local alphaA, alphaB = a[4] or 1, b[4] or 1
  return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, alphaA + (alphaB - alphaA) * t }
end

---|cffrrggbb colour code for a colour table.
function UI.Code(c)
  return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + .5), math.floor(c[2] * 255 + .5), math.floor(c[3] * 255 + .5))
end

-------------------------------------------------------------------------------------------
-- Fonts
-------------------------------------------------------------------------------------------

local locale = GetLocale()
local CJK = locale == "koKR" or locale == "zhCN" or locale == "zhTW"
local FILES = {
  title = MEDIA .. "fonts\\Marcellus-Regular.ttf",
  body = MEDIA .. "fonts\\AlegreyaSans-Regular.ttf",
  bold = MEDIA .. "fonts\\AlegreyaSans-Bold.ttf",
}
if locale == "ruRU" then FILES.title = FILES.bold end
if CJK then
  local game = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
  FILES = { title = game, body = game, bold = game }
end
UI.FONT_FILES = FILES
-- players' names can be Korean, Chinese or Cyrillic whatever the client's language. Our fonts have Latin (Alegreya Sans
-- adds Cyrillic, Marcellus doesn't), so each font is a family with the game's own fonts for the rest.
local FALLBACK = {   -- alphabet, file, bold file
  { "russian", FILES.body, FILES.bold },
  { "korean", "Fonts\\2002.TTF", "Fonts\\2002B.TTF" },
  { "simplifiedchinese", "Fonts\\ARKai_T.ttf" },
  { "traditionalchinese", "Fonts\\bLEI00D.ttf" },
}

local fonts = {}
local serial = 0

---A shared font object: role "title", "body" or "bold", size in points, optional flags.
function UI.Font(role, size, flags)
  local key = role .. size .. (flags or "")
  local font = fonts[key]
  if font then return font end
  serial = serial + 1
  local file = FILES[role] or FILES.body
  -- a family, so names in other scripts draw: the game fills each letter our font lacks from its member for that alphabet
  local createFamily = rawget(_G, "CreateFontFamily")   -- read raw: a client without it just keeps the one font
  if not CJK and createFamily then
    local members = { { alphabet = "roman", file = file, height = size, flags = flags or "" } }
    for _, f in ipairs(FALLBACK) do
      members[#members + 1] = { alphabet = f[1], file = ((role == "bold" or (role == "title" and f[1] == "russian")) and f[3]) or f[2], height = size, flags = flags or "" }
    end
    local ok, family = pcall(createFamily, "NorgannonCoreFont" .. serial, members)
    if ok and family then font = family end
  end
  if not font then
    font = CreateFont("NorgannonCoreFont" .. serial .. "b")
    font:SetFont(file, size, flags or "")
  end
  font:SetShadowOffset(1, -1)
  font:SetShadowColor(0, 0, 0, .9)
  fonts[key] = font
  return font
end

---A FontString in a role and colour: UI.Text(parent, "body", 13, UI.C.muted).
function UI.Text(parent, role, size, color, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFontObject(UI.Font(role, size))
  local c = color or UI.C.text
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  return fs
end

local GLOW_RINGS = { { 1, .42 }, { 2, .14 } }   -- radius, opacity of each copy
-- the eight compass directions (.71 = cos 45 degrees, so the diagonals sit at the same radius)
local GLOW_DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { .71, .71 }, { -.71, .71 }, { .71, -.71 }, { -.71, -.71 } }

---A soft outer glow behind a FontString (default black): faint copies of the text in two rings,
---1 px out and 2 px out, drawn under it. They follow the text, font and visibility of the
---original. Turns the FontString's own drop shadow off. Returns the copies.
function UI.Glow(fs, color, strength)
  if fs.glow then return fs.glow end
  local c = color or UI.C.black
  local parent = fs:GetParent()
  local copies = {}
  for _, ring in ipairs(GLOW_RINGS) do
    for _, d in ipairs(GLOW_DIRS) do
      local g = parent:CreateFontString(nil, "ARTWORK")
      g:SetFontObject(fs:GetFontObject())
      g:SetJustifyH(fs:GetJustifyH())
      g:SetWordWrap(false)
      g:SetShadowOffset(0, 0)
      g:SetTextColor(c[1], c[2], c[3], ring[2] * (strength or 1))
      g:SetPoint("CENTER", fs, "CENTER", d[1] * ring[1], d[2] * ring[1])
      copies[#copies + 1] = g
    end
  end
  fs:SetShadowOffset(0, 0)
  fs.glow = copies
  hooksecurefunc(fs, "SetText", function(_, text) for _, g in ipairs(copies) do g:SetText(text) end end)
  hooksecurefunc(fs, "SetFontObject", function(_, font) for _, g in ipairs(copies) do g:SetFontObject(font) end end)
  hooksecurefunc(fs, "Show", function() for _, g in ipairs(copies) do g:Show() end end)
  hooksecurefunc(fs, "Hide", function() for _, g in ipairs(copies) do g:Hide() end end)
  hooksecurefunc(fs, "SetShown", function(_, on) for _, g in ipairs(copies) do g:SetShown(on) end end)
  local text = fs:GetText()
  if text then for _, g in ipairs(copies) do g:SetText(text) end end
  return copies
end

-------------------------------------------------------------------------------------------
-- Quest difficulty colour, the game's rules
-------------------------------------------------------------------------------------------

-- The game's own colour classes (QuestDifficultyColors keys) mapped to our palette.
local GAME_CLASSES = { impossible = "impossible", verydifficult = "hard", difficult = "fair", standard = "easy", trivial = "trivial" }

-- Asks the client, so we match the quest log exactly (Forever's rules may differ from Era's).
local function gameDifficulty(level)
  if not (GetQuestDifficultyColor and QuestDifficultyColors) then return end
  local ok, c = pcall(GetQuestDifficultyColor, level)
  if not ok or type(c) ~= "table" or Core.IsSecret(c) then return end
  for key, ours in pairs(GAME_CLASSES) do
    local g = QuestDifficultyColors[key]
    if g == c or (g and g.r == c.r and g.g == c.g and g.b == c.b) then return UI.C[ours] end
  end
end

-- Classic rules, for clients without the API (and the offline harness).
-- how many levels below the player a quest stays green
local function greenRange(level)
  if level <= 5 then return 5 end
  if level <= 39 then return 5 + math.floor(level / 10) end
  return 1 + math.floor(level / 5)
end

---Colour for content of a level, as the game colours quests for the player.
---playerLevel is only used when the client can't tell us (it always rates the player).
function UI.Difficulty(level, playerLevel)
  if not level or level <= 0 then return UI.C.muted end
  local game = playerLevel == UnitLevel("player") and gameDifficulty(level)
  if game then return game end
  local diff = level - playerLevel
  if diff >= 5 then return UI.C.impossible end
  if diff >= 3 then return UI.C.hard end
  if diff >= -2 then return UI.C.fair end
  if -diff <= greenRange(playerLevel) then return UI.C.easy end
  return UI.C.trivial
end
