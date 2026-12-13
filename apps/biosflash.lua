-- ============================================================================
-- PLPOS EEPROM Formatter & Bug-Fixed BIOS Flasher (/apps/biosflash.lua)
-- ============================================================================

local PAL = OS.PAL

<<<<<<< HEAD
-- Код самой прошивки EEPROM (строго < 3000 байт!)
local BIOS_CODE = [[
local c,p=component,computer
local a=c.list("gpu")()
local g=a and c.proxy(a)
a=c.list("screen")()
if g and a then g.bind(a) end
local function say(y,s) if g then g.set(2,y,s) end end
local function boot(a)
 local fs=c.proxy(a)
 if not fs.exists("/init.lua") then return end
 local h=fs.open("/init.lua","r")
 local d=""
 while true do local s=fs.read(h,math.huge) if not s then break end d=d..s end
 fs.close(h)
 local fn,e=load(d)
 if fn then if p.setBootAddress then p.setBootAddress(a) end fn()
 else say(2,"BOOT ERROR") p.pullSignal() end
end
local function drive(floppy)
 for a in c.list("filesystem") do
  if a~=p.tmpAddress() then
   local fs=c.proxy(a)
   if fs.exists("/init.lua") and (not floppy or fs.spaceTotal()<600000) then return a end
  end
 end
end
local function recover(all)
 local ia=c.list("internet")()
 if not ia then say(4,"Internet card required!") p.pullSignal(3) return end
 local fs
 for a in c.list("filesystem") do
  if a~=p.tmpAddress() then
   local f=c.proxy(a)
   if not f.isReadOnly() and f.spaceTotal()>600000 then fs=f break end
  end
 end
 if not fs then say(4,"Writable HDD not found!") p.pullSignal(3) return end
 local net=c.proxy(ia)
 local function get(u)
  local ok,r=pcall(net.request,u)
  if not ok or not r then return end
  local d=""
  while true do
   local v,e=r.read(math.huge)
   if v then d=d..v elseif e then pcall(r.close) return end
   if not v then break end
  end
  pcall(r.close)
  return d
 end
 local root="https://raw.githubusercontent.com/serafimsoff-creator/plpos/main/"
 local q="?t="..math.floor(p.uptime()*1000)
 local d=get(root.."init.lua"..q)
 if not d or #d<100 or not load(d) then say(4,"Invalid init.lua download!") p.pullSignal(3) return end
 local h=fs.open("/init.lua","w") fs.write(h,d) fs.close(h)
 if all then
  local list=get(root.."apps.txt"..q)
  if list then
   if not fs.exists("/apps") then fs.makeDirectory("/apps") end
   for x in (list.."\n"):gmatch("([^\r\n]*)\r?\n") do
    x=x:match("^%s*(.-)%s*$")
    if x~="" then
     local d=get(root..x..q)
     if d and #d>10 then local h=fs.open("/"..x,"w") fs.write(h,d) fs.close(h) end
=======
local BIOS_CODE = [[
local ga=component.list("gpu")()
local sa=component.list("screen")()
local g=ga and component.proxy(ga)
if g and sa then pcall(g.bind,sa) end
local w,h=50,16
if g and sa then
  local ok,mw,mh=pcall(g.maxResolution)
  if ok and mw and mh then
    w=mw>80 and 80 or mw
    h=mh>25 and 25 or mh
    pcall(g.setResolution,w,h)
  end
end

local function cls(b,f)
  if g and sa then
    pcall(g.setBackground,b or 0x000080)
    pcall(g.setForeground,f or 0xFFFFFF)
    pcall(g.fill,1,1,w,h," ")
  end
end
local function txt(x,y,t,f)
  if g and sa and y<=h and x<=w then
    if f then pcall(g.setForeground,f) end
    pcall(g.set,x,y,tostring(t):sub(1,w-x+1))
  end
end

local function boot(a)
  local fs=component.proxy(a)
  if not fs or not fs.exists("/init.lua") then return false end
  local f=fs.open("/init.lua","r")
  if not f then return false end
  local c=""
  while true do
    local d=fs.read(f,2048)
    if not d then break end
    c=c..d
  end
  fs.close(f)
  local fn,e=load(c,"=init")
  if not fn then
    cls(0x800000) txt(2,2,"BOOT ERROR:",0xFFFF55) txt(2,3,tostring(e),0xFFFFFF)
    txt(2,5,"Press any key...",0xCCCCCC) computer.pullSignal() return false
  end
  local ea=component.list("eeprom")()
  if ea then pcall(component.invoke,ea,"setData",a) end
  if computer.setBootAddress then pcall(computer.setBootAddress,a) end
  local ok,re=pcall(fn)
  if not ok then
    cls(0x800000) txt(2,2,"CRASH:",0xFFFF55) txt(2,3,tostring(re),0xFFFFFF)
    txt(2,5,"Press any key...",0xCCCCCC) computer.pullSignal() return false
  end
  return true
end

local function find(flp)
  local ea=component.list("eeprom")()
  if not flp and ea then
    local ok,sv=pcall(component.invoke,ea,"getData")
    if ok and sv and sv~="" then
      local p=component.proxy(sv)
      if p and p.exists("/init.lua") then return sv end
    end
  end
  for a in component.list("filesystem") do
    if a~=computer.tmpAddress() then
      local p=component.proxy(a)
      if p and p.exists("/init.lua") then
        local isF=(p.spaceTotal()<150000)
        if (flp and isF) or (not flp and not isF) then return a end
      end
    end
  end
end

local function rec(full)
  cls() txt(2,2,"=== PLPOS BIOS Recovery ===",0xFFFF55)
  local ia=component.list("internet")()
  if not ia then txt(2,4,"ERR: No Internet Card!",0xFF5555) computer.pullSignal(2) return end
  local inet=component.proxy(ia)
  local dst
  for a in component.list("filesystem") do
    if a~=computer.tmpAddress() then
      local p=component.proxy(a)
      if p and not p.isReadOnly() and p.spaceTotal()>=150000 then dst=p break end
    end
  end
  if not dst then txt(2,4,"ERR: No Writable HDD!",0xFF5555) computer.pullSignal(2) return end

  local d=string.char(46)
  local raw="https://raw"..d.."githubusercontent"..d.."com/serafimsoff-creator/plpos/main/"
  local nc="?t="..tostring(math.floor(computer.uptime()*1000))

  local function dl(u)
    local ok,r=pcall(inet.request,u)
    if not ok or not r then return nil end
    if r.finishConnect then
      local t0=computer.uptime()+5
      while computer.uptime()<t0 do
        local st,err=r.finishConnect()
        if st then break elseif err then pcall(r.close) return nil end
        computer.pullSignal(0.05)
      end
    end
    local res=""
    while true do
      local c=r.read(2048)
      if not c then break end
      res=res..c
    end
    pcall(r.close)
    return res
  end

  txt(2,4,"Downloading /init.lua...",0x00FFFF)
  local ic=dl(raw.."init"..d.."lua"..nc)
  if not ic or #ic<100 or not load(ic) then
    txt(2,5,"ERR: Bad init.lua!",0xFF5555) computer.pullSignal(2) return
  end
  local f=dst.open("/init.lua","w") dst.write(f,ic) dst.close(f)
  txt(2,5,"OK: /init.lua ("..#ic.." B)",0x55FF55)

  if full then
    txt(2,6,"Fetching apps.txt...",0x00FFFF)
    local lst=dl(raw.."apps"..d.."txt"..nc)
    if lst and lst~="" then
      if not dst.exists("/apps") then dst.makeDirectory("/apps") end
      local n=0
      for l in (lst.."\n"):gmatch("([^\r\n]*)\r?\n") do
        local p=l:match("^%s*(.-)%s*$")
        if p~="" then
          local ac=dl(raw..p..nc)
          if ac and #ac>10 then local hf=dst.open("/"..p,"w") dst.write(hf,ac) dst.close(hf) n=n+1 end
        end
      end
      txt(2,7,"OK: "..n.." apps installed!",0x55FF55)
    end
  end

  computer.beep(1200,0.15)
  txt(2,9,"Done! Press key/click to reboot...",0xFFFF55)
  while true do
    local e=computer.pullSignal()
    if e=="key_down" or e=="touch" then break end
  end
  computer.shutdown(true)
end

cls() txt(2,2,"PLPOS UEFI BIOS v1.2",0xFFFF55) txt(2,4,"Press key/click for Boot Menu...",0xCCCCCC)
pcall(computer.beep,900,0.06)
local m,dl=false,computer.uptime()+2
while computer.uptime()<dl do
  local ev={computer.pullSignal(dl-computer.uptime())}
  if ev[1]=="key_down" or ev[1]=="touch" then m=true break end
end
if not m then local d=find(false) if d then boot(d) end end

while true do
  cls()
  txt(2,2,"=== PLPOS Boot & Recovery ===",0xFFFF55)
  txt(2,4,"[1] Boot PLPOS (HDD)",0xFFFFFF)
  txt(2,5,"[2] Boot from Floppy",0xFFFFFF)
  txt(2,6,"[3] Repair /init.lua only",0x55FF55)
  txt(2,7,"[4] Full Net Reinstall",0x00FFFF)
  txt(2,8,"[5] Shutdown PC",0xFF5555)
  local ev={computer.pullSignal()}
  local act=0
  if ev[1]=="key_down" then act=(ev[3] or 0)-48
  elseif ev[1]=="touch" then act=(ev[4] or 0)-3 end
  if act==1 then local d=find(false) if d then boot(d) end
  elseif act==2 then local d=find(true) if d then boot(d) end
  elseif act==3 then rec(false)
  elseif act==4 then rec(true)
  elseif act==5 then computer.shutdown(false) end
end
]]


local win = {
  title = "PLPOS BIOS Flasher",
<<<<<<< HEAD
  status = "Format EEPROM, then flash or format only."
}

function win:formatEEPROM(eep)
  if not eep then
    local eepAddr = component.list("eeprom")()
    if not eepAddr then
      self.status = "ERROR: EEPROM chip not found!"
      computer.beep(300, 0.2)
      return
    end
    eep = component.proxy(eepAddr)
  end
  if eep.isReadOnly and eep.isReadOnly() then
    self.status = "ERROR: EEPROM is Read-Only!"
    computer.beep(300, 0.2)
    return
  end

  local ok, err = pcall(eep.set, "")
  if not ok then
    self.status = "FORMAT FAILED: " .. tostring(err):sub(1, 24)
    computer.beep(300, 0.2)
    return
  end
  ok, err = pcall(eep.setData, "")
  if not ok then
    self.status = "FORMAT FAILED: " .. tostring(err):sub(1, 24)
    computer.beep(300, 0.2)
    return
  end
  self.status = "EEPROM formatted; code and data cleared."
  return eep
end

function win:flashEEPROM()
  local eepAddr = component.list("eeprom")()
  if not eepAddr then
=======
  status = "Ready. Insert EEPROM chip."
}

function win:getEEPROM()
  local addr = component.list("eeprom")()
  if not addr then
>>>>>>> a649051 (Update biosflash and update.lua)
    self.status = "ERROR: EEPROM chip not found!"
    computer.beep(300, 0.2)
    return nil
  end
<<<<<<< HEAD
  local eep = component.proxy(eepAddr)
  local size = #BIOS_CODE
  local maxS = eep.getSize and eep.getSize() or 4096
  if size >= 3000 or size > maxS then
    self.status = string.format("ERROR: Code too big (%d / %d B)!", size, maxS)
    return
  end
  eep = self:formatEEPROM(eep)
  if not eep then return end
=======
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

  local ok, err = pcall(eep.set, "")
  if not ok then
    self.status = "FORMAT ERR: " .. tostring(err):sub(1, 25)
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

  if not self:formatEEPROM() then return end

>>>>>>> a649051 (Update biosflash and update.lua)
  local ok, err = pcall(eep.set, BIOS_CODE)
  if not ok then
    self.status = "WRITE ERR: " .. tostring(err):sub(1, 26)
    computer.beep(300, 0.2)
    return
  end

  if eep.setLabel then pcall(eep.setLabel, "PLPOS BIOS v1.1") end
  computer.beep(1000, 0.1)
  computer.beep(1500, 0.15)
  self.status = string.format("FORMATTED & FLASHED (%d / %d B)!", size, maxS)
end

function win:draw(x, y, w)
  local addr = component.list("eeprom")()
  local label = "None"
  local ro = false
  if addr then
    local eep = component.proxy(addr)
    label = eep.getLabel and eep.getLabel() or "EEPROM"
    ro = eep.isReadOnly and eep.isReadOnly() or false
  end

<<<<<<< HEAD
  OS.text(x + 2, y + 1, "Target EEPROM: " .. label .. (ro and " [READ-ONLY]" or " [WRITABLE]"), PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 2, string.format("Firmware Size: %d / 4096 bytes", #BIOS_CODE), PAL.HIGHLIGHT, PAL.WIN_BG)
  OS.text(x + 2, y + 4, "[Format & Flash]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 22, y + 4, "[Format Only]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 40, y + 4, "[Reboot]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 6, "Features: Boot Menu, Repair init.lua, Net Reinstall", PAL.WIN_FG, PAL.WIN_BG)
=======
  OS.text(x + 2, y + 1, "Target: " .. label .. (ro and " [RO]" or " [RW]"), PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 2, string.format("BIOS v1.1 Size: %d / 4096 bytes", #BIOS_CODE), PAL.HIGHLIGHT, PAL.WIN_BG)
  OS.text(x + 2, y + 4, "[Format & Flash]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 20, y + 4, "[Format Only]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 35, y + 4, "[Reboot]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 6, "1:Boot  2:Floppy  3:Repair init  4:Reinstall", PAL.WIN_FG, PAL.WIN_BG)
>>>>>>> a649051 (Update biosflash and update.lua)
  OS.text(x + 2, y + 8, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end
1
function win:onClick(rx, ry)
  if ry >= 3 and ry <= 6 then
<<<<<<< HEAD
    if rx >= 2 and rx <= 19 then
      self:flashEEPROM()
    elseif rx >= 22 and rx <= 35 then
      self:formatEEPROM()
    elseif rx >= 40 and rx <= 49 then
=======
    if rx >= 2 and rx <= 18 then
      self:flashEEPROM()
    elseif rx >= 20 and rx <= 33 then
      self:formatEEPROM()
    elseif rx >= 35 and rx <= 43 then
>>>>>>> a649051 (Update biosflash and update.lua)
      computer.shutdown(true)
    end
  end
end

return win
