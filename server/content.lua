PauseServerContent = {}

local RESOURCE = GetCurrentResourceName()
local FILE_PATH = 'data/content.json'
local SECTIONS = {
    news = { max = 25, hasMeta = true },
    rules = { max = 40, hasMeta = false },
    guides = { max = 40, hasMeta = false },
}

local state = { news = {}, rules = {}, guides = {} }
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

local function validId(value)
    return type(value) == 'string' and #value >= 1 and #value <= 64 and value:match('^[%w_%-]+$') ~= nil
end

local function validLine(value, maxLen)
    local cleaned = trim(value)
    if not cleaned or #cleaned == 0 or #cleaned > maxLen then return nil end
    if cleaned:find('[%z\1-\31\127]') then return nil end
    return cleaned
end

local function validOptionalLine(value, maxLen)
    if value == nil then return nil, false end
    if type(value) ~= 'string' then return nil, true end
    local cleaned = trim(value)
    if cleaned == '' then return nil, false end
    if #cleaned > maxLen or cleaned:find('[%z\1-\31\127]') then return nil, true end
    return cleaned, false
end

local function validBody(value)
    if type(value) ~= 'string' then return nil end
    local normalized = value:gsub('\r\n', '\n'):gsub('\r', '\n')
    local cleaned = (normalized:gsub('^%s+', ''):gsub('%s+$', ''))
    if #cleaned == 0 or #cleaned > 1200 then return nil end
    if cleaned:find('[%z\1-\8\11-\12\14-\31\127]') then return nil end
    return cleaned
end

local function nextId(section, seen)
    local stamp = os.time()
    for _ = 1, 32 do
        idSeq = idSeq + 1
        local candidate = ('%s_%x_%x'):format(section, stamp, idSeq)
        if not seen[candidate] then return candidate end
    end
    idSeq = idSeq + 1
    return ('%s_%x_%x_%04x'):format(section, stamp, idSeq, math.random(0, 0xffff))
end

local function validateItem(section, spec, raw, seen, fallbackIndex)
    if type(raw) ~= 'table' then return nil, 'invalid_item' end

    local id
    if raw.id == nil or (type(raw.id) == 'string' and trim(raw.id) == '') then
        if fallbackIndex then
            local candidate = ('%s_%d'):format(section, fallbackIndex)
            id = not seen[candidate] and candidate or nextId(section, seen)
        else
            id = nextId(section, seen)
        end
    else
        local cleaned = trim(raw.id)
        if not cleaned or not validId(cleaned) then return nil, 'invalid_id' end
        if seen[cleaned] then return nil, 'duplicate_id' end
        id = cleaned
    end

    local title = validLine(raw.title, 80)
    if not title then return nil, 'invalid_title' end

    local body = validBody(raw.body)
    if not body then return nil, 'invalid_body' end

    local item = { id = id, title = title, body = body }
    if spec.hasMeta then
        local tag, badTag = validOptionalLine(raw.tag, 24)
        if badTag then return nil, 'invalid_tag' end
        local date, badDate = validOptionalLine(raw.date, 24)
        if badDate then return nil, 'invalid_date' end
        item.tag = tag
        item.date = date
    end

    seen[id] = true
    return item, nil
end

function PauseServerContent.validateSection(section, items)
    local spec = SECTIONS[section]
    if not spec then return nil, 'invalid_section' end
    if type(items) ~= 'table' then return nil, 'invalid_items' end

    local count = 0
    for _ in pairs(items) do
        count = count + 1
        if count > spec.max then return nil, 'too_many_items' end
    end
    if count ~= #items then return nil, 'invalid_items' end

    local out, seen = {}, {}
    for i = 1, #items do
        local clean, err = validateItem(section, spec, items[i], seen)
        if not clean then return nil, err end
        out[#out + 1] = clean
    end
    return out, nil
end

local function seedSection(section, rawList)
    local spec = SECTIONS[section]
    if not spec or type(rawList) ~= 'table' then return {} end
    local out, seen = {}, {}
    for i, entry in ipairs(rawList) do
        if #out >= spec.max then break end
        local clean = validateItem(section, spec, entry, seen, i)
        if clean then out[#out + 1] = clean end
    end
    return out
end

local function configDefaults()
    local cfg = type(Config) == 'table' and Config or {}
    return {
        news = seedSection('news', cfg.News),
        rules = seedSection('rules', cfg.Rules),
        guides = seedSection('guides', cfg.Help),
    }
end

local function persist(nextState)
    local encoded = json.encode(nextState)
    if type(encoded) ~= 'string' then return false end
    local written = SaveResourceFile(RESOURCE, FILE_PATH, encoded, -1)
    return written == true or written == 1
end

function PauseServerContent.save()
    return persist(state)
end

function PauseServerContent.load()
    local defaults = configDefaults()
    local raw = LoadResourceFile(RESOURCE, FILE_PATH)
    if type(raw) ~= 'string' or raw == '' then
        state = defaults
        return state
    end

    local ok, decoded = pcall(json.decode, raw)
    if not ok or type(decoded) ~= 'table' then
        state = defaults
        return state
    end

    state = {
        news = type(decoded.news) == 'table' and seedSection('news', decoded.news) or defaults.news,
        rules = type(decoded.rules) == 'table' and seedSection('rules', decoded.rules) or defaults.rules,
        guides = type(decoded.guides) == 'table' and seedSection('guides', decoded.guides) or defaults.guides,
    }
    return state
end

function PauseServerContent.state()
    return {
        news = state.news,
        rules = state.rules,
        guides = state.guides,
    }
end

local function sanitizeToken(token)
    if type(token) == 'number' or type(token) == 'string' then return token end
    return nil
end

local function reply(src, ok, section, items, err, token)
    local payload = { ok = ok == true, section = section, items = items, error = err }
    if token ~= nil then payload.token = token end
    TriggerClientEvent('cortex-pause:client:content:result', src, payload)
end

RegisterNetEvent('cortex-pause:server:content:request', function()
    local src = source
    if not rateAllow('content:request', src, 1000) then return end
    TriggerClientEvent('cortex-pause:client:content:sync', src, {
        news = state.news,
        rules = state.rules,
        guides = state.guides,
        isAdmin = isAdmin(src),
    })
end)

RegisterNetEvent('cortex-pause:server:content:save', function(payload, reqToken)
    local src = source
    local token = sanitizeToken(reqToken)
    local section = type(payload) == 'table' and payload.section or nil
    if not isAdmin(src) then reply(src, false, section, nil, 'forbidden', token); return end
    if not rateAllow('content:write', src, 250) then reply(src, false, section, nil, 'rate_limited', token); return end
    if type(payload) ~= 'table' then reply(src, false, nil, nil, 'invalid_payload', token); return end

    local cleaned, err = PauseServerContent.validateSection(section, payload.items)
    if not cleaned then reply(src, false, section, nil, err, token); return end

    local nextState = {
        news = section == 'news' and cleaned or state.news,
        rules = section == 'rules' and cleaned or state.rules,
        guides = section == 'guides' and cleaned or state.guides,
    }
    if not persist(nextState) then reply(src, false, section, nil, 'save_failed', token); return end

    state = nextState
    TriggerClientEvent('cortex-pause:client:content:sync', -1, {
        news = state.news,
        rules = state.rules,
        guides = state.guides,
    })
    reply(src, true, section, cleaned, nil, token)
end)

PauseServerContent.load()
