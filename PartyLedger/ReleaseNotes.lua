-- WoW addons cannot contact release servers. Existing private group
-- heartbeats are the source of newer-version notices, never public chat.
local PL=PartyLedger
local function version(v)
  if type(v)~="string" or #v>20 then return end
  local a,b,c=v:match("^(%d+)%.(%d+)%.(%d+)$")
  a,b,c=tonumber(a),tonumber(b),tonumber(c)
  if a and b and c and a<=999 and b<=999 and c<=999 and v==a.."."..b.."."..c then return a*1000000+b*1000+c end
end
function PL.NewerVersion()
  local db=PL.Init()
  local g=db.group
  local seen=g and type(db.releaseVersionSeen)=="table" and db.releaseVersionSeen[g.id]
  local candidate,current=version(seen),version(PL.VERSION)
  if candidate and current and candidate>current then return seen end
end
function PL.ObservePeerVersion(v)
  local candidate,current=version(v),version(PL.VERSION)
  if not candidate or not current or candidate<=current then return end
  local db=PL.Init(); local g=db.group
  if not g then return end
  if type(db.releaseVersionSeen)~="table" then db.releaseVersionSeen={} end
  if candidate>(version(db.releaseVersionSeen[g.id]) or 0) then
    db.releaseVersionSeen[g.id]=v
    if PL.OnData then PL.OnData() end
  end
end
function PL.UpdateNotice()
  local v=PL.NewerVersion()
  if v then return "Update available: PartyAtlas v"..v.." - check your addon manager and restart WoW." end
end

-- Maintain one entry for the current release. Acknowledgement is account-wide
-- and saved only when the player presses OK, not when the frame is displayed.
local notes={
  ["0.10.0"]={
    "The Department of Dungeon Accountability is open. Dungeons records your runs, boss encounters, time, deaths and loot.",
    "The goblins now keep receipts. Open Dungeons for run history, player statistics, financial estimates and the Hall of Fame.",
    "Forever's native meter is read after combat when public; missing data stays missing. Mark custom dungeon runs complete in the Dungeons tab.",
  },
  ["0.9.2"]={
    "The Department of Overly Important Windows received a complaint. PartyAtlas no longer insists on sitting in front of your bags.",
    "Click the dashboard to bring it into focus like a normal window. Dragging and resizing work as before.",
    "Missed the last update? AH sales, rare kills and version notices are still here.",
  },
  ["0.9.1"]={
    "The secret button has learned to keep its mouth shut.",
    "The goblin accounting department now reports who sold what and how much gold the AH coughed up.",
    "PartyAtlas now tattles when your friends have a newer version. Update or endure their judgment.",
  }
}
local popup
local function showNotes()
  local db=PL.Init()
  if db.releaseNotesSeen==PL.VERSION then return end
  if not popup then
    popup=CreateFrame("Frame","PartyAtlasReleaseNotes",UIParent,"BackdropTemplate")
    popup:SetSize(450,270); popup:SetPoint("CENTER",UIParent,"CENTER",0,0)
    popup:SetFrameStrata("DIALOG"); popup:SetClampedToScreen(true); popup:EnableMouse(true)
    local bg=popup:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(.075,.065,.05,.98)
    if popup.SetBackdrop then popup:SetBackdrop({edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=24}) end
    local title=popup:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOPLEFT",22,-22); title:SetPoint("TOPRIGHT",-22,-22); title:SetText("PartyAtlas v"..PL.VERSION.." - Patch notes"); title:SetTextColor(1,.82,.25)
    local body=popup:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    body:SetPoint("TOPLEFT",26,-58); body:SetPoint("TOPRIGHT",-26,-58); body:SetJustifyH("LEFT"); body:SetJustifyV("TOP"); body:SetWordWrap(true)
    local lines=notes[PL.VERSION] or {"The goblins have been tinkering again. Check the release notes for details."}
    body:SetText("- "..table.concat(lines,"\n\n- "))
    popup:SetHeight(math.max(270,(body:GetStringHeight() or 140)+124))
    local ok=CreateFrame("Button","PartyAtlasReleaseNotesOK",popup,"UIPanelButtonTemplate")
    ok:SetSize(120,30); ok:SetPoint("BOTTOM",popup,"BOTTOM",0,20); ok:SetText("OK")
    ok:SetScript("OnClick",function() PL.Init().releaseNotesSeen=PL.VERSION; popup:Hide() end)
  end
  popup:Show()
end
local event=CreateFrame("Frame")
event:RegisterEvent("PLAYER_LOGIN")
event:SetScript("OnEvent",showNotes)
