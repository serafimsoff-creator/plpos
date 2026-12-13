-- ============================================================================
-- PLPOS 1.0 Standalone Installer (/apps/setup.lua)
-- ============================================================================

local PAL = OS.PAL

local win = {
  title = "PLPOS 1.0 Setup",
  drives = {},
  selected = 1,
  status = "Select target drive and click [Install]"
}

function win:scanDrives()
  self.drives = {}
  for addr in component.list("filesystem") do
    if addr ~= computer.tmpAddress() then
      local p = component.proxy(addr)
      local isBoot = (addr == OS.bootAddr)
      local hasOS = p.exists("/init.lua") and p.exists("/apps")
      table.insert(self.drives, {
        addr = addr,
        proxy = p,
        label = p.getLabel() or "No Label",
        totalKB = math.floor(p.spaceTotal() / 1024),
        usedKB = math.floor(p.spaceUsed() / 1024),
        isRO = p.isReadOnly(),
        isBoot = isBoot,
        hasOS = hasOS
      })
    end
  end
  if self.selected > #self.drives then
    self.selected = math.max(1, #self.drives)
  end
end
win:scanDrives()

local function copyFile(srcFS, srcPath, dstFS, dstPath)
  local hIn = srcFS.open(srcPath, "r")
  if not hIn then return false end
  local hOut = dstFS.open(dstPath, "w")
  if not hOut then
    srcFS.close(hIn)
    return false
  end
  local ok = true
  while true do
    local chunk, readError = srcFS.read(hIn, math.huge)
    if not chunk then
      if readError then ok = false end
      break
    end
    local writeOK = dstFS.write(hOut, chunk)
    if not writeOK then
      ok = false
      break
    end
  end
  srcFS.close(hIn)
  local closeOK = dstFS.close(hOut)
  return ok and closeOK ~= false
end

local function removeTree(fs, path)
  if fs.isDirectory(path) then
    for _, child in ipairs(fs.list(path) or {}) do
      local clean = child:gsub("/$", "")
      local ok, err = removeTree(fs, path == "/" and ("/" .. clean) or (path .. "/" .. clean))
      if not ok then return false, err end
    end
  end
  return fs.remove(path)
end

function win:installTo(target)
  if not OS.bootFS then
    self.status = "ERROR: Source system drive not found!"
    return
  end
  if target.isBoot then
    self.status = "ERROR: Cannot overwrite active boot drive!"
    computer.beep(300, 0.2)
    return
  end
  if target.isRO then
    self.status = "ERROR: Drive is Read-Only!"
    computer.beep(300, 0.2)
    return
  end

  local dst = target.proxy
  self.status = "Installing on " .. target.addr:sub(1, 6) .. "..."

  if not dst.exists("/apps") then
    local ok, err = dst.makeDirectory("/apps")
    if not ok then
      self.status = "ERROR: Cannot create /apps: " .. tostring(err)
      return
    end
  end
  if dst.setLabel then pcall(dst.setLabel, "PLPOS 1.0") end

  -- Копирование ядра /init.lua
  if not copyFile(OS.bootFS, "/init.lua", dst, "/init.lua") then
    self.status = "ERROR: Failed to copy /init.lua!"
    return
  end

  -- Копирование всех программ из /apps/
  local count, failures = 0, {}
  for _, file in ipairs(OS.bootFS.list("/apps") or {}) do
    local clean = file:gsub("/$", "")
    if copyFile(OS.bootFS, "/apps/" .. clean, dst, "/apps/" .. clean) then
      count = count + 1
    else
      table.insert(failures, clean)
    end
  end

  if #failures == 0 then
    for _, retired in ipairs({"hello.lua", "market.lua"}) do
      local path = "/apps/" .. retired
      if dst.exists(path) then
        local ok, err = dst.remove(path)
        if not ok then
          table.insert(failures, retired .. " cleanup: " .. tostring(err))
        end
      end
    end
  end

  if #failures > 0 then
    self.status = string.format("INCOMPLETE: %d apps copied; failed: %s", count, table.concat(failures, ", "))
    computer.beep(300, 0.2)
    self:scanDrives()
    return
  end
  computer.beep(1000, 0.1)
  computer.beep(1500, 0.15)
  self.status = string.format("SUCCESS! Installed %d apps to %s", count, target.addr:sub(1, 6))
  self:scanDrives()
end

function win:formatDrive(target)
  if target.isBoot or target.isRO then
    self.status = "ERROR: Drive is protected or active!"
    computer.beep(300, 0.2)
    return
  end
  for _, item in ipairs(target.proxy.list("/") or {}) do
    local path = "/" .. item:gsub("/$", "")
    local ok, err = removeTree(target.proxy, path)
    if not ok then
      self.status = "ERROR: Cannot remove " .. item .. ": " .. tostring(err)
      computer.beep(300, 0.2)
      return
    end
  end
  pcall(target.proxy.setLabel, "Empty")
  computer.beep(800, 0.1)
  self.status = "Formatted drive " .. target.addr:sub(1, 6)
  self:scanDrives()
end

function win:draw(x, y, w, h)
  -- Верхняя панель действий
  OS.rect(x, y, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  OS.text(x + 1, y, "[Install OS]  [Format]  [Rescan]  [Reboot]", PAL.WIN_FG, PAL.MENU_BG)

  OS.text(x + 1, y + 1, "Connected Drives & Floppies:", PAL.HIGHLIGHT, PAL.WIN_BG)

  -- Список дисков
  for i, d in ipairs(self.drives) do
    local rowY = y + 2 + i
    if rowY < y + h - 2 then
      local isSel = (i == self.selected)
      local bg = isSel and PAL.HIGHLIGHT or PAL.WIN_BG
      local fg = isSel and PAL.HIGH_TXT or PAL.WIN_FG
      OS.rect(x, rowY, w, 1, bg, fg, " ")

      local tag = d.isBoot and "[BOOT]" or (d.isRO and "[RO]" or (d.hasOS and "[PLPOS]" or "[FREE]"))
      local line = string.format("%s %s (%s) %d/%dKB", tag, d.label, d.addr:sub(1, 6), d.usedKB, d.totalKB)
      OS.text(x + 1, rowY, unicode.sub(line, 1, w - 2), fg, bg)
    end
  end

  -- Нижняя строка статуса
  OS.rect(x, y + h - 1, w, 1, PAL.MENU_BG, PAL.ACCENT, " ")
  OS.text(x + 1, y + h - 1, unicode.sub(self.status, 1, w - 2), PAL.ACCENT, PAL.MENU_BG)
end

function win:onClick(rx, ry)
  local target = self.drives[self.selected]
  if ry == 1 then
    if rx >= 2 and rx <= 13 and target then
      OS.openDialog("Install PLPOS", "Install on " .. target.label .. "? Type YES:", "", function(answer)
        if answer == "YES" then self:installTo(target) end
      end)
    elseif rx >= 16 and rx <= 23 and target then
      OS.openDialog("Format drive", "Erase " .. target.label .. "? Type ERASE:", "", function(answer)
        if answer == "ERASE" then self:formatDrive(target) end
      end)
    elseif rx >= 26 and rx <= 33 then
      self:scanDrives()
      self.status = "Drives rescanned."
    elseif rx >= 36 and rx <= 43 then
      computer.shutdown(true)
    end
  elseif ry >= 3 then
    local idx = ry - 2
    if self.drives[idx] then
      self.selected = idx
    end
  end
end

function win:onKey(_, code)
  if code == 200 and self.selected > 1 then
    self.selected = self.selected - 1
  elseif code == 208 and self.selected < #self.drives then
    self.selected = self.selected + 1
  elseif code == 28 and self.drives[self.selected] then
    self:installTo(self.drives[self.selected])
  end
end

return win

