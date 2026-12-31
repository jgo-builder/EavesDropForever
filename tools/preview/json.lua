-- Tiny JSON encoder for preview dumps. Lua 5.1.
local function esc(s)
  s = tostring(s)
  s = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r")
  return '"' .. s .. '"'
end

local encode
local function encodeSeen(v, seen)
  local t = type(v)
  if v == nil then return "null" end
  if t == "boolean" then return v and "true" or "false" end
  if t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then return "null" end
    return tostring(v)
  end
  if t == "string" then return esc(v) end
  if t ~= "table" then return esc(tostring(v)) end
  if seen[v] then return "null" end
  seen[v] = true
  local n = #v
  local isArr = true
  local count, max = 0, 0
  for k in pairs(v) do
    count = count + 1
    if type(k) ~= "number" or k < 1 or k ~= math.floor(k) then isArr = false break end
    if k > max then max = k end
  end
  if isArr and max ~= count then isArr = false end
  if isArr then
    local bits = {}
    for i = 1, n do bits[i] = encodeSeen(v[i], seen) end
    return "[" .. table.concat(bits, ",") .. "]"
  end
  local bits = {}
  for k, val in pairs(v) do
    bits[#bits + 1] = esc(k) .. ":" .. encodeSeen(val, seen)
  end
  return "{" .. table.concat(bits, ",") .. "}"
end

encode = function(v)
  return encodeSeen(v, {})
end

return encode
