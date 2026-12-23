-- Freeborn: the way a new character takes, asked once at its first steps into the world. The server (mod-freeborn)
-- whispers FB CHOOSE to a fresh character; the choice goes back as .freeborn claim <way> [race of the starting area].
-- A choice already made at character creation is claimed without asking.

local START = {   -- starting areas by the race whose area it is
  { race = 1, name = "Northshire (Elwynn Forest)", side = "A" },
  { race = 3, name = "Coldridge Valley (Dun Morogh)", side = "A" },
  { race = 4, name = "Shadowglen (Teldrassil)", side = "A" },
  { race = 11, name = "Ammen Vale (Azuremyst Isle)", side = "A" },
  { race = 2, name = "Valley of Trials (Durotar)", side = "H" },
  { race = 5, name = "Deathknell (Tirisfal Glades)", side = "H" },
  { race = 6, name = "Camp Narache (Mulgore)", side = "H" },
  { race = 10, name = "Sunstrider Isle (Eversong Woods)", side = "H" },
}

local WAYS = {
  alliance = { title = "Alliance", text = "Join the Alliance. Stormwind, Ironforge, Darnassus and the Exodar are your home; the Horde is your enemy." },
  horde = { title = "Horde", text = "Join the Horde. Orgrimmar, Thunder Bluff, the Undercity and Silvermoon are your home; the Alliance is your enemy." },
  free = { title = "Freeborn", text = "Belong to no one. Every people meets you as a stranger; what you do decides who welcomes you and who hunts you." },
}

local CONTEXT = {
  alliance = "a sworn member of the Alliance", horde = "a sworn member of the Horde",
  free = "Freeborn: bound to no side, a stranger to every people but their own",
  outcast = "an outcast, driven out by their own people and hunted by every other",
}
local function Remember(way)
  FreebornDB = FreebornDB or {}
  FreebornDB.context = CONTEXT[way]
end

-- the race's intro flight would keep the camera where the character no longer stands
local function NoIntro() if InCinematic and InCinematic() then pcall(StopCinematic) end end

local chosen = { way = nil, start = "normal", zone = nil }
local racesForAll, raceSide = true, "A"

local f = CreateFrame("Frame", "FreebornChooser", UIParent)
f:SetSize(520, 430)
f:SetPoint("CENTER", 0, 30)
f:SetFrameStrata("DIALOG")
f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
  tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
f:EnableMouse(true)
f:Hide()

local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
title:SetPoint("TOP", 0, -24)
title:SetText("Your Way")
local sub = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
sub:SetPoint("TOP", title, "BOTTOM", 0, -6)
sub:SetText("Who will you be in this world? You choose once.")

local function Button(text, w, x, y, onClick)
  local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  b:SetSize(w, 32)
  b:SetPoint("TOP", x, y)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

local wayButtons, startButtons = {}, {}
local desc = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
desc:SetPoint("TOP", 0, -118)
desc:SetWidth(440)
desc:SetJustifyH("CENTER")

local warn = f:CreateFontString(nil, "ARTWORK", "GameFontRed")
warn:SetPoint("TOP", 0, -206)
warn:SetWidth(440)
warn:SetText("Hardcore: you were cast out. Every people is hostile to you and their guards attack on sight; " ..
  "other players may fight you anywhere outside sanctuaries. Only your deeds can win their trust back.")
warn:Hide()

local zoneLabel = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
zoneLabel:SetPoint("TOP", 0, -266)
zoneLabel:SetText("Where do you begin?")

local dd = CreateFrame("Frame", "FreebornZoneDropDown", f, "UIDropDownMenuTemplate")
dd:SetPoint("TOP", -8, -284)
UIDropDownMenu_SetWidth(dd, 260)

local confirm

local function Allowed(entry)
  if chosen.way == "free" then return true end
  return entry.side == (chosen.way == "alliance" and "A" or "H")
end

local function Refresh()
  for key, b in pairs(wayButtons) do
    if key == chosen.way then b:LockHighlight() else b:UnlockHighlight() end
  end
  desc:SetText(chosen.way and WAYS[chosen.way].text or "Choose a way above.")
  local free = chosen.way == "free"
  for key, b in pairs(startButtons) do
    if free then b:Show() else b:Hide() end
    if key == chosen.start then b:LockHighlight() else b:UnlockHighlight() end
  end
  if free and chosen.start == "outcast" then warn:Show() else warn:Hide() end
  if chosen.zone then
    local ok = false
    for _, e in ipairs(START) do if e.race == chosen.zone and Allowed(e) then ok = true end end
    if not ok then chosen.zone = nil end
  end
  local label = "Your own people's starting area"
  for _, e in ipairs(START) do if e.race == chosen.zone then label = e.name end end
  UIDropDownMenu_SetText(dd, label)
  if chosen.way then confirm:Enable() else confirm:Disable() end
end

UIDropDownMenu_Initialize(dd, function()
  local info = UIDropDownMenu_CreateInfo()
  info.text = "Your own people's starting area"
  info.func = function() chosen.zone = nil; Refresh() end
  UIDropDownMenu_AddButton(info)
  for _, e in ipairs(START) do
    if chosen.way and Allowed(e) then
      info = UIDropDownMenu_CreateInfo()
      info.text = e.name
      info.func = function() chosen.zone = e.race; Refresh() end
      UIDropDownMenu_AddButton(info)
    end
  end
end)

wayButtons.alliance = Button("Alliance", 140, -150, -70, function() chosen.way = "alliance"; Refresh() end)
wayButtons.horde = Button("Horde", 140, 0, -70, function() chosen.way = "horde"; Refresh() end)
wayButtons.free = Button("Freeborn", 140, 150, -70, function() chosen.way = "free"; Refresh() end)
startButtons.normal = Button("Normal start", 160, -90, -168, function() chosen.start = "normal"; Refresh() end)
startButtons.outcast = Button("Hardcore start", 160, 90, -168, function() chosen.start = "outcast"; Refresh() end)

confirm = Button("Begin", 180, 0, -360, function()
  local way = chosen.way == "free" and (chosen.start == "outcast" and "outcast" or "free") or chosen.way
  NoIntro()
  SendChatMessage(".freeborn claim " .. way .. (chosen.zone and (" " .. chosen.zone) or ""), "SAY")
  Remember(way)
  f:Hide()
  -- the roleplay sheet comes next, with SmartGen at hand
  if AFKRP_TakeSheet then AFKRP_TakeSheet({}, false, CONTEXT[way]) end
end)

local function Open()
  -- the other side is only offered where the realm lets every race join either
  for key, side in pairs({ alliance = "A", horde = "H" }) do
    if racesForAll or raceSide == side then wayButtons[key]:Enable() else wayButtons[key]:Disable() end
  end
  chosen.way, chosen.start, chosen.zone = nil, "normal", nil
  Refresh()
  f:Show()
end

-- the choice made at character creation (FreebornCreate.lua in the login screen), carried by CoA's
-- NewCharacterSetupUtil or a cvar; only a fresh character is asked (FB CHOOSE), so an old record does no harm
local CVAR = "freebornChoice"

local function Pending()
  local v, keyed
  if NewCharacterSetupUtil and NewCharacterSetupUtil.GetCharacterData then
    v = NewCharacterSetupUtil.GetCharacterData(UnitName("player"), "freeborn")
    keyed = v ~= nil and v ~= ""
  end
  if not v or v == "" then
    pcall(RegisterCVar, CVAR, "")
    local ok
    ok, v = pcall(GetCVar, CVAR)
    if not ok then v = nil end
  end
  if not v or v == "" then return nil end
  local p = { strsplit("\t", v) }
  if p[1] ~= "1" then return nil end
  -- CoA's store is kept per character already; the cvar is not, so there the name must match (first name or all)
  if not keyed then
    local me, n = (UnitName("player") or ""):lower(), (p[2] or ""):lower()
    if n ~= me and n ~= (me:match("^(%S+)") or me) then return nil end
  end
  return { way = p[3], zone = tonumber(p[4]) or 0, smart = p[5] == "1",
           sheet = { TI = p[6] or "", AG = p[7] or "", HO = p[8] or "", PE = p[9] or "", HI = p[10] or "" } }
end


-- claimed: false when the server already has the way (sent from the creation screen; FB WELCOME)
local function Consume(rec, claimed)
  NoIntro()
  pcall(SetCVar, CVAR, "")
  Remember(rec.way)
  if claimed ~= false then
    SendChatMessage(".freeborn claim " .. rec.way .. (rec.zone > 0 and (" " .. rec.zone) or ""), "SAY")
  end
  local own = false
  for _, v in pairs(rec.sheet) do if v ~= "" then own = true end end
  -- AFK Roleplay keeps the sheet; without it the sheet has nowhere to go
  if AFKRP_TakeSheet and (own or rec.smart) then
    AFKRP_TakeSheet(rec.sheet, rec.smart, CONTEXT[rec.way])
  end
end

local entered, welcomeLater, chooseLater = false, false, nil
local function Welcome()
  FreebornDB = FreebornDB or {}
  if FreebornDB.welcomed then return end
  local rec = Pending()
  if rec then FreebornDB.welcomed = true; Consume(rec, false) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, event, prefix, msg, channel)
  if event == "PLAYER_ENTERING_WORLD" then
    -- a few seconds more: a move ordered while the loading screen still stands keeps it standing
    local waited = 0
    ev:SetScript("OnUpdate", function(self, elapsed)
      waited = waited + elapsed
      if waited < 3 then return end
      self:SetScript("OnUpdate", nil)
      entered = true
      if welcomeLater then welcomeLater = false; Welcome() end
      if chooseLater then local f2 = chooseLater; chooseLater = nil; f2() end
    end)
    -- the server's own question may come before the interface is up: ask again once it is
    if not f.asked then f.asked = true; SendChatMessage(".freeborn ask", "SAY") end
    return
  end
  if prefix ~= "FB" or channel ~= "WHISPER" then return end
  local cmd, a, b = strsplit("\t", msg or "")
  if cmd == "CHOOSE" then
    racesForAll, raceSide = a == "1", b or "A"
    -- the question comes during the loading screen; a claim may move the character, which must wait for the world
    local function Answer() local rec = Pending(); if rec then Consume(rec) else Open() end end
    if entered then Answer() else chooseLater = Answer end
  elseif cmd == "WELCOME" then
    -- the whisper comes during the loading screen: take the sheet once the world is shown
    if entered then Welcome() else welcomeLater = true end
  elseif cmd == "CHOSEN" then
    f:Hide()
  end
end)

SLASH_FREEBORN1 = "/freeborn"
SlashCmdList.FREEBORN = function() SendChatMessage(".freeborn status", "SAY") end
