-- Freeborn at character creation: every people left, the classes right, the model between; then the looks, the way,
-- the starting area and an optional roleplay sheet. Wraps CoA's own steps; nothing of CoA's file is replaced.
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
  start = "Wo beginnst du?", own = "Volksstandard (vom Server festgelegt)",
  smart = "SmartGen: Die KI schreibt deinen Bogen beim ersten Betreten der Welt",
  smartLive = "SmartGen: Die KI schreibt dir jetzt einen Bogen. Ändere ihn nach Belieben; er wird mit deinem Charakter gespeichert",
  smartBusy = "Die KI schreibt ...", smartFailed = "Die KI hat gerade keinen Bogen geschafft. Noch einmal?", smartOff = "Der Server schreibt keine Bögen (Ollama-Chat aus).",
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
  start = "Where do you begin?", own = "People's default (set by the server)",
  smart = "SmartGen: the AI writes your sheet when you first enter the world",
  smartLive = "SmartGen: the AI writes you a sheet now. Change it as you like; it is saved with your character",
  smartBusy = "The AI is writing ...", smartFailed = "The AI could not write a sheet just now. Again?", smartOff = "The server writes no sheets (Ollama chat off).",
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

-- CoA's selectedRace is the button's place in the list, not the race: the race id is the button's own or its name's
local function RaceID()
  local i = CharacterCreate.selectedRace or 0
  local b = _G["CharCreateRaceButton" .. i]
  local name = b and b.Text and b.Text:GetText()
  local ids = name and CHAR_CREATE_RACE_IDS and CHAR_CREATE_RACE_IDS[name]
  return (b and b.bonusRaceID) or (ids and ids[1]) or i
end

local function Side()
  local ok, _, faction = pcall(GetFactionForRace, CharacterCreate.selectedRace)
  return (ok and faction == "Horde") and "H" or "A"
end

local function OwnZoneSide()
  for _, e in ipairs(START) do if e.race == RaceID() then return e.side end end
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

-- ---------------------------------------------------------------- the two new steps, in CoA's own look
-- No box over the model: the heading sits top left like CoA's "Customize Your Appearance", the choices stand in a
-- column on the right like the customization options, with CoA's wooden small buttons and its name-field style.
local panel = CreateFrame("Frame", "FreebornCreatePanel", CharacterCreate)
panel:SetAllPoints(CharacterCreate)
panel:SetFrameStrata("HIGH")
panel:Hide()

local function FS(parent, font, r, g, b)
  local t = parent:CreateFontString(nil, "OVERLAY")
  t:SetFontObject(_G[font] or GlueFontNormal)
  if r then t:SetTextColor(r, g, b) end
  return t
end

local head = FS(panel, "GlueFontNormalHuge")
head:SetPoint("TOPLEFT", 28, -40)
head:SetTextColor(1, 1, 1)
local headSub = FS(panel, "GlueFontNormal")
headSub:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)

local COLUMN = CreateFrame("Frame", nil, panel)   -- the right-hand column
COLUMN:SetSize(330, 620)
COLUMN:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -30, -70)

-- CoA's own small wooden button (the "Hide Races" one)
local function Btn(parent, text, w, h, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h or 28)
  b:SetNormalTexture("Interface\\Glues\\Common\\Glue-Panel-Button-Up")
  b:SetPushedTexture("Interface\\Glues\\Common\\Glue-Panel-Button-Down")
  b:SetHighlightTexture("Interface\\Glues\\Common\\Glue-Panel-Button-Highlight")
  for _, t in ipairs({ b:GetNormalTexture(), b:GetPushedTexture(), b:GetHighlightTexture() }) do t:SetTexCoord(0, 0.578125, 0, 0.75) end
  b:GetHighlightTexture():SetBlendMode("ADD")
  local fs = FS(b, "GlueFontNormalSmall")
  fs:SetPoint("CENTER")
  b:SetFontString(fs)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

local function Mark(b, on)
  if on then b:LockHighlight(); b:GetFontString():SetTextColor(1, 1, 1)
  else b:UnlockHighlight(); b:GetFontString():SetTextColor(1, 0.82, 0) end
end

local function Field(parent, w, h)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(w, h)
  f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  f:SetBackdropColor(0, 0, 0, 0.75)
  f:SetBackdropBorderColor(0.8, 0.62, 0.2)
  return f
end

-- step 1: the way
local wayPage = CreateFrame("Frame", nil, COLUMN)
wayPage:SetAllPoints(COLUMN)
local wayButtons, startButtons, zoneButtons = {}, {}, {}
local wayHead = FS(wayPage, "GlueFontNormal")
wayHead:SetPoint("TOP", 0, 0)
wayHead:SetText(de and "Wem folgst du?" or "Whom do you follow?")
local desc = FS(wayPage, "GlueFontHighlightSmall")
desc:SetPoint("TOP", 0, -76)
desc:SetWidth(320)
local warn = FS(wayPage, "GlueFontHighlightSmall", 1, 0.35, 0.3)
warn:SetPoint("TOP", 0, -168)
warn:SetWidth(320)
warn:SetText(T.warn)
local zoneHead = FS(wayPage, "GlueFontNormal")
zoneHead:SetPoint("TOP", 0, -226)
zoneHead:SetText(T.start)
local bridgeLine = FS(panel, "GlueFontHighlightSmall", 0.7, 0.7, 0.7)
bridgeLine:SetPoint("BOTTOM", panel, "BOTTOM", 0, 40)

local function Allowed(e)
  if FB.way == "free" then return true end
  return e.side == (FB.way == "alliance" and "A" or "H")
end

-- step 2: the sheet
local sheetPage = CreateFrame("Frame", nil, COLUMN)
sheetPage:SetAllPoints(COLUMN)
local boxes = {}
local smartBox, smartNote
-- CoA64 with glue packets: the server writes the sheet here and now; an older exe keeps the switch (written in the world)
local LIVE = type(CreatePacket) == "function" and type(RegisterPacket) == "function"
local GLUE_CMSG, GLUE_SMSG = 0x002, 0x6E0
local WAY_CONTEXT = {
  alliance = "of the Alliance", horde = "of the Horde",
  free = "a Freeborn, sworn to neither Alliance nor Horde and judged by deeds alone",
  outcast = "an outcast, shunned by every people",
}
local function AskSheet()
  local sex = GetSelectedSex and GetSelectedSex() or 2
  local way = FB.way == "free" and (FB.start == "outcast" and "outcast" or "free") or FB.way
  local p = CreatePacket(GLUE_CMSG)
  p:PutString("OC"); p:PutString("gen")
  p:PutString(CharacterCreateNameEdit and CharacterCreateNameEdit:GetText() or "")
  p:PutUInt8(RaceID()); p:PutUInt8(CharacterCreate.selectedClass or 0); p:PutUInt8(sex == 3 and 1 or 0)
  p:PutString(WAY_CONTEXT[way] or "")
  p:Send()
  smartBox:Disable()
  smartNote:SetText(T.smartBusy)
  -- no answer (a server without the Ollama chat, or a lost one): the button comes back
  local waited, timer = 0, CreateFrame("Frame")
  timer:SetScript("OnUpdate", function(self, elapsed)
    waited = waited + elapsed
    if smartBox:IsEnabled() == 1 or smartBox:IsEnabled() == true then self:SetScript("OnUpdate", nil)
    elseif waited > 120 then self:SetScript("OnUpdate", nil); smartBox:Enable(); smartNote:SetText(T.smartFailed) end
  end)
end
smartBox = Btn(sheetPage, "", 140, 28, function()
  if LIVE then AskSheet(); return end
  FB.smart = not FB.smart; smartBox:SetText("SmartGen: " .. (FB.smart and T.on or T.off))
end)
smartBox:SetPoint("TOP", 0, 0)
smartNote = FS(sheetPage, "GlueFontHighlightSmall", 0.8, 0.8, 0.8)
smartNote:SetPoint("TOP", 0, -36)
smartNote:SetWidth(320)
smartNote:SetText(LIVE and T.smartLive .. "." or T.smart .. ". " .. T.smartNote)
do
  local y = -84
  -- a narrow font at a size whose line fits the box: the written sheet (up to 600 letters of history) stays inside
  for _, f in ipairs({ { "TI", 80, 1 }, { "AG", 40, 1 }, { "HO", 80, 1 }, { "PE", 300, 5 }, { "HI", 600, 12 } }) do
    local code, max, lines = f[1], f[2], f[3]
    local label = FS(sheetPage, "GlueFontNormalSmall")
    label:SetPoint("TOPLEFT", 6, y)
    label:SetText(T[code])
    local h = 12 + 15 * lines
    local box = Field(sheetPage, 320, h)
    box:SetPoint("TOPLEFT", 0, y - 16)
    local e = CreateFrame("EditBox", "FreebornCreateSheet" .. code, box)
    e:SetPoint("TOPLEFT", 8, -6)
    e:SetPoint("TOPRIGHT", -8, -6)
    e:SetHeight(h - 12)
    e:SetFontObject(GlueEditBoxFont or GlueFontHighlightSmall)
    e:SetFont("Fonts\\ARIALN.TTF", 13)
    e:SetMultiLine(lines > 1)
    e:SetAutoFocus(false)
    e:SetMaxLetters(max)
    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnTabPressed", function() e:ClearFocus() end)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() e:SetFocus() end)
    boxes[code] = e
    y = y - 16 - h - 8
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
    if free then b:Show() else b:Hide() end
    Mark(b, key == FB.start)
  end
  if free and FB.start == "outcast" then warn:Show() else warn:Hide() end
  local ownOk = FB.way == "free" or not FB.way or OwnZoneSide() == (FB.way == "alliance" and "A" or "H")
  local race = RaceID()
  local stock = false   -- a stock race's own area is in the list; a custom race starts where the server leans it
  for _, e in ipairs(START) do if e.race == race then stock = true end end
  if FB.zoneRace ~= race then FB.zone, FB.zoneRace = nil, race end
  if FB.zone then
    local ok = false
    for _, e in ipairs(START) do if e.race == FB.zone and Allowed(e) then ok = true end end
    if not ok then FB.zone = nil end
  end
  if stock and ownOk and not FB.zone then FB.zone = race end
  for _, zb in ipairs(zoneButtons) do zb:Hide() end
  local i = 0
  local function place(entry, text)
    i = i + 1
    local zb = zoneButtons[i]
    zb:SetText(text)
    zb.entry = entry
    zb:ClearAllPoints()
    zb:SetPoint("TOP", wayPage, "TOP", 0, -252 - (i - 1) * 32)
    Mark(zb, FB.zone == entry)
    zb:Show()
  end
  if FB.way then
    if ownOk and not stock then place(nil, T.own) end
    for _, e in ipairs(START) do if Allowed(e) then place(e.race, e.name) end end
    if not ownOk and not FB.zone then
      for _, e in ipairs(START) do if Allowed(e) then FB.zone = e.race; break end end
      for _, zb in ipairs(zoneButtons) do Mark(zb, zb.entry == FB.zone) end
    end
  end
  bridgeLine:SetText(Bridge() and T.bridgeOk or T.bridgeNo)
end

for n, key in ipairs({ "alliance", "horde", "free" }) do
  local b = Btn(wayPage, T[key], 104, 28, function() FB.way = key; RefreshWay() end)
  b:SetPoint("TOP", wayPage, "TOP", (n - 2) * 108, -28)
  wayButtons[key] = b
end
startButtons.normal = Btn(wayPage, T.normal, 150, 28, function() FB.start = "normal"; RefreshWay() end)
startButtons.normal:SetPoint("TOP", wayPage, "TOP", -78, -132)
startButtons.outcast = Btn(wayPage, T.outcast, 150, 28, function() FB.start = "outcast"; RefreshWay() end)
startButtons.outcast:SetPoint("TOP", wayPage, "TOP", 78, -132)
for i = 1, 10 do
  local zb = Btn(wayPage, "", 300, 28, function(self) FB.zone = self.entry; RefreshWay() end)
  zb:Hide()
  zoneButtons[i] = zb
end

-- ---------------------------------------------------------------- CoA's pieces we hide while our steps show
local function CoaPieces(show)
  for _, f in ipairs({ CharCreateCustomizationFrame, CharCreatePreviewFrame, CharacterCreateNameEdit, CharacterCreateRandomName,
                       CharacterCreateSecondNameEdit, CustomizationBG, CharCreateRandomizeButton, CharacterCreateNavigationFrame,
                       CharacterCreateFrame.StepName, CharacterCreateFrame.StepSubText }) do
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
    if LIVE then
      FB.smart = false
      smartBox:SetText("SmartGen")
    else
      smartBox:SetText("SmartGen: " .. (FB.smart and T.on or T.off))
    end
    CharCreateOkayButton:SetText(T.create)
  end
  CharCreateOkayButton:Enable()
end

local function Clean(s) return ((s or ""):gsub("[\t\r\n|]", " ")) end

local function Save()
  if not Bridge() then return end
  local way = FB.way == "free" and (FB.start == "outcast" and "outcast" or "free") or FB.way
  local name = CharacterCreateNameEdit and CharacterCreateNameEdit:GetText() or ""
  local parts = { "1", Clean(name), way, tostring((FB.zone ~= RaceID() and FB.zone) or 0), FB.smart and "1" or "0" }
  for _, code in ipairs({ "TI", "AG", "HO", "PE", "HI" }) do parts[#parts + 1] = Clean(boxes[code]:GetText()) end
  local record = table.concat(parts, "\t")
  if LIVE then
    -- the server keeps the way before the character exists: it starts in its area, no teleport after the login
    local p = CreatePacket(GLUE_CMSG)
    p:PutString("FB"); p:PutString(name); p:PutString(way or "")
    p:PutUInt8(RaceID()); p:PutUInt8((FB.zone ~= RaceID() and FB.zone) or 0)
    p:Send()
  end
  if NewCharacterSetupUtil and NewCharacterSetupUtil.SetPendingKeyValue then
    NewCharacterSetupUtil.SetPendingKeyValue("freeborn", record)
  else
    pcall(SetCVar, CVAR, record)
  end
end

-- ---------------------------------------------------------------- people left, class right, the model between
-- CoA's own race and class buttons are moved, not copied: clicks, tooltips, rules and hidden races stay CoA's.
-- Every people is one icon in one grid (the name shows on hover and above the grid); a people CoA keeps twice,
-- once per side, is shown once, because the way chosen later decides the side.
local NEUTRAL_SCENE = "HUMAN" -- one scene for every people, in creation and character select alike: a glimpse of a medieval town
local COLS, CELL, ICON_SCALE, CLASS_SCALE = 9, 50, 0.64, 0.52

local function Panel(name, point, x, w, h)
  local f = CreateFrame("Frame", name, CharacterCreate)
  f:SetSize(w, h)
  f:SetPoint(point, CharacterCreate, point, x, -64)
  f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
  f:SetBackdropColor(0, 0, 0, 0.8)
  f:Hide()
  local hd = f:CreateFontString(nil, "OVERLAY")
  hd:SetFontObject(GlueFontNormalLarge or GlueFontNormal)
  hd:SetPoint("TOP", 0, -22)
  f.head = hd
  return f
end
local peoplePanel = Panel("FreebornPeoplePanel", "TOPLEFT", 16, 30 + COLS * CELL, 76 + 10 * CELL)
local classPanel = Panel("FreebornClassPanel", "TOPRIGHT", -16, 340, 76 + 10 * CELL)
classPanel.head:SetText(de and "Klasse" or "Class")

local SUBCLASS = { ["The Twins"] = true, ["Two-Headed Ogre"] = true }

local function PeopleName()
  local name = GetNameForRace and GetNameForRace() or nil
  peoplePanel.head:SetText(name and name ~= "" and name or (de and "Volk" or "People"))
end

local function LayoutPeople()
  if not CharacterCreate.numRaces then return end
  local list, subs, seen = {}, {}, {}
  for i = 1, CharacterCreate.numRaces do
    local b = _G["CharCreateRaceButton" .. i]
    local name = b and b.Text and b.Text:GetText() or ""
    if b and not b.coaUserHidden then
      if seen[name] then b:Hide()
      else
        seen[name] = true
        if SUBCLASS[name] then subs[#subs + 1] = b else list[#list + 1] = b end
      end
    end
  end
  table.sort(list, function(a, b) return (a.Text:GetText() or "") < (b.Text:GetText() or "") end)
  for _, b in ipairs(subs) do list[#list + 1] = b end   -- the subclass peoples close the grid
  for n, b in ipairs(list) do
    local k = n - 1
    b:SetParent(peoplePanel)
    b:SetScale(ICON_SCALE)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", peoplePanel, "TOPLEFT", (15 + (k % COLS) * CELL) / ICON_SCALE, (-58 - math.floor(k / COLS) * CELL) / ICON_SCALE)
    if b.Text then b.Text:Hide() end
    if b.Shadow then b.Shadow:Hide() end
    b:Show()
  end
  -- CoA's own "Subclass Races" headings would float alone now
  if CharCreateRaceButtonsFrame then
    for _, r in ipairs({ CharCreateRaceButtonsFrame:GetRegions() }) do
      if r.GetText and r:GetText() == "Subclass Races" then r:Hide() end
    end
  end
  PeopleName()
end

local function UnderIcon(button)
  local t = button.Text
  if not t then return end
  t:ClearAllPoints()
  t:SetPoint("TOP", button, "BOTTOM", 0, -2)
  t:SetWidth(128)
  t:SetJustifyH("CENTER")
  if button.Shadow then button.Shadow:Hide() end
end

-- CoA's classes and the classic ones together, no switch: the classic buttons come from CoA's own pool, as
-- mod-classic-classes adds them, and close the panel under a heading of their own
local CLASSIC = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local classicHead = classPanel:CreateFontString(nil, "OVERLAY")
classicHead:SetFontObject(GlueFontNormalSmall or GlueFontNormal)
classicHead:SetText(de and "Klassische Klassen" or "Classic classes")

local function LayoutClasses()
  local pool = CharacterCreate.classButtonPool
  if not pool or CharacterCreate.classGuideActive or CharacterCreate.classesVisible == "REGULAR" then return end
  local have = {}
  for b in pool:EnumerateActive() do have[b:GetID()] = b end
  for n, token in ipairs(CLASSIC) do
    local id = Enum.Class and Enum.Class[token]
    if id and not have[id] and C_CharacterCreate.CanCreateClass(id) then
      local className, classFile = GetClassInfo(id)
      if className and classFile then
        local b = pool:Acquire()
        b:SetID(id)
        b.layoutIndex = 100 + n
        b:Show()
        b:SetClass(className, classFile, true)
      end
    elseif id and have[id] then
      have[id].layoutIndex = 100 + n
    end
  end
  local coa, classic = {}, {}
  for b in pool:EnumerateActive() do
    if (b.layoutIndex or 0) >= 100 then classic[#classic + 1] = b else coa[#coa + 1] = b end
  end
  local byIndex = function(a, b) return (a.layoutIndex or 0) < (b.layoutIndex or 0) end
  table.sort(coa, byIndex)
  table.sort(classic, byIndex)
  local COLS4, W, H = 4, 80, 50
  local function place(list, top)
    for n, b in ipairs(list) do
      local k = n - 1
      b:SetParent(classPanel)
      b:SetScale(CLASS_SCALE)
      b:ClearAllPoints()
      b:SetPoint("TOP", classPanel, "TOP", (((k % COLS4) - (COLS4 - 1) / 2) * W) / CLASS_SCALE, (top - math.floor(k / COLS4) * H) / CLASS_SCALE)
      UnderIcon(b)
      b:Show()
    end
    return top - math.ceil(#list / COLS4) * H
  end
  local y = place(coa, -52)
  classicHead:ClearAllPoints()
  classicHead:SetPoint("TOP", classPanel, "TOP", 0, y - 2)
  if #classic > 0 then classicHead:Show() else classicHead:Hide() end
  place(classic, y - 22)
  if CharCreateSwapClassesButton then CharCreateSwapClassesButton:Hide() end
end

-- mod-classic-classes wraps CoA's class view after this file; lay out once everything has run
local later = CreateFrame("Frame")
later:Hide()
later:SetScript("OnUpdate", function(self) self:Hide(); pcall(LayoutClasses) end)
local function LayoutClassesLater() later:Show() end

local function Wrap(name, after)
  local orig = _G[name]
  if type(orig) ~= "function" then return end
  _G[name] = function(...)
    local r = { orig(...) }
    pcall(after)
    return unpack(r)
  end
end
Wrap("CharacterCreate_LayoutRaceButtons", LayoutPeople)
Wrap("CharacterCreate_ShowCoAClasses", LayoutClassesLater)
Wrap("CharacterRace_OnClick", PeopleName)

local origBackground = SetBackgroundModel
function SetBackgroundModel(frame, scene, ...)
  if (frame == CharacterCreate or frame == CharacterSelect) and NEUTRAL_SCENE then scene = NEUTRAL_SCENE end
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
  if here then peoplePanel:Show(); classPanel:Show() else peoplePanel:Hide(); classPanel:Hide() end
  if not here then return end
  -- the side headings would contradict the free choice
  for _, f in ipairs({ CustomizationLogoAlliance, CustomizationTextAlliance, CustomizationLogoHorde, CustomizationTextHorde }) do
    if f then f:Hide() end
  end
  pcall(LayoutPeople)
  LayoutClassesLater()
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

-- CoA's buttons may be bound to the functions themselves in XML, which our wrappers above would never see
for _, name in ipairs({ "CharCreateOkayButton", "CharCreateOkayButtonTopNavi" }) do
  local b = _G[name]
  if b then b:SetScript("OnClick", function() CharacterCreate_Forward() end) end
end
for _, name in ipairs({ "CharCreateBackButton", "CharCreateBackButtonTopNavi" }) do
  local b = _G[name]
  if b then b:SetScript("OnClick", function() CharacterCreate_Back() end) end
end

CharacterCreate:HookScript("OnShow", function()
  FB.extra, FB.way, FB.start, FB.zone, FB.zoneRace, FB.smart = 0, nil, "normal", nil, nil, true
  for _, e in pairs(boxes) do e:SetText("") end
  panel:Hide()
  if CharacterCreateFrame.state == Enum.CharCreateSteps.ClassRace then pcall(CharacterCreate_LoadStep) end
end)

-- Character select: the side as coloured text instead of a crest; a Freeborn has no crest to show.
local SIDE_TEXT = {
  alliance = { de and "Allianz" or "Alliance", "ff4f8fff" },
  horde    = { "Horde", "ffe03a3a" },
  free     = { "Freeborn", "ffe6b422" },
  outcast  = { de and "Verstoßener" or "Outcast", "ff9a9a9a" },
}

local function StoredWay(name)
  local util = NewCharacterSetupUtil
  if not (util and util.GetCharacterData and name) then return nil end
  for _, n in ipairs({ name, strlower(name) }) do
    local ok, rec = pcall(util.GetCharacterData, n, "freeborn")
    if ok and type(rec) == "string" then
      local way = select(3, strsplit("\t", rec))
      if way and way ~= "" then return way end
    end
  end
end

local function SideText(item)
  local icon = item.Overlay and item.Overlay.FactionIcon
  if not icon or CharacterSelect.viewingInactiveList then return end
  local label = item.Overlay.FreebornSide
  if not label then
    -- small, bottom right of the card, on the location's line: the crest's corner holds the mail icon
    label = item.Overlay:CreateFontString(nil, "OVERLAY", "GlueFontNormalSmall")
    label:SetPoint("BOTTOMRIGHT", item, "BOTTOMRIGHT", -22, 18)
    label:SetJustifyH("RIGHT")
    item.Overlay.FreebornSide = label
  end
  local atlas = icon:IsShown() and icon.freebornAtlas or nil
  local way = StoredWay(item.Content and item.Content.Name and item.Content.Name:GetText())
  if not SIDE_TEXT[way] then
    way = atlas and (atlas:find("alliance") and "alliance" or atlas:find("horde") and "horde") or nil
  end
  local entry = SIDE_TEXT[way]
  if entry then
    label:SetText("|c" .. entry[2] .. entry[1] .. "|r")
    label:Show()
    icon:Hide()
  else
    label:Hide()
  end
end

local function WrapItem(item, update)
  if item.freebornWrapped then return end
  item.freebornWrapped = true
  update = update or item.Update
  item.Update = function(self, ...)
    local icon = self.Overlay and self.Overlay.FactionIcon
    if icon and not icon.freebornHooked then
      -- remember the crest CoA picked: it says the side when the creation screen left no record
      local setAtlas = icon.SetAtlas
      icon.SetAtlas = function(tex, atlas, ...) tex.freebornAtlas = atlas; return setAtlas(tex, atlas, ...) end
      icon.freebornHooked = true
    end
    update(self, ...)
    pcall(SideText, self)
  end
end

if CharacterSelectListItemMixin and CharacterSelectListItemMixin.Update then
  local update = CharacterSelectListItemMixin.Update
  -- the list's rows were made with the mixin before this file loaded: they carry the old Update
  local list = CharacterSelect and CharacterSelect.list
  for _, item in ipairs(list and list.ScrollFrame and list.ScrollFrame.buttons or {}) do
    if item.Update then WrapItem(item) end
  end
  -- rows made later take the mixin's Update: wrap them on their first call
  CharacterSelectListItemMixin.Update = function(self, ...)
    WrapItem(self, update)
    return self.Update(self, ...)
  end
end

-- The server's answers to the creation screen (CoA64 glue packets): a written sheet, or why there is none.
if LIVE then
  RegisterPacket(GLUE_SMSG, function(_, p)
    local tag, state = p:GetString(), p:GetString()
    if tag ~= "OC" then return end
    smartBox:Enable()
    if state == "proposal" then
      for _, code in ipairs({ "TI", "AG", "HO", "PE", "HI" }) do
        local v = p:GetString()
        if v and boxes[code] then boxes[code]:SetText(v) end
      end
      smartNote:SetText(T.smartLive .. ".")
    elseif state == "off" then
      smartNote:SetText(T.smartOff)
    else
      smartNote:SetText(T.smartFailed)
    end
  end)
end
