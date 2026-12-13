local PAL = OS.PAL
local RAW_URL = "https://raw.githubusercontent.com/serafimsoff-creator/plpos/main/"

local win = {
  title = "System Updater",
  status = "Press [Update All] or Enter."
}

math.randomseed(math.floor(computer.uptime() * 1000))

local function download(path)
  local address = component.list("internet")()
  if not address then
    return nil, "No Internet Card."
  end

  local url = RAW_URL .. path .. "?t=" .. tostring(math.random(1, 2147483647))
  local ok, response = pcall(component.proxy(address).request, url)
  if not ok then
    return nil, tostring(response)
  end
  if not response then
    return nil, "No response."
  end

  if response.finishConnect then
    local deadline = computer.uptime() + 5
    local connected = false
    while computer.uptime() < deadline do
      local finishOK, ready, err = pcall(response.finishConnect)
      if not finishOK then
        pcall(response.close)
        return nil, tostring(ready)
      end
      if ready then
        connected = true
        break
      end
      if err then
        pcall(response.close)
        return nil, tostring(err)
      end
      computer.pullSignal(0.05)
    end
    if not connected then
      pcall(response.close)
      return nil, "Connection timed out."
    end
  end

  local chunks = {}
  while true do
    local readOK, chunk = pcall(response.read, 2048)
    if not readOK then
      pcall(response.close)
      return nil, tostring(chunk)
    end
    if not chunk then break end
    chunks[#chunks + 1] = chunk
  end
  pcall(response.close)
  return table.concat(chunks)
end

local function writeFile(path, contents)
  local openOK, file, err = pcall(OS.bootFS.open, path, "w")
  if not openOK then
    return false, tostring(file)
  end
  if not file then
    return false, tostring(err or "Could not open file.")
  end

  local writeOK, ok, writeError = pcall(OS.bootFS.write, file, contents)
  local closeOK, closed, closeError = pcall(OS.bootFS.close, file)
  if not writeOK then
    return false, tostring(ok)
  end
  if not ok then
    return false, tostring(writeError or "Could not write file.")
  end
  if not closeOK or not closed then
    return false, tostring(closeError or closed)
  end
  return true
end

local function appFilename(entry)
  return entry:match("^apps/([%w_-]+%.lua)$")
    or entry:match("^([%w_-]+%.lua)$")
end

function win:runUpdate()
  if not OS.bootFS then
    self.status = "ERROR: Boot filesystem unavailable."
    return
  end

  self.status = "Downloading init.lua..."
  local initCode, err = download("init.lua")
  if not initCode then
    self.status = "ERROR: init.lua: " .. unicode.sub(err, 1, 30)
    return
  end

  local initChunk, syntaxError = load(initCode, "=/init.lua")
  if not initChunk then
    self.status = "ERROR: Invalid init.lua: " .. unicode.sub(tostring(syntaxError), 1, 24)
    return
  end

  self.status = "Downloading apps.txt..."
  local appList
  appList, err = download("apps.txt")
  if not appList then
    self.status = "ERROR: apps.txt: " .. unicode.sub(err, 1, 30)
    return
  end

  local apps = {}
  for line in (appList .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    local entry = line:match("^%s*(.-)%s*$")
    if entry ~= "" then
      local filename = appFilename(entry)
      if not filename then
        self.status = "ERROR: Invalid app entry: " .. unicode.sub(entry, 1, 24)
        return
      end

      self.status = "Downloading " .. filename .. "..."
      local code
      code, err = download(entry)
      if not code then
        self.status = "ERROR: " .. filename .. ": " .. unicode.sub(err, 1, 24)
        return
      end
      apps[#apps + 1] = {filename = filename, code = code}
    end
  end

  local madeDirectory, directoryError = OS.bootFS.makeDirectory("/apps")
  if not madeDirectory and not OS.bootFS.exists("/apps") then
    self.status = "ERROR: /apps: " .. tostring(directoryError or "Cannot create directory.")
    return
  end

  local saved, saveError = writeFile("/init.lua", initCode)
  if not saved then
    self.status = "ERROR: /init.lua: " .. unicode.sub(saveError, 1, 30)
    return
  end

  for _, app in ipairs(apps) do
    saved, saveError = writeFile("/apps/" .. app.filename, app.code)
    if not saved then
      self.status = "ERROR: " .. app.filename .. ": " .. unicode.sub(saveError, 1, 24)
      return
    end
  end

  for _, retired in ipairs({"hello.lua", "market.lua"}) do
    local path = "/apps/" .. retired
    if OS.bootFS.exists(path) then
      local removed, removeError = OS.bootFS.remove(path)
      if not removed then
        self.status = "Updated; cannot remove " .. retired .. ": " .. unicode.sub(tostring(removeError), 1, 18)
        return
      end
    end
  end

  computer.beep(1200, 0.15)
  self.status = "DONE! init.lua + " .. #apps .. " apps. Reboot!"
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
  if code == 28 then
    self:runUpdate()
  end
end

return win
