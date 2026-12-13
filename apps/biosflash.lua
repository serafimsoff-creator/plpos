local PAL = OS.PAL

local BIOS_CODE = [[
local ga=component.list("gpu")()
local sa=component.list("screen")()
local g=ga and component.proxy(ga)
local w,h=50,16
if g and sa then
  pcall(g.bind,sa)
  local ok,mw,mh=pcall(g.maxResolution)
  if ok and mw and mh then w=math.min(mw,80) h=math.min(mh,25) pcall(g.setResolution,w,h) end
end
local function cls()
  if g and sa then pcall(g.setBackground,0x000080) pcall(g.setForeground,0xFFFFFF) pcall(g.fill,1,1,w,h," ") end
end
local function txt(x,y,s,c)
  if g and sa and y<=h and x<=w then
    if c then pcall(g.setForeground,c) end
    pcall(g.set,x,y,tostring(s):sub(1,w-x+1))
  end
end
local function wait()
  txt(2,h-1,"Press key...",0xCCCCCC)
  computer.pullSignal()
end
local function boot(a)
  local fs=component.proxy(a)
  if not fs or not fs.exists("/init.lua") then return false end
  local f=fs.open("/init.lua","r")
  if not f then return false end
  local c=""
  while true do local d=fs.read(f,2048) if not d then break end c=c..d end
  fs.close(f)
  local fn,e=load(c,"=init.lua")
  if not fn then cls() txt(2,2,"PLPOS BOOT ERROR",0xFFFF55) txt(2,3,e,0xFFFFFF) wait() return false end
  local ea=component.list("eeprom")()
  if ea then pcall(component.invoke,ea,"setData",a) end
  if computer.setBootAddress then pcall(computer.setBootAddress,a) end
  local ok,err=pcall(fn)
  if not ok then cls() txt(2,2,"PLPOS CRASH",0xFFFF55) txt(2,3,err,0xFFFFFF) wait() end
  return ok
end
local function find(floppy)
  local ea=component.list("eeprom")()
  if not floppy and ea then
    local ok,a=pcall(component.invoke,ea,"getData")
    if ok and a and a~="" then
      local fs=component.proxy(a)
      if fs and fs.exists("/init.lua") then return a end
    end
  end
  for a in component.list("filesystem") do
    if a~=computer.tmpAddress() then
      local fs=component.proxy(a)
      if fs and fs.exists("/init.lua") then
        local small=fs.spaceTotal()<150000
        if (floppy and small) or (not floppy and not small) then return a end
      end
    end
  end
end
local function repair()
  local ia=component.list("internet")()
  if not ia then return false,"No internet" end
  local dst
  for a in component.list("filesystem") do
    if a~=computer.tmpAddress() then
      local fs=component.proxy(a)
      if fs and not fs.isReadOnly() and fs.spaceTotal()>=150000 then dst=fs break end
    end
  end
  if not dst then return false,"No disk" end
  local url="https://raw.githubusercontent.com/serafimsoff-creator/plpos/main/init.lua"
  local ok,r=pcall(component.proxy(ia).request,url)
  if not ok or not r then return false,"Net error" end
  if r.finishConnect then
    local endAt=computer.uptime()+8
    while computer.uptime()<endAt do
      local good,ready,err=pcall(r.finishConnect)
      if not good or err then pcall(r.close) return false,"Connect error" end
      if ready then break end
      computer.pullSignal(0.05)
    end
  end
  local code=""
  while true do
    local good,part=pcall(r.read,2048)
    if not good then pcall(r.close) return false,"Read error" end
    if not part then break end
    code=code..part
  end
  pcall(r.close)
  if #code<100 or not load(code,"=init.lua") then return false,"Bad init.lua" end
  local f=dst.open("/init.lua","w")
  if not f then return false,"No file" end
  local wrote=dst.write(f,code)
  dst.close(f)
  if not wrote then return false,"Write failed" end
  return true
end
cls()
txt(2,2,"PLPOS SYSTEM FIRMWARE",0xFFFF55)
txt(2,4,"Press key for menu...",0xCCCCCC)
pcall(computer.beep,900,0.06)
local menu=false
local untilAt=computer.uptime()+2
while computer.uptime()<untilAt do
  local ev={computer.pullSignal(untilAt-computer.uptime())}
  if ev[1]=="key_down" or ev[1]=="touch" then menu=true break end
end
if not menu then local a=find(false) if a then boot(a) end end
while true do
  cls()
  txt(2,2,"PLPOS BOOT MENU",0xFFFF55)
  txt(2,4,"[1] Boot PLPOS",0xFFFFFF)
  txt(2,5,"[2] Boot floppy",0xFFFFFF)
  txt(2,6,"[3] Repair online",0x55FF55)
  txt(2,7,"[4] Shutdown",0xFF5555)
  local ev={computer.pullSignal()}
  local n=ev[1]=="key_down" and ((ev[3] or 0)-48) or (ev[1]=="touch" and ((ev[4] or 0)-3) or 0)
  if n==1 then local a=find(false) if a then boot(a) end
  elseif n==2 then local a=find(true) if a then boot(a) end
  elseif n==3 then
    local ok,err=repair()
    cls()
    txt(2,2,ok and "PLPOS repair complete" or ("Repair error: "..err),ok and 0x55FF55 or 0xFF5555)
    txt(2,4,"Reboot to start PLPOS.",0xFFFFFF)
    wait()
  elseif n==4 then computer.shutdown(false) end
end
]]

local function compact(source)
  local operators = {
    ["..."] = true, [".."] = true, ["=="] = true, ["~="] = true,
    ["<="] = true, [">="] = true, ["//"] = true, ["<<"] = true,
    [">>"] = true, ["::"] = true
  }
  local tokens, index = {}, 1
  while index <= #source do
    local char = source:sub(index, index)
    if char:match("%s") then
      index = index + 1
    elseif source:sub(index, index + 1) == "--" then
      local ending = source:find("\n", index + 2, true)
      index = ending and ending + 1 or #source + 1
    elseif char == "'" or char == '"' then
      local quote, ending = char, index + 1
      while ending <= #source do
        local current = source:sub(ending, ending)
        if current == "\\" then
          ending = ending + 2
        elseif current == quote then
          ending = ending + 1
          break
        else
          ending = ending + 1
        end
      end
      tokens[#tokens + 1] = {source:sub(index, ending - 1), "word"}
      index = ending
    elseif char:match("[%a_]") then
      local ending = index + 1
      while source:sub(ending, ending):match("[%w_]") do ending = ending + 1 end
      tokens[#tokens + 1] = {source:sub(index, ending - 1), "word"}
      index = ending
    elseif char:match("%d") then
      local ending = index + 1
      while source:sub(ending, ending):match("[%w_.]") do ending = ending + 1 end
      tokens[#tokens + 1] = {source:sub(index, ending - 1), "word"}
      index = ending
    else
      local token = source:sub(index, index + 2)
      if not operators[token] then token = source:sub(index, index + 1) end
      if not operators[token] then token = char end
      tokens[#tokens + 1] = {token, "punct"}
      index = index + #token
    end
  end

  local result = {}
  for i, token in ipairs(tokens) do
    local previous = tokens[i - 1]
    if previous then
      local join = previous[2] == "word" and token[2] == "word"
      local combined = previous[1] .. token[1]
      if operators[combined] or combined:sub(1, 2) == "--"
        or (previous[1] == "." and token[1]:match("^%d"))
        or (previous[1]:match("%d$") and token[1] == ".") then
        join = true
      end
      if join then result[#result + 1] = " " end
    end
    result[#result + 1] = token[1]
  end
  return table.concat(result)
end
BIOS_CODE = compact(BIOS_CODE)

local win = {
  title = "PLPOS BIOS Flasher",
  status = "Ready. Insert EEPROM chip."
}

function win:getEEPROM()
  local addr = component.list("eeprom")()
  if not addr then
    self.status = "ERROR: EEPROM chip not found!"
    computer.beep(300, 0.2)
    return nil
  end
  local eep = component.proxy(addr)
  if eep.isReadOnly and eep.isReadOnly() then
    self.status = "ERROR: EEPROM is Read-Only!"
    computer.beep(300, 0.2)
    return nil
  end
  return eep
end

function win:formatEEPROM()
  local eep = self:getEEPROM()
  if not eep then return false end

  local ok, result = pcall(eep.set, "")
  if not ok or result == false then
    self.status = "FORMAT ERR: " .. tostring(result):sub(1, 25)
    computer.beep(300, 0.2)
    return false
  end
  if eep.setData then pcall(eep.setData, "") end
  if eep.setLabel then pcall(eep.setLabel, "Empty EEPROM") end
  computer.beep(700, 0.08)
  self.status = "EEPROM formatted (code & NVRAM wiped)!"
  return true
end

function win:flashEEPROM()
  local eep = self:getEEPROM()
  if not eep then return end

  local size = #BIOS_CODE
  local maxS = eep.getSize and eep.getSize() or 4096
  if size > maxS then
    self.status = string.format("ERROR: Too big (%d / %d B)!", size, maxS)
    return
  end
  local valid, syntaxError = load(BIOS_CODE, "=PLPOS firmware")
  if not valid then
    self.status = "SYNTAX ERR: " .. tostring(syntaxError):sub(1, 24)
    return
  end

  local ok, result = pcall(eep.set, BIOS_CODE)
  if not ok or result == false then
    self.status = "WRITE ERR: " .. tostring(result):sub(1, 26)
    computer.beep(300, 0.2)
    return
  end
  if eep.setLabel then pcall(eep.setLabel, "PLPOS Firmware") end
  computer.beep(1000, 0.1)
  computer.beep(1500, 0.15)
  self.status = string.format("FLASHED OK (%d / %d B)!", size, maxS)
end

function win:draw(x, y, w)
  local addr = component.list("eeprom")()
  local label, ro, maxS = "None", false, 4096
  if addr then
    local eep = component.proxy(addr)
    label = eep.getLabel and eep.getLabel() or "EEPROM"
    ro = eep.isReadOnly and eep.isReadOnly() or false
    maxS = eep.getSize and eep.getSize() or maxS
  end

  OS.text(x + 2, y + 1, "Target: " .. label .. (ro and " [RO]" or " [RW]"), PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 2, string.format("PLPOS Firmware: %d / %d bytes", #BIOS_CODE, maxS), PAL.HIGHLIGHT, PAL.WIN_BG)
  OS.text(x + 2, y + 4, "[Flash Firmware]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 21, y + 4, "[Format Only]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 35, y + 4, "[Reboot]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 6, "Boot disk, floppy, online init repair", PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 8, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end

function win:onClick(rx, ry)
  if ry >= 3 and ry <= 6 then
    if rx >= 2 and rx <= 18 then
      self:flashEEPROM()
    elseif rx >= 20 and rx <= 33 then
      self:formatEEPROM()
    elseif rx >= 35 and rx <= 43 then
      computer.shutdown(true)
    end
  end
end

return win
