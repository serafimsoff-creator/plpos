local PAL = OS.PAL
local win = {title = "Reversi", board = {}, status = "Your turn (X)"}

function win:reset()
  self.board = {}
  for r = 1, 8 do self.board[r] = {0,0,0,0,0,0,0,0} end
  self.board[4][4], self.board[5][5] = 2, 2
  self.board[4][5], self.board[5][4] = 1, 1
  self.status = "Your turn (X)"
  self.finished = false
end
win:reset()

local dirs = {{-1,-1},{-1,0},{-1,1},{0,-1},{0,1},{1,-1},{1,0},{1,1}}
function win:getFlips(r, c, p)
  if self.board[r][c] ~= 0 then return {} end
  local opp = (p == 1) and 2 or 1
  local total = {}
  for _, d in ipairs(dirs) do
    local line = {}
    local nr, nc = r + d[1], c + d[2]
    while nr >= 1 and nr <= 8 and nc >= 1 and nc <= 8 and self.board[nr][nc] == opp do
      table.insert(line, {nr, nc})
      nr, nc = nr + d[1], nc + d[2]
    end
    if #line > 0 and nr >= 1 and nr <= 8 and nc >= 1 and nc <= 8 and self.board[nr][nc] == p then
      for _, cell in ipairs(line) do table.insert(total, cell) end
    end
  end
  return total
end

function win:aiMove()
  local bestFlips, br, bc = {}, nil, nil
  for r = 1, 8 do
    for c = 1, 8 do
      local fl = self:getFlips(r, c, 2)
      if #fl > #bestFlips then bestFlips, br, bc = fl, r, c end
    end
  end
  if br then
    self.board[br][bc] = 2
    for _, cell in ipairs(bestFlips) do self.board[cell[1]][cell[2]] = 2 end
  end
  local hasPlayerMove, hasAIMove = false, false
  for r = 1, 8 do
    for c = 1, 8 do
      if #self:getFlips(r, c, 1) > 0 then hasPlayerMove = true end
      if #self:getFlips(r, c, 2) > 0 then hasAIMove = true end
    end
  end
  if not hasPlayerMove and not hasAIMove then
    local playerCount, aiCount = 0, 0
    for r = 1, 8 do
      for c = 1, 8 do
        if self.board[r][c] == 1 then playerCount = playerCount + 1
        elseif self.board[r][c] == 2 then aiCount = aiCount + 1 end
      end
    end
    self.status = playerCount > aiCount and "You win!" or (aiCount > playerCount and "AI wins!" or "Draw!")
    self.finished = true
  elseif hasPlayerMove then
    self.status = "Your turn (X)"
  else
    self.status = "No move - AI turn"
    self:aiMove()
  end
end

function win:draw(x, y, w, h)
  OS.text(x + 1, y, "[Reset] " .. tostring(self.status or "Your turn (X)"), PAL.WIN_FG, PAL.MENU_BG)
  for r = 1, 8 do
    for c = 1, 8 do
      local v = self.board[r][c]
      local ch = (v == 1 and "X") or (v == 2 and "O") or "."
      local fg = (v == 1 and 0x0000AA) or (v == 2 and 0xAA0000) or 0x808080
      if y + r < y + h and x + c * 2 < x + w then
        OS.text(x + c * 2, y + r, ch, fg, 0x00AA00)
      end
    end
  end
end

function win:onClick(rx, ry)
  if ry == 1 and rx >= 2 and rx <= 8 then self:reset() return end
  if self.finished then return end
  local r, c = ry - 1, math.floor(rx / 2)
  if r >= 1 and r <= 8 and c >= 1 and c <= 8 then
    local fl = self:getFlips(r, c, 1)
    if #fl > 0 then
      self.board[r][c] = 1
      for _, cell in ipairs(fl) do self.board[cell[1]][cell[2]] = 1 end
      self:aiMove()
    end
  end
end

return win

