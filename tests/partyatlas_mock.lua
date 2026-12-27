local root="PartyLedger/"
local stamp=1766650000
local clock=100
local clients,deliveries,sendlog={}, {}, {}
local function clone(t,seen)
  if type(t)~="table" then return t end
  seen=seen or {}; if seen[t] then return seen[t] end
  local v={}; seen[t]=v; for k,x in pairs(t) do v[clone(k,seen)]=clone(x,seen) end; return v
end
local function newClient(name,money,db)
  local env=setmetatable({}, {__index=_G}); env._G=env; env.frames={}; env.filters={}; env.friendState={}; env.chat={}; env.money=money; env.filteredErrors={}
  local methods={}
  local function obj(kind,objectName,parent)
    local o={kind=kind,objectName=objectName,parent=parent,scripts={},events={},shown=true,w=100,h=25,txt="",level=1,mouse=false,enabled=true}
    setmetatable(o,{__index=function(t,k) return methods[k] or (type(k)=="string" and k:match("^[A-Z]") and function() end or nil) end})
    if objectName then env[objectName]=o end
    return o
  end
  function methods:SetSize(w,h) assert(w>=0 and h>=0,"nonnegative frame dimensions"); self.w=w; self.h=h end
  function methods:SetWidth(w) self.w=w end
  function methods:SetHeight(h) self.h=h end
  function methods:GetWidth() return self.w end
  function methods:GetHeight() return self.h end
  function methods:SetParent(p) self.parent=p end
  function methods:GetFrameLevel() return self.level end
  function methods:SetFrameLevel(level) self.level=level end
  function methods:SetFrameStrata(strata) self.strata=strata end
  function methods:GetFrameStrata() return self.strata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM" end
  function methods:SetToplevel(flag) self.topLevel=flag end
  function methods:IsToplevel() return self.topLevel==true end
  -- Model native click/show raising only within the same stratum.
  local strataOrder={BACKGROUND=1,LOW=2,MEDIUM=3,HIGH=4,DIALOG=5,FULLSCREEN=6,FULLSCREEN_DIALOG=7,TOOLTIP=8}
  function methods:Raise()
    env.raiseSerial=(env.raiseSerial or 0)+1; self.raiseOrder=env.raiseSerial
  end
  env.frameAbove=function(left,right)
    local l,r=strataOrder[left:GetFrameStrata()],strataOrder[right:GetFrameStrata()]
    if l~=r then return l>r end
    return (left.raiseOrder or 0)>(right.raiseOrder or 0)
  end
  function methods:EnableMouse(flag) self.mouse=flag end
  function methods:SetEnabled(flag) self.enabled=flag end
  function methods:SetMaxLetters(n) self.maxLetters=n end
  function methods:SetMaxBytes(n) self.maxBytes=n end
  function methods:SetMultiLine(flag) self.multiline=flag end
  function methods:HasFocus() return env.focus==self end
  function methods:SetFocus()
    if self.kind~="EditBox" or not self.enabled or not self:IsVisible() or env.focus==self then return end
    if env.focus then env.focus:ClearFocus() end
    env.focus=self
    if self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end
  end
  function methods:ClearFocus()
    if env.focus~=self then return end
    env.focus=nil
    if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
  end
  function methods:CreateTexture() return obj("Texture",nil,self) end
  function methods:CreateFontString() return obj("FontString",nil,self) end
  function methods:CreateLine() return obj("Line",nil,self) end
  function methods:GetStringHeight() return 18 end
  function methods:SetScript(k,v) self.scripts[k]=v end
  function methods:GetScript(k) return self.scripts[k] end
  function methods:RegisterEvent(k) self.events[k]=true end
  function methods:Show()
    local wasShown=self.shown; self.shown=true
    if not wasShown and self:IsToplevel() then self:Raise() end
  end
  function methods:Hide()
    if not self.shown then return end
    self.shown=false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
    if self.kind=="EditBox" then self:ClearFocus() end
  end
  function methods:IsShown() return self.shown end
  function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
  function methods:IsMouseOver() return self.mouseOver==true end
  function methods:GetVerticalScroll() return self.scroll or 0 end
  function methods:SetScrollChild(child) self.scrollChild=child end
  function methods:GetHorizontalScroll() return self.hScroll or 0 end
  function methods:SetHorizontalScroll(v)
    assert(v>=0 and (not self.scrollChild or v<=math.max(0,self.scrollChild.w-self.w)+.01),"horizontal scroll within native child bounds")
    self.hScroll=v
  end
  function methods:GetStringWidth()
    return #tostring(self.txt):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t","o")*6
  end
  function methods:SetVerticalScroll(v) self.scroll=v end
  function methods:GetVerticalScrollRange() return 2000 end
  function methods:GetValue() return self.value or 0 end
  function methods:SetValue(v) self.value=v end
  function methods:SetText(v)
    self.txt=v
    if self.kind=="EditBox" and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false) end
  end
  function methods:GetText() return self.txt end
  function methods:GetTextColor() return 1,1,1 end
  function methods:GetChildren() return end
  function methods:GetName() return self.objectName end
  function methods:SetScale(v) self.scale=v end
  function methods:GetScale() return self.scale or 1 end
  function methods:GetEffectiveScale() return (self.scale or 1)*(self.parent and self.parent:GetEffectiveScale() or 1) end
  function methods:SetPoint(point,relative,relativePoint,x,y) self.anchor={point=point,relative=relative,x=x or 0,y=y or 0} end
  function methods:ClearAllPoints() self.anchor=nil end
  function methods:GetLeft()
    if self.objectName=="PartyAtlasWindowHost" then
      return self.anchor and self.anchor.point=="TOPLEFT" and self.anchor.x or (self.parent.w-self.w)/2
    end
    return 0
  end
  function methods:GetTop()
    if self.objectName=="PartyAtlasWindowHost" then
      return self.anchor and self.anchor.point=="TOPLEFT" and self.parent.h+self.anchor.y or (self.parent.h+self.h)/2
    end
    return self.h
  end
  function methods:ClearLines() self.lines=0 end
  function methods:NumLines() return self.lines or 0 end
  function methods:AddLine() self.lines=(self.lines or 0)+1 end
  function methods:AddDoubleLine() self.lines=(self.lines or 0)+1 end
  function methods:SetHyperlink() self.lines=4 end
  function methods:SetUnit(u) self.boundUnit=u; return not env.failUnits or not env.failUnits[u] end
  function methods:CanSetUnit(u) return not env.rejectUnits or not env.rejectUnits[u] end
  function methods:SetDisplayInfo(id) self.displayID=id; return true end
  function methods:SetCreature(id) self.creatureID=id; return not env.failCreature end
  function methods:ClearModel() self.boundUnit=nil; self.displayID=nil; self.creatureID=nil end
  function methods:Undress() self.dressed={} end
  function methods:SetAlpha(x) self.alpha=x end
  function methods:TryOn(tok,slot) self.dressed=self.dressed or {}; table.insert(self.dressed,{tok,slot}); return 0 end
  function methods:SetAnimation(n) self.animation=n end
  function methods:GetModelFileID() return (self.boundUnit or self.displayID or (self.creatureID and not env.pendingCreature)) and 1 or 0 end
  function methods:SetTexture(t) self.texture=t end
  env.CreateFrame=function(kind,n,parent) local f=obj(kind,n,parent); env.frames[#env.frames+1]=f; return f end
  -- Simulate an actual click and keyboard input, rather than mutating the
  -- editor's text directly. A disabled/nonfocusable editor cannot pass.
  env.clickInput=function(f)
    assert(f and f:IsVisible() and f.mouse,"input visible and mouse enabled")
    local window=f
    while window and not window:IsToplevel() do window=window.parent end
    if window then window:Raise() end
    if f.scripts.OnMouseDown then f.scripts.OnMouseDown(f,"LeftButton") end
  end
  env.typeText=function(v)
    local f=env.focus
    assert(f and f.kind=="EditBox" and f.enabled and f:IsVisible(),"visible enabled edit box has keyboard focus")
    assert(not v:find("\n",1,true) or f.multiline,"multiline keyboard input")
    local limit=math.min(f.maxLetters or math.huge,f.maxBytes or math.huge)
    if limit==0 then limit=math.huge end
    f.txt=(f.txt..v):sub(1,limit)
    if f.scripts.OnTextChanged then f.scripts.OnTextChanged(f,true) end
  end

  env.UIParent=obj("Frame","UIParent"); env.UIParent.w=1600; env.UIParent.h=900
  env.GameTooltip=obj("GameTooltip")
  env.SlashCmdList={}; env.UISpecialFrames={}
  env.DEFAULT_CHAT_FRAME={AddMessage=function(_,m) env.chat[#env.chat+1]=m end}
  env.print=function(...) error("Unexpected chat print") end
  env.GetCursorPosition=function() return env.cursorX or 200,env.cursorY or 150 end
  env.GetTime=function() return clock end
  env.GetServerTime=function() return stamp+math.floor(clock) end
  env.time=env.GetServerTime; env.date=os.date
  env.units={}
  env.GetUnitName=function(unit) if unit=="player" then return name elseif env.units[unit] then return env.units[unit].name end end
  env.UnitName=env.GetUnitName; env.UnitFullName=env.GetUnitName
  env.UnitClassification=function(unit) return env.units[unit] and env.units[unit].rank or "normal" end
  env.UnitIsDead=function(unit) return env.units[unit] and env.units[unit].dead==true or false end
  env.GetRealZoneText=function() return "Riverglades" end
  env.COMBATLOG_XPGAIN_FIRSTPERSON_GROUP="%s dies, you gain %d experience. (+%d group bonus)"
  env.UnitGUID=function(unit) if unit=="player" then return name elseif env.units[unit] then return env.units[unit].guid end end
  env.UnitExists=function(unit) return unit=="player" or env.units[unit]~=nil end
  env.UnitIsPlayer=env.UnitExists
  env.UnitIsConnected=function(unit) return env.UnitExists(unit) and (not env.units[unit] or env.units[unit].connected~=false) end
  env.GetNumSubgroupMembers=function() return 0 end
  env.UnitRace=function() return "Human" end
  env.UnitClass=function() return "Warrior" end
  env.UnitLevel=function() return 43 end
  env.UnitXP=function() return 300 end
  env.UnitXPMax=function() return 1000 end
  env.GetMoney=function() return env.money end
  env.UnitHealthMax=function() return 1000 end
  env.UnitPowerMax=function() return 0 end
  env.UnitSex=function() return 2 end
  env.IsInInstance=function() return false,"none" end
  env.UnitAffectingCombat=function() return false end
  env.InCombatLockdown=function() return false end
  env.GetNumPartyMembers=function() return 0 end
  env.GetNumRaidMembers=function() return 0 end
  env.GetNumFriends=function() local count=0; for _ in pairs(env.friendState) do count=count+1 end; return count end
  env.GetFriendInfo=function(index)
    local i=0; for n,online in pairs(env.friendState) do i=i+1; if i==index then return n,43,"Warrior","",online end end
  end
  env.ChatFrame_AddMessageEventFilter=function(event,fn) env.filters[event]=fn end
  env.ERR_CHAT_PLAYER_NOT_FOUND_S="No player named '%s' is currently playing."
  env.RegisterAddonMessagePrefix=function() return true end
  env.SendAddonMessage=function(prefix,m,dist,target)
    local n=target:gsub("-"," "):lower()
    sendlog[#sendlog+1]={source=name,target=n,msg=m,time=clock}
    deliveries[#deliveries+1]={env=env,target=n,prefix=prefix,msg=m}
    return true
  end
  env.PartyLedgerDB=clone(db)
  for _,f in ipairs({"Codec.lua","Finance.lua","Market.lua","Feedback.lua","PartyLedger.lua","Sync.lua","RareKills.lua","DungeonAnalytics.lua","DungeonUI.lua","AuctionSales.lua","ReleaseNotes.lua","SecretSummon.lua","Models.lua","Minimap.lua","Dashboard.lua"}) do
    assert(loadfile(root..f,"t",env))()
  end
  env.fire=function(event,...)
    for _,f in ipairs(env.frames) do if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f,event,...) end end
  end
  env.tick=function(dt)
    for _,f in ipairs(env.frames) do if f.scripts.OnUpdate and f.shown then f.scripts.OnUpdate(f,dt) end end
  end
  clients[name:lower()]=env
  return env
end
local roster={
  ["owner example"]={name="Owner Example",alts={},permissions={}},
  ["member example"]={name="Member Example",alts={},permissions={}},
  ["offline example"]={name="Offline Example",alts={},permissions={}}
}
local function db(name,owner)
  local g={id="group-1",owner="Owner Example",name="Original group",main=name:lower(),roster=roster,revision=4,credential="secret",pending={}}
  if owner then g.secrets={["owner example"]="secret",["member example"]="secret2"} end
  return {nameIdentityVersion=2,group=g,aliases={},members={[name:lower()]={name=name,level=43,gold="20.0000",capturedAt=stamp-200}}}
end
local a=newClient("Owner Example",300000,db("Owner Example",true))
local b=newClient("Member Example",400000,db("Member Example",false))
a.friendState["Member Example"]=true; b.friendState["Owner Example"]=true
a.friendState["Offline Example"]=false; b.friendState["Offline Example"]=false
local function pump(seconds)
  for step=1,math.ceil(seconds*5) do
    clock=clock+.2
    local q=deliveries; deliveries={}
    for _,m in ipairs(q) do
      local t=clients[m.target]
      if t then
        local src
        for n,c in pairs(clients) do if c==m.env then src=n; break end end
        if src then
          local full=src=="owner example" and "Owner Example" or "Member Example"
          t.fire("CHAT_MSG_ADDON",m.prefix,m.msg,"WHISPER",full)
        end
      else
        local err="No player named 'Unknown Example' is currently playing."
        m.env.fire("CHAT_MSG_SYSTEM",err)
        m.env.filteredErrors[#m.env.filteredErrors+1]=m.env.filters.CHAT_MSG_SYSTEM(nil,nil,err)
      end
    end
    for _,e in pairs(clients) do e.tick(.2) end
  end
end
a.fire("PLAYER_LOGIN"); b.fire("PLAYER_LOGIN"); a.fire("PLAYER_ENTERING_WORLD",true,false); b.fire("PLAYER_ENTERING_WORLD",true,false)
assert(a.PartyAtlasReleaseNotes:IsShown() and b.PartyAtlasReleaseNotes:IsShown(),"new version notes shown")
assert(a.PartyLedgerDB.releaseNotesSeen==nil,"not acknowledged before OK")
a.PartyAtlasReleaseNotesOK.scripts.OnClick(); b.PartyAtlasReleaseNotesOK.scripts.OnClick()
assert(not a.PartyAtlasReleaseNotes:IsShown() and a.PartyLedgerDB.releaseNotesSeen==a.PartyLedger.VERSION,"OK acknowledges exact version")
a.fire("PLAYER_ENTERING_WORLD",true,false)
assert(not a.PartyAtlasReleaseNotes:IsShown(),"notes stay dismissed for the session")
pump(70)
assert(a.PartyLedgerDB.group.id=="group-1" and b.PartyLedgerDB.group.revision==4,"existing group preserved")
assert(#a.chat==0 and #b.chat==0,"silent startup")
assert(a.PartyLedgerDB.members["member example"],"remote snapshot sync")
assert(a.PartyLedgerDB.financeHistory["member example"],"remote finance sync")
for _,s in ipairs(sendlog) do assert(s.target~="offline example","known offline peer received a message") end
local finance=b.PartyLedgerFinance
assert(finance.legacy and finance.legacy[2]==200000,"cached baseline migrated")
b.money=480000; b.fire("PLAYER_MONEY"); b.money=450000; b.fire("PLAYER_MONEY")
assert(finance.points[#finance.points][3]==80000 and finance.points[#finance.points][4]==30000,"exact copper totals")
pump(160)
local received=a.PartyLedgerDB.financeHistory["member example"]
assert(received.points[#received.points][2]==450000,"history catches up across peers")
assert(a.PartyLedger.FinanceFor(a.PartyLedgerDB.members["member example"],stamp-600,a.GetServerTime()).net==50000,"net change")
-- Verify scoped chat suppression for a discovery probe.
a.PartyLedgerDB.group.roster["unknown example"]={name="Unknown Example",alts={},permissions={}}
a.fire("FRIENDLIST_UPDATE"); pump(40)
local f=a.filters.CHAT_MSG_SYSTEM
assert(a.filteredErrors[1]==true,"exact delivery error suppressed")
assert(not f(nil,nil,"No player named 'Someone Else' is currently playing."),"unrelated whisper error remains visible")
assert(not f(nil,nil,"Guild event unrelated"),"unrelated system message remains visible")
-- Report queue and ack.
local ok,msg=b.PartyLedger.SubmitFeedback("Bug","Tooltips had broken coin formatting.")
assert(ok,msg)
pump(100)
assert(b.PartyLedger.FeedbackList()[1].status=="Delivered","report acknowledged")
assert(a.PartyLedger.FeedbackList()[1].body=="Tooltips had broken coin formatting.","report delivered to owner")
assert(#a.chat==0 and #b.chat==0,"normal sync and feedback silent")
-- Queue while owner is explicitly offline, then reconnect and receive ACK.
b.friendState["Owner Example"]=false; b.fire("FRIENDLIST_UPDATE")
clients["owner example"]=nil
assert(b.PartyLedger.SubmitFeedback("Suggestion","Add another finance view."))
pump(60)
assert(b.PartyLedger.FeedbackList()[1].status=="Queued","offline owner leaves report queued")
clients["owner example"]=a; b.friendState["Owner Example"]=true; b.fire("FRIENDLIST_UPDATE"); pump(100)
assert(b.PartyLedger.FeedbackList()[1].status=="Delivered","queued report delivered after owner returns")
assert(a.PartyLedger.FeedbackList()[1].body=="Add another finance view.","owner inbox recovered report")

-- UI smoke test: open real dashboard, navigate to Finances, Feedback, and back.
a.SlashCmdList.PARTYLEDGERWINDOW("")
local function clickLabel(env,title)
  for _,f in ipairs(env.frames) do
    local fs=rawget(f,"pltext") or rawget(f,"label")
    if type(fs)=="table" and fs.txt==title and f.shown and f.scripts.OnClick then f.scripts.OnClick(f); return true end
  end
  return false
end
-- Native window geometry, fixed scale, independent axes and all eight handles.
assert(not clickLabel(a,"Characters"),"redundant Characters navigation removed")
assert(clickLabel(a,"Details"),"individual character details retained")
assert(clickLabel(a,"Overview"),"back to overview")
local grip=a.PartyAtlasResizeGrip
local dashboard=a.PartyLedgerDashboard
local windowHost=a.PartyAtlasWindowHost
assert(grip and grip:IsVisible() and dashboard.parent==windowHost,"visible native resize grip with unscaled host")
-- Normal game windows must share focus instead of being trapped beneath
-- PartyAtlas. This mock tests frame configuration and native focus ordering.
assert(dashboard:GetFrameStrata()=="MEDIUM" and windowHost:GetFrameStrata()=="MEDIUM","non-modal dashboard and host strata")
assert(dashboard:IsToplevel() and dashboard.mouse and not windowHost.mouse,"dashboard native focus; anchor host doesn't consume input")
assert(grip:GetFrameStrata()=="MEDIUM","resize controls inherit normal strata")
local bag=a.CreateFrame("Frame","MockBagWindow",a.UIParent)
bag:SetFrameStrata("MEDIUM"); bag:SetToplevel(true); bag:EnableMouse(true)
bag:Hide(); bag:Show()
assert(a.frameAbove(bag,dashboard),"opening another normal window brings it above dashboard")
a.clickInput(dashboard); assert(a.frameAbove(dashboard,bag),"dashboard can regain normal focus")
a.clickInput(bag); assert(a.frameAbove(bag,dashboard),"other window regains normal focus")
a.PartyLedger.OnData(); pump(1)
assert(a.frameAbove(bag,dashboard),"sync render must not steal window focus")
bag:Hide()
print("PASS: normal dashboard frame strata, focus order, host input and non-stealing redraw.")
local function drag(handle,dx,dy)
  a.cursorX,a.cursorY=900,400
  assert(handle and handle:IsVisible(),"resize handle visible")
  handle.scripts.OnMouseDown(handle,"LeftButton")
  a.cursorX,a.cursorY=900+dx,400+dy
  a.tick(.15)
  handle.scripts.OnMouseUp(handle,"LeftButton")
  assert(dashboard:GetScale()==1 and windowHost:GetScale()==1,"UI scale remains native")
  assert(windowHost.w==dashboard.w and windowHost.h==dashboard.h,"host tracks real layout dimensions")
end
local ow,oh=dashboard.w,dashboard.h
drag(grip,-250,180)
assert(dashboard.w==ow-250 and dashboard.h==oh-180,"corner changes actual independent dimensions")
local savedW,savedH=a.PartyLedgerDB.dashboardWidth,a.PartyLedgerDB.dashboardHeight
assert(savedW==dashboard.w and savedH==dashboard.h,"chosen dimensions saved")
a.SlashCmdList.PARTYLEDGERWINDOW(""); a.SlashCmdList.PARTYLEDGERWINDOW("")
assert(dashboard.w==savedW and dashboard.h==savedH,"reopening restores chosen dimensions")
local right=windowHost:GetLeft()+dashboard.w
drag(a.PartyAtlasResizeLeft,40,0)
assert(dashboard.w==savedW-40 and dashboard.h==savedH and windowHost:GetLeft()+dashboard.w==right,"left edge keeps right side fixed")
local bottom=windowHost:GetTop()-dashboard.h
drag(a.PartyAtlasResizeTop,0,40)
assert(dashboard.w==savedW-40 and dashboard.h==savedH+40 and windowHost:GetTop()-dashboard.h==bottom,"top edge keeps bottom fixed")
drag(a.PartyAtlasResizeRight,20,0)
assert(dashboard.w==savedW-20 and dashboard.h==savedH+40,"right edge changes width only")
drag(a.PartyAtlasResizeBottom,0,30)
assert(dashboard.w==savedW-20 and dashboard.h==savedH+10,"bottom edge changes height only")
for _,name in ipairs({"TopLeft","TopRight","BottomLeft"}) do
  local b=a["PartyAtlasResize"..name]
  assert(b and b:IsVisible(),"all corners available")
  drag(b,0,0)
end
drag(grip,-900,900)
assert(dashboard.w==850 and dashboard.h==440,"minimum readable dimensions")
for _,page in ipairs({"Professions","Quest log","Settings","Overview"}) do
  assert(clickLabel(a,page),"compact navigation "..page)
end
drag(grip,9000,-4000)
assert(windowHost.w<=a.UIParent.w-23.99 and windowHost.h<=a.UIParent.h-23.99,"maximum size fits screen")
grip.scripts.OnMouseDown(grip,"RightButton")
assert(a.PartyLedgerDB.dashboardWidth==nil and dashboard.w==ow and dashboard.h==oh,"right click resets native default size")
-- Legacy scale is migrated once, without changing text scale.
a.SlashCmdList.PARTYLEDGERWINDOW("")
a.PartyLedgerDB.dashboardScale=.8
a.SlashCmdList.PARTYLEDGERWINDOW("")
assert(dashboard.w==1008 and dashboard.h==624 and dashboard:GetScale()==1 and a.PartyLedgerDB.dashboardScale==nil,"legacy preference migrates")
grip.scripts.OnMouseDown(grip,"RightButton")
a.cursorX,a.cursorY=nil,nil
-- Mock Auctionator cache: unordered daily records, a negative mover,
-- missing history, and a price with no cached quote. Never issue a scan.
local priceById={[13463]=45000,[4306]=900,[12360]=250000}
local historyById={
  ["13463"]={{rawDay="19",minSeen=30000},{rawDay="21",minSeen=44000},{rawDay="20",minSeen=40000}},
  ["4306"]={{rawDay=30,minSeen=1000},{rawDay=32,minSeen=900}},
  ["12360"]={{rawDay=32,minSeen=250000}}
}
a.Auctionator={API={v1={GetAuctionPriceByItemID=function(_,id) return priceById[id] end,GetAuctionAgeByItemID=function() return 0 end}},Database={GetPriceHistory=function(_,id) return historyById[id] or {} end}}
local quotes,state=a.PartyLedger.MarketQuotes()
assert(state=="ready" and #quotes==3,"market uses cached price API only")
assert(quotes[1].id==13463 and math.abs(quotes[1].pct-12.5)<.0001 and quotes[1].prior==40000,"prior distinct day, not order or first day")
assert(quotes[2].id==4306 and quotes[2].pct==-10 and quotes[2].gap==2,"negative mover across missing day")
assert(quotes[3].id==12360 and quotes[3].pct==nil,"single price shows no invented movement")
local blank,missing=b.PartyLedger.MarketQuotes()
assert(#blank==0 and missing=="unavailable","safe without Auctionator")
assert(clickLabel(a,"Finances"),"finances navigation")
assert(a.PartyAtlasMarketTicker:IsVisible(),"ticker visible on the exchange")
assert(clickLabel(a,"14 days"),"range button")
assert(clickLabel(a,"24 hours"),"intraday range button")
assert(clickLabel(a,"Fit data: ON") and clickLabel(a,"Fit data: OFF"),"fit/full time range toggle")
local tape=a.PartyAtlasQuoteTape
local ticker=a.PartyAtlasMarketTicker
assert(tape and tape:IsVisible(),"native clipped ticker viewport")
local hasUp,hasDown,hasUnknown=false,false,false
for _,f in ipairs(a.frames) do
  local fs=rawget(f,"label")
  if f.parent==tape.scrollChild and type(fs)=="table" and f:IsVisible() then
    local txt=fs:GetText()
    assert(not txt:find("▲",1,true) and not txt:find("▼",1,true),"ticker avoids missing font glyphs")
    if txt:find("DREAMFOIL",1,true) then hasUp=txt:find("TickerUp:12:12|t",1,true)~=nil end
    if txt:find("SILK CLOTH",1,true) then hasDown=txt:find("TickerDown:12:12|t",1,true)~=nil end
    if txt:find("ARCANITE BAR",1,true) then hasUnknown=not txt:find("TickerUp",1,true) and not txt:find("TickerDown",1,true) end
  end
end
assert(hasUp and hasDown and hasUnknown,"green/up, red/down and no-history quote texture choices")
for _,n in ipairs({"TickerUp","TickerDown"}) do
  local asset=assert(io.open(root.."Media/"..n..".tga","rb"))
  local hdr=asset:read(18); asset:close()
  assert(#hdr==18 and hdr:byte(3)==2 and hdr:byte(13)==32 and hdr:byte(15)==32 and hdr:byte(17)==32,"valid 32-bit arrow asset")
end
local offset=tape:GetHorizontalScroll()
ticker.scripts.OnUpdate(ticker,.1)
assert(tape:GetHorizontalScroll()>offset,"ticker moves continuously without a click")
ticker.mouseOver=true; offset=tape:GetHorizontalScroll()
ticker.scripts.OnUpdate(ticker,.1)
assert(tape:GetHorizontalScroll()==offset,"ticker pauses on hover")
ticker.mouseOver=false
local wrappedTape=false
for i=1,300 do
  local prev=tape:GetHorizontalScroll()
  ticker.scripts.OnUpdate(ticker,.15)
  if tape:GetHorizontalScroll()<prev then wrappedTape=true end
end
assert(wrappedTape,"ticker loops seamlessly through its duplicated head")
offset=tape:GetHorizontalScroll()
assert(clickLabel(a,"7 days"),"range change while ticker moving")
assert(tape:GetHorizontalScroll()==offset,"chart repaint does not restart ticker")
local tapeWidth=tape.w
drag(grip,-900,900)
assert(tape.w<tapeWidth and tape:IsVisible(),"ticker reflows to narrower viewport")
grip.scripts.OnMouseDown(grip,"RightButton")
assert(tape.w==tapeWidth,"ticker restores full width")
a.cursorX,a.cursorY=nil,nil
local chart=a.PartyAtlasGoldChart
assert(chart:IsVisible(),"exchange chart visible")
chart.mouseOver=true; chart.scripts.OnUpdate(chart,1)
assert(a.GameTooltip:IsShown() and a.GameTooltip:NumLines()>1,"chart hover quotes recorded balances")
chart.mouseOver=false; chart.scripts.OnLeave()
assert(not a.GameTooltip:IsShown(),"chart hover clears on leave")
assert(clickLabel(a,"Settings"),"settings nav")
assert(not a.PartyAtlasMarketTicker:IsVisible(),"ticker hidden outside exchange")
-- Secret summon: normal spell events, no macro or action-bar changes.
local S=a.PartyLedger
local messages={}
a.SendChatMessage=function(m,c) messages[#messages+1]={m=m,c=c}; return true end
a.units.target={name="Test Friend",guid="test-friend"}
a.UnitInParty=function(u) return u=="target" end
a.IsInGroup=function() return true end
a.IsInRaid=function() return false end
local function ritual(id, event)
  a.fire("UNIT_SPELLCAST_SENT","player","Test Friend",id,698)
  a.fire(event or "UNIT_SPELLCAST_SUCCEEDED","player",id,698)
end
assert(not S.SecretSummonEnabled(),"secret button defaults off")
ritual("disabled"); assert(#messages==0,"disabled spell is silent")
assert(clickLabel(a,"Zaks Secret Button") and S.SecretSummonEnabled(),"UI enables secret button")
assert(not b.PartyLedger.SecretSummonEnabled(),"toggle is local")
ritual("failed","UNIT_SPELLCAST_FAILED")
ritual("interrupted","UNIT_SPELLCAST_INTERRUPTED")
a.fire("UNIT_SPELLCAST_SUCCEEDED","player","interrupted",698)
a.fire("UNIT_SPELLCAST_SENT","player","Test Friend","other",686)
a.fire("UNIT_SPELLCAST_SUCCEEDED","player","other",686)
a.fire("UNIT_SPELLCAST_SENT","party1","Test Friend","friend",698)
a.fire("UNIT_SPELLCAST_SUCCEEDED","party1","friend",698)
assert(#messages==0,"failed, unrelated, nonlocal and interrupted casts ignored")
local seen={}
for i=1,50 do
  clock=clock+2; ritual("cast-"..i)
  local msg=messages[i]
  assert(msg and msg.c=="PARTY" and msg.m:find("Summoning Test Friend.",1,true)==1,"group announcement")
  assert(not seen[msg.m],"50 unique messages before shuffle")
  assert(#msg.m<255,"message within WoW chat limit")
  seen[msg.m]=true
end
a.fire("UNIT_SPELLCAST_SUCCEEDED","player","cast-50",698)
assert(#messages==50,"duplicate success ignored")
clock=clock+2
a.fire("UNIT_SPELLCAST_SENT","player","Test Friend","change-target",698)
a.units.target={name="Other Friend",guid="different"}
a.fire("UNIT_SPELLCAST_SUCCEEDED","player","change-target",698)
assert(#messages==51 and messages[51].m~=messages[50].m and messages[51].m:find("Summoning Test Friend.",1,true)==1,"reshuffle and original ritual target retained")
a.units.target={name="Test Friend",guid="test-friend"}
a.UnitInParty=function() return false end; a.UnitInRaid=function() return nil end
clock=clock+2; ritual("nonmember")
assert(#messages==51,"no announcement to non-group target")
a.UnitInRaid=function() return 1 end; a.IsInRaid=function() return true end
ritual("raid")
assert(#messages==52 and messages[52].c=="RAID","raid routing")
a.fire("UNIT_SPELLCAST_SENT","player","Test Friend","toggle-midcast",698)
assert(clickLabel(a,"Zaks Secret Button") and not S.SecretSummonEnabled(),"UI disables secret button")
clock=clock+2; a.fire("UNIT_SPELLCAST_SUCCEEDED","player","toggle-midcast",698)
ritual("disabled2")
assert(#messages==52,"toggle off clears pending ritual and silences subsequent casts")
a.units.target=nil; a.UnitInParty=nil; a.UnitInRaid=nil; a.IsInRaid=nil; a.IsInGroup=nil; a.SendChatMessage=nil
assert(clickLabel(a,"Submit bug / suggestion"),"feedback page")
local editor=a.PartyAtlasFeedbackEditBox
assert(editor and editor.mouse and editor:HasFocus() and editor:IsVisible(),"feedback editor opens with keyboard focus")
assert(editor:GetFrameLevel()>editor.parent:GetFrameLevel(),"editor above clickable background")
a.typeText("Test") -- too short; the validation error must retain focus and text.
assert(clickLabel(a,"Submit report"),"feedback submit validation")
assert(editor:GetText()=="Test" and editor:HasFocus(),"invalid report retains draft and focus")
a.typeText(" the feedback editor.\nSecond line.")
local draft=editor:GetText()
a.PartyLedger.OnData(); pump(3)
assert(editor:GetText()==draft and editor:HasFocus(),"background sync preserves draft and focus")
editor:ClearFocus()
a.clickInput(editor.parent)
assert(editor:HasFocus(),"clicking report area restores focus")
editor:ClearFocus(); a.clickInput(editor)
assert(editor:HasFocus(),"clicking the edit box restores focus")
assert(clickLabel(a,"Suggestion"),"switch feedback category")
assert(editor:GetText()==draft,"changing report type preserves draft")
assert(clickLabel(a,"Back to Settings"),"feedback back")
assert(not editor:HasFocus() and not editor:IsVisible(),"leaving form clears focus and hides editor")
assert(clickLabel(a,"Submit bug / suggestion"),"reopen feedback")
assert(editor:HasFocus() and editor:GetText()==draft,"returning to form preserves draft")
local count=#a.PartyLedger.FeedbackList()
assert(clickLabel(a,"Submit report"),"submit typed report")
assert(#a.PartyLedger.FeedbackList()==count+1 and a.PartyLedger.FeedbackList()[1].kind=="Suggestion","typed suggestion saved")
assert(a.PartyLedger.FeedbackList()[1].body=="Test the feedback editor. Second line.","typed multiline contents delivered to feedback store")
assert(editor:GetText()=="" and not editor:HasFocus(),"successful submit clears input")
assert(clickLabel(a,"Back to Settings"),"feedback back")
-- Send a second report using the actual form on the other client.
b.SlashCmdList.PARTYLEDGERWINDOW("")
assert(clickLabel(b,"Settings") and clickLabel(b,"Submit bug / suggestion"),"member opens feedback editor")
b.typeText("Report sent from the member's text entry.")
assert(clickLabel(b,"Submit report"),"member submits UI report")
pump(100)
assert(b.PartyLedger.FeedbackList()[1].status=="Delivered","UI report acknowledged")
assert(a.PartyLedger.FeedbackList()[1].body=="Report sent from the member's text entry.","UI report received by owner")
assert(a.PartyLedger.TooltipText("|TInterface\\MoneyFrame\\UI-GoldIcon:0|t |cffffffffTest|r")=="g Test","safe cached tooltip text")
local PL=a.PartyLedger
local toc=assert(io.open(root.."PartyLedger.toc","r"))
local tocVersion=toc:read("*a"):match("## Version:%s*([%d%.]+)")
toc:close()
assert(PL.VERSION==tocVersion,"runtime and TOC version must match")
local d=a.PartyLedgerDB.members["member example"]
-- Full name lookup deliberately fails for the other party member; GUID matches.
a.units.party1={name="Member",guid=d.guid}
a.units.target={name="Member Example",guid="Different-GUID"}
assert(PL.UnitFor(d)=="party1","GUID lookup and mismatched exact-name rejection")
a.GetNumPartyMembers=function() return 1 end
a.rejectUnits={party1=true}
local native=a.CreateFrame("PlayerModel")
assert(not PL.BindLiveModel(native,d),"CanSetUnit false is respected")
a.rejectUnits=nil; a.failUnits={party1=true}
assert(not PL.BindLiveModel(native,d),"SetUnit returning false is not a successful model")
a.failUnits=nil
assert(PL.BindLiveModel(native,d)=="party1" and native.boundUnit=="party1","verified native unit bound")
a.units.party1.connected=false
assert(not PL.UnitFor(d),"disconnected party slot not treated as a live model")
a.units.party1=nil; a.units.target=nil
local preview=a.CreateFrame("DressUpModel")
local sample={name="Member Example",race="Night Elf",raceFile="",sex=2,equipment={{slot=1,id=123},{slot=16,id=456},{slot=11,id=333}}}
local ok,n=PL.LoadPreview(preview,sample)
assert(ok and n==2 and preview.creatureID==2079 and not preview.displayID,"textured NPC template and visible gear preview; no raw display ID")
assert(preview.dressed[2][2]=="MAINHANDSLOT","weapon hand slot preserved")
assert(not PL.ModelCreature({race="Unknown",sex=2}),"unknown race not falsely represented")
assert(preview.animation==0,"preview always standing")
assert(PL.ModelCreature({race="Gnome",sex=2})==7954 and PL.ModelCreature({race="Gnome",sex=3})==7955,"gnome preview uses correct NPC template")
a.pendingCreature=true
local late=a.CreateFrame("DressUpModel")
local ok,n=PL.LoadPreview(late,sample)
assert(ok and n==nil and not PL.PreviewReady(late),"asynchronous creature waits before gear dressing")
a.pendingCreature=nil
assert(PL.PreparePreview(late,sample)==2 and late.animation==0,"standing preview dressed once loaded")
a.failCreature=true
assert(not PL.LoadPreview(a.CreateFrame("DressUpModel"),sample),"failed creature load rejected")
a.failCreature=nil
a.C_Spell={GetSpellInfo=function(ref) if ref=="Enchant Chest - Stamina" or ref==12345 then return {iconID=777,spellID=12345} end end,GetSpellDescription=function(ref) if ref==12345 then return "Adds stamina." end end}
local recipe={name="Enchant Chest - Stamina",profession="Enchanting",link=""}
local icon,desc,id=PL.RecipeVisual(recipe)
assert(icon==777 and desc=="Adds stamina." and id==12345 and PL.IsEnchantRecipe(recipe),"spell icon/description recovered")
a.C_Spell=nil
assert(PL.RecipeVisual({icon="Interface\\Icons\\Trade_Engraving"})=="Interface\\Icons\\Trade_Engraving","native cached texture is allowed")
assert(PL.RecipeVisual({icon="wrong/path"})==nil,"untrusted icon path rejected")
PL.Notice("temporary"); assert(PL.NoticeText()=="temporary"); pump(8); assert(not PL.NoticeText(),"notice expires")
PL.Notice("navigation"); assert(clickLabel(a,"Finances")); assert(not PL.NoticeText(),"navigation clears notice")
assert(clickLabel(a,"Overview"),"overview model UI smoke test")
a.units.party1={name="Member",guid=d.guid}; a.fire("GROUP_ROSTER_UPDATE"); pump(2)
assert(#a.chat==0 and #b.chat==0,"patch adds no chat messages")
for _,f in ipairs(a.frames) do
  assert(f.animation~=100,"no sleeping animations")
  assert(f.alpha~=.78,"no offline card dimming")
  assert(f.displayID==nil,"no untextured default display requests")
end
-- Simulate a client that reports zero at logout/loading, then a genuine
-- sustained zero. Only the latter is recorded until the user confirms a repair.
local c=newClient("Wallet Tester",777990,{})
c.fire("PLAYER_LOGIN"); c.fire("PLAYER_ENTERING_WORLD",true,false); pump(2)
local cf=c.PartyLedgerFinance
assert(cf and cf.points[#cf.points][2]==777990,"initial authentic wallet")
local count=#cf.points
c.money=0; c.fire("PLAYER_MONEY"); pump(1)
assert(#cf.points==count and not c.PartyLedger.WalletReady(),"transient zero held")
c.fire("PLAYER_LEAVING_WORLD"); c.fire("PLAYER_LOGOUT")
assert(cf.points[#cf.points][2]==777990 and c.PartyLedger.WalletBalance()==777990,"logout zero ignored and snapshot retains last known balance")
assert(c.PartyLedgerSessionStats.spent==0,"logout does not inflate session outflow")
c.fire("PLAYER_ENTERING_WORLD",true,false); pump(2)
assert(cf.points[#cf.points][2]==777990,"startup zero ignored")
c.money=777990; c.fire("PLAYER_MONEY"); pump(1.2)
assert(cf.points[#cf.points][3]==0 and cf.points[#cf.points][4]==0,"startup recovery does not inflate movement")
c.money=0; c.fire("PLAYER_MONEY"); pump(6)
assert(cf.points[#cf.points][2]==0 and cf.points[#cf.points][4]==777990,"a sustained real zero still recorded")
c.money=777990; c.fire("PLAYER_MONEY"); pump(1.2)
assert(cf.points[#cf.points][3]==777990,"real recovery recorded before confirmation")
c.money=777000; c.fire("PLAYER_MONEY"); pump(1.2)
assert(cf.points[#cf.points][4]==778980,"later legitimate spend retained")
local candidate=c.PartyLedger.FinanceRepairCandidate()
assert(candidate and candidate.amount==777990 and candidate.kind=="excursion","exact zero recovery found")
local oldRecord=clone(cf)
assert(b.PartyLedger.StoreFinance("Wallet Tester",oldRecord),"peer receives previous record")
assert(not c.PartyLedger.RepairFinance({kind="excursion",amount=1,from=candidate.from,to=candidate.to}),"mismatched confirmation rejected")
assert(cf.points[#cf.points][3]==777990,"nothing repaired prematurely")
c.SlashCmdList.PARTYLEDGERWINDOW("")
assert(clickLabel(c,"Finances") and clickLabel(c,"Correct false zero"),"correction confirmation visible")
assert(c.PartyLedgerInput:IsVisible(),"correction dialog")
c.PartyLedgerInput.edit:SetText("FIX")
assert(clickLabel(c,"Apply"),"confirmed correction")
assert(cf.points[#cf.points][2]==777000 and cf.points[#cf.points][3]==0 and cf.points[#cf.points][4]==990,"false drop/recovery corrected; real spend retained")
assert(c.PartyLedgerDB.financeRepairBackup["wallet tester"].points[#oldRecord.points][4]==778980,"original preserved")
assert(cf.seq>oldRecord.seq and b.PartyLedger.StoreFinance("Wallet Tester",cf),"corrected history accepted by peer")
assert(b.PartyLedgerDB.financeHistory["wallet tester"].points[#cf.points][4]==990,"peer correction cumulative totals")
assert(not c.PartyLedger.FinanceRepairCandidate(),"no automatic or duplicate repair")
clients["wallet tester"]=nil
-- Rare log: individual local kill-XP, not party presence or killing blow.
local function spawn(client,id,name,rank)
  local guid="Creature-0-1-2-3-456-"..id
  client.units.target={name=name,guid=guid,rank=rank,dead=false}
  client.fire("PLAYER_TARGET_CHANGED")
  return guid
end
local function xp(client,amount,name)
  client.fire("CHAT_MSG_COMBAT_XP_GAIN",name.." dies, you gain "..amount.." experience.")
end
local function log(client)
  local entries={}
  for _,d in pairs(client.PartyLedgerDB.members) do entries[#entries+1]={d=d} end
  return client.PartyLedger.RareLog(entries)
end
local rare=spawn(a,"00000001","Scaldaron","rareelite")
spawn(b,"00000001","Scaldaron","rareelite")
a.fire("PARTY_KILL","Player-SomeoneElse",rare)
b.fire("UNIT_DIED",rare)
xp(a,625,"Scaldaron")
assert(#a.PartyLedger.RareSnapshot().records==1,"XP recipient credited even without killing blow")
assert(#b.PartyLedger.RareSnapshot().records==0,"death without XP yields no credit")
xp(a,625,"Scaldaron"); a.fire("UNIT_DIED",rare)
assert(#a.PartyLedger.RareSnapshot().records==1,"duplicate XP/death does not duplicate credit")
b.fire("CHAT_MSG_COMBAT_XP_GAIN","Scaldaron dies, you gain 420 experience. (+45 group bonus)")
assert(#b.PartyLedger.RareSnapshot().records==1 and b.PartyLedger.RareSnapshot().records[1].xp==420,"independent group XP credited")
local noXP=spawn(a,"00000002","Uncredited rare","rare")
a.fire("UNIT_DIED",noXP); xp(a,0,"Uncredited rare")
a.fire("CHAT_MSG_COMBAT_XP_GAIN","You gain 600 experience.")
assert(#a.PartyLedger.RareSnapshot().records==1,"zero and unnamed quest XP excluded")
local normal=spawn(a,"00000003","Ordinary mob","normal")
a.fire("PARTY_KILL","Player-Owner",normal); xp(a,100,"Ordinary mob")
assert(#a.PartyLedger.RareSnapshot().records==1,"ordinary XP kill excluded")
spawn(a,"00000004","Alive rare","rare"); xp(a,100,"Alive rare")
assert(#a.PartyLedger.RareSnapshot().records==1,"XP alone without verified death excluded")
local other=spawn(a,"00000005","Scaldaron","rareelite")
xp(a,250,"Scaldaron"); a.fire("UNIT_DIED",other)
assert(#a.PartyLedger.RareSnapshot().records==2,"XP before death handled; respawn distinct")
local fallback=spawn(a,"00000006","Another rare","rare")
a.units.target.dead=true; xp(a,199,"Another rare")
assert(#a.PartyLedger.RareSnapshot().records==3,"observed alive-to-dead unit with XP fallback")
a.issecretvalue=function(v) return v=="secret payload" end
a.fire("CHAT_MSG_COMBAT_XP_GAIN","secret payload")
a.fire("PARTY_KILL",nil,"secret payload")
a.fire("NAME_PLATE_UNIT_ADDED","secret payload")
a.issecretvalue=nil
assert(#a.PartyLedger.RareSnapshot().records==3,"secret inputs ignored")
a.units.target=nil; b.units.target=nil
a.PartyLedger.Request(true); b.PartyLedger.Request(true); pump(100)
assert(b.PartyLedgerDB.members["owner example"].rareKills,"rare records synced to peer")
local rows=log(a)
assert(#rows==3,"the same spawn merged, separate rare deaths distinct")
local shared
for _,row in ipairs(rows) do if row.guid==rare then shared=row end end
assert(shared and #shared.players==2 and shared.players[1].xp==420 and shared.players[2].xp==625,"only XP recipients with exact individual amounts")
assert(clickLabel(a,"Rares"),"Rare log page opens"); pump(1)
print("PASS: XP-confirmed rare kills, zero-XP and non-rare exclusion, duplicate suppression, XP-before-death, secret guards, multi-client sync and merged UI.")
print("PASS: v0.8.0 regression suite; GUID identity, false-return rejection, textured-template preview, async readiness and standing models, spell metadata, notification expiry/navigation, model roster event, feedback focus, multiline typing, draft persistence and UI delivery, cached market movers, missing history, market chart hover, continuous ticker arrows, pause/wrap, transient zero protection, confirmed history repair and peer acceptance, sidebar consolidation and persistent bounded window resizing; opt-in secret summon spell events, target retention, 50 unique jokes, and failure/duplicate suppression.")

-- Auction data must come from positive completed seller invoices, not wallet changes.
local function mailbox(client,mail)
  client.mail=mail
  client.GetInboxNumItems=function() return #client.mail,#client.mail end
  client.GetInboxHeaderInfo=function(i)
    local m=client.mail[i]; return nil,nil,"Auction House","Subject",m.money,0,(m.expires-client.GetServerTime())/86400,0
  end
  client.GetInboxInvoiceInfo=function(i)
    local m=client.mail[i]
    return m.kind,m.item,"Private buyer",0,0,0,0,0,0,0,m.quantity
  end
end
local expiration=a.GetServerTime()+29*86400
local paid={kind="seller",item="Dreamfoil",money=223344,quantity=20,expires=expiration}
mailbox(a,{paid,clone(paid),{kind="seller_temp_invoice",item="Pending",money=50000,expires=expiration},
  {kind="buyer",item="Purchase",money=50000,expires=expiration},
  {item="Ordinary mail",money=50000,expires=expiration},
  {kind="seller",item="Expired auction",money=0,expires=expiration}})
a.fire("MAIL_INBOX_UPDATE")
assert(#a.PartyLedger.AuctionSalesSnapshot().records==0,"no mailbox scan while closed")
a.fire("MAIL_SHOW"); a.fire("MAIL_INBOX_UPDATE")
local sales=a.PartyLedger.AuctionSalesSnapshot().records
assert(#sales==2 and sales[1].payout==223344 and sales[1].quantity==20,"identical genuine seller invoices counted separately and exact quantity")
assert(not a.PartyLedger.Encode(a.PartyLedger.AuctionSalesSnapshot()):find("Private buyer",1,true),"no buyer identity retained")
table.remove(a.mail,1); a.fire("MAIL_INBOX_UPDATE"); a.fire("MAIL_CLOSED")
a.PartyLedgerAuctionSales=clone(a.PartyLedgerAuctionSales)
a.fire("MAIL_SHOW"); a.fire("MAIL_INBOX_UPDATE")
assert(#a.PartyLedger.AuctionSalesSnapshot().records==2,"reordered inbox and retained seen cache deduplicate")
table.insert(a.mail,{kind="seller",item="Silk Cloth",money=10101,expires=expiration})
a.fire("MAIL_INBOX_UPDATE"); a.fire("MAIL_CLOSED")
assert(#a.PartyLedger.AuctionSalesSnapshot().records==3,"new invoice logged without inventing an unavailable quantity")
local g=a.PartyLedgerDB.group
a.PartyLedgerDB.group={id="different",roster=g.roster,main=g.main}
assert(#a.PartyLedger.AuctionSalesSnapshot().records==0,"previous group's data isolated")
a.fire("MAIL_SHOW"); a.fire("MAIL_CLOSED")
assert(#a.PartyLedger.AuctionSalesSnapshot().records==0,"old invoices not copied into a new group")
a.PartyLedgerDB.group=g
mailbox(b,{{kind="seller",item="Arcanite Bar",money=300000,quantity=1,expires=expiration}})
b.fire("MAIL_SHOW"); b.fire("MAIL_CLOSED")
a.PartyLedger.Request(true); b.PartyLedger.Request(true); pump(100)
local entries={}
for _,d in pairs(b.PartyLedgerDB.members) do entries[#entries+1]={d=d} end
local sr,st=b.PartyLedger.AuctionSalesLog(entries,0,b.GetServerTime())
assert(#sr==4 and st[1].d.name=="Owner Example" and st[1].payout==456789 and st[2].payout==300000,"peer sales sync and exact per-character totals")
assert(#b.PartyLedger.AuctionSalesLog(entries,b.GetServerTime()+1,b.GetServerTime()+100)==0,"period filter")
assert(clickLabel(a,"Finances"),"finance page with synced AH sales"); pump(1)
-- Version notices must originate from the active, authorized group's heartbeat.
assert(not a.PartyLedger.NewerVersion(),"same version does not warn")
local function spoof(sender,v,revision,group)
  local data=a.PartyLedger.Encode({id=group,version=v,revision=revision,hello=false})
  a.fire("CHAT_MSG_ADDON","PartyAtlas070","P|9876-"..revision.."|1|1|"..data,"WHISPER",sender)
end
spoof("Stranger Example","99.99.99",g.revision,g.id)
spoof("Member Example","99.99.99",g.revision+1,g.id)
assert(not a.PartyLedger.NewerVersion(),"nonmembers and different roster revisions cannot set update warning")
-- Heartbeat wire prefix is the same for all releases; let the simulated
-- peer advertise its own newer version through its normal sync timer.
b.PartyLedger.VERSION="0.10.1"
b.fire("FRIENDLIST_UPDATE"); pump(70)
assert(a.PartyLedger.NewerVersion()=="0.10.1","newer version received via normal authorized heartbeat")
a.PartyLedger.ObservePeerVersion("0.10.10")
a.PartyLedger.ObservePeerVersion("0.10.1")
a.PartyLedger.ObservePeerVersion("nonsense")
assert(a.PartyLedger.NewerVersion()=="0.10.10","semantic comparison and sticky warning")
local savedVersion=a.PartyLedgerDB.releaseVersionSeen[g.id]
assert(savedVersion=="0.10.10","newer version persists in saved variables")
a.PartyLedger.VERSION="0.10.10"
assert(not a.PartyLedger.NewerVersion(),"warning cleared after update")
local reopened=newClient("Patch Tester",10000,{nameIdentityVersion=2,releaseNotesSeen=tocVersion})
reopened.fire("PLAYER_LOGIN")
assert(not reopened.PartyAtlasReleaseNotes,"acknowledged notes not created after relog")
print("PASS: completed AH payouts including same-item duplicate invoices, exact totals, no buyer data, reordering/dedupe, group isolation, date range, multi-client sync and version heartbeat/acknowledgement.")

-- Run the dungeon-specific fixture as part of the existing publish workflow.
dofile("tests/dungeon_test.lua")
