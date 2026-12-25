-- Native models only. Offline gear previews are approximate mannequins, not a
-- cached copy of the real player's face, outfit/transmog or live game model.
local PL=PartyLedger
local try=PL.Try
local races={human=1,orc=2,dwarf=3,nightelf=4,undead=5,scourge=5,tauren=6,gnome=7,troll=8}
-- Use populated NPC templates, not the bare race display records (49, 50,
-- etc.). Those raw records omit skin/face textures in the Forever client.
-- These are Creature IDs, not CreatureDisplayInfo IDs, male/female order.
-- Each is a normal standing humanoid of the corresponding race. The NPC
-- supplies a textured base; cached player equipment is attempted afterwards.
local creatures={
  [1]={197,375},     -- Human: Marshal McBride / Priestess Anetta
  [2]={3143,3145},   -- Orc: Gornek / Zureetha Fargaze
  [3]={713,1963},    -- Dwarf: Balir Frosthammer / Vidra Hearthstove
  [4]={2079,3593},   -- Night Elf: Conservator Ilthalaine / Alyissia
  [5]={1568,1661},   -- Undead: Undertaker Mordo / Novice Elreth
  [6]={2980,2991},   -- Tauren: Grull Hawkwind / Greatmother Hawkwind
  [7]={7954,7955},   -- Gnome: Binjy / Milli Featherwhistle
  [8]={3188,5884},   -- Troll: Master Gadrin / Mai'ah
}
function PL.ModelRace(d)
  local id=tonumber(d.raceID)
  if id and id>0 then return id end
  local n=tostring((type(d.raceFile)=="string" and d.raceFile~="" and d.raceFile) or d.race or ""):lower():gsub("[%s_%-]","")
  return races[n]
end
function PL.ModelCreature(d)
  local r=creatures[PL.ModelRace(d)]; local sex=tonumber(d.sex)
  if r and (sex==2 or sex==3) then return r[sex-1] end
end
local visibleSlots={[1]=true,[3]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true,[9]=true,[10]=true,[15]=true,[16]=true,[17]=true,[18]=true,[19]=true}
local function items(d)
  local out={}
  if type(d.equipment)=="table" then
    for _,item in ipairs(d.equipment) do
      if type(item)=="table" then
        local slot=tonumber(item.slot)
        local id=tonumber(item.id)
        local token=type(item.link)=="string" and item.link:match("|H(item:[%d:%-]+)|h")
        if not token and id and id>0 and id<100000000 and id==math.floor(id) then token="item:"..id end
        if visibleSlots[slot] and token and #token<=256 then
          out[#out+1]={slot=slot,token=token}
        end
      end
    end
  end
  table.sort(out,function(a,b) return a.slot<b.slot end)
  return out
end
function PL.ModelSignature(d)
  local a={tostring(PL.ModelCreature(d) or 0)}
  for _,v in ipairs(items(d)) do a[#a+1]=v.slot..":"..v.token end
  return table.concat(a,"|")
end
function PL.BindLiveModel(model,d)
  if not model or type(model.SetUnit)~="function" then return end
  for _,unit in ipairs(PL.UnitCandidates(d)) do
    local can=try(model.CanSetUnit,model,unit)
    if can~=false then
      -- Explicit false from the client is NOT success, even when pcall succeeds.
      local ok,result=pcall(model.SetUnit,model,unit,false)
      if not ok then ok,result=pcall(model.SetUnit,model,unit) end
      if ok and result~=false then return unit end
    end
  end
end
function PL.DressPreview(model,d)
  if not model or type(model.TryOn)~="function" then return 0 end
  local count=0
  for _,v in ipairs(items(d)) do
    local hand=v.slot==16 and "MAINHANDSLOT" or v.slot==17 and "SECONDARYHANDSLOT" or nil
    local ok,result
    if hand then ok,result=pcall(model.TryOn,model,v.token,hand)
    else ok,result=pcall(model.TryOn,model,v.token) end
    if ok and (result==nil or result==0 or result==true) then count=count+1 end
  end
  return count
end
-- A ready textured model can accept clothing; do not dress an empty actor.
function PL.PreviewReady(model)
  if type(model.GetModelFileID)~="function" then return true end
  local ok,id=pcall(model.GetModelFileID,model)
  if not ok then return true end -- older builds may omit a usable query
  return type(id)=="number" and id>0
end
function PL.ModelStand(model)
  if not model then return end
  if type(model.SetAnimation)=="function" then
    local anim=Enum and Enum.AnimationData
    try(model.SetAnimation,model,(anim and anim.Stand) or 0)
  elseif type(model.SetSequence)=="function" then
    try(model.SetSequence,model,0)
  end
end
function PL.PreparePreview(model,d)
  if not PL.PreviewReady(model) then return nil end
  if model.Undress then try(model.Undress,model) end
  PL.ModelStand(model)
  return PL.DressPreview(model,d)
end
function PL.LoadPreview(model,d)
  local id=PL.ModelCreature(d)
  if not id or not model or type(model.SetCreature)~="function" then return false end
  if model.ClearModel then try(model.ClearModel,model) end
  if model.SetAutoDress then try(model.SetAutoDress,model,false) end
  local ok,result=pcall(model.SetCreature,model,id)
  if not ok or result==false then return false end
  -- The template may be loaded asynchronously. Only dress it once ready.
  return true,PL.PreparePreview(model,d)
end
