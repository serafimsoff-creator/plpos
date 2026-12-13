local PAL, dot = OS.PAL, string.char(46)
local RAW = "https://raw" .. dot .. "githubusercontent" .. dot .. "com/serafimsoff-creator/plpos/main/"

local win = {
  title = "System Updater",
  status = "Press [Update All] or Enter."
}

local function dl(url)
  local ia = component.list("internet")()
  if not ia then return nil end
  local nc = "?t=" .. tostring(math.floor(computer.uptime() * 1000))
  local ok, r = pcall(component.proxy(ia).request, url .. nc)
  if not ok or not r then return nil end
  local d = ""
  repeat
    local c = r.read(math.huge)
    d = d .. (c or "")
  until not c
  pcall(r.close)
  return d
end

function win:runUpdate()
  if not OS.bootFS then self.status = "ERROR: No HDD!" return end
  computer.beep(800, 0.05)
<<<<<<< HEAD
  local inet = component.proxy(inetAddr)
  local nocache = "?t=" .. tostring(math.floor(computer.uptime() * 1000))
  local RAW = "https://raw.githubusercontent.com/serafimsoff-creator/plpos/main/"

  local function dl(url)
    local ok, req = pcall(inet.request, url)
    if not ok or not req then return nil end
    local d = ""
    while true do
      local c, e = req.read(math.huge)
      if c then d = d .. c elseif e then return nil else break end
    end
    pcall(req.close)
    return d
  end

  local initCode = dl(RAW .. "init.lua" .. nocache)
  if not initCode or #initCode < 100 then
    self.status = "ERROR: Failed to download /init.lua!"
=======

  local ic = dl(RAW .. "init" .. dot .. "lua")
  if not ic or #ic < 100 or not load(ic) then
    self.status = "ERROR: Bad init.lua!"
>>>>>>> a649051 (Update biosflash and update.lua)
    return
  end
  local f = OS.bootFS.open("/init.lua", "w")
  OS.bootFS.write(f, ic)
  OS.bootFS.close(f)

<<<<<<< HEAD
  local list = dl(RAW .. "apps.txt" .. nocache)
  if not list or list == "" then
    self.status = "WARNING: init.lua OK, apps.txt missing!"
=======
  local lst = dl(RAW .. "apps" .. dot .. "txt")
  if not lst or lst == "" then
    self.status = "ERROR: Cannot read apps.txt!"
>>>>>>> a649051 (Update biosflash and update.lua)
    return
  end

  if not OS.bootFS.exists("/apps") then OS.bootFS.makeDirectory("/apps") end
  local n = 0
  for line in (lst .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    local p = line:match("^%s*(.-)%s*$")
    if p ~= "" then
      local code = dl(RAW .. p)
      if code and #code > 10 then
        local hf = OS.bootFS.open("/" .. p, "w")
        if hf then OS.bootFS.write(hf, code) OS.bootFS.close(hf) n = n + 1 end
      end
    end
  end

  computer.beep(1200, 0.15)
  self.status = string.format("DONE! init.lua + %d apps. Reboot!", n)
end

function win:draw(x, y, w)
  OS.text(x + 2, y + 1, "Source: serafimsoff-creator/plpos (apps.txt)", PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 3, "[Update All]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 17, y + 3, "[Reboot PC]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 5, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end

function win:onClick(rx, ry)
  if ry >= 3 and ry <= 5 then
    if rx >= 2 and rx <= 16 then self:runUpdate()
    elseif rx >= 17 and rx <= 30 then computer.shutdown(true) end
  end
end

function win:onKey(_, code)
  if code == 28 then self:runUpdate() end
end

return win
local PAL, dot = OS.PAL, string.char(46)
local RAW = "https://raw" .. dot .. "githubusercontent" .. dot .. "com/serafimsoff-creator/plpos/main/"

local win = {
  title = "System Updater",
  status = "Press [Update All] or Enter."
}

local function dl(url)
  local ia = component.list("internet")()
  if not ia then return nil end
  local nc = "?t=" .. tostring(math.floor(computer.uptime() * 1000))
  local ok, r = pcall(component.proxy(ia).request, url .. nc)
  if not ok or not r then return nil end
  local d = ""
  repeat
    local c = r.read(math.huge)
    d = d .. (c or "")
  until not c
  pcall(r.close)
  return d
end

function win:runUpdate()
  if not OS.bootFS then self.status = "ERROR: No HDD!" return end
  computer.beep(800, 0.05)

  local ic = dl(RAW .. "init" .. dot .. "lua")
  if not ic or #ic < 100 or not load(ic) then
    self.status = "ERROR: Bad init.lua!"
    return
  end
  local f = OS.bootFS.open("/init.lua", "w")
  OS.bootFS.write(f, ic)
  OS.bootFS.close(f)

  local lst = dl(RAW .. "apps" .. dot .. "txt")
  if not lst or lst == "" then
    self.status = "ERROR: Cannot read apps.txt!"
    return
  end

  if not OS.bootFS.exists("/apps") then OS.bootFS.makeDirectory("/apps") end
  local n = 0
  for line in (lst .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    local p = line:match("^%s*(.-)%s*$")
    if p ~= "" then
      local code = dl(RAW .. p)
      if code and #code > 10 then
        local hf = OS.bootFS.open("/" .. p, "w")
        if hf then OS.bootFS.write(hf, code) OS.bootFS.close(hf) n = n + 1 end
      end
    end
  end

  computer.beep(1200, 0.15)
  self.status = string.format("DONE! init.lua + %d apps. Reboot!", n)
end

function win:draw(x, y, w)
  OS.text(x + 2, y + 1, "Source: serafimsoff-creator/plpos (apps.txt)", PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 3, "[Update All]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 17, y + 3, "[Reboot PC]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 5, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end

function win:onClick(rx, ry)
  if ry >= 3 and ry <= 5 then
    if rx >= 2 and rx <= 16 then self:runUpdate()
    elseif rx >= 17 and rx <= 30 then computer.shutdown(true) end
  end
end

function win:onKey(_, code)
  if code == 28 then self:runUpdate() end
end

return win
