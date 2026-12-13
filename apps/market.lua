local PAL, dot = OS.PAL, string.char(46)
local RAW = "https://raw" .. dot .. "githubusercontent" .. dot .. "com/serafimsoff-creator/plpos/main/"
local GATEWAY = "https://tiny-cake-d4eeplpos" .. dot .. "serafimsoff" .. dot .. "workers" .. dot .. "dev"
local win = {
  title = "PLPOS Market",
  catalog = {},
  selected = 1,
  scroll = 1,
  visibleRows = 1,
  status = "Ready."
}

local function jsonEscape(value)
  local replacements = {
    ['"'] = '\\"',
    ["\\"] = "\\\\",
    ["/"] = "\\/",
    [string.char(8)] = "\\b",
    [string.char(9)] = "\\t",
    [string.char(10)] = "\\n",
    [string.char(12)] = "\\f",
    [string.char(13)] = "\\r"
  }
  local escaped = tostring(value):gsub('[%z\1-\31\\/" ]', function(char)
    if char ~= " " then
      return replacements[char] or string.format("\\u%04x", string.byte(char))
    end
    return char
  end)
  return escaped
end

local function jsonString(value)
  return '"' .. jsonEscape(value) .. '"'
end

local function http(url, body, headers)
  local internet = component.list("internet")()
  if not internet then return nil, "No Internet" end

  local requestHeaders = {["User-Agent"] = "PLPOS"}
  if headers then
    for key, value in pairs(headers) do requestHeaders[key] = value end
  end

  local ok, response = pcall(component.proxy(internet).request, url, body, requestHeaders)
  if not ok then return nil, tostring(response) end
  if not response then return nil, "No response" end

  local chunks = {}
  while true do
    local chunk = response.read(math.huge)
    if not chunk then break end
    chunks[#chunks + 1] = chunk
  end
  pcall(response.close)
  return table.concat(chunks)
end

local function responseOK(response)
  return response and response:match('"ok"%s*:%s*true') ~= nil
end

local function briefResponse(response)
  local message = tostring(response or "No response"):gsub("[%c]", " ")
  return unicode.sub(message, 1, 45)
end

local function saveAuth()
  if not OS.bootFS then return false end
  local file = OS.bootFS.open("/plpos_id.cfg", "w")
  if not file then return false end
  local ok = OS.bootFS.write(file, "user=" .. win.user .. "\npass=" .. win.pass .. "\n")
  OS.bootFS.close(file)
  return ok == true
end

local function loadAuth()
  if not OS.bootFS or not OS.bootFS.exists("/plpos_id.cfg") then return end
  local file = OS.bootFS.open("/plpos_id.cfg", "r")
  if not file then return end
  local data = OS.bootFS.read(file, math.huge) or ""
  OS.bootFS.close(file)
  local user = data:match("user=([^\r\n]+)")
  local pass = data:match("pass=([^\r\n]+)")
  if user and unicode.len(user) >= 3 and pass and unicode.len(pass) >= 4 then
    win.user, win.pass = user, pass
  end
end

local function keepSelectionVisible(self)
  local rows = math.max(1, self.visibleRows)
  if self.selected < self.scroll then self.scroll = self.selected end
  if self.selected >= self.scroll + rows then
    self.scroll = self.selected - rows + 1
  end
  self.scroll = math.max(1, math.min(self.scroll, math.max(1, #self.catalog - rows + 1)))
end

function win:fetchStore()
  local url = RAW .. "store" .. dot .. "txt?t=" .. math.floor(computer.uptime() * 1000)
  local raw, err = http(url)
  if not raw then
    self.status = "Store load error: " .. briefResponse(err)
    return
  end

  self.catalog = {}
  for line in (raw .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    local file, name, category, description = line:match("^([^|]+)|([^|]+)|([^|]+)|(.*)$")
    if file and file:match("^[%w_-]+%.lua$") then
      table.insert(self.catalog, {
        file = file,
        name = name,
        cat = category,
        desc = description,
        installed = OS.bootFS and OS.bootFS.exists("/apps/" .. file)
          and not OS.bootFS.isDirectory("/apps/" .. file)
      })
    end
  end

  self.selected = math.min(self.selected, math.max(1, #self.catalog))
  self.scroll = 1
  keepSelectionVisible(self)
  self.status = "Loaded " .. #self.catalog .. " apps."
end

function win:installApp(item)
  if not item then
    self.status = "No app selected."
    return
  end
  if not OS.bootFS then
    self.status = "Filesystem unavailable."
    return
  end

  local url = RAW .. "apps/" .. item.file .. "?t=" .. math.floor(computer.uptime() * 1000)
  local code, err = http(url)
  if not code then
    self.status = "Download failed: " .. briefResponse(err)
    return
  end

  local file = OS.bootFS.open("/apps/" .. item.file, "w")
  if not file then
    self.status = "Cannot write /apps/" .. item.file
    return
  end
  local ok, err = OS.bootFS.write(file, code)
  OS.bootFS.close(file)
  if not ok then
    self.status = "Write failed: " .. briefResponse(err)
    return
  end
  item.installed = true
  self.status = "Installed " .. item.name .. "!"
end

function win:deleteApp(item)
  if not item then
    self.status = "No app selected."
    return
  end
  if item.file == "exec.lua" or item.file == "market.lua" or item.file == "update.lua" then
    self.status = "Cannot delete system app."
    return
  end
  if not OS.bootFS or not OS.bootFS.exists("/apps/" .. item.file) then
    self.status = "App is not installed."
    return
  end
  if OS.bootFS.isDirectory("/apps/" .. item.file) then
    self.status = "Cannot delete a directory."
    return
  end
  local ok, err = OS.bootFS.remove("/apps/" .. item.file)
  if not ok then
    self.status = "Delete failed: " .. briefResponse(err)
    return
  end
  item.installed = false
  self.status = "Deleted " .. item.name .. "."
end

function win:loginFlow()
  OS.openDialog("Login / Register 1/2", "PLPOS ID (min 3 chars):", "", function(user)
    if not user or unicode.len(user) < 3 then
      self.status = "Login must be at least 3 characters."
      return
    end
    OS.openDialog("Login / Register 2/2", "Password (min 4 chars):", "", function(pass)
      if not pass or unicode.len(pass) < 4 then
        self.status = "Password must be at least 4 characters."
        return
      end

      local body = '{"action":"auth","user":' .. jsonString(user)
        .. ',"pass":' .. jsonString(pass) .. '}'
      local response, err = http(GATEWAY, body, {["Content-Type"] = "application/json"})
      if responseOK(response) then
        self.user, self.pass = user, pass
        self.status = saveAuth() and ("Logged in: @" .. user)
          or "Logged in; could not save credentials."
      else
        self.status = "Login failed: " .. briefResponse(response or err)
      end
    end)
  end)
end

function win:publishFlow()
  if not self.user or not self.pass then
    self:loginFlow()
    return
  end
  if not OS.bootFS then
    self.status = "Filesystem unavailable."
    return
  end

  OS.openDialog("Publish 1/4", "Path to .lua file:", "/apps/", function(path)
    if not path or path == "" or not OS.bootFS.exists(path) then
      self.status = "File not found."
      return
    end
    if OS.bootFS.isDirectory(path) or not path:match("%.lua$") then
      self.status = "Choose a .lua file, not a folder."
      return
    end

    local file = OS.bootFS.open(path, "r")
    if not file then
      self.status = "Cannot read file."
      return
    end
    local code = OS.bootFS.read(file, math.huge) or ""
    OS.bootFS.close(file)
    local filename = path:match("([^/]+)$")
    if not filename then
      self.status = "Invalid file path."
      return
    end

    OS.openDialog("Publish 2/4", "Program title:", filename:gsub("%.lua$", ""), function(title)
      if not title or title == "" then
        self.status = "Program title is required."
        return
      end
      OS.openDialog("Publish 3/4", "Category: Games / Tools / System / Network", "Tools", function(category)
        if category ~= "Games" and category ~= "Tools"
          and category ~= "System" and category ~= "Network" then
          self.status = "Invalid category."
          return
        end
        OS.openDialog("Publish 4/4", "Short description:", "", function(description)
          if not description or description == "" then
            self.status = "Description is required."
            return
          end

          local body = '{"action":"publish","user":' .. jsonString(self.user)
            .. ',"pass":' .. jsonString(self.pass)
            .. ',"file":' .. jsonString(filename)
            .. ',"title":' .. jsonString(title)
            .. ',"cat":' .. jsonString(category)
            .. ',"desc":' .. jsonString(description)
            .. ',"code":' .. jsonString(code) .. '}'
          local response, err = http(GATEWAY, body, {["Content-Type"] = "application/json"})
          if responseOK(response) then
            self.status = "Published successfully."
          else
            self.status = "Publish failed: " .. briefResponse(response or err)
          end
        end)
      end)
    end)
  end)
end

loadAuth()
win:fetchStore()

function win:draw(x, y, w, h)
  OS.rect(x, y, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")

  local labels = {"[Ref]", "[Get]", "[Del]"}
  if self.user then
    local available = math.max(0, w - 2)
    local nicknameWidth = math.max(3, available - 29)
    local nickname = self.user
    if unicode.len(nickname) + 3 > nicknameWidth then
      local keep = math.max(0, nicknameWidth - 5)
      nickname = "[@" .. unicode.sub(self.user, 1, keep) .. "..]"
      if nicknameWidth == 3 then nickname = "[@]" end
    else
      nickname = "[@" .. nickname .. "]"
    end
    labels[#labels + 1] = nickname
    labels[#labels + 1] = "[+Publish]"
  else
    labels[#labels + 1] = "[Login / Register]"
  end

  self.toolbarButtons = {}
  local position = 2
  for index, label in ipairs(labels) do
    local length = unicode.len(label)
    self.toolbarButtons[index] = {first = position, last = position + length - 1}
    OS.text(x + position - 1, y, label, PAL.WIN_FG, PAL.MENU_BG)
    position = position + length + 1
  end

  self.visibleRows = math.max(0, h - 4)
  keepSelectionVisible(self)
  for row = 1, self.visibleRows do
    local index = self.scroll + row - 1
    local item = self.catalog[index]
    if item then
      local selected = index == self.selected
      local fg = selected and PAL.HIGH_TXT or PAL.WIN_FG
      local bg = selected and PAL.HIGHLIGHT or PAL.WIN_BG
      OS.rect(x, y + row, w, 1, bg, fg, " ")
      local label = string.format("[%s] %s %s", item.cat, item.name, item.installed and "[OK]" or "[GET]")
      OS.text(x + 1, y + row, unicode.sub(label, 1, math.max(0, w - 2)), fg, bg)
    end
  end

  local current = self.catalog[self.selected]
  OS.rect(x, y + h - 3, w, 2, PAL.MENU_BG, PAL.WIN_FG, " ")
  if current then
    OS.text(x + 1, y + h - 3, unicode.sub(current.desc, 1, math.max(0, w - 2)), PAL.WIN_FG, PAL.MENU_BG)
  end
  OS.text(x + 1, y + h - 1, unicode.sub(self.status, 1, math.max(0, w - 2)), PAL.ACCENT, PAL.MENU_BG)
end

function win:onClick(rx, ry, _, h)
  if ry == 1 then
    for index, button in ipairs(self.toolbarButtons or {}) do
      if rx >= button.first and rx <= button.last then
        if index == 1 then self:fetchStore()
        elseif index == 2 then self:installApp(self.catalog[self.selected])
        elseif index == 3 then self:deleteApp(self.catalog[self.selected])
        elseif self.user and index == 5 then self:publishFlow()
        elseif not self.user and index == 4 then self:loginFlow() end
        return
      end
    end
  elseif ry >= 2 and ry <= h - 4 then
    local index = self.scroll + ry - 2
    if self.catalog[index] then
      self.selected = index
      keepSelectionVisible(self)
    end
  end
end

function win:onKey(_, code)
  if code == 200 and self.selected > 1 then
    self.selected = self.selected - 1
    keepSelectionVisible(self)
  elseif code == 208 and self.selected < #self.catalog then
    self.selected = self.selected + 1
    keepSelectionVisible(self)
  elseif code == 28 then
    self:installApp(self.catalog[self.selected])
  end
end

function win:onScroll(x, _, direction)
  local delta = direction or x
  if type(delta) ~= "number" then return end
  if delta > 0 and self.selected > 1 then
    self.selected = self.selected - 1
  elseif delta < 0 and self.selected < #self.catalog then
    self.selected = self.selected + 1
  end
  keepSelectionVisible(self)
end

return win
