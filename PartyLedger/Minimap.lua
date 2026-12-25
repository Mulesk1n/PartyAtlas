-- Opt-in local minimap collector. Only conventional LibDBIcon buttons are managed.
local PL=PartyLedger
local managed={}
local menu, launcher
local armed=false
local knownCustom={QuestieMinimapButton=true, AuctionatorMinimapButton=true, RareScannerMinimapButton=true, DetailsMinimapButton=true, MiniMapButtonBagButton=true, BuloLayerForeverMinimapButton=true, CheapUpgradesMinimapButton=true, DockWatchMinimapButton=true, ForeverChatMinimapButton=true, HunterAmmoForeverMinimapButton=true, WritRouteMinimapButton=true}
local function nameOf(b) return (b:GetName() or "Unnamed button"):gsub('^LibDBIcon10_',''):gsub('MinimapIcon$',''):gsub('MinimapButton$','') end
local function iconOf(b)
  local t=b.icon or b.Icon or (b.GetNormalTexture and b:GetNormalTexture())
  if t and type(t)~='string' and t.GetTexture then return t:GetTexture() end
  if type(t)=='string' then return t end
  return 'Interface\\Icons\\INV_Misc_QuestionMark'
end
local function combat() return InCombatLockdown and InCombatLockdown() end
local function restore()
  for b,s in pairs(managed) do
    b:SetAlpha(s.alpha); b:EnableMouse(s.mouse); s.proxy:Hide(); managed[b]=nil
  end
end
-- Explicit opt-in for unknown custom buttons; never collect by appearance alone.
local function customCandidates()
  local out, seen = {}, {}
  local function walk(parent, depth)
    if depth > 3 then return end
    for _, b in ipairs({parent:GetChildren()}) do
      if b ~= launcher and b ~= menu then
        local n=b:GetName()
        if n and not seen[n] and b:IsObjectType('Button') and b.Click and b:IsShown() and not (b.IsProtected and b:IsProtected()) then
          seen[n]=true; out[#out+1]=b
        end
        walk(b,depth+1)
      end
    end
  end
  walk(Minimap,1)
  if MinimapCluster then walk(MinimapCluster,1) end
  table.sort(out,function(a,b) return a:GetName()<b:GetName() end)
  return out
end
local function scan()
  if combat() or not menu then return end
  local db=PL.Init()
  if not armed or db.minimapCollector ~= true then restore(); menu:Hide(); return end
  local candidates={}
  for _,b in ipairs(customCandidates()) do
    local n=b:GetName()
    if n and not (db.minimapCustom and db.minimapCustom[n] == false) and (n:match('^LibDBIcon10_') or knownCustom[n] or (db.minimapCustom and db.minimapCustom[n] == true)) and b:IsObjectType('Button') and not (b.IsProtected and b:IsProtected()) and b:IsShown() and (managed[b] or b:GetAlpha()>0) then candidates[#candidates+1]=b end
  end
  table.sort(candidates,function(a,b) return nameOf(a):lower()<nameOf(b):lower() end)
  local seen={}
  for i,b in ipairs(candidates) do
    seen[b]=true
    local s=managed[b]
    if not s then
      local p=CreateFrame('Button',nil,menu,'UIPanelButtonTemplate')
      p:SetSize(184,25); p:RegisterForClicks('AnyUp')
      p:SetText('    '..nameOf(b)); local icon=p:CreateTexture(nil,'OVERLAY'); icon:SetSize(19,19); icon:SetPoint('LEFT',p,'LEFT',7,0); icon:SetTexture(iconOf(b))
      p:SetScript('OnClick',function(_,key) if not combat() then b:Click(key); menu:Hide() end end)
      p:SetScript('OnEnter',function(self)
        GameTooltip:SetOwner(self,'ANCHOR_LEFT'); GameTooltip:AddLine(nameOf(b)); GameTooltip:AddLine('Click to open addon; right-click if supported.',1,1,1); GameTooltip:Show()
      end)
      p:SetScript('OnLeave',function() GameTooltip:Hide() end)
      s={alpha=b:GetAlpha(),mouse=b:IsMouseEnabled(),proxy=p}; managed[b]=s
    end
    s.proxy:ClearAllPoints(); s.proxy:SetPoint('TOPLEFT',menu,'TOPLEFT',8,-30-(i-1)*27); s.proxy:Show()
    b:SetAlpha(0); b:EnableMouse(false)
  end
  for b,s in pairs(managed) do if not seen[b] then b:SetAlpha(s.alpha); b:EnableMouse(s.mouse); s.proxy:Hide(); managed[b]=nil end end
  menu:SetHeight(math.max(65,40+#candidates*27)); menu.empty:SetShown(#candidates==0)
end
function PL.SetMinimapCollector(enabled)
  armed=enabled == true
  PL.Init().minimapCollector=armed
  scan()
end
function PL.AttachMinimapCollector(button)
  launcher=button
  menu=CreateFrame('Frame','PartyAtlasMinimapMenu',UIParent)
  menu:SetSize(200,65); menu:SetPoint('TOPRIGHT',button,'TOPLEFT',-8,0); menu:SetFrameStrata('DIALOG'); menu:SetClampedToScreen(true); menu:EnableMouse(true)
  if not menu.SetBackdrop and Mixin and BackdropTemplateMixin then Mixin(menu,BackdropTemplateMixin) end
  if menu.SetBackdrop then menu:SetBackdrop({bgFile='Interface\\DialogFrame\\UI-DialogBox-Background',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=14,insets={left=4,right=4,top=4,bottom=4}}) end
  local title=menu:CreateFontString(nil,'OVERLAY','GameFontNormal'); title:SetPoint('TOPLEFT',10,-9); title:SetText('PartyAtlas addons')
  local close=CreateFrame('Button',nil,menu,'UIPanelCloseButton'); close:SetPoint('TOPRIGHT',3,3); close:SetSize(25,25)
  menu.empty=menu:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall'); menu.empty:SetPoint('TOPLEFT',10,-34); menu.empty:SetText('No compatible buttons found')
  menu:Hide(); if UISpecialFrames then table.insert(UISpecialFrames,'PartyAtlasMinimapMenu') end
  button:RegisterForClicks('AnyUp')
  local original=button:GetScript('OnClick')
  button:SetScript('OnClick',function(self,key)
    if key=='RightButton' and PL.Init().minimapCollector == true then
      if menu:IsShown() then menu:Hide() elseif not combat() then scan(); menu:ClearAllPoints(); menu:SetPoint('TOPRIGHT',Minimap,'TOPLEFT',-12,0); menu:Show() end
    elseif key=='LeftButton' and original then original(self,key) end
  end)
  local enter=button:GetScript('OnEnter')
  button:SetScript('OnEnter',function(self) if enter then enter(self) end; if PL.Init().minimapCollector == true then GameTooltip:AddLine('Right-click: addon menu',1,1,1); GameTooltip:Show() end end)
  local event=CreateFrame('Frame'); event:RegisterEvent('PLAYER_LOGIN'); event:RegisterEvent('PLAYER_REGEN_ENABLED'); event:RegisterEvent('ADDON_LOADED'); event:SetScript('OnEvent',function(_,e) if e=='PLAYER_LOGIN' then armed=PL.Init().minimapCollector == true end; if armed or next(managed) then scan() end end)
  local elapsed=0; event:SetScript('OnUpdate',function(_,dt) elapsed=elapsed+dt; if elapsed>=3 then elapsed=0; if PL.DB and PL.DB.minimapCollector == true then scan() end end end)
end

-- Diagnostic list and explicit selection for custom addon buttons.
SLASH_PARTYATLASBUTTONS1='/pabuttons'
SlashCmdList.PARTYATLASBUTTONS=function(msg)
  local db=PL.Init(); db.minimapCustom=db.minimapCustom or {}
  local cmd,n=msg:match('^(%S+)%s+(.+)$')
  if cmd=='add' or cmd=='remove' then
    if combat() then PL.Notice('PartyAtlas: try again out of combat.'); return end
    if cmd=='add' then
      local found=false
      for _,b in ipairs(customCandidates()) do if b:GetName()==n then found=true; break end end
      if not found then PL.Notice('PartyAtlas: button not found.'); return end
      db.minimapCustom[n]=true
    else db.minimapCustom[n]=false end
    scan(); PL.Notice('PartyAtlas: '..cmd..' '..n); return
  end
  local list={}
  for _,b in ipairs(customCandidates()) do list[#list+1]=(managed[b] and '[Collected] ' or '[Visible] ')..b:GetName() end
  PL.MinimapDiagnostic=table.concat(list,"; ")
  PL.Notice("Minimap buttons listed under Settings > Connection.")
end
