-- Read-only Auctionator market quotes. No auction queries, purchases, posting
-- or addon messages. Use a small, bounded material watchlist rather than
-- iterating the entire database on every UI refresh.
local PL=PartyLedger
local watch={
  {13463,"Dreamfoil"},{13464,"Golden Sansam"},{13465,"Mountain Silversage"},
  {13466,"Plaguebloom"},{13468,"Black Lotus"},{8838,"Sungrass"},
  {4625,"Firebloom"},{3818,"Fadeleaf"},{3820,"Stranglekelp"},{3358,"Khadgar's Whisker"},
  {2770,"Copper Ore"},{2771,"Tin Ore"},{2772,"Iron Ore"},{3858,"Mithril Ore"},
  {10620,"Thorium Ore"},{12363,"Arcane Crystal"},{12360,"Arcanite Bar"},
  {2589,"Linen Cloth"},{2592,"Wool Cloth"},{4306,"Silk Cloth"},{4338,"Mageweave Cloth"},{14047,"Runecloth"},
  {10940,"Strange Dust"},{11083,"Soul Dust"},{11137,"Vision Dust"},{11176,"Dream Dust"},{16204,"Illusion Dust"},
  {7067,"Elemental Earth"},{7068,"Elemental Fire"},{12803,"Living Essence"},{12808,"Essence of Undeath"}
}
local function price(v)
  return type(v)=="number" and v==v and v>0 and v<=1e14 and v or nil
end
local function day(v)
  v=tonumber(v)
  return v and v==v and v>=0 and v<=1e8 and v==math.floor(v) and v or nil
end
local function previousDay(database,id)
  -- Auctionator's optional internal read accessor varies by version.
  -- Require explicit numeric day keys and minSeen; don't assume array order,
  -- parse localized dates, mutate its DB, or infer a previous scan from nil.
  if type(database)~="table" then return end
  local h=PL.Try(database.GetPriceHistory,database,tostring(id))
  if type(h)~="table" then return end
  local newest,older,prev
  for _,entry in ipairs(h) do
    if type(entry)=="table" then
      local d=day(entry.rawDay)
      if d then
        if not newest or d>newest then older,prev,newest= newest, nil,d
        elseif (not older or d>older) and d<newest then older=d end
      end
    end
  end
  if not older then return end
  for _,entry in ipairs(h) do
    if type(entry)=="table" and day(entry.rawDay)==older then
      local p=price(entry.minSeen)
      if p then prev=prev and math.min(prev,p) or p end
    end
  end
  if prev then return prev,newest-older end
end
function PL.MarketQuotes()
  local auc=Auctionator
  local api=type(auc)=="table" and type(auc.API)=="table" and auc.API.v1
  if type(api)~="table" or type(api.GetAuctionPriceByItemID)~="function" then return {},"unavailable" end
  local rows={}
  for _,item in ipairs(watch) do
    local id,name=item[1],item[2]
    local p=price(PL.Try(api.GetAuctionPriceByItemID,"PartyAtlas",id))
    if p then
      local age=day(PL.Try(api.GetAuctionAgeByItemID,"PartyAtlas",id))
      local prior,gap=previousDay(auc.Database,id)
      local pct=prior and (p-prior)/prior*100 or nil
      rows[#rows+1]={id=id,name=name,price=p,age=age,prior=prior,gap=gap,pct=pct}
    end
  end
  table.sort(rows,function(a,b)
    -- Recent prices with a real comparison first, strongest movers first.
    local af=a.age~=nil and a.age<=1; local bf=b.age~=nil and b.age<=1
    if af~=bf then return af end
    if (a.pct~=nil)~=(b.pct~=nil) then return a.pct~=nil end
    if a.pct and b.pct and math.abs(a.pct)~=math.abs(b.pct) then return math.abs(a.pct)>math.abs(b.pct) end
    return a.name<b.name
  end)
  return rows,#rows>0 and "ready" or "empty"
end
