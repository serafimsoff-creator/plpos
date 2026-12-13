-- ============================================================================
-- PLPOS 1.0 Modular Kernel v2.1 (Auto Tier 1/2/3 + Double Buffering)
-- ============================================================================


local gpu = component.proxy(component.list("gpu")())
local screen = component.list("screen")()
gpu.bind(screen)

local maxW, maxH = gpu.maxResolution()
local W = math.min(maxW, 80)
local H = math.min(maxH, 25)
gpu.setResolution(W, H)

local isTier1 = (gpu.maxDepth() == 1) or (W < 60)

local bootAddr = computer.getBootAddress and computer.getBootAddress()
if not bootAddr then
  for addr in component.list("filesystem") do
    if addr ~= computer.tmpAddress() then
      bootAddr = addr
      break
    end
  end
end
local bootFS = bootAddr and component.proxy(bootAddr) or nil

-- ============================================================================
-- Двойной буфер экрана (Double Buffering — без мерцания)
-- ============================================================================
local curCh, curFg, curBg = {}, {}, {}
local oldCh, oldFg, oldBg = {}, {}, {}

for y = 1, H do
  curCh[y], curFg[y], curBg[y] = {}, {}, {}
  oldCh[y], oldFg[y], oldBg[y] = {}, {}, {}
  for x = 1, W do
    curCh[y][x], curFg[y][x], curBg[y][x] = " ", 0xFFFFFF, 0x000000
    oldCh[y][x], oldFg[y][x], oldBg[y][x] = "\0", -1, -1
  end
end

local function flushScreen()
  local lastFg, lastBg = -1, -1
  for y = 1, H do
    local x = 1
    while x <= W do
      local ch = curCh[y][x]
      local fg = curFg[y][x]
      local bg = curBg[y][x]
      if ch ~= oldCh[y][x] or fg ~= oldFg[y][x] or bg ~= oldBg[y][x] then
        local run = {ch}
        oldCh[y][x], oldFg[y][x], oldBg[y][x] = ch, fg, bg
        local nx = x + 1
        while nx <= W do
          local nch, nfg, nbg = curCh[y][nx], curFg[y][nx], curBg[y][nx]
          if (nch ~= oldCh[y][nx] or nfg ~= oldFg[y][nx] or nbg ~= oldBg[y][nx])
             and nbg == bg and (nch == " " or nfg == fg) then
            table.insert(run, nch)
            oldCh[y][nx], oldFg[y][nx], oldBg[y][nx] = nch, nfg, nbg
            nx = nx + 1
          else
            break
          end
        end
        if bg ~= lastBg then gpu.setBackground(bg) lastBg = bg end
        if fg ~= lastFg then gpu.setForeground(fg) lastFg = fg end
        gpu.set(x, y, table.concat(run))
        x = nx
      else
        x = x + 1
      end
    end
  end
end

-- ============================================================================
-- Палитра (автоматически подстраивается под Tier 1 и Tier 2/3)
-- ============================================================================
local palette = isTier1 and {
  DESKTOP   = 0x000000,
  WIN_BG    = 0x000000,
  WIN_FG    = 0xFFFFFF,
  TITLE_ACT = 0xFFFFFF,
  TITLE_INA = 0x000000,
  TITLE_TXT = 0x000000,
  MENU_BG   = 0xFFFFFF,
  BORDER    = 0xFFFFFF,
  HIGHLIGHT = 0xFFFFFF,
  HIGH_TXT  = 0x000000,
  ACCENT    = 0xFFFFFF
} or {
  DESKTOP   = 0x008080,
  WIN_BG    = 0xFFFFFF,
  WIN_FG    = 0x000000,
  TITLE_ACT = 0x000080,
  TITLE_INA = 0x808080,
  TITLE_TXT = 0xFFFFFF,
  MENU_BG   = 0xC0C0C0,
  BORDER    = 0x000000,
  HIGHLIGHT = 0x0000AA,
  HIGH_TXT  = 0xFFFFFF,
  ACCENT    = 0xAA0000
}

_G.OS = {
  W = W,
  H = H,
  isTier1 = isTier1,
  bootAddr = bootAddr,
  bootFS = bootFS,
  timeOffset = 0,
  timeMode = "real",
  PAL = palette
}

if bootFS and bootFS.exists("/time.cfg") then
  local hf = bootFS.open("/time.cfg", "r")
  if hf then
    local cfg = bootFS.read(hf, math.huge) or ""
    bootFS.close(hf)
    OS.timeOffset = tonumber(cfg:match("offset=([%-0-9]+)")) or 0
    OS.timeMode = cfg:match("mode=([a-z]+)") or "real"
  end
end

function OS.getTimeString()
  if OS.timeMode == "game" then
    local gt = math.floor((os.time() / 1000 + 6) % 24 * 60)
    return string.format("%02d:%02d", math.floor(gt / 60) % 24, gt % 60)
  elseif os and os.date and os.time then
    return os.date("%H:%M", os.time() + (OS.timeOffset or 0) * 3600)
  else
    local up = math.floor(computer.uptime()) + (OS.timeOffset or 0) * 3600
    return string.format("%02d:%02d", math.floor(up / 3600) % 24, math.floor(up / 60) % 60)
  end
end

function OS.rect(x, y, w, h, bg, fg, ch)
  ch = ch or " "
  for py = math.max(1, y), math.min(H, y + h - 1) do
    for px = math.max(1, x), math.min(W, x + w - 1) do
      curCh[py][px] = ch
      if fg then curFg[py][px] = fg end
      if bg then curBg[py][px] = bg end
    end
  end
end

function OS.text(x, y, str, fg, bg)
  if y < 1 or y > H then return end
  str = tostring(str)
  local len = unicode.len(str)
  for i = 1, len do
    local px = x + i - 1
    if px >= 1 and px <= W then
      curCh[y][px] = unicode.sub(str, i, i)
      if fg then curFg[y][px] = fg end
      if bg then curBg[y][px] = bg end
    end
  end
end

function OS.box(x, y, w, h, bg, fg)
  OS.rect(x, y, w, h, bg, fg, " ")
  if w >= 2 and h >= 2 then
    OS.text(x, y, "+" .. string.rep("-", w - 2) .. "+", fg, bg)
    OS.text(x, y + h - 1, "+" .. string.rep("-", w - 2) .. "+", fg, bg)
    for i = 1, h - 2 do
      OS.text(x, y + i, "|", fg, bg)
      OS.text(x + w - 1, y + i, "|", fg, bg)
    end
  end
end

function OS.inRect(px, py, x, y, w, h)
  return px >= x and px < x + w and py >= y and py < y + h
end

function OS.splitLines(str)
  str = tostring(str or "")
  local res = {}
  for line in (str .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    table.insert(res, line)
  end
  if #res == 0 then res = {""} end
  return res
end



-- ============================================================================
-- Оконный менеджер, меню Programs и главный цикл (Part 2/2)
-- ============================================================================
local windows = {}
local minimized = {}
local activeIdx = 1
local sysMenuOpen = false
local progMenuOpen = false
local progList = {}
local progScroll = 1
local fnHeld = false
local delMode = false
OS.clipboard = ""

function OS.deleteAppFull(id)
  if not id or not bootFS then return false end
  if id == "exec" or id == "market" or id == "update" then
    OS.openDialog("Protected", "System app cannot be deleted!", "", function() end)
    return false
  end
  for _, p in ipairs({"/apps/"..id..".lua", "/apps/"..id, "/"..id..".cfg", "/"..id.."_id.cfg"}) do
    if bootFS.exists(p) then bootFS.remove(p) end
  end
  computer.beep(600, 0.08)
  return true
end

function OS.pasteText(txt)
  if not txt or txt == "" then return end
  if dialog then
    dialog.value = dialog.value .. txt:gsub("[
]", "")
  else
    local top = windows[#windows]
    if top and top.onKey then
      for i = 1, unicode.len(txt) do
        local ch = unicode.sub(txt, i, i)
        if ch == "
" then top:onKey(13, 28)
        elseif ch ~= "
" then top:onKey(unicode.byte(ch), 0) end
      end
    end
  end
end
local dialog = nil
local dragState = nil
local cascadeOffset = 0

local function bringToFront(idx)
  if idx >= 1 and idx < #windows then
    table.insert(windows, table.remove(windows, idx))
  end
  activeIdx = #windows > 0 and #windows or 1
end

local function refreshPrograms()
  progList = {}
  if bootFS and bootFS.exists("/apps") then
    local list = bootFS.list("/apps") or {}
    table.sort(list)
    for _, f in ipairs(list) do
      local id = f:match("^(.+)%.lua$")
      if id then table.insert(progList, id) end
    end
  end
end

function OS.openDialog(title, prompt, initial, callback)
  dialog = {title = title, prompt = prompt, value = initial or "", callback = callback}
end

function OS.openApp(id, arg)
  for i, w in ipairs(windows) do
    if w.id == id then
      bringToFront(i)
      if arg and w.loadTarget then w:loadTarget(arg) end
      return
    end
  end
  for i, w in ipairs(minimized) do
    if w.id == id then
      table.remove(minimized, i)
      table.insert(windows, w)
      activeIdx = #windows
      if arg and w.loadTarget then w:loadTarget(arg) end
      return
    end
  end

  local path = "/apps/" .. id .. ".lua"
  if not bootFS or not bootFS.exists(path) then
    OS.openDialog("Error", "Not found: " .. path, "", function() end)
    return
  end

  local h = bootFS.open(path, "r")
  local code = ""
  repeat
    local c = bootFS.read(h, math.huge)
    code = code .. (c or "")
  until not c
  bootFS.close(h)

  local fn, err = load(code, "=" .. path)
  if not fn then
    OS.openDialog("Syntax Err", tostring(err):sub(1, 30), "", function() end)
    return
  end

  local ok, newWin = pcall(fn, arg)
  if not ok or type(newWin) ~= "table" then
    OS.openDialog("App Err", tostring(newWin):sub(1, 30), "", function() end)
    return
  end

  newWin.id = id
  newWin.w = math.min(54, W)
  newWin.h = math.min(17, H - 2)
  local maxX = math.max(1, W - newWin.w + 1)
  local maxY = math.max(2, H - newWin.h)
  newWin.x = 1 + ((2 + cascadeOffset * 2) % maxX)
  newWin.y = 2 + ((1 + cascadeOffset) % (maxY - 1))
  cascadeOffset = cascadeOffset + 1
  table.insert(windows, newWin)
  activeIdx = #windows
end

local function bootSplash()
  computer.beep(880, 0.08)
  computer.beep(1174, 0.12)
  local bg = isTier1 and 0x000000 or 0x000080
  local boxCol = isTier1 and 0xFFFFFF or 0x00AAAA
  OS.rect(1, 1, W, H, bg, 0xFFFFFF, " ")
  local cx, cy = math.floor(W / 2), math.floor(H / 2)
  OS.rect(cx - 10, cy - 4, 9, 3, boxCol, 0xFFFFFF, " ")
  OS.rect(cx + 1,  cy - 4, 9, 3, boxCol, 0xFFFFFF, " ")
  OS.rect(cx - 10, cy,     9, 3, boxCol, 0xFFFFFF, " ")
  OS.rect(cx + 1,  cy,     9, 3, boxCol, 0xFFFFFF, " ")
  OS.text(cx - 10, cy + 4, "PLPOS 1.0 (" .. (isTier1 and "Tier 1" or "Color") .. ")", 0xFFFFFF, bg)
  flushScreen()
  local deadline = computer.uptime() + 0.8
  while computer.uptime() < deadline do
    local ev = {computer.pullSignal(deadline - computer.uptime())}
    if ev[1] == "touch" or ev[1] == "key_down" then break end
  end
end

local function drawUI()
  local PAL = OS.PAL
  local barFg = isTier1 and 0x000000 or PAL.WIN_FG
  OS.rect(1, 2, W, H - 2, PAL.DESKTOP, 0xFFFFFF, " ")

  OS.rect(1, 1, W, 1, PAL.MENU_BG, barFg, " ")
  OS.text(2, 1, "[System]", barFg, PAL.MENU_BG)
  OS.text(11, 1, "[Programs]", barFg, PAL.MENU_BG)
  if not isTier1 then
    OS.text(23, 1, "Exec  Notepad  Calc  Control", barFg, PAL.MENU_BG)
  else
    OS.text(23, 1, "Exec  Edit  Calc", barFg, PAL.MENU_BG)
  end

  local areaY, areaH = 2, H - 2
  for i, win in ipairs(windows) do
    local wx, wy, ww, wh
    if win.maximized or isTier1 then
      wx, wy, ww, wh = 1, areaY, W, areaH
    else
      ww, wh = win.w or math.min(54, W), win.h or math.min(17, H - 2)
      wx = math.max(1, math.min(W - ww + 1, win.x or 3))
      wy = math.max(areaY, math.min(H - wh, win.y or 3))
    end
    win._rect = {x = wx, y = wy, w = ww, h = wh}

    if not win.maximized and not isTier1 then
      OS.rect(wx + 1, wy + wh, ww, 1, 0x181818, 0x000000, " ")
      OS.rect(wx + ww, wy + 1, 1, wh, 0x181818, 0x000000, " ")
    end

    OS.box(wx, wy, ww, wh, PAL.WIN_BG, PAL.BORDER)
    local tBg = (i == activeIdx) and PAL.TITLE_ACT or PAL.TITLE_INA
    local tFg = (isTier1 and i ~= activeIdx) and 0xFFFFFF or PAL.TITLE_TXT
    OS.rect(wx + 1, wy, ww - 2, 1, tBg, tFg, " ")
    OS.text(wx + 2, wy, unicode.sub(win.title or win.id, 1, math.max(1, ww - 13)), tFg, tBg)
    OS.text(wx + ww - 10, wy, "[_][+][X]", tFg, tBg)

    if win.draw and ww > 2 and wh > 2 then
      win:draw(wx + 1, wy + 1, ww - 2, wh - 2)
    end
  end

  OS.rect(1, H, W, 1, PAL.MENU_BG, barFg, " ")
  local curEn, maxEn = computer.energy() or 0, computer.maxEnergy() or 1
  local pct = math.min(100, math.max(0, math.floor((curEn / maxEn) * 100 + 0.5)))
  local batStr = string.format("%d%%", pct)
  local batFg = barFg
  if not isTier1 then
    if pct <= 20 then batFg = 0xAA0000 elseif pct <= 50 then batFg = 0x806000 else batFg = 0x006600 end
  end
  local timeStr = OS.getTimeString()
  local rightBlock = string.format("| %s | PLPOS", batStr)
  local rightX = W - unicode.len(rightBlock)
  OS.text(rightX, H, rightBlock, barFg, PAL.MENU_BG)
  OS.text(rightX + 2, H, batStr, batFg, PAL.MENU_BG)
  local tx = 2
  for _, mw in ipairs(minimized) do
    local tag = "[" .. (mw.title or mw.id) .. "]"
    if tx + unicode.len(tag) < rightX - 1 then
      OS.text(tx, H, tag, barFg, PAL.MENU_BG)
      mw._trayX = {tx, tx + unicode.len(tag) - 1}
      tx = tx + unicode.len(tag) + 1
    end
  end

  if sysMenuOpen then
    OS.box(2, 2, 20, 8, PAL.MENU_BG, isTier1 and 0x000000 or PAL.BORDER)
    OS.text(4, 3, "Programs  >", barFg, PAL.MENU_BG)
    OS.text(4, 4, "About PLPOS", barFg, PAL.MENU_BG)
    OS.text(4, 5, "Reboot PC", barFg, PAL.MENU_BG)
    OS.text(4, 6, "Shutdown PC", barFg, PAL.MENU_BG)
  end

  if progMenuOpen then
    local maxVis = math.min(12, H - 5)
    local boxH = math.max(4, maxVis + 3)
    local boxW = 22
    local px = sysMenuOpen and 21 or 11
    OS.box(px, 2, boxW, boxH, PAL.MENU_BG, isTier1 and 0x000000 or PAL.BORDER)
    OS.text(px + 2, 2, string.format("Apps (%d)", #progList), PAL.TITLE_TXT, PAL.TITLE_ACT)
    for i = 1, maxVis do
      local idx = progScroll + i - 1
      local id = progList[idx]
      if id then
        local label = id:sub(1, 1):upper() .. id:sub(2)
        OS.text(px + 2, 2 + i, unicode.sub(label, 1, boxW - 4), barFg, PAL.MENU_BG)
      end
    end
    OS.text(px + 2, 2 + boxH - 1, delMode and "[DEL:ON] [Ref]" or "[Up][Dn][Ref][Del]", delMode and 0xAA0000 or barFg, PAL.MENU_BG)
  end

  if dialog then
    local dw, dh = math.min(W - 2, 38), 7
    local dx, dy = math.floor((W - dw) / 2) + 1, math.floor((H - dh) / 2) + 1
    OS.box(dx, dy, dw, dh, PAL.MENU_BG, isTier1 and 0x000000 or PAL.BORDER)
    OS.rect(dx + 1, dy, dw - 2, 1, PAL.TITLE_ACT, PAL.TITLE_TXT, " ")
    OS.text(dx + 2, dy, dialog.title, PAL.TITLE_TXT, PAL.TITLE_ACT)
    OS.text(dx + 2, dy + 2, unicode.sub(dialog.prompt, 1, dw - 4), barFg, PAL.MENU_BG)
    OS.rect(dx + 2, dy + 3, dw - 4, 1, 0x000000, 0xFFFFFF, " ")
    OS.text(dx + 2, dy + 3, unicode.sub(dialog.value .. "_", 1, dw - 4), 0xFFFFFF, 0x000000)
    OS.text(dx + 2, dy + 5, "[OK]  [Cancel]", barFg, PAL.MENU_BG)
  end

  flushScreen()
end

bootSplash()
refreshPrograms()
OS.openApp("exec")

while true do
  drawUI()
  local ev = {computer.pullSignal(0.5)}
  local name = ev[1]

  if name == "drag" and dragState then
    local x, y = ev[3], ev[4]
    local win = dragState.win
    if win and not win.maximized and not isTier1 then
      win.x = math.max(1, math.min(W - win.w + 1, x - dragState.offX))
      win.y = math.max(2, math.min(H - win.h, y - dragState.offY))
    end
  elseif name == "drop" then
    dragState = nil

  elseif name == "scroll" and progMenuOpen then
    local dir = ev[5]
    local maxVis = math.min(12, H - 5)
    if dir < 0 and progScroll + maxVis <= #progList then progScroll = progScroll + 1
    elseif dir > 0 and progScroll > 1 then progScroll = progScroll - 1 end

  elseif name == "touch" then
    local x, y, btn = ev[3], ev[4], ev[5]
    if dialog then
      local dw, dh = math.min(W - 2, 38), 7
      local dx, dy = math.floor((W - dw) / 2) + 1, math.floor((H - dh) / 2) + 1
      if y == dy + 5 then
        if x >= dx + 2 and x <= dx + 5 then
          local cb, val = dialog.callback, dialog.value
          dialog = nil
          if cb then cb(val) end
        elseif x >= dx + 8 and x <= dx + 15 then
          dialog = nil
        end
      end

    elseif progMenuOpen then
      local maxVis = math.min(12, H - 5)
      local boxH = math.max(4, maxVis + 3)
      local boxW = 22
      local px = sysMenuOpen and 21 or 11
      if OS.inRect(x, y, px, 2, boxW, boxH) then
        if y == 2 + boxH - 1 then
          if x >= px + 2 and x <= px + 5 and progScroll > 1 then progScroll = progScroll - 1
          elseif x >= px + 7 and x <= px + 10 and progScroll + maxVis <= #progList then progScroll = progScroll + 1
          elseif x >= px + 10 and x <= px + 14 then refreshPrograms() progScroll = 1 elseif x >= px + 15 and x <= px + 20 then delMode = not delMode end
        else
          local idx = progScroll + (y - 3)
          if progList[idx] then
            local targetId = progList[idx]
            if delMode then
              OS.deleteAppFull(targetId); refreshPrograms(); delMode = false
            else
              progMenuOpen, sysMenuOpen = false, false; OS.openApp(targetId)
            end
          end
        end
      else
        progMenuOpen, sysMenuOpen = false, false
      end

    elseif sysMenuOpen then
      if OS.inRect(x, y, 2, 2, 20, 8) then
        if y == 3 then refreshPrograms() progMenuOpen = true
        else
          sysMenuOpen = false
          if y == 4 then OS.openDialog("About", "PLPOS 1.0 Modular v2.1", "", function() end)
          elseif y == 5 then computer.shutdown(true)
          elseif y == 6 then computer.shutdown(false) end
        end
      else
        sysMenuOpen = false
      end

    elseif y == 1 then
      if x >= 2 and x <= 9 then sysMenuOpen = not sysMenuOpen progMenuOpen = false
      elseif x >= 11 and x <= 20 then refreshPrograms() progMenuOpen = not progMenuOpen sysMenuOpen = false
      elseif not isTier1 then
        if x >= 23 and x <= 26 then OS.openApp("exec")
        elseif x >= 29 and x <= 35 then OS.openApp("notepad")
        elseif x >= 38 and x <= 41 then OS.openApp("calc")
        elseif x >= 44 and x <= 50 then OS.openApp("control") end
      else
        if x >= 23 and x <= 26 then OS.openApp("exec")
        elseif x >= 29 and x <= 32 then OS.openApp("notepad")
        elseif x >= 35 and x <= 38 then OS.openApp("calc") end
      end

    elseif y == H then
      for _, mw in ipairs(minimized) do
        if mw._trayX and x >= mw._trayX[1] and x <= mw._trayX[2] then OS.openApp(mw.id) break end
      end

    else
      for i = #windows, 1, -1 do
        local win = windows[i]
        local r = win._rect
        if r and OS.inRect(x, y, r.x, r.y, r.w, r.h) then
          bringToFront(i)
          if y == r.y then
            if x >= r.x + r.w - 10 and x <= r.x + r.w - 8 then
              table.insert(minimized, table.remove(windows, #windows))
              activeIdx = #windows > 0 and #windows or 1
              dragState = nil
            elseif x >= r.x + r.w - 7 and x <= r.x + r.w - 5 then
              win.maximized = not win.maximized
              dragState = nil
            elseif x >= r.x + r.w - 4 and x <= r.x + r.w - 2 then
              table.remove(windows, #windows)
              activeIdx = #windows > 0 and #windows or 1
              dragState = nil
            else
              dragState = {win = win, offX = x - r.x, offY = y - r.y}
            end
          elseif win.onClick and OS.inRect(x, y, r.x + 1, r.y + 1, r.w - 2, r.h - 2) then
            win:onClick(x - r.x, y - r.y, r.w - 2, r.h - 2, btn)
          end
          break
        end
      end
    end

  elseif name == "key_down" then
    local char, code = ev[3], ev[4]
    if code == 221 or code == 56 or code == 184 then fnHeld = true end
    if dialog then
      if code == 28 then
        local cb, val = dialog.callback, dialog.value
        dialog = nil
        if cb then cb(val) end
      elseif code == 1 then
        dialog = nil
      elseif code == 14 then
        dialog.value = unicode.sub(dialog.value, 1, -2)
      elseif char >= 32 and char ~= 127 then
        dialog.value = dialog.value .. unicode.char(char)
      end
    elseif windows[activeIdx] and windows[activeIdx].onKey then
      windows[activeIdx]:onKey(char, code)
    end
  end
end


