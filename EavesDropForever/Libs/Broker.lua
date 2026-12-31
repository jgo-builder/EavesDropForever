-- Small launcher registry. Minimap libraries and top bars look up a named
-- launcher, read its icon and label, and forward clicks. If a registry is
-- already published under the conventional library name, this file leaves
-- that registry alone.
local MAJOR, MINOR = "LibDataBroker-1.1", 1
if not LibStub then return end

-- Another addon already published a compatible registry. Use it.
if LibStub(MAJOR, true) then return end

local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

lib.byName = lib.byName or {}
lib.byObject = lib.byObject or {}
lib.attrs = lib.attrs or {}

local function isSecret(value)
  if issecretvalue == nil then return false end
  return issecretvalue(value) and true or false
end

local hub
do
  local handler = LibStub("CallbackHandler-1.0", true)
  if handler then
    hub = handler:New(lib)
  end
end

local listeners = {}

local function emit(event, ...)
  if hub and hub.Fire then
    hub:Fire(event, ...)
  end
  local list = listeners[event]
  if not list then return end
  for i = 1, #list do list[i](event, ...) end
end

if not lib.RegisterCallback then
  function lib:RegisterCallback(event, fn)
    if type(event) ~= "string" or type(fn) ~= "function" then return end
    listeners[event] = listeners[event] or {}
    listeners[event][#listeners[event] + 1] = fn
  end
end

local function changed(obj, key, value)
  local name = lib.byObject[obj]
  if not name then return end
  emit("LibDataBroker_AttributeChanged", name, key, value, obj)
  emit("LibDataBroker_AttributeChanged_" .. name, name, key, value, obj)
  emit("LibDataBroker_AttributeChanged_" .. name .. "_" .. key, name, key, value, obj)
  emit("LibDataBroker_AttributeChanged__" .. key, name, key, value, obj)
end

local meta = {
  __index = function(obj, key)
    local bag = lib.attrs[obj]
    return bag and bag[key]
  end,
  __newindex = function(obj, key, value)
    local bag = lib.attrs[obj]
    if not bag then return end
    if isSecret(key) or isSecret(value) then return end
    if bag[key] == value then return end
    bag[key] = value
    changed(obj, key, value)
  end,
}

function lib:NewDataObject(name, data)
  if type(name) ~= "string" or name == "" then return nil end
  if isSecret(name) then return nil end
  if self.byName[name] then return nil end
  local obj = setmetatable({}, meta)
  local bag = {}
  if type(data) == "table" then
    for k, v in pairs(data) do
      if not isSecret(k) and not isSecret(v) then bag[k] = v end
    end
  end
  self.attrs[obj] = bag
  self.byName[name] = obj
  self.byObject[obj] = name
  emit("LibDataBroker_DataObjectCreated", name, obj)
  return obj
end

function lib:GetDataObjectByName(name)
  if type(name) ~= "string" then return nil end
  return self.byName[name]
end

function lib:GetNameByDataObject(obj)
  return self.byObject[obj]
end

function lib:DataObjectIterator()
  return pairs(self.byName)
end

function lib:pairs(nameOrObj)
  local obj = nameOrObj
  if type(nameOrObj) == "string" then obj = self.byName[nameOrObj] end
  local bag = obj and self.attrs[obj]
  if not bag then return pairs({}) end
  return pairs(bag)
end
