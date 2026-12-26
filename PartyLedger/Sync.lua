local PL=PartyLedger
local try=PL.Try
local prefix="PartyAtlas070"
local apiSend=(C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
local apiRegister=(C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
local frame=CreateFrame("Frame")
local incoming,queue,presence,sent,probeAt,lastAttempt={},{},{},{},{},{}
local OFFLINE_RETRY=600
local financeSent,feedbackSent={},{}
local availability,availabilityAt={},-100
local availabilityPrevious={}
local manualWhisper={}
local systemFilterReady=false
local function chatInvite(m) if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then DEFAULT_CHAT_FRAME:AddMessage("|cffdfb56bPartyAtlas|r "..PL.Text(m,250)) end end
local seq,elapsed,poll,heart=0,0,30,60
local initialized=false
local rosterConfirmedAt
local diagnostics={registered="Not initialized",lastSend="None",lastReceive="None",rx=0}
local inviteState,routes={},{}
local sendPause=0
function PL.CommDiagnostics() return diagnostics end
function PL.InviteStatus() return inviteState end
local function say(m) PL.Notice(m) end
local function nameFor(unit)
  local full=PL.FullName(try(GetUnitName,unit,true))
  if full then return full end
  local n,surname=try(UnitFullName,unit)
  if not n then n,surname=try(UnitName,unit) end
  if type(n)=="string" then
    return PL.FullName(n) or (type(surname)=="string" and PL.FullName(n.." "..surname))
  end
end
PL.UnitFullName=nameFor
local function key(n) return PL.NameKey(n) end
local function selfName() return nameFor("player") end
local function canonical(n) return PL.FullName(n) end
local function first(n) return PL.ShortName(n):lower() end
-- Migrate aliases, records and old surname-as-realm keys. Never merge different
-- GUIDs or grant permissions merely because two players have the same first name.
local function migrate(db)
  local oldMembers,oldAliases=db.members,db.aliases
  local members,aliases,byFirst={}, {}, {}
  local function remember(n)
    local k=key(n); if k=="" then return end
    local f=first(n); byFirst[f]=byFirst[f] or {}; byFirst[f][k]=n
  end
  remember(selfName() or "")
  for k,d in pairs(oldMembers) do
    if type(d)=="table" then
      remember(canonical(d.displayName) or canonical(d.name) or canonical(k))
    end
  end
  local function resolve(n)
    local full=canonical(n); if full then return full end
    local choices=byFirst[first(n)]
    if choices then
      local k,v=next(choices)
      if k and not next(choices,k) then return v end
    end
  end
  local function stamp(d) return tonumber(d.capturedAt) or tonumber(d.receivedAt) or 0 end
  for k,d in pairs(oldMembers) do
    if type(d)=="table" then
      local n=canonical(d.displayName) or canonical(d.name) or canonical(k)
      if not n then n=resolve(d.name or k) end
      if n then
        local nk=key(n); local current=members[nk]
        if current and d.guid and d.guid~="" and current.guid and current.guid~="" and d.guid~=current.guid then
          -- Keep the original saved records in the backup; live capture repairs this key.
        elseif not current or stamp(d)>stamp(current) or (stamp(d)==stamp(current) and d.displayName and not current.displayName) then
          local copy={}; for field,v in pairs(d) do copy[field]=v end
          copy.name=n; copy.displayName=n; members[nk]=copy
        end
        if oldAliases[k] and not aliases[nk] then aliases[nk]=oldAliases[k] end
      end
    end
  end
  db.legacyNameMembers=oldMembers; db.legacyNameAliases=oldAliases
  db.members=members; db.aliases=aliases
  local g=db.group
  if g then
    local roster,seen,secrets,mapping={}, {}, {}, {}
    local ownerName=canonical(g.owner)
    -- v0.6.9 discarded surnames. Restore the local owner only if unambiguous;
    -- remote short-name memberships must be explicitly re-invited.
    if not ownerName and g.secrets and first(g.owner)==first(selfName()) then ownerName=selfName() end
    for old,r in pairs(g.roster or {}) do
      local n=canonical(r.name or old)
      if not n and g.secrets and old==g.main and first(r.name)==first(selfName()) then n=selfName() end
      local k=n and key(n)
      if k and not seen[k] then
        seen[k]=true; mapping[old]=k
        local copy={name=n,alts={},permissions=r.permissions or {}}; roster[k]=copy
        if g.secrets then secrets[k]=g.secrets[old] end
        for alt,v in pairs(r.alts or {}) do
          local an=canonical(v or alt)
          if not an and g.secrets and old==g.main then an=resolve(v or alt) end
          local ak=an and key(an)
          if ak and not seen[ak] then seen[ak]=true; copy.alts[ak]=an end
        end
      end
    end
    local main=mapping[g.main]
    db.legacyNameGroup=g
    if ownerName and main and roster[key(ownerName)] and roster[main] then
      local copy={}; for f,v in pairs(g) do copy[f]=v end
      copy.owner=ownerName; copy.main=main; copy.roster=roster
      copy.pending={}; if g.secrets then copy.secrets=secrets end
      db.group=copy
    else
      db.group=nil
      PL.Notice("Old group identity could not be recovered. Your data is saved; create or rejoin a group.")
    end
  end
  db.invites={}; db.nameIdentityVersion=2
end
local function own() return PL.Init().group end
local function notify() if PL.OnData then PL.OnData() end end
local function token() return tostring(PL.Now()).."-"..tostring(math.random(100000,999999)).."-"..tostring(math.random(100000,999999)) end
function PL.Init()
  if type(PartyLedgerDB)~="table" then PartyLedgerDB={} end
  local db=PartyLedgerDB
  db.members=type(db.members)=="table" and db.members or {}
  db.aliases=type(db.aliases)=="table" and db.aliases or {}
  db.invites=type(db.invites)=="table" and db.invites or {}
  if db.nameIdentityVersion~=2 and selfName() then migrate(db) end
  db.partySync=false
  PL.DB=db
  return db
end
local function owner(g) return g and key(selfName())==key(g.owner) end
local function currentRoster(g) return g and type(g.roster)=="table" and type(g.revision)=="number" end
local function person(g,n)
  if not g then return nil end
  local k=key(n)
  if k=="" then return nil end
  if g.roster[k] then return k,g.roster[k] end
  for p,r in pairs(g.roster) do if r.alts and r.alts[k] then return p,r end end
end
-- Same-account mains/alts share SavedVariables; none should ever receive a whisper.
local function localCharacter(g,n)
  if not n then return false end
  if key(n)==key(selfName()) then return true end
  local k=g and person(g,n)
  return k~=nil and k==g.main
end
local function matchingRevision(g,n)
  local p=presence[key(n)]
  return p and p.revision==g.revision
end
local function online(n)
  local p=presence[key(n)]
  return p and not p.offline and PL.Clock()-p.at<150
end
local function clearTarget(n)
  local k=key(n)
  for i=#queue,1,-1 do if key(queue[i][1])==k then table.remove(queue,i) end end
  sent[k]=nil; financeSent[k]=nil
  for x in pairs(sent) do if x:sub(1,4)=="alt:" and x:sub(-#k-1)==":"..k then sent[x]=nil end end
end
local function markOffline(n)
  local k=key(n)
  presence[k]={at=PL.Clock(),offline=true}
  probeAt[k]=PL.Clock()
  clearTarget(n); notify()
end
local function markOnline(n,dungeon)
  local k=key(n); local fresh=not online(n)
  if fresh then sent[k]=nil; financeSent[k]=nil; poll=30 end
  local revision=presence[k] and presence[k].revision
  local version=presence[k] and presence[k].version
  presence[k]={at=PL.Clock(),dungeon=dungeon==true,revision=revision,version=version}
  return fresh
end
function PL.MemberKey(n) return key(n) end
function PL.GroupUnits()
  local units={}
  local raid=try(IsInRaid) or (try(GetNumRaidMembers) or 0)>0
  local count=raid and (try(GetNumGroupMembers) or try(GetNumRaidMembers) or 0) or (try(GetNumSubgroupMembers) or try(GetNumPartyMembers) or 0)
  -- Some Forever compatibility APIs can return zero for the modern counter
  -- while the legacy counter has members. Also inspect all four party tokens.
  if not raid then count=math.max(count or 0,try(GetNumPartyMembers) or 0,4) end
  for i=1,math.min(count,40) do units[#units+1]=(raid and "raid" or "party")..i end
  return units
end
-- GUID matching is used for display only, not roster authentication or sync.
-- Never fall back to an ambiguous first name. If both GUIDs exist and disagree,
-- the unit cannot be this character, even if its full name appears to match.
function PL.UnitCandidates(d)
  if type(d)=="string" then d={name=d} end
  if type(d)~="table" then return {} end
  local out,other,seen={}, {}, {}
  local guid=type(d.guid)=="string" and d.guid~="" and d.guid or nil
  local function add(u)
    if type(u)~="string" or u=="" or seen[u] then return end
    seen[u]=true
    local connected=try(UnitIsConnected,u)
    if try(UnitExists,u)==false or try(UnitIsPlayer,u)==false or connected==false or connected==0 then return end
    local g=try(UnitGUID,u)
    if guid and type(g)=="string" and g~="" then
      if g==guid then out[#out+1]=u end
    elseif PL.SameName(d.name,nameFor(u)) then other[#other+1]=u end
  end
  add("player")
  if guid then add(try(UnitTokenFromGUID,guid)) end
  add("target"); add("focus"); add("mouseover")
  for _,u in ipairs(PL.GroupUnits()) do add(u) end
  if C_NamePlate and C_NamePlate.GetNamePlates then
    for _,f in ipairs(try(C_NamePlate.GetNamePlates) or {}) do if f then add(f.namePlateUnitToken) end end
  end
  for _,u in ipairs(other) do out[#out+1]=u end
  return out
end
function PL.UnitFor(d)
  return PL.UnitCandidates(d)[1]
end
-- Use existing friend/party visibility without silently adding or modifying friends.
local function refreshAvailability()
  local now=PL.Clock()
  if now-availabilityAt<5 then return end
  availabilityAt=now
  local current={}
  local function add(n,c)
    local k=key(n)
    if k~="" and (c==true or c==false or c==1 or c==0) then current[k]=(c==true or c==1) end
  end
  if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
    for i=1,math.min(try(C_FriendList.GetNumFriends) or 0,250) do
      local f=try(C_FriendList.GetFriendInfoByIndex,i)
      if type(f)=="table" then add(f.name,f.connected) end
    end
  elseif GetNumFriends and GetFriendInfo then
    for i=1,math.min(try(GetNumFriends) or 0,250) do
      local n,_,_,_,connected=try(GetFriendInfo,i); add(n,connected)
    end
  end
  for _,u in ipairs(PL.GroupUnits()) do
    if try(UnitExists,u)~=false and try(UnitIsPlayer,u)~=false then add(nameFor(u),try(UnitIsConnected,u)) end
  end
  if try(UnitIsPlayer,"target") then add(nameFor("target"),try(UnitIsConnected,"target")) end
  for k,c in pairs(current) do
    if c==true and availabilityPrevious[k]~=true then probeAt[k]=nil; poll=30; heart=60 end
    if c==false and availabilityPrevious[k]~=false and presence[k] and not presence[k].offline then markOffline(k) end
  end
  availabilityPrevious=current; availability=current
end
local function known(n) refreshAvailability(); return availability[key(n)] end
local function discoverable(n)
  local v=known(n)
  return v==true or (v==nil and systemFilterReady)
end
function PL.IsDungeon()
  local inside,kind=try(IsInInstance)
  return inside and (kind=="party" or kind=="raid" or kind=="scenario") or false
end
local function emit(target,kind,payload,priority)
  if not target or localCharacter(own(),target) or not apiSend then return end
  -- Bulk transfers, roster refreshes and revocations only go to confirmed online peers.
  if (kind=="D" or kind=="U" or kind=="R" or kind=="W" or kind=="X" or kind=="B" or kind=="F" or kind=="G" or kind=="K") and not online(target) then return end
  local data=PL.Encode(payload or {})
  if #data>160000 then return end
  seq=(seq+1)%1000000
  local id=tostring(seq).."-"..tostring(math.floor(PL.Clock()*1000))
  local count=math.max(1,math.ceil(#data/190))
  if #queue+count>3500 then return end
  local batch={}
  for i=1,count do batch[i]={target,kind,kind.."|"..id.."|"..i.."|"..count.."|"..data:sub((i-1)*190+1,i*190)} end
  if priority then for i=#batch,1,-1 do table.insert(queue,1,batch[i]) end
  else for _,m in ipairs(batch) do queue[#queue+1]=m end end
  return true
end
local function each(g,fn)
  if not g then return end
  for _,r in pairs(g.roster) do fn(r.name); for _,n in pairs(r.alts or {}) do fn(n) end end
end
local function heartbeat(g,n)
  if not g or localCharacter(g,n) then return end
  local k=key(n); local live=online(n)
  if known(n)==false then if live then markOffline(n) end; return end
  if not live then
    if not discoverable(n) then return end
    if probeAt[k] and PL.Clock()-probeAt[k]<OFFLINE_RETRY then return end
    -- Do not probe inactive characters of a person whose other character is online.
    local _,r=person(g,n)
    if r and (key(r.name)~=k and online(r.name)) then return end
    if r then for _,alt in pairs(r.alts or {}) do if key(alt)~=k and online(alt) then return end end end
    probeAt[k]=PL.Clock()
  end
  for _,m in ipairs(queue) do if m[2]=="P" and key(m[1])==k then return end end
  emit(n,"P",{id=g.id,revision=g.revision,dungeon=PL.IsDungeon(),hello=not live,version=PL.VERSION},true)
end
local function setInviteStatus(n,status)
  local i=inviteState[key(n)]
  if i then i.status=status; notify() end
end
local function selectedRoute(n)
  local k=key(n); local db=PL.Init()
  local format=(db.nameRoutes or {})[k] or db.preferredNameRoute
  return routes[k] or (format=="dash" and (n:gsub(" ","-")) or n)
end
local function sendPacket(n,msg)
  if localCharacter(own(),n) then return end
  local k=key(n); local target=selectedRoute(n); local kind=msg:sub(1,1)
  -- Explicit invitation/acceptance is allowed; normal traffic skips known offline targets.
  if kind~="I" and kind~="A" and known(n)==false then markOffline(n); return end
  if (kind=="P" or kind=="T") and not online(n) and not discoverable(n) then return end
  lastAttempt[k]={name=n,target=target,at=PL.Clock(),kind=kind}
  -- Forever uses C_ChatInfo, whose numeric result may be the second return.
  local function call() local a,b=apiSend(prefix,msg,"WHISPER",target); if b~=nil then return b end; return a end
  local ok,result=pcall(call)
  diagnostics.lastSend=target.." / "..msg:sub(1,1).." / "..(ok and tostring(result) or "Lua error")
  if ok and (result==3 or result==8) then
    sendPause=PL.Clock()+2
    table.insert(queue,1,{n,msg:sub(1,1),msg})
    return
  end
  if not ok or result==false or (type(result)=="number" and result~=0) then
    markOffline(n)
    if msg:sub(1,1)=="I" or msg:sub(1,1)=="A" then
      local state="Send rejected ("..(ok and tostring(result) or "Lua error")..")"
      setInviteStatus(n,state); say(n..": "..state..". Check Settings > Connection.")
    end
  end
end
-- Only hide exact native delivery errors for a recently attempted PartyAtlas
-- whisper. Unrelated system messages (and recent manually sent whispers) pass.
local function matchDeliveryError(msg)
  if type(msg)~="string" then return end
  local templates={ERR_CHAT_PLAYER_NOT_FOUND_S or "No player named '%s' is currently playing."}
  for _,v in ipairs({"ERR_CHAT_PLAYER_NOT_ONLINE_S","ERR_PLAYER_NOT_FOUND_S","ERR_CHAT_PLAYER_OFFLINE_S"}) do
    if type(_G[v])=="string" then templates[#templates+1]=_G[v] end
  end
  templates[#templates+1]="No player named '%s' is currently playing."
  templates[#templates+1]="Player '%s' is not online."
  templates[#templates+1]="Player %s is not online."
  templates[#templates+1]="Player '%s' not found."
  templates[#templates+1]="Player %s not found."
  templates[#templates+1]="Player '%s' is offline."
  templates[#templates+1]="Player %s is offline."
  for k,a in pairs(lastAttempt) do
    if PL.Clock()-a.at<=8 and (not manualWhisper[k] or PL.Clock()-manualWhisper[k]>8) then
      for _,variant in ipairs({a.name,a.target,a.name:gsub(" ","-")}) do
        for _,template in ipairs(templates) do
          if msg==try(string.format,template,variant) then return a,variant end
        end
      end
    end
  end
end
local function deliveryError(msg)
  local a,variant=matchDeliveryError(msg)
  if a then markOffline(a.name); setInviteStatus(a.name,"Player not found ("..variant..")"); diagnostics.lastSend="Unavailable: "..variant end
  return a
end
if type(ChatFrame_AddMessageEventFilter)=="function" then
  local ok=pcall(ChatFrame_AddMessageEventFilter,"CHAT_MSG_SYSTEM",function(_,_,msg)
    return deliveryError(msg)~=nil
  end)
  systemFilterReady=ok
end
local function noteManual(_,dist,_,target)
  if dist=="WHISPER" and key(target)~="" then manualWhisper[key(target)]=PL.Clock() end
end
if type(hooksecurefunc)=="function" then
  if type(SendChatMessage)=="function" then pcall(hooksecurefunc,"SendChatMessage",noteManual) end
  if C_ChatInfo and type(C_ChatInfo.SendChatMessage)=="function" then pcall(hooksecurefunc,C_ChatInfo,"SendChatMessage",noteManual) end
end
local function public(g) return {id=g.id,name=g.name,owner=g.owner,revision=g.revision,roster=g.roster} end
local function rosterPush(g,target)
  if not owner(g) then return end
  if target then emit(target,"R",public(g),true)
  else each(g,function(n) emit(n,"R",public(g),true) end) end
end
local function resetData() sent={}; financeSent={}; for i=#queue,1,-1 do if queue[i][2]=="D" or queue[i][2]=="U" or queue[i][2]=="F" or queue[i][2]=="G" or queue[i][2]=="K" then table.remove(queue,i) end end end
local function bump(g) g.revision=g.revision+1; resetData(); rosterPush(g); notify() end
local function permitted(g,n,p)
  if not g then return false end
  if key(n)==key(g.owner) then return true end
  local _,r=person(g,n)
  return r and r.permissions and r.permissions[p]==true or false
end
function PL.Can(p) return permitted(own(),selfName(),p) end
function PL.CreateGroup(n)
  if own() then return false,"Leave your current group first." end
  n=tostring(n or ""):sub(1,50)
  if n=="" then return false,"Enter a group name." end
  local me=selfName(); if not me then return false,"Character not ready." end
  local k=key(me); local t=token()
  PL.Init().group={id=token(),name=n,owner=me,revision=1,roster={[k]={name=me,alts={},permissions={}}},main=k,credential=t,secrets={[k]=t},pending={}}
  notify(); return true,"Group created."
end
local function routeFormat(n) return selectedRoute(n):find("-",1,true) and "dash" or "space" end
local function routeFor(n,format) return format=="dash" and (n:gsub(" ","-")) or n end
local function rememberRoute(n,format)
  if format~="dash" and format~="space" then return end
  local db=PL.Init(); db.nameRoutes=db.nameRoutes or {}; db.nameRoutes[key(n)]=format
  db.preferredNameRoute=format; routes[key(n)]=routeFor(n,format)
end
local function queueInvite(g,n,i)
  return emit(n,"I",{id=g.id,name=g.name,owner=g.owner,nonce=i.nonce,format=routeFormat(n)},true)
end
local function ownerInvite(g,n)
  if person(g,n) then return false,"Already a member." end
  if not initialized or not apiSend then return false,"Addon messaging unavailable." end
  local count=0; for _ in pairs(g.roster) do count=count+1 end
  if count>=20 then return false,"Group is full (20 players)." end
  local k=key(n); g.pending=g.pending or {}
  local i={name=n,nonce=token()}; g.pending[k]=i
  routes[k]=n
  if not queueInvite(g,n,i) then g.pending[k]=nil; return false,"Could not queue invitation." end
  inviteState[k]={name=n,status="Waiting for delivery confirmation",nonce=i.nonce,at=PL.Clock(),tries=1}
  notify()
  return true,"Inviting "..n..". Waiting for delivery confirmation."
end
function PL.AddPeer(n)
  local g=own(); n=canonical(n)
  if not n then return false,"Enter the full in-game name, including surname." end
  if not g or not PL.Can("invite") then return false,"Create a group first, or ask the owner for invite permission." end
  if owner(g) then return ownerInvite(g,n) end
  if emit(g.owner,"M",{id=g.id,action="invite",target=n},true) then return true,"Invite requested from group owner." end
  return false,"Could not contact group owner."
end
local function remove(g,n)
  local k,r=person(g,n)
  if not r or k==key(g.owner) then return false,"Cannot remove owner." end
  emit(r.name,"X",{id=g.id},true)
  for _,alt in pairs(r.alts or {}) do emit(alt,"X",{id=g.id},true) end
  g.roster[k]=nil; g.secrets[k]=nil; if g.pending then g.pending[k]=nil end; inviteState[k]=nil; bump(g)
  return true,"Member removed."
end
function PL.RemovePeer(n)
  local g=own(); if not g or not PL.Can("remove") then return false,"No remove permission." end
  if owner(g) then return remove(g,n) end
  emit(g.owner,"M",{id=g.id,action="remove",target=n},true); return true,"Removal requested."
end
function PL.SetPermission(n,p,value)
  local g=own(); if not owner(g) then return false,"Only the owner grants permissions." end
  if p~="invite" and p~="remove" and p~="edit" then return false,"Unknown permission." end
  local k,r=person(g,n); if not r or k==key(g.owner) then return false,"Choose another member." end
  r.permissions=r.permissions or {}; r.permissions[p]=value==true; bump(g); return true,"Permission updated."
end
function PL.RenameGroup(n)
  local g=own(); if not g or not PL.Can("edit") then return false,"No edit permission." end
  n=tostring(n or ""):sub(1,50); if n=="" then return false,"Enter a name." end
  if owner(g) then g.name=n; bump(g) else emit(g.owner,"M",{id=g.id,action="edit",target=n},true) end
  return true,"Group name updated/requested."
end
function PL.AcceptInvite(k)
  local db=PL.Init(); local i=db.invites[k]
  if not i or own() then return false,"No invitation, or already in a group." end
  if not emit(i.owner,"A",{id=i.id,nonce=i.nonce,format=i.format,replyFormat=routeFormat(i.owner)},true) then return false,"Could not queue acceptance." end
  i.accepted=true; i.acceptedAt=PL.Clock(); i.retries=0; notify()
  return true,"Acceptance queued. Waiting for owner."
end
function PL.DeclineInvite(k)
  local db=PL.Init(); local i=db.invites[k]
  if i then emit(i.owner,"N",{id=i.id,nonce=i.nonce},true); db.invites[k]=nil end
  notify()
end
function PL.Leave()
  local g=own(); if not g then return end
  if owner(g) then each(g,function(n) emit(n,"X",{id=g.id},true) end)
  else emit(g.owner,"L",{id=g.id},true) end
  PL.Init().group=nil; resetData(); notify()
end
function PL.ToggleParty() return false end
function PL.Visible(n,alts)
  local g=own()
  if not g then return PL.SameName(n,selfName()) end
  local p=person(g,canonical(n) or n)
  if not p then return false end
  return alts or key(canonical(n) or n)==p
end
function PL.AltNames(n)
  local g=own(); local _,r=person(g,canonical(n) or n); return r and r.alts or {}
end
function PL.SyncStatus() local g=own(); if not g then return "Create / join group" end; return currentRoster(g) and "Private sync active" or "Waiting for group roster" end
function PL.Roster() local g=own(); return g and g.roster or {} end
function PL.PeerVersion(n)
  if PL.SameName(n,selfName()) then return PL.VERSION end
  local p=presence[key(n)]; if p and online(n) then return p.version or "0.7.x / unknown" end
end
function PL.Status(d)
  if PL.SameName(d.name,selfName()) then return PL.IsDungeon() and "In dungeon • sync paused" or "You • online",true end
  local p=presence[key(canonical(d.name) or d.name)]
  if p and not p.offline and PL.Clock()-p.at<150 then return p.dungeon and "In dungeon • sync paused" or "Online",true end
  local t=tonumber(d.lastSeen or d.receivedAt or d.capturedAt)
  if t and t>0 then
    local ago=math.max(0,PL.Now()-t)
    return "Offline • last seen "..(ago<60 and "just now" or ago<3600 and math.floor(ago/60).."m ago" or ago<86400 and math.floor(ago/3600).."h ago" or math.floor(ago/86400).."d ago"),false
  end
  return "Awaiting first sync",false
end
function PL.Self()
  local ok,raw=pcall(PL.Snapshot)
  if not ok then return end
  local d=PL.Decode(raw); local n=selfName()
  if n and PL.ValidSnapshot(d) then d.name=n; d.displayName=n; return d end
end
local function save(d)
  if not PL.ValidSnapshot(d) then return end
  local db=PL.Init(); d.receivedAt=PL.Now(); db.members[PL.MemberKey(d.name)]=d; notify()
end
local function localSnapshot()
  local d=PL.Self(); if d then save(d) end; return d
end
local function wire(d)
  local w={}
  for k,v in pairs(d) do if k~="receivedAt" and k~="lastSeen" then w[k]=v end end
  w.equipment={}
  for _,it in ipairs(d.equipment or {}) do
    local v={}; for k,x in pairs(it) do if k~="tooltip" then v[k]=x end end; w.equipment[#w.equipment+1]=v
  end
  return w
end
local function authorized(g,n) return g and person(g,n)~=nil end
local function push(d,target,force)
  local g=own()
  if not d or not g or not currentRoster(g) or not authorized(g,selfName()) or not authorized(g,target) or localCharacter(g,target) or not online(target) or not matchingRevision(g,target) then return end
  if PL.IsDungeon() or try(UnitAffectingCombat,"player") then return end
  local k=key(target)
  local last=sent[k]; local w=wire(d)
  -- Per-field deltas, with periodic full repair snapshots.
  local full=force or not last or PL.Clock()-last.full>300
  local fields={}; local fingerprints={}
  for field,v in pairs(w) do
    fingerprints[field]=PL.Encode(v,field)
    if full or (field~="capturedAt" and field~="playedTotal" and field~="playedLevel" and fingerprints[field]~=last.fields[field]) then fields[field]=v end
  end
  if not next(fields) then return end
  fields.capturedAt=w.capturedAt; fields.playedTotal=w.playedTotal; fields.playedLevel=w.playedLevel
  -- Split large histories by field; preserve empty array encoding.
  for _,m in ipairs(queue) do if m[2]=="D" and key(m[1])==k then return end end
  local packet={id=g.id,revision=g.revision,full=full,fields=fields}
  if #PL.Encode(packet)<=160000 then
    if emit(target,"D",packet) then sent[k]={fields=fingerprints,full=full and PL.Clock() or last.full} end
  else
    local core,large={},{}
    for field,v in pairs(fields) do
      if #fingerprints[field]>20000 then large[field]=v else core[field]=v end
    end
    local acknowledged={}
    if not full and last then for field,v in pairs(last.fields) do acknowledged[field]=v end end
    if emit(target,"D",{id=g.id,revision=g.revision,full=full,fields=core}) then
      for field in pairs(core) do acknowledged[field]=fingerprints[field] end
      for field,v in pairs(large) do
        if emit(target,"D",{id=g.id,revision=g.revision,full=false,fields={[field]=v}}) then acknowledged[field]=fingerprints[field] end
      end
      sent[k]={fields=acknowledged,full=full and PL.Clock() or last.full}
    end
  end
end
function PL.RefreshSelf() if (not PL.WalletReady or PL.WalletReady()) and not PL.IsDungeon() and not try(UnitAffectingCombat,"player") then return localSnapshot() end end
function PL.Request(force)
  if not initialized then return end
  local g=own(); local d=PL.RefreshSelf()
  if not g then return end
  if g.altRosterDirty and not owner(g) then return end
  if not authorized(g,selfName()) then
    if g.credential and discoverable(g.owner) and (not probeAt[key(g.owner)] or PL.Clock()-probeAt[key(g.owner)]>=OFFLINE_RETRY) then
      probeAt[key(g.owner)]=PL.Clock()
      emit(g.owner,"T",{id=g.id,main=g.main,credential=g.credential},true)
    end
    return
  end
  if d then
    each(g,function(n) if online(n) then push(d,n,force==true) elseif not localCharacter(g,n) then heartbeat(g,n) end end)
    if owner(g) and g.roster[g.main] then
      for _,alt in pairs(g.roster[g.main].alts or {}) do
        local cached=PL.Init().members[PL.MemberKey(alt)]
        if cached and cached.level then
          each(g,function(n)
            local k="alt:"..key(alt)..":"..key(n)
            local stamp=tostring(cached.capturedAt)
            if not localCharacter(g,n) and online(n) and matchingRevision(g,n) and sent[k]~=stamp then
              if emit(n,"U",{id=g.id,revision=g.revision,fields=wire(cached)}) then sent[k]=stamp end
            end
          end)
        end
      end
    end
  end
end
local function financePush(g,n)
  if not online(n) or not matchingRevision(g,n) or localCharacter(g,n) or not presence[key(n)].version then return end
  if PL.IsDungeon() or try(UnitAffectingCombat,"player") then return end
  local r=PL.FinanceSample(); if not r then return end
  local k=key(n); local old=financeSent[k]; local now=PL.Clock()
  if old and now-old.at<120 then return end
  if old and old.seq==r.seq and now-old.at<900 then return end
  for _,m in ipairs(queue) do if m[2]=="F" and key(m[1])==k then return end end
  if emit(n,"F",{id=g.id,revision=g.revision,record=r},false) then financeSent[k]={at=now,seq=r.seq} end
end
local function feedbackPush(g)
  if owner(g) or not online(g.owner) or not matchingRevision(g,g.owner) or not presence[key(g.owner)].version then return end
  if PL.IsDungeon() or try(UnitAffectingCombat,"player") then return end
  for _,r in ipairs(PL.FeedbackList()) do
    if r.status=="Queued" and r.group==g.id and PL.SameName(r.owner,g.owner) and PL.SameName(r.sender,selfName()) and (not feedbackSent[r.id] or PL.Clock()-feedbackSent[r.id]>=90) then
      if emit(g.owner,"G",{id=g.id,revision=g.revision,report={id=r.id,kind=r.kind,body=r.body,version=r.version}},false) then feedbackSent[r.id]=PL.Clock() end
      return -- one report at a time
    end
  end
end
local function recv(kind,p,sender)
  local db=PL.Init(); local g=own(); local sk=key(sender)
  if type(p)~="table" then return end
  if kind=="I" and not g and type(p.id)=="string" and #p.id<=100 and key(p.owner)==sk and type(p.nonce)=="string" and #p.nonce<=100 then
    markOnline(sender)
    local old=db.invites[p.id]
    if old and key(old.owner)~=sk then return end
    local count=0; for _ in pairs(db.invites) do count=count+1 end
    if not old and count>=10 then return end
    local duplicate=old and old.nonce==p.nonce
    if not duplicate then db.invites[p.id]={id=p.id,name=tostring(p.name or ""):sub(1,50),owner=sender,nonce=p.nonce,format=p.format} end
    -- Use the proven format on the reverse leg too; acceptance retries can
    -- switch if this server routes the two directions differently.
    routes[sk]=routeFor(sender,p.format)
    emit(sender,"J",{id=p.id,nonce=p.nonce,format=p.format},true)
    if not duplicate then
      chatInvite("Invitation from "..sender..". Accept or decline the invitation.")
      if PL.OnInvite then PL.OnInvite(p.id) end
    end
    notify(); return
  end
  if kind=="I" and g and type(p.id)=="string" and key(p.owner)==sk and type(p.nonce)=="string" then
    local k="busy:"..sk
    if not probeAt[k] or PL.Clock()-probeAt[k]>30 then
      probeAt[k]=PL.Clock(); routes[sk]=routeFor(sender,p.format)
      emit(sender,"N",{id=p.id,nonce=p.nonce,busy=true},true)
    end
    return
  end
  if kind=="W" and not g then
    local i=db.invites[p.id]
    if i and i.accepted and key(i.owner)==sk and type(p.roster)=="table" and p.roster[key(selfName())] and type(p.credential)=="string" then
      db.group={id=p.id,name=p.name,owner=sender,revision=p.revision,roster=p.roster,main=key(selfName()),credential=p.credential}
      rememberRoute(sender,p.replyFormat)
      db.invites={}; markOnline(sender); presence[sk].revision=p.revision; rosterConfirmedAt=PL.Clock()
      emit(sender,"P",{id=p.id,revision=p.revision,dungeon=PL.IsDungeon(),hello=true,version=PL.VERSION},true)
      say("Joined "..tostring(p.name)..". Character sync starting."); notify(); PL.Request(true)
    end
    return
  end
  if not g or p.id~=g.id then return end
  if (kind=="J" or kind=="N") and owner(g) then
    local i=g.pending and g.pending[sk]; if not i or i.nonce~=p.nonce then return end
    local state=inviteState[sk]
    if state and state.nonce==p.nonce then
      if kind=="N" then state.status=p.busy and "Already in a group" or "Declined"; g.pending[sk]=nil; say(sender..(p.busy and " is already in a group." or " declined."))
      else
        rememberRoute(sender,p.format)
        if not state.delivered then say(sender.." received the invitation.") end
        state.status="Delivered — waiting for acceptance"; state.delivered=true
      end
      notify()
    end
  elseif kind=="A" and owner(g) then
    local i=g.pending and g.pending[sk]; if not i or i.nonce~=p.nonce then return end
    markOnline(sender)
    if not g.roster[sk] then
      local t=token(); g.secrets[sk]=t
      g.roster[sk]={name=sender,alts={},permissions={}}
      g.revision=g.revision+1; resetData()
    end
    -- Keep nonce until welcome is acknowledged, so retries can repair lost welcome.
    local w=public(g); w.credential=g.secrets[sk]; w.replyFormat=p.replyFormat; rememberRoute(sender,p.format)
    emit(sender,"W",w,true); rosterPush(g)
    setInviteStatus(sender,"Accepted — confirming join")
    notify(); PL.Request(true)
  elseif kind=="T" and owner(g) then
    local r=g.roster[p.main]; if not r or g.secrets[p.main]~=p.credential or person(g,sender) then return end
    markOnline(sender); r.alts=r.alts or {}; r.alts[sk]=sender; bump(g)
  elseif kind=="R" and sk==key(g.owner) and type(p.roster)=="table" and tonumber(p.revision) and p.revision>=g.revision then
    if not p.roster[g.main] then db.group=nil; notify(); return end
    markOnline(sender); rosterConfirmedAt=PL.Clock()
    local changed=p.revision>g.revision
    if changed then resetData() end
    g.roster=p.roster; g.revision=p.revision; g.name=p.name; presence[sk].revision=g.revision
    if changed then heart=60; poll=30 end
    notify()
  elseif kind=="X" and sk==key(g.owner) then db.group=nil; sent={}; notify()
  elseif kind=="M" and owner(g) and permitted(g,sender,p.action) then
    if p.action=="invite" then local n=canonical(p.target); if n then ownerInvite(g,n) end
    elseif p.action=="remove" then remove(g,p.target)
    elseif p.action=="edit" then g.name=tostring(p.target or ""):sub(1,50); bump(g) end
  elseif kind=="L" and owner(g) then if authorized(g,sender) then remove(g,sender) end
  elseif not authorized(g,sender) or not authorized(g,selfName()) then return
  elseif kind=="P" or kind=="B" then
    local fresh
    if kind=="B" then markOffline(sender) else fresh=markOnline(sender,p.dungeon) end
    local seen=db.members[PL.MemberKey(sender)]; if seen then
      seen.lastSeen=PL.Now()
      if kind=="B" and currentRoster(g) and p.r==g.revision and type(p.s)=="table" then
        local ss=p.s
        if type(ss.start)=="number" and type(ss.earned)=="number" and ss.earned>=0 and type(ss.spent)=="number" and ss.spent>=0 and type(ss.xp)=="number" and ss.xp>=0 then
          seen.session=ss
          if type(p.m)=="number" and p.m>=0 then seen.gold=string.format("%.4f",p.m/10000) end
        end
      end
    end; notify()
    if kind=="P" then
      if owner(g) and g.pending and g.pending[sk] and g.roster[sk] and p.revision==g.revision then
        g.pending[sk]=nil; setInviteStatus(sender,"Joined"); say(sender.." joined the group.")
      end
      local peer=presence[sk]
      peer.version=type(p.version)=="string" and p.version or nil
      if p.revision==g.revision and PL.ObservePeerVersion then PL.ObservePeerVersion(peer.version) end
      if peer.revision~=p.revision then clearTarget(sender); peer.revision=p.revision; poll=30 end
      if p.hello==true or fresh then emit(sender,"P",{id=g.id,revision=g.revision,dungeon=PL.IsDungeon(),hello=false,version=PL.VERSION},true) end
      if owner(g) then rosterPush(g,sender) end
    end
  elseif kind=="F" and currentRoster(g) and p.revision==g.revision then
    if PL.StoreFinance(sender,p.record) then markOnline(sender) end
  elseif kind=="G" and owner(g) and p.revision==g.revision then
    if PL.ReceiveFeedback(sender,g,p.report) then
      markOnline(sender); emit(sender,"K",{id=g.id,revision=g.revision,reportID=p.report.id},true)
    end
  elseif kind=="K" and sk==key(g.owner) and p.revision==g.revision then
    PL.AckFeedback(p.reportID,g,sender)
  elseif kind=="U" and currentRoster(g) and sk==key(g.owner) and p.revision==g.revision and type(p.fields)=="table" then
    local d=p.fields; local main=person(g,d.name)
    if main==key(g.owner) and key(d.name)~=main then markOnline(sender); save(d) end
  elseif kind=="D" and currentRoster(g) and p.revision==g.revision and type(p.fields)=="table" then
    local d=p.full and {} or db.members[PL.MemberKey(sender)]
    if not d then return end
    for k,v in pairs(p.fields) do d[k]=v end
    d.name=sender; d.lastSeen=PL.Now(); save(d); markOnline(sender); notify()
  end
end
local function receive(msg,sender)
  local kind,id,i,n,body=msg:match("^(%u)|([%d%-]+)|(%d+)|(%d+)|(.*)$")
  i,n=tonumber(i),tonumber(n)
  if not kind or not i or not n or n>850 or (kind~="D" and kind~="U" and kind~="R" and kind~="W" and kind~="F" and kind~="G" and n>8) or (kind=="F" and n>350) or (kind=="G" and n>20) or i<1 or i>n or #body>190 then return end
  local g=own()
  -- Unapproved senders may only send invitation/acceptance or alt registration control packets.
  if kind~="I" and kind~="W" and kind~="A" and kind~="T" and kind~="J" and kind~="N" and not (g and (authorized(g,sender) or key(sender)==key(g.owner))) then return end
  local k=key(sender)..":"..kind..":"..id
  local t=incoming[k]
  if not t then if i~=1 then return end; t={n=n,parts={},count=0,at=PL.Clock()}; incoming[k]=t end
  if t.n~=n or t.parts[i] then return end
  t.parts[i]=body; t.count=t.count+1
  if t.count==n then incoming[k]=nil; recv(kind,PL.Decode(table.concat(t.parts)),sender) end
end
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","CHAT_MSG_ADDON","CHAT_MSG_ADDON_LOGGED","CHAT_MSG_SYSTEM","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_ENABLED","FRIENDLIST_UPDATE","GROUP_ROSTER_UPDATE","PARTY_MEMBERS_CHANGED"}) do pcall(frame.RegisterEvent,frame,e) end
frame:SetScript("OnEvent",function(_,e,...)
  if e=="PLAYER_LOGIN" or (e=="PLAYER_ENTERING_WORLD" and not initialized) then
    PL.Init(); initialized=true
    if apiRegister then local ok,result=pcall(apiRegister,prefix); diagnostics.registered=ok and tostring(result) or "Registration error"
    else diagnostics.registered="API missing" end
    diagnostics.restricted=tostring(try(C_ChatInfo and C_ChatInfo.AreOutgoingAddonChatMessagesRestricted))
    diagnostics.self=selfName() or "Name unavailable"; diagnostics.chatFilter=systemFilterReady and "Active" or "Unavailable; unknown-peer probes paused"
    local g=own()
    if g and selfName() and not authorized(g,selfName()) and g.main==key(g.owner) and g.secrets then
      local r=g.roster[g.main]; r.alts[key(selfName())]=selfName(); g.revision=g.revision+1; g.altRosterDirty=true
    elseif owner(g) and g.altRosterDirty then g.altRosterDirty=nil; rosterPush(g) end
    PL.Request(true)
  elseif e=="CHAT_MSG_ADDON" or e=="CHAT_MSG_ADDON_LOGGED" then
    local p,m,dist,sender=...
    if p==prefix and dist=="WHISPER" and type(m)=="string" and type(sender)=="string" then
      diagnostics.rx=diagnostics.rx+1; diagnostics.lastReceive=sender.." / "..m:sub(1,1)
      local n=canonical(sender)
      if n then
        -- Keep routing and normalized identity separate.
        receive(m,n)
      else diagnostics.lastReceive=sender.." / incomplete sender name (ignored)" end
    end
  elseif e=="CHAT_MSG_SYSTEM" then
    deliveryError(...)
  elseif e=="FRIENDLIST_UPDATE" or e=="GROUP_ROSTER_UPDATE" or e=="PARTY_MEMBERS_CHANGED" then
    availabilityAt=-100; refreshAvailability(); poll=30; heart=60
  elseif e=="PLAYER_LOGOUT" then
    local g=own()
    local ss=PL.SessionStats and PL.SessionStats()
    local money=PL.WalletBalance()
    local seen=PL.Init().members[PL.MemberKey(selfName())]
    if seen then
      if ss then seen.session=ss end
      if money then seen.gold=string.format("%.4f",money/10000) end
      seen.lastSeen=PL.Now()
    end
    if g and authorized(g,selfName()) and apiSend then
      local payload={id=g.id}
      if ss and currentRoster(g) and not PL.IsDungeon() and not try(UnitAffectingCombat,"player") then payload.r=g.revision; payload.s=ss; payload.m=money end
      local raw=PL.Encode(payload)
      if #raw>190 then raw=PL.Encode({id=g.id}) end
      each(g,function(n) if not localCharacter(g,n) and online(n) then sendPacket(n,"B|0-0|1|1|"..raw) end end)
    end
  else poll=30; heart=60 end
end)
frame:SetScript("OnUpdate",function(_,dt)
  if not initialized then return end
  elapsed=elapsed+dt; poll=poll+dt; heart=heart+dt
  if elapsed>=.20 and PL.Clock()>=sendPause then
    local g=own()
    if owner(g) then
      for k,state in pairs(inviteState) do
        local i=g.pending and g.pending[k]
        if i and i.nonce==state.nonce and not state.delivered and not g.roster[k] then
          local age=PL.Clock()-state.at
          if state.tries==1 and age>=8 then
            state.tries=2; routes[k]=i.name:gsub(" ","-"); queueInvite(g,i.name,i)
            state.status="Retrying full-name alternate format"; notify()
          elseif state.tries==2 and age>=20 then
            state.tries=3; state.status="No delivery confirmation"
            say(i.name..": no addon reply. Check both clients have PartyAtlas; see Settings > Connection.")
            notify()
          end
        end
      end
    elseif not g then
      for _,i in pairs(PL.Init().invites) do
        if i.accepted and i.acceptedAt and PL.Clock()-i.acceptedAt>=8 and (i.retries or 0)<1 then
          i.retries=1; routes[key(i.owner)]=routeFor(i.owner,routeFormat(i.owner)=="dash" and "space" or "dash")
          emit(i.owner,"A",{id=i.id,nonce=i.nonce,format=i.format,replyFormat=routeFormat(i.owner)},true)
        end
      end
    end
    elapsed=0
    local m=queue[1]
    if m then
      local g=own()
      if localCharacter(g,m[1]) then clearTarget(m[1])
      elseif (m[2]=="P" or m[2]=="R" or m[2]=="W" or m[2]=="D" or m[2]=="U" or m[2]=="F" or m[2]=="G" or m[2]=="K") and (not g or not authorized(g,m[1])) then clearTarget(m[1])
      elseif (m[2]=="D" or m[2]=="U" or m[2]=="R" or m[2]=="W" or m[2]=="X" or m[2]=="F" or m[2]=="G" or m[2]=="K") and not online(m[1]) then clearTarget(m[1])
      elseif (m[2]~="D" and m[2]~="U" and m[2]~="F" and m[2]~="G") or (g and currentRoster(g) and authorized(g,m[1]) and matchingRevision(g,m[1]) and not PL.IsDungeon() and not try(UnitAffectingCombat,"player")) then
        table.remove(queue,1); sendPacket(m[1],m[3])
      elseif not g or not currentRoster(g) or not authorized(g,m[1]) or not matchingRevision(g,m[1]) then table.remove(queue,1); sent[key(m[1])]=nil
      else -- pause data packets, but allow control/heartbeat packets to be sent
        for i=2,#queue do if queue[i][2]~="D" and queue[i][2]~="U" and queue[i][2]~="F" and queue[i][2]~="G" then local z=table.remove(queue,i); if not localCharacter(g,z[1]) and ((z[2]~="R" and z[2]~="W" and z[2]~="X" and z[2]~="K") or online(z[1])) and ((z[2]~="P" and z[2]~="R" and z[2]~="W" and z[2]~="K") or (g and authorized(g,z[1]))) then sendPacket(z[1],z[3]) end; break end end
      end
    end
  end
  if poll>=30 then
    poll=0; PL.Request(false); notify()
    local g=own()
    if g and currentRoster(g) and authorized(g,selfName()) then
      each(g,function(n) financePush(g,n) end)
      feedbackPush(g)
    end
  end
  if heart>=60 then
    heart=0; local g=own()
    if g and authorized(g,selfName()) then each(g,function(n) heartbeat(g,n) end) end
    for k,t in pairs(incoming) do if PL.Clock()-t.at>240 then incoming[k]=nil end end
    for k,t in pairs(lastAttempt) do if PL.Clock()-t.at>12 then lastAttempt[k]=nil end end
    for k,t in pairs(manualWhisper) do if PL.Clock()-t>12 then manualWhisper[k]=nil end end
  end
end)
