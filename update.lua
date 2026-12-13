-- ============================================================================
-- PLPOS 1.0 GitHub Updater (/apps/update.lua)
-- ============================================================================

local PAL = OS.PAL
local win = {
  title = "GitHub Updater",
  status = "Ready to update from GitHub."
}

function win:runUpdate()
  local inetAddr = component.list("internet")()
  if not inetAddr then
    self.status = "ERROR: Internet Card not found!"
    computer.beep(300, 0.2)
    return
  end
  if not OS.bootFS then
    self.status = "ERROR: Boot drive not found!"
    return
  end

  local inet = component.proxy(inetAddr)
  local dot = string.char(46)
  local BASE_URL = "https://raw" .. dot .. "githubusercontent" .. dot .. "com/serafimsoff-creator/plpos/main/"

  local function download(url)
    local ok, req = pcall(inet.request, url)
    if not ok or not req then return nil end
    local data = ""
    while true do
      local chunk, err = req.read(math.huge)
      if chunk then data = data .. chunk
      elseif err then return nil
      else break end
    end
    pcall(req.close)
    return data
  end

  self.status = "Downloading files.txt..."
  local listData = download(BASE_URL .. "files.txt")
  if not listData or listData == "" then
    self.status = "ERROR: Failed to fetch files.txt!"
    computer.beep(300, 0.2)
    return
  end

  if not OS.bootFS.exists("/apps") then
    OS.bootFS.makeDirectory("/apps")
  end

  local count = 0
  for line in (listData .. "\n"):gmatch("(.-)\n") do
    local path = line:gsub("\r", ""):match("^%s*(.-)%s*$")
    if path ~= "" and not path:match("^#") then
      local content = download(BASE_URL .. path)
      if content then
        local h = OS.bootFS.open("/" .. path, "w")
        if h then
          OS.bootFS.write(h, content)
          OS.bootFS.close(h)
          count = count + 1
        end
      end
    end
  end

  computer.beep(1000, 0.1)
  computer.beep(1500, 0.15)
  self.status = "Updated " .. count .. " files! Click [Reboot]."
end

function win:draw(x, y, w)
  OS.text(x + 2, y + 1, "Repository: serafimsoff-creator/plpos", PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 3, "[Update Now]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 17, y + 3, "[Reboot PC]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 5, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end

function win:onClick(rx, ry)
  if ry == 4 then
    if rx >= 3 and rx <= 14 then
      self:runUpdate()
    elseif rx >= 18 and rx <= 28 then
      computer.shutdown(true)
    end
  end
end

return win
