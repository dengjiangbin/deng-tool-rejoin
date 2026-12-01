-- DENG trade test for Fish It. No spying, no hooks: it only looks up the game's trade calls
-- and tries one trade of 1 fish from account A to account B. You check in game if it arrived.
-- 1) On B, set ROLE = "B" and run it.   2) On A, set ROLE = "A", TARGET = B's username, run it.
-- Results: executor console and Workspace/deng_trade_test_<username>.txt

local ROLE = (getgenv and getgenv().ROLE) or "B"   -- "A" = gives the fish, "B" = receives it
local TARGET = (getgenv and getgenv().TARGET) or "" -- only for A: the Roblox username of account B (same server)

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local me = Players.LocalPlayer
local FILE = "deng_trade_test_" .. me.Name .. ".txt"
local buf = {}
local function log(s)
  local line = os.date("%H:%M:%S") .. " " .. tostring(s)
  print("[DENG] " .. line); buf[#buf + 1] = line
  pcall(writefile, FILE, table.concat(buf, "\n"))
end
local function ser(v, d)
  d = d or 0
  local t = typeof(v)
  if t == "string" then return string.format("%q", v) end
  if t == "Instance" then local ok, n = pcall(v.GetFullName, v); return "<" .. (ok and n or "?") .. ">" end
  if t ~= "table" then return tostring(v) end
  if d >= 3 then return "{...}" end
  local out, n = {}, 0
  for k, x in pairs(v) do n = n + 1; if n > 30 then out[#out + 1] = "..."; break end; out[#out + 1] = tostring(k) .. "=" .. ser(x, d + 1) end
  return "{" .. table.concat(out, ", ") .. "}"
end
local function args(...) local p, a = table.pack(...), {}; for i = 1, p.n do a[i] = ser(p[i]) end; return table.concat(a, ", ") end

log("role " .. ROLE .. ", me " .. me.Name .. " (" .. me.UserId .. ")")

-- the game's trade calls, by name only
local found = {}
for _, d in ipairs(RS:GetDescendants()) do
  if (d:IsA("RemoteFunction") or d:IsA("RemoteEvent")) and string.find(string.lower(d.Name), "trade", 1, true) then
    found[#found + 1] = d
    log("found " .. d.ClassName .. " " .. d:GetFullName())
  end
end
if #found == 0 then log("no trade calls found by name") end

if ROLE == "B" then
  -- the trade request the server sends to B: note it and say yes
  for _, d in ipairs(found) do
    if d:IsA("RemoteFunction") then
      d.OnClientInvoke = function(...)
        log("ASKED " .. d.Name .. " (" .. args(...) .. ") -> answering yes")
        return true
      end
    else
      d.OnClientEvent:Connect(function(...) log("GOT " .. d.Name .. " (" .. args(...) .. ")") end)
    end
  end
  log("B ready: now run the script on A")
  return
end

-- A: pick one fish that is not favorited
local target = Players:FindFirstChild(TARGET)
if not target then log("B (" .. TARGET .. ") is not in this server"); return end
local names = {}
pcall(function()
  for _, m in ipairs(RS.Items:GetChildren()) do
    if m:IsA("ModuleScript") then
      local ok, t = pcall(require, m)
      if ok and type(t) == "table" and type(t.Data) == "table" and t.Data.Id then names[t.Data.Id] = t.Data.Name or m.Name end
    end
  end
end)
local fish
pcall(function()
  local data = require(RS.Packages.Replion).Client:WaitReplion("Data")
  local inv = data:Get({ "Inventory", "Items" })
  for _, it in pairs(inv or {}) do
    local md = type(it.Metadata) == "table" and it.Metadata or {}
    if type(it) == "table" and it.UUID and not it.Favorited and not md.Favorited and md.Weight then fish = it; break end
  end
end)
if not fish then log("no unfavorited fish found in the bag"); return end
log("giving 1 fish: " .. tostring(names[fish.Id] or fish.Id) .. " uuid " .. tostring(fish.UUID))

-- try the send call(s): the one named like Initiate/Send/Request first
table.sort(found, function(a, b)
  local function rank(d) local n = string.lower(d.Name)
    if n:find("initiate") then return 0 elseif n:find("send") or n:find("request") then return 1 else return 2 end end
  return rank(a) < rank(b)
end)
for _, d in ipairs(found) do
  local n = string.lower(d.Name)
  if d:IsA("RemoteFunction") and (n:find("initiate") or n:find("send") or n:find("request")) then
    log("trying " .. d.Name .. "(" .. target.UserId .. ", uuid)")
    local done = false
    task.spawn(function()
      local ok, r1, r2 = pcall(function() return d:InvokeServer(target.UserId, fish.UUID) end)
      done = true
      log("answer from " .. d.Name .. ": ok=" .. tostring(ok) .. " " .. ser(r1) .. " " .. ser(r2))
    end)
    for _ = 1, 30 do if done then break end; task.wait(1) end
    if not done then log(d.Name .. ": no answer in 30s") end
    break
  end
end
log("A done: check in game if B got the fish")
