local PAL = OS.PAL
local RAW_URL = "https://raw.githubusercontent.com/serafimsoff-creator/plpos/main/"

local win = {
  title = "System Updater",
  status = "Press [Update All] or Enter."
}

local function closeResponse(response)
  if response and response.close then pcall(response.close) end
end

local function download(path)
  local address = component.list("internet")()
  if not address then return nil, "No Internet Card." end

  local url = RAW_URL .. path .. "?t=" .. tostring(math.floor(computer.uptime() * 1000))
  local requestOK, response, requestResult = pcall(component.proxy(address).request, url)
  if not requestOK then return nil, tostring(response) end
  local iterator
  if type(response) == "function" then
    iterator, response = response, requestResult
  end
  if not response and not iterator then
    return nil, tostring(requestResult or "No response from server.")
  end

  if response and response.finishConnect then
    local deadline = computer.uptime() + 10
    local connected = false
    while computer.uptime() < deadline do
      local finishOK, ready, connectError = pcall(response.finishConnect)
      if not finishOK or connectError then
        closeResponse(response)
        return nil, tostring(connectError or ready or "Connection failed.")
      end
      if ready then
        connected = true
        break
      end
      computer.pullSignal(0.05)
    end
    if not connected then
      closeResponse(response)
      return nil, "Connection timed out."
    end
  end

  local chunks = {}
  if response and response.read then
    while true do
      local readOK, chunk, readError = pcall(response.read, 2048)
      if not readOK then
        closeResponse(response)
        return nil, tostring(chunk)
      end
      if not chunk then
        closeResponse(response)
        if readError then return nil, tostring(readError) end
        break
      end
      chunks[#chunks + 1] = chunk
    end
  elseif iterator then
    local readOK, readError = pcall(function()
      for chunk in iterator do chunks[#chunks + 1] = chunk end
    end)
    if not readOK then
      closeResponse(response)
      return nil, tostring(readError)
    end
    closeResponse(response)
  else
    return nil, "Invalid response from server."
  end

  local data = table.concat(chunks)
  if data == "" then return nil, "Server returned an empty file." end
  return data
end

local function ensureDirectory(fs, path)
  if fs.exists(path) then
    return fs.isDirectory(path), "Path is not a directory: " .. path
  end
  local ok, err = fs.makeDirectory(path)
  if not ok and not fs.exists(path) then
    return false, tostring(err or "Cannot create " .. path)
  end
  return true
end

local function writeFile(fs, path, contents)
  local openOK, file, openError = pcall(fs.open, path, "w")
  if not openOK then return false, tostring(file) end
  if not file then return false, tostring(openError or "Cannot open " .. path) end

  local writeOK, result, writeError = pcall(fs.write, file, contents)
  local closeOK, closeResult, closeError = pcall(fs.close, file)
  if not writeOK then return false, tostring(result) end
  if not result then return false, tostring(writeError or "Cannot write " .. path) end
  if not closeOK or closeResult == false then
    return false, tostring(closeError or "Cannot close " .. path)
  end
  return true
end

local function rename(fs, from, to)
  local callOK, result, err = pcall(fs.rename, from, to)
  if not callOK then return false, tostring(result) end
  if not result then return false, tostring(err or "Rename failed.") end
  return true
end

local function removeTree(fs, path)
  if not fs.exists(path) then return true end
  if fs.isDirectory(path) then
    for _, child in ipairs(fs.list(path) or {}) do
      local clean = child:gsub("/$", "")
      local ok, err = removeTree(fs, path .. "/" .. clean)
      if not ok then return false, err end
    end
  end
  local ok, err = fs.remove(path)
  if not ok then return false, tostring(err or "Cannot remove " .. path) end
  return true
end

local function appFilename(entry)
  return entry:match("^apps/([%w_-]+%.lua)$")
    or entry:match("^([%w_-]+%.lua)$")
end

local function restore(fs, entries)
  local errors = {}
  for i = #entries, 1, -1 do
    local entry = entries[i]
    if entry.installed and fs.exists(entry.target) then
      local ok, err = fs.remove(entry.target)
      if not ok then
        errors[#errors + 1] = tostring(err or ("Cannot remove " .. entry.target))
      end
    end
    if entry.backedUp and fs.exists(entry.backup) then
      local ok, err = rename(fs, entry.backup, entry.target)
      if not ok then errors[#errors + 1] = entry.target .. ": " .. err end
    end
  end
  return #errors == 0, table.concat(errors, "; ")
end

function win:runUpdate()
  local fs = OS.bootFS
  if not fs then
    self.status = "ERROR: Boot filesystem unavailable."
    return
  end
  if not fs.rename then
    self.status = "ERROR: Filesystem does not support safe updates."
    return
  end

  self.status = "Downloading init.lua..."
  local initCode, err = download("init.lua")
  if not initCode then
    self.status = "ERROR: init.lua: " .. unicode.sub(tostring(err or "Unknown download error."), 1, 26)
    return
  end
  local initChunk, syntaxError = load(initCode, "=/init.lua")
  if not initChunk then
    self.status = "ERROR: Invalid init.lua: " .. unicode.sub(tostring(syntaxError), 1, 20)
    return
  end

  self.status = "Downloading apps.txt..."
  local appList
  appList, err = download("apps.txt")
  if not appList then
    self.status = "ERROR: apps.txt: " .. unicode.sub(tostring(err or "Unknown download error."), 1, 26)
    return
  end

  local apps, seen = {}, {}
  for line in (appList .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    local entry = line:match("^%s*(.-)%s*$")
    if entry ~= "" and not entry:match("^#") then
      local filename = appFilename(entry)
      if not filename or seen[filename] then
        self.status = "ERROR: Invalid app entry: " .. unicode.sub(entry, 1, 20)
        return
      end
      seen[filename] = true
      self.status = "Downloading " .. filename .. "..."
      local code
      code, err = download(entry)
      if not code then
        self.status = "ERROR: " .. filename .. ": "
          .. unicode.sub(tostring(err or "Unknown download error."), 1, 20)
        return
      end
      local appChunk, appSyntaxError = load(code, "=" .. filename)
      if not appChunk then
        self.status = "ERROR: Invalid " .. filename .. ": "
          .. unicode.sub(tostring(appSyntaxError), 1, 16)
        return
      end
      apps[#apps + 1] = {path = "/apps/" .. filename, contents = code}
    end
  end
  if #apps == 0 then
    self.status = "ERROR: apps.txt contains no apps."
    return
  end

  local stageRoot = "/.plpos-update-" .. tostring(math.floor(computer.uptime() * 1000))
  if fs.exists(stageRoot) then
    self.status = "ERROR: Update staging path already exists."
    return
  end
  local ok, stageError = ensureDirectory(fs, stageRoot)
  if not ok then
    self.status = "ERROR: " .. unicode.sub(tostring(stageError), 1, 30)
    return
  end
  for _, dir in ipairs({stageRoot .. "/new/apps", stageRoot .. "/backup/apps"}) do
    ok, stageError = ensureDirectory(fs, dir)
    if not ok then
      removeTree(fs, stageRoot)
      self.status = "ERROR: " .. unicode.sub(tostring(stageError), 1, 30)
      return
    end
  end

  local entries = {}
  for _, app in ipairs(apps) do entries[#entries + 1] = app end
  entries[#entries + 1] = {path = "/init.lua", contents = initCode}

  for _, entry in ipairs(entries) do
    local staged = stageRoot .. "/new" .. entry.path
    ok, stageError = writeFile(fs, staged, entry.contents)
    if not ok then
      removeTree(fs, stageRoot)
      self.status = "ERROR: Stage failed: " .. unicode.sub(tostring(stageError), 1, 22)
      return
    end
    entry.staged = staged
    entry.target = entry.path
    entry.backup = stageRoot .. "/backup" .. entry.path
  end

  local committed = {}
  for _, entry in ipairs(entries) do
    if fs.exists(entry.target) then
      local backedUp, backupError = rename(fs, entry.target, entry.backup)
      if not backedUp then
        local restored, restoreError = restore(fs, committed)
        removeTree(fs, stageRoot)
        self.status = restored
          and ("ERROR: Backup failed: " .. unicode.sub(backupError, 1, 20))
          or ("ROLLBACK ERROR: " .. unicode.sub(restoreError, 1, 20))
        return
      end
      entry.backedUp = true
    end
    committed[#committed + 1] = entry

    local installed, installError = rename(fs, entry.staged, entry.target)
    if not installed then
      local restored, restoreError = restore(fs, committed)
      if restored then removeTree(fs, stageRoot) end
      self.status = restored
        and ("ERROR: Install failed: " .. unicode.sub(installError, 1, 20))
        or ("ROLLBACK ERROR: Keep " .. unicode.sub(stageRoot, 1, 20))
      return
    end
    entry.installed = true
  end

  local cleaned, cleanupError = removeTree(fs, stageRoot)
  if not cleaned then
    self.status = "Updated; backup cleanup failed: " .. unicode.sub(tostring(cleanupError), 1, 16)
    return
  end
  computer.beep(1200, 0.15)
  self.status = "DONE! " .. #apps .. " apps + init.lua. Reboot!"
end

function win:draw(x, y, w)
  OS.text(x + 2, y + 1, "Source: serafimsoff-creator/plpos", PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 3, "[Update All]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 17, y + 3, "[Reboot PC]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 5, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end

function win:onClick(rx, ry)
  if ry >= 3 and ry <= 5 then
    if rx >= 2 and rx <= 16 then
      self:runUpdate()
    elseif rx >= 17 and rx <= 30 then
      computer.shutdown(true)
    end
  end
end

function win:onKey(_, code)
  if code == 28 then self:runUpdate() end
end

return win
