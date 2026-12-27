-- PartyAtlas dungeon history. Only public, non-secret game data is retained.
-- Forever prohibits the unfiltered combat log. Never register it, reset the
-- native meter, change game settings, or attempt to inspect protected values.
local PL=PartyLedger
local try=PL.Try
local LIMIT,SHARED,GRACE=40,12,120
local fields={"damage","healing","absorbs","interrupts","taken","meterDeaths","dispels"}
local enumNames={"DamageDone","HealingDone","Absorbs","Interrupts","DamageTaken","Deaths","Dispels"}
local categories={"combat","recovery","mana","other","unknown"}
local active,db,clock,units,dead,low,wasCombat,wasWipe
local meterDirty,forceFinish,started=false,false,false
local localCombat
local meterRefresh={}
local function public(v,t)
  if type(issecretvalue)=="function" then
    local ok,s=pcall(issecretvalue,v)
    if not ok or s then return nil end
  end
  if type(v)==t then return v end
end
local function number(v,max)
  v=public(v,"number")
  if v and v==v and v>=0 and v<=(max or 1e12) then return v end
end
local function str(v,max)
  v=public(v,"string")
  if v then v=v:gsub("[%c|]",""):sub(1,max or 100); if v~="" then return v end end
end
local function boolean(v)
  local b=public(v,"boolean"); if b~=nil then return b end
  local n=public(v,"number"); if n==0 then return false elseif n==1 then return true end
end
local function nameFor(u)
  -- The existing name helper normalizes Forever surnames. Check secret
  -- outputs before attempting any normalization.
  local full=public(try(GetUnitName,u,true),"string")
  if full and PL.FullName(full) then return PL.FullName(full) end
  local function two(fn)
    local a,b=try(fn,u); a=public(a,"string"); b=public(b,"string")
    if a then return PL.FullName(a) or (b and PL.FullName(a.." "..b)) end
  end
  return two(UnitFullName) or two(UnitName)
end
local function scope()
  local g=PL.Init().group
  return g and type(g.id)=="string" and g.id or "__local"
end
local function store()
  if type(PartyLedgerDungeonRuns)~="table" then PartyLedgerDungeonRuns={} end
  db=PartyLedgerDungeonRuns
  if type(db.history)~="table" then db.history={} end
  return db
end
local function records(group)
  local d=store()
  if type(d.history[group])~="table" then d.history[group]={} end
  return d.history[group]
end
local function change()
  if PL.OnData then PL.OnData() end
end
local function instance()
  local inside,kind=try(IsInInstance)
  inside=boolean(inside); kind=public(kind,"string")
  if inside==nil then return nil end
  if not inside or kind~="party" then return false end
  local n,typ,difficulty,_,_,_,_,map=try(GetInstanceInfo)
  n=str(n) or str(try(GetRealZoneText))
  if not n then return nil end
  return n,number(map,1000000) or 0,number(difficulty,10000) or 0
end
local function sameInstance(r,n,map,diff)
  return r.zone==n and (r.map==0 or map==0 or r.map==map) and (r.difficulty==0 or diff==0 or r.difficulty==diff)
end
local function count(t) local n=0; for _ in pairs(t or {}) do n=n+1 end; return n end
local function meterAPI()
  if type(C_DamageMeter)~="table" or type(Enum)~="table" or type(Enum.DamageMeterType)~="table" then return end
  if boolean(try(C_DamageMeter.IsDamageMeterAvailable))~=true then return end
  return C_DamageMeter
end
local function sessionList()
  local api=meterAPI()
  if not api then return end
  local list=public(try(api.GetAvailableCombatSessions),"table")
  if not list then return end
  local out={}
  for i=1,math.min(#list,250) do
    local s=public(list[i],"table")
    local id=s and number(s.sessionID,1e12)
    if id then out[tostring(id)]=id end
  end
  return out,api
end
local function roster()
  local me=nameFor("player")
  if not me then return {} end
  local list={"player"}
  for _,u in ipairs(PL.GroupUnits and PL.GroupUnits() or {}) do list[#list+1]=u end
  local out={}; local total=0
  for _,u in ipairs(list) do
    if u=="player" or boolean(try(UnitExists,u))==true then
      total=total+1
      local name=nameFor(u)
      local k=name and PL.NameKey(name)
      if k and k~="" and not out[k] then
        -- Track only the character and actual party members in the same
        -- private roster; outsiders are not transmitted as performance rows.
        if u=="player" or (active.group~="__local" and try(PL.Visible,name,true)) then
          local guid=str(try(UnitGUID,u))
          if active.players[k] or count(active.players)<12 then
            local p=active.players[k] or {name=name,deaths=0,lowMana=0}
            active.players[k]=p
            if guid then p.guid=guid end
            out[k]=u
          end
        end
      end
    end
  end
  return out,total
end
local function baseline()
  local ids=sessionList()
  if ids then active.meterBaseline=ids else active.meterBaseline=nil end
end
local function inCombat()
  if localCombat~=nil then return localCombat end
  return boolean(try(UnitAffectingCombat,"player"))
end
local function meterSample()
  if not active or active.pausedAt or active.meterReset then return end
  if inCombat()~=false then return end
  local ids,api=sessionList()
  if not ids then return end
  -- Never include old sessions (e.g. outdoor combat or a previous dungeon).
  if not active.meterBaseline then
    active.meterBaseline=ids
    active.meterPartial=true
    return
  end
  local lookup={}
  for k,p in pairs(active.players) do if p.guid then lookup[p.guid]=k end end
  local myKey=PL.NameKey(active.observer)
  local keys=Enum.DamageMeterType
  active.meterAttempts=active.meterAttempts or {}
  for id,n in pairs(ids) do
    if not active.meterBaseline[id] and ((not active.meterSessions[id] and count(active.meterSessions)<160 and (meterRefresh[id] or (active.meterAttempts[id] or 0)<3)) or (active.meterSessions[id] and meterRefresh[id])) then
      active.meterAttempts[id]=(active.meterAttempts[id] or 0)+1
      local saved=active.meterSessions[id] or {}
      local got=false
      for i,f in ipairs(fields) do
        local kind=keys[enumNames[i]]
        if type(kind)=="number" then
          local session=public(try(api.GetCombatSessionFromID,n,kind),"table")
          local src=session and public(session.combatSources,"table")
          if src then
            local values={}
            for j=1,math.min(#src,100) do
              local row=public(src[j],"table")
              if row then
                local guid=public(row.sourceGUID,"string")
                local k=(guid and lookup[guid]) or (public(row.isLocalPlayer,"boolean")==true and myKey)
                local v=number(row.totalAmount)
                if k and v then values[k]=(values[k] or 0)+v end
              end
            end
            if next(values) then saved[f]=values; got=true end
          end
        end
      end
      if got then active.meterSessions[id]=saved else active.meterPartial=true end
      meterRefresh[id]=nil
    end
  end
end
local function sample()
  if not active or active.pausedAt then return end
  local now=PL.Clock()
  local dt=clock and math.max(0,now-clock) or 0
  clock=now
  -- Do not count loading, logout, or long UI stalls as combat or recovery.
  if dt>5 then dt=0; active.timePartial=true end
  active.lastAt=PL.Now()
  local partySize
  units,partySize=roster()
  local anyCombat,combatKnown,anyDead,allDead,deadKnown,allKnown,anyLow=false,false,false,true,false,true,false
  local members,lowCount=0,0
  for k,u in pairs(units) do
    members=members+1
    local p=active.players[k]
    local combat
    if u=="player" then combat=inCombat() else combat=boolean(try(UnitAffectingCombat,u)) end
    if combat~=nil then combatKnown=true; if combat then anyCombat=true end else allKnown=false end
    local isDead=boolean(try(UnitIsDeadOrGhost,u))
    if isDead~=nil then
      deadKnown=true
      if isDead then anyDead=true else allDead=false end
      if dead[k]==false and isDead then p.deaths=p.deaths+1 end
      dead[k]=isDead
      p.deathObserved=true
    else allDead=false; allKnown=false; dead[k]=nil end
    local powerType=number(try(UnitPowerType,u),100)
    if powerType==0 and isDead==false then
      local cur=number(try(UnitPower,u,0))
      local max=number(try(UnitPowerMax,u,0))
      if cur and max and max>0 then
        p.manaObserved=true
        if cur/max<.2 then anyLow=true; lowCount=lowCount+1; p.lowMana=p.lowMana+dt end
      end
    end
  end
  if members>=2 and members==partySize and allDead and allKnown and deadKnown then
    if wasWipe==false then active.wipes=active.wipes+1 end
    wasWipe=true
  elseif members==partySize and deadKnown and not allDead then wasWipe=false end
  if combatKnown then
    if anyCombat and wasCombat==false then
      active.pulls=active.pulls+1
      if low and low>0 then active.lowPulls=active.lowPulls+1 end
    end
    wasCombat=anyCombat
  else wasCombat=nil end
  low=lowCount
  local bucket=anyCombat and "combat" or (anyDead and "recovery" or (anyLow and "mana" or (allKnown and combatKnown and "other" or "unknown")))
  active.seconds[bucket]=active.seconds[bucket]+dt
  active.duration=active.duration+dt
end
local function report(r,live)
  local out={id=r.id,zone=r.zone,map=r.map,difficulty=r.difficulty,observer=r.observer,
    start=r.start,finish=r.finish or r.lastAt,status=r.status or (r.pausedAt and "Paused" or "In progress"),
    duration=math.floor(r.duration+.5),seconds={},wipes=r.wipes,pulls=r.pulls,lowPulls=r.lowPulls,kills=r.kills,
    bosses={},players={},gold=r.gold,lootValue=r.lootValue,unknownLoot=r.unknownLoot,lootCount=r.lootCount,cost=r.cost,
    meterPartial=r.meterPartial or r.meterReset or count(r.meterSessions)<r.pulls or false,timePartial=r.timePartial or false,sessionCount=count(r.meterSessions),items={}}
  for _,f in ipairs(categories) do out.seconds[f]=math.floor(r.seconds[f]+.5) end
  for _,b in ipairs(r.bosses) do out.bosses[#out.bosses+1]={name=b.name,at=b.at} end
  for k,p in pairs(r.players) do
    out.players[k]={name=p.name,deaths=p.deathObserved and p.deaths or nil,lowMana=p.manaObserved and math.floor(p.lowMana+.5) or nil,killingBlows=p.killingBlows}
  end
  for _,session in pairs(r.meterSessions) do
    for _,f in ipairs(fields) do
      for k,v in pairs(session[f] or {}) do
        local p=out.players[k]
        if p then p[f]=(p[f] or 0)+v end
      end
    end
  end
  -- Real observed local death transitions and native death totals are
  -- independent coverage. Never sum them.
  for _,p in pairs(out.players) do if p.meterDeaths~=nil then p.deaths=math.max(p.deaths or 0,p.meterDeaths) end end
  for _,it in pairs(r.items) do out.items[#out.items+1]={name=it.name,id=it.id,qty=it.qty,value=it.value,unknown=it.unknown} end
  table.sort(out.items,function(a,b) return a.name<b.name end)
  return out
end
local function announce(r)
  if not DEFAULT_CHAT_FRAME or not DEFAULT_CHAT_FRAME.AddMessage then return end
  local d=report(r)
  local deaths=0
  for _,p in pairs(d.players) do deaths=deaths+(p.deaths or 0) end
  local joke=deaths>0 and "The floor has been thoroughly inspected." or "The goblins are suspicious of this competence."
  DEFAULT_CHAT_FRAME:AddMessage("|cffdfb56bPartyAtlas|r "..PL.Text(d.zone,100).." saved • "..math.floor(d.duration/60).."m "..(d.duration%60).."s • "..deaths.." observed deaths. "..joke.." Open Dungeons for the report.")
end
local function finish(status,skipSample)
  if not active then return end
  local r=active
  if not skipSample and not r.pausedAt then sample(); meterSample() end
  forceFinish=false; meterDirty=false; meterRefresh={}
  r.status=status; r.finish=r.lastAt or PL.Now()
  local d=report(r)
  local hist=records(r.group)
  table.insert(hist,1,d)
  while #hist>LIMIT do table.remove(hist) end
  store().active=nil; active=nil
  if status=="Completed" then
    db.hold={zone=r.zone,map=r.map,difficulty=r.difficulty,group=r.group}
    announce(r)
    if PL.DungeonReportReady then PL.DungeonReportReady(d) end
  end
  change()
end
local function begin(n,map,diff)
  local me=nameFor("player")
  if not me then return end
  local now=PL.Now()
  if now<=0 then return end
  active={id=tostring(now).."-"..tostring(math.random(100000,999999)),group=scope(),observer=me,
    zone=n,map=map,difficulty=diff,start=now,lastAt=now,duration=0,seconds={combat=0,recovery=0,mana=0,other=0,unknown=0},
    players={},bosses={},kills=0,killGUIDs={},wipes=0,pulls=0,lowPulls=0,gold=0,lootValue=0,unknownLoot=0,lootCount=0,items={},meterSessions={}}
  store().active=active
  dead={}; wasCombat=nil; wasWipe=nil; low=nil; clock=PL.Clock()
  baseline()
  if not active.meterBaseline then active.meterPartial=true end
  sample(); change()
end
local function check()
  if not started then return end
  local n,map,diff=instance()
  if n==nil then return end
  local now=PL.Now()
  if active and active.group~=scope() then finish("Incomplete",true) end
  if not n then
    if db.hold then db.hold=nil end
    if active and not active.pausedAt then active.pausedAt=now; clock=nil; change() end
    if active and now-active.pausedAt>=GRACE then finish("Incomplete") end
    return
  end
  if active then
    if not sameInstance(active,n,map,diff) or now-(active.pausedAt or active.lastAt)>GRACE then finish("Incomplete",true)
    elseif active.pausedAt then
      active.pausedAt=nil; clock=PL.Clock(); dead={}; wasCombat=nil; low=nil; wasWipe=nil; active.timePartial=true
      -- Do not capture sessions that appeared while outside the instance.
      local ids=sessionList()
      if ids then for id,v in pairs(ids) do if not active.meterSessions[id] then active.meterBaseline=active.meterBaseline or {}; active.meterBaseline[id]=v end end end
      change()
    end
  end
  if not active then
    if db.hold and db.hold.group==scope() and sameInstance(db.hold,n,map,diff) then return end
    db.hold=nil; begin(n,map,diff)
  end
end
function PL.DungeonHasActive() return active~=nil and active.group==scope() end
function PL.DungeonActive()
  if active and active.group==scope() then return report(active,true) end
end
function PL.DungeonComplete()
  local n,map,diff=instance()
  if not active or active.pausedAt or active.group~=scope() or not n or not sameInstance(active,n,map,diff) then return false,"No active dungeon run." end
  if inCombat()~=false then return false,"Finish combat before completing the run." end
  finish("Completed"); return true,"Dungeon recorded."
end
function PL.DungeonEnd()
  if not active then return false,"No active dungeon run." end
  if not active.pausedAt and inCombat()~=false then return false,"Finish combat before ending the run." end
  local r=active; local inside=instance()
  finish("Incomplete")
  if inside then db.hold={zone=r.zone,map=r.map,difficulty=r.difficulty,group=r.group} end
  return true,"Incomplete run saved."
end
function PL.DungeonStart()
  if active then return false,"A run is already being tracked." end
  local n,map,diff=instance()
  if not n then return false,"Enter a dungeon first." end
  if inCombat()~=false then return false,"Wait until combat ends." end
  db.hold=nil; begin(n,map,diff); return true,"New dungeon run started."
end
function PL.DungeonCost(copper)
  copper=number(copper,1e10)
  if not active or active.group~=scope() or not copper then return false,"Enter a non-negative copper amount for the active run." end
  active.cost=math.floor(copper+.5); change(); return true,"Estimated consumable cost recorded."
end
function PL.DungeonSetSavedCost(id,copper)
  copper=number(copper,1e10)
  if type(id)~="string" or not copper then return false,"Enter a non-negative gold amount." end
  for _,r in ipairs(records(scope())) do
    if r.id==id then r.cost=math.floor(copper+.5); change(); return true,"Estimated consumable cost updated." end
  end
  return false,"Run not found in your local history."
end
local function loot(message)
  message=public(message,"string")
  if not message or #message>1500 or not message:match("^You receive loot:") then return end
  local id=tonumber(message:match("|Hitem:(%d+)"))
  local nm=str(message:match("|h%[(.-)%]|h"),100)
  if not id or not nm then return end
  local qty=number(tonumber(message:match("|h|rx(%d+)") or message:match("|hx(%d+)")),10000) or 1
  if qty<1 then return end
  local price
  local api=Auctionator and Auctionator.API and Auctionator.API.v1
  if api then price=number(try(api.GetAuctionPriceByItemID,"PartyAtlas",id),1e10); if price==0 then price=nil end end
  local it=active.items[tostring(id)]
  if not it and count(active.items)<60 then it={name=nm,id=id,qty=0,value=0,unknown=0}; active.items[tostring(id)]=it end
  active.lootCount=active.lootCount+qty
  if price then active.lootValue=active.lootValue+price*qty else active.unknownLoot=active.unknownLoot+qty end
  if it then it.qty=it.qty+qty; if price then it.value=it.value+price*qty else it.unknown=it.unknown+qty end end
end
local function money(message)
  message=public(message,"string")
  if not message or #message>500 then return end
  -- English self-only coin loot messages; do not treat wallet changes,
  -- trades, AH mail, or someone else's loot as dungeon income.
  local rest=message:match("^You loot (.+)%.$") or message:match("^Your share of the loot is (.+)%.$") or message:match("^You loot (.+)$") or message:match("^Your share of the loot is (.+)$")
  if not rest then return end
  rest=rest:gsub(",",""):lower()
  local g=tonumber(rest:match("(%d+) gold")) or 0
  local s=tonumber(rest:match("(%d+) silver")) or 0
  local c=tonumber(rest:match("(%d+) copper")) or 0
  local v=number(g*10000+s*100+c,1e10)
  if v and v>0 then active.gold=active.gold+v end
end
local function kill(attacker,guid)
  attacker=public(attacker,"string"); guid=public(guid,"string")
  if not guid or #guid>100 or not guid:match("^Creature%-") then return end
  if not active.killGUIDs[guid] and active.kills<4000 then
    active.killGUIDs[guid]=true; active.kills=active.kills+1
    if attacker then for _,p in pairs(active.players) do if p.guid==attacker then p.killingBlows=(p.killingBlows or 0)+1; break end end end
  end
end
-- Validate and copy synced reports: no untrusted markup, arbitrary nested
-- structures or unbounded collections reach the dashboard.
local function clean(r,observer)
  if type(r)~="table" or type(r.observer)~="string" or not PL.SameName(r.observer,observer) then return end
  local id,zone=str(r.id,80),str(r.zone,100)
  local start,fin=number(r.start,PL.Now()+300),number(r.finish,PL.Now()+300)
  if not id or not zone or not start or not fin or start<=0 or fin<start or fin-start>86400*2 then return end
  if r.status~="Completed" and r.status~="Incomplete" then return end
  local v={id=id,zone=zone,observer=observer,map=number(r.map,1e6) or 0,difficulty=number(r.difficulty,1e4) or 0,start=start,finish=fin,status=r.status,
    duration=number(r.duration,172800) or 0,seconds={},players={},bosses={},items={},meterPartial=r.meterPartial==true,timePartial=r.timePartial==true}
  for _,k in ipairs({"wipes","pulls","lowPulls","kills","gold","lootValue","unknownLoot","lootCount","cost","sessionCount"}) do v[k]=number(r[k],1e12); if k~="cost" and v[k]==nil then v[k]=0 end end
  for _,k in ipairs(categories) do v.seconds[k]=type(r.seconds)=="table" and number(r.seconds[k],172800) or 0; v.seconds[k]=v.seconds[k] or 0 end
  if type(r.players)=="table" then
    local i=0
    for k,p in pairs(r.players) do
      i=i+1; if i>16 then break end
      if type(k)=="string" and type(p)=="table" and type(p.name)=="string" and PL.NameKey(p.name)==k and PL.Visible(p.name,true) then
        local row={name=PL.FullName(p.name),deaths=number(p.deaths,10000),lowMana=number(p.lowMana,172800),killingBlows=number(p.killingBlows,10000)}
        for _,f in ipairs(fields) do row[f]=number(p[f]) end
        v.players[k]=row
      end
    end
  end
  if type(r.bosses)=="table" then for i=1,math.min(#r.bosses,30) do local b=r.bosses[i]; if type(b)=="table" and str(b.name) and number(b.at,fin+300) then v.bosses[#v.bosses+1]={name=str(b.name),at=b.at} end end end
  if type(r.items)=="table" then for i=1,math.min(#r.items,60) do
    local it=r.items[i]
    if type(it)=="table" and str(it.name) and number(it.id,1e8) and number(it.qty,1e6) then v.items[#v.items+1]={name=str(it.name),id=it.id,qty=it.qty,value=number(it.value) or 0,unknown=number(it.unknown,1e6) or 0} end
  end end
  return v
end
function PL.DungeonSnapshot()
  local group=scope(); local rows=records(group); local out={}
  -- Keep the field compact for existing deferred private snapshot sync.
  for i=1,math.min(#rows,SHARED) do
    local r={}; for k,v in pairs(rows[i]) do if k~="items" then r[k]=v end end
    r.items={}; for j=1,math.min(15,#(rows[i].items or {})) do r.items[j]=rows[i].items[j] end
    out[#out+1]=r
  end
  return {group=group,records=out}
end
local function coincides(a,b)
  if not sameInstance(a,b.zone,b.map,b.difficulty) or PL.SameName(a.observer,b.observer) then return false end
  -- Both observers must have actually seen each other in the party. Match
  -- near-simultaneous starts with overlapping runs, never merely same dungeon.
  local ak,bk=PL.NameKey(a.observer),PL.NameKey(b.observer)
  if not a.players[bk] or not b.players[ak] then return false end
  if math.abs(a.start-b.start)>120 then return false end
  return math.min(a.finish,b.finish)-math.max(a.start,b.start)>=math.min(10,a.duration,b.duration)
end
function PL.DungeonHistory(entries)
  local group=scope(); local mine=nameFor("player"); local flat={}
  if not mine then return {} end
  for _,r in ipairs(records(group)) do local v=clean(r,mine); if v then flat[#flat+1]=v end end
  for _,e in ipairs(entries or {}) do
    local d=e.d
    if type(d)=="table" and type(d.name)=="string" and not PL.SameName(d.name,mine) and PL.Visible(d.name,true) then
      local s=d.dungeons
      if type(s)=="table" and s.group==group and type(s.records)=="table" then
        for i=1,math.min(#s.records,SHARED) do local v=clean(s.records[i],d.name); if v then flat[#flat+1]=v end end
      end
    end
  end
  table.sort(flat,function(a,b) if a.start==b.start then return a.observer<b.observer end; return a.start>b.start end)
  local runs={}
  for _,r in ipairs(flat) do
    local joined
    for _,run in ipairs(runs) do
      local ok=true
      for _,x in ipairs(run.reports) do if not coincides(r,x) then ok=false; break end end
      if ok then joined=run; break end
    end
    if not joined then joined={reports={}}; runs[#runs+1]=joined end
    joined.reports[#joined.reports+1]=r
  end
  for _,run in ipairs(runs) do
    -- Pick one observer for shared timings / pulls / kills; don't sum them.
    local rep=run.reports[1]
    for _,r in ipairs(run.reports) do
      if (r.status=="Completed" and rep.status~="Completed") or (r.status==rep.status and r.duration>rep.duration) then rep=r end
    end
    run.base=rep; run.key=rep.observer.."|"..rep.id; run.players={}; run.gold=0; run.value=0; run.unpriced=0; run.cost=0; run.costReports=0
    local best={}
    for _,r in ipairs(run.reports) do
      run.gold=run.gold+r.gold; run.value=run.value+r.lootValue; run.unpriced=run.unpriced+r.unknownLoot
      if r.cost~=nil then run.cost=run.cost+r.cost; run.costReports=run.costReports+1 end
      for k,p in pairs(r.players) do
        local x=run.players[k] or {name=p.name}
        run.players[k]=x; best[k]=best[k] or {}
        -- One observer per metric; no double count when groupmates sync.
        for _,f in ipairs({"damage","healing","absorbs","interrupts","taken","dispels","deaths","lowMana","killingBlows"}) do
          local score=(r.sessionCount or 0)*100000+r.duration
          if f=="deaths" or f=="lowMana" or f=="killingBlows" then score=r.duration end
          if p[f]~=nil and (not best[k][f] or score>best[k][f]) then x[f]=p[f]; best[k][f]=score end
        end
      end
    end
  end
  table.sort(runs,function(a,b) return a.base.start>b.base.start end)
  return runs
end
local frame=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","PLAYER_LOGOUT","GROUP_ROSTER_UPDATE",
  "PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","PLAYER_DEAD","ENCOUNTER_END","LFG_COMPLETION_REWARD","CHALLENGE_MODE_COMPLETED",
  "DAMAGE_METER_COMBAT_SESSION_UPDATED","DAMAGE_METER_CURRENT_SESSION_UPDATED","DAMAGE_METER_RESET","PARTY_KILL","CHAT_MSG_LOOT","CHAT_MSG_MONEY"}) do pcall(frame.RegisterEvent,frame,e) end
frame:SetScript("OnEvent",function(_,event,a,b,c,d,e)
  if event=="PLAYER_LOGIN" then
    store(); active=type(db.active)=="table" and db.active or nil
    started=true; dead={}; clock=nil; wasCombat=nil; wasWipe=nil; low=nil
    if active then active.timePartial=true end
    return
  end
  if not started then return end
  if event=="PLAYER_REGEN_DISABLED" then localCombat=true elseif event=="PLAYER_REGEN_ENABLED" then localCombat=false end
  if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" or event=="GROUP_ROSTER_UPDATE" then
    if event=="PLAYER_ENTERING_WORLD" then localCombat=boolean(try(UnitAffectingCombat,"player")) end
    check(); return end
  if not active then return end
  if event=="PLAYER_LOGOUT" then if not active.pausedAt then sample(); meterSample(); active.pausedAt=PL.Now() end; return end
  if active.pausedAt or active.group~=scope() then return end
  if event=="DAMAGE_METER_COMBAT_SESSION_UPDATED" or event=="DAMAGE_METER_CURRENT_SESSION_UPDATED" then
    if event=="DAMAGE_METER_COMBAT_SESSION_UPDATED" then local id=number(b,1e12); if id and count(meterRefresh)<250 then meterRefresh[tostring(id)]=true end end
    meterDirty=true; return
  end
  local n,map,diff=instance()
  if not n or not sameInstance(active,n,map,diff) then return end
  if event=="DAMAGE_METER_RESET" then
    -- Automatic/manual reset can reuse session IDs; freeze recorded
    -- totals rather than accidentally duplicate or import unrelated fights.
    if count(active.meterSessions)>0 or active.duration>5 then
      active.meterReset=true; active.meterPartial=true
    else baseline() end
  elseif event=="DAMAGE_METER_COMBAT_SESSION_UPDATED" or event=="DAMAGE_METER_CURRENT_SESSION_UPDATED" or event=="PLAYER_REGEN_ENABLED" then meterDirty=true; sample()
  elseif event=="PLAYER_REGEN_DISABLED" then sample()
  elseif event=="PLAYER_DEAD" then
    local k=PL.NameKey(active.observer); local p=active.players[k]
    if p and dead[k]~=true then p.deaths=p.deaths+1; p.deathObserved=true; dead[k]=true end
  elseif event=="PARTY_KILL" then kill(a,b)
  elseif event=="CHAT_MSG_LOOT" then loot(a)
  elseif event=="CHAT_MSG_MONEY" then money(a)
  elseif event=="ENCOUNTER_END" then
    local nm=str(b)
    if nm and number(e,1)==1 and #active.bosses<30 then
      local prev=active.bosses[#active.bosses]
      if not prev or prev.name~=nm or PL.Now()-prev.at>10 then active.bosses[#active.bosses+1]={name=nm,at=PL.Now()} end
    end
  elseif event=="LFG_COMPLETION_REWARD" or event=="CHALLENGE_MODE_COMPLETED" then forceFinish=true end
end)
local elapsed,meterElapsed=0,0
frame:SetScript("OnUpdate",function(_,dt)
  if not started then return end
  elapsed=elapsed+dt; meterElapsed=meterElapsed+dt
  if elapsed<1 then return end
  elapsed=0; check()
  if not active or active.pausedAt then forceFinish=false; meterDirty=false; return end
  sample()
  if meterElapsed>=5 or meterDirty then
    if inCombat()==false then meterSample(); meterDirty=false; meterElapsed=0 end
  end
  if forceFinish and inCombat()==false then forceFinish=false; finish("Completed") end
end)
