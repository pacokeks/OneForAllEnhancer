local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.IsSecret) then return end

local realm = {}
enhancer.TransportRealm = realm

local function realmParts()
  local name = GetRealmName and GetRealmName()
  if FLT.IsSecret(name) or type(name) ~= "string" or name == "" then name = nil end
  local guid = UnitGUID and UnitGUID("player")
  local id = not FLT.IsSecret(guid) and type(guid) == "string" and guid:match("^Player%-(%d+)%-") or nil
  return id, name
end
function realm.Keys()
  local id, name = realmParts()
  if not id then return name end
  local numeric = "realm:" .. id
  local db = type(OneForAllDB) == "table" and OneForAllDB
  if db and name then
    db.enhancerTransportRealmNames = db.enhancerTransportRealmNames or {}
    db.enhancerTransportRealmNames[id] = name
  end
  if name then return name, numeric end
  return numeric, db and db.enhancerTransportRealmNames and db.enhancerTransportRealmNames[id]
end
local function normalizeRealm(name)
  return name and name:lower():gsub("[%s%-']", "") or ""
end
local function knownRealmName(id, name)
  local db = type(OneForAllDB) == "table" and OneForAllDB
  local names = db and db.enhancerTransportRealmNames
  return name or (names and names[id])
end
function realm.Tag()
  local id, name = realmParts()
  if id or name then return (id or "") .. "|" .. normalizeRealm(knownRealmName(id, name)) end
end
function realm.Matches(tag)
  local id, name = realmParts()
  name = knownRealmName(id, name)
  local remoteID, remoteName = tag:match("^(%d*)|([^|%c]*)$")
  if remoteID then
    if id and remoteID ~= "" then return id == remoteID end
    return remoteName ~= "" and remoteName == normalizeRealm(name)
  end
  return tag == name or (id and tag == "realm:" .. id)
end
