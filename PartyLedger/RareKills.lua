-- XP-confirmed rare participation, without the restricted combat log.
-- The client must expose both a verified rare classification and the player's
-- named positive kill-XP message. No XP is inferred from proximity or loot.
local PL=PartyLedger
local try=PL.Try
local known,deaths,pending,seenLines,recentXP={},{},{},{},{}
local lastPrune=0
local MAX_RECORDS=100
local WINDOW=8
local function public(value,kind)
  if type(issecretvalue)=="function" then
    local ok,secret=pcall(issecretvalue,value)
    if not ok or secret then return nil end
  end
  if type(value)==kind then return value end
end
local function creature(guid)
  guid=public(guid,"string")
  if guid and #guid<=100 and guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-%d+%-%x+$") then return guid end
end
local function plain(value,max)
  value=public(value,"string")
  if not value then return nil end
  value=value:gsub("[%c|]",""):sub(1,max)
  if value~="" then return value end
end
local function scope()
  local group=PL.Init().group
  return group and type(group.id)=="string" and group.id or "__local"
end
local function localRecords()
  if type(PartyLedgerRareKills)~="table" then PartyLedgerRareKills={} end
  local group=scope()
  local r=PartyLedgerRareKills[group]
  if type(r)~="table" then r={}; PartyLedgerRareKills[group]=r end
  return r,group
end
local function valid(r)
  return type(r)=="table" and creature(r.guid) and type(r.name)=="string" and #r.name>0 and #r.name<=100
    and (r.rarity=="rare" or r.rarity=="rareelite") and type(r.zone)=="string" and #r.zone<=100
    and type(r.at)=="number" and r.at>0 and r.at<=PL.Now()+300 and r.at==math.floor(r.at)
    and type(r.xp)=="number" and r.xp>0 and r.xp<=10000000 and r.xp==math.floor(r.xp)
end
function PL.RareSnapshot()
  local r,group=localRecords()
  local out={}
  for i=1,math.min(#r,MAX_RECORDS) do if valid(r[i]) then out[#out+1]=r[i] end end
  return {group=group,records=out}
end
local function observe(unit)
  unit=public(unit,"string"); if not unit or unit=="" then return end
  local guid=creature(try(UnitGUID,unit))
  if not guid then return end
  local rank=public(try(UnitClassification,unit),"string")
  if rank~="rare" and rank~="rareelite" then return end
  local name=plain(try(UnitName,unit),100)
  if not name then return end
  local zone=plain(try(GetRealZoneText),100) or plain(try(GetZoneText),100) or "Unknown zone"
  local dead=public(try(UnitIsDead,unit),"boolean")
  if dead==nil then dead=public(try(UnitIsDeadOrGhost,unit),"boolean") end
  local old=known[guid]
  known[guid]={guid=guid,name=name,rarity=rank,zone=zone,seen=PL.Clock(),alive=(dead==false) or (old and old.alive==true),dead=dead==true}
  return known[guid]
end
local function scanTargets()
  observe("target"); observe("focus"); observe("mouseover"); observe("pettarget")
  if PL.GroupUnits then for _,u in ipairs(PL.GroupUnits()) do observe(u.."target") end end
end
local function prune()
  local now=PL.Clock()
  for guid,r in pairs(known) do if now-r.seen>900 then known[guid]=nil end end
  -- Bound the cache in unusually crowded areas; retain the latest sightings.
  local list={}
  for guid,r in pairs(known) do list[#list+1]={guid=guid,seen=r.seen} end
  if #list>200 then
    table.sort(list,function(a,b) return a.seen>b.seen end)
    for i=201,#list do known[list[i].guid]=nil end
  end
  for guid,r in pairs(deaths) do if now-r.clock>WINDOW*2 then deaths[guid]=nil end end
  for i=#pending,1,-1 do if now-pending[i].clock>WINDOW then table.remove(pending,i) end end
  for id,at in pairs(seenLines) do if now-at>30 then seenLines[id]=nil end end
  for k,at in pairs(recentXP) do if now-at>WINDOW then recentXP[k]=nil end end
  lastPrune=now
end
-- Localized WoW GlobalStrings use ordinary or positional %s/%d substitutions.
-- The first argument is the named creature; the second is awarded XP.
local function compile(fmt)
  if type(fmt)~="string" or fmt=="" then return end
  local parts,indices,ordinal={"^"},{},0
  local i=1
  while i<=#fmt do
    local tail=fmt:sub(i)
    local pos,kind=tail:match("^%%(%d+)%$([sd])")
    local token
    if pos then token="%"..pos.."$"..kind
    else kind=tail:match("^%%([sd])"); if kind then token="%"..kind end end
    if token then
      ordinal=ordinal+1; indices[#indices+1]=tonumber(pos) or ordinal
      parts[#parts+1]=kind=="s" and "(.-)" or "([%d,%. ]+)"
      i=i+#token
    elseif tail:sub(1,2)=="%%" then parts[#parts+1]="%%"; i=i+2
    else
      local ch=tail:sub(1,1); parts[#parts+1]=ch:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])","%%%1"); i=i+1
    end
  end
  if #indices<2 then return end
  parts[#parts+1]="$"
  return {pattern=table.concat(parts),indices=indices}
end
local patterns={}
for _,key in ipairs({"COMBATLOG_XPGAIN_EXHAUSTION1_GROUP","COMBATLOG_XPGAIN_EXHAUSTION1_RAID","COMBATLOG_XPGAIN_EXHAUSTION1",
  "COMBATLOG_XPGAIN_EXHAUSTION2_GROUP","COMBATLOG_XPGAIN_EXHAUSTION2_RAID","COMBATLOG_XPGAIN_EXHAUSTION2",
  "COMBATLOG_XPGAIN_FIRSTPERSON_GROUP","COMBATLOG_XPGAIN_FIRSTPERSON_RAID","COMBATLOG_XPGAIN_FIRSTPERSON"}) do
  local p=compile(_G[key]); if p then patterns[#patterns+1]=p end
end
local function parseXP(message)
  message=public(message,"string"); if not message or #message>1000 then return end
  local function result(name,xp)
    name=plain(name,100)
    if type(xp)=="string" then xp=tonumber((xp:gsub("[,%s%.]",""))) end
    if name and xp and xp>0 and xp<=10000000 and xp==math.floor(xp) then return name,xp end
  end
  for _,p in ipairs(patterns) do
    local captures={message:match(p.pattern)}
    if #captures>0 then
      local name,xp
      for i,k in ipairs(p.indices) do if k==1 then name=captures[i] elseif k==2 then xp=captures[i] end end
      local n,v=result(name,xp); if n then return n,v end
    end
  end
  -- English fallback for builds that omit the GlobalStrings. Require the
  -- named death sentence, never quest, discovery or unnamed XP text.
  local n,xp,tail=message:match("^(.+) dies, you gain ([%d,]+) experience%.(.*)$")
  if n and (tail=="" or tail:match("^%s*%b()%s*$")) then return result(n,xp) end
end
local function save(death,xp)
  local r=death.rare
  local rows=localRecords()
  for _,old in ipairs(rows) do
    if type(old)=="table" and old.guid==r.guid and type(old.at)=="number" and math.abs(old.at-death.at)<=15 then return end
  end
  table.insert(rows,1,{guid=r.guid,name=r.name,rarity=r.rarity,zone=r.zone,at=death.at,xp=xp})
  while #rows>MAX_RECORDS do table.remove(rows) end
  if PL.OnData then PL.OnData() end
end
local function match()
  -- Never credit a corpse without this character's named, positive XP event.
  for i=#pending,1,-1 do
    local x=pending[i]; local candidate,count=nil,0
    for _,d in pairs(deaths) do
      if not d.used and d.group==x.group and d.rare.name==x.name and math.abs(d.clock-x.clock)<=WINDOW then
        count=count+1; candidate=d
      end
    end
    if count==1 then
      candidate.used=true
      if x.group==scope() then save(candidate,x.xp) end
      table.remove(pending,i)
    end
  end
end
local function noteDeath(guid)
  guid=creature(guid); if not guid then return end
  local old=deaths[guid]
  if old and PL.Clock()-old.clock<=WINDOW*2 then return end
  local r=known[guid]
  if not r then
    local unit=public(try(UnitTokenFromGUID,guid),"string")
    if unit then observe(unit) end
    scanTargets(); r=known[guid]
  end
  if r and PL.Clock()-r.seen<=900 then
    deaths[guid]={rare=r,clock=PL.Clock(),at=PL.Now(),group=scope()}
    match()
  end
end
local function noteXP(message,lineID)
  local name,xp=parseXP(message)
  if not name then return end
  lineID=public(lineID,"number")
  if lineID and lineID>0 then
    if seenLines[lineID] then return end
    seenLines[lineID]=PL.Clock()
  end
  -- No line ID on some clients; suppress indistinguishable repeated messages
  -- within a short interval instead of crediting a later kill with stale XP.
  local signature=name.."|"..tostring(xp)
  if not lineID or lineID<=0 then
    if recentXP[signature] and PL.Clock()-recentXP[signature]<2 then return end
  end
  recentXP[signature]=PL.Clock()
  pending[#pending+1]={name=name,xp=xp,clock=PL.Clock(),group=scope()}
  while #pending>32 do table.remove(pending,1) end
  -- A confirmed alive-to-dead target is a conservative fallback when the
  -- client withholds the party-kill/death event. A previously dead rare seen
  -- for the first time never qualifies through this fallback.
  for _,unit in ipairs({"target","focus","mouseover","pettarget"}) do
    local r=observe(unit)
    if r and r.alive and r.dead and r.name==name then noteDeath(r.guid) end
  end
  match()
end
local frame=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED","UPDATE_MOUSEOVER_UNIT","UNIT_TARGET","UNIT_CLASSIFICATION_CHANGED","NAME_PLATE_UNIT_ADDED","PARTY_KILL","UNIT_DIED","CHAT_MSG_COMBAT_XP_GAIN"}) do
  pcall(frame.RegisterEvent,frame,e)
end
frame:SetScript("OnEvent",function(_,event,a,b,...)
  if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
    known={}; deaths={}; pending={}; seenLines={}; recentXP={}; scanTargets(); return
  end
  if PL.Clock()-lastPrune>=30 then prune() end
  if event=="NAME_PLATE_UNIT_ADDED" or event=="UNIT_CLASSIFICATION_CHANGED" then observe(a)
  elseif event=="UNIT_TARGET" then
    local u=public(a,"string")
    if u then observe(u.."target") end
  elseif event=="PARTY_KILL" then prune(); noteDeath(b)
  elseif event=="UNIT_DIED" then prune(); noteDeath(a)
  elseif event=="CHAT_MSG_COMBAT_XP_GAIN" then
    prune()
    -- lineID is chat event argument 11, after the two named payload args.
    noteXP(a,select(9,...))
  else scanTargets() end
end)

-- Merge the same spawn death across members, but credit only independently
-- reported local XP records. Never infer any other player's involvement.
function PL.RareLog(entries)
  local group=scope()
  local flat={}
  local localName=PL.UnitFullName("player")
  for _,e in ipairs(entries or {}) do
    local d=e.d
    if type(d)=="table" and PL.Visible(d.name,true) then
      local snapshot=PL.SameName(d.name,localName) and PL.RareSnapshot() or d.rareKills
      if type(snapshot)=="table" and snapshot.group==group and type(snapshot.records)=="table" then
        for i=1,math.min(#snapshot.records,MAX_RECORDS) do
          local r=snapshot.records[i]
          if valid(r) then flat[#flat+1]={character=d.name,record=r} end
        end
      end
    end
  end
  table.sort(flat,function(a,b) return a.record.at>b.record.at end)
  local rows,byGUID={},{}
  for _,item in ipairs(flat) do
    local r=item.record
    local possible=byGUID[r.guid] or {}; byGUID[r.guid]=possible
    local row
    for _,candidate in ipairs(possible) do if math.abs(candidate.at-r.at)<=15 then row=candidate; break end end
    if not row then
      row={guid=r.guid,name=r.name,zone=r.zone,rarity=r.rarity,at=r.at,players={},seen={}}
      rows[#rows+1]=row; possible[#possible+1]=row
    end
    local k=PL.NameKey(item.character)
    if k~="" and not row.seen[k] then
      row.seen[k]=true; row.players[#row.players+1]={name=item.character,xp=r.xp}
    end
  end
  for _,r in ipairs(rows) do table.sort(r.players,function(a,b) return a.name:lower()<b.name:lower() end) end
  return rows
end
