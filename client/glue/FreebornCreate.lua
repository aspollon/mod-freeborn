-- Freeborn at character creation: people and class side by side (the model between them), then the looks, then
-- the way, the starting area and an optional roleplay sheet. Wraps CoA's own steps; nothing of CoA's file is replaced.
-- The choice reaches the world through CoA's NewCharacterSetupUtil (or the cvar "freebornChoice"); the Freeborn
-- add-on claims it at the first login.
local RACES_FOR_ALL = true -- @RACESFORALL@
local ROLEPLAY = true -- @ROLEPLAY@

local de = GetLocale() == "deDE"
local T = de and {
  people = "Volk und Klasse", peopleSub = "Jedes Volk, jede Klasse: wem du folgst, wählst du später",
  calling = "Wähle deine Klasse", way = "Dein Weg", waySub = "Wem du folgst und wo du beginnst",
  sheet = "Rollenspielbogen", sheetSub = "Freiwillig, im Spiel jederzeit änderbar (/rp edit)",
  next = "Weiter", create = "Erstellen",
  alliance = "Allianz", horde = "Horde", free = "Freeborn",
  normal = "Normaler Start", outcast = "Verstoßener",
  aText = "Du schließt dich der Allianz an. Sturmwind, Eisenschmiede, Darnassus und die Exodar sind deine Heimat, die Horde ist dein Feind.",
  hText = "Du schließt dich der Horde an. Orgrimmar, Donnerfels, Unterstadt und Silbermond sind deine Heimat, die Allianz ist dein Feind.",
  fText = "Du gehörst niemandem. Deine Heimat kennt dich, alle anderen Völker begegnen dir als Fremdem. Was du tust, entscheidet, wer dich willkommen heißt.",
  warn = "Verstoßen: Jedes Volk ist dir feindlich, Wachen greifen dich an, und außerhalb von Zufluchtsorten bist du immer für PvP markiert. Nur deine Taten gewinnen Vertrauen zurück.",
  start = "Wo beginnst du?", own = "Startgebiet deines Volkes",
  smart = "SmartGen: Die KI schreibt deinen Bogen beim ersten Betreten der Welt",
  smartNote = "Was du selbst einträgst, bleibt. Leere Felder füllt die KI. Gefällt dir ihr Vorschlag nicht, klickst du im Spiel noch einmal auf SmartGen.",
  TI = "Titel", AG = "Alter", HO = "Herkunft", PE = "Wesen", HI = "Geschichte",
  bridgeOk = "Deine Wahl wird beim ersten Betreten der Welt übernommen.",
  bridgeNo = "Dieser Client kann die Wahl nicht weitergeben: Sie wird beim ersten Betreten der Welt noch einmal abgefragt.",
  needWay = "Wähle zuerst einen Weg.", on = "An", off = "Aus",
} or {
  people = "People and class", peopleSub = "Any people, any class: whom you follow comes later",
  calling = "Choose your class", way = "Your way", waySub = "Whom you follow and where you begin",
  sheet = "Roleplay sheet", sheetSub = "Optional, changeable in the game at any time (/rp edit)",
  next = "Next", create = "Create",
  alliance = "Alliance", horde = "Horde", free = "Freeborn",
  normal = "Normal start", outcast = "Cast out",
  aText = "Join the Alliance. Stormwind, Ironforge, Darnassus and the Exodar are your home; the Horde is your enemy.",
  hText = "Join the Horde. Orgrimmar, Thunder Bluff, the Undercity and Silvermoon are your home; the Alliance is your enemy.",
  fText = "Belong to no one. Your homeland knows you, every other people meets you as a stranger. What you do decides who welcomes you.",
  warn = "Cast out: every people is hostile, guards attack on sight, and outside sanctuaries you are always open to PvP. Only your deeds can win trust back.",
  start = "Where do you begin?", own = "Your own people's starting area",
  smart = "SmartGen: the AI writes your sheet when you first enter the world",
  smartNote = "What you write yourself stays; the AI fills the empty fields. Don't like its draft? Click SmartGen again in the game.",
  TI = "Title", AG = "Age", HO = "Home", PE = "Manner", HI = "History",
  bridgeOk = "Your choice is taken over when you first enter the world.",
  bridgeNo = "This client cannot pass the choice on: you will be asked again when you first enter the world.",
  needWay = "Choose a way first.", on = "On", off = "Off",
}

-- starting areas by the race whose area it is
local START = {
  { race = 1, side = "A", name = de and "Nordhain (Wald von Elwynn)" or "Northshire (Elwynn Forest)" },
  { race = 3, side = "A", name = de and "Kaltschlucht (Dun Morogh)" or "Coldridge Valley (Dun Morogh)" },
  { race = 4, side = "A", name = de and "Schattenhain (Teldrassil)" or "Shadowglen (Teldrassil)" },
  { race = 11, side = "A", name = de and "Ammental (Azurmythosinsel)" or "Ammen Vale (Azuremyst Isle)" },
  { race = 2, side = "H", name = de and "Tal der Prüfungen (Durotar)" or "Valley of Trials (Durotar)" },
  { race = 5, side = "H", name = de and "Todesmal (Tirisfal)" or "Deathknell (Tirisfal Glades)" },
  { race = 6, side = "H", name = de and "Camp Narache (Mulgore)" or "Camp Narache (Mulgore)" },
  { race = 10, side = "H", name = de and "Insel der Sonnenwanderer (Immersangwald)" or "Sunstrider Isle (Eversong Woods)" },
}
local CVAR = "freebornChoice"

local FB = { extra = 0, way = nil, start = "normal", zone = nil, smart = true, bridge = nil }

local function Side()
  local ok, _, faction = pcall(GetFactionForRace, CharacterCreate.selectedRace)
  return (ok and faction == "Horde") and "H" or "A"
end

local function OwnZoneSide()
  for _, e in ipairs(START) do if e.race == CharacterCreate.selectedRace then return e.side end end
  return Side()
end

-- CoA's own glue-to-world store (NewCharacterSetupUtil, kept in the WTF folder per realm and name) only keeps
-- what was set once the creation succeeded; a cvar is the fallback for clients without it
local function Bridge()
  if NewCharacterSetupUtil and NewCharacterSetupUtil.SetPendingKeyValue then return true end
  if FB.bridge ~= nil then return FB.bridge end
  pcall(RegisterCVar, CVAR, "")
  local okSet = pcall(SetCVar, CVAR, "probe")
  local okGet, v = pcall(GetCVar, CVAR)
  FB.bridge = okSet and okGet and v == "probe"
  pcall(SetCVar, CVAR, "")
  return FB.bridge
end

-- ---------------------------------------------------------------- the panel for the two new steps
local panel = CreateFrame("Frame", "FreebornCreatePanel", CharacterCreate)
panel:SetSize(560, 520)
panel:SetPoint("CENTER", CharacterCreate, "CENTER", 0, 10)
panel:SetFrameStrata("HIGH")
panel:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
  tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
panel:EnableMouse(true)
panel:Hide()

-- only fonts and templates CoA's own create screen uses, so nothing here can be missing at the login screen
local function FS(parent, font, r, g, b)
  local t = parent:CreateFontString(nil, "ARTWORK")
  t:SetFontObject(_G[font] or GlueFontNormal)
  if r then t:SetTextColor(r, g, b) end
  return t
end

local head = FS(panel, "GlueFontNormal")
head:SetPoint("TOP", 0, -26)
local headSub = FS(panel, "GlueFontHighlightSmall")
headSub:SetPoint("TOP", head, "BOTTOM", 0, -6)

local function Btn(parent, text, w, x, y, onClick)
  local ok, b = pcall(CreateFrame, "Button", nil, parent, "CharCreateNavButtonTemplate")
  if not ok or not b then
    b = CreateFrame("Button", nil, parent)
    b:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    b:SetBackdropColor(0.25, 0.15, 0.06, 0.95)
    b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight", "ADD")
    local t = FS(b, "GlueFontNormalSmall")
    t:SetPoint("CENTER")
    b:SetFontString(t)
  end
  b:SetSize(w, 30)
  b:SetPoint("TOP", x, y)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

local function Mark(b, on)
  if on then b:LockHighlight() else b:UnlockHighlight() end
end

-- step 1: the way
local wayPage = CreateFrame("Frame", nil, panel)
wayPage:SetAllPoints(panel)
local wayButtons, startButtons, zoneButtons = {}, {}, {}
local desc = FS(wayPage, "GlueFontHighlightSmall")
desc:SetPoint("TOP", 0, -112)
desc:SetWidth(470)
local warn = FS(wayPage, "GlueFontHighlightSmall", 1, 0.3, 0.25)
warn:SetPoint("TOP", 0, -196)
warn:SetWidth(470)
warn:SetText(T.warn)
local zoneHead = FS(wayPage, "GlueFontNormal")
zoneHead:SetPoint("TOP", 0, -244)
zoneHead:SetText(T.start)
local bridgeLine = FS(wayPage, "GlueFontHighlightSmall", 0.6, 0.6, 0.6)
bridgeLine:SetPoint("BOTTOM", 0, 22)
bridgeLine:SetWidth(480)

local function Allowed(e)
  if FB.way == "free" then return true end
  return e.side == (FB.way == "alliance" and "A" or "H")
end

-- step 2: the sheet
local sheetPage = CreateFrame("Frame", nil, panel)
sheetPage:SetAllPoints(panel)
local boxes = {}
local smartBox
smartBox = Btn(sheetPage, "", 90, -205, -76, function() FB.smart = not FB.smart; smartBox:SetText(FB.smart and T.on or T.off) end)
local smartText = FS(sheetPage, "GlueFontNormalSmall")
smartText:SetPoint("TOPLEFT", 134, -82)
smartText:SetWidth(380)
smartText:SetJustifyH("LEFT")
smartText:SetText(T.smart)
local smartNote = FS(sheetPage, "GlueFontHighlightSmall", 0.6, 0.6, 0.6)
smartNote:SetPoint("TOPLEFT", 44, -114)
smartNote:SetWidth(470)
smartNote:SetJustifyH("LEFT")
smartNote:SetText(T.smartNote)
do
  local y = -158
  for _, f in ipairs({ { "TI", 80, 1 }, { "AG", 40, 1 }, { "HO", 80, 1 }, { "PE", 300, 2 }, { "HI", 600, 4 } }) do
    local code, max, lines = f[1], f[2], f[3]
    local label = FS(sheetPage, "GlueFontNormalSmall")
    label:SetPoint("TOPLEFT", 44, y - 6)
    label:SetText(T[code])
    local e = CreateFrame("EditBox", "FreebornCreateSheet" .. code, sheetPage)
    e:SetSize(360, 22 * lines)
    e:SetPoint("TOPLEFT", 150, y)
    e:SetFontObject(GlueEditBoxFont or GlueFontHighlightSmall)
    e:SetMultiLine(lines > 1)
    e:SetAutoFocus(false)
    e:SetMaxLetters(max)
    e:SetTextInsets(6, 6, 3, 3)
    e:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    e:SetBackdropColor(0, 0, 0, 0.7)
    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnTabPressed", function() e:ClearFocus() end)
    boxes[code] = e
    y = y - 22 * lines - 12
  end
end

local function RefreshWay()
  local side = Side()
  for key, b in pairs(wayButtons) do
    local open = key == "free" or RACES_FOR_ALL or (key == "alliance" and side == "A") or (key == "horde" and side == "H")
    if open then b:Enable() else b:Disable(); if FB.way == key then FB.way = nil end end
    Mark(b, key == FB.way)
  end
  desc:SetText(FB.way == "alliance" and T.aText or FB.way == "horde" and T.hText or FB.way == "free" and T.fText or T.needWay)
  local free = FB.way == "free"
  for key, b in pairs(startButtons) do
    b:SetShown(free)
    Mark(b, key == FB.start)
  end
  warn:SetShown(free and FB.start == "outcast")
  -- the own people's area only where the way may begin there; else that side's first area
  local ownOk = FB.way == "free" or not FB.way or OwnZoneSide() == (FB.way == "alliance" and "A" or "H")
  if FB.zone then
    local ok = false
    for _, e in ipairs(START) do if e.race == FB.zone and Allowed(e) then ok = true end end
    if not ok then FB.zone = nil end
  end
  local i = 0
  for _, zb in ipairs(zoneButtons) do zb:Hide() end
  local function place(entry, text)
    i = i + 1
    local zb = zoneButtons[i]
    zb:SetText(text)
    zb.entry = entry
    zb:ClearAllPoints()
    zb:SetPoint("TOP", wayPage, "TOP", ((i - 1) % 2 == 0) and -122 or 122, -270 - math.floor((i - 1) / 2) * 34)
    Mark(zb, FB.zone == entry)
    zb:Show()
  end
  if FB.way then
    if ownOk then place(nil, T.own) end
    for _, e in ipairs(START) do if Allowed(e) and e.race ~= CharacterCreate.selectedRace then place(e.race, e.name) end end
    if not ownOk and not FB.zone then
      for _, e in ipairs(START) do if Allowed(e) then FB.zone = e.race; break end end
      for _, zb in ipairs(zoneButtons) do Mark(zb, zb.entry == FB.zone) end
    end
  end
  bridgeLine:SetText(Bridge() and T.bridgeOk or T.bridgeNo)
end

wayButtons.alliance = Btn(wayPage, T.alliance, 150, -165, -70, function() FB.way = "alliance"; RefreshWay() end)
wayButtons.horde = Btn(wayPage, T.horde, 150, 0, -70, function() FB.way = "horde"; RefreshWay() end)
wayButtons.free = Btn(wayPage, T.free, 150, 165, -70, function() FB.way = "free"; RefreshWay() end)
startButtons.normal = Btn(wayPage, T.normal, 170, -95, -160, function() FB.start = "normal"; RefreshWay() end)
startButtons.outcast = Btn(wayPage, T.outcast, 170, 95, -160, function() FB.start = "outcast"; RefreshWay() end)
for i = 1, 10 do
  local zb = Btn(wayPage, "", 236, 0, 0, function(self) FB.zone = self.entry; RefreshWay() end)
  zb:Hide()
  zoneButtons[i] = zb
end

-- ---------------------------------------------------------------- CoA's pieces we hide while our steps show
local function CoaPieces(show)
  for _, f in ipairs({ CharCreateCustomizationFrame, CharCreatePreviewFrame, CharacterCreateNameEdit, CharacterCreateRandomName,
                       CustomizationBG, CharCreateRandomizeButton, CharacterCreateNavigationFrame }) do
    if f and not show then f:Hide() end
  end
end

local function ShowExtra()
  CoaPieces(false)
  panel:Show()
  if FB.extra == 1 then
    head:SetText(T.way); headSub:SetText(T.waySub)
    wayPage:Show(); sheetPage:Hide()
    RefreshWay()
    CharCreateOkayButton:SetText(ROLEPLAY and T.next or T.create)
  else
    head:SetText(T.sheet); headSub:SetText(T.sheetSub)
    wayPage:Hide(); sheetPage:Show()
    smartBox:SetText(FB.smart and T.on or T.off)
    CharCreateOkayButton:SetText(T.create)
  end
  CharCreateOkayButton:Enable()
end

local function Clean(s) return ((s or ""):gsub("[\t\r\n|]", " ")) end

local function Save()
  if not Bridge() then return end
  local way = FB.way == "free" and (FB.start == "outcast" and "outcast" or "free") or FB.way
  local name = CharacterCreateNameEdit and CharacterCreateNameEdit:GetText() or ""
  local parts = { "1", Clean(name), way, tostring(FB.zone or 0), FB.smart and "1" or "0" }
  for _, code in ipairs({ "TI", "AG", "HO", "PE", "HI" }) do parts[#parts + 1] = Clean(boxes[code]:GetText()) end
  local record = table.concat(parts, "\t")
  if NewCharacterSetupUtil and NewCharacterSetupUtil.SetPendingKeyValue then
    NewCharacterSetupUtil.SetPendingKeyValue("freeborn", record)
  else
    pcall(SetCVar, CVAR, record)
  end
end

-- ---------------------------------------------------------------- people and class side by side
-- CoA's own race and class buttons are moved, not copied: their clicks, icons, tooltips and rules stay CoA's.
-- People on the left (by family, with search and pages), classes on the right, the model in the middle.
local NEUTRAL_SCENE = "HUMAN" -- one scene for every people; the human one is the most neutral of the given ones
local COLS, ROWS, SCALE = 5, 8, 0.6
local FAMILIES = {
  { key = "elves", de = "Elfen", en = "Elves", pat = { "elf", "nightborne", "naga" } },
  { key = "trolls", de = "Trolle", en = "Trolls", pat = { "troll" } },
  { key = "orcs", de = "Orcs & Oger", en = "Orcs & ogres", pat = { "orc", "ogre", "mag'har", "goblin" } },
  { key = "dwarves", de = "Zwerge & Gnome", en = "Dwarves & gnomes", pat = { "dwarf", "gnome", "earthen", "dark iron" } },
  { key = "dead", de = "Untote", en = "Undead", pat = { "undead", "scourge", "skeleton", "forsaken", "forgotten", "lich", "san'layn" } },
  { key = "beasts", de = "Tiervölker", en = "Beastfolk", pat = { "tauren", "taunka", "worgen", "vulpera", "pandaren", "furbolg",
    "tuskarr", "murloc", "wolvar", "gnoll", "kobold", "grummle", "hozen", "jinyu", "saurok", "arakkoa", "centaur", "harpy" } },
  { key = "men", de = "Menschen", en = "Humans", pat = { "human", "kul tiran", "vrykul", "gilnean" } },
  { key = "draenei", de = "Draenei", en = "Draenei", pat = { "draenei", "broken", "eredar", "lightforged" } },
}

local function Panel(name, point, x)
  local f = CreateFrame("Frame", name, CharacterCreate)
  f:SetSize(350, 590)
  f:SetPoint(point, CharacterCreate, point, x, -64)
  f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
  f:Hide()
  local h = FS(f, "GlueFontNormal")
  h:SetPoint("TOP", 0, -20)
  f.head = h
  return f
end
local peoplePanel = Panel("FreebornPeoplePanel", "TOPLEFT", 16)
local classPanel = Panel("FreebornClassPanel", "TOPRIGHT", -16)
peoplePanel.head:SetText(de and "Volk" or "People")
classPanel.head:SetText(de and "Klasse" or "Class")

local UI = { family = "all", page = 1, search = "", english = {} }

local function FamilyOf(i)
  local n = (UI.english[i] or ""):lower()
  for _, fam in ipairs(FAMILIES) do
    for _, pat in ipairs(fam.pat) do if n:find(pat, 1, true) then return fam.key end end
  end
  return "other"
end

local tabs, layoutPeople = {}, nil
local function Tab(key, text, idx)
  local b = Btn(peoplePanel, text, 104, 0, 0, function() UI.family, UI.page = key, 1; layoutPeople() end)
  b:SetHeight(22)
  b:ClearAllPoints()
  b:SetPoint("TOP", peoplePanel, "TOP", ((idx - 1) % 3 - 1) * 108, -44 - math.floor((idx - 1) / 3) * 24)
  tabs[key] = b
  return b
end
Tab("all", de and "Alle" or "All", 1)
for n, fam in ipairs(FAMILIES) do Tab(fam.key, de and fam.de or fam.en, n + 1) end
Tab("other", de and "Weitere" or "Others", #FAMILIES + 2)

local search = CreateFrame("EditBox", "FreebornPeopleSearch", peoplePanel)
search:SetSize(170, 22)
search:SetPoint("BOTTOM", 0, 20)
search:SetFontObject(GlueEditBoxFont or GlueFontHighlightSmall)
search:SetAutoFocus(false)
search:SetTextInsets(6, 6, 3, 3)
search:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
search:SetBackdropColor(0, 0, 0, 0.7)
search:SetScript("OnTextChanged", function(self) UI.search, UI.page = (self:GetText() or ""):lower(), 1; if layoutPeople then layoutPeople() end end)
search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
local searchLabel = FS(peoplePanel, "GlueFontHighlightSmall", 0.7, 0.7, 0.7)
searchLabel:SetPoint("BOTTOM", search, "TOP", 0, 2)
searchLabel:SetText(de and "Suche" or "Search")
local prevPage = Btn(peoplePanel, "<", 30, -120, 0, function() UI.page = math.max(1, UI.page - 1); layoutPeople() end)
local nextPage = Btn(peoplePanel, ">", 30, 120, 0, function() UI.page = UI.page + 1; layoutPeople() end)
for _, b in ipairs({ prevPage, nextPage }) do b:SetHeight(22); b:ClearAllPoints() end
prevPage:SetPoint("RIGHT", search, "LEFT", -10, 0)
nextPage:SetPoint("LEFT", search, "RIGHT", 10, 0)
local pageText = FS(peoplePanel, "GlueFontHighlightSmall", 0.7, 0.7, 0.7)
pageText:SetPoint("BOTTOM", 0, 6)

local function UnderIcon(button)
  local t = button.Text
  if not t then return end
  t:ClearAllPoints()
  t:SetPoint("TOP", button, "BOTTOM", 0, -2)
  t:SetWidth(110)
  t:SetJustifyH("CENTER")
  if button.Shadow then button.Shadow:Hide() end
end

layoutPeople = function()
  if not CharacterCreate.numRaces then return end
  UI.english = {}
  local list = { GetAvailableRaces() }
  for k = 1, #list, 3 do UI.english[(k + 2) / 3] = list[k + 1] or list[k] or "" end
  local shown, used = {}, {}
  for i = 1, CharacterCreate.numRaces do
    local b = _G["CharCreateRaceButton" .. i]
    if b and not b.coaUserHidden then
      used[FamilyOf(i)] = true
      local name = (b.Text and b.Text:GetText() or ""):lower()
      local fits = (UI.family == "all" or FamilyOf(i) == UI.family) and (UI.search == "" or name:find(UI.search, 1, true))
      if fits then shown[#shown + 1] = b else b:Hide() end
    end
  end
  for key, t in pairs(tabs) do
    t:SetShown(key == "all" or used[key])
    Mark(t, key == UI.family)
  end
  local per = COLS * ROWS
  local pages = math.max(1, math.ceil(#shown / per))
  UI.page = math.min(UI.page, pages)
  for n, b in ipairs(shown) do
    local k = n - 1 - (UI.page - 1) * per
    if k < 0 or k >= per then
      b:Hide()
    else
      b:SetParent(peoplePanel)
      b:SetScale(SCALE)
      b:ClearAllPoints()
      local col, row = k % COLS, math.floor(k / COLS)
      b:SetPoint("TOP", peoplePanel, "TOP", ((col - (COLS - 1) / 2) * 64) / SCALE, (-124 - row * 54) / SCALE)
      UnderIcon(b)
      b:Show()
    end
  end
  prevPage:SetShown(UI.page > 1)
  nextPage:SetShown(UI.page < pages)
  pageText:SetText(pages > 1 and ((de and "Seite " or "Page ") .. UI.page .. "/" .. pages) or "")
end

local function LayoutClasses()
  local pool = CharacterCreate.classButtonPool
  if not pool or CharacterCreate.classGuideActive then return end
  local list = {}
  for b in pool:EnumerateActive() do list[#list + 1] = b end
  table.sort(list, function(a, b) return (a.layoutIndex or 0) < (b.layoutIndex or 0) end)
  for n, b in ipairs(list) do
    local k = n - 1
    b:SetParent(classPanel)
    b:SetScale(SCALE)
    b:ClearAllPoints()
    b:SetPoint("TOP", classPanel, "TOP", (((k % 3) - 1) * 104) / SCALE, (-56 - math.floor(k / 3) * 66) / SCALE)
    UnderIcon(b)
    b:Show()
  end
  if CharCreateSwapClassesButton then
    CharCreateSwapClassesButton:SetParent(classPanel)
    CharCreateSwapClassesButton:ClearAllPoints()
    CharCreateSwapClassesButton:SetPoint("BOTTOM", classPanel, "BOTTOM", 0, 20)
  end
end

local function Wrap(name, after)
  local orig = _G[name]
  if type(orig) ~= "function" then return end
  _G[name] = function(...)
    local r = { orig(...) }
    pcall(after)
    return unpack(r)
  end
end
Wrap("CharacterCreate_LayoutRaceButtons", function() layoutPeople() end)
Wrap("CharacterCreate_ShowCoAClasses", LayoutClasses)
Wrap("CharacterCreate_ShowRegularClasses", LayoutClasses)

local origBackground = SetBackgroundModel
function SetBackgroundModel(frame, scene, ...)
  if frame == CharacterCreate and NEUTRAL_SCENE then scene = NEUTRAL_SCENE end
  return origBackground(frame, scene, ...)
end

-- ---------------------------------------------------------------- the steps
local function Plain() return not CharacterCreate.classGuideActive and not PAID_SERVICE_TYPE end

local origLoad = CharacterCreate_LoadStep
function CharacterCreate_LoadStep(...)
  origLoad(...)
  if FB.extra > 0 then peoplePanel:Hide(); classPanel:Hide(); ShowExtra(); return end
  panel:Hide()
  local here = CharacterCreateFrame.state == Enum.CharCreateSteps.ClassRace and Plain()
  peoplePanel:SetShown(here)
  classPanel:SetShown(here)
  if not here then return end
  -- CoA's own frames keep only what we do not move: banners, side logos and headings go
  for _, f in ipairs({ CustomizationLogoAlliance, CustomizationTextAlliance, CustomizationLogoHorde, CustomizationTextHorde,
                       CharCreateCustomizationFrameBanner }) do
    if f then f:Hide() end
  end
  CharacterCreateFrame.StepName:Show()
  CharacterCreateFrame.StepSubText:Show()
  CharacterCreateFrame.StepName:SetText(T.people)
  CharacterCreateFrame.StepSubText:SetText(T.peopleSub)
  pcall(layoutPeople)
  pcall(LayoutClasses)
end

local origForward = CharacterCreate_Forward
function CharacterCreate_Forward(...)
  if Plain() and FB.extra == 0 and CharacterCreateFrame.state ~= Enum.CharCreateSteps.ClassRace
     and not CharacterCreateNavigationFrame:GetNextIndex() then
    PlaySound("gsCharacterSelectionCreateNew")
    FB.extra = 1
    ShowExtra()
    return
  end
  if FB.extra == 1 then
    if not FB.way then desc:SetText(T.needWay); return end
    PlaySound("gsCharacterSelectionCreateNew")
    -- the sheet lives in AFK Roleplay (mod-ollama-chat); without it the way step is the last
    if not ROLEPLAY then
      FB.smart = false
      Save()
      FB.extra = 0
      panel:Hide()
      CharacterCreate_Finish()
      return
    end
    FB.extra = 2
    ShowExtra()
    return
  end
  if FB.extra == 2 then
    Save()
    FB.extra = 0
    panel:Hide()
    CharacterCreate_Finish()
    return
  end
  return origForward(...)
end

local origBack = CharacterCreate_Back
function CharacterCreate_Back(...)
  if FB.extra > 0 then
    PlaySound("gsCharacterCreationCancel")
    FB.extra = FB.extra - 1
    if FB.extra == 0 then panel:Hide(); CharacterCreate_LoadStep() else ShowExtra() end
    return
  end
  return origBack(...)
end

CharacterCreate:HookScript("OnShow", function()
  FB.extra, FB.way, FB.start, FB.zone, FB.smart = 0, nil, "normal", nil, true
  for _, e in pairs(boxes) do e:SetText("") end
  panel:Hide()
  if CharacterCreateFrame.state == Enum.CharCreateSteps.ClassRace then pcall(CharacterCreate_LoadStep) end
end)
