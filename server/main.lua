local function serverName()
    local name = GetConvar('sv_projectName', '')
    if name == '' then name = GetConvar('sv_hostname', '') end
    return (name:gsub('%^%d', ''))
end

GlobalState.cortexPauseServerName = serverName()

local startedAt = os.time()
local lastAsk = {}

local function dutyCount(entry)
    if GetResourceState('qbx_core') ~= 'started' then return nil end
    local ok, count = pcall(function()
        if entry.type then return exports.qbx_core:GetDutyCountType(entry.type) end
        return exports.qbx_core:GetDutyCountJob(entry.job)
    end)
    return ok and tonumber(count) or nil
end

local function info(source)
    local duty = {}
    for _, entry in ipairs(type(Config.DutyCounts) == 'table' and Config.DutyCounts or {}) do
        if type(entry) == 'table' then
            local count = dutyCount(entry)
            if count then
                local label = type(entry.label) == 'string' and entry.label ~= '' and entry.label
                    or tostring(entry.job or entry.type or '')
                duty[#duty + 1] = { label = label, count = count }
            end
        end
    end
    return {
        players = #GetPlayers(),
        slots = GetConvarInt('sv_maxclients', 48),
        id = source,
        uptime = os.time() - startedAt,
        duty = duty,
    }
end

RegisterNetEvent('cortex-pause:server:info', function()
    local source = source
    local now = GetGameTimer()
    if lastAsk[source] and now - lastAsk[source] < 1000 then return end
    lastAsk[source] = now
    TriggerClientEvent('cortex-pause:client:info', source, info(source))
end)

AddEventHandler('playerDropped', function()
    lastAsk[source] = nil
end)
