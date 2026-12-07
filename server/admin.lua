PauseAdmin = {}

local DEFAULT_ACE = 'cortex.pause.admin'
local buckets = {}

local function validSource(source)
    local src = math.tointeger(tonumber(source))
    if not src or src <= 0 then return nil end
    return src
end

local function adminAce()
    if type(Config) == 'table' and type(Config.AdminAce) == 'string' and Config.AdminAce ~= '' then
        return Config.AdminAce
    end
    return DEFAULT_ACE
end

local function hasFrameworkGroup(src, groups)
    if GetResourceState('qbx_core') == 'started' then
        for _, group in ipairs(groups) do
            if type(group) == 'string' and group ~= '' then
                local ok, allowed = pcall(function()
                    return exports.qbx_core:HasPermission(src, group)
                end)
                if ok and allowed == true then return true end
            end
        end
        return false
    end
    if GetResourceState('qb-core') == 'started' then
        for _, group in ipairs(groups) do
            if type(group) == 'string' and group ~= '' then
                local ok, allowed = pcall(function()
                    local core = exports['qb-core']:GetCoreObject()
                    if type(core) == 'table' and type(core.Functions) == 'table'
                        and type(core.Functions.HasPermission) == 'function' then
                        return core.Functions.HasPermission(src, group)
                    end
                    return exports['qb-core']:HasPermission(src, group)
                end)
                if ok and allowed == true then return true end
            end
        end
    end
    return false
end

function PauseAdmin.isAdmin(source)
    local src = validSource(source)
    if not src then return false end
    local ace = IsPlayerAceAllowed(src, adminAce())
    if ace == true or ace == 1 then return true end
    local groups = type(Config) == 'table' and Config.AdminGroups or nil
    if type(groups) == 'table' and #groups > 0 then
        return hasFrameworkGroup(src, groups)
    end
    return false
end

-- Returns true when allowed and stamps the bucket; false when rate-limited or invalid source.
function PauseAdmin.rateLimit(bucket, source, ms)
    local src = validSource(source)
    if not src or type(bucket) ~= 'string' or bucket == '' then return false end
    local window = tonumber(ms) or 500
    if window < 0 then window = 0 end
    local now = GetGameTimer()
    local perPlayer = buckets[src]
    if not perPlayer then
        perPlayer = {}
        buckets[src] = perPlayer
    end
    local last = perPlayer[bucket]
    if last and (now - last) < window then return false end
    perPlayer[bucket] = now
    return true
end

RegisterNetEvent('cortex-pause:server:checkAdmin', function()
    local src = source
    if not PauseAdmin.rateLimit('admin:check', src, 1000) then return end
    TriggerClientEvent('cortex-pause:client:admin', src, PauseAdmin.isAdmin(src))
end)

AddEventHandler('playerDropped', function()
    local src = validSource(source)
    if src then buckets[src] = nil end
end)
