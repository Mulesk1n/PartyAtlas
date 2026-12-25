-- Wallet history, in exact copper. Only observed balances are recorded.
local PL=PartyLedger
local MAX=900
local worldReady=false
local zeroSince=nil
local sessionKey=nil
local startupPending=false
local function int(v) return type(v)=="number" and v==v and v>=0 and v<=1e14 and v==math.floor(v) end
local function point(p)
  return type(p)=="table" and int(p[1]) and p[1]>0 and int(p[2]) and int(p[3]) and int(p[4])
end
local function cache()
  local db=PL.Init()
  db.financeHistory=type(db.financeHistory)=="table" and db.financeHistory or {}
  return db.financeHistory
end
local function migration(d,now)
  if type(d)~="table" then return end
  local t=tonumber(d.capturedAt or d.receivedAt)
  local b=tonumber(d.gold)
  if t and t>0 and t<=now and b and b>=0 and b<=1e10 then return {math.floor(t),math.floor(b*10000+.5)} end
end
local function compact(r,now)
  local pts=r.points
  if #pts<=2 then return end
  local function pack(force)
    local out={pts[1]}
    local prev
    for i=2,#pts do
      local p=pts[i]; local age=now-p[1]
      -- Keep individual transactions for the hottest hour. Gradually roll
      -- older samples into 5-minute, hourly, daily, then monthly closes.
      local step=age>365*86400 and 30*86400 or age>7*86400 and 86400 or age>86400 and 3600 or age>3600 and 300 or force and 60 or 1
      local bucket=step..":"..math.floor(p[1]/step)
      if bucket==prev then out[#out]=p else out[#out+1]=p; prev=bucket end
    end
    return out
  end
  local out=pack(false)
  if #out>MAX then out=pack(true) end
  -- Retain original baseline and newest observations in the extreme case.
  while #out>MAX do table.remove(out,2) end
  r.points=out
end
-- A wallet API can return a placeholder zero while loading or tearing down
-- the character. Do not sample while out of world, particularly at logout.
-- A genuine zero is recorded once the live client has reported zero for five
-- seconds; positive changes still sample immediately.
function PL.LiveWallet()
  if not worldReady then return nil end
  local b=PL.Try(GetMoney)
  if not int(b) then zeroSince=nil; return nil end
  if b>0 then zeroSince=nil; return b end
  local now=PL.Clock()
  zeroSince=zeroSince or now
  if now-zeroSince>=5 then return b end
end
function PL.WalletReady() return PL.LiveWallet()~=nil end
-- Character snapshots and session stats must not reintroduce a fake zero
-- from the raw API. The fallback is an existing, same-character observation.
function PL.WalletBalance()
  local b=PL.LiveWallet()
  if b~=nil then return b end
  local name=PL.UnitFullName and PL.UnitFullName("player")
  local k=name and PL.NameKey(name) or sessionKey
  local r=PartyLedgerFinance
  if k and k~="" and type(r)=="table" and r.name==k and type(r.points)=="table" and point(r.points[#r.points]) then return r.points[#r.points][2] end
  if k and k~="" and PL.Init then
    local prior=migration(PL.Init().members[k],PL.Now())
    if prior then return prior[2] end
  end
end
function PL.FinanceSample()
  if not PL.UnitFullName then return end
  local name=PL.UnitFullName("player")
  local b=PL.LiveWallet(); local now=math.floor(PL.Now())
  if not name or not int(b) or now<=0 then return end
  local k=PL.NameKey(name); sessionKey=k
  local r=PartyLedgerFinance
  if type(r)~="table" or type(r.points)~="table" or not point(r.points[1]) or not point(r.points[#r.points]) or r.name~=k then
    r={name=k,points={{now,b,0,0}},legacy=migration(PL.Init().members[k],now),seq=1}
    PartyLedgerFinance=r
  else
    local pts=r.points; local last=pts[#pts]
    now=math.max(now,last[1])
    local diff=b-last[2]
    local e,s=last[3]+math.max(0,diff),last[4]+math.max(0,-diff)
    if diff~=0 or math.floor(now/3600)>math.floor(last[1]/3600) then
      local p={now,b,e,s}
      if #pts>1 and now==last[1] then pts[#pts]=p else pts[#pts+1]=p end
      r.seq=(tonumber(r.seq) or 0)+1
      compact(r,now)
      if PL.OnData then PL.OnData() end
    end
  end
  cache()[k]=r
  return r
end
-- Data from a confirmed character only; reject malformed or regressing histories.
function PL.StoreFinance(name,r)
  if type(r)~="table" or type(r.points)~="table" or #r.points<1 or #r.points>MAX or not int(r.seq) then return false end
  local k=PL.NameKey(name); if k=="" or r.name~=k then return false end
  local clean={name=k,seq=r.seq,points={}}
  local prev
  local now=PL.Now()
  for _,p in ipairs(r.points) do
    if not point(p) or p[1]>now+600 or (prev and (p[1]<prev[1] or p[3]<prev[3] or p[4]<prev[4])) then return false end
    clean.points[#clean.points+1]={p[1],p[2],p[3],p[4]}; prev=p
  end
  if type(r.legacy)=="table" and int(r.legacy[1]) and r.legacy[1]>0 and int(r.legacy[2]) and r.legacy[1]<=clean.points[1][1] then clean.legacy={r.legacy[1],r.legacy[2]} end
  local c=cache(); local old=c[k]
  if type(old)=="table" and type(old.points)=="table" and point(old.points[#old.points]) and (old.points[#old.points][1]>prev[1] or (old.points[#old.points][1]==prev[1] and (old.seq or 0)>r.seq)) then return false end
  c[k]=clean
  if PL.OnData then PL.OnData() end
  return true
end
function PL.FinanceFor(d,from,now)
  local r=cache()[PL.NameKey(d.name)]
  if PL.SameName(d.name,PL.UnitFullName("player")) then r=PL.FinanceSample() or r end
  local result={points={},partial=true}
  local history=type(r)=="table" and r.points or nil
  local last,base
  if type(history)=="table" and point(history[1]) and point(history[#history]) then
    for _,p in ipairs(history) do
      if point(p) and p[1]<=now then
        if p[1]<=from then base=p end
        last=p
      end
    end
    if last then
      local start=base or history[1]
      if base and last[1]>=from then result.points[#result.points+1]={math.max(from,base[1]),base[2]} end
      for _,p in ipairs(history) do if point(p) and p[1]>from and p[1]<=now then result.points[#result.points+1]={p[1],p[2]} end end
      result.balance=last[2]; result.at=last[1]
      result.earned=last[3]-start[3]; result.spent=last[4]-start[4]
      result.net=result.earned-result.spent; result.partial=not base or last[1]<from
      if last[1]<from then result.earned=nil; result.spent=nil; result.net=nil end
      if type(r.legacy)=="table" and r.legacy[1]>=from and r.legacy[1]<history[1][1] then result.legacy=r.legacy end
    end
  end
  local prior=migration(d,now)
  if prior and (not result.at or prior[1]>result.at) then
    local oldBalance=result.balance
    result.balance=prior[2]; result.at=prior[1]
    if not last then result.legacy=prior
    elseif prior[1]>=from then result.latest=prior; if oldBalance~=prior[2] then result.partial=true end end
  end
  return result
end
-- Offer a narrow, user-confirmed correction, only for the player's own
-- exact A -> zero -> A excursion with reconciled cumulative changes.
-- Merely reaching zero is NOT proof that a balance is invalid.
local function ownHistory()
  local name=PL.UnitFullName and PL.UnitFullName("player")
  local r=PartyLedgerFinance
  if not name or type(r)~="table" or r.name~=PL.NameKey(name) or type(r.points)~="table" or not int(r.seq) then return end
  for _,p in ipairs(r.points) do if not point(p) then return end end
  return r
end
function PL.FinanceRepairCandidate()
  local r=ownHistory()
  if not r then return end
  local p=r.points
  for i=2,#p-1 do
    local a,z=p[i-1],p[i]
    if a[2]>0 and z[2]==0 and z[3]==a[3] and z[4]==a[4]+a[2] then
      local j=i+1
      while p[j] and p[j][2]==0 and p[j][3]==z[3] and p[j][4]==z[4] do j=j+1 end
      local b=p[j]
      if b and b[2]==a[2] and b[3]==a[3]+a[2] and b[4]==z[4] then
        return {kind="excursion",first=i,restore=j,from=z[1],to=b[1],amount=a[2]}
      end
    end
  end
  if type(r.legacy)=="table" and int(r.legacy[1]) and r.legacy[1]>0 and r.legacy[2]==0 and p[1] and p[1][2]>0 and r.legacy[1]<p[1][1] then
    return {kind="legacy",from=r.legacy[1],to=r.legacy[1],amount=0}
  end
end
function PL.RepairFinance(candidate)
  local r=ownHistory(); local c=PL.FinanceRepairCandidate()
  if not r or not c or type(candidate)~="table" or c.kind~=candidate.kind or c.from~=candidate.from or c.to~=candidate.to or c.amount~=candidate.amount then
    return false,"History changed. Reopen the correction and review it."
  end
  local out={}
  if c.kind=="excursion" then
    for i,p in ipairs(r.points) do
      if i<c.first or i>=c.restore then
        local correction=i>=c.restore and c.amount or 0
        local q={p[1],p[2],p[3]-correction,p[4]-correction}
        local prev=out[#out]
        if not point(q) or (prev and (q[1]<prev[1] or q[3]<prev[3] or q[4]<prev[4])) then return false,"Correction would invalidate history." end
        out[#out+1]=q
      end
    end
  end
  -- Preserve the original locally; never include it in peer packets. Keep
  -- the first pre-repair copy so a second correction cannot overwrite it.
  local db=PL.Init(); db.financeRepairBackup=type(db.financeRepairBackup)=="table" and db.financeRepairBackup or {}
  if not db.financeRepairBackup[r.name] then
    local backup={name=r.name,seq=r.seq,points={},at=PL.Now()}
    for _,p in ipairs(r.points) do backup.points[#backup.points+1]={p[1],p[2],p[3],p[4]} end
    if type(r.legacy)=="table" then backup.legacy={r.legacy[1],r.legacy[2]} end
    db.financeRepairBackup[r.name]=backup
  end
  if c.kind=="excursion" then r.points=out else r.legacy=nil end
  r.seq=r.seq+1; cache()[r.name]=r
  if PL.OnData then PL.OnData() end
  return true,"False zero corrected. Original saved; normal sync will share the repair."
end

local frame=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","PLAYER_MONEY","PLAYER_LOGOUT"}) do pcall(frame.RegisterEvent,frame,e) end
frame:SetScript("OnEvent",function(_,event)
  if event=="PLAYER_LOGOUT" or event=="PLAYER_LEAVING_WORLD" then
    worldReady=false; zeroSince=nil; startupPending=false
    return
  elseif event=="PLAYER_ENTERING_WORLD" then
    worldReady=true; zeroSince=nil; startupPending=true
  end
  if PL.Init and PL.UnitFullName then PL.FinanceSample() end
end)
local elapsed,check=0,0
frame:SetScript("OnUpdate",function(_,dt)
  check=check+dt
  if check>=.5 then
    check=0
    if startupPending and PL.WalletReady() then
      startupPending=false
      if PL.Init and PL.UnitFullName then PL.FinanceSample() end
      if PL.RefreshSelf then PL.RefreshSelf() end
      if PL.OnData then PL.OnData() end
    elseif zeroSince and worldReady and PL.Init and PL.UnitFullName then
      local r=PartyLedgerFinance
      if type(r)~="table" or type(r.points)~="table" or not point(r.points[#r.points]) or r.points[#r.points][2]~=0 then PL.FinanceSample() end
    end
  end
  elapsed=elapsed+dt
  if elapsed>=30 then elapsed=0; if PL.Init and PL.UnitFullName then PL.FinanceSample() end end
end)
