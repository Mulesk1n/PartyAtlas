local dir="PartyLedger/"
dofile(dir.."Codec.lua")
local PL=PartyLedger
local now,mono=1800000000,100
local inside,zone,map=true,"Razorfen Test",47
local combat=false
local death={player=false,party1=false}
local mana={player=75,party1=10}
local players={player="Cinder Example",party1="Mage Example"}
local GUID={player="Player-1-00000001",party1="Player-1-00000002"}
local secret={}
local frame
local db={group={id="friends"}}
function PL.Init() return db end
function PL.Visible(n) return PL.SameName(n,players.player) or PL.SameName(n,players.party1) end
function PL.GroupUnits() return {"party1","party2","party3","party4"} end
function GetServerTime() return now end
function GetTime() return mono end
function time() return now end
function date(f,t) return os.date(f,t) end
function issecretvalue(v) return v==secret end
function GetUnitName(u) return players[u] end
function UnitExists(u) return players[u]~=nil end
function UnitGUID(u) return GUID[u] end
function UnitIsDeadOrGhost(u) return death[u] end
function UnitAffectingCombat(u) return combat end
function UnitPowerType() return 0 end
function UnitPower(u) return mana[u] end
function UnitPowerMax() return 100 end
function IsInInstance() return inside,inside and "party" or "none" end
function GetInstanceInfo() return zone,"party",1,nil,nil,nil,nil,map end
function CreateFrame()
  frame={events={},scripts={}}
  function frame:RegisterEvent(e) assert(e~="COMBAT_LOG_EVENT_UNFILTERED"); self.events[e]=true end
  function frame:SetScript(k,v) self.scripts[k]=v end
  return frame
end
Enum={DamageMeterType={DamageDone=0,HealingDone=2,Absorbs=4,Interrupts=5,DamageTaken=7,Deaths=9,Dispels=6}}
local ids={{sessionID=100}}
local meterReads=0
C_DamageMeter={
  IsDamageMeterAvailable=function() return true end,
  GetAvailableCombatSessions=function() return ids end,
  GetCombatSessionFromID=function(id,kind)
    assert(not combat,"must not read protected totals during combat")
    assert(id~=100,"must never include pre-dungeon session")
    meterReads=meterReads+1
    if id==101 and kind==0 then return {combatSources={{sourceGUID=GUID.player,totalAmount=1200,isLocalPlayer=true},{sourceGUID=GUID.party1,totalAmount=900},{sourceGUID=secret,totalAmount=secret}}}
    elseif id==101 and kind==5 then return {combatSources={{sourceGUID=GUID.player,totalAmount=3}}}
    elseif id==101 and kind==2 then return {combatSources={{sourceGUID=GUID.party1,totalAmount=700}}}
    else return {combatSources={}} end
  end
}
Auctionator={API={v1={GetAuctionPriceByItemID=function(_,id) return id==11 and 1000 or nil end}}}
local function event(e,...) assert(frame.events[e],e); frame.scripts.OnEvent(frame,e,...) end
local function tick(n) for i=1,n do now=now+1; mono=mono+1; frame.scripts.OnUpdate(frame,1) end end
local function ok(v,msg) assert(v,msg) end
dofile(dir.."DungeonAnalytics.lua")
event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD")
ok(PL.DungeonActive(),"auto start")
tick(3)
combat=true; event("PLAYER_REGEN_DISABLED"); tick(5)
event("PARTY_KILL",GUID.player,"Creature-0-1-1-47-11-0001")
event("PARTY_KILL",GUID.player,"Creature-0-1-1-47-11-0001")
event("PARTY_KILL",GUID.player,secret)
death.player=true; event("PLAYER_DEAD"); tick(1)
death.party1=true; tick(2)
combat=false; event("PLAYER_REGEN_ENABLED"); ids[#ids+1]={sessionID=101}; event("DAMAGE_METER_CURRENT_SESSION_UPDATED"); tick(3)
local r=PL.DungeonActive()
ok(r.kills==1,"duplicate kill"); ok(r.players["cinder example"].deaths==1,"single death"); ok(r.wipes==1,"one observed wipe")
ok(r.lowPulls==1,"low mana pull"); ok(r.players["cinder example"].damage==1200,"meter damage")
ok(r.players["cinder example"].interrupts==3,"interrupts"); ok(r.players["mage example"].healing==700,"healing")
ok(r.players["cinder example"].healing==nil,"missing metric stays nil")
local before=meterReads; tick(10); ok(meterReads==before,"does not rescan existing sessions")
event("ENCOUNTER_END",1,"Test Boss",1,5,1)
event("CHAT_MSG_LOOT","You receive loot: |cffffffff|Hitem:11::::::::|h[Cloth]|h|rx2.")
event("CHAT_MSG_LOOT","You receive loot: |cffffffff|Hitem:12::::::::|h[Unknown]|h|r.")
event("CHAT_MSG_LOOT",secret); event("CHAT_MSG_LOOT","Mage Example receives loot: |cffffffff|Hitem:11::::::::|h[Cloth]|h|r.")
event("CHAT_MSG_MONEY","Your share of the loot is 1 Gold, 2 Silver, 3 Copper.")
event("CHAT_MSG_MONEY","Someone else loots 2 Gold.")
ok(PL.DungeonCost(100))
r=PL.DungeonActive()
ok(r.lootValue==2000 and r.unknownLoot==1 and r.lootCount==3,"loot values and counts")
ok(r.gold==10203,"coin loot"); ok(#r.bosses==1,"encounter")
local id=r.id
inside=false; event("ZONE_CHANGED_NEW_AREA"); tick(40)
ok(PL.DungeonActive().status=="Paused","pause")
inside=true; event("ZONE_CHANGED_NEW_AREA"); tick(2)
ok(PL.DungeonActive().id==id,"resume within grace")
ok(PL.DungeonComplete(),"manual completion")
ok(not PL.DungeonActive(),"complete stops record")
tick(3); ok(not PL.DungeonActive(),"no duplicate auto-run same instance")
local hist=PL.DungeonHistory({})
ok(#hist==1 and hist[1].base.status=="Completed","saved history")
local remote=PL.Decode(PL.Encode(hist[1].base))
remote.observer="Mage Example"; remote.id="remote-1"; remote.gold=222; remote.lootValue=100
local snapshot={group="friends",records={remote}}
local runs=PL.DungeonHistory({{d={name="Mage Example",dungeons=snapshot}}})
ok(#runs==1 and #runs[1].reports==2,"merge peer reports")
ok(runs[1].players["cinder example"].damage==1200,"no duplicate damage")
ok(runs[1].gold==10425,"distinct local coin reports sum")
snapshot.group="other"; ok(#PL.DungeonHistory({{d={name="Mage Example",dungeons=snapshot}}})==1,"other group ignored")
ok(PL.DungeonStart(),"manual restart")
local newId=PL.DungeonActive().id
ok(newId~=id,"unique run")
inside=false; event("ZONE_CHANGED_NEW_AREA"); tick(121)
ok(not PL.DungeonActive(),"leave grace expires")
hist=PL.DungeonHistory({})
ok(#hist==2 and hist[1].base.status=="Incomplete","incomplete saved")
inside=true; event("ZONE_CHANGED_NEW_AREA"); tick(3)
local reloadId=PL.DungeonActive().id
event("PLAYER_LOGOUT"); tick(1)
dofile(dir.."DungeonAnalytics.lua"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD")
ok(PL.DungeonActive().id==reloadId,"reload recovery")
tick(1); event("LFG_COMPLETION_REWARD"); tick(2); ok(not PL.DungeonActive(),"automatic completion event")
hist=PL.DungeonHistory({}); ok(#hist==3 and hist[1].base.status=="Completed","automatic save")
local snap=PL.DungeonSnapshot(); ok(snap.group=="friends" and #snap.records==3,"private snapshot")
ok(PL.Decode(PL.Encode(snap)).records[1].status=="Completed","serialize snapshot")

-- UI pages run with a lightweight frame/context stub; all calls have valid
-- sizes and data. Exercise tabs and run selection with real run history.
dofile(dir.."DungeonUI.lua")
local callbacks={}
local colors={white={},gold={},green={},card={},border={},muted={},dark={},dim={}}
local function geom(_,x,y,w,h) assert(type(x)=="number" and type(y)=="number" and w>=0 and h>=0,"bad layout"); return {} end
local ctx={width=648,canvas={},colors=colors,label=function(p,x,y,w,h,s) geom(p,x,y,w,h); assert(type(s)=="string" or s==nil,"invalid label") end,
  rect=geom,edge=function() end,action=function(p,x,y,w,h,s,fn) geom(p,x,y,w,h); callbacks[s]=fn; return {} end,
  wrapped=function(_,_,_,w,s) assert(w>0 and type(s)=="string"); return 30 end,fill=function()end,
  prompt=function()end,render=function() end,displayName=function(p) return p.name end,scroll={SetVerticalScroll=function() end}}
for _,name in ipairs({"Overview","Run history","Players","Hall of fame"}) do
  assert(PL.DrawDungeons(ctx,{})>0)
  callbacks[name]()
  assert(PL.DrawDungeons(ctx,{})>0)
end
PL.SelectDungeonReport(hist[1].base)
assert(PL.DrawDungeons(ctx,{})>0)
print("PASSED: run lifecycle, public meter isolation, loot, money, costs, encounters, deduplicated peer history, privacy scope, re-entry, reload, completion, and all four UI views.")
