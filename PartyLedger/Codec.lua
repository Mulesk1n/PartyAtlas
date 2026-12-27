-- Bounded JSON reader. No execution of imported data.
PartyLedger = {}
local PL=PartyLedger
PL.VERSION="0.10.0"
function PL.Notice(m)
  PL.LastNotice=tostring(m or "")
  PL.LastNoticeAt=PL.Clock()
  if PL.OnData then PL.OnData() end
end
function PL.ClearNotice()
  PL.LastNotice=nil; PL.LastNoticeAt=nil
end
function PL.NoticeText()
  if PL.LastNotice and PL.LastNoticeAt and PL.Clock()-PL.LastNoticeAt>=7 then PL.ClearNotice() end
  return PL.LastNotice
end
-- Convert formatting to readable text without executing arbitrary remote markup.
function PL.TooltipText(v)
  if type(v)~="string" then return "" end
  v=v:gsub("|T([^|]-)|t",function(path)
    local low=path:lower()
    if low:find("goldicon",1,true) then return "g"
    elseif low:find("silvericon",1,true) then return "s"
    elseif low:find("coppericon",1,true) then return "c" end
    return ""
  end)
  v=v:gsub("|A[^|]-|a",""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
  v=v:gsub("|H[^|]-|h(.-)|h","%1")
  return PL.Text(v,350)
end
function PL.Try(fn,...)
  if type(fn)~="function" then return nil end
  local ok,a,b,c,d,e,f,g,h,i,j=pcall(fn,...)
  if ok then return a,b,c,d,e,f,g,h,i,j end
end
function PL.Now() return PL.Try(GetServerTime) or PL.Try(time) or 0 end
function PL.Clock() return PL.Try(GetTime) or 0 end
local function utf8(n)
  if n<128 then return string.char(n)
  elseif n<2048 then return string.char(192+math.floor(n/64),128+n%64)
  elseif n<65536 then return string.char(224+math.floor(n/4096),128+math.floor(n/64)%64,128+n%64)
  elseif n<=1114111 then return string.char(240+math.floor(n/262144),128+math.floor(n/4096)%64,128+math.floor(n/64)%64,128+n%64) end
  error("Invalid Unicode")
end
function PL.Decode(s)
  if type(s)~="string" or #s>1000000 then return nil,"Invalid or oversized data" end
  local i,n,items=1,#s,0
  local function ws() while i<=n and s:sub(i,i):match("%s") do i=i+1 end end
  local function str()
    i=i+1
    local chars={}
    while i<=n do
      local c=s:sub(i,i); i=i+1
      if c=='"' then return table.concat(chars) end
      if c=="\\" then
        local e=s:sub(i,i); i=i+1
        local map={['"']='"',['\\']='\\',['/']='/',b='\b',f='\f',n='\n',r='\r',t='\t'}
        if e=="u" then
          local h=s:sub(i,i+3)
          if #h~=4 or not h:match("^%x%x%x%x$") then error("Bad escape") end
          local code=tonumber(h,16); i=i+4
          if code>=55296 and code<=56319 then
            if s:sub(i,i+1)~="\\u" then error("Bad surrogate") end
            local lo=tonumber(s:sub(i+2,i+5),16)
            if not lo or lo<56320 or lo>57343 then error("Bad surrogate") end
            code=65536+(code-55296)*1024+lo-56320; i=i+6
          elseif code>=56320 and code<=57343 then error("Bad surrogate") end
          chars[#chars+1]=utf8(code)
        elseif map[e] then chars[#chars+1]=map[e] else error("Bad escape") end
      else
        if c:byte()<32 then error("Control character") end
        chars[#chars+1]=c
      end
    end
    error("Unterminated string")
  end
  local value
  value=function(depth)
    items=items+1
    if depth>15 or items>125000 then error("Data too complex") end
    ws(); local c=s:sub(i,i)
    if c=='"' then return str()
    elseif c=="{" or c=="[" then
      local object=c=="{"; local endc=object and "}" or "]"
      local out={}; i=i+1; ws()
      if s:sub(i,i)==endc then i=i+1; return out end
      local index=1
      while i<=n do
        ws(); local key=index
        if object then
          if s:sub(i,i)~='"' then error("Invalid key") end
          key=str(); ws(); if s:sub(i,i)~=":" then error("Missing colon") end; i=i+1
        end
        out[key]=value(depth+1); index=index+1; ws()
        local nextc=s:sub(i,i); i=i+1
        if nextc==endc then return out end
        if nextc~="," then error("Missing comma") end
      end
      error("Unterminated container")
    elseif s:sub(i,i+3)=="true" then i=i+4; return true
    elseif s:sub(i,i+4)=="false" then i=i+5; return false
    elseif s:sub(i,i+3)=="null" then i=i+4; return nil
    else
      local token=s:sub(i):match("^%-?%d+%.?%d*[eE]?[+-]?%d*")
      local v=token and tonumber(token)
      if not v or v~=v or v==math.huge or v==-math.huge then error("Bad value") end
      i=i+#token; return v
    end
  end
  local ok,out=pcall(function() local v=value(0); ws(); if i<=n then error("Trailing data") end; return v end)
  if ok then return out end
  return nil,"Invalid JSON"
end
function PL.Quote(v)
  local s=tostring(v or "")
  s=s:gsub("\\","\\\\"):gsub('"','\\"'):gsub("[%z\1-\31]",function(c) return string.format("\\u%04x",c:byte()) end)
  return '"'..s..'"'
end
-- Only used for known record structures. Explicit array keys preserve empty arrays.
local arrays={records=true,prof=true,gameQuests=true,equipment=true,recentLoot=true,tooltip=true,recipes=true,sessionLoot=true,objectives=true,reagents=true,choices=true}
function PL.Encode(v,key,depth)
  depth=depth or 0
  if depth>15 then return "null" end
  local t=type(v)
  if t=="string" then return PL.Quote(v) end
  if t=="number" then return tostring(v) end
  if t=="boolean" then return v and "true" or "false" end
  if t~="table" then return "null" end
  local p={}
  if arrays[key] or #v>0 then
    for _,x in ipairs(v) do p[#p+1]=PL.Encode(x,nil,depth+1) end
    return "["..table.concat(p,",").."]"
  end
  local keys={}
  for k in pairs(v) do if type(k)=="string" then keys[#keys+1]=k end end
  table.sort(keys)
  for _,k in ipairs(keys) do p[#p+1]=PL.Quote(k)..":"..PL.Encode(v[k],k,depth+1) end
  return "{"..table.concat(p,",").."}"
end
-- Forever's first names are NOT unique. Normalize only the name separator.
function PL.FullName(s)
  if type(s)~="string" or #s>100 or s:find("[%c|]") then return nil end
  s=s:match("^%s*(.-)%s*$"):gsub("%s+"," "):gsub("%-"," ")
  s=s:gsub(" +"," ")
  if #s<2 or s:find("[^%w \128-\255]") or not s:match("^%S+ %S") or s:match(" $") then return nil end
  return s
end
function PL.ShortName(s) return tostring(s or ""):match("^%s*([^%s%-]+)") or "" end
function PL.NameKey(s) local n=PL.FullName(s); return n and n:lower() or "" end
function PL.SameName(a,b)
  a,b=PL.NameKey(a),PL.NameKey(b)
  return a~="" and a==b
end
function PL.Text(v,max)
  if type(v)~="string" and type(v)~="number" then return "" end
  return tostring(v):gsub("[%z\1-\31]", " "):gsub("|","||"):sub(1,max or 160)
end
function PL.ValidSnapshot(d)
  return type(d)=="table" and type(d.name)=="string" and #d.name>0 and #d.name<=100
      and tonumber(d.level) and tonumber(d.level)>0 and tonumber(d.level)<=100
end
