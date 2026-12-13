-- ============================================================================
-- PLPOS EEPROM BIOS Flasher & Recovery Builder (/apps/biosflash.lua)
-- ============================================================================

local PAL = OS.PAL
local dot = string.char(46)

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
    end
   end
  end
 end
 say(8,"Done! Press a key to reboot.")
 p.pullSignal()
 p.shutdown(true)
end
say(2,"PLPOS BIOS")
say(4,"Press key for menu")
local untilTime=p.uptime()+2
local menu=false
while p.uptime()<untilTime do
 local e={p.pullSignal(untilTime-p.uptime())}
 if e[1]=="key_down" or e[1]=="touch" then menu=true break end
end
if not menu then local a=drive(false) if a then boot(a) end end
while true do
 if g then g.fill(1,1,50,16," ") end
 say(2,"PLPOS Boot & Recovery")
 say(4,"1 Boot HDD  2 Floppy  3 Repair")
 say(5,"4 Reinstall  5 Shutdown")
 local e={p.pullSignal()}
 if e[1]=="key_down" then
  local n=e[3]
  if n==49 then local a=drive(false) if a then boot(a) end
  elseif n==50 then local a=drive(true) if a then boot(a) end
  elseif n==51 then recover(false)
  elseif n==52 then recover(true)
  elseif n==53 then p.shutdown(false) end
 end
end
]]

local win = {
  title = "PLPOS BIOS Flasher",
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
    self.status = "ERROR: EEPROM chip not found!"
    computer.beep(300, 0.2)
    return
  end
  local eep = component.proxy(eepAddr)
  local size = #BIOS_CODE
  local maxS = eep.getSize and eep.getSize() or 4096
  if size >= 3000 or size > maxS then
    self.status = string.format("ERROR: Code too big (%d / %d B)!", size, maxS)
    return
  end
  eep = self:formatEEPROM(eep)
  if not eep then return end
  local ok, err = pcall(eep.set, BIOS_CODE)
  if not ok then
    self.status = "FLASH FAILED: " .. tostring(err):sub(1, 28)
    computer.beep(300, 0.2)
    return
  end

  pcall(eep.setLabel, "PLPOS BIOS v1.0")
  computer.beep(1000, 0.1)
  computer.beep(1500, 0.15)
  self.status = string.format("SUCCESS! Flashed %d / %d bytes.", size, maxS)
end

function win:draw(x, y, w)
  local eepAddr = component.list("eeprom")()
  local label = "None"
  local ro = false
  if eepAddr then
    local eep = component.proxy(eepAddr)
    label = eep.getLabel and eep.getLabel() or "EEPROM"
    ro = eep.isReadOnly and eep.isReadOnly() or false
  end

  OS.text(x + 2, y + 1, "Target EEPROM: " .. label .. (ro and " [READ-ONLY]" or " [WRITABLE]"), PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 2, string.format("Firmware Size: %d / 4096 bytes", #BIOS_CODE), PAL.HIGHLIGHT, PAL.WIN_BG)
  OS.text(x + 2, y + 4, "[Format & Flash]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 22, y + 4, "[Format Only]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 40, y + 4, "[Reboot]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 6, "Features: Boot Menu, Repair init.lua, Net Reinstall", PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 8, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end

function win:onClick(rx, ry)
  if ry >= 3 and ry <= 6 then
    if rx >= 2 and rx <= 19 then
      self:flashEEPROM()
    elseif rx >= 22 and rx <= 35 then
      self:formatEEPROM()
    elseif rx >= 40 and rx <= 49 then
      computer.shutdown(true)
    end
  end
end

return win
