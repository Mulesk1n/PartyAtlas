-- Local, opt-in party banter. Listen to the player's normal ritual spell events.
-- Never cast, change targets, simulate actions, or send messages on timers.
local PL=PartyLedger
local jokes={
  "The Goldshire Ministry of Questionable Decisions has authorized this transfer.",
  "Temporary release from the Stockade has been approved. Please return the delivery by midnight.",
  "Please disregard the imaginary ankle monitor. It is part of the transmog.",
  "Authorities in Elwynn have questions about six missing sheep and an unusually large wool order.",
  "The goblin customs declaration lists one adventurer and seventeen unsolicited conspiracy theories.",
  "The Lion's Pride Inn has requested that this portal be kept at least 500 yards away.",
  "Their fictional parole officer has approved one supervised dungeon run.",
  "The Stormwind Bureau of Bad Decisions has stamped this transfer with a big red APPROVED.",
  "Please do not feed the delivery after midnight or expose it to direct sunlight.",
  "The portal is rated for one adventurer. We are optimistic about the dimensions.",
  "The auction listing said lightly used. The auction listing was misleading.",
  "This shipment has been classified as a biohazard by the goblin sanitation department.",
  "Please have two witnesses and a notarized apology ready on arrival.",
  "The portal detected an alarming shortage of common sense. Overriding the warning.",
  "The package is discreetly wrapped. Signature and awkward eye contact required.",
  "Due to the Goldshire incident, complimentary lodging is no longer included.",
  "The Kirin Tor insists this is a relocation, not an escape plan.",
  "An emergency inspection found three questionable potions and a suspiciously warm hearthstone.",
  "The portal is currently negotiating hazard pay.",
  "The delivery may hiss, bite, or roll need on cloth. Use caution.",
  "The goblin legal team recommends that nobody ask where we found this one.",
  "Community service credits will be awarded for clicking this portal.",
  "This one arrived at customs with a bag full of suspicious cheese.",
  "The paperwork says trained adventurer. The paperwork is clearly optimistic.",
  "Please stand back while the portal releases the pressure.",
  "The warranty expired in the Deadmines. No returns or exchanges.",
  "Warning: contents may settle during transportation.",
  "The summoning stone has requested a union representative.",
  "The Royal Apothecary Society is monitoring this transfer from a safe distance.",
  "The griffon refused the passenger, so we are going with Plan B.",
  "Azeroth Wildlife Services has requested that we release the specimen in a suitable habitat.",
  "Please remain calm if the package attempts to negotiate a loot split.",
  "The Ironforge Department of Structural Integrity is monitoring the portal.",
  "The imp has filed a formal grievance concerning the passenger.",
  "The delivery's luggage contains a suspicious amount of vendor trash and one emotional support fish.",
  "The Dalaran Department of Magical Incidents says the last portal explosion was probably unrelated.",
  "This transfer is brought to you by a very concerned council of murlocs.",
  "The portal has been informed of its rights and wishes to speak to a lawyer.",
  "The passenger's imaginary bail has been paid entirely in copper.",
  "A goblin appraiser has valued the delivery at three linen cloth and a coupon.",
  "The local innkeeper asked us to stop calling this a guest and start calling it a problem.",
  "Please collect the delivery promptly. Storage fees begin after thirty seconds.",
  "The gnome engineers classified this as an experiment and ran away.",
  "Please keep your hands, feet, and dignity inside the portal at all times.",
  "The shipment was too weird for the mailbox. Manual delivery required.",
  "The Stormwind Lost and Found has declined to claim this item.",
  "The portal is powered by questionable choices and one soul shard.",
  "Our lawyers advise us to describe the arrival as an unexpected magical event.",
  "Please do not read the passenger's quest history without protective eyewear.",
  "Azeroth's Department of Unnecessary Interventions has asked us to supervise this arrival.",
}
local pending={}
local last
local lastSent
local ritualID=698
local active
function PL.SecretSummonEnabled()
  return PL.Init().zaksSecretButton==true
end
function PL.SetSecretSummon(value)
  PL.Init().zaksSecretButton=value==true
  if not value then active=nil end
end
local function refill()
  for i=1,#jokes do pending[i]=i end
  for i=#pending,2,-1 do
    local j=math.random(i)
    pending[i],pending[j]=pending[j],pending[i]
  end
  if #pending>1 and pending[#pending]==last then
    pending[1],pending[#pending]=pending[#pending],pending[1]
  end
end
local function groupChannel()
  if PL.Try(IsInRaid) then return "RAID" end
  if PL.Try(IsInGroup) or (PL.Try(GetNumSubgroupMembers) or 0)>0 then return "PARTY" end
end
local function memberName(unit)
  if not PL.Try(UnitIsPlayer,unit) or PL.Try(UnitIsUnit,"player",unit) then return nil end
  if not PL.Try(UnitInParty,unit) and not PL.Try(UnitInRaid,unit) then return nil end
  local name=PL.Text(PL.Try(UnitName,unit),80)
  return name~="" and name or nil
end
local function resolveRecipient(sentTarget)
  -- Prefer the selected party member, the standard ritual targeting flow.
  -- Also account for mouseover/focus macros by matching the SENT name in
  -- the actual current group rather than trusting arbitrary names.
  local name=memberName("target")
  local sent=PL.Text(sentTarget,80)
  if sent=="" then return name end
  local sentShort=sent:match("^[^-]+")
  if name and name==sentShort then return name end
  local count=math.min(40,PL.Try(GetNumGroupMembers) or PL.Try(GetNumSubgroupMembers) or 0)
  local prefix=PL.Try(IsInRaid) and "raid" or "party"
  for i=1,count do
    local candidate=memberName(prefix..i)
    if candidate and candidate==sentShort then return candidate end
  end
  -- Some clients supply a unit token or the caster name for portal spells.
  if sent=="target" or sent==PL.Try(UnitName,"player") then return name end
  return nil
end
local function announce(name)
  if not PL.SecretSummonEnabled() then return end
  local channel=groupChannel()
  if not channel or not name then return end
  local send=(C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if type(send)~="function" then return end
  local now=PL.Clock()
  if lastSent and now-lastSent<1.5 then return end
  if #pending==0 then refill() end
  local index=pending[#pending]
  local ok,result=pcall(send,"Summoning "..name..". "..jokes[index],channel)
  if not ok or result==false then return end
  last=index; pending[#pending]=nil; lastSent=now
end
local events=CreateFrame("Frame")
events:RegisterEvent("UNIT_SPELLCAST_SENT")
events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
events:RegisterEvent("UNIT_SPELLCAST_FAILED")
events:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent",function(_,event,unit,a,b,c)
  if event=="PLAYER_ENTERING_WORLD" then active=nil; return end
  if unit~="player" then return end
  if event=="UNIT_SPELLCAST_SENT" then
    if c~=ritualID then return end
    if not PL.SecretSummonEnabled() or not groupChannel() or type(b)~="string" then active=nil; return end
    local name=resolveRecipient(a)
    active=name and {guid=b,name=name} or nil
  elseif b==ritualID and active and active.guid==a then
    local cast=active; active=nil
    if event=="UNIT_SPELLCAST_SUCCEEDED" then announce(cast.name) end
  end
end)
