local PAL = OS.PAL
local win = {
  title = "System Updater",
  status = "Press [Update All] or Enter (Direct CDN, No API Limits)."
}

function win:runUpdate()
  local inetAddr = component.list("internet")()
  if not inetAddr then self.status = "ERROR: No Internet Card!" return end
  if not OS.bootFS then self.status = "ERROR: No Boot Drive!" return end

  computer.beep(800, 0.05)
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
    return
  end
  local h = OS.bootFS.open("/init.lua", "w")
  OS.bootFS.write(h, initCode)
  OS.bootFS.close(h)

  local list = dl(RAW .. "apps.txt" .. nocache)
  if not list or list == "" then
    self.status = "WARNING: init.lua OK, apps.txt missing!"
    return
  end

  if not OS.bootFS.exists("/apps") then OS.bootFS.makeDirectory("/apps") end
  local count = 0
  for line in (list .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    local path = line:match("^%s*(.-)%s*$")
    if path ~= "" then
      local code = dl(RAW .. path .. nocache)
      if code and code ~= "" then
        local f = OS.bootFS.open("/" .. path, "w")
        if f then OS.bootFS.write(f, code) OS.bootFS.close(f) count = count + 1 end
      end
    end
  end

  computer.beep(1000, 0.1)
  computer.beep(1500, 0.15)
  self.status = string.format("DONE! init.lua (%dB) + %d apps. Reboot!", #initCode, count)
end

function win:draw(x, y, w)
  OS.text(x + 2, y + 1, "Repo: serafimsoff-creator/plpos", PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 2, "Direct CDN Mode (Zero API Limits)", PAL.HIGHLIGHT, PAL.WIN_BG)
  OS.text(x + 2, y + 4, "[Update All]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 17, y + 4, "[Reboot PC]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 6, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end

function win:onClick(rx, ry)
  if ry >= 3 and ry <= 6 then
    if rx >= 2 and rx <= 16 then self:runUpdate()
    elseif rx >= 17 and rx <= 30 then computer.shutdown(true) end
  end
end

function win:onKey(_, code)
  if code == 28 then self:runUpdate() end
end

return win
