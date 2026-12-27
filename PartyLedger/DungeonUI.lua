-- Dungeon page uses the existing resizable PartyAtlas dashboard's frame pool.
local PL=PartyLedger
local tab,selected,historyPage="Overview",nil,1
local function dt(v)
  v=math.max(0,math.floor(v or 0))
  return v>=3600 and string.format("%dh %02dm %02ds",math.floor(v/3600),math.floor(v/60)%60,v%60) or string.format("%dm %02ds",math.floor(v/60),v%60)
end
local function short(v)
  if type(v)~="number" then return "—" end
  if v>=1000000 then return string.format("%.2fm",v/1e6) end
  if v>=1000 then return string.format("%.1fk",v/1000) end
  return tostring(math.floor(v+.5))
end
local function coin(v)
  if type(v)~="number" then return "—" end
  return PL.FormatCoins and PL.FormatCoins(v,12) or string.format("%.2fg",v/10000)
end
local function stamp(v)
  return PL.Try(date,"%b %d  %H:%M",v) or tostring(v)
end
local function sorted(players)
  local list={}
  for _,p in pairs(players or {}) do list[#list+1]=p end
  table.sort(list,function(a,b)
    if (a.damage or -1)~=(b.damage or -1) then return (a.damage or -1)>(b.damage or -1) end
    return a.name<b.name
  end)
  return list
end
local function deaths(players)
  local n,known=0,false
  for _,p in pairs(players) do if p.deaths~=nil then n=n+p.deaths; known=true end end
  return known and n or nil
end
function PL.DungeonLiveView() return tab=="Overview" and PL.DungeonHasActive() end
function PL.SelectDungeonReport(r)
  tab="Run history"; selected={id=r.id,observer=r.observer}; historyPage=1
end
local function findSelected(runs)
  if selected then
    for _,run in ipairs(runs) do for _,r in ipairs(run.reports) do
      if r.id==selected.id and PL.SameName(r.observer,selected.observer) then return run end
    end end
  end
end
local function totals(runs)
  local out={}
  for _,r in ipairs(runs) do
    for k,p in pairs(r.players) do
      local x=out[k] or {name=p.name,runs=0,observed={}}
      out[k]=x; x.runs=x.runs+1
      for _,f in ipairs({"damage","healing","absorbs","interrupts","taken","dispels","deaths","lowMana","killingBlows"}) do
        if p[f]~=nil then x[f]=(x[f] or 0)+p[f]; x.observed[f]=(x.observed[f] or 0)+1 end
      end
    end
  end
  return out
end
function PL.DrawDungeons(ctx,entries)
  local W,P,C=ctx.width,ctx.canvas,ctx.colors
  local L,B,A,E=ctx.label,ctx.rect,ctx.action,ctx.edge
  local live=PL.DungeonActive()
  local runs=PL.DungeonHistory(entries)
  local y=0
  local function title(s) L(P,0,y,W,30,s,20,C.gold); y=y+36 end
  local function note(s) y=y+ctx.wrapped(P,0,y,W,s,12,C.muted)+7 end
  local function button(x,w,s,fn) return A(P,x,y,w,29,s,fn) end
  local function redraw() ctx.render() end
  local function sub(s) L(P,0,y,W,26,s,16,C.gold); y=y+30 end
  local function tileSet(tiles)
    local w=(W-30)/4
    for i,t in ipairs(tiles) do
      local b=B(P,(i-1)*(w+10),y,w,72,C.card); E(b,C.border)
      L(b,10,4,w-20,20,t[1],11,C.muted)
      L(b,10,24,w-20,26,t[2],17,t[3] or C.white)
      if t[4] then L(b,10,51,w-20,16,t[4],10,C.dim) end
    end
    y=y+82
  end
  local function selectRun(run)
    PL.SelectDungeonReport(run.base); ctx.scroll:SetVerticalScroll(0); redraw()
  end
  local function playerTable(players,combat,aggregate)
    local rows=sorted(players)
    local nameW=math.max(132,W*.23)
    local cw=(W-nameW-14)/6
    local labels={"Damage",aggregate and "Runs" or "DPS*","Healing","Taken","Interrupts","Deaths"}
    for i,s in ipairs(labels) do L(P,nameW+(i-1)*cw,y,cw-3,24,s,11,C.muted,"RIGHT") end
    L(P,10,y,nameW-15,24,"Character",11,C.muted); y=y+26
    if #rows==0 then note("No public player statistics recorded."); return end
    local maxDamage=0
    for _,p in ipairs(rows) do maxDamage=math.max(maxDamage,p.damage or 0) end
    for _,p in ipairs(rows) do
      local b=B(P,0,y,W,51,C.card)
      L(b,10,0,nameW-15,26,ctx.displayName(p),13,C.white)
      local values={short(p.damage),aggregate and tostring(p.runs) or short(p.damage and combat and combat>0 and p.damage/combat or nil),short(p.healing),short(p.taken),short(p.interrupts),short(p.deaths)}
      for i,v in ipairs(values) do L(b,nameW+(i-1)*cw,0,cw-3,26,v,12,i==1 and C.green or C.white,"RIGHT") end
      if p.damage and maxDamage>0 then B(b,10,29,math.max(1,(nameW-24)*p.damage/maxDamage),4,C.green) end
      local details="Killing blows "..short(p.killingBlows).."   •   Absorbs "..short(p.absorbs).."   •   Dispels "..short(p.dispels).."   •   Low mana "..(p.lowMana~=nil and dt(p.lowMana) or "—")
      if aggregate then details=details.."   •   Damage reports "..(p.observed.damage or 0).."/"..p.runs end
      L(b,10,34,W-20,15,details,10,C.muted)
      y=y+54
    end
    if not aggregate then note("* Observed damage divided by the selected observer's combat time, not the native meter's personal DPS. — means unavailable; counts may be partial.") end
  end
  local function timeline(r)
    sub("Time breakdown")
    local list={{"Combat",r.seconds.combat,C.green},{"Dead / recovery",r.seconds.recovery,{.66,.30,.27,1}},{"Idle with low mana",r.seconds.mana,{.35,.56,.84,1}},{"Other idle",r.seconds.other,C.gold},{"Unknown",r.seconds.unknown,C.dim}}
    local sum=0
    for _,v in ipairs(list) do sum=sum+(v[2] or 0) end
    local x=0
    B(P,0,y,W,20,C.dark)
    for _,v in ipairs(list) do if sum>0 and v[2]>0 then local w=W*v[2]/sum; B(P,x,y,w,20,v[3]); x=x+w end end
    y=y+27
    for i,v in ipairs(list) do
      local col=(i-1)%3; local row=math.floor((i-1)/3); local w=W/3
      B(P,col*w,y+row*22+7,9,9,v[3])
      L(P,col*w+15,y+row*22,w-20,22,v[1].."  "..dt(v[2]),11,C.white)
    end
    y=y+50
    note("Time categories are sampled estimates. Low mana means below 20%; other idle includes travel, loot and unclassified activity. "..r.lowPulls.." of "..r.pulls.." observed combat starts followed a low-mana sample.")
  end
  local function finance(run)
    local r=run.base
    sub("Dungeon finances")
    local gross=run.gold+run.value
    local fullyPriced=run.unpriced==0 and run.costReports==#run.reports
    local net=fullyPriced and gross-run.cost or nil
    tileSet({{"Coin loot",coin(run.gold)},{"Priced loot (AH)",coin(run.value),C.gold,run.unpriced.." unpriced units"},{"Entered costs",run.costReports>0 and coin(run.cost) or "—"},{"Est. net*",coin(net),C.green}})
    local names=sorted(run.players)
    local observedCount=#names
    note("Reporting characters: "..#run.reports.."/"..observedCount..". AH prices are cached estimates, not realized sales. *Net is shown only when all reporting characters entered costs and none of their recorded loot is unpriced; it excludes unreported activity.")
    if net and r.duration>0 then L(P,0,y,W,23,"Estimated net per observed hour: "..coin(net*3600/r.duration),13,C.green); y=y+29 end
    for _,v in ipairs(run.reports) do
      local own=PL.SameName(v.observer,PL.UnitFullName and PL.UnitFullName("player") or "")
      if own then
        button(W-170,170,"Edit my costs",function()
          ctx.prompt("Estimated consumables","Enter your total estimated consumable cost for this run in gold (e.g. 1.25).",v.cost and tostring(v.cost/10000) or "",function(amount)
            local n=tonumber(amount); if not n or n<0 or n>1000000 then return false,"Enter a valid non-negative gold amount." end
            return PL.DungeonSetSavedCost(v.id,n*10000)
          end)
        end); y=y+35
      end
      local card=B(P,0,y,W,52,C.card); E(card,C.border)
      L(card,10,2,W-20,24,ctx.displayName({name=v.observer}),14,C.white)
      L(card,10,27,W-20,20,"Coins "..coin(v.gold).."  •  AH est. "..coin(v.lootValue).."  •  Units "..v.lootCount.."  •  Cost "..coin(v.cost),11,C.muted)
      y=y+58
      for _,item in ipairs(v.items or {}) do
        L(P,10,y,W-160,22,PL.Text(item.name,100).." ×"..item.qty,12,C.white)
        L(P,W-145,y,135,22,item.unknown>0 and (coin(item.value).." + ?") or coin(item.value),12,C.gold,"RIGHT")
        y=y+22
      end
      if #v.items>0 then y=y+6 end
    end
  end
  local function detail(run)
    local r=run.base
    title(PL.Text(r.zone,100))
    note(r.status.."  •  "..stamp(r.start).."  •  "..#run.reports.." observer report(s)  •  Timings from "..ctx.displayName({name=r.observer}))
    tileSet({{"Observed duration",dt(r.duration),C.green},{"Observed deaths",short(deaths(run.players))},{"Observed wipes",short(r.wipes)},{"Observed kills",short(r.kills)}})
    if r.status=="Completed" then
      local previous
      for _,other in ipairs(runs) do local v=other.base
        if v.start<r.start and v.status=="Completed" and v.zone==r.zone and v.difficulty==r.difficulty and v.duration>0 then previous=v; break end
      end
      if previous then
        local delta=(previous.duration-r.duration)/previous.duration*100
        note(string.format("Previous completed run: %s  •  %.1f%% %s",dt(previous.duration),math.abs(delta),delta>=0 and "faster" or "slower"))
      end
    end
    timeline(r)
    sub("Boss encounters")
    if #r.bosses==0 then note("No confirmed encounter-end signals recorded; custom bosses may not expose them.")
    else for _,boss in ipairs(r.bosses) do L(P,5,y,W-140,24,PL.Text(boss.name,100),13,C.white); L(P,W-125,y,120,24,stamp(boss.at),11,C.muted,"RIGHT"); y=y+25 end; y=y+8 end
    sub("Player performance")
    if r.sessionCount==0 then note("Native combat session totals unavailable for this observer. Check that the game damage meter is enabled.")
    elseif r.meterPartial then note("Native damage-meter coverage is partial; the figures include only public sessions collected after combat.") end
    playerTable(run.players,r.seconds.combat,false)
    finance(run)
  end
  title("Dungeon analytics")
  local tabs={"Overview","Run history","Players","Hall of fame"}
  local tw=(W-18)/4
  for i,t in ipairs(tabs) do
    local b=button((i-1)*(tw+6),tw,t,function() tab=t; selected=nil; historyPage=1; ctx.scroll:SetVerticalScroll(0); redraw() end)
    if tab==t then ctx.fill(b,{.32,.24,.12,1}) end
  end
  y=y+40
  if tab=="Overview" then
    if live then
      sub(PL.Text(live.zone,100).."  •  "..live.status)
      tileSet({{"Elapsed tracked",dt(live.duration),C.green},{"Observed deaths",short(deaths(live.players))},{"Observed wipes",short(live.wipes)},{"Observed kills",short(live.kills)}})
      local bw=(W-16)/3
      button(0,bw,"Mark complete",function()
        ctx.prompt("Finish dungeon","Mark this run complete? Type COMPLETE after the final boss.","",function(v) if v~="COMPLETE" then return false,"Type COMPLETE" end; return PL.DungeonComplete() end)
      end)
      button(bw+8,bw,"End incomplete",function()
        ctx.prompt("End dungeon","Save this run as incomplete? Type END.","",function(v) if v~="END" then return false,"Type END" end; return PL.DungeonEnd() end)
      end)
      button(2*(bw+8),bw,"Enter costs",function()
        ctx.prompt("Estimated consumables","Enter your total estimated consumable cost for this run in gold (e.g. 1.25).",live.cost and tostring(live.cost/10000) or "",function(v) local n=tonumber(v); if not n or n<0 or n>1000000 then return false,"Enter a valid non-negative gold amount." end; return PL.DungeonCost(n*10000) end)
      end)
      y=y+36
      note(live.status=="Paused" and "Outside the dungeon. Return within two minutes to continue the same record." or "Tracking automatically. Complete the run after the final boss if Forever doesn't send a completion event.")
      timeline(live)
      sub("Player performance so far")
      playerTable(live.players,live.seconds.combat,false)
      sub("Your observed loot")
      tileSet({{"Coin loot",coin(live.gold)},{"Priced loot",coin(live.lootValue),C.gold},{"Unpriced units",tostring(live.unknownLoot)},{"Est. costs",coin(live.cost)}})
    else
      note("No active run. Enter a dungeon to begin automatically. After marking a run complete, leave the instance or use Start new run to record another.")
      button(0,200,"Start new run",function() local _,msg=PL.DungeonStart(); PL.Notice(msg); redraw() end); y=y+38
    end
    local completed=0; for _,r in ipairs(runs) do if r.base.status=="Completed" then completed=completed+1 end end
    sub("Your group's recorded history")
    tileSet({{"Recorded runs",tostring(#runs)},{"Completed",tostring(completed),C.green},{"Incomplete",tostring(#runs-completed)},{"Reporting scope",PL.Init().group and "Private group" or "Local only",C.gold}})
    note("Shared reports arrive with the normal out-of-dungeon sync. Observers of the same run are combined without adding duplicate combat totals.")
    if runs[1] then
      button(0,W,"View latest run: "..PL.Text(runs[1].base.zone,80),function() selectRun(runs[1]) end); y=y+40
    end
  elseif tab=="Run history" then
    local run=findSelected(runs)
    if run then
      button(0,150,"‹ Back to history",function() selected=nil; ctx.scroll:SetVerticalScroll(0); redraw() end); y=y+38
      detail(run)
    else
      note("Completed and incomplete runs. Click a run for its timings, bosses, player statistics and loot breakdown.")
      if #runs==0 then note("No dungeon runs recorded yet.") end
      local pages=math.max(1,math.ceil(#runs/12)); historyPage=math.min(pages,math.max(1,historyPage))
      if pages>1 then
        button(0,120,"Previous",function() historyPage=math.max(1,historyPage-1); redraw() end)
        L(P,128,y,W-256,29,historyPage.." / "..pages,12,C.muted,"CENTER")
        button(W-120,120,"Next",function() historyPage=math.min(pages,historyPage+1); redraw() end); y=y+36
      end
      for i=(historyPage-1)*12+1,math.min(#runs,historyPage*12) do
        local r=runs[i]; local d=r.base
        local card=B(P,0,y,W,66,C.card); E(card,C.border)
        L(card,10,2,W-200,25,PL.Text(d.zone,100),15,C.gold)
        L(card,W-195,2,185,25,d.status.."  •  "..dt(d.duration),12,d.status=="Completed" and C.green or C.muted,"RIGHT")
        L(card,10,30,W-165,25,stamp(d.start).."  •  "..#r.reports.." report(s)  •  "..d.wipes.." observed wipes",11,C.muted)
        A(card,W-150,31,139,27,"View report",function() selectRun(r) end)
        y=y+73
      end
    end
  elseif tab=="Players" then
    sub("Recorded player totals")
    note("Totals across retained, merged runs; not an all-time game record. Damage etc. represent only available native sessions. Different characters can have different coverage.")
    playerTable(totals(runs),nil,true)
  elseif tab=="Hall of fame" then
    note("Records from the retained run history. A missing public metric never earns an award.")
    local all=totals(runs)
    local awards={{"The Executioner","Most confirmed killing blows","killingBlows"},{"Damage Dealer","Most observed damage","damage"},{"Professional Floor Inspector","Most observed deaths","deaths"},{"Human Punching Bag","Most observed damage taken","taken"},{"Chronic Dehydration","Most sampled low-mana time","lowMana"},{"Shut Up","Most observed interrupts","interrupts"},{"Unpaid Babysitter","Most observed healing","healing"},{"The Bubble Machine","Most observed absorbs","absorbs"}}
    for _,a in ipairs(awards) do
      local best
      for _,p in pairs(all) do if p[a[3]] and p[a[3]]>0 and (not best or p[a[3]]>best[a[3]] or (p[a[3]]==best[a[3]] and p.name<best.name)) then best=p end end
      local card=B(P,0,y,W,62,C.card); E(card,C.border)
      L(card,12,2,W-210,27,a[1],15,C.gold)
      L(card,12,30,W-210,24,a[2],11,C.muted)
      L(card,W-195,2,183,27,best and ctx.displayName(best) or "—",14,C.white,"RIGHT")
      L(card,W-195,30,183,24,best and (a[3]=="lowMana" and dt(best[a[3]]) or short(best[a[3]])) or "No record",11,C.green,"RIGHT")
      y=y+69
    end
    local richest,fastest,reckless,bestNet
    local lootByPlayer={}
    for _,run in ipairs(runs) do for _,r in ipairs(run.reports) do
      local k=PL.NameKey(r.observer)
      local p=lootByPlayer[k] or {name=r.observer,value=0}; lootByPlayer[k]=p; p.value=p.value+r.lootValue
    end end
    local lootGoblin
    for _,p in pairs(lootByPlayer) do if p.value>0 and (not lootGoblin or p.value>lootGoblin.value) then lootGoblin=p end end
    local lootCard=B(P,0,y,W,62,C.card); E(lootCard,C.border)
    L(lootCard,12,2,W-210,27,"Loot Goblin",15,C.gold)
    L(lootCard,12,30,W-210,24,"Highest recorded AH-valued loot",11,C.muted)
    L(lootCard,W-195,2,183,27,lootGoblin and ctx.displayName(lootGoblin) or "—",14,C.white,"RIGHT")
    L(lootCard,W-195,30,183,24,lootGoblin and coin(lootGoblin.value) or "No record",11,C.green,"RIGHT")
    y=y+69
    for _,r in ipairs(runs) do
      local d=r.base
      if not richest or r.gold+r.value>richest.gold+richest.value then richest=r end
      if d.status=="Completed" and d.duration>0 and (not fastest or d.duration<fastest.base.duration) then fastest=r end
      if d.lowPulls>0 and (not reckless or d.lowPulls>reckless.base.lowPulls) then reckless=r end
      if r.costReports==#r.reports and r.unpriced==0 and d.duration>0 and d.status=="Completed" and (not bestNet or r.gold+r.value-r.cost>bestNet.gold+bestNet.value-bestNet.cost) then bestNet=r end
    end
    sub("Dungeon records")
    for _,a in ipairs({{"Fastest observed completed run",fastest,fastest and dt(fastest.base.duration)},{"Loot Goblin — largest observed gross",richest,richest and coin(richest.gold+richest.value)},{"Reckless Endangerment — low-mana pulls",reckless,reckless and tostring(reckless.base.lowPulls)},{"Highest estimated net for reporters",bestNet,bestNet and coin(bestNet.gold+bestNet.value-bestNet.cost)}}) do
      L(P,0,y,W*.56,28,a[1],12,C.muted)
      L(P,W*.56,y,W*.44,28,a[2] and PL.Text(a[2].base.zone,80).." • "..a[3] or "—",12,C.white,"RIGHT")
      y=y+31
    end
  end
  return y+8
end

-- A small local report, never a raid/party chat message. Only shown after a
-- confirmed or manually marked completion and dismissed by the player.
local popup
function PL.DungeonReportReady(r)
  local ok=PL.Try(UnitAffectingCombat,"player")
  if type(issecretvalue)=="function" and issecretvalue(ok) then return end
  if ok~=false and ok~=0 then return end
  if not popup then
    popup=CreateFrame("Frame","PartyAtlasDungeonReport",UIParent,"BackdropTemplate")
    popup:SetSize(400,210); popup:SetPoint("CENTER",UIParent,"CENTER",0,0)
    popup:SetFrameStrata("DIALOG"); popup:SetClampedToScreen(true); popup:EnableMouse(true)
    local bg=popup:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(.085,.075,.055,.98)
    if popup.SetBackdrop then popup:SetBackdrop({edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=24}) end
    popup.title=popup:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    popup.title:SetPoint("TOPLEFT",20,-20); popup.title:SetPoint("TOPRIGHT",-20,-20)
    popup.title:SetTextColor(1,.82,.25)
    popup.body=popup:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    popup.body:SetPoint("TOPLEFT",24,-55); popup.body:SetPoint("TOPRIGHT",-24,-55); popup.body:SetJustifyH("LEFT"); popup.body:SetWordWrap(true)
    local open=CreateFrame("Button",nil,popup,"UIPanelButtonTemplate")
    open:SetSize(160,29); open:SetPoint("BOTTOMLEFT",20,18); open:SetText("View full report")
    open:SetScript("OnClick",function() popup:Hide(); if PL.OpenDungeonReport then PL.OpenDungeonReport(popup.report) end end)
    local close=CreateFrame("Button",nil,popup,"UIPanelButtonTemplate")
    close:SetSize(120,29); close:SetPoint("BOTTOMRIGHT",-20,18); close:SetText("Close"); close:SetScript("OnClick",function() popup:Hide() end)
  end
  popup.report=r
  popup.title:SetText("Dungeon complete!")
  local d=deaths(r.players)
  popup.body:SetText(PL.Text(r.zone,100).."\n"..dt(r.duration).." • "..(d~=nil and tostring(d) or "Unknown").." observed deaths • "..r.wipes.." observed wipes\n\n"..(d and d>0 and "The floor inspection committee appreciates your service." or "The goblins logged the results. Allegedly, this is competence."))
  popup:Show()
end
