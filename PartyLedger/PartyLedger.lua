-- PartyLedger: read-only character snapshot; writes only its own SavedVariables.
local PL=PartyLedger
local function quote(v)
  local s = tostring(v or "")
  s = s:gsub("\\", "\\\\"):gsub('"','\\"'):gsub("\r","\\r"):gsub("\n","\\n"):gsub("\t","\\t")
  s = s:gsub("[%z\1-\31]", function(c) return string.format("\\u%04x", string.byte(c)) end)
  return '"' .. s .. '"'
end
local function num(v) return tostring(tonumber(v) or 0) end
local function try(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a,b,c,d,e,f,g,h,i = pcall(fn, ...)
  if ok then return a,b,c,d,e,f,g,h,i end
end
local accepted = {Alchemy=true,Blacksmithing=true,Enchanting=true,Engineering=true,Herbalism=true,Leatherworking=true,Mining=true,Skinning=true,Tailoring=true,Fishing=true,Cooking=true,["First Aid"]=true,Inscription=true,Jewelcrafting=true,Archaeology=true}
local function professions()
  local result, used = {}, {}
  local function add(name, skill, cap)
    if name and not used[name] and tonumber(skill) then
      used[name] = true
      result[#result+1] = '{"name":'..quote(name)..',"level":'..quote(skill)..',"max":'..quote(cap or "")..'}'
    end
  end
  if GetProfessions and GetProfessionInfo then
    local a,b,c,d,e,f = try(GetProfessions)
    for _, id in pairs({a,b,c,d,e,f}) do
      local name, _, rank, maxRank = try(GetProfessionInfo,id)
      add(name,rank,maxRank)
    end
  end
  if GetNumSkillLines and GetSkillLineInfo then
    local count = try(GetNumSkillLines) or 0
    for i=1,count do
      local name, header, _, rank, _, _, cap = try(GetSkillLineInfo,i)
      if not header and accepted[name] then add(name,rank,cap) end
    end
  end
  return "["..table.concat(result,",").."]"
end
local function questObjectives(id,index)
  local rows={}
  if tonumber(id) and C_QuestLog and C_QuestLog.GetQuestObjectives then
    local list=try(C_QuestLog.GetQuestObjectives,tonumber(id))
    if type(list)=="table" then for _,o in ipairs(list) do
      if type(o)=="table" and type(o.text)=="string" then rows[#rows+1]={text=o.text,finished=o.finished==true,numFulfilled=tonumber(o.numFulfilled),numRequired=tonumber(o.numRequired)} end
    end end
  end
  if #rows==0 and index and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
    for i=1,math.min(try(GetNumQuestLeaderBoards,index) or 0,20) do
      local text,_,done=try(GetQuestLogLeaderBoard,i,index)
      if type(text)=="string" then rows[#rows+1]={text=text,finished=done==true or done==1} end
    end
  end
  return rows
end
local function quests()
  PartyLedgerQuestNames=PartyLedgerQuestNames or {}
  PartyLedgerQuestDetails=PartyLedgerQuestDetails or {}
  local result = {}
  local function add(title,id,done,zone,level,index)
    if title and #result<50 then
      local key=tostring(id or title)
      if id then PartyLedgerQuestNames[key]=title end
      local objectives=questObjectives(id,index)
      local row={title=title,id=key,complete=done==true,zone=zone or "",level=tonumber(level),objectives=objectives}
      result[#result+1]=row
      if id then
        local old=PartyLedgerQuestDetails[key] or {}
        PartyLedgerQuestDetails[key]={title=title,id=key,zone=row.zone,level=row.level or old.level,objectives=#objectives>0 and objectives or old.objectives}
      end
    end
  end
  if C_QuestLog and C_QuestLog.GetInfo and C_QuestLog.GetNumQuestLogEntries then
    local zone=""
    for i=1,(try(C_QuestLog.GetNumQuestLogEntries) or 0) do
      local q=try(C_QuestLog.GetInfo,i)
      if q then
        if q.isHeader then zone=q.title or "" elseif not q.isHidden then
          local done=q.isComplete
          if C_QuestLog.IsComplete and q.questID then done=try(C_QuestLog.IsComplete,q.questID) end
          add(q.title,q.questID,done==true or done==1,zone,q.level,i)
        end
      end
    end
  elseif GetNumQuestLogEntries and GetQuestLogTitle then
    local zone=""
    for i=1,(try(GetNumQuestLogEntries) or 0) do
      local title,level,_,header,_,done,_,id=try(GetQuestLogTitle,i)
      if header then zone=title or "" else add(title,id,done==1 or done==true,zone,level,i) end
    end
  end
  return PartyLedger.Encode(result,"gameQuests")
end
function PL.QuestShareInfo(id)
  id=tonumber(id)
  if not id then return nil end
  if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
    local idx=try(C_QuestLog.GetLogIndexForQuestID,id)
    if type(idx)=="number" and idx>0 then
      local can=try(C_QuestLog.IsPushableQuest,id)
      if can==nil and GetQuestLogPushable then can=try(GetQuestLogPushable,idx) end
      return idx,can==true or can==1
    end
  end
  if GetNumQuestLogEntries and GetQuestLogTitle then
    for i=1,try(GetNumQuestLogEntries) or 0 do
      local _,_,_,header,_,_,_,qid=try(GetQuestLogTitle,i)
      if not header and tonumber(qid)==id then local can=try(GetQuestLogPushable,i); return i,can==true or can==1 end
    end
  end
end
function PL.ShareQuest(id)
  local idx,can=PL.QuestShareInfo(id)
  if not idx or not can then return false,"Quest sharing is not available for this quest." end
  if not (try(IsInGroup) or (try(GetNumPartyMembers) or 0)>0 or (try(GetNumSubgroupMembers) or 0)>0) then return false,"Join a WoW party before sharing." end
  local ok
  if C_QuestLog and type(C_QuestLog.PushQuest)=="function" then ok=pcall(C_QuestLog.PushQuest,tonumber(id))
  elseif type(QuestLogPushQuest)=="function" and type(SelectQuestLogEntry)=="function" then
    local old=try(GetQuestLogSelection); ok=pcall(function() SelectQuestLogEntry(idx); QuestLogPushQuest(); if old and old>0 then SelectQuestLogEntry(old) end end)
  end
  return ok==true,ok and "Quest share requested through WoW." or "The client did not accept the share request."
end
-- TIME_PLAYED_MSG is Blizzard's asynchronous response to RequestTimePlayed.
local playedTotal, playedLevel, playedAt, playedForLevel
local function playedFields()
  if playedTotal == nil or playedAt == nil then return "" end
  local now=try(GetTime) or playedAt
  local elapsed=math.max(0,math.floor(now-playedAt))
  local fields=',"playedTotal":'..num(playedTotal+elapsed)
  if playedLevel ~= nil and playedForLevel == try(UnitLevel,"player") then
    fields=fields..',"playedLevel":'..num(playedLevel+elapsed)
  end
  return fields
end
-- Only capture the player's own equipped items and self-loot messages.
local function nowEpoch() return try(GetServerTime) or try(time) or 0 end
-- Copper deltas, not bag-value estimates. XP is accumulated across level boundaries.
local sessionReady=false
local function beginSession(reset)
  local m,x,l,cap=PL.WalletBalance(),try(UnitXP,"player"),try(UnitLevel,"player"),try(UnitXPMax,"player")
  if not (tonumber(x) and tonumber(l)) then return end
  if reset or type(PartyLedgerSessionStats)~="table" or PartyLedgerSessionStats.start~=PartyLedgerSessionStart then
    PartyLedgerSessionStats={start=PartyLedgerSessionStart or nowEpoch(),earned=0,spent=0,xp=0,baseMoney=m,baseXP=x,baseLevel=l,baseCap=cap or 0}
  end
  sessionReady=true
end
local function sampleSession()
  if not sessionReady or type(PartyLedgerSessionStats)~="table" then return end
  local s=PartyLedgerSessionStats
  local m,x,l,cap=PL.LiveWallet(),try(UnitXP,"player"),try(UnitLevel,"player"),try(UnitXPMax,"player")
  if tonumber(m) then
    local d=m-(s.baseMoney or m)
    if d>0 then s.earned=(s.earned or 0)+d elseif d<0 then s.spent=(s.spent or 0)-d end
    s.baseMoney=m
  end
  if tonumber(x) and tonumber(l) then
    local prevL,prevX=s.baseLevel or l,s.baseXP or x
    if l==prevL and x>=prevX then
      s.xp=(s.xp or 0)+x-prevX; s.baseXP=x; s.baseCap=cap or s.baseCap
    elseif l>prevL then
      -- A level crossing adds the remaining old level plus current level XP.
      -- If multiple levels arrive between samples, intervening requirements are unknown.
      s.xp=(s.xp or 0)+math.max(0,(s.baseCap or prevX)-prevX)+x
      if l>prevL+1 then s.xpPartial=true end
      s.baseLevel=l; s.baseXP=x; s.baseCap=cap or 0
    end
  end
end
function PL.SessionStats()
  sampleSession()
  local s=PartyLedgerSessionStats
  if type(s)=="table" then return {start=s.start,earned=s.earned or 0,spent=s.spent or 0,xp=s.xp or 0,xpPartial=s.xpPartial==true} end
end
local itemNames,requestedItems,itemWaiters={},{},{}
local function readItem(id)
  local name,link,quality,level=try(GetItemInfo,id)
  if name then return name,link,quality,level end
  if C_Item then return try(C_Item.GetItemInfo,id) end
end
local function applyName(item,name,link,quality)
  if type(name)~="string" or name=="" then return end
  item.name=name
  if type(link)=="string" and link~="" then item.link=link end
  if tonumber(quality) then item.quality=quality end
end
function PL.ResolveItemName(item)
  if type(item)~="table" then return end
  local id=tonumber(item.id)
  if not id then return item.name end
  if type(item.name)=="string" and item.name~="" and item.name~="Unknown reagent" and not item.name:match("^Item %d+$") then
    itemNames[id]={item.name,item.link,item.quality}; return item.name
  end
  local cached=itemNames[id]
  local name,link,quality
  if cached then name,link,quality=cached[1],cached[2],cached[3] else name,link,quality=readItem(id) end
  if type(name)=="string" and name~="" then itemNames[id]={name,link,quality}; applyName(item,name,link,quality); return name end
  if not itemWaiters[id] then itemWaiters[id]=setmetatable({},{__mode="k"}) end
  itemWaiters[id][item]=true
  if not requestedItems[id] or nowEpoch()-requestedItems[id]>=20 then
    requestedItems[id]=nowEpoch()
    if C_Item and C_Item.RequestLoadItemDataByID then try(C_Item.RequestLoadItemDataByID,id) end
  end
  return "Loading item name…"
end
local function itemAvailable(id)
  id=tonumber(id); if not id or not itemWaiters[id] then return end
  local name,link,quality=readItem(id)
  if type(name)~="string" or name=="" then return end
  itemNames[id]={name,link,quality}
  for item in pairs(itemWaiters[id]) do applyName(item,name,link,quality) end
  itemWaiters[id]=nil; requestedItems[id]=nil
  if PL.OnData then PL.OnData() end
end
local function itemFields(link, id)
  id=tonumber(id) or (type(link)=="string" and tonumber(link:match("item:(%d+)")))
  if not id then return nil end
  local name, _, quality, itemLevel=readItem(link or id)
  name=name or (type(link)=="string" and link:match("|h%[(.-)%]|h")) or ("Item "..id)
  if quality==nil and type(link)=="string" then
    local colors={ff9d9d9d=0,ffffffff=1,ff1eff00=2,ff0070dd=3,ffa335ee=4,ffff8000=5}
    quality=colors[(link:match("|c(%x%x%x%x%x%x%x%x)") or ""):lower()]
  end
  local price
  local api=Auctionator and Auctionator.API and Auctionator.API.v1
  if api then
    price=link and try(api.GetAuctionPriceByItemLink,"PartyLedger",link) or try(api.GetAuctionPriceByItemID,"PartyLedger",id)
  end
  return {id=id,name=name,quality=quality,level=itemLevel,link=link,auctionPrice=tonumber(price)}
end
local function serializeItem(item)
  local fields='"id":'..num(item.id)..',"name":'..quote(item.name)..',"link":'..quote(item.link)
  if item.quality~=nil then fields=fields..',"quality":'..num(item.quality) end
  if item.level~=nil then fields=fields..',"itemLevel":'..num(item.level) end
  if item.auctionPrice then fields=fields..',"auctionPrice":'..num(item.auctionPrice) end
  return fields
end

-- Read the native equipped-item tooltip without touching the visible GameTooltip.
local scan
local function equippedTooltip(slot)
  if not scan then
    scan=CreateFrame("GameTooltip","PartyLedgerItemScan",UIParent,"GameTooltipTemplate")
    scan:SetOwner(UIParent,"ANCHOR_NONE")
  end
  scan:SetOwner(UIParent,"ANCHOR_NONE")
  scan:ClearLines()
  scan:SetInventoryItem("player",slot)
  local rows={}
  local function side(i,which)
    local fs=_G["PartyLedgerItemScanText"..which..i]
    if not fs then return nil end
    local t=fs:GetText()
    if not t or t=="" then return nil end
    local r,g,b=fs:GetTextColor()
    local color=string.format("#%02x%02x%02x",math.floor((r or 1)*255+0.5),math.floor((g or 1)*255+0.5),math.floor((b or 1)*255+0.5))
    return '{"text":'..quote(t)..',"color":'..quote(color)..'}'
  end
  for i=1,math.min(scan:NumLines(),100) do
    local l,r=side(i,"Left"),side(i,"Right")
    if l or r then rows[#rows+1]='{"left":'..(l or "null")..',"right":'..(r or "null")..'}' end
  end
  scan:Hide()
  if #rows>0 then return "["..table.concat(rows,",").."]" end
end

local equipmentCache
local function equipmentFields()
  if equipmentCache then return equipmentCache end
  if type(GetInventoryItemLink)~="function" and type(GetInventoryItemID)~="function" then return "" end
  local rows={}
  for slot=1,19 do
    local item=itemFields(try(GetInventoryItemLink,"player",slot),try(GetInventoryItemID,"player",slot))
    if item then
      local tooltip=try(equippedTooltip,slot)
      rows[#rows+1]='{"slot":'..slot..','..serializeItem(item)..(tooltip and ',"tooltip":'..tooltip or "")..'}'
    end
  end
  equipmentCache=',"equipment":['..table.concat(rows,",")..']'; return equipmentCache
end
local function recordLoot(message)
  if type(message)~="string" then return end
  -- English self-only loot format; ignore other players and item creation messages.
  if not message:match("^You receive loot:") and not message:match("^You receive item:") then return end
  local link=message:match("(|c%x+|Hitem:.-|h.-|h|r)") or message:match("(|Hitem:.-|h.-|h)")
  local item=itemFields(link)
  if not item then return end
  item.qty=tonumber(message:match("|h|rx(%d+)") or message:match("|hx(%d+)")) or 1
  item.at=nowEpoch()
  if type(PartyLedgerRecentLoot)~="table" then PartyLedgerRecentLoot={} end
  if type(PartyLedgerSessionLoot)~="table" then PartyLedgerSessionLoot={} end
  local k=tostring(item.id)..":"..tostring(item.link or "")
  local old=PartyLedgerSessionLoot[k]
  if old then item.qty=item.qty+(old.qty or 0) end
  PartyLedgerSessionLoot[k]=item
  if not item.quality or item.quality>=2 then
    local recent=itemFields(link); recent.qty=tonumber(message:match("|h|rx(%d+)") or message:match("|hx(%d+)")) or 1; recent.at=item.at
    table.insert(PartyLedgerRecentLoot,1,recent)
    while #PartyLedgerRecentLoot>15 do table.remove(PartyLedgerRecentLoot) end
  end
end
local function lootFields()
  local rows={}
  if type(PartyLedgerRecentLoot)=="table" then
    for i,item in ipairs(PartyLedgerRecentLoot) do
      if i<=15 and type(item)=="table" and item.id and (not item.quality or item.quality>=2) then
        rows[#rows+1]='{'..serializeItem(item)..',"qty":'..num(item.qty)..',"at":'..num(item.at)..'}'
      end
    end
  end
  local all={}
  for _,item in pairs(PartyLedgerSessionLoot or {}) do all[#all+1]=item end
  table.sort(all,function(a,b) return (a.name or "")<(b.name or "") end)
  return ',"recentLoot":['..table.concat(rows,",")..'],"sessionLoot":'..PL.Encode(all,"sessionLoot")
end
-- Scan the visible native crafting UI after its name and contents settle.
local scanTimer=CreateFrame("Frame")
local pending,elapsed,previous,stable,attempts
local passiveElapsed=0
local lastProfession,lastSignature
local function visible(f) return f and try(f.IsVisible or f.IsShown,f) end
local function reagent(name,link,qty,id)
  id=tonumber(id) or (type(link)=="string" and tonumber(link:match("item:(%d+)")))
  local it=id and itemFields(link,id) or nil
  local row={name=name or (it and it.name) or (id and ("Item "..id)) or "Unknown reagent",id=id,link=link or (it and it.link),qty=tonumber(qty),auctionPrice=it and it.auctionPrice}
  PL.ResolveItemName(row); return row
end
local function legacyReagents(index,craft)
  local countFn,infoFn,linkFn
  if craft then countFn,infoFn,linkFn=GetCraftNumReagents,GetCraftReagentInfo,GetCraftReagentItemLink
  else countFn,infoFn,linkFn=GetTradeSkillNumReagents,GetTradeSkillReagentInfo,GetTradeSkillReagentItemLink end
  local count=try(countFn,index)
  if type(count)~="number" then return nil end
  local rows={}
  for j=1,math.min(count,30) do
    local name,_,qty=try(infoFn,index,j)
    local link=try(linkFn,index,j)
    if not qty or (not name and not link) then return nil end
    rows[#rows+1]=reagent(name,link,qty)
  end
  return rows
end
local function schematicReagents(id)
  if not C_TradeSkillUI or not C_TradeSkillUI.GetRecipeSchematic then return nil end
  local sc=try(C_TradeSkillUI.GetRecipeSchematic,id,false)
  if type(sc)~="table" or type(sc.reagentSlotSchematics)~="table" then return nil end
  local rows={}
  for _,slot in ipairs(sc.reagentSlotSchematics) do
    local choices={}; local qty=tonumber(slot.quantityRequired)
    for _,r in ipairs(slot.reagents or {}) do
      if r.itemID then choices[#choices+1]=reagent(nil,nil,qty,r.itemID) end
    end
    if qty and qty>0 and #choices>0 then
      if #choices==1 then rows[#rows+1]=choices[1]
      else rows[#rows+1]={name="Choose one reagent",qty=qty,choices=choices} end
    end
  end
  return rows
end
local function outputCount(fn,index)
  local a,b=try(fn,index)
  if type(a)=="number" and a>0 and a<=1000 and (b==nil or b==a) then return a end
end
local function modernOutputCount(id)
  local sc=C_TradeSkillUI and try(C_TradeSkillUI.GetRecipeSchematic,id,false)
  if type(sc)=="table" and tonumber(sc.quantityMin) and sc.quantityMin==sc.quantityMax and sc.quantityMin>0 then return sc.quantityMin end
end
local function cooldownEnd(fn,index)
  local sec=try(fn,index)
  if type(sec)=="number" and sec>=0 and sec<=30*86400 then return sec==0 and 0 or nowEpoch()+math.floor(sec+.5) end
end
local function validIcon(v)
  if type(v)=="number" and v>0 and v<100000000 and v==math.floor(v) then return v end
  if type(v)=="string" and #v<=180 and v:match("^[Ii]nterface[\\/][Ii]cons[\\/][%w_%-%.]+$") then return v end
end
function PL.IsEnchantRecipe(r)
  return type(r)=="table" and r.profession=="Enchanting" and type(r.name)=="string" and r.name:lower():match("^enchant[%s%-]")~=nil
end
-- Query supported spell APIs by verified recipe ID or exact known recipe name.
-- Old cached enchants can improve immediately if the local spell DB knows them.
function PL.RecipeVisual(r)
  if type(r)~="table" then return end
  local id=tonumber(r.spellID)
  local name=type(r.name)=="string" and r.name or nil
  local icon=validIcon(r.icon)
  local desc=type(r.description)=="string" and r.description:sub(1,800) or nil
  if id or name then
    local ref=id or name
    local info=C_Spell and try(C_Spell.GetSpellInfo,ref)
    if type(info)=="table" then
      icon=icon or validIcon(info.iconID)
      id=id or tonumber(info.spellID)
    end
    if not icon then
      icon=validIcon(C_Spell and try(C_Spell.GetSpellTexture,ref)) or validIcon(try(GetSpellTexture,ref))
      if not icon then local _,_,v=try(GetSpellInfo,ref); icon=validIcon(v) end
    end
    if not desc or desc=="" then
      local v=(C_Spell and try(C_Spell.GetSpellDescription,id or ref)) or try(GetSpellDescription,id or ref)
      if type(v)=="string" and v~="" then desc=v:sub(1,800) end
    end
  end
  return icon,desc,id
end
local function enrichRecipe(row,index,craft,modern)
  local spellLink,icon,desc
  if modern then
    row.spellID=index
    icon=row.icon
    desc=C_TradeSkillUI and try(C_TradeSkillUI.GetRecipeDescription,index)
  elseif craft then
    spellLink=try(GetCraftSpellLink,index) or try(GetCraftItemLink,index)
    icon=try(GetCraftIcon,index)
    desc=try(GetCraftDescription,index)
  else
    spellLink=try(GetTradeSkillRecipeLink,index)
    icon=try(GetTradeSkillIcon,index)
    desc=try(GetTradeSkillDescription,index)
  end
  if type(spellLink)=="string" then
    row.spellID=tonumber(spellLink:match("spell:(%d+)") or spellLink:match("enchant:(%d+)")) or row.spellID
  end
  row.icon=validIcon(icon)
  if type(desc)=="string" and desc~="" then row.description=desc:sub(1,800) end
  local i,d,id=PL.RecipeVisual(row)
  row.icon=i; row.description=d; row.spellID=id or row.spellID
  -- Never make a spell/enchant identifier masquerade as an item identifier.
  return row
end
local function recipeSample()
  local skill, map
  local craft=visible(CraftFrame)
  local trade=visible(TradeSkillFrame) or visible(ProfessionsFrame)
  if not craft and not trade then
    -- Only query existing client context; never cast a profession spell or open a window.
    local c=try(GetCraftDisplaySkillLine) or try(GetCraftSkillLine)
    local t=try(GetTradeSkillLine)
    craft=accepted[c] and (try(GetNumCrafts) or 0)>0
    trade=accepted[t] and (try(GetNumTradeSkills) or 0)>0
    if not craft and not trade and C_TradeSkillUI then
      local info=try(C_TradeSkillUI.GetBaseProfessionInfo)
      trade=type(info)=="table" and accepted[info.professionName or info.name] and not try(C_TradeSkillUI.IsTradeSkillLinked) and not try(C_TradeSkillUI.IsTradeSkillGuild)
    end
  end
  if craft and trade then return end
  if trade and (try(IsTradeSkillLinked) or (C_TradeSkillUI and (try(C_TradeSkillUI.IsTradeSkillLinked) or try(C_TradeSkillUI.IsTradeSkillGuild)))) then return end
  if craft then
    skill=try(GetCraftDisplaySkillLine) or try(GetCraftSkillLine)
    if not accepted[skill] then return end
    map={}
    for i=1,math.min(try(GetNumCrafts) or 0,500) do
      local name,_,kind=try(GetCraftInfo,i)
      if name and kind~="header" and kind~="subheader" then map[name]=enrichRecipe({name=name,profession=skill,link=try(GetCraftItemLink,i) or "",reagents=legacyReagents(i,true),cooldownUntil=cooldownEnd(GetCraftCooldown,i)},i,true,false) end
    end
  elseif trade then
    skill=try(GetTradeSkillLine)
    if accepted[skill] and GetNumTradeSkills and GetTradeSkillInfo then
      map={}
      for i=1,math.min(try(GetNumTradeSkills) or 0,500) do
        local name,kind=try(GetTradeSkillInfo,i)
        if name and kind~="header" and kind~="subheader" then map[name]=enrichRecipe({name=name,profession=skill,link=try(GetTradeSkillItemLink,i) or "",reagents=legacyReagents(i,false),cooldownUntil=cooldownEnd(GetTradeSkillCooldown,i),outputCount=outputCount(GetTradeSkillNumMade,i)},i,false,false) end
      end
    elseif C_TradeSkillUI then
      local info=try(C_TradeSkillUI.GetBaseProfessionInfo)
      skill=type(info)=="table" and (info.professionName or info.name)
      if not accepted[skill] then return end
      map={}
      for _,id in ipairs(try(C_TradeSkillUI.GetAllRecipeIDs) or {}) do
        local r=try(C_TradeSkillUI.GetRecipeInfo,id)
        if r and r.learned and r.name then map[r.name]=enrichRecipe({name=r.name,profession=skill,link=try(C_TradeSkillUI.GetRecipeItemLink,id) or "",reagents=schematicReagents(id),cooldownUntil=cooldownEnd(C_TradeSkillUI.GetRecipeCooldown,id),outputCount=modernOutputCount(id),icon=r.icon or r.iconID},id,false,true) end
      end
    end
  end
  if not map or not next(map) then return end
  local names={}; for n in pairs(map) do names[#names+1]=n end; table.sort(names)
  return skill,map,table.concat(names,"\n")
end
function PL.ScanRecipes()
  pending=true; elapsed=0; previous=nil; stable=0; attempts=0
end
scanTimer:SetScript("OnUpdate",function(_,dt)
  if not pending then
    passiveElapsed=passiveElapsed+dt
    if passiveElapsed<120 then return end
    passiveElapsed=0
    if not (visible(CraftFrame) or visible(TradeSkillFrame) or visible(ProfessionsFrame) or accepted[try(GetCraftDisplaySkillLine)] or accepted[try(GetTradeSkillLine)]) then return end
    PL.ScanRecipes()
  end
  if try(UnitAffectingCombat,"player") or (PL.IsDungeon and PL.IsDungeon()) then return end
  elapsed=elapsed+dt
  if elapsed<.5 then return end
  elapsed=0; attempts=attempts+1
  local ok,skill,map,sig=pcall(recipeSample)
  if ok and skill and not (lastProfession and skill~=lastProfession and sig==lastSignature) then
    local incoming=skill.."|"..sig
    if previous==incoming then stable=stable+1 else previous=incoming; stable=1 end
    if stable>=2 then
      PartyLedgerRecipes=type(PartyLedgerRecipes)=="table" and PartyLedgerRecipes or {}
      local prior=PartyLedgerRecipes[skill] or {}
      for n,row in pairs(map) do
        if prior[n] then
          if not row.reagents then row.reagents=prior[n].reagents end
          if row.cooldownUntil==nil then row.cooldownUntil=prior[n].cooldownUntil end
          if not row.outputCount then row.outputCount=prior[n].outputCount end
          if not row.icon then row.icon=prior[n].icon end
          if not row.description or row.description=="" then row.description=prior[n].description end
          if not row.spellID then row.spellID=prior[n].spellID end
          row.cooldownTracked=prior[n].cooldownTracked or (tonumber(prior[n].cooldownUntil) or 0)>0
        end
        -- Ready/unknown remains distinct; keep known positive cooldowns only.
        if (tonumber(row.cooldownUntil) or 0)>nowEpoch() then row.cooldownTracked=true end
        if row.cooldownUntil and row.cooldownUntil<=nowEpoch() and not row.cooldownTracked then row.cooldownUntil=nil end
      end
      PartyLedgerRecipes[skill]=map
      lastProfession,lastSignature=skill,sig; pending=false
      if PL.RefreshSelf then PL.RefreshSelf() end
      if PL.OnData then PL.OnData() end
    end
  else previous=nil; stable=0 end
  if attempts>=12 then pending=false end
end)
local function recipeFields()
  local out={}
  if type(PartyLedgerRecipes)=="table" then
    for _,map in pairs(PartyLedgerRecipes) do for _,r in pairs(map) do
      if #out<800 then
        for _,m in ipairs(r.reagents or {}) do
          if type(m.choices)=="table" then for _,c in ipairs(m.choices) do PL.ResolveItemName(c) end
          else PL.ResolveItemName(m) end
        end
        out[#out+1]=r
      end
    end end
  end
  table.sort(out,function(a,b) return a.profession..a.name < b.profession..b.name end)
  return ',"recipes":'..PL.Encode(out,"recipes")
end
local questHistoryCache
local function completedFields()
  if questHistoryCache then return questHistoryCache end
  local history=PartyLedgerQuestHistory or {}
  local complete={}
  for k,v in pairs(history) do complete[tostring(k)]=v end
  local ids
  if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then ids=try(C_QuestLog.GetAllCompletedQuestIDs)
    if type(ids)=="table" then for _,id in ipairs(ids) do
      local k=tostring(id); complete[k]=complete[k] or {id=k,title=try(C_QuestLog.GetTitleForQuestID,id) or (PartyLedgerQuestNames or {})[k] or ""}
    end end
  elseif GetQuestsCompleted then
    local t={}; try(GetQuestsCompleted,t); ids=t
    for id,yes in pairs(t) do if yes then local k=tostring(id); complete[k]=complete[k] or {id=k,title=(PartyLedgerQuestNames or {})[k] or ""} end end
  end
  for id,q in pairs(complete) do
    local old=(PartyLedgerQuestDetails or {})[id]
    if old then
      q.zone=old.zone; q.level=old.level
      -- Preserve the observed objective text, but not old objective counts as current progress.
      q.objectives=old.objectives
    end
    if not q.title or q.title=="" then q.title=(PartyLedgerQuestNames or {})[id] or "" end
  end
  questHistoryCache=',"questHistory":'..PL.Encode(complete)..',"questHistoryKnown":'..(type(ids)=="table" and next(ids) and "true" or "false"); return questHistoryCache
end
-- Effective character attributes from the local client; unavailable APIs stay absent.
function PL.CollectStats()
  local a={}
  local function put(k,v) if type(v)=="number" and v==v and math.abs(v)<100000000 then a[k]=v end end
  for i,k in ipairs({"strength","agility","stamina","intellect","spirit"}) do
    local base,effective=try(UnitStat,"player",i); put(k,effective or base)
  end
  local base,effective=try(UnitArmor,"player"); put("armor",effective or base)
  put("health",try(UnitHealthMax,"player")); put("mana",try(UnitPowerMax,"player",0) or try(UnitManaMax,"player"))
  local b,p,n=try(UnitAttackPower,"player"); if b then put("attackPower",b+(p or 0)+(n or 0)) end
  b,p,n=try(UnitRangedAttackPower,"player"); if b then put("rangedPower",b+(p or 0)+(n or 0)) end
  put("meleeCrit",try(GetCritChance)); put("rangedCrit",try(GetRangedCritChance)); put("hit",try(GetHitModifier)); put("spellHit",try(GetSpellHitModifier))
  put("dodge",try(GetDodgeChance)); put("parry",try(GetParryChance)); put("block",try(GetBlockChance)); put("healing",try(GetSpellBonusHealing))
  local defense,mod=try(UnitDefense,"player"); if defense then put("defense",defense+(mod or 0)) end
  local regen,casting=try(GetManaRegen); put("mp5",regen and regen*5); put("castingMp5",casting and casting*5)
  for i,k in ipairs({"holy","fire","nature","frost","shadow","arcane"}) do put(k,try(GetSpellBonusDamage,i+1)); put(k.."Crit",try(GetSpellCritChance,i+1)) end
  for i,k in ipairs({"holyRes","fireRes","natureRes","frostRes","shadowRes","arcaneRes"}) do local b,e=try(UnitResistance,"player",i); put(k,e or b) end
  return a
end
local function snapshot()
  local name=try(UnitName,"player") or ""
  local full=try(GetUnitName,"player",true)
  if type(full)=="string" and full~="" and not full:find("-") then name=full end
  local race,raceFile,raceID=try(UnitRace,"player"); race=race or ""
  local class=try(UnitClass,"player") or ""
  local money=PL.WalletBalance()
  if money==nil then return nil end
  return '{"version":1,"guid":'..quote(try(UnitGUID,"player"))..',"capturedAt":'..num(try(GetServerTime) or try(time))..',"name":'..quote(name)..',"race":'..quote(race)..',"raceFile":'..quote(raceFile)..',"raceID":'..num(raceID)..',"role":'..quote(class)..',"level":'..quote(try(UnitLevel,"player"))..',"gold":'..quote(string.format("%.4f",money/10000))..',"zone":'..quote(try(GetRealZoneText) or try(GetZoneText) or "")..',"xp":'..num(try(UnitXP,"player"))..',"xpMax":'..num(try(UnitXPMax,"player"))..',"prof":'..professions()..',"gameQuests":'..quests()..',"stats":'..PL.Encode(PL.CollectStats())..playedFields()..equipmentFields()..lootFields()..recipeFields()..completedFields()..(PL.RareSnapshot and ',"rareKills":'..PL.Encode(PL.RareSnapshot()) or "")..(PL.DungeonSnapshot and ',"dungeons":'..PL.Encode(PL.DungeonSnapshot()) or "")..(PL.AuctionSalesSnapshot and ',"auctionSales":'..PL.Encode(PL.AuctionSalesSnapshot()) or "")..(PL.SessionStats() and ',"session":'..PL.Encode(PL.SessionStats()) or "")..',"sex":'..num(try(UnitSex,"player"))..'}'
end
PL.Snapshot=snapshot
local function capture()
  local ok, data = pcall(snapshot)
  if ok and type(data)=="string" and (try(UnitLevel,"player") or 0) > 0 then
    PartyLedgerSnapshot = data:gsub(".", function(c) return string.format("%02x", string.byte(c)) end)
  end
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("TIME_PLAYED_MSG")
for _,event in ipairs({"PLAYER_EQUIPMENT_CHANGED","UNIT_INVENTORY_CHANGED","CHAT_MSG_LOOT","TRADE_SKILL_SHOW","TRADE_SKILL_UPDATE","TRADE_SKILL_LIST_UPDATE","TRADE_SKILL_DATA_SOURCE_CHANGED","CRAFT_SHOW","CRAFT_UPDATE","QUEST_TURNED_IN","QUEST_QUERY_COMPLETE","QUEST_LOG_UPDATE","PLAYER_MONEY","PLAYER_XP_UPDATE","TRADE_SKILL_CLOSE","CRAFT_CLOSE","GET_ITEM_INFO_RECEIVED","ITEM_DATA_LOAD_RESULT","NEW_RECIPE_LEARNED"}) do pcall(events.RegisterEvent,events,event) end
local requested=false
-- Do not request /played automatically: some clients display system chat
-- even when an addon calls RequestTimePlayed. Seed from the last observation
-- and accrue only time spent logged in. A deliberate /played refreshes it.
local function requestPlayed()
  local clock=try(GetTime) or 0
  if playedTotal~=nil then
    local elapsed=math.max(0,math.floor(clock-(playedAt or clock)))
    playedTotal=playedTotal+elapsed; playedAt=clock
    if playedForLevel~=try(UnitLevel,"player") then playedForLevel=try(UnitLevel,"player"); playedLevel=0
    elseif playedLevel~=nil then playedLevel=playedLevel+elapsed end
    return
  end
  local n=PL.UnitFullName and PL.UnitFullName("player")
  local old=n and PL.Init and PL.Init().members[PL.NameKey(n)]
  local encoded=PartyLedgerSnapshot
  if type(encoded)=="string" and #encoded<2000000 and #encoded%2==0 and not encoded:find("[^%x]") then
    local d=PL.Decode(encoded:gsub("%x%x",function(h) return string.char(tonumber(h,16)) end))
    if type(d)=="table" and tonumber(d.playedTotal) and (not old or not tonumber(old.playedTotal) or (tonumber(d.capturedAt) or 0)>=(tonumber(old.capturedAt) or 0)) then old=d end
  end
  if type(old)=="table" and tonumber(old.playedTotal) then
    playedTotal=tonumber(old.playedTotal); playedAt=clock
    playedForLevel=try(UnitLevel,"player")
    if tonumber(old.level)==playedForLevel then playedLevel=tonumber(old.playedLevel) end
  end
end
events:SetScript("OnEvent",function(_,event,total,atLevel)
  if event=="GET_ITEM_INFO_RECEIVED" or event=="ITEM_DATA_LOAD_RESULT" then itemAvailable(total); return end
  if event=="PLAYER_EQUIPMENT_CHANGED" or event=="UNIT_INVENTORY_CHANGED" then equipmentCache=nil end
  if event=="QUEST_TURNED_IN" or event=="QUEST_QUERY_COMPLETE" or event=="QUEST_LOG_UPDATE" then questHistoryCache=nil end
  if event=="PLAYER_LOGIN" then
    if PartyLedgerRecipeVersion~=2 then PartyLedgerRecipes={}; PartyLedgerRecipeVersion=2 end
    PL.ScanRecipes()
  elseif event=="PLAYER_ENTERING_WORLD" and not requested then
    local reset=not PartyLedgerSessionStart or (atLevel~=true and (total==true or not PartyLedgerSessionLastSeen or nowEpoch()-PartyLedgerSessionLastSeen>120))
    if reset then
      -- Reload detection below uses event flags where exposed; preserve prior completed session until next real login.
      if atLevel~=true then PartyLedgerSessionLoot={}; PartyLedgerRecentLoot={}; PartyLedgerSessionStart=nowEpoch() end
    end
    if not PartyLedgerSessionStart then PartyLedgerSessionStart=nowEpoch() end
    beginSession(reset)
    if QueryQuestsCompleted then try(QueryQuestsCompleted) end
    requested=true; requestPlayed(); PL.ScanRecipes()
  elseif event=="QUEST_TURNED_IN" then
    if tonumber(total) then
      PartyLedgerQuestHistory=PartyLedgerQuestHistory or {}
      local id=tostring(total); local title=C_QuestLog and try(C_QuestLog.GetTitleForQuestID,total)
      PartyLedgerQuestHistory[id]={id=id,title=title or (PartyLedgerQuestNames or {})[id] or ""}
    end
  elseif event=="TRADE_SKILL_CLOSE" or event=="CRAFT_CLOSE" then
    pending=false
  elseif event=="CHAT_MSG_LOOT" then
    recordLoot(total)
  elseif event=="NEW_RECIPE_LEARNED" then
    PL.ScanRecipes()
  elseif event=="TRADE_SKILL_SHOW" or event=="TRADE_SKILL_UPDATE" or event=="TRADE_SKILL_LIST_UPDATE" or event=="TRADE_SKILL_DATA_SOURCE_CHANGED" or event=="CRAFT_SHOW" or event=="CRAFT_UPDATE" then
    PL.ScanRecipes()
  elseif event=="UNIT_INVENTORY_CHANGED" and total~="player" then
    return
  elseif event=="TIME_PLAYED_MSG" and type(total)=="number" and type(atLevel)=="number" then
    playedTotal,playedLevel=math.max(0,total),math.max(0,atLevel)
    playedAt=try(GetTime) or 0
    playedForLevel=try(UnitLevel,"player")
  elseif event=="PLAYER_ENTERING_WORLD" and not requested then
    requested=true
    requestPlayed()
  elseif event=="PLAYER_LEVEL_UP" then
    requestPlayed()
  end
  if event=="PLAYER_MONEY" or event=="PLAYER_XP_UPDATE" or event=="PLAYER_LEVEL_UP" or event=="PLAYER_LOGOUT" then sampleSession() end
  if event=="PLAYER_LOGOUT" then PartyLedgerSessionLastSeen=nowEpoch() end
  if event=="PLAYER_LOGOUT" or (not (PL.IsDungeon and PL.IsDungeon()) and not try(UnitAffectingCombat,"player") and event=="PLAYER_ENTERING_WORLD") then capture() end
end)
PL.Capture=capture
-- Normal addon startup is deliberately silent.
