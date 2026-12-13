local USER = "serafimsoff-creator"
local REPO = "plpos"
local BRANCH = "main"

local component = require("component")
local computer = require("computer")
local internet = require("internet")
local term = require("term")

if not component.isAvailable("internet") then
  print("ERROR: Internet Card is required!")
  return
end

local BASE_URL = "https://raw"..string.char(46).."githubusercontent"..string.char(46).."com/"..USER.."/"..REPO.."/"..BRANCH.."/"

local function download(url)
  local ok, req = pcall(internet.request, url)
  if not ok or not req then return nil end
  local data = ""
  local readOK, readError = pcall(function()
    for chunk in req do
      data = data .. chunk
    end
  end)
  if req.close then pcall(req.close) end
  if not readOK then
    return nil, tostring(readError)
  end
  return data
end

local drives = {}
for addr in component.list("filesystem") do
  if addr ~= computer.tmpAddress() then
    local p = component.proxy(addr)
    if not p.isReadOnly() then
      table.insert(drives, {
        addr = addr,
        proxy = p,
        label = p.getLabel() or "No Label",
        size = math.floor(p.spaceTotal() / 1024)
      })
    end
  end
end

term.clear()
print("=== PLPOS 1.0 GitHub Installer ===")
for i, d in ipairs(drives) do
  print(string.format("[%d] %s (%s...) - %d KB", i, d.label, d.addr:sub(1, 8), d.size))
end

io.write("\nSelect target drive number: ")
local target = drives[tonumber(io.read())]
if not target then print("Cancelled.") return end

local dst = target.proxy

print("\nFetching file list from GitHub...")
local listData = download(BASE_URL .. "files.txt")
if not listData or listData == "" then
  print("ERROR: Cannot download files.txt!")
  return
end

if not dst.exists("/apps") then
  local ok, err = dst.makeDirectory("/apps")
  if not ok then
    print("ERROR: Cannot create /apps: " .. tostring(err))
    return
  end
end
if dst.setLabel then pcall(dst.setLabel, "PLPOS 1.0") end

local installed, failed = 0, {}
for line in (listData .. "\n"):gmatch("(.-)\n") do
  local path = line:gsub("\r", ""):match("^%s*(.-)%s*$")
  if path ~= "" and not path:match("^#") and path:match("^[%w_/-]+%.lua$") then
    io.write("Downloading /" .. path .. " ... ")
    local content, downloadError = download(BASE_URL .. path)
    if content and content ~= "" then
      local parent = path:match("^(.*)/[^/]+$")
      local canWrite = true
      if parent and not dst.exists("/" .. parent) then
        local dirOK, dirError = dst.makeDirectory("/" .. parent)
        if not dirOK then
          print("FAILED: " .. tostring(dirError))
          table.insert(failed, path)
          canWrite = false
        end
      end
      if canWrite then
        local h = dst.open("/" .. path, "w")
        if not h then
          print("FAILED: cannot open destination")
          table.insert(failed, path)
        else
          local writeOK, writeError = dst.write(h, content)
          dst.close(h)
          if writeOK then
            installed = installed + 1
            print("OK (" .. #content .. " B)")
          else
            print("FAILED: " .. tostring(writeError))
            table.insert(failed, path)
          end
        end
      end
    else
      print("FAILED: " .. tostring(downloadError or "empty response"))
      table.insert(failed, path)
    end
  end
end

if #failed == 0 then
  for _, retired in ipairs({"hello.lua", "market.lua"}) do
    local path = "/apps/" .. retired
    if dst.exists(path) then
      local ok, err = dst.remove(path)
      if not ok then
        table.insert(failed, retired .. " cleanup: " .. tostring(err))
      end
    end
  end
end

if #failed > 0 then
  print(string.format("\nInstallation incomplete: %d/%d files copied.", installed, installed + #failed))
  print("Failed: " .. table.concat(failed, ", "))
else
  print(string.format("\nInstallation complete: %d files copied.", installed))
  print("Remove the installer media and reboot.")
end
