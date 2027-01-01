PauseServerBlips = {}

local RESOURCE = GetCurrentResourceName()
local FILE_PATH = 'data/blips.json'
local MAX_BLIPS = 250
local MAX_OVERRIDES = 250
local MAX_SPRITE = 966
local MAX_JOBS = 16
local WORLD = { minX = -9000.0, maxX = 9000.0, minY = -9000.0, maxY = 12000.0, minZ = -1000.0, maxZ = 4000.0 }
local DEFAULT_COLOR = '#f0f0e9'

local state = { blips = {}, overrides = {} }
local idSeq = 0

local function isAdmin(src)
    return PauseAdmin ~= nil and PauseAdmin.isAdmin(src) == true
end

local function rateAllow(bucket, src, ms)
    return PauseAdmin ~= nil and PauseAdmin.rateLimit(bucket, src, ms) == true
end

local function trim(value)
    if type(value) ~= 'string' then return nil end
    return (value:gsub('^%s+', ''):gsub('%s+$', ''))
end

local function validId(value, maxLen)
    if type(value) ~= 'string' then return false end
    local limit = maxLen or 64
    return #value >= 1 and #value <= limit and value:match('^[%w_%-]+$') ~= nil
end

local function validLine(value, maxLen)
    local cleaned = trim(value)
    if not cleaned or #cleaned == 0 or #cleaned > maxLen then return nil end
    if cleaned:find('[%z\1-\31\127]') then return nil end
    return cleaned
end

local function validColor(value)
    if value == nil then return nil, false end
    if type(value) ~= 'string' then return nil, true end
    local cleaned = trim(value)
    if cleaned == '' then return nil, false end
    if cleaned:match('^#%x%x%x%x%x%x$') == nil then return nil, true end
    return cleaned:lower(), false
end

local function validUrl(value)
    if value == nil then return nil, false end
    if type(value) ~= 'string' then return nil, true end
    local cleaned = trim(value)
    if cleaned == '' then return nil, false end
    if #cleaned > 300 or cleaned:match('^https://') == nil or cleaned:find('[%s%z\1-\31\127]') then
        return nil, true
    end
    return cleaned, false
end

local function finiteNumber(value)
    local n = type(value) == 'number' and value or (type(value) == 'string' and tonumber(value) or nil)
    if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
    return n + 0.0
end

local function validSprite(value, required, defaultValue)
    if value == nil or value == '' then
        if required then return nil, 'invalid_sprite' end
        return defaultValue, nil
    end
    local n = finiteNumber(value)
    if not n or n ~= math.floor(n) or n < 1 or n > MAX_SPRITE then
        return nil, 'invalid_sprite'
    end
    return math.floor(n), nil
end

local function validScale(value, defaultValue)
    if value == nil or value == '' then return defaultValue, nil end
    local n = finiteNumber(value)
    if not n or n < 0.5 or n > 2.0 then return nil, 'invalid_scale' end
    return n, nil
end

local function validCategory(value)
    if value == nil then return nil, false end
    if type(value) ~= 'string' then return nil, true end
    local cleaned = trim(value)
    if cleaned == '' then return nil, false end
    if not validId(cleaned, 32) then return nil, true end
    return cleaned, false
end

local function validJobs(value)
    if value == nil then return nil, nil end
    if type(value) ~= 'table' then return nil, 'invalid_jobs' end
    local count = 0
    for _ in pairs(value) do
        count = count + 1
        if count > MAX_JOBS then return nil, 'too_many_jobs' end
    end
    if count ~= #value then return nil, 'invalid_jobs' end
    local out, seen = {}, {}
    for i = 1, #value do
        local job = trim(value[i])
        if not job or #job == 0 or #job > 32 or job:match('^[%w_%-]+$') == nil then
            return nil, 'invalid_jobs'
        end
        job = job:lower()
        if not seen[job] then
            seen[job] = true
            out[#out + 1] = job
        end
    end
    if #out == 0 then return nil, nil end
    return out, nil
end

local function inWorld(x, y)
    return x >= WORLD.minX and x <= WORLD.maxX and y >= WORLD.minY and y <= WORLD.maxY
end

local function hasId(list, id)
    for i = 1, #list do
        if list[i].id == id then return true end
    end
    return false
end

local function generateId(prefix, list)
    local stamp = os.time()
    for _ = 1, 32 do
        idSeq = idSeq + 1
        local candidate = ('%s_%x_%x_%04x'):format(prefix, stamp, idSeq, math.random(0, 0xffff))
        if not hasId(list, candidate) then return candidate end
    end
    idSeq = idSeq + 1
    return ('%s_%x_%x'):format(prefix, stamp, idSeq)
end

local function resolveId(rawId, prefix, list)
    if rawId == nil then return generateId(prefix, list), nil end
    if type(rawId) ~= 'string' then return nil, 'invalid_id' end
    local cleaned = trim(rawId)
    if cleaned == '' then return generateId(prefix, list), nil end
    if not validId(cleaned, 64) then return nil, 'invalid_id' end
    return cleaned, nil
end

function PauseServerBlips.validateBlip(raw)
    if type(raw) ~= 'table' then return nil, 'invalid_payload' end
    local id, idErr = resolveId(raw.id, 'blip', state.blips)
    if not id then return nil, idErr end

    local label = validLine(raw.label, 64)
    if not label then return nil, 'invalid_label' end

    local x = finiteNumber(raw.x)
    local y = finiteNumber(raw.y)
    if not x or not y or not inWorld(x, y) then return nil, 'invalid_coords' end

    local z = 0.0
    if raw.z ~= nil and raw.z ~= '' then
        local parsedZ = finiteNumber(raw.z)
        if not parsedZ or parsedZ < WORLD.minZ or parsedZ > WORLD.maxZ then
            return nil, 'invalid_coords'
        end
        z = parsedZ
    end

    local sprite, spriteErr = validSprite(raw.sprite, false, 1)
    if spriteErr then return nil, spriteErr end

    local imageUrl, badUrl = validUrl(raw.imageUrl)
    if badUrl then return nil, 'invalid_image_url' end

    local color, badColor = validColor(raw.color)
    if badColor then return nil, 'invalid_color' end
    color = color or DEFAULT_COLOR

    local scale, scaleErr = validScale(raw.scale, 1.0)
    if scaleErr then return nil, scaleErr end

    local shortRange = true
    if raw.shortRange ~= nil then
        if type(raw.shortRange) ~= 'boolean' then return nil, 'invalid_short_range' end
        shortRange = raw.shortRange
    end

    local category, badCategory = validCategory(raw.category)
    if badCategory then return nil, 'invalid_category' end

    local jobs, jobsErr = validJobs(raw.jobs)
    if jobsErr then return nil, jobsErr end

    local nativeBlip = true
    if raw.nativeBlip ~= nil then
        if type(raw.nativeBlip) ~= 'boolean' then return nil, 'invalid_native_blip' end
        nativeBlip = raw.nativeBlip
    end

    return {
        id = id,
        label = label,
        x = x,
        y = y,
        z = z,
        sprite = sprite,
        imageUrl = imageUrl,
        color = color,
        scale = scale,
        shortRange = shortRange,
        category = category,
        jobs = jobs,
        nativeBlip = nativeBlip,
    }, nil
end

function PauseServerBlips.validateOverride(raw)
    if type(raw) ~= 'table' then return nil, 'invalid_payload' end
    local id, idErr = resolveId(raw.id, 'ovr', state.overrides)
    if not id then return nil, idErr end

    local matchType = raw.matchType
    if matchType ~= 'coord' and matchType ~= 'sprite' then
        return nil, 'invalid_match_type'
    end

    local sprite, spriteErr = validSprite(raw.sprite, matchType == 'sprite', nil)
    if spriteErr then return nil, spriteErr end

    local rawNewSprite = raw.newSprite
    if rawNewSprite == nil then rawNewSprite = raw.customSprite end
    local newSprite, newSpriteErr = validSprite(rawNewSprite, false, nil)
    if newSpriteErr then return nil, newSpriteErr end

    local x, y, radius = nil, nil, nil
    if matchType == 'coord' then
        x = finiteNumber(raw.x)
        y = finiteNumber(raw.y)
        if not x or not y or not inWorld(x, y) then return nil, 'invalid_coords' end
        if raw.radius == nil or raw.radius == '' then
            radius = 15.0
        else
            local parsedRadius = finiteNumber(raw.radius)
            if not parsedRadius or parsedRadius < 1.0 or parsedRadius > 500.0 then
                return nil, 'invalid_radius'
            end
            radius = parsedRadius
        end
    end

    local label = nil
    if raw.label ~= nil then
        if type(raw.label) ~= 'string' then return nil, 'invalid_label' end
        local trimmed = trim(raw.label)
        if trimmed ~= '' then
            label = validLine(trimmed, 64)
            if not label then return nil, 'invalid_label' end
        end
    end

    local color, badColor = validColor(raw.color)
    if badColor then return nil, 'invalid_color' end

    local category, badCategory = validCategory(raw.category)
    if badCategory then return nil, 'invalid_category' end

    local imageUrl, badUrl = validUrl(raw.imageUrl)
    if badUrl then return nil, 'invalid_image_url' end

    local scale, scaleErr = validScale(raw.scale, nil)
    if scaleErr then return nil, scaleErr end

    local hidden = false
    if raw.hidden ~= nil then
        if type(raw.hidden) ~= 'boolean' then return nil, 'invalid_hidden' end
        hidden = raw.hidden
    end

    return {
        id = id,
        matchType = matchType,
        sprite = sprite,
        newSprite = newSprite,
        x = x,
        y = y,
        radius = radius,
        label = label,
        color = color,
        category = category,
        imageUrl = imageUrl,
        scale = scale,
        hidden = hidden,
    }, nil
end

local function sanitizeToken(token)
    if type(token) == 'number' or type(token) == 'string' then return token end
    return nil
end

local function persist(nextState)
    local encoded = json.encode(nextState)
    if type(encoded) ~= 'string' then return false end
    local written = SaveResourceFile(RESOURCE, FILE_PATH, encoded, -1)
    return written == true or written == 1
end

function PauseServerBlips.save()
    return persist(state)
end

function PauseServerBlips.load()
    local nextBlips, nextOverrides = {}, {}
    local raw = LoadResourceFile(RESOURCE, FILE_PATH)
    if type(raw) == 'string' and raw ~= '' then
        local ok, decoded = pcall(json.decode, raw)
        if ok and type(decoded) == 'table' then
            if type(decoded.blips) == 'table' then
                local seen = {}
                for _, entry in ipairs(decoded.blips) do
                    if #nextBlips >= MAX_BLIPS then break end
                    local clean = PauseServerBlips.validateBlip(entry)
                    if clean and not seen[clean.id] then
                        seen[clean.id] = true
                        nextBlips[#nextBlips + 1] = clean
                    end
                end
            end
            if type(decoded.overrides) == 'table' then
                local seen = {}
                for _, entry in ipairs(decoded.overrides) do
                    if #nextOverrides >= MAX_OVERRIDES then break end
                    local clean = PauseServerBlips.validateOverride(entry)
                    if clean and not seen[clean.id] then
                        seen[clean.id] = true
                        nextOverrides[#nextOverrides + 1] = clean
                    end
                end
            end
        end
    end
    state = { blips = nextBlips, overrides = nextOverrides }
    return state
end

function PauseServerBlips.state()
    return { blips = state.blips, overrides = state.overrides }
end

local function findIndex(list, id)
    for i = 1, #list do
        if list[i].id == id then return i end
    end
    return nil
end

local function broadcast()
    TriggerClientEvent('cortex-pause:client:blips:sync', -1, {
        blips = state.blips,
        overrides = state.overrides,
    })
end

local function reply(src, ok, id, err, token)
    local payload = { ok = ok == true, id = id, error = err }
    if token ~= nil then payload.token = token end
    TriggerClientEvent('cortex-pause:client:blips:result', src, payload)
end

local function copyArray(list)
    local out = {}
    for i = 1, #list do out[i] = list[i] end
    return out
end

RegisterNetEvent('cortex-pause:server:blips:request', function()
    local src = source
    if not rateAllow('blips:request', src, 1000) then return end
    TriggerClientEvent('cortex-pause:client:blips:sync', src, {
        blips = state.blips,
        overrides = state.overrides,
        isAdmin = isAdmin(src),
    })
end)

RegisterNetEvent('cortex-pause:server:blips:save', function(payload, reqToken)
    local src = source
    local token = sanitizeToken(reqToken)
    if not isAdmin(src) then reply(src, false, nil, 'forbidden', token); return end
    if not rateAllow('blips:write', src, 250) then reply(src, false, nil, 'rate_limited', token); return end

    local blip, err = PauseServerBlips.validateBlip(payload)
    if not blip then reply(src, false, nil, err, token); return end

    local list = copyArray(state.blips)
    local idx = findIndex(list, blip.id)
    if idx then
        list[idx] = blip
    else
        if #list >= MAX_BLIPS then reply(src, false, blip.id, 'max_blips', token); return end
        list[#list + 1] = blip
    end

    local nextState = { blips = list, overrides = state.overrides }
    if not persist(nextState) then reply(src, false, blip.id, 'save_failed', token); return end
    state = nextState
    broadcast()
    reply(src, true, blip.id, nil, token)
end)

RegisterNetEvent('cortex-pause:server:blips:delete', function(payload, reqToken)
    local src = source
    local token = sanitizeToken(reqToken)
    if not isAdmin(src) then reply(src, false, nil, 'forbidden', token); return end
    if not rateAllow('blips:write', src, 250) then reply(src, false, nil, 'rate_limited', token); return end

    local id = type(payload) == 'table' and payload.id or payload
    if not validId(id, 64) then reply(src, false, nil, 'invalid_id', token); return end

    local list = copyArray(state.blips)
    local idx = findIndex(list, id)
    if not idx then reply(src, false, id, 'not_found', token); return end
    table.remove(list, idx)

    local nextState = { blips = list, overrides = state.overrides }
    if not persist(nextState) then reply(src, false, id, 'save_failed', token); return end
    state = nextState
    broadcast()
    reply(src, true, id, nil, token)
end)

RegisterNetEvent('cortex-pause:server:blips:saveOverride', function(payload, reqToken)
    local src = source
    local token = sanitizeToken(reqToken)
    if not isAdmin(src) then reply(src, false, nil, 'forbidden', token); return end
    if not rateAllow('blips:write', src, 250) then reply(src, false, nil, 'rate_limited', token); return end

    local override, err = PauseServerBlips.validateOverride(payload)
    if not override then reply(src, false, nil, err, token); return end

    local list = copyArray(state.overrides)
    local idx = findIndex(list, override.id)
    if idx then
        list[idx] = override
    else
        if #list >= MAX_OVERRIDES then reply(src, false, override.id, 'max_overrides', token); return end
        list[#list + 1] = override
    end

    local nextState = { blips = state.blips, overrides = list }
    if not persist(nextState) then reply(src, false, override.id, 'save_failed', token); return end
    state = nextState
    broadcast()
    reply(src, true, override.id, nil, token)
end)

RegisterNetEvent('cortex-pause:server:blips:deleteOverride', function(payload, reqToken)
    local src = source
    local token = sanitizeToken(reqToken)
    if not isAdmin(src) then reply(src, false, nil, 'forbidden', token); return end
    if not rateAllow('blips:write', src, 250) then reply(src, false, nil, 'rate_limited', token); return end

    local id = type(payload) == 'table' and payload.id or payload
    if not validId(id, 64) then reply(src, false, nil, 'invalid_id', token); return end

    local list = copyArray(state.overrides)
    local idx = findIndex(list, id)
    if not idx then reply(src, false, id, 'not_found', token); return end
    table.remove(list, idx)

    local nextState = { blips = state.blips, overrides = list }
    if not persist(nextState) then reply(src, false, id, 'save_failed', token); return end
    state = nextState
    broadcast()
    reply(src, true, id, nil, token)
end)

PauseServerBlips.load()
