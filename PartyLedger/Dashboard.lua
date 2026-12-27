local PL=PartyLedger
local try=PL.Try
local W,H=1260,780
local colors={
  bg={.065,.061,.052,1}, side={.115,.103,.082,1}, card={.145,.132,.109,1},
  dark={.085,.078,.065,1}, border={.40,.31,.17,1}, gold={.91,.74,.43,1},
  white={.97,.94,.85,1}, muted={.76,.72,.62,1}, dim={.59,.55,.47,1}, green={.46,.78,.64,1}
}
local classColors={Warlock={.68,.56,.89},Mage={.43,.78,.93},Warrior={.78,.61,.45},Priest={.95,.95,.95},Rogue={.98,.88,.45},Hunter={.67,.78,.45},Paladin={.96,.56,.75},Druid={1,.49,.10},Shaman={.19,.55,.94}}
local qualityColors={[0]={.62,.62,.62},[1]={.92,.94,.95},[2]={.35,.88,.39},[3]={.31,.65,1},[4]={.73,.48,.97},[5]={1,.65,.2}}
local function rgba(c) return c[1],c[2],c[3],c[4] or 1 end
local function fill(frame,color)
  if not frame.plbg then frame.plbg=frame:CreateTexture(nil,"BACKGROUND"); frame.plbg:SetAllPoints() end
  if frame.plbg.SetColorTexture then frame.plbg:SetColorTexture(rgba(color))
  else frame.plbg:SetTexture("Interface\\Buttons\\WHITE8X8"); frame.plbg:SetVertexColor(rgba(color)) end
end
local function edge(frame,tint,thickness)
  if not frame.pledges then
    frame.pledges={}
    for i=1,4 do
      local t=frame:CreateTexture(nil,"BORDER")
      t:SetTexture("Interface\\Buttons\\WHITE8X8")
      frame.pledges[i]=t
    end
    local a=frame.pledges
    a[1]:SetPoint("TOPLEFT"); a[1]:SetPoint("TOPRIGHT")
    a[2]:SetPoint("BOTTOMLEFT"); a[2]:SetPoint("BOTTOMRIGHT")
    a[3]:SetPoint("TOPLEFT"); a[3]:SetPoint("BOTTOMLEFT")
    a[4]:SetPoint("TOPRIGHT"); a[4]:SetPoint("BOTTOMRIGHT")
  end
  for i,t in ipairs(frame.pledges) do
    if i<=2 then t:SetHeight(thickness or 1) else t:SetWidth(thickness or 1) end
    t:SetVertexColor(rgba(tint)); t:Show()
  end
end
local function nativeFrame(frame,dialog)
  local border=CreateFrame("Frame",nil,frame)
  border:SetAllPoints(); border:SetFrameLevel(frame:GetFrameLevel()+5)
  if not border.SetBackdrop and Mixin and BackdropTemplateMixin then Mixin(border,BackdropTemplateMixin) end
  if border.SetBackdrop then
    border:SetBackdrop({edgeFile=dialog and "Interface\\DialogFrame\\UI-DialogBox-Border" or "Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=dialog and 24 or 12})
    border:SetBackdropBorderColor(.85,.73,.52,1)
  end
  border:EnableMouse(false)
  return border
end
local function texturePanel(frame,asset,r,g,b,a)
  local t=frame:CreateTexture(nil,"BACKGROUND",nil,1)
  t:SetAllPoints(); t:SetTexture(asset); t:SetVertexColor(r,g,b,a or 1)
  return t
end
local function font(parent,size,color,justify)
  local f=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
  local path=STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
  f:SetFont(path,size or 12,"")
  f:SetTextColor(rgba(color or colors.white))
  f:SetJustifyH(justify or "LEFT"); f:SetJustifyV("MIDDLE")
  return f
end
local function position(f,parent,x,y,w,h)
  f:ClearAllPoints(); f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y); f:SetSize(w,h)
end
-- A movable, unscaled host owns the dashboard. Width and height are real
-- layout dimensions; the fonts, icons, models and UI scale never change.
local host=CreateFrame("Frame","PartyAtlasWindowHost",UIParent)
host:SetSize(W,H); host:SetPoint("CENTER"); host:SetMovable(true)
host:SetClampedToScreen(true); host:SetFrameStrata("MEDIUM"); host:EnableMouse(false)
local root=CreateFrame("Frame","PartyLedgerDashboard",host)
-- The dashboard is a normal non-modal window. Let the client manage
-- click/show order with bags and other panels, not a permanent DIALOG layer.
-- The unscaled host is only an anchor; don't intercept input outside root.
root:SetSize(W,H); root:SetPoint("TOPLEFT",host,"TOPLEFT"); root:SetFrameStrata("MEDIUM")
if root.SetToplevel then root:SetToplevel(true) end
root:SetScale(1); root:SetMovable(true); root:EnableMouse(true)
root:RegisterForDrag("LeftButton")
root:SetScript("OnDragStart",function() host:StartMoving() end)
root:SetScript("OnDragStop",function() host:StopMovingOrSizing() end)
local resizeDrag,layoutChrome,render
local CW=W-202
local dirty=true
local function sizeBounds()
  local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
  if not sw or not sh or sw<=0 or sh<=0 then sw,sh=1292,812 end
  local maxW,maxH=math.max(320,sw-24),math.max(280,sh-24)
  return math.min(850,maxW),math.min(440,maxH),maxW,maxH,sw,sh
end
local function defaultWindowSize()
  local minW,minH,maxW,maxH=sizeBounds()
  return math.max(minW,math.min(maxW,1260)),math.max(minH,math.min(maxH,780))
end
local function currentWindowOrigin()
  local l,t=host:GetLeft(),host:GetTop()
  local pl,pt=UIParent:GetLeft(),UIParent:GetTop()
  if l and t and pl and pt then return l-pl,t-pt end
end
local function setWindowSize(w,h,left,top)
  local minW,minH,maxW,maxH,sw,sh=sizeBounds()
  w,h=tonumber(w),tonumber(h)
  local dw,dh=defaultWindowSize()
  if not w or w~=w then w=dw end
  if not h or h~=h then h=dh end
  w=math.floor(math.max(minW,math.min(maxW,w))+.5)
  h=math.floor(math.max(minH,math.min(maxH,h))+.5)
  local changed=w~=W or h~=H
  W,H=w,h
  -- Keep the opposite side of the window fixed when dragging an edge.
  if left and top then
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT",UIParent,"TOPLEFT",math.max(0,math.min(sw-W,left)),math.min(0,math.max(H-sh,top)))
  end
  if changed or root:GetWidth()~=W or root:GetHeight()~=H then
    host:SetSize(W,H); root:SetSize(W,H)
  end
  if layoutChrome and changed then layoutChrome(); dirty=true end
  return changed
end
local function setSavedWindowSize()
  local db=PL.Init()
  local w,h=db.dashboardWidth,db.dashboardHeight
  -- Convert the old scale preference to a real viewport size once.
  local oldScale=tonumber(db.dashboardScale)
  if not w and oldScale then w=1260*oldScale; h=780*oldScale end
  setWindowSize(w,h)
  if oldScale then db.dashboardWidth=W; db.dashboardHeight=H; db.dashboardScale=nil end
end
local function finishResize()
  if not resizeDrag then return end
  resizeDrag=nil
  local db=PL.Init(); db.dashboardWidth=W; db.dashboardHeight=H; db.dashboardScale=nil
  if render and root:IsShown() and dirty then render() end
end
fill(root,colors.bg); root:Hide()
texturePanel(root,"Interface\\DialogFrame\\UI-DialogBox-Background",.52,.43,.33,.8)
nativeFrame(root,true)
if UISpecialFrames then table.insert(UISpecialFrames,"PartyLedgerDashboard") end
local function staticBox(parent,x,y,w,h,c)
  local f=CreateFrame("Frame",nil,parent); position(f,parent,x,y,w,h); fill(f,c); return f
end
local side=staticBox(root,2,2,168,H-4,colors.side); edge(side,colors.border); texturePanel(side,"Interface\\DialogFrame\\UI-DialogBox-Background",.65,.48,.32,.8); nativeFrame(side,false)
local header=staticBox(root,170,2,W-172,60,colors.side); edge(header,colors.border); texturePanel(header,"Interface\\DialogFrame\\UI-DialogBox-Background",.7,.48,.29,.85); nativeFrame(header,false)
local emblem=side:CreateTexture(nil,"ARTWORK"); emblem:SetTexture("Interface\\AddOns\\PartyLedger\\Media\\Compass"); position(emblem,side,12,12,30,30)
local emblemRing=side:CreateTexture(nil,"OVERLAY"); emblemRing:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); position(emblemRing,side,8,8,40,40)
local title=font(side,15,colors.gold); position(title,side,49,12,112,26); title:SetText("PARTYATLAS")
local sub=font(side,10,colors.muted); position(sub,side,49,36,112,16); sub:SetText("WOW FOREVER")
local heading=font(header,23,colors.white); position(heading,header,18,7,480,30)
local info=font(header,11,colors.muted); position(info,header,18,36,575,17)
local footer=font(side,10,colors.muted); position(footer,side,14,H-48,145,36); footer:SetText("Private adventuring group")
local function button(parent,x,y,w,h,label,callback,bg)
  local b=CreateFrame("Button",nil,parent); position(b,parent,x,y,w,h); fill(b,bg or colors.card); edge(b,colors.border)
  local normal=b:CreateTexture(nil,"ARTWORK"); normal:SetAllPoints(); normal:SetTexture("Interface\\Buttons\\UI-Panel-Button-Up"); normal:SetTexCoord(0,.625,0,.6875); normal:SetVertexColor(.55,.43,.30,.75)
  b.plskin=normal
  local t=font(b,12,colors.gold,"CENTER"); t:SetAllPoints(); t:SetText(label)
  local hi=b:CreateTexture(nil,"HIGHLIGHT"); hi:SetAllPoints()
  if hi.SetColorTexture then hi:SetColorTexture(1,1,1,.10) else hi:SetTexture("Interface\\Buttons\\WHITE8X8"); hi:SetVertexColor(1,1,1,.10) end
  b:SetScript("OnClick",callback); b.pltext=t; return b
end
local close=CreateFrame("Button",nil,header,"UIPanelCloseButton"); position(close,header,W-170-38,9,34,34); close:SetScript("OnClick",function() root:Hide() end)
local scroll=CreateFrame("ScrollFrame",nil,root)
position(scroll,root,184,76,W-202,H-93)
local canvas=CreateFrame("Frame",nil,scroll)
canvas:SetSize(CW,1); scroll:SetScrollChild(canvas)
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel",function(self,delta)
  self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*65)))
end)
local slider=CreateFrame("Slider",nil,root,"UIPanelScrollBarTemplate")
position(slider,root,W-18,76,14,H-102); slider:SetMinMaxValues(0,0); slider:SetValueStep(1); slider:SetValue(0)
slider:SetScript("OnValueChanged",function(_,v) scroll:SetVerticalScroll(v) end)
scroll:SetScript("OnVerticalScroll",function(_,v) if math.abs(slider:GetValue()-v)>1 then slider:SetValue(v) end end)
-- All eight edge/corner handles move actual window boundaries. The
-- grip texture marks the familiar lower-right handle; other borders are
-- highlighted only when hovered. The page reflows at a bounded cadence.
local resizeHandles={}
local function resizeBegin(self,button)
  if button=="RightButton" then
    finishResize()
    local db=PL.Init(); db.dashboardScale=nil; db.dashboardWidth=nil; db.dashboardHeight=nil
    local w,h=defaultWindowSize(); local l,t=currentWindowOrigin()
    setWindowSize(w,h,l,t)
    if render and root:IsShown() and dirty then render() end
    return
  end
  if button~="LeftButton" then return end
  local x,y=GetCursorPosition()
  local uiScale=UIParent:GetEffectiveScale() or 1
  local l,t=currentWindowOrigin()
  if not x or not y or uiScale<=0 or l==nil or t==nil then return end
  resizeDrag={x=x,y=y,w=W,h=H,left=l,top=t,uiScale=uiScale,hx=self.hx,hy=self.hy,elapsed=0}
  if GameTooltip then GameTooltip:Hide() end
end
local function resizeUpdate(_,dt)
  if not resizeDrag then return end
  local d=resizeDrag
  d.elapsed=d.elapsed+(dt or 0)
  if d.elapsed<.12 then return end
  d.elapsed=0
  local x,y=GetCursorPosition(); if not x or not y then return end
  local minW,minH,maxW,maxH,sw,sh=sizeBounds()
  local dx,dy=(x-d.x)/d.uiScale,(y-d.y)/d.uiScale
  local w=d.hx==0 and d.w or d.w+d.hx*dx
  local h=d.hy==0 and d.h or d.h+d.hy*dy
  if d.hx<0 then maxW=math.min(maxW,d.left+d.w) elseif d.hx>0 then maxW=math.min(maxW,sw-d.left) end
  if d.hy>0 then maxH=math.min(maxH,d.h-d.top) elseif d.hy<0 then maxH=math.min(maxH,sh+d.top) end
  w=math.max(minW,math.min(maxW,w)); h=math.max(minH,math.min(maxH,h))
  w=math.floor(w+.5); h=math.floor(h+.5)
  if setWindowSize(w,h,d.hx<0 and d.left+d.w-w or d.left,d.hy>0 and d.top-d.h+h or d.top) and root:IsShown() and render then render() end
end
local function newHandle(name,hx,hy)
  local b=CreateFrame("Button",name,root); b.hx=hx; b.hy=hy
  b:SetFrameLevel(root:GetFrameLevel()+16); b:EnableMouse(true)
  b:RegisterForClicks("LeftButtonUp","RightButtonUp")
  local hi=b:CreateTexture(nil,"HIGHLIGHT"); hi:SetAllPoints()
  if hi.SetColorTexture then hi:SetColorTexture(.91,.74,.43,.20) else hi:SetTexture("Interface\\Buttons\\WHITE8X8"); hi:SetVertexColor(.91,.74,.43,.20) end
  b:SetScript("OnMouseDown",resizeBegin)
  b:SetScript("OnMouseUp",function(_,button)
    if button=="LeftButton" and resizeDrag then resizeDrag.elapsed=.12; resizeUpdate(nil,0); finishResize() end
  end)
  b:SetScript("OnEnter",function(self)
    if not GameTooltip or resizeDrag then return end
    GameTooltip:SetOwner(self,"ANCHOR_CURSOR"); GameTooltip:ClearLines()
    GameTooltip:AddLine("Resize PartyAtlas",.91,.74,.43)
    GameTooltip:AddLine("Drag any edge or corner • Right-click to reset",.76,.72,.62)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
  resizeHandles[#resizeHandles+1]=b
  return b
end
newHandle("PartyAtlasResizeLeft",-1,0); newHandle("PartyAtlasResizeRight",1,0)
newHandle("PartyAtlasResizeTop",0,1); newHandle("PartyAtlasResizeBottom",0,-1)
newHandle("PartyAtlasResizeTopLeft",-1,1); newHandle("PartyAtlasResizeTopRight",1,1)
newHandle("PartyAtlasResizeBottomLeft",-1,-1)
local resizeGrip=newHandle("PartyAtlasResizeGrip",1,-1)
local gripTexture=resizeGrip:CreateTexture(nil,"ARTWORK"); gripTexture:SetAllPoints()
gripTexture:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
local sizePulse=CreateFrame("Frame",nil,root)
sizePulse:SetScript("OnUpdate",function(self,dt)
  if resizeDrag and IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
    resizeDrag.elapsed=.12; resizeUpdate(nil,0); finishResize()
  else resizeUpdate(self,dt) end
end)
-- Emergency horizontal scroll on screens too narrow for readable content;
-- ordinary resizing reflows the layout above this minimum instead.
local horizontal=CreateFrame("Slider",nil,root)
horizontal:SetOrientation("HORIZONTAL"); horizontal:SetValueStep(1)
horizontal:SetMinMaxValues(0,0); horizontal:SetValue(0)
horizontal:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
fill(horizontal,colors.dark); edge(horizontal,colors.border)
horizontal:SetScript("OnValueChanged",function(_,v) scroll:SetHorizontalScroll(v) end)
horizontal:Hide()
local view="Overview"
local selection=nil
local filter=""
local expanded={}
local professionAlts=false
-- Keep the edit box outside the render pool: never hide/reparent it while typing.
local search=CreateFrame("EditBox",nil,canvas,"InputBoxTemplate")
position(search,canvas,8,4,340,28)
search:SetAutoFocus(false)
search:SetFontObject("ChatFontNormal")
search:SetMaxLetters(128)
search:SetScript("OnTextChanged",function(self,user)
  if user then filter=self:GetText() or ""; PL.questSelected=nil; PL.searchDirty=true end
end)
search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
search:Hide()
local feedbackInput,feedbackEdit
local function switch(v,k)
  local same=view==v and selection==k
  if view~=v or selection~=k then
    PL.ClearNotice(); filter=""; PL.questSelected=nil; search:ClearFocus(); search:SetText("")
  end
  view=v; selection=k
  if not same then scroll:SetVerticalScroll(0) end
  dirty=true; if render then render() end
  if v=="Feedback" and not same and feedbackEdit and feedbackEdit:IsVisible() then feedbackEdit:SetFocus() end
end
local nav={}
local navIcons={"INV_Misc_Map_01","Trade_Alchemy","INV_Misc_Book_09","INV_Misc_Coin_01","Ability_Hunter_MarkedForDeath","INV_Sword_04","INV_Misc_Gear_01"}
for i,v in ipairs({"Overview","Professions","Quest log","Finances","Rares","Dungeons","Settings"}) do
  local name=v
  nav[v]=button(side,10,78+(i-1)*31,150,29,name,function() switch(name) end,colors.dark)
  local b=nav[v]; local ico=b:CreateTexture(nil,"OVERLAY"); ico:SetTexture("Interface\\Icons\\"..navIcons[i]); position(ico,b,9,5,19,19)
  b.pltext:ClearAllPoints(); position(b.pltext,b,34,0,110,29); b.pltext:SetJustifyH("LEFT")
end
local rosterTitle=font(side,11,colors.muted); position(rosterTitle,side,14,303,142,22); rosterTitle:SetText("PARTY MEMBERS")
local rosterScroll=CreateFrame("ScrollFrame","PartyAtlasRosterScroll",side)
position(rosterScroll,side,10,328,143,300)
local rosterCanvas=CreateFrame("Frame",nil,rosterScroll)
rosterCanvas:SetSize(143,1); rosterScroll:SetScrollChild(rosterCanvas)
local rosterSlider=CreateFrame("Slider",nil,side,"UIPanelScrollBarTemplate")
position(rosterSlider,side,153,328,12,300); rosterSlider:SetMinMaxValues(0,0); rosterSlider:SetValue(0)
rosterSlider:SetValueStep(1); rosterSlider:Hide()
rosterSlider:SetScript("OnValueChanged",function(_,v) rosterScroll:SetVerticalScroll(v) end)
rosterScroll:SetScript("OnVerticalScroll",function(_,v) if math.abs(rosterSlider:GetValue()-v)>1 then rosterSlider:SetValue(v) end end)
rosterScroll:EnableMouseWheel(true)
rosterScroll:SetScript("OnMouseWheel",function(self,delta)
  self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*35)))
end)
local sidebarMembers={}
for i=1,10 do
  local b=button(rosterCanvas,0,(i-1)*34,143,30,"",function() end,colors.side); b:Hide()
  sidebarMembers[i]=b
end
local modal
local function prompt(titleText,explain,default,action,multiline)
  if not modal then
    modal=CreateFrame("Frame","PartyLedgerInput",root)
    modal:SetSize(620,210); modal:SetPoint("CENTER",root,"CENTER"); modal:SetFrameStrata("FULLSCREEN_DIALOG")
    modal:EnableMouse(true); fill(modal,colors.side)
    modal.title=font(modal,18,colors.gold); position(modal.title,modal,18,8,580,30)
    modal.help=font(modal,12,colors.muted); position(modal.help,modal,18,42,580,42)
    modal.edit=CreateFrame("EditBox",nil,modal,"InputBoxTemplate"); position(modal.edit,modal,22,90,574,32)
    modal.edit:SetFontObject("ChatFontNormal"); modal.edit:SetAutoFocus(false); modal.edit:SetMaxLetters(0)
    modal.error=font(modal,12,colors.green); position(modal.error,modal,18,125,580,24)
    modal.ok=button(modal,360,163,116,30,"Apply",function()
      local ok,msg=modal.action(modal.edit:GetText())
      modal.error:SetText(msg or "")
      if ok then if msg then PL.Notice(msg) end; modal.edit:ClearFocus(); modal:Hide(); dirty=true end
    end,colors.card)
    button(modal,484,163,116,30,"Cancel",function() modal.edit:ClearFocus(); modal:Hide() end,colors.dark)
    modal.edit:SetScript("OnEscapePressed",function(self) self:ClearFocus(); modal:Hide() end)
  end
  modal.action=action; modal.title:SetText(titleText); modal.help:SetText(explain); modal.ok.pltext:SetText("Apply")
  modal.error:SetText(""); modal.edit:SetText(default or ""); modal:Show(); modal.edit:SetFocus(); modal.edit:HighlightText()
end
local function add()
  if not PL.Init().group then
    switch("Settings"); return
  end
  local target=try(UnitIsPlayer,"target") and PL.UnitFullName("target") or ""
  if PL.SameName(target,PL.UnitFullName("player")) then target="" end
  prompt("Invite member","Enter the full character name, including surname. The recipient will get a pop-up.",target or "",PL.AddPeer)
  modal.ok.pltext:SetText("Send invite")
end
local sync=button(header,690,15,107,32,"Refresh / sync",function() if PL.ScanRecipes then PL.ScanRecipes() end; PL.RefreshSelf(); PL.Request(true); dirty=true end,colors.dark)
local addb=button(header,807,15,110,32,"Invite member",add,colors.gold); addb.pltext:SetTextColor(1,.85,.48); addb.plskin:SetVertexColor(1,.72,.32,1)
local settings=button(header,924,15,108,32,"Settings",function() switch("Settings") end,colors.dark)
local partyButton=button(side,10,H-90,150,32,"Group settings",function() switch("Settings") end,colors.card)
-- Recycle render objects instead of creating a new set of frames every update.
local pools={box={},text={},item={},model={},action={}}
local modelCards={}
local financeGraph=CreateFrame("Frame","PartyAtlasGoldChart",canvas)
financeGraph:Hide()
local financeTicker=CreateFrame("Frame","PartyAtlasMarketTicker",canvas)
financeTicker:Hide()
feedbackInput=CreateFrame("Frame",nil,canvas)
position(feedbackInput,canvas,8,174,CW-16,156)
fill(feedbackInput,colors.dark); edge(feedbackInput,colors.border)
-- The form is created outside the pooled rows. In particular, make the
-- untemplated multiline EditBox interactive explicitly on Forever clients.
feedbackInput:SetFrameLevel(canvas:GetFrameLevel()+10)
feedbackInput:EnableMouse(true)
feedbackEdit=CreateFrame("EditBox","PartyAtlasFeedbackEditBox",feedbackInput)
position(feedbackEdit,feedbackInput,6,5,CW-28,146)
feedbackEdit:SetFrameLevel(feedbackInput:GetFrameLevel()+1)
feedbackEdit:EnableMouse(true)
if feedbackEdit.SetEnabled then try(feedbackEdit.SetEnabled,feedbackEdit,true)
elseif feedbackEdit.Enable then try(feedbackEdit.Enable,feedbackEdit) end
feedbackEdit:SetFontObject("ChatFontNormal")
feedbackEdit:SetTextColor(rgba(colors.white))
feedbackEdit:SetMultiLine(true)
if feedbackEdit.SetJustifyH then try(feedbackEdit.SetJustifyH,feedbackEdit,"LEFT") end
if feedbackEdit.SetJustifyV then try(feedbackEdit.SetJustifyV,feedbackEdit,"TOP") end
feedbackEdit:SetTextInsets(5,5,5,5)
feedbackEdit:SetAutoFocus(false)
feedbackEdit:SetMaxLetters(850)
if feedbackEdit.SetMaxBytes then try(feedbackEdit.SetMaxBytes,feedbackEdit,850) end
local function focusReport(_,button)
  if not button or button=="LeftButton" then
    if not feedbackEdit:HasFocus() then feedbackEdit:SetFocus() end
  end
end
feedbackInput:SetScript("OnMouseDown",focusReport)
feedbackEdit:SetScript("OnMouseDown",focusReport)
feedbackEdit:SetScript("OnEditFocusGained",function() edge(feedbackInput,colors.gold) end)
feedbackEdit:SetScript("OnEditFocusLost",function() edge(feedbackInput,colors.border) end)
feedbackEdit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
feedbackInput:SetScript("OnHide",function() if feedbackEdit:HasFocus() then feedbackEdit:ClearFocus() end end)
root:SetScript("OnHide",function() finishResize(); if feedbackEdit:HasFocus() then feedbackEdit:ClearFocus() end end)
feedbackInput:Hide()
layoutChrome=function()
  local viewport=math.max(120,W-202)
  local oldCW=CW; CW=math.max(648,viewport)
  local hscroll=CW>viewport
  local compact=W<850
  local barH=compact and 91 or 60
  local scrollY=barH+16
  local sh=math.max(70,H-scrollY-17-(hscroll and 17 or 0))
  position(side,root,2,2,168,H-4)
  position(header,root,170,2,W-172,barH)
  position(footer,side,14,H-48,145,36)
  position(partyButton,side,10,H-90,150,32)
  local rosterH=math.max(20,H-427)
  position(rosterScroll,side,10,328,143,rosterH); position(rosterSlider,side,153,328,12,rosterH)
  local hw=W-172
  position(close,header,hw-36,9,34,34)
  if compact then
    position(heading,header,18,4,math.max(40,hw-60),27)
    position(info,header,18,30,math.max(40,hw-60),16)
    local bw=math.min(110,(hw-40)/3)
    position(sync,header,9,51,bw-3,30); position(addb,header,9+bw,51,bw-3,30); position(settings,header,9+2*bw,51,bw-3,30)
  else
    position(heading,header,18,7,math.max(60,hw-400),30)
    position(info,header,18,36,math.max(60,hw-400),17)
    position(sync,header,hw-396,15,107,32); position(addb,header,hw-279,15,110,32); position(settings,header,hw-162,15,108,32)
  end
  position(scroll,root,184,scrollY,viewport,sh)
  position(slider,root,W-18,scrollY,14,math.max(24,sh-9))
  canvas:SetWidth(CW)
  if hscroll then
    position(horizontal,root,184,H-33,viewport,12)
    horizontal:SetMinMaxValues(0,CW-viewport); horizontal:Show()
    local v=math.min(horizontal:GetValue(),CW-viewport)
    horizontal:SetValue(v); scroll:SetHorizontalScroll(v)
  else horizontal:SetValue(0); scroll:SetHorizontalScroll(0); horizontal:Hide() end
  if oldCW~=CW then feedbackInput:SetWidth(CW-16); feedbackEdit:SetWidth(CW-28) end
  -- Thin edges and larger corners, each covering only the outer border.
  local c=18; local e=6
  for _,b in ipairs(resizeHandles) do
    local x,y,w,h
    if b.hx~=0 and b.hy~=0 then
      local n=b==resizeGrip and 23 or c
      x=b.hx<0 and 0 or W-n; y=b.hy>0 and 0 or H-n; w=n; h=n
    elseif b.hx~=0 then x=b.hx<0 and 0 or W-e; y=c; w=e; h=H-2*c
    else x=c; y=b.hy>0 and 0 or H-e; w=W-2*c; h=e end
    position(b,root,x,y,w,h)
  end
end
layoutChrome()
local feedbackCopy
local used={}
local function acquire(kind,parent)
  used[kind]=(used[kind] or 0)+1
  local a=pools[kind]; local f=a[used[kind]]
  if not f then
    if kind=="model" then
      local ok,m=pcall(CreateFrame,"PlayerModel",nil,parent)
      if ok then f=m else f=CreateFrame("Frame",nil,parent) end
    elseif kind=="item" or kind=="action" then
      f=CreateFrame("Button",nil,parent)
      f.label=font(f,11,colors.white)
      if kind=="item" then
        f.icon=f:CreateTexture(nil,"ARTWORK"); f.icon:SetSize(22,22); f.icon:SetPoint("LEFT",4,0)
      end
    else
      f=CreateFrame("Frame",nil,parent)
      if kind=="text" then f.label=font(f,12,colors.white); f.label:SetAllPoints() end
    end
    a[used[kind]]=f
  end
  f:SetParent(parent); f:SetAlpha(1); if f.pledges then for _,t in ipairs(f.pledges) do t:Hide() end end; if f.recipeCost then f.recipeCost:Hide() end; if f.plnative then f.plnative:Hide() end; if f.pltexture then f.pltexture:Hide() end; if f.plslot then f.plslot:Hide() end; f:Show(); return f
end
local function wipe()
  for _,m in pairs(modelCards) do m.host:Hide() end
  if view~="Finances" then financeGraph:Hide(); financeTicker:Hide() end
  if view~="Feedback" then
    if feedbackEdit:HasFocus() then feedbackEdit:ClearFocus() end
    if feedbackInput:IsShown() then feedbackInput:Hide() end
  end
  for _,a in pairs(pools) do for _,f in ipairs(a) do f:Hide() end end
  used={}
end
local function rect(parent,x,y,w,h,c)
  local f=acquire("box",parent); position(f,parent,x,y,w,h); fill(f,c); return f
end
local function decorate(f,asset,r,g,b,a,framed)
  if not f.pltexture then f.pltexture=texturePanel(f,asset,r,g,b,a) end
  f.pltexture:SetTexture(asset); f.pltexture:SetVertexColor(r,g,b,a); f.pltexture:Show()
  if framed then if not f.plnative then f.plnative=nativeFrame(f,false) end; f.plnative:Show() end
end
local function label(parent,x,y,w,h,s,size,c,align)
  local f=acquire("text",parent); position(f,parent,x,y,w,h)
  local t=f.label; t:ClearAllPoints(); t:SetAllPoints(); t:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size or 12,"")
  t:SetTextColor(rgba(c or colors.white)); t:SetJustifyH(align or "LEFT")
  if t.SetWordWrap then t:SetWordWrap(false) end
  t:SetText(s or ""); return t,f
end
local function action(parent,x,y,w,h,s,fn)
  local f=acquire("action",parent); position(f,parent,x,y,w,h); fill(f,colors.dark)
  f.label:ClearAllPoints(); f.label:SetAllPoints(); f.label:SetJustifyH("CENTER"); f.label:SetTextColor(rgba(colors.white)); f.label:SetText(s)
  f:SetScript("OnClick",fn); return f
end
local function array(v) return type(v)=="table" and v or {} end
local function text(v,max) return PL.Text(v,max) end
local function ccolor(d) return classColors[d.role] or colors.gold end
local slotsL={{1,"Head"},{2,"Neck"},{3,"Shoulders"},{15,"Back"},{5,"Chest"},{4,"Shirt"},{19,"Tabard"},{9,"Wrists"}}
local slotsR={{10,"Hands"},{6,"Waist"},{7,"Legs"},{8,"Feet"},{11,"Ring 1"},{12,"Ring 2"},{13,"Trinket 1"},{14,"Trinket 2"}}
local slotsB={{16,"Main hand"},{17,"Off hand"},{18,"Ranged"}}
local function itemColor(item) return item and qualityColors[tonumber(item.quality)] or colors.muted end
local function linkToken(item)
  local l=type(item.link)=="string" and item.link:match("|H(item:[%d:%-]+)|h")
  return l or (tonumber(item.id) and ("item:"..math.floor(tonumber(item.id))))
end
local function coins(v,size)
  local n=tonumber(v); if not n then return "—" end
  local sign=n<0 and "-" or ""; n=math.floor(math.abs(n)+.5)
  local g,si,c=math.floor(n/10000),math.floor(n/100)%100,n%100
  local h=tonumber(size) or 12
  local function icon(k) return "|TInterface\\MoneyFrame\\UI-"..k.."Icon:"..h..":"..h.."|t" end
  local parts={}
  if g>0 then parts[#parts+1]=g..icon("Gold") end
  if si>0 then parts[#parts+1]=si..icon("Silver") end
  if c>0 or #parts==0 then parts[#parts+1]=c..icon("Copper") end
  return sign..table.concat(parts," ")
end
local function money(v,size)
  local n=tonumber(v); return n and coins(n*10000,size) or "—"
end
PL.FormatCoins=coins
local function tooltip(owner,item,slot)
  if not GameTooltip then return end
  GameTooltip:SetOwner(owner,"ANCHOR_RIGHT"); GameTooltip:ClearLines()
  if not item then GameTooltip:AddLine(slot or "Empty",1,1,1); GameTooltip:Show(); return end
  -- Native item hyperlinks correctly format item stats, currencies and hooks
  -- from pricing/disenchant addons. Captured text is a sanitized fallback.
  local token=linkToken(item)
  local native=false
  if token and GameTooltip.SetHyperlink then
    local ok=pcall(GameTooltip.SetHyperlink,GameTooltip,token)
    native=ok and GameTooltip:NumLines()>0
  end
  if not native then
    GameTooltip:ClearLines()
    if type(item.tooltip)=="table" then
      local function col(row)
        if type(row)~="table" then return "",1,1,1 end
        local a,b,c
        if type(row.color)=="string" then a,b,c=row.color:match("^#(%x%x)(%x%x)(%x%x)$") end
        return PL.TooltipText(row.text),tonumber(a or "ff",16)/255,tonumber(b or "ff",16)/255,tonumber(c or "ff",16)/255
      end
      for i,row in ipairs(item.tooltip) do
        if i>60 then break end
        if type(row)=="table" then
          local l,r,g,b=col(row.left); local rr,a2,b2,c2=col(row.right)
          if rr~="" and l~="" and #l+#rr<110 and GameTooltip.AddDoubleLine then GameTooltip:AddDoubleLine(l,rr,r,g,b,a2,b2,c2)
          else
            if l~="" then GameTooltip:AddLine(l,r,g,b,true) end
            if rr~="" then GameTooltip:AddLine(rr,a2,b2,c2,true) end
          end
        end
      end
    end
    if GameTooltip:NumLines()==0 then GameTooltip:AddLine(text(item.name),rgba(itemColor(item))) end
  end
  if tonumber(item.auctionPrice) and (not native or not Auctionator) then GameTooltip:AddLine("PartyAtlas estimate: "..coins(item.auctionPrice).." / item",.87,.68,.36) end
  if slot and slot~="Loot" then GameTooltip:AddLine(slot,.59,.67,.70) end
  GameTooltip:Show()
end
local function iconFor(item)
  if not item then return "Interface\\Icons\\INV_Misc_QuestionMark" end
  local id=tonumber(item.id)
  return try(GetItemIcon,id) or (C_Item and try(C_Item.GetItemIconByID,id)) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function itemRow(parent,x,y,w,h,slot,item,showName)
  local f=acquire("item",parent); position(f,parent,x,y,w,h); fill(f,colors.dark)
  local emptySlots={Head="Head",Neck="Neck",Shoulders="Shoulder",Back="Chest",Chest="Chest",Shirt="Shirt",Tabard="Tabard",Wrists="Wrists",Hands="Hands",Waist="Waist",Legs="Legs",Feet="Feet",["Ring 1"]="Finger",["Ring 2"]="Finger",["Trinket 1"]="Trinket",["Trinket 2"]="Trinket",["Main hand"]="MainHand",["Off hand"]="SecondaryHand",Ranged="Ranged"}
  f.icon:SetTexture(not item and emptySlots[slot] and ("Interface\\PaperDoll\\UI-PaperDoll-Slot-"..emptySlots[slot]) or iconFor(item)); f.icon:SetSize(22,22); f.icon:SetAlpha(item and 1 or .65)
  if not f.plslot then f.plslot=f:CreateTexture(nil,"OVERLAY"); f.plslot:SetTexture("Interface\\Buttons\\UI-Quickslot2"); f.plslot:SetPoint("CENTER",f.icon,"CENTER"); f.plslot:SetSize(29,29) end
  f.plslot:SetVertexColor(rgba(item and itemColor(item) or colors.border)); f.plslot:Show()
  f.label:ClearAllPoints(); f.label:SetPoint("TOPLEFT",f,"TOPLEFT",30,-2); f.label:SetSize(w-32,h-4)
  f.label:SetJustifyH("LEFT"); f.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",10,"")
  if f.label.SetWordWrap then f.label:SetWordWrap(false) end
  f.label:SetTextColor(rgba(itemColor(item)))
  local n=item and text(PL.ResolveItemName and PL.ResolveItemName(item) or item.name,80) or "—"
  f.label:SetText(showName and (slot.."\n"..n) or n)
  f:SetScript("OnEnter",function(self) tooltip(self,item,slot) end)
  f:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
  f:SetScript("OnClick",function(self) tooltip(self,item,slot) end)
end
local function duration(v)
  local n=tonumber(v); if not n then return "—" end
  n=math.max(0,n); return string.format("%dd %dh %dm",math.floor(n/86400),math.floor(n/3600)%24,math.floor(n/60)%60)
end
local function progress(parent,x,y,w,h,tint,v)
  local track=rect(parent,x,y,w,h,colors.dark); edge(track,colors.border)
  if v>0 then local bar=rect(parent,x,y,math.max(1,w*math.min(v,1)),h,tint); decorate(bar,"Interface\\TargetingFrame\\UI-StatusBar",tint[1],tint[2],tint[3],1,false) end
end
local function members(alts)
  local out,seen={},{}
  local db=PL.Init()
  for k,d in pairs(db.members) do
    if type(d)=="table" and d.name and PL.Visible(d.name,alts) and not seen[PL.NameKey(d.name)] then out[#out+1]={key=k,d=d}; seen[PL.NameKey(d.name)]=true end
  end
  for _,r in pairs(PL.Roster()) do
    if not seen[PL.NameKey(r.name)] then out[#out+1]={key=PL.MemberKey(r.name),d={name=r.name,source="pending"}} end
    if alts then for _,n in pairs(r.alts or {}) do if not seen[PL.NameKey(n)] then out[#out+1]={key=PL.MemberKey(n),d={name=n,source="pending"}} end end end
  end
  local me=PL.UnitFullName("player")
  table.sort(out,function(a,b)
    local aa,bb=PL.SameName(a.d.name,me),PL.SameName(b.d.name,me)
    if aa~=bb then return aa end
    return a.d.name:lower()<b.d.name:lower()
  end)
  return out
end
local function displayName(d)
  return text(PL.Init().aliases[PL.MemberKey(d.name)] or d.displayName or d.name,60)
end
local CARDH=730
local STATW=174
local function rosterColumns()
  return math.max(1,math.min(4,math.floor((CW+12)/522)))
end
-- Keep a separate pair of model widgets for each character. A recycled party
-- slot or target must never leave someone else's model visible on a card.
local function modelCard(parent,d,k,w,h)
  local m=modelCards[k]
  if not m then
    m={angle=.22,zoom=0}
    local host=CreateFrame("Frame",nil,parent); m.host=host
    local function create(kind)
      local ok,f=pcall(CreateFrame,kind,nil,host)
      if not ok then return end
      local keep=false
      if f.SetKeepModelOnHide then
        local called,result=pcall(f.SetKeepModelOnHide,f,true)
        keep=called and result~=false
      end
      if f.EnableMouse then try(f.EnableMouse,f,false) end
      f:Hide(); return f,keep
    end
    m.live=create("PlayerModel")
    m.preview,m.previewKeep=create("DressUpModel")
    if not m.preview then m.preview,m.previewKeep=create("PlayerModel") end
    m.icon=host:CreateTexture(nil,"ARTWORK"); m.icon:Hide()
    local overlay=CreateFrame("Frame",nil,host); overlay:SetAllPoints(); overlay:SetFrameLevel(host:GetFrameLevel()+7); overlay:EnableMouse(false)
    m.overlay=overlay
    m.caption=font(overlay,10,colors.muted,"CENTER")
    local function turn()
      local f=m.active
      if not f then return end
      if f.SetRotation then try(f.SetRotation,f,m.angle) elseif f.SetFacing then try(f.SetFacing,f,m.angle) end
      if f.SetPortraitZoom then try(f.SetPortraitZoom,f,m.zoom) end
    end
    m.turn=turn
    host:EnableMouse(true)
    host:SetScript("OnMouseDown",function(_,b) if b=="LeftButton" then m.drag=try(GetCursorPosition) end end)
    host:SetScript("OnMouseUp",function() m.drag=nil end)
    host:SetScript("OnHide",function() m.drag=nil end)
    if host.EnableMouseWheel then host:EnableMouseWheel(true); host:SetScript("OnMouseWheel",function(_,delta) m.zoom=math.max(0,math.min(1,m.zoom+delta*.1)); turn() end) end
    host:SetScript("OnUpdate",function(_,dt)
      if m.drag then local x=try(GetCursorPosition); if x then m.angle=m.angle+(x-m.drag)*.015; m.drag=x; turn() end end
      if m.mode=="preview" and m.dressWait then
        m.dressWait=m.dressWait+dt
        -- Creature and item data can arrive separately. Wait for a real model,
        -- then dress and retry item appearances; neither depends on presence.
        if not m.prepared and PL.PreviewReady(m.preview) then
          m.previewCount=PL.PreparePreview(m.preview,m.data) or 0
          m.prepared=true; m.dressPass=0; m.dressWait=0
        elseif m.prepared and m.dressPass==0 and m.dressWait>=.45 then
          m.previewCount=math.max(m.previewCount or 0,PL.DressPreview(m.preview,m.data)); PL.ModelStand(m.preview); m.dressPass=1
        elseif m.prepared and m.dressPass==1 and m.dressWait>=1.6 then
          m.previewCount=math.max(m.previewCount or 0,PL.DressPreview(m.preview,m.data)); PL.ModelStand(m.preview); m.dressWait=nil
        elseif not m.prepared and m.dressWait>=4 then
          m.previewFailed=m.signature; m.previewFailedAt=PL.Clock(); m.dressWait=nil; dirty=true
        end
        m.caption:SetText(not m.prepared and "Loading preview..." or (m.previewCount or 0)>0 and "Gear preview" or "Race preview")
      end
      if m.mode=="live" and m.liveCheck then
        m.liveCheck=m.liveCheck+dt
        if m.liveCheck>=1.2 then
          m.liveCheck=nil
          if try(m.live.GetModelFileID,m.live)==0 then m.liveFailed=m.liveUnit; m.liveFailedAt=PL.Clock(); dirty=true end
        end
      end
    end)
    modelCards[k]=m
  end
  local host=m.host
  host:SetParent(parent); position(host,parent,2,2,w-4,h-4); host:SetFrameLevel(parent:GetFrameLevel()+1); m.overlay:SetFrameLevel(host:GetFrameLevel()+7)
  local hw,hh=w-4,h-4
  m.data=d
  host:Show()
  if m.live then position(m.live,host,0,0,hw,hh-19); m.live:Hide() end
  if m.preview then position(m.preview,host,0,0,hw,hh-19); m.preview:Hide() end
  m.icon:Hide(); m.active=nil
  position(m.caption,m.overlay,1,hh-19,hw-2,18)
  local u
  if m.live then
    -- A real in-range model always supersedes reconstructed gear.
    local candidate=PL.UnitFor(d)
    if candidate and (candidate~=m.liveFailed or PL.Clock()-(m.liveFailedAt or 0)>8) then
      m.live:Show()
      u=PL.BindLiveModel(m.live,d)
      if not u then m.live:Hide(); m.liveFailed=candidate; m.liveFailedAt=PL.Clock() end
    end
  end
  if u then
    m.mode="live"; m.active=m.live; m.liveUnit=u; m.liveCheck=0
    m.caption:SetText("Live character")
    m.turn(); return true
  end
  local sig=PL.ModelSignature(d)
  if m.previewFailed==sig and PL.Clock()-(m.previewFailedAt or 0)>60 then m.previewFailed=nil; m.signature=nil end
  if m.preview and PL.ModelCreature(d) and m.previewFailed~=sig then
    m.preview:Show()
    -- Keep appearance between page switches; don't continuously clear/reload.
    if not m.previewKeep and m.signature==sig and not m.dressWait and not PL.PreviewReady(m.preview) then m.signature=nil end
    if m.signature~=sig then
      local ok,count=PL.LoadPreview(m.preview,d)
      if ok then m.signature=sig; m.previewCount=count or 0; m.prepared=count~=nil; m.dressWait=0; m.dressPass=0
      else m.previewFailed=sig; m.previewFailedAt=PL.Clock() end
    end
    if m.signature==sig and m.previewFailed~=sig then
      m.mode="preview"; m.active=m.preview
      m.caption:SetText(not m.prepared and "Loading preview..." or (m.previewCount or 0)>0 and "Gear preview" or "Race preview")
      m.turn(); return false
    end
    m.preview:Hide()
  end
  m.mode="fallback"
  local unit=PL.UnitFor(d)
  local portrait=false
  if unit and type(SetPortraitTexture)=="function" then
    m.icon:SetTexCoord(0,1,0,1)
    portrait=pcall(SetPortraitTexture,m.icon,unit)
  end
  if not portrait then
    local coords=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[tostring(d.role or ""):upper()]
    if type(coords)=="table" then
      m.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"); m.icon:SetTexCoord(coords[1],coords[2],coords[3],coords[4])
    else
      m.icon:SetTexture("Interface\\Icons\\INV_Misc_GroupLooking"); m.icon:SetTexCoord(0,1,0,1)
    end
  end
  local sz=math.min(54,hw-10)
  position(m.icon,host,(hw-sz)/2,(hh-sz)/2-10,sz,sz); m.icon:Show()
  m.caption:SetText(portrait and "Live portrait" or "Model unavailable")
  return false
end

local function card(parent,x,y,w,entry)
  local d,k=entry.d,entry.key
  local fullW=w; w=w-STATW
  local c=ccolor(d)
  local p=rect(parent,x,y,fullW,CARDH,colors.card); edge(p,colors.border); if not p.plnative then p.plnative=nativeFrame(p,false) end; p.plnative:Show()
  decorate(p,"Interface\\DialogFrame\\UI-DialogBox-Background",.62,.49,.36,.85,true)
  local stripe=rect(p,3,3,w-6,4,c); decorate(stripe,"Interface\\TargetingFrame\\UI-StatusBar",c[1],c[2],c[3],1,false)
  local status,online=PL.Status(d)
  local unit=PL.UnitFor(d)
  if unit and not online then status="Online • sync pending"; online=true end
  local left=math.floor(w*.50)-16; local right=w-left-26
  label(p,12,13,left,20,displayName(d),14,c)
  label(p,12,36,left,16,text(d.race).."  "..text(d.role),11,colors.muted)
  label(p,12,55,left,16,status,10,online and colors.green or colors.dim)
  local session=type(d.session)=="table" and d.session
  local sx=left+16
  label(p,sx,10,right,14,online and "CURRENT SESSION" or "LAST SESSION",10,colors.muted,"RIGHT")
  if session then
    label(p,sx,27,right,15,(session.xpPartial and "≥" or "+")..text(session.xp or 0).." XP",12,colors.white,"RIGHT")
    label(p,sx,43,right,15,"Earned +"..coins(session.earned,10),11,colors.green,"RIGHT")
    label(p,sx,59,right,15,"Spent −"..coins(session.spent,10),11,{.92,.46,.43},"RIGHT")
  else label(p,sx,31,right,30,"Not yet tracked",11,colors.dim,"RIGHT") end
  label(p,12,78,w/2-15,14,"LEVEL",10,colors.muted)
  label(p,12,93,w/2-15,27,text(d.level or "—"),22,colors.white)
  label(p,w/2+6,78,w/2-18,14,"GOLD",10,colors.muted)
  label(p,w/2+6,93,w/2-18,27,money(d.gold,14),15,colors.gold)
  local xp,max=tonumber(d.xp) or 0,tonumber(d.xpMax) or 0
  local ratio=max>0 and xp/max or 0
  progress(p,12,128,w-24,8,{.62,.28,.86},ratio)
  label(p,12,136,w-24,16,max>0 and string.format("%d%% to next level",math.floor(100*ratio)) or "XP not reported",10,colors.muted)
  local isLocal=PL.UnitFor(d)=="player"
  local stats=isLocal and PL.CollectStats() or (type(d.stats)=="table" and d.stats or {})
  local function maxValue(v) return tonumber(v) and string.format("%.0f",tonumber(v)) or "—" end
  label(p,12,156,w/2-15,14,"MAX HEALTH",10,colors.muted)
  label(p,12,170,w/2-15,20,maxValue(stats.health),15,{.35,.85,.39})
  label(p,w/2+6,156,w/2-18,14,"MAX MANA",10,colors.muted)
  label(p,w/2+6,170,w/2-18,20,maxValue(stats.mana),15,{.38,.65,1})
  local eq={}
  for _,v in ipairs(array(d.equipment)) do if type(v)=="table" and tonumber(v.slot) then eq[tonumber(v.slot)]=v end end
  label(p,12,198,w-24,16,"EQUIPMENT",11,colors.gold)
  local sw=math.floor((w-30)*.32)
  local mw=w-26-2*sw
  local modelbox=rect(p,13+sw+2,222,mw,8*25+7,colors.dark)
  decorate(modelbox,"Interface\\DressUpFrame\\DressUpBackground",.65,.58,.48,.85,true)
  modelCard(modelbox,d,k,mw,8*25+7)
  for i,s in ipairs(slotsL) do itemRow(p,12,222+(i-1)*26,sw,24,s[2],eq[s[1]],true) end
  for i,s in ipairs(slotsR) do itemRow(p,w-12-sw,222+(i-1)*26,sw,24,s[2],eq[s[1]],true) end
  local bw=(w-28)/3
  for i,s in ipairs(slotsB) do itemRow(p,12+(i-1)*(bw+2),433,bw,30,s[2],eq[s[1]],true) end
  label(p,12,474,w/2-12,13,"TOTAL PLAYED",10,colors.gold)
  label(p,12,488,w/2-12,20,duration(d.playedTotal),13,colors.white)
  label(p,w/2+5,474,w/2-12,13,"AT THIS LEVEL",10,colors.gold)
  label(p,w/2+5,488,w/2-12,20,duration(d.playedLevel),13,colors.white)
  label(p,12,518,w-24,15,"PROFICIENCIES",11,colors.gold)
  local prof=array(d.prof)
  for i,q in ipairs(prof) do
    if i>6 then break end
    if type(q)=="table" then
      local col=(i-1)%2; local ry=537+math.floor((i-1)/2)*18; local pw=(w-28)/2
      label(p,12+col*pw,ry,pw-2,16,text(q.name,28).."  "..text(q.level).." / "..text(q.max),10,colors.white)
    end
  end
  if #prof==0 then label(p,12,537,w-24,22,"No professions synced",11,colors.dim) end
  label(p,12,594,w-24,14,"RECENT LOOT",11,colors.gold)
  local loot=array(d.recentLoot)
  for i,it in ipairs(loot) do
    if i>2 then break end
    if type(it)=="table" then itemRow(p,12,612+(i-1)*25,w-24,24,"Loot",it,false) end
  end
  if #loot==0 then label(p,12,614,w-24,18,"No recent loot recorded",11,colors.dim) end
  label(p,12,667,w-106,22,text(type(d.zone)=="string" and d.zone~="" and d.zone or "Location pending",38),10,colors.muted)
  action(p,w-90,665,78,25,"Details",function() switch("Character",k) end)
  if next(PL.AltNames(d.name)) then action(p,12,697,w-24,24,"Alts",function() switch("Alts",k) end) end
  local sx=w+2; local ww=STATW-12
  local panel=rect(p,sx,12,ww,CARDH-24,colors.dark); edge(panel,colors.border)
  local self=isLocal
  label(panel,7,7,ww-14,17,"CHARACTER STATS",11,colors.gold)
  local age=tonumber(d.capturedAt) and math.max(0,PL.Now()-tonumber(d.capturedAt))
  label(panel,7,25,ww-14,15,self and "Local • current" or (age and ("Cached "..math.floor(age/60).."m ago") or "Not synced"),10,colors.muted)
  local groups={{"Attributes",{{"Strength","strength"},{"Agility","agility"},{"Stamina","stamina"},{"Intellect","intellect"},{"Spirit","spirit"},{"Health","health"},{"Mana","mana"}}},
    {"Combat",{{"Attack power","attackPower"},{"Ranged AP","rangedPower"},{"Melee crit","meleeCrit",true},{"Ranged crit","rangedCrit",true},{"Hit","hit",true},{"Spell hit","spellHit",true}}},
    {"Defense",{{"Armor","armor"},{"Defense","defense"},{"Dodge","dodge",true},{"Parry","parry",true},{"Block","block",true}}},
    {"Spell power / crit",{{"Holy","holy","holyCrit"},{"Fire","fire","fireCrit"},{"Nature","nature","natureCrit"},{"Frost","frost","frostCrit"},{"Shadow","shadow","shadowCrit"},{"Arcane","arcane","arcaneCrit"},{"Healing","healing"},{"MP5","mp5"},{"Casting MP5","castingMp5"}}},
    {"Resistances",{{"Holy","holyRes"},{"Fire","fireRes"},{"Nature","natureRes"},{"Frost","frostRes"},{"Shadow","shadowRes"},{"Arcane","arcaneRes"}}}}
  local sy=44
  for _,g in ipairs(groups) do
    label(panel,7,sy,ww-14,15,g[1],10,colors.gold); sy=sy+16
    for _,r in ipairs(g[2]) do
      local v=tonumber(stats[r[2]]); local val=v and (r[3]==true and string.format("%.1f%%",v) or string.format("%.0f",v)) or "—"
      if type(r[3])=="string" then local crit=tonumber(stats[r[3]]); val=val.." / "..(crit and string.format("%.1f%%",crit) or "—") end
      label(panel,7,sy,ww-14,14,r[1],10,colors.muted)
      label(panel,7,sy,ww-14,14,val,10,colors.white,"RIGHT"); sy=sy+15
    end
    sy=sy+3
  end

end
local function summary(list)
  local count,levels,gold,quests=0,0,0,0
  for _,e in ipairs(list) do
    local d=e.d
    if tonumber(d.level) then count=count+1; levels=levels+tonumber(d.level) end
    gold=gold+(tonumber(d.gold) or 0)
    for _,q in ipairs(array(d.gameQuests)) do if type(q)=="table" and not q.complete then quests=quests+1 end end
  end
  local values={{"Party members",tostring(#list)},{"Average level",count>0 and string.format("%.1f / 60",levels/count) or "—"},{"Recorded gold",money(gold)},{"Open quests",tostring(quests)}}
  local w=(CW-3*12)/4
  for i,v in ipairs(values) do
    local b=rect(canvas,(i-1)*(w+12),0,w,76,colors.card)
    decorate(b,"Interface\\DialogFrame\\UI-DialogBox-Background",.72,.54,.34,.9,true)
    label(b,12,9,w-24,18,v[1],12,colors.gold)
    label(b,12,31,w-24,33,v[2],i==3 and 16 or 23,i==3 and colors.gold or colors.white)
  end
end
local function detail(entry)
  local d=entry.d
  local sideBySide=CW>=1040
  local cardW=sideBySide and math.max(592,math.min(730,CW*.5)) or CW
  card(canvas,0,0,cardW,entry)
  local x=sideBySide and cardW+14 or 0
  local w=CW-x
  local top=sideBySide and 0 or CARDH+16
  local allKey="loot:"..entry.key
  local all=expanded[allKey]
  label(canvas,x,top,w-165,24,all and "All session loot" or "Recent notable loot",18,colors.white)
  action(canvas,x+w-160,top,160,25,all and "Show notable loot" or "All session loot",function() expanded[allKey]=not all; dirty=true end)
  local y=top+31
  for _,it in ipairs(array(all and d.sessionLoot or d.recentLoot)) do
    if type(it)=="table" then
      itemRow(canvas,x,y,w-148,30,"Loot",it,false)
      label(canvas,x+w-140,y,130,30,"x"..text(it.qty or 1).."  "..(tonumber(it.auctionPrice) and money(tonumber(it.auctionPrice)/10000) or ""),11,colors.gold,"RIGHT")
      y=y+33
    end
  end
  if y==top+31 then label(canvas,x,y,w,22,"No recent loot synced",12,colors.muted); y=y+30 end
  y=y+18
  label(canvas,x,y,w,24,"Proficiencies",18,colors.white); y=y+30
  for _,q in ipairs(array(d.prof)) do if type(q)=="table" then
    label(canvas,x,y,w/2,22,text(q.name),13,colors.white)
    label(canvas,x+w/2,y,w/2,22,text(q.level).." / "..text(q.max),13,colors.muted,"RIGHT")
    progress(canvas,x,y+24,w,4,ccolor(d),(tonumber(q.level) or 0)/math.max(1,tonumber(q.max) or 1)); y=y+40
  end end
  y=y+10
  local bw=(w-20)/3
  action(canvas,x,y,bw,28,"Craftable recipes",function() switch("Professions",entry.key) end)
  action(canvas,x+bw+10,y,bw,28,"Quest log",function() switch("Quest log",entry.key) end)
  action(canvas,x+2*(bw+10),y,bw,28,"Set display name",function()
    prompt("Display name","Use a friendly label, e.g. Alex or Sam.",displayName(d),function(n)
      PL.Init().aliases[entry.key]=n:sub(1,40); dirty=true; return true,"Saved"
    end)
  end)
  if next(PL.AltNames(d.name)) then action(canvas,x,y+38,140,28,"Alternate characters",function() switch("Alts",entry.key) end) end
  return math.max(CARDH,y+86)
end
local function matches(value,query)
  return query=="" or text(value):lower():find(query,1,true)~=nil
end
local function section(y,key,title,meta,query,width,parent)
  parent=parent or canvas
  width=width or CW
  local open=query~="" or expanded[key]==true
  local b=action(parent,0,y,width,34,(open and "-  " or "+  ")..title,function()
    expanded[key]=not expanded[key]; dirty=true
    if render then render() end
  end)
  fill(b,colors.card); edge(b,colors.border)
  b.label:ClearAllPoints()
  b.label:SetPoint("TOPLEFT",b,"TOPLEFT",12,0); b.label:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-240,0)
  b.label:SetJustifyH("LEFT")
  label(b,width-230,0,218,34,meta,12,colors.muted,"RIGHT")
  return open,y+38
end
local function sortedGroups(groups)
  local names={}
  for name in pairs(groups) do names[#names+1]=name end
  table.sort(names,function(a,b) if a=="Completed history" then return false elseif b=="Completed history" then return true else return a:lower()<b:lower() end end)
  return names
end
local questMetadata={}
local function questMetadataFor(id)
  id=tonumber(id); if not id then return {} end
  if questMetadata[id] then return questMetadata[id] end
  local out={}
  local db=QuestieLoader and try(QuestieLoader.ImportModule,QuestieLoader,"QuestieDB")
  if type(db)=="table" and db.GetQuest then
    local q=try(db.GetQuest,id)
    if type(q)~="table" then q=try(db.GetQuest,db,id) end
    if type(q)=="table" then
      out.level=tonumber(q.questLevel)
      local function ids(v)
        if type(v)=="table" then local a={}; for _,x in ipairs(v) do if tonumber(x) and tonumber(x)>0 then a[#a+1]=tostring(x) end end; if #a>0 then return a end end
      end
      out.prereqAny=ids(q.preQuestSingle); out.prereqAll=ids(q.preQuestGroup)
      local objectives={}
      if type(q.objectivesText)=="table" then
        for _,v in ipairs(q.objectivesText) do if type(v)=="string" then objectives[#objectives+1]={text=v} end end
      elseif type(q.objectivesText)=="string" then objectives[1]={text=q.objectivesText} end
      if #objectives>0 then out.objectives=objectives end
      local started=q.startedBy
      local npcs=type(started)=="table" and (started.npcs or started[1])
      if type(npcs)=="table" then
        local names={}
        for _,npc in ipairs(npcs) do
          if type(npc)=="number" and #names<4 then
            local name=db.QueryNPCSingle and try(db.QueryNPCSingle,npc,"name")
            if type(name)~="string" and db.GetNPC then
              local data=try(db.GetNPC,db,npc) or try(db.GetNPC,npc)
              name=type(data)=="table" and data.name
            end
            if type(name)=="string" then names[#names+1]=name end
          end
        end
        if #names>0 then out.giver=table.concat(names,", ") end
      end
      if tonumber(q.zoneOrSort) and tonumber(q.zoneOrSort)>0 and db.GetZoneName then
        local z=try(db.GetZoneName,q.zoneOrSort) or try(db.GetZoneName,db,q.zoneOrSort)
        if type(z)=="string" then out.zone=z end
      end
      questMetadata[id]=out
    end
  end
  return out
end
local function questRecord(entries,id,title)
  local out={id=id,title=title}
  for _,e in ipairs(entries) do
    local d=e.d
    local old=d.questHistory and d.questHistory[id]
    if type(old)=="table" then for k,v in pairs(old) do if out[k]==nil or out[k]=="" then out[k]=v end end end
    for _,q in ipairs(array(d.gameQuests)) do
      if tostring(q.id or q.title)==id then
        for k,v in pairs(q) do if out[k]==nil or out[k]=="" or (k=="objectives" and type(out[k])=="table" and #out[k]==0) then out[k]=v end end
      end
    end
  end
  local extra=questMetadataFor(id)
  for k,v in pairs(extra) do if out[k]==nil or out[k]=="" or (k=="objectives" and type(out[k])=="table" and #out[k]==0) then out[k]=v end end
  return out
end
local function questState(d,id)
  for _,v in ipairs(array(d.gameQuests)) do
    if tostring(v.id or v.title)==id then return v.complete and "Ready to turn in" or "In progress",colors.gold end
  end
  if d.questHistory and d.questHistory[id] then return "Completed",colors.green end
  if d.questHistoryKnown then return "Not completed",colors.muted end
  return "Unknown",colors.dim
end
local function wrapped(parent,x,y,width,content,size,tint)
  local f,box=label(parent,x,y,width,40,content,size,tint)
  if f.SetWordWrap then f:SetWordWrap(true) end
  local h=math.max(22,(tonumber(try(f.GetStringHeight,f)) or 24)+8)
  box:SetHeight(h)
  return h
end
local function questDetails(x,top,width,entries,id,title,selectedEntry)
  local q=questRecord(entries,id,title)
  local panel=rect(canvas,x,top,width,1,colors.card)
  local y=12
  y=y+wrapped(panel,14,y,width-28,text(title),17,colors.white)
  local level=q.level and text(q.level) or "Unknown"
  y=y+wrapped(panel,14,y,width-28,"Level "..level.."   •   Quest #"..text(id),12,colors.muted)
  if q.zone and q.zone~="" then y=y+wrapped(panel,14,y,width-28,"Zone: "..text(q.zone),12,colors.muted) end
  if q.giver and q.giver~="" then y=y+wrapped(panel,14,y,width-28,"Quest giver: "..text(q.giver),12,colors.muted) end
  y=y+9; label(panel,14,y,width-28,22,"Objectives",14,colors.gold); y=y+24
  if type(q.objectives)=="table" and #q.objectives>0 then
    for _,o in ipairs(q.objectives) do
      local tx=type(o)=="table" and o.text or o
      if type(tx)=="string" then y=y+wrapped(panel,14,y,width-28,text(tx,800),12,colors.white) end
    end
  else y=y+wrapped(panel,14,y,width-28,"Objective data unavailable for this quest.",12,colors.dim) end
  local mainEntries=members(false)
  if selectedEntry and not PL.Visible(selectedEntry.d.name,false) then
    y=y+12; label(panel,14,y,width-28,22,"Selected character",14,colors.gold); y=y+24
    local state,tint=questState(selectedEntry.d,id)
    label(panel,14,y,math.max(95,width*.48-15),25,displayName(selectedEntry.d),12,ccolor(selectedEntry.d))
    label(panel,width*.48,y,width*.52-14,25,state,12,tint,"RIGHT"); y=y+29
  end
  local idx,shareable=PL.QuestShareInfo(id)
  if shareable then
    action(panel,14,y+5,150,27,"Share to WoW party",function() local ok,m=PL.ShareQuest(id); PL.Notice(m) end); y=y+37
  elseif idx then y=y+wrapped(panel,14,y+2,width-28,"Quest not shareable (or client cannot verify).",11,colors.dim) end
  if q.prereqAny or q.prereqAll then
    local lines={}
    if q.prereqAny then lines[#lines+1]="Any: "..table.concat(q.prereqAny,", ") end
    if q.prereqAll then lines[#lines+1]="All: "..table.concat(q.prereqAll,", ") end
    y=y+wrapped(panel,14,y+3,width-28,"Prerequisite quest IDs • "..table.concat(lines," | "),11,colors.muted)
  end
  y=y+12; label(panel,14,y,width-28,23,"Group progress",14,colors.gold); y=y+25
  for _,e in ipairs(mainEntries) do
    local d=e.d; local state,tint=questState(d,id)
    if state=="Not completed" and d.questHistoryKnown then
      local history=d.questHistory or {}; local missing=false
      if q.prereqAll then for _,qid in ipairs(q.prereqAll) do if not history[qid] then missing=true end end end
      if q.prereqAny then local found=false; for _,qid in ipairs(q.prereqAny) do if history[qid] then found=true end end; if not found then missing=true end end
      if missing then state="Prereq not recorded"; tint=colors.gold end
    end
    label(panel,14,y,math.max(95,width*.48-15),25,displayName(d),12,ccolor(d))
    label(panel,width*.48,y,width*.52-14,25,state,12,tint,"RIGHT"); y=y+27
  end
  panel:SetHeight(y+12); return top+y+12
end
-- Price per craft, not per output item. Never treat missing prices as zero.
local function reagentPrice(m)
  local api=Auctionator and Auctionator.API and Auctionator.API.v1
  local price=api and m.id and try(api.GetAuctionPriceByItemID,"PartyLedger",m.id)
  price=tonumber(price or m.auctionPrice)
  return price and price>0 and price or nil
end
local function recipeCost(r)
  if type(r.reagents)~="table" then return nil,"unknown" end
  local total,known,missing=0,0,false
  for _,m in ipairs(r.reagents) do
    if type(m)~="table" or m.choices then missing=true
    else
      local price,qty=reagentPrice(m),tonumber(m.qty)
      if price and qty and qty>0 then total=total+price*qty; known=known+1 else missing=true end
    end
  end
  if missing then return known>0 and total or nil,"partial" end
  return total,"complete"
end
local function recipeRow(parent,y,width,r,open,callback)
  local item={name=r.name,link=r.link,id=type(r.link)=="string" and tonumber(r.link:match("item:(%d+)")) or nil}
  if item.id and PL.ResolveItemName then PL.ResolveItemName(item) end
  local w=width-16
  local f=acquire("item",parent); position(f,parent,16,y,w,34); fill(f,open and colors.card or colors.dark)
  local spellIcon,spellDesc,spellID=PL.RecipeVisual(r)
  local enchant=PL.IsEnchantRecipe(r) and not item.id
  f.icon:SetTexture(item.id and iconFor(item) or spellIcon or (enchant and "Interface\\Icons\\Trade_Engraving" or "Interface\\Icons\\INV_Misc_QuestionMark")); f.icon:SetAlpha(1); f.icon:SetSize(26,26)
  f.label:ClearAllPoints(); f.label:SetPoint("TOPLEFT",f,"TOPLEFT",38,0); f.label:SetSize(math.max(40,w-239),34)
  f.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",12,""); f.label:SetJustifyH("LEFT")
  if f.label.SetWordWrap then f.label:SetWordWrap(false) end
  f.label:SetTextColor(rgba(item.quality and itemColor(item) or colors.white))
  f.label:SetText((open and "-  " or "+  ")..text(r.name))
  local cost,state=recipeCost(r)
  local caption=cost and ((state=="partial" and "Known: " or "Est. mats: ")..coins(cost,11)) or "Material cost unknown"
  if r.cooldownTracked and tonumber(r.cooldownUntil) then
    local remaining=r.cooldownUntil-PL.Now()
    caption=remaining>0 and ("CD: "..duration(remaining).."  •  "..caption) or ("Ready  •  "..caption)
  end
  if not f.recipeCost then f.recipeCost=font(f,11,colors.gold,"RIGHT") end
  f.recipeCost:ClearAllPoints(); f.recipeCost:SetPoint("RIGHT",f,"RIGHT",-9,0); f.recipeCost:SetSize(190,34); f.recipeCost:SetText(caption); f.recipeCost:Show()
  f:SetScript("OnEnter",function(self)
    if not GameTooltip then return end
    if item.id then tooltip(self,item) else
      GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:ClearLines(); GameTooltip:AddLine(text(r.name),1,1,1)
      if enchant then
        if spellDesc and spellDesc~="" then GameTooltip:AddLine(PL.TooltipText(spellDesc),.93,.89,.80,true)
        else GameTooltip:AddLine("Enchant applied directly to equipment. Effect not yet recorded.",.59,.67,.70,true) end
      elseif spellDesc and spellDesc~="" then GameTooltip:AddLine(PL.TooltipText(spellDesc),.93,.89,.80,true)
      else GameTooltip:AddLine("Crafted item link unavailable",.59,.67,.70) end
    end
    GameTooltip:AddLine(caption,.87,.68,.36,true)
    if r.cooldownTracked and tonumber(r.cooldownUntil) then GameTooltip:AddLine("Last observed cooldown: "..(r.cooldownUntil>PL.Now() and duration(r.cooldownUntil-PL.Now()) or "Elapsed"),.75,.82,.63) end
    if state=="partial" then GameTooltip:AddLine("Some material prices or choices are missing.",.59,.67,.70,true) end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
  f:SetScript("OnClick",function() if GameTooltip then GameTooltip:Hide() end; callback() end)
end
local function recipeDetails(y,r,width,parent)
  local panel=rect(parent or canvas,23,y,width-23,1,colors.card)
  local pw=width-23; local top=y; y=8
  if type(r.reagents)~="table" then
    y=y+wrapped(panel,12,y,pw-24,"Materials not recorded yet. They will be captured when the crafter next opens this profession.",12,colors.dim)
    panel:SetHeight(y+6); return top+y+10
  end
  if #r.reagents==0 then label(panel,12,y,pw-24,25,"No materials required.",12,colors.dim); panel:SetHeight(43); return top+47 end
  local total,missing=0,false
  for _,mat in ipairs(r.reagents) do
    if type(mat)=="table" then
      if type(mat.choices)=="table" then
        label(panel,12,y,pw-24,23,"Choose one • quantity "..text(mat.qty),12,colors.gold); y=y+25; missing=true
      end
      local rows=type(mat.choices)=="table" and mat.choices or {mat}
      for _,m in ipairs(rows) do
        local price=reagentPrice(m)
        local qty=tonumber(m.qty or mat.qty)
        itemRow(panel,10,y,pw-192,30,"Reagent",m,false)
        label(panel,pw-177,y,40,30,"x"..text(qty or "?"),12,colors.white,"RIGHT")
        label(panel,pw-130,y,120,30,price and qty and coins(price*qty,11) or "Price unknown",12,colors.gold,"RIGHT")
        if price and qty and not mat.choices then total=total+price*qty else missing=true end
        y=y+32
      end
    end
  end
  rect(panel,10,y+4,pw-20,1,colors.border); y=y+10
  label(panel,10,y,pw-20,27,(missing and "Known material subtotal: " or "Estimated material cost: ")..coins(total),13,colors.gold,"RIGHT"); y=y+29
  if missing then y=y+wrapped(panel,12,y,pw-24,"Some prices or reagent choices are unavailable.",11,colors.dim)
  elseif tonumber(r.outputCount) and r.outputCount>0 then
    local itemID=type(r.link)=="string" and tonumber(r.link:match("item:(%d+)"))
    local price=itemID and reagentPrice({id=itemID})
    if price then
      local gross=price*r.outputCount; local margin=gross-total
      label(panel,10,y,pw-20,23,"Est. output ("..r.outputCount.."): "..coins(gross),12,colors.gold,"RIGHT"); y=y+25
      label(panel,10,y,pw-20,23,"Est. margin before fees: "..(margin>0 and "+" or "")..coins(margin),12,margin>=0 and colors.green or {.94,.49,.43},"RIGHT"); y=y+25
    end
  end
  panel:SetHeight(y+8)
  return top+y+12
end
local function leftAction(parent,x,y,w,h,caption,callback,active)
  local b=action(parent,x,y,w,h,caption,callback)
  if active then fill(b,colors.card) end
  b.label:SetJustifyH("LEFT"); b.label:ClearAllPoints()
  b.label:SetPoint("TOPLEFT",b,"TOPLEFT",12,0); b.label:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-12,0)
  return b
end
local function listPage(entries)
  local isProf=view=="Professions"
  local width=isProf and (CW-24) or math.min(470,math.floor(CW*.43))
  local detailsX=width+18; local detailsW=CW-detailsX-8
  local detailEnd=0
  search:Show()
  local searchW=math.min(340,math.floor(CW*.43))
  search:SetWidth(searchW)
  local clearX=CW-(isProf and 218 or 68)
  label(canvas,searchW+18,3,math.max(60,clearX-searchW-24),29,isProf and "Search recipes" or "Search quests",12,colors.muted)
  action(canvas,clearX,3,68,28,"Clear",function()
    filter=""; PL.questSelected=nil; search:SetText(""); search:ClearFocus(); dirty=true
  end)
  local y=46
  if isProf then
    action(canvas,CW-140,3,140,28,professionAlts and "Hide Alts" or "Show Alts",function()
      professionAlts=not professionAlts
      if not professionAlts then selection=nil end
      dirty=true; if render then render() end
    end)
  end
  if selection then action(canvas,0,y,120,26,"All members",function() switch(view,nil) end); y=y+32 end
  local query=filter:lower()
  local filtered={}
  for _,e in ipairs(entries) do if not selection or selection==e.key then filtered[#filtered+1]=e end end
  if not isProf and not selection then filtered=members(false) end
  -- Search uses a single list of unique quest IDs; no duplicate history underneath.
  if not isProf and query~="" then
    local candidates={}
    for _,e in ipairs(filtered) do
      local function add(id,q,state)
        if type(q)=="table" and type(q.title)=="string" and q.title~="" and (matches(q.title,query) or matches(q.zone,query) or matches(state,query) or matches(id,query)) then
          candidates[tostring(id)]={title=q.title,id=tostring(id),level=q.level,entry=e}
        end
      end
      for _,q in ipairs(array(e.d.gameQuests)) do add(q.id or q.title,q,q.complete and "Ready to turn in" or "In progress") end
      for id,q in pairs(e.d.questHistory or {}) do add(id,q,"Completed") end
    end
    local rows={}; for _,q in pairs(candidates) do rows[#rows+1]=q end
    table.sort(rows,function(a,b) return a.title==b.title and a.id<b.id or a.title<b.title end)
    label(canvas,0,y,width,24,#rows.." matching quests",14,colors.gold); y=y+28
    local detailY=y
    for i,q in ipairs(rows) do
      if i>150 then label(canvas,0,y,width,24,"Refine your search to see more matches.",12,colors.dim); y=y+27; break end
      local id,title=q.id,q.title
      local record=questRecord(filtered,id,title)
      local extra=record.level and ("  [Lv "..text(record.level).."]") or ""
      local active=PL.questSelected==id
      leftAction(canvas,0,y,width,29,text(title)..extra.."  #"..text(id),function() PL.questSelected=id; dirty=true end,active)
      if active then detailEnd=questDetails(detailsX,detailY,detailsW,entries,id,title,selection and q.entry or nil) end
      y=y+31
    end
    if #rows==0 then label(canvas,0,y,width,28,"No matching quests synced",12,colors.dim); y=y+32
    elseif detailEnd==0 then label(canvas,detailsX,detailY,detailsW,29,"Select a quest to view details.",13,colors.muted) end
    return math.max(y,detailEnd)+12
  end
  if isProf then
    label(canvas,0,y,width,25,"Recipe data refreshes when client profession data is available. Open a profession if missing.",12,colors.muted)
    y=y+29
    local found=0
    for _,e in ipairs(filtered) do for _,r in ipairs(array(e.d.recipes)) do
      if r.cooldownTracked and tonumber(r.cooldownUntil) and found<30 then
        if found==0 then label(canvas,0,y,width,26,"Observed profession cooldowns",16,colors.gold); y=y+30 end
        local remaining=r.cooldownUntil-PL.Now()
        label(canvas,8,y,width-220,23,displayName(e.d).." • "..text(r.name),12,ccolor(e.d))
        label(canvas,width-210,y,202,23,remaining>0 and duration(remaining) or "Cooldown elapsed",12,remaining>0 and colors.gold or colors.green,"RIGHT")
        y=y+25; found=found+1
      end
    end end
    if found>0 then y=y+10 end
  end
  for _,e in ipairs(filtered) do
    local d=e.d
    local parent=canvas
    local top=y
    if isProf then
      parent=rect(canvas,0,y,CW,1,colors.card); edge(parent,colors.border); if not parent.plnative then parent.plnative=nativeFrame(parent,false) end; parent.plnative:Show()
      rect(parent,0,0,CW,3,ccolor(d))
      y=12
      label(parent,12,y,width-24,26,displayName(d).."  •  "..text(d.role)..(PL.Visible(d.name,false) and "" or "  [Alt]"),17,ccolor(d)); y=y+34
    else
      label(canvas,0,y,width,26,displayName(d).."  •  "..text(d.role),17,ccolor(d)); y=y+31
    end
    local content=parent
    if isProf then content=acquire("box",parent); position(content,parent,12,46,width,1); fill(content,colors.card); y=0 end
    local groups={}
    if isProf then
      for _,p in ipairs(array(d.prof)) do if type(p)=="table" then
        local name=text(p.name)
        if name~="" then groups[name]={rank=text(p.level).." / "..text(p.max),rows={}} end
      end end
      for _,r in ipairs(array(d.recipes)) do if type(r)=="table" then
        local name=text(r.profession)
        if name=="" then name="Other recipes" end
        if not groups[name] then groups[name]={rows={}} end
        groups[name].rows[#groups[name].rows+1]=r
      end end
    else
      for _,q in ipairs(array(d.gameQuests)) do if type(q)=="table" then
        local name=text(q.zone)
        if name=="" then name="Other quests" end
        if not groups[name] then groups[name]={rows={}} end
        groups[name].rows[#groups[name].rows+1]=q
      end end
      local history={rows={}}
      for id,q in pairs(d.questHistory or {}) do
        if type(q)=="table" and q.title and q.title~="" then history.rows[#history.rows+1]={id=id,title=q.title,turnedIn=true,complete=true} end
      end
      if #history.rows>0 then groups["Completed history"]=history end
    end
    local groupCount=0
    for _,name in ipairs(sortedGroups(groups)) do
      local g=groups[name]
      local rows={}; local done=0
      for _,r in ipairs(g.rows) do
        if r.complete then done=done+1 end
        if matches(name,query) or matches(isProf and r.name or r.title,query) then rows[#rows+1]=r end
      end
      if matches(name,query) or #rows>0 then
        groupCount=groupCount+1
        local countText=isProf and (#g.rows.." recipes") or (name=="Completed history" and (#g.rows.." completed quests") or (#g.rows.." quests • "..done.." ready"))
        if isProf and g.rank then countText=g.rank.."  |  "..countText end
        if query~="" then countText=#rows.." matches" end
        local key=view..":"..e.key..":"..name
        local open
        open,y=section(y,key,name,countText,query,width,content)
        if open then
          if isProf then
            table.sort(rows,function(a,b) return text(a.name):lower()<text(b.name):lower() end)
            for _,r in ipairs(rows) do
              local recipe=r
              local rk="recipe:"..e.key..":"..name..":"..text(r.name)
              local openRecipe=expanded[rk]
              recipeRow(content,y,width,r,openRecipe,function() expanded[rk]=not expanded[rk]; dirty=true end)
              y=y+36
              if openRecipe then y=recipeDetails(y,recipe,width,content) end
            end
            if #rows==0 then label(content,16,y,width-16,28,"No recipes recorded.",12,colors.dim); y=y+30 end
          else
            table.sort(rows,function(a,b) return text(a.title):lower()<text(b.title):lower() end)
            for _,q in ipairs(rows) do
              local id,title=tostring(q.id or q.title),q.title
              local qk="quest:"..e.key..":"..id
              local active=PL.questSelected==qk
              local b=leftAction(canvas,16,y,width-16,30,text(title),function() if PL.questSelected==qk then PL.questSelected=nil else PL.questSelected=qk end; dirty=true end,active)
              b.label:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-140,0)
              label(b,width-155,0,127,30,q.turnedIn and "Completed" or q.complete and "Ready to turn in" or "In progress",11,q.complete and colors.green or colors.gold,"RIGHT")
              if active then detailEnd=questDetails(detailsX,y,detailsW,entries,id,title,e) end
              y=y+32
            end
          end
        end
      end
    end
    if groupCount==0 then label(content,0,y,width,26,isProf and "No matching professions or recipes" or "No matching quests synced",12,colors.dim); y=y+28 end
    if isProf then
      content:SetHeight(y+8); parent:SetHeight(y+58); y=top+y+70
    else y=y+20 end
  end
  return math.max(y,detailEnd)
end
-- Finances: a dark exchange board over the same observed wallet history.
local financeDays=7
local financeSalePage=1
local financeFit=true
local financeHidden,financePaletteByKey={},{}
local financePalette={{.76,.61,1},{1,.75,.43},{.33,.82,1},{.45,.91,.55},{1,.52,.61},{1,.88,.40},{.42,.84,.76},{.93,.62,.96},{.79,.88,.50},{.72,.75,.98}}
local market={bg={.047,.056,.052,1},card={.105,.111,.091,1},grid={.16,.20,.16,1},border={.34,.29,.18,1},row={.084,.092,.076,1},rowAlt={.106,.114,.093,1},up={.38,.90,.59,1},down={1,.43,.39,1}}
local financeLineCount,financeDotsCount=0,0
local financeLines,financeDots={},{}
local financeDraw=nil
local financeHoverAt=0
local crossV=financeGraph:CreateTexture(nil,"OVERLAY")
local crossH=financeGraph:CreateTexture(nil,"OVERLAY")
local function paintTexture(t,c)
  if t.SetColorTexture then t:SetColorTexture(rgba(c)) else t:SetTexture("Interface\\Buttons\\WHITE8X8"); t:SetVertexColor(rgba(c)) end
end
paintTexture(crossV,{.88,.77,.51,.75}); paintTexture(crossH,{.88,.77,.51,.48})
crossV:Hide(); crossH:Hide()
local function financeColor(k)
  if not financePaletteByKey[k] then
    financePaletteByKey[k]=financePalette[(financeLineCount%#financePalette)+1]; financeLineCount=financeLineCount+1
  end
  return financePaletteByKey[k]
end
local function graphClear()
  for _,l in pairs(financeLines) do l:Hide() end
  for _,v in ipairs(financeDots) do v:Hide() end
  financeDotsCount=0
  crossV:Hide(); crossH:Hide()
end
local function graphDot(x,y,c,sz)
  financeDotsCount=financeDotsCount+1
  local p=financeDots[financeDotsCount]
  if not p then p=financeGraph:CreateTexture(nil,"ARTWORK"); financeDots[financeDotsCount]=p end
  position(p,financeGraph,x-(sz or 3)/2,y-(sz or 3)/2,sz or 3,sz or 3)
  paintTexture(p,c); p:Show()
end
local lineUsed=0
local function graphLine(x1,y1,x2,y2,c)
  if financeGraph.CreateLine then
    lineUsed=lineUsed+1
    local l=financeLines[lineUsed]
    if not l then l=try(financeGraph.CreateLine,financeGraph,nil,"ARTWORK"); financeLines[lineUsed]=l end
    if l and l.SetStartPoint and l.SetEndPoint and l.SetThickness then
      local ok=pcall(function()
        l:SetStartPoint("TOPLEFT",financeGraph,x1,-y1)
        l:SetEndPoint("TOPLEFT",financeGraph,x2,-y2)
        l:SetThickness(2.5); l:SetColorTexture(rgba(c)); l:Show()
      end)
      if ok then return end
      l:Hide()
    end
  end
  -- Legacy clients without CreateLine: use bounded textured line samples.
  local n=math.max(1,math.ceil(math.sqrt((x2-x1)^2+(y2-y1)^2)/3))
  for i=0,n do local f=i/n; graphDot(x1+(x2-x1)*f,y1+(y2-y1)*f,c,3) end
end
local function graphDate(t,span)
  return try(date,span<=3*86400 and "%m/%d %H:%M" or span>365*86400 and "%m/%d/%y" or "%m/%d",t) or tostring(math.floor((PL.Now()-t)/86400)).."d"
end
local function graphStamp(t)
  return try(date,"%m/%d %H:%M",t) or tostring(t)
end
local function changeColor(n)
  return n and (n>0 and market.up or n<0 and market.down or colors.muted) or colors.dim
end
local function signed(n,size)
  return n~=nil and ((n>0 and "+" or "")..coins(n,size)) or "—"
end
local function quote(n)
  if n==nil then return "—" end
  local g=n/10000
  if g>=1000000 then return string.format("%.2fm",g/1000000)
  elseif g>=10000 then return string.format("%.2fk",g/1000)
  elseif g>=1000 then return string.format("%.1f",g)
  else return string.format("%.2f",g) end
end
-- A return is only meaningful for a positive real starting balance and a
-- reconciled tracked end balance. Cache-only observations never imply returns.
local function returnPct(r)
  local first,last=r.points[1],r.points[#r.points]
  if not first or not last or first[2]<=0 or r.net==nil or last[2]-first[2]~=r.net or r.balance~=last[2] then return nil end
  return 100*r.net/first[2]
end
local function pctText(n)
  if n==nil then return "—" end
  return string.format("%+.2f%%",n)
end
-- A continuous, clipped TV-style tape. Reuse the same quote frames and
-- advance a horizontal scroll offset, rather than repainting the graph.
local tickerRows,tickerState,tickerAt={},nil,nil
local tickerOffset,tickerCycle=0,0
local tickerCards={}
position(financeTicker,canvas,0,0,CW,43)
fill(financeTicker,market.bg); edge(financeTicker,market.border)
local tickerTitle=font(financeTicker,9,colors.gold); position(tickerTitle,financeTicker,10,2,420,14)
tickerTitle:SetText("AUCTION HOUSE   /   LAST SCANNED UNIT PRICES")
local tickerStatus=font(financeTicker,9,colors.dim,"RIGHT"); position(tickerStatus,financeTicker,420,2,CW-430,14)
local tapeW=CW-20
local tape=CreateFrame("ScrollFrame","PartyAtlasQuoteTape",financeTicker)
position(tape,financeTicker,10,17,tapeW,23)
local tapeChild=CreateFrame("Frame",nil,tape)
tapeChild:SetSize(tapeW,23); tape:SetScrollChild(tapeChild)
local function tickerText(r)
  local tint=r.pct and (r.pct>0 and "|cff61e69b" or r.pct<0 and "|cffff6d63" or "|cffbcb7a4") or "|cff918a78"
  -- The game font lacks the Unicode triangle glyphs. Use tiny RGBA
  -- addon textures (the same inline icon mechanism as the coin icons).
  local arrow=r.pct and (r.pct>0 and "|TInterface\\AddOns\\PartyLedger\\Media\\TickerUp:12:12|t " or r.pct<0 and "|TInterface\\AddOns\\PartyLedger\\Media\\TickerDown:12:12|t " or "") or ""
  return "|cffe8c47a"..r.name:upper()..(r.age and r.age>1 and "*" or "").."|r  "..coins(r.price,10).."  "..arrow..tint..pctText(r.pct).."|r"
end
local function newTickerCard(i)
  local c=CreateFrame("Frame",nil,tapeChild)
  c.label=font(c,12,colors.white); c.label:SetAllPoints()
  c:EnableMouse(true)
  c:SetScript("OnEnter",function(self)
    local r=self.row
    if not r or not GameTooltip then return end
    GameTooltip:SetOwner(self,"ANCHOR_CURSOR"); GameTooltip:ClearLines()
    GameTooltip:AddLine(r.name,.91,.74,.43)
    GameTooltip:AddDoubleLine("Last scanned unit price",coins(r.price))
    GameTooltip:AddLine(r.age~=nil and ("Price age: "..r.age.." day(s)") or "Price age unavailable",.76,.72,.62)
    if r.prior then
      GameTooltip:AddDoubleLine("Prior recorded day low",coins(r.prior))
      GameTooltip:AddLine("Compared to the previous recorded day ("..r.gap.." day gap).",.76,.72,.62)
      GameTooltip:AddDoubleLine("Price change",pctText(r.pct),.76,.72,.62,rgba(changeColor(r.pct)))
    else GameTooltip:AddLine("No comparable earlier daily low.",.76,.72,.62) end
    GameTooltip:AddLine("Auctionator local cache • not live listings",.59,.55,.47)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
  tickerCards[i]=c; return c
end
local function paintQuote(i,r,x,w)
  local c=tickerCards[i] or newTickerCard(i)
  c.row=r; c.label:SetText(tickerText(r))
  position(c,tapeChild,x,0,w or 400,23)
  if not w then
    local measured=try(c.label.GetStringWidth,c.label)
    w=type(measured)=="number" and measured>0 and measured+28 or (#r.name+24)*7+24
    w=math.max(120,math.min(440,w))
    c:SetWidth(w)
  end
  c:Show(); return w
end
local function tickerPaint()
  local n=#tickerRows
  if n==0 then
    tickerStatus:SetText(tickerState=="unavailable" and "Auctionator unavailable" or "Run an Auctionator scan to populate prices")
    for _,c in ipairs(tickerCards) do c:Hide() end
    tickerOffset=0; tickerCycle=0
    tapeChild:SetWidth(tapeW); tape:SetHorizontalScroll(0)
    return
  end
  tickerStatus:SetText(CW<850 and (n.." quotes  •  Hover to pause") or ("vs prior recorded day low  •  "..n.." quotes  •  Hover to pause"))
  local widths,x={},0
  for i,r in ipairs(tickerRows) do
    widths[i]=paintQuote(i,r,x)
    x=x+widths[i]
  end
  tickerCycle=n>1 and x or 0
  -- Duplicate only enough of the head to fill a viewport after the tail,
  -- so wrapping at exactly one cycle is seamless even for short lists.
  local used=n
  if tickerCycle>0 then
    while x<tickerCycle+tapeW+1 do
      used=used+1; local j=(used-1)%n+1
      paintQuote(used,tickerRows[j],x,widths[j]); x=x+widths[j]
    end
  end
  for i=used+1,#tickerCards do tickerCards[i]:Hide() end
  tapeChild:SetWidth(math.max(x,tapeW))
  if tape.UpdateScrollChildRect then try(tape.UpdateScrollChildRect,tape) end
  tickerOffset=tickerCycle>0 and tickerOffset%tickerCycle or 0
  tape:SetHorizontalScroll(tickerOffset)
end
local function resizeTicker()
  if tapeW==CW-20 then return end
  tapeW=CW-20; financeTicker:SetWidth(CW)
  local titleW=math.min(420,math.floor(CW*.52))
  tickerTitle:SetWidth(titleW)
  tickerTitle:SetText(CW<850 and "AH  /  LAST SCANNED UNIT PRICES" or "AUCTION HOUSE   /   LAST SCANNED UNIT PRICES")
  position(tickerStatus,financeTicker,titleW+10,2,CW-titleW-20,14)
  tape:SetWidth(tapeW); tickerPaint()
end
local function tickerRead()
  local t=PL.Clock()
  if tickerAt and t-tickerAt<12 then return end
  tickerAt=t
  local rows,state=PL.MarketQuotes()
  local changed=state~=tickerState or #rows~=#tickerRows
  if not changed then
    for i,r in ipairs(rows) do
      local old=tickerRows[i]
      if r.id~=old.id or r.price~=old.price or r.age~=old.age or r.prior~=old.prior or r.gap~=old.gap then changed=true; break end
    end
  end
  if changed then tickerRows,tickerState=rows,state; tickerPaint() end
end
financeTicker:SetScript("OnUpdate",function(self,dt)
  if not self:IsVisible() or try(self.IsMouseOver,self) then return end
  tickerRead()
  if tickerCycle>0 then
    tickerOffset=(tickerOffset+math.min(dt,.15)*60)%tickerCycle
    tape:SetHorizontalScroll(tickerOffset)
  end
end)
local function financePage(entries)
  resizeTicker(); tickerRead(); financeTicker:Show()
  local now=math.floor(PL.Now())
  local from=now-financeDays*86400
  if financeDays==0 then
    from=now-86400
    for _,e in ipairs(entries) do
      local r=PL.FinanceFor(e.d,0,now)
      if r.points[1] then from=math.min(from,r.points[1][1]) end
      if r.legacy then from=math.min(from,r.legacy[1]) end
    end
  end
  local rows,total,net,earned,spent,knownCount,richest,max={},0,0,0,0,0,nil,0
  local anyNet,partial,earliest,latest=false,false,nil,nil
  local function observe(p)
    if not p or p[1]<from or p[1]>now then return end
    earliest=math.min(earliest or p[1],p[1]); latest=math.max(latest or p[1],p[1]); max=math.max(max,p[2])
  end
  for _,e in ipairs(entries) do
    local f=PL.FinanceFor(e.d,from,now)
    f.key=e.key; f.name=displayName(e.d); f.color=financeColor(e.key); f.pct=returnPct(f)
    if f.balance~=nil then total=total+f.balance; knownCount=knownCount+1; if not richest or f.balance>richest.balance then richest=f end end
    if f.net~=nil then anyNet=true; net=net+f.net; earned=earned+(f.earned or 0); spent=spent+(f.spent or 0) else partial=true end
    if f.partial then partial=true end
    if not financeHidden[e.key] then
      for _,p in ipairs(f.points) do observe(p) end
      observe(f.legacy); observe(f.latest)
    end
    rows[#rows+1]=f
  end
  local compact=CW<850
  local metricCols=compact and 2 or 4
  local mw=(CW-(metricCols-1)*10)/metricCols
  local panelY=55+math.ceil(4/metricCols)*92
  local function metric(i,k,v,sub,tint,accent)
    local p=rect(canvas,((i-1)%metricCols)*(mw+10),53+math.floor((i-1)/metricCols)*92,mw,82,market.card); edge(p,market.border)
    rect(p,0,0,mw,2,accent or colors.gold)
    label(p,12,9,mw-24,17,k,10,colors.muted)
    label(p,12,28,mw-24,28,v,20,tint or colors.gold)
    label(p,12,58,mw-24,16,sub or "",10,colors.dim)
  end
  metric(1,"GROUP GOLD",knownCount>0 and coins(total,12) or "—",knownCount.."/"..#rows.." wallets available")
  metric(2,"NET WALLET FLOW",anyNet and signed(net,12) or "—",partial and "Partial • tracked only" or "Selected period",changeColor(anyNet and net or nil),changeColor(anyNet and net or nil))
  metric(3,"GOLD MOVEMENT",anyNet and coins(earned+spent,12) or "—",anyNet and ("In "..quote(earned).."g  /  Out "..quote(spent).."g") or "No tracked changes",colors.gold)
  metric(4,"TOP HOLDER",richest and coins(richest.balance,12) or "—",richest and richest.name or "No balance yet",richest and richest.color or colors.gold,richest and richest.color or colors.gold)
  local railW=compact and CW-24 or 226
  local plotW=compact and CW-24 or CW-railW-30
  local plotH=math.max(240,math.min(420,math.floor(scroll:GetHeight()*.43)))
  local rangeY=compact and 48 or 12
  local graphY=compact and 86 or 58
  local captionY=graphY+plotH+2
  local railCols=compact and math.max(1,math.min(3,math.floor((railW-10)/215))) or 1
  local railRows=math.max(1,math.ceil(#rows/railCols))
  local railY=compact and captionY+25 or 53
  local railH=43+railRows*47+8
  local panelH=math.max(captionY+28,railY+railH+11)
  local panel=rect(canvas,0,panelY,CW,panelH,market.bg); edge(panel,market.border)
  label(panel,13,8,compact and CW-26 or CW-500,31,"Gold Exchange",20,colors.gold)
  label(panel,14,compact and 33 or 37,315,16,"WALLET BALANCES  /  GOLD",10,colors.dim)
  local rangeX=compact and 13 or CW-486
  for i,days in ipairs({1,7,14,30,0}) do
    local d=days; local b=action(panel,rangeX+(i-1)*74,rangeY,70,25,d==0 and "All time" or d==1 and "24 hours" or d.." days",function() financeDays=d; financeSalePage=1; dirty=true; render() end)
    if financeDays==d then fill(b,{.29,.23,.12,1}); edge(b,colors.gold); b.label:SetTextColor(rgba(colors.gold)) else edge(b,market.border) end
  end
  local fit=action(panel,CW-106,rangeY,93,25,financeFit and "Fit data: ON" or "Fit data: OFF",function() financeFit=not financeFit; dirty=true; render() end)
  edge(fit,financeFit and colors.gold or market.border); fit.label:SetTextColor(rgba(financeFit and colors.gold or colors.muted))
  -- Fit to actual timestamps in the selected range, never stretch a single
  -- observation into an invented line or imply missing history is zero.
  local graphFrom,graphTo=from,now
  if financeFit and earliest and latest then
    local pad=math.max(1800,math.floor((latest-earliest)*.045))
    graphFrom=math.max(from,earliest-pad); graphTo=math.min(now,latest+pad)
    if graphTo-graphFrom<1800 then graphFrom=math.max(from,graphTo-1800) end
  end
  if graphTo<=graphFrom then graphFrom=graphTo-1 end
  position(financeGraph,panel,12,graphY,plotW,plotH); financeGraph:Show()
  fill(financeGraph,market.bg); graphClear(); lineUsed=0
  local left,right,top,bottom=10,plotW-62,12,plotH-28
  local step=10000
  if max>0 then
    local raw=max/5; local pow=10^math.floor(math.log(raw)/math.log(10)); local n=raw/pow
    step=math.max(100,(n<=1 and 1 or n<=2 and 2 or n<=5 and 5 or 10)*pow)
  end
  local ceiling=math.max(step,math.ceil(max/step)*step)
  local function xx(t) return left+math.max(0,math.min(1,(t-graphFrom)/math.max(1,graphTo-graphFrom)))*(right-left) end
  local function yy(v) return bottom-math.max(0,math.min(1,v/ceiling))*(bottom-top) end
  local ticks=math.max(3,math.min(6,math.floor((right-left)/104)))
  for i=0,ticks do
    local x=left+(right-left)*i/ticks
    rect(financeGraph,x,top,1,bottom-top,market.grid)
    local span=graphTo-graphFrom
    local stamp=math.floor(graphFrom+i*span/ticks)
    local width=100
    label(financeGraph,math.max(0,math.min(plotW-width,x-width/2)),bottom+5,width,17,graphDate(stamp,span),10,colors.muted,"CENTER")
  end
  for v=0,ceiling,step do
    local y=yy(v); rect(financeGraph,left,y,right-left,1,market.grid)
    label(financeGraph,right+7,y-8,plotW-right-9,16,coins(v,8),10,colors.muted,"RIGHT")
  end
  local shown=0
  for _,r in ipairs(rows) do
    if not financeHidden[r.key] then
      local pts=r.points
      local stride=math.max(1,math.ceil(#pts/150))
      local prev
      for i,p in ipairs(pts) do
        if p[1]>=graphFrom and p[1]<=graphTo and (i==1 or i==#pts or i%stride==0) then
          local x,y=xx(p[1]),yy(p[2])
          if prev then graphLine(prev[1],prev[2],x,y,r.color) else graphDot(x,y,r.color,4) end
          prev={x,y}
        end
      end
      if prev then graphDot(prev[1],prev[2],r.color,7); shown=shown+1 end
      for _,p in pairs({r.legacy,r.latest}) do
        if p and p[1]>=graphFrom and p[1]<=graphTo then
          graphDot(xx(p[1]),yy(p[2]),r.color,8); graphDot(xx(p[1]),yy(p[2]),market.bg,4); shown=shown+1
        end
      end
    end
  end
  financeDraw={rows=rows,left=left,right=right,top=top,bottom=bottom,from=graphFrom,now=graphTo}
  if shown==0 then label(financeGraph,left,top,right-left,bottom-top,"No recorded balances for visible players.",13,colors.dim,"CENTER") end
  local railX=compact and 12 or CW-railW-9
  local rail=rect(panel,railX,railY,railW,panelH-railY-11,market.card); edge(rail,market.border)
  label(rail,10,7,railW-20,18,"MARKET WATCH",11,colors.gold)
  label(rail,10,25,railW-20,15,"Gold  •  Tracked change",10,colors.dim)
  for i,r in ipairs(rows) do
    local key=r.key; local hidden=financeHidden[key]
    local rw=(railW-10)/railCols
    local b=action(rail,5+((i-1)%railCols)*rw,43+math.floor((i-1)/railCols)*47,rw-3,44,"",function() financeHidden[key]=not financeHidden[key]; dirty=true; render() end)
    fill(b,i%2==1 and market.row or market.rowAlt)
    rect(b,0,0,3,44,hidden and colors.dim or r.color)
    label(b,9,3,rw-24,17,(hidden and "+ " or "− ")..r.name,11,hidden and colors.dim or r.color)
    label(b,9,22,88,17,r.balance and quote(r.balance).."g" or "—",13,hidden and colors.dim or colors.white)
    label(b,95,22,rw-107,17,signed(r.net,8),11,hidden and colors.dim or changeColor(r.net),"RIGHT")
  end
  if #rows==0 then label(rail,10,47,railW-20,27,"No wallets yet",11,colors.dim) end
  label(panel,14,captionY,plotW,17,"Hover for recorded values  •  Hollow = cached  •  Click a name to toggle",10,colors.muted)
  local y=panelY+panelH+12
  local sales,sellers=PL.AuctionSalesLog(members(true),financeDays==0 and 0 or from,now)
  label(canvas,0,y,CW-188,27,"Auction House Sales",18,colors.gold); action(canvas,CW-180,y,180,27,"Dungeon reports",function() local runs=PL.DungeonHistory(members(true)); if runs[1] then PL.SelectDungeonReport(runs[1].base) end; switch("Dungeons") end); y=y+30
  y=y+wrapped(canvas,4,y,CW-8,"Confirmed AH payout mail • includes returned deposit, after AH fees • may not be collected yet. Last 100 sales per character; selected period uses first seen time.",11,colors.muted)+8
  local sellerW=math.max(170,CW*.48)
  for i,r in ipairs(sellers) do
    local p=rect(canvas,0,y,CW,27,i%2==1 and market.row or market.rowAlt)
    label(p,8,0,sellerW-16,27,displayName(r.d),12,ccolor(r.d))
    label(p,sellerW,0,CW-sellerW-125,27,r.known and (r.count.." sales recorded") or "Awaiting sync",11,colors.dim)
    label(p,CW-124,0,116,27,r.known and coins(r.payout,10) or "—",12,colors.gold,"RIGHT")
    y=y+29
  end
  local nameW=math.max(135,CW*.25)
  local timeW=110
  local payoutW=130
  local itemW=CW-nameW-timeW-payoutW
  local h=rect(canvas,0,y+5,CW,25,market.card); edge(h,market.border)
  label(h,8,0,nameW-12,25,"Seller",11,colors.muted)
  label(h,nameW+3,0,itemW-6,25,"Item sold",11,colors.muted)
  label(h,nameW+itemW,0,timeW,25,"First seen",11,colors.muted)
  label(h,CW-payoutW,0,payoutW-8,25,"AH payout",11,colors.muted,"RIGHT"); y=y+32
  local pageSize=15
  local pages=math.max(1,math.ceil(#sales/pageSize))
  financeSalePage=math.max(1,math.min(pages,financeSalePage))
  local first=(financeSalePage-1)*pageSize+1
  local last=math.min(#sales,financeSalePage*pageSize)
  for i=first,last do
    local sale=sales[i]; local r=sale.record
    local p=rect(canvas,0,y,CW,28,i%2==1 and market.row or market.rowAlt)
    label(p,8,0,nameW-12,28,displayName(sale.d),12,ccolor(sale.d))
    label(p,nameW+3,0,itemW-6,28,(r.quantity and (r.quantity.."x ") or "")..text(r.item,150),12,colors.white)
    label(p,nameW+itemW,0,timeW,28,graphStamp(r.at),10,colors.dim)
    label(p,CW-payoutW,0,payoutW-8,28,coins(r.payout,10),12,market.up,"RIGHT"); y=y+30
  end
  if #sales==0 then
    y=y+wrapped(canvas,4,y,CW-8,"No sales seen in this period. Open your mailbox to record completed auction payouts; group members need the updated addon.",12,colors.dim)+12
  elseif pages>1 then
    label(canvas,4,y,CW-220,26,"Showing "..first.."–"..last.." of "..#sales.." recorded sales",11,colors.dim)
    if financeSalePage>1 then action(canvas,CW-210,y,100,25,"Previous",function() financeSalePage=financeSalePage-1; render() end) end
    if financeSalePage<pages then action(canvas,CW-104,y,100,25,"Next",function() financeSalePage=financeSalePage+1; render() end) end
    y=y+30
  end
  y=y+18
  label(canvas,0,y,math.min(340,CW-360),27,"Market ledger",18,colors.gold)
  local repair=PL.FinanceRepairCandidate()
  if repair then
    label(canvas,CW-350,y,155,27,partial and "* Partial history" or "Selected period",11,colors.dim,"RIGHT")
    action(canvas,CW-187,y,187,25,repair.kind=="legacy" and "Review cached zero" or "Correct false zero",function()
      local detail=repair.kind=="legacy" and ("Discard cached zero at "..graphStamp(repair.from).."? Only if it was incorrect.")
        or ("Remove the zero at "..graphStamp(repair.from).." and its matching "..quote(repair.amount).."g false drop/recovery?")
      prompt("Correct wallet history",detail.." Type FIX to confirm; original kept locally.","",function(v)
        if v~="FIX" then return false,"Type FIX to confirm only if this entry is wrong." end
        return PL.RepairFinance(repair)
      end)
    end)
  else label(canvas,340,y,CW-340,27,partial and "* Partial history • tracked period" or "Selected period",11,colors.dim,"RIGHT") end
  y=y+31
  -- Rank by the most recently observed balance, without disturbing chart
  -- colors or visibility. Percentages describe reconciled tracked change.
  local ranked={}
  for _,r in ipairs(rows) do ranked[#ranked+1]=r end
  table.sort(ranked,function(a,b)
    if a.balance==b.balance then return a.name<b.name end
    if a.balance==nil then return false elseif b.balance==nil then return true end
    return a.balance>b.balance
  end)
  local rankW=math.min(45,CW*.055)
  local playerW=math.max(126,CW*.205)
  local remaining=CW-rankW-playerW
  local widths={rankW,playerW,remaining*.21,remaining*.19,remaining*.19,remaining*.22,remaining*.19}
  local titles={"#","Player","Balance","Inflow","Outflow","Net flow","Change %"}
  local align={"CENTER","LEFT","RIGHT","RIGHT","RIGHT","RIGHT","RIGHT"}
  local head=rect(canvas,0,y,CW,25,market.card); edge(head,market.border)
  local cx=0
  for i,w in ipairs(widths) do label(head,cx+4,0,w-8,25,titles[i],11,colors.muted,align[i]); cx=cx+w end
  y=y+27
  for i,r in ipairs(ranked) do
    local p=rect(canvas,0,y,CW,30,i%2==1 and market.row or market.rowAlt)
    rect(p,0,0,3,30,r.color)
    local values={r.balance~=nil and tostring(i) or "—",r.name..(r.partial and " *" or ""),r.balance~=nil and coins(r.balance,10) or "—",r.earned~=nil and ("+"..coins(r.earned,10)) or "—",r.spent~=nil and ("-"..coins(r.spent,10)) or "—",signed(r.net,10),pctText(r.pct)}
    local tints={colors.dim,r.color,colors.gold,market.up,market.down,changeColor(r.net),changeColor(r.pct)}
    local x=0
    for j,w in ipairs(widths) do
      label(p,x+4,0,w-8,30,values[j],j==1 and 11 or 12,tints[j],align[j])
      x=x+w
    end
    y=y+32
  end
  y=y+wrapped(canvas,4,y+5,CW-8,"* Partial history. Inflow/outflow includes transfers, not profit. Change % requires a nonzero tracked starting balance and a reconciled ending balance. Cached snapshots remain isolated; fit data only changes the chart view.",11,colors.dim)
  return y+28
end
local function clearFinanceHover()
  crossV:Hide(); crossH:Hide()
  if GameTooltip then GameTooltip:Hide() end
end
financeGraph:EnableMouse(true)
financeGraph:SetScript("OnLeave",clearFinanceHover)
financeGraph:SetScript("OnHide",function() crossV:Hide(); crossH:Hide(); if financeDraw and GameTooltip and try(financeGraph.IsMouseOver,financeGraph) then GameTooltip:Hide() end end)
financeGraph:SetScript("OnUpdate",function(self,dt)
  if not financeDraw or not GameTooltip or not try(self.IsMouseOver,self) then return end
  financeHoverAt=financeHoverAt+dt; if financeHoverAt<.08 then return end; financeHoverAt=0
  local cx,cy=GetCursorPosition()
  local l,topp=self:GetLeft(),self:GetTop()
  local scale=self:GetEffectiveScale() or 1
  if not cx or not cy or not l or not topp or scale<=0 then return end
  local g=financeDraw; local x,y=cx/scale-l,topp-cy/scale
  if x<g.left or x>g.right or y<g.top or y>g.bottom then clearFinanceHover(); return end
  position(crossV,self,x,g.top,1,g.bottom-g.top); crossV:Show()
  position(crossH,self,g.left,y,g.right-g.left,1); crossH:Show()
  local t=g.from+(x-g.left)/(g.right-g.left)*(g.now-g.from)
  GameTooltip:SetOwner(self,"ANCHOR_CURSOR")
  GameTooltip:ClearLines(); GameTooltip:AddLine("Gold Exchange  •  "..graphStamp(math.floor(t)),.91,.74,.43)
  for _,r in ipairs(g.rows) do
    if not financeHidden[r.key] then
      local best
      for _,p in ipairs(r.points) do if p[1]>=g.from and p[1]<=g.now and (not best or math.abs(p[1]-t)<math.abs(best[1]-t)) then best=p end end
      for _,p in pairs({r.legacy,r.latest}) do if p and p[1]>=g.from and p[1]<=g.now and (not best or math.abs(p[1]-t)<math.abs(best[1]-t)) then best=p end end
      if best then GameTooltip:AddDoubleLine(r.name.."  "..graphStamp(best[1])..((best==r.legacy or best==r.latest) and " (cached)" or ""),coins(best[2]),rgba(r.color))
      else GameTooltip:AddLine(r.name..": no record in period",.59,.55,.47) end
    end
  end
  GameTooltip:Show()
end)

-- Feedback form stays outside the recycled render pool so typing cannot be lost
-- during a live sync. Reports are never sent to public chat.
local reportKind="Bug"
local feedbackMessage=""
local feedbackSuccess=true
local function feedbackPage()
  local db=PL.Init(); local g=db.group
  action(canvas,0,0,155,28,"Back to Settings",function() switch("Settings") end)
  label(canvas,0,36,CW,32,"Submit bug / suggestion",21,colors.gold)
  label(canvas,0,72,CW,28,g and ("Reports are sent privately to group owner "..text(g.owner)..". If offline, they remain queued.") or "No private group: reports save locally for copying.",13,colors.muted)
  label(canvas,0,105,125,29,"Report type",14,colors.white)
  local a=action(canvas,130,105,135,30,"Bug report",function() reportKind="Bug"; dirty=true; render() end)
  local b=action(canvas,273,105,135,30,"Suggestion",function() reportKind="Suggestion"; dirty=true; render() end)
  fill(reportKind=="Bug" and a or b,{.32,.24,.12,1})
  label(canvas,0,143,CW,23,"Click inside the box to describe the issue or idea (850 characters).",13,colors.muted)
  -- Never move, hide, or recreate the input during a background repaint.
  if not feedbackInput:IsShown() then feedbackInput:Show() end
  action(canvas,0,342,190,32,"Submit report",function()
    local ok,m=PL.SubmitFeedback(reportKind,feedbackEdit:GetText())
    feedbackMessage=m; feedbackSuccess=ok==true
    if ok then feedbackEdit:SetText(""); feedbackEdit:ClearFocus() end
    dirty=true; render()
    if not ok then feedbackEdit:SetFocus() end
  end)
  label(canvas,206,342,CW-206,32,text(feedbackMessage,250),12,feedbackSuccess and colors.green or {.92,.46,.43})
  label(canvas,0,386,CW,27,"Saved reports / owner inbox",18,colors.gold)
  local y=419
  local list=PL.FeedbackList()
  if #list==0 then label(canvas,0,y,CW,32,"No submissions yet.",13,colors.dim); y=y+38 end
  for _,r in ipairs(list) do
    local report=r
    local p=rect(canvas,0,y,CW,84,colors.card); edge(p,colors.border)
    label(p,12,3,CW-218,24,text(r.kind).." • "..text(r.sender).." • "..text(r.status),14,r.status=="Queued" and colors.gold or colors.green)
    label(p,12,30,CW-220,20,text(r.body,145),12,colors.white)
    label(p,12,54,CW-220,20,graphStamp(tonumber(r.at) or 0).." • v"..text(r.version),11,colors.dim)
    action(p,CW-196,8,185,30,"View / copy report",function()
      if not feedbackCopy then
        feedbackCopy=CreateFrame("Frame",nil,root); feedbackCopy:SetSize(680,300); feedbackCopy:SetPoint("CENTER",root); feedbackCopy:SetFrameStrata("FULLSCREEN_DIALOG"); fill(feedbackCopy,colors.side); nativeFrame(feedbackCopy,true)
        local h=font(feedbackCopy,16,colors.gold); position(h,feedbackCopy,14,8,650,28); h:SetText("Copy report (Ctrl+C)")
        feedbackCopy.edit=CreateFrame("EditBox",nil,feedbackCopy,"InputBoxTemplate"); position(feedbackCopy.edit,feedbackCopy,18,45,644,189)
        feedbackCopy:EnableMouse(true)
        feedbackCopy.edit:EnableMouse(true); feedbackCopy.edit:SetFrameLevel(feedbackCopy:GetFrameLevel()+6)
        feedbackCopy.edit:SetFontObject("ChatFontNormal"); feedbackCopy.edit:SetTextColor(rgba(colors.white)); feedbackCopy.edit:SetMultiLine(true); feedbackCopy.edit:SetAutoFocus(false); feedbackCopy.edit:SetMaxLetters(1200)
        local close=button(feedbackCopy,512,252,150,30,"Close",function() feedbackCopy.edit:ClearFocus(); feedbackCopy:Hide() end,colors.dark)
        feedbackCopy.edit:SetScript("OnEscapePressed",function() feedbackCopy.edit:ClearFocus(); feedbackCopy:Hide() end)
      end
      feedbackCopy.edit:SetText(PL.FeedbackText(report)); feedbackCopy:Show(); feedbackCopy.edit:SetFocus(); feedbackCopy.edit:HighlightText()
    end)
    action(p,CW-196,44,185,29,"Delete local copy",function() prompt("Delete report","Delete this local copy? Type DELETE.","",function(v) if v~="DELETE" then return false,"Type DELETE" end; PL.DeleteFeedback(report); return true,"Local report deleted." end) end)
    y=y+89
  end
  return y+12
end

local function raresPage()
  local rows=PL.RareLog(members(true))
  local y=0
  label(canvas,0,y,CW,30,"Rare kill log",21,colors.gold); y=y+38
  y=y+wrapped(canvas,0,y,CW,"Each credited character earned XP for that rare. The same kill is combined across synced members. No XP means no credit.",13,colors.muted)+10
  if #rows==0 then
    label(canvas,0,y,CW,34,"No XP-confirmed rare kills recorded yet.",15,colors.dim)
    return y+48
  end
  local count=math.min(60,#rows)
  label(canvas,0,y,CW,26,tostring(#rows).." recorded rare kills  •  Showing newest "..count,13,colors.white); y=y+34
  for i=1,count do
    local row=rows[i]
    local h=64+#row.players*26
    local card=rect(canvas,0,y,CW,h,colors.card); edge(card,colors.border)
    label(card,12,4,CW-220,28,text(row.name,100),17,colors.gold)
    label(card,CW-202,4,190,28,graphStamp(row.at),12,colors.muted,"RIGHT")
    label(card,12,31,CW-24,24,text(row.zone,100).."  •  "..(row.rarity=="rareelite" and "Rare elite" or "Rare"),12,colors.muted)
    for j,member in ipairs(row.players) do
      local yy=58+(j-1)*26
      label(card,12,yy,CW-205,23,displayName({name=member.name}),14,colors.white)
      label(card,CW-190,yy,178,23,"+"..tostring(member.xp).." XP",13,colors.green,"RIGHT")
    end
    y=y+h+8
  end
  return y
end
local function settingsExtras(y)
  local db=PL.Init(); local d=PL.CommDiagnostics()
  y=y+22
  label(canvas,0,y,CW,30,"Connection",21,colors.gold); y=y+38
  label(canvas,0,y,CW,24,"PartyAtlas "..PL.VERSION.."  •  Your name: "..text(d.self or PL.UnitFullName("player")),13,colors.white); y=y+27
  label(canvas,0,y,CW,24,"Prefix registration: "..text(d.registered).."  •  Outgoing restricted: "..text(d.restricted or "unknown"),13,colors.muted); y=y+27
  label(canvas,0,y,CW,24,"Last send: "..text(d.lastSend,110),13,colors.muted); y=y+27
  label(canvas,0,y,CW,24,"Received: "..tostring(d.rx or 0).."  •  Last message: "..text(d.lastReceive,100),13,colors.muted); y=y+32
  label(canvas,0,y,CW,24,"Chat filter: "..text(d.chatFilter or "Pending").." • Normal notices stay inside PartyAtlas",12,colors.muted); y=y+28
  if PL.UpdateNotice() then y=y+wrapped(canvas,0,y,CW,PL.UpdateNotice(),13,colors.gold)+6 end
  if PL.NoticeText() then y=y+wrapped(canvas,0,y,CW,text(PL.NoticeText(),500),12,colors.gold)+6 end
  if PL.MinimapDiagnostic then y=y+wrapped(canvas,0,y,CW,text(PL.MinimapDiagnostic,1200),12,colors.muted)+6 end
  label(canvas,0,y,CW,30,"Minimap addon manager",21,colors.gold); y=y+38
  action(canvas,0,y,240,32,db.minimapCollector and "Addon manager: ON" or "Addon manager: OFF",function() PL.SetMinimapCollector(not db.minimapCollector); render() end)
  label(canvas,255,y,CW-255,32,"Right-click PartyAtlas minimap button to open collected addons.",13,colors.muted); y=y+44
  action(canvas,0,y,150,26,"Rescan buttons",function() PL.SetMinimapCollector(db.minimapCollector == true) end); y=y+32
  label(canvas,0,y,CW,24,"Experimental: compatible addon buttons only; changes deferred during combat.",12,colors.muted); y=y+36
  local enabled=PL.SecretSummonEnabled()
  local secret=action(canvas,0,y,200,32,"Zaks Secret Button",function() PL.SetSecretSummon(not PL.SecretSummonEnabled()); render() end)
  if enabled then fill(secret,{.22,.31,.15,1}) end
  label(canvas,212,y,CW-212,32,enabled and "ON" or "OFF",13,enabled and colors.green or colors.muted); y=y+42
  return y+20
end
local function settingsPage()
  local db=PL.Init(); local g=db.group; local y=0
  label(canvas,0,y,CW-265,30,"Group management",21,colors.gold)
  action(canvas,CW-255,y,250,30,"Submit bug / suggestion",function() switch("Feedback") end); y=y+38
  if not g then
    label(canvas,0,y,CW,30,"Create a private group or accept an invitation. WoW party membership is ignored.",14,colors.muted); y=y+38
    action(canvas,0,y,200,32,"Create group",function() prompt("Create group","Name your private adventuring group.","",PL.CreateGroup) end); y=y+45
    label(canvas,0,y,CW,25,"Invitations",17,colors.gold); y=y+30
    if not next(db.invites or {}) then label(canvas,0,y,CW,26,"No invitations received.",13,colors.muted); y=y+30 end
    for k,i in pairs(db.invites or {}) do
      local id=k
      label(canvas,0,y,CW-240,30,text(i.name).." • "..text(i.owner),14,colors.white)
      action(canvas,CW-225,y,105,30,i.accepted and "Resend accept" or "Accept",function() PL.ShowInvitation(id) end)
      action(canvas,CW-110,y,105,30,"Decline",function() PL.DeclineInvite(id) end); y=y+36
    end
    return settingsExtras(y)
  end
  label(canvas,0,y,CW,28,text(g.name).." • Owner: "..text(g.owner),16,colors.white); y=y+32
  if PL.Can("invite") then action(canvas,0,y,150,30,"Invite player",add) end
  if PL.Can("edit") then action(canvas,160,y,150,30,"Rename group",function() prompt("Rename group","Enter the new group name.",g.name,PL.RenameGroup) end) end
  action(canvas,320,y,150,30,"Leave / disband",function() prompt("Leave group","Owner disbands the group; members leave. Type LEAVE.","",function(v) if v~="LEAVE" then return false,"Type LEAVE" end; PL.Leave(); return true end) end); y=y+44
  local states=PL.InviteStatus()
  if next(states) then
    label(canvas,0,y,CW,26,"Invitation status",17,colors.gold); y=y+30
    for _,i in pairs(states) do
      label(canvas,0,y,CW,24,text(i.name).." — "..text(i.status),13,colors.white); y=y+26
    end
    y=y+10
  end
  local memberW=math.min(330,math.floor(CW*.30))
  local propW=(CW-memberW-20)/4
  label(canvas,0,y,memberW-8,24,"Member",13,colors.muted)
  label(canvas,memberW,y,CW-memberW,24,"Permissions: Invite / Remove / Edit group",12,colors.muted); y=y+30
  for _,r in pairs(PL.Roster()) do
    local member=r.name
    label(canvas,0,y,memberW-8,30,text(member)..(PL.NameKey(member)==PL.NameKey(g.owner) and " (Owner)" or "")..(PL.PeerVersion(member) and " • "..text(PL.PeerVersion(member)) or ""),13,colors.white)
    if PL.NameKey(member)~=PL.NameKey(g.owner) then
      for i,p in ipairs({"invite","remove","edit"}) do
        local perm=p; local value=r.permissions and r.permissions[p]
        action(canvas,memberW+(i-1)*propW,y,propW-5,30,p..": "..(value and "On" or "Off"),function() local ok,msg=PL.SetPermission(member,perm,not value); PL.Notice(msg) end)
      end
      if PL.Can("remove") then action(canvas,memberW+3*propW,y,propW-5,30,"Remove member",function() prompt("Remove member","Type REMOVE to confirm.","",function(v) if v~="REMOVE" then return false,"Type REMOVE" end; return PL.RemovePeer(member) end) end) end
    end
    y=y+36
  end
  return settingsExtras(y)
end
render=function()
  if not root:IsShown() then return end
  local oldScroll=scroll:GetVerticalScroll()
  if view~="Professions" and view~="Quest log" then
    if search:HasFocus() then search:ClearFocus() end
    if search:IsShown() then search:Hide() end
  end
  wipe()
  local entries=members()
  heading:SetText(view=="Character" and "Character details" or view=="Overview" and "Party overview" or view)
  local update=PL.UpdateNotice()
  info:SetText((update and ("Update available: v"..PL.NewerVersion())) or (PL.NoticeText() and text(PL.NoticeText(),105) or (PL.SyncStatus().." • cached when offline")))
  info:SetTextColor(rgba(update and colors.gold or colors.muted))
  for name,b in pairs(nav) do local active=name==view or (view=="Feedback" and name=="Settings"); fill(b,active and {.32,.24,.12,1} or colors.dark); edge(b,active and colors.gold or colors.border); b.pltext:SetTextColor(rgba(active and colors.gold or colors.white)); b.plskin:SetVertexColor(active and 1 or .38,active and .82 or .32,active and .55 or .26,active and 1 or .42) end
  for i,b in ipairs(sidebarMembers) do
    local entry=entries[i]
    if entry then
      b:Show(); b.pltext:SetText(displayName(entry.d)); b.pltext:SetTextColor(rgba(ccolor(entry.d)))
      local k=entry.key; b:SetScript("OnClick",function() switch("Character",k) end)
    else b:Hide() end
  end
  local rosterHeight=math.max(1,math.min(#entries,#sidebarMembers)*34)
  rosterCanvas:SetHeight(math.max(rosterScroll:GetHeight(),rosterHeight))
  local rosterRange=math.max(0,rosterHeight-rosterScroll:GetHeight())
  rosterSlider:SetMinMaxValues(0,rosterRange)
  if rosterRange>0 then rosterSlider:Show() else rosterSlider:Hide() end
  rosterScroll:SetVerticalScroll(math.min(rosterScroll:GetVerticalScroll(),rosterRange))
  partyButton.pltext:SetText(PL.Init().group and "Group settings" or "Create / join group")
  local height=0
  if view=="Settings" then height=settingsPage()
  elseif view=="Feedback" then height=feedbackPage()
  elseif view=="Finances" then height=financePage(entries)
  elseif view=="Rares" then height=raresPage()
  elseif view=="Dungeons" then height=PL.DrawDungeons({canvas=canvas,width=CW,colors=colors,label=label,rect=rect,edge=edge,action=action,wrapped=wrapped,fill=fill,prompt=prompt,render=render,displayName=displayName,switch=switch,scroll=scroll},members(true))
  elseif view=="Alts" then
    local main
    for _,e in ipairs(entries) do if e.key==selection then main=e end end
    local y=0; local n=0; local cols=rosterColumns(); local w=(CW-(cols-1)*12)/cols
    if main then for _,alt in pairs(PL.AltNames(main.d.name)) do
      for _,e in ipairs(members(true)) do if PL.SameName(e.d.name,alt) then card(canvas,(n%cols)*(w+12),math.floor(n/cols)*(CARDH+12),w,e); n=n+1 end end
    end end
    height=math.ceil(n/cols)*(CARDH+12)
  elseif view=="Character" then
    local selected
    for _,e in ipairs(members(true)) do if e.key==selection then selected=e; break end end
    if selected then height=detail(selected) else view="Overview"; selection=nil; return render() end
  elseif view=="Professions" then
    if selection then for _,e in ipairs(members(true)) do if e.key==selection and not PL.Visible(e.d.name,false) then professionAlts=true end end end
    height=listPage(members(professionAlts))
  elseif view=="Quest log" then height=listPage(members(true))
  else
    local y=0
    if view=="Overview" then summary(entries); y=94; label(canvas,0,y,CW,26,"Party roster",18,colors.white); y=y+33 end
    if #entries==0 then label(canvas,0,y,CW,40,"Waiting for character data. Use Refresh / sync or add a member.",15,colors.muted); height=y+55
    else
      local cols=rosterColumns(); local w=(CW-(cols-1)*12)/cols
      for i,e in ipairs(entries) do card(canvas,((i-1)%cols)*(w+12),y+math.floor((i-1)/cols)*(CARDH+12),w,e) end
      height=y+math.ceil(#entries/cols)*(CARDH+12)
    end
  end
  canvas:SetHeight(math.max(scroll:GetHeight(),height+5))
  slider:SetMinMaxValues(0,math.max(0,canvas:GetHeight()-scroll:GetHeight()))
  scroll:SetVerticalScroll(math.min(oldScroll,math.max(0,canvas:GetHeight()-scroll:GetHeight())))
  dirty=false
end
local invitePopup,inviteId
local dismissedInvites={}
function PL.ShowInvitation(id)
  local i=PL.Init().invites[id]
  if not i or PL.Init().group or try(InCombatLockdown) then return end
  if not invitePopup then
    local f=CreateFrame("Frame","PartyAtlasInvitePopup",UIParent)
    f:SetSize(520,200); f:SetPoint("CENTER"); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true)
    fill(f,colors.side); nativeFrame(f,true)
    local title=font(f,19,colors.gold,"CENTER"); position(title,f,18,12,484,30); title:SetText("PartyAtlas invitation")
    f.message=font(f,15,colors.white,"CENTER"); position(f.message,f,20,49,480,50)
    local help=font(f,12,colors.muted,"CENTER"); position(help,f,20,102,480,44)
    help:SetText("Joining shares your character data, gold history, equipment, recipes, quests, playtime, loot and alts with group members.")
    f.accept=button(f,28,158,145,30,"Accept",function()
      local ok,msg=PL.AcceptInvite(inviteId); PL.Notice(msg); if ok then f:Hide() end
    end,colors.card)
    button(f,187,158,145,30,"Decline",function() PL.DeclineInvite(inviteId); f:Hide() end,colors.dark)
    button(f,346,158,145,30,"Later",function()
      local i=PL.Init().invites[inviteId]; if i then dismissedInvites[inviteId]=i.nonce end
      f:Hide()
    end,colors.dark)
    f:Hide(); invitePopup=f
  end
  inviteId=id
  invitePopup.message:SetText(text(i.owner,80).." invites you to join "..text(i.name,50)..".")
  invitePopup.accept.pltext:SetText(i.accepted and "Resend accept" or "Accept")
  invitePopup:Show()
end
function PL.OnInvite(id) if not invitePopup or not invitePopup:IsShown() then PL.ShowInvitation(id) end end
function PL.OnData() dirty=true; if PL.UpdateIndicator then PL.UpdateIndicator() end end
local timer=CreateFrame("Frame")
for _,event in ipairs({"GROUP_ROSTER_UPDATE","PARTY_MEMBERS_CHANGED","RAID_ROSTER_UPDATE","PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED","UNIT_MODEL_CHANGED","UNIT_PORTRAIT_UPDATE","UNIT_CONNECTION","UNIT_NAME_UPDATE","NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","PLAYER_ENTERING_WORLD","DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED"}) do pcall(timer.RegisterEvent,timer,event) end
timer:SetScript("OnEvent",function(_,event)
  if (event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED") and root:IsShown() then
    finishResize(); setSavedWindowSize()
  end
  if root:IsShown() and (view=="Overview" or view=="Character" or view=="Alts") then dirty=true end
end)
local t=0
local modelPoll=0
timer:SetScript("OnUpdate",function(_,dt)
  t=t+dt; modelPoll=modelPoll+dt
  if t<.7 then return end; t=0
  local db=PL.Init()
  if db.group then if invitePopup then invitePopup:Hide() end
  elseif not try(InCombatLockdown) and (not invitePopup or not invitePopup:IsShown()) then
    for id,i in pairs(db.invites) do
      if not i.accepted and dismissedInvites[id]~=i.nonce then PL.ShowInvitation(id); break end
    end
  end
  if modelPoll>=5 then
    modelPoll=0
    if root:IsShown() and (view=="Overview" or view=="Character" or view=="Alts") then
      for _,m in pairs(modelCards) do
        if m.host:IsShown() and m.data then
          local candidate=PL.UnitFor(m.data)
          if (m.mode=="live" and candidate~=m.liveUnit) or
             (m.mode~="live" and candidate and (candidate~=m.liveFailed or PL.Clock()-(m.liveFailedAt or 0)>8)) or
             (m.mode=="fallback" and m.previewFailed and PL.Clock()-(m.previewFailedAt or 0)>60) then
            dirty=true; break
          end
        end
      end
    end
  end
  local notice=PL.LastNotice
  if notice and not PL.NoticeText() then dirty=true end
  if root:IsShown() and (dirty or PL.searchDirty or (view=="Dungeons" and not (modal and modal:IsShown()) and PL.DungeonLiveView()) or (view=="Settings" and not (modal and modal:IsShown()))) then
    PL.searchDirty=false; render()
  end
end)
local function open()
  if root:IsShown() then root:Hide(); return end
  PL.Init()
  setSavedWindowSize()
  PL.RefreshSelf(); root:Show(); render()
  if view=="Feedback" and feedbackEdit:IsVisible() then feedbackEdit:SetFocus() end
  PL.Request()
end
function PL.OpenDungeonReport(report)
  if not root:IsShown() then open() end
  if report and PL.SelectDungeonReport then PL.SelectDungeonReport(report) end
  switch("Dungeons")
end
SLASH_PARTYLEDGERWINDOW1="/pl"
SLASH_PARTYLEDGERWINDOW2="/partyledger"
SLASH_PARTYLEDGERWINDOW3="/pa"
SlashCmdList.PARTYLEDGERWINDOW=function(msg)
  msg=tostring(msg or ""):match("^%s*(.-)%s*$") or ""
  local cmd,arg=msg:match("^(%S+)%s*(.*)$")
  if cmd=="add" then local ok,m=PL.AddPeer(arg); PL.Notice(m)
  elseif cmd=="remove" then local ok,msg=PL.RemovePeer(arg); PL.Notice(msg)
  elseif cmd=="sync" then PL.RefreshSelf(); PL.Request(); PL.Notice("Sync queued.")
  elseif cmd=="settings" then if not root:IsShown() then open() end; switch("Settings")
  elseif cmd=="help" then if not root:IsShown() then open() end; PL.Notice("/pa • /pa add Name • /pa remove Name • /pa sync • /pa settings")
  else open() end
end
if Minimap then
  local m=CreateFrame("Button","PartyLedgerMinimapButton",Minimap)
  m:SetSize(30,30)
  m:SetFrameStrata("HIGH")
  m:SetFrameLevel(Minimap:GetFrameLevel()+20)
  local function place()
    local a=PL.Init().minimapAngle or 35
    m:ClearAllPoints(); m:SetPoint("CENTER",Minimap,"CENTER",math.cos(math.rad(a))*(Minimap:GetWidth()/2+5),math.sin(math.rad(a))*(Minimap:GetHeight()/2+5))
  end
  place()
  m:SetNormalTexture("Interface\\AddOns\\PartyLedger\\Media\\Compass")
  m:RegisterForDrag("LeftButton")
  m:SetScript("OnDragStart",function(self)
    self:SetScript("OnUpdate",function()
      local x,y=GetCursorPosition(); local scale=Minimap:GetEffectiveScale(); local cx,cy=Minimap:GetCenter()
      if cx and cy then PL.Init().minimapAngle=math.deg(math.atan2(y/scale-cy,x/scale-cx)); place() end
    end)
  end)
  m:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
  m:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  m:SetScript("OnClick",open)
  local badge=m:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
  badge:SetPoint("TOPRIGHT",m,"TOPRIGHT",1,3); badge:SetText("!"); badge:SetTextColor(1,.75,.12)
  function PL.UpdateIndicator() if PL.NewerVersion() then badge:Show() else badge:Hide() end end
  PL.UpdateIndicator()
  m:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_LEFT"); GameTooltip:AddLine("PartyAtlas"); GameTooltip:AddLine("Click to open the party dashboard.",1,1,1); local update=PL.UpdateNotice(); if update then GameTooltip:AddLine(update,1,.75,.15,true) end; GameTooltip:Show() end)
  m:SetScript("OnLeave",function() GameTooltip:Hide() end)
  PL.AttachMinimapCollector(m)
end
