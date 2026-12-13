local PAL = OS.PAL
local win = {title = "Calculator", display = "0", acc = 0, op = nil, resetNext = false}
local keys = {{"7","8","9","/"}, {"4","5","6","*"}, {"1","2","3","-"}, {"C","0","=","+"}}

function win:press(k)
  if k >= "0" and k <= "9" then
    if self.display == "0" or self.resetNext then
      self.display, self.resetNext = k, false
    elseif #self.display < 14 then
      self.display = self.display .. k
    end
  elseif k == "C" then
    self.display, self.acc, self.op = "0", 0, nil
  elseif k == "+" or k == "-" or k == "*" or k == "/" then
    self.acc, self.op, self.resetNext = tonumber(self.display) or 0, k, true
  elseif k == "=" and self.op then
    local cur = tonumber(self.display) or 0
    local res = self.acc
    if self.op == "+" then res = self.acc + cur
    elseif self.op == "-" then res = self.acc - cur
    elseif self.op == "*" then res = self.acc * cur
    elseif self.op == "/" then
      if cur == 0 then
        self.display, self.op, self.resetNext = "Error", nil, true
        return
      end
      res = self.acc / cur
    end
    self.display, self.op, self.resetNext = tostring(res), nil, true
  end
end

function win:draw(x, y, w, h)
  local bw = math.min(w - 4, 22)
  OS.rect(x + 2, y + 1, bw, 1, 0x000000, 0x00FF00, " ")
  OS.text(x + 2 + bw - #self.display - 1, y + 1, self.display, 0x00FF00, 0x000000)
  for r = 1, 4 do
    for c = 1, 4 do
      local bx, by = x + 2 + (c - 1) * 5, y + 2 + r * 2
      if by < y + h and bx + 3 < x + w then
        OS.text(bx, by, "[" .. keys[r][c] .. "]", PAL.WIN_FG, PAL.MENU_BG)
      end
    end
  end
end

function win:onClick(rx, ry)
  for r = 1, 4 do
    for c = 1, 4 do
      local bx, by = 3 + (c - 1) * 5, 3 + r * 2
      if rx >= bx and rx <= bx + 2 and ry == by then self:press(keys[r][c]) end
    end
  end
end

function win:onKey(char, code)
  if char >= 32 and char <= 126 then self:press(string.char(char):upper())
  elseif code == 28 then self:press("=") end
end

return win

