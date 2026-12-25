-- Private, bounded feedback queue; no web requests or automatic public posts.
local PL=PartyLedger
local function store()
  local db=PL.Init()
  db.feedback=type(db.feedback)=="table" and db.feedback or {}
  return db.feedback
end
local function clean(s,n)
  if type(s)~="string" then return "" end
  return s:gsub("[%z\1-\31]"," "):sub(1,n):match("^%s*(.-)%s*$") or ""
end
PL.FeedbackClean=clean
local function put(r)
  local list=store()
  -- Never silently evict an undelivered report.
  if #list>=100 then return false end
  table.insert(list,1,r)
  if PL.OnData then PL.OnData() end
  return true
end
function PL.FeedbackList() return store() end
function PL.SubmitFeedback(kind,body)
  kind=kind=="Suggestion" and kind or "Bug"
  body=clean(body,850)
  if #body<5 then return false,"Enter a description (at least 5 characters)." end
  local name=PL.UnitFullName("player")
  if not name then return false,"Character is not ready." end
  local g=PL.Init().group
  local r={id=tostring(PL.Now()).."-"..tostring(math.random(100000,999999)),kind=kind,body=body,sender=name,version=PL.VERSION,at=PL.Now(),group=g and g.id or "",owner=g and g.owner or "",status=g and (PL.SameName(name,g.owner) and "Received" or "Queued") or "Local only"}
  if not put(r) then return false,"Feedback storage is full; copy and delete an old report first." end
  return true,r.status=="Queued" and "Report saved; it will be sent privately when the owner is reachable." or "Report saved locally."
end
function PL.ReceiveFeedback(sender,g,p)
  if type(p)~="table" or type(p.id)~="string" or #p.id>80 or not p.id:match("^%d+%-%d+$") then return false end
  if p.kind~="Bug" and p.kind~="Suggestion" then return false end
  local body=clean(p.body,850); if #body<5 then return false end
  for _,r in ipairs(store()) do if r.id==p.id and PL.SameName(sender,r.sender) and r.group==g.id then return true end end
  return put({id=p.id,kind=p.kind,body=body,sender=sender,version=clean(p.version,24),at=PL.Now(),group=g.id,owner=g.owner,status="Received"})
end
function PL.AckFeedback(id,g,sender)
  for _,r in ipairs(store()) do
    if r.id==id and r.group==g.id and PL.SameName(r.owner,sender) and r.status=="Queued" then r.status="Delivered"; if PL.OnData then PL.OnData() end; return end
  end
end
function PL.DeleteFeedback(r)
  for i,v in ipairs(store()) do if v==r then table.remove(store(),i); if PL.OnData then PL.OnData() end; return end end
end
function PL.FeedbackText(r)
  return "["..r.kind.."] PartyAtlas "..(r.version or "?").." | "..(r.sender or "?").." | "..(r.id or "?").."\n"..r.body
end
