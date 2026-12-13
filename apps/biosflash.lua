-- ============================================================================
-- PLPOS EEPROM BIOS Flasher & Recovery Builder (/apps/biosflash.lua)
-- ============================================================================

local PAL = OS.PAL
local dot = string.char(46)

-- Код самой прошивки EEPROM (строго < 4096 байт!)
local BIOS_CODE = [[
local gpu=component.proxy(component.list("gpu")())
local scr=component.list("screen")()
if gpu and scr then gpu.bind(scr) end
local w,h=50,16
if gpu then w,h=gpu.maxResolution() w=math.min(w,80) h=math.min(h,25) gpu.setResolution(w,h) end

local function cls(bg,fg)
  if not gpu then return end
  gpu.setBackground(bg or 0x000080)
  gpu.setForeground(fg or 0xFFFFFF)
  gpu.fill(1,1,w,h," ")
end
local function txt(x,y,s,fg)
  if not gpu then return end
  if fg then gpu.setForeground(fg) end
  gpu.set(x,y,tostring(s))
end

local function bootFrom(addr)
  local fs=component.proxy(addr)
  if not fs or not fs.exists("/init.lua") then return false end
  local f=fs.open("/init.lua","r")
  local c=""
  while true do local d=fs.read(f,math.huge) if not d then break end c=c..d end
  fs.close(f)
  local fn,err=load(c,"=init")
  if not fn then
    cls(0x800000,0xFFFFFF)
    txt(2,2,"BOOT ERROR: "..tostring(err),0xFFFF55)
    txt(2,4,"Press any key for Recovery...",0xFFFFFF)
    computer.pullSignal()
    return false
  end
  if computer.setBootAddress then computer.setBootAddress(addr) end
  fn()
  return true
end

local function findBootDrive(onlyFloppy)
  for a in component.list("filesystem") do
    if a~=computer.tmpAddress() then
      local p=component.proxy(a)
      if p.exists("/init.lua") then
        local isFloppy=(p.spaceTotal()<600000)
        if not onlyFloppy or isFloppy then return a end
      end
    end
  end
end

local function recover(full)
  cls(0x000080,0xFFFFFF)
  txt(2,2,"=== PLPOS BIOS Recovery Mode ===",0xFFFF55)
  local ia=component.list("internet")()
  if not ia then txt(2,4,"ERROR: Internet Card required!",0xFF5555) computer.pullSignal(3) return end
  local inet=component.proxy(ia)

  local dst=nil
  for a in component.list("filesystem") do
    if a~=computer.tmpAddress() then
      local p=component.proxy(a)
      if not p.isReadOnly() and p.spaceTotal()>600000 then dst=p break end
    end
  end
  if not dst then txt(2,4,"ERROR: Writable HDD not found!",0xFF5555) computer.pullSignal(3) return end

  local function dl(u)
    local ok,r=pcall(inet.request,u)
    if not ok or not r then return nil end
    local d=""
    while true do local c=r.read(math.huge) if not c then break end d=d..c end
    pcall(r.close)
    return d
  end

  local raw="https://githubusercontent.com"
  local nc="?t="..tostring(math.floor(computer.uptime()*1000))

  txt(2,4,"Downloading /init.lua...",0x00FFFF)
  local ic=dl(raw.."init.lua"..nc)
  if not ic or #ic<100 or not load(ic) then
    txt(2,5,"ERROR: Bad init.lua on server!",0xFF5555) computer.pullSignal(3) return
  end
  local f=dst.open("/init.lua","w") dst.write(f,ic) dst.close(f)
  txt(2,5,"OK: /init.lua restored ("..#ic.." B)",0x55FF55)

  if full then
    txt(2,7,"Downloading apps list...",0x00FFFF)
    local lst=dl(raw.."apps.txt"..nc)
    if lst then
      if not dst.exists("/apps") then dst.makeDirectory("/apps") end
      local n=0
      for l in (lst.."\n"):gmatch("([^\r\n]*)\r?\n") do
        local p=l:match("^%s*(.-)%s*$")
        if p~="" then
          local ac=dl(raw..p..nc)
          if ac and #ac>10 then
            local hf=dst.open("/"..p,"w") dst.write(hf,ac) dst.close(hf) n=n+1
          end
        end
      end
      txt(2,8,"OK: Installed "..n.." apps!",0x55FF55)
    end
  end

  computer.beep(1200,0.15)
  txt(2,10,"Done! Press any key to reboot...",0xFFFF55)
  computer.pullSignal()
  computer.shutdown(true)
end

-- Стартовый экран с таймером входа в Boot Menu
cls(0x000080,0xFFFFFF)
txt(2,2,"PLPOS UEFI BIOS v1.0",0xFFFF55)
txt(2,4,"Press any key or click for Boot & Recovery Menu...",0xCCCCCC)
computer.beep(900,0.06)

local menu=false
local dlTime=computer.uptime()+2.2
while computer.uptime()<dlTime do
  local ev={computer.pullSignal(dlTime-computer.uptime())}
  if ev[1]=="key_down" or ev[1]=="touch" then menu=true break end
end

if not menu then
  local d=findBootDrive(false)
  if d then bootFrom(d) end
  menu=true
end

while true do
  cls(0x000080,0xFFFFFF)
  txt(2,2,"=== PLPOS Boot & Recovery Menu ===",0xFFFF55)
  txt(2,4,"[1] Boot PLPOS from Hard Drive",0xFFFFFF)
  txt(2,5,"[2] Boot from Floppy Disk",0xFFFFFF)
  txt(2,6,"[3] Repair System (/init.lua only)",0x55FF55)
  txt(2,7,"[4] Full Reinstall PLPOS (Wipe & Install)",0x00FFFF)
  txt(2,8,"[5] Shutdown PC",0xFF5555)
  txt(2,10,"Press 1-5 on keyboard:",0xCCCCCC)

  local ev={computer.pullSignal()}
  if ev[1]=="key_down" then
    local ch=ev[3]
    if ch==49 then local d=findBootDrive(false) if d then bootFrom(d) end
    elseif ch==50 then local d=findBootDrive(true) if d then bootFrom(d) end
    elseif ch==51 then recover(false)
    elseif ch==52 then recover(true)
    elseif ch==53 then computer.shutdown(false) end
  end
end
]]

local win = {
  title = "PLPOS BIOS Flasher",
  status = "Insert target EEPROM chip and click [Flash BIOS]."
}

function win:flashEEPROM()
  local eepAddr = component.list("eeprom")()
  if not eepAddr then
    self.status = "ERROR: EEPROM chip not found!"
    computer.beep(300, 0.2)
    return
  end
  local eep = component.proxy(eepAddr)
  if eep.isReadOnly and eep.isReadOnly() then
    self.status = "ERROR: EEPROM is Read-Only!"
    computer.beep(300, 0.2)
    return
  end

  local size = #BIOS_CODE
  local maxS = eep.getSize and eep.getSize() or 4096
  if size > maxS then
    self.status = string.format("ERROR: Code too big (%d / %d B)!", size, maxS)
    return
  end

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
  OS.text(x + 2, y + 4, "[Flash PLPOS BIOS]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 23, y + 4, "[Reboot & Test]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 6, "Features: Boot Menu, Repair init.lua, Net Reinstall", PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 8, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end

function win:onClick(rx, ry)
  if ry >= 3 and ry <= 6 then
    if rx >= 2 and rx <= 20 then
      self:flashEEPROM()
    elseif rx >= 23 and rx <= 38 then
      computer.shutdown(true)
    end
  end
end

return win
