-- Read only completed seller invoices. No mailbox actions, buyer identities,
-- chat scanning, wallet inference, or arbitrary Auctionator internals.
local PL=PartyLedger
local MAX_RECORDS=100
local MAX_SEEN=5000
local function public(v,kind)
  if type(issecretvalue)=="function" then
    local ok,secret=pcall(issecretvalue,v)
    if not ok or secret then return nil end
  end
  if type(v)==kind then return v end
end
local function integer(v,min,max)
  return type(v)=="number" and v>=min and v<=max and v==math.floor(v)
end
local function scope()
  local g=PL.Init().group
  return g and type(g.id)=="string" and g.id or "__local"
end
local function state()
  if type(PartyLedgerAuctionSales)~="table" then PartyLedgerAuctionSales={} end
  local s=PartyLedgerAuctionSales
  if type(s.seen)~="table" then s.seen={} end
  if type(s.groups)~="table" then s.groups={} end
  local group=scope()
  if type(s.groups[group])~="table" then s.groups[group]={} end
  return s,s.groups[group],group
end
local function valid(r)
  return type(r)=="table" and type(r.item)=="string" and #r.item>0 and #r.item<=150 and not r.item:find("[%c|]")
    and integer(r.payout,1,100000000000) and integer(r.at,1,PL.Now()+300)
    and (r.quantity==nil or integer(r.quantity,1,1000000))
end
local function invoice(index,now)
  if type(GetInboxInvoiceInfo)~="function" then return end
  -- PL.Try intentionally returns only ten API values; retrieve the optional
  -- eleventh quantity here, without retaining private purchaser information.
  local ok,kind,item,_,_,_,_,_,_,_,_,quantity=pcall(GetInboxInvoiceInfo,index)
  if not ok or public(kind,"string")~="seller" then return end
  item=public(item,"string")
  if not item then return end
  item=item:gsub("[%c|]",""):sub(1,150)
  local _,_,_,_,money,_,days=PL.Try(GetInboxHeaderInfo,index)
  money,days=public(money,"number"),public(days,"number")
  quantity=public(quantity,"number")
  if not integer(quantity,1,1000000) then quantity=nil end
  if not integer(money,1,100000000000) or not days or not (days>=0 and days<=60) or item=="" then return end
  return {item=item,payout=money,quantity=quantity,at=now},math.floor(now+days*86400+.5)
end
function PL.AuctionSalesSnapshot()
  local _,rows,group=state()
  local out={}
  for i=1,math.min(#rows,MAX_RECORDS) do if valid(rows[i]) then out[#out+1]=rows[i] end end
  return {group=group,records=out}
end
local function scan()
  local n=public(PL.Try(GetInboxNumItems),"number")
  if not integer(n,0,1000) then return end
  local now=math.floor(PL.Now())
  if now<=0 then return end
  local s,rows=state()
  -- Mail indices move as messages are collected. Match the invoice's item,
  -- exact payout and approximate expiry, once per distinct visible message.
  -- Keep seen entries past expiry to survive reloads and inbox reordering.
  local buckets={}
  for i=#s.seen,1,-1 do
    local r=s.seen[i]
    if type(r)~="table" or type(r.key)~="string" or type(r.expiry)~="number" or r.expiry<now-172800 then table.remove(s.seen,i)
    else local b=buckets[r.key] or {}; buckets[r.key]=b; b[#b+1]=r end
  end
  local used,changed={},false
  for i=1,n do
    local sale,expiry=invoice(i,now)
    if sale then
      local key=sale.item.."\031"..sale.payout
      local b=buckets[key] or {}; buckets[key]=b
      local best,dist
      for _,r in ipairs(b) do
        local delta=math.abs(r.expiry-expiry)
        if not used[r] and delta<=120 and (not dist or delta<dist) then best,dist=r,delta end
      end
      if best then used[best]=true
      else
        -- A full seen cache fails closed instead of duplicating old payouts.
        if #s.seen<MAX_SEEN then
          local r={key=key,expiry=expiry}
          s.seen[#s.seen+1]=r; b[#b+1]=r; used[r]=true
          table.insert(rows,1,sale)
          while #rows>MAX_RECORDS do table.remove(rows) end
          changed=true
        end
      end
    end
  end
  if changed and PL.OnData then PL.OnData() end
end
local open=false
local frame=CreateFrame("Frame")
for _,e in ipairs({"MAIL_SHOW","MAIL_INBOX_UPDATE","MAIL_CLOSED"}) do pcall(frame.RegisterEvent,frame,e) end
frame:SetScript("OnEvent",function(_,event)
  if event=="MAIL_SHOW" then open=true; scan()
  elseif event=="MAIL_CLOSED" then open=false
  elseif open then scan() end
end)
-- Display only current-group data, including cached/offline characters.
function PL.AuctionSalesLog(entries,from,to)
  local group=scope()
  local sales,totals={},{}
  local selfName=PL.UnitFullName("player")
  for _,entry in ipairs(entries or {}) do
    local d=entry.d
    if type(d)=="table" and PL.Visible(d.name,true) then
      local snapshot=PL.SameName(d.name,selfName) and PL.AuctionSalesSnapshot() or d.auctionSales
      local total={d=d,payout=0,count=0,known=false}
      if type(snapshot)=="table" and snapshot.group==group and type(snapshot.records)=="table" then
        total.known=true
        for i=1,math.min(#snapshot.records,MAX_RECORDS) do
          local r=snapshot.records[i]
          if valid(r) and r.at>=from and r.at<=to then
            total.payout=total.payout+r.payout; total.count=total.count+1
            sales[#sales+1]={d=d,record=r}
          end
        end
      end
      totals[#totals+1]=total
    end
  end
  table.sort(sales,function(a,b)
    if a.record.at~=b.record.at then return a.record.at>b.record.at end
    if a.d.name~=b.d.name then return a.d.name<b.d.name end
    return a.record.item<b.record.item
  end)
  table.sort(totals,function(a,b) if a.payout==b.payout then return a.d.name<b.d.name end; return a.payout>b.payout end)
  return sales,totals
end
