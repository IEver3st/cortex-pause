PauseBlips = {}

local RESOURCE = GetCurrentResourceName()
local RESULT_TIMEOUT_MS = 8000
local SYNC_DEBOUNCE_MS = 1000

local isAdmin = false
local blips = {}
local overrides = {}
local managedHandles = {}
local syncedBlips = false
local contentLoaded = false
local contentState = { news = {}, rules = {}, guides = {} }
local cachedJob = nil
local lastSyncAt = -SYNC_DEBOUNCE_MS

local reqSeq = 0
local pendingBlips = {}
local pendingContent = {}

local function started(resource)
    return GetResourceState(resource) == 'started'
end

local function forgetMap()
    if PauseMap and type(PauseMap.forget) == 'function' then
        PauseMap.forget()
    end
end

local function currentJob()
    if started('qbx_core') then
        local ok, data = pcall(function() return exports.qbx_core:GetPlayerData() end)
        if ok and type(data) == 'table' and type(data.job) == 'table'
            and type(data.job.name) == 'string' and data.job.name ~= '' then
            return data.job.name:lower()
        end
    end

    local qbx = rawget(_G, 'QBX')
    if type(qbx) == 'table' then
        local ok, name = pcall(function()
            local pd = qbx.PlayerData
            return type(pd) == 'table' and type(pd.job) == 'table' and pd.job.name or nil
        end)
        if ok and type(name) == 'string' and name ~= '' then
            return name:lower()
        end
    end

    if started('qb-core') then
        local ok, data = pcall(function()
            local core = exports['qb-core']:GetCoreObject()
            return core and core.Functions and core.Functions.GetPlayerData() or nil
        end)
        if ok and type(data) == 'table' and type(data.job) == 'table'
            and type(data.job.name) == 'string' and data.job.name ~= '' then
            return data.job.name:lower()
        end
    end

    if LocalPlayer and LocalPlayer.state then
        local ok, job = pcall(function()
            local stateJob = LocalPlayer.state.job
            if type(stateJob) == 'string' and stateJob ~= '' then return stateJob end
            if type(stateJob) == 'table' and type(stateJob.name) == 'string' and stateJob.name ~= '' then
                return stateJob.name
            end
            return nil
        end)
        if ok and type(job) == 'string' and job ~= '' then
            return job:lower()
        end
    end

    return cachedJob
end

local function visibleToPlayer(blip, jobName)
    if type(blip) ~= 'table' then return false end
    local jobs = blip.jobs
    if type(jobs) ~= 'table' or #jobs == 0 then return true end
    local job = jobName
    if job == nil then job = currentJob() end
    if type(job) ~= 'string' or job == '' then return false end
    job = job:lower()
    for i = 1, #jobs do
        local allowed = jobs[i]
        if type(allowed) == 'string' and allowed:lower() == job then
            return true
        end
    end
    return false
end

local function hexToRgba(hex)
    if type(hex) ~= 'string' then return 0 end
    local r, g, b = hex:match('^#(%x%x)(%x%x)(%x%x)$')
    if not r then return 0 end
    return (tonumber(r, 16) << 24) | (tonumber(g, 16) << 16) | (tonumber(b, 16) << 8) | 0xFF
end

local function clearManagedBlips()
    for handle in pairs(managedHandles) do
        if DoesBlipExist(handle) then RemoveBlip(handle) end
    end
    managedHandles = {}
end

local function rebuildNativeBlips(explicitJob)
    clearManagedBlips()
    local job = explicitJob ~= nil and explicitJob or currentJob()
    for i = 1, #blips do
        local b = blips[i]
        if b.nativeBlip ~= false and visibleToPlayer(b, job) then
            local handle = AddBlipForCoord(b.x + 0.0, b.y + 0.0, (b.z or 0.0) + 0.0)
            if handle and handle ~= 0 and DoesBlipExist(handle) then
                SetBlipSprite(handle, math.floor(b.sprite or 1))
                SetBlipDisplay(handle, 4)
                SetBlipScale(handle, (b.scale or 1.0) + 0.0)
                SetBlipColour(handle, hexToRgba(b.color))
                SetBlipAsShortRange(handle, b.shortRange ~= false)
                BeginTextCommandSetBlipName('STRING')
                AddTextComponentSubstringPlayerName(b.label or '')
                EndTextCommandSetBlipName(handle)
                managedHandles[handle] = b.id
            end
        end
    end
end

local function playerPos()
    local ped = PlayerPedId()
    if not DoesEntityExist(ped) then return { x = 0.0, y = 0.0, z = 0.0 } end
    local coords = GetEntityCoords(ped)
    return {
        x = math.floor(coords.x * 100 + 0.5) / 100,
        y = math.floor(coords.y * 100 + 0.5) / 100,
        z = math.floor(coords.z * 100 + 0.5) / 100,
    }
end

local function fallbackContent()
    local cfg = type(Config) == 'table' and Config or {}
    return {
        news = type(cfg.News) == 'table' and cfg.News or {},
        rules = type(cfg.Rules) == 'table' and cfg.Rules or {},
        guides = type(cfg.Help) == 'table' and cfg.Help or {},
    }
end

local function requestSync(force)
    local now = GetGameTimer()
    if not force and (now - lastSyncAt) < SYNC_DEBOUNCE_MS then return end
    lastSyncAt = now
    TriggerServerEvent('cortex-pause:server:blips:request')
    TriggerServerEvent('cortex-pause:server:content:request')
end

function PauseBlips.isAdmin()
    return isAdmin == true
end

function PauseBlips.isManagedHandle(handle)
    return managedHandles[handle] ~= nil
end

function PauseBlips.raw()
    return { blips = blips, overrides = overrides }
end

function PauseBlips.applyOverride(entry)
    if type(entry) ~= 'table' or #overrides == 0 then return entry end

    local best, bestDist = nil, nil
    local ex, ey = entry.x, entry.y
    if type(ex) == 'number' and type(ey) == 'number' then
        for i = 1, #overrides do
            local ovr = overrides[i]
            if ovr.matchType == 'coord' and (ovr.sprite == nil or entry.sprite == ovr.sprite) then
                local dx = ex - ovr.x
                local dy = ey - ovr.y
                local r = ovr.radius or 15.0
                local distSq = dx * dx + dy * dy
                if distSq <= (r * r) and (not bestDist or distSq < bestDist) then
                    best = ovr
                    bestDist = distSq
                end
            end
        end
    end

    if not best and entry.sprite ~= nil then
        for i = 1, #overrides do
            local ovr = overrides[i]
            if ovr.matchType == 'sprite' and ovr.sprite ~= nil and entry.sprite == ovr.sprite then
                best = ovr
                break
            end
        end
    end

    if not best then return entry end
    if best.hidden == true then return nil end

    local replacementSprite = best.newSprite
    if replacementSprite == nil then replacementSprite = best.customSprite end
    if replacementSprite ~= nil then
        entry.origSprite = entry.sprite
        entry.sprite = replacementSprite
        entry.spriteOverridden = true
    end
    if best.label ~= nil then entry.name = best.label end
    if best.color ~= nil then entry.color = best.color end
    if best.category ~= nil then entry.category = best.category end
    if best.imageUrl ~= nil then entry.imageUrl = best.imageUrl end
    if best.scale ~= nil then entry.scale = best.scale end
    return entry
end

function PauseBlips.customEntries(areaFn)
    local out = {}
    if #blips == 0 then return out end
    local job, asked = nil, false
    local hasArea = type(areaFn) == 'function'
    for i = 1, #blips do
        local b = blips[i]
        if not asked and type(b.jobs) == 'table' and #b.jobs > 0 then
            job, asked = currentJob() or '', true
        end
        if visibleToPlayer(b, job) then
            out[#out + 1] = {
                id = 'custom:' .. b.id,
                custom = true,
                customId = b.id,
                x = b.x,
                y = b.y,
                sprite = b.sprite,
                imageUrl = b.imageUrl,
                color = b.color,
                scale = b.scale,
                shortRange = b.shortRange,
                name = b.label,
                area = hasArea and areaFn(b.x, b.y, b.z or 0.0) or nil,
                category = b.category,
                jobs = b.jobs,
                jobOnly = b.jobs,
            }
        end
    end
    return out
end

function PauseBlips.creatorState()
    return {
        isAdmin = isAdmin == true,
        blips = blips,
        overrides = overrides,
        playerPos = playerPos(),
    }
end

function PauseBlips.content()
    if not contentLoaded then return fallbackContent() end
    return {
        news = contentState.news,
        rules = contentState.rules,
        guides = contentState.guides,
    }
end

function PauseBlips.refresh()
    requestSync(true)
end

local function awaitServer(pendingMap, eventName, payload, cb, onDone)
    reqSeq = reqSeq + 1
    local token = reqSeq
    local finished = false
    local function resolve(result)
        if finished then return end
        finished = true
        pendingMap[token] = nil
        if onDone then onDone(result) end
        cb(result)
    end
    pendingMap[token] = resolve
    SetTimeout(RESULT_TIMEOUT_MS, function()
        resolve({ ok = false, error = 'timeout' })
    end)
    TriggerServerEvent(eventName, payload, token)
end

RegisterNetEvent('cortex-pause:client:admin', function(flag)
    if type(flag) == 'boolean' then
        isAdmin = flag
        SendNUIMessage({ action = 'pause:admin', data = { isAdmin = isAdmin } })
    end
end)

RegisterNetEvent('cortex-pause:client:blips:sync', function(payload)
    if type(payload) ~= 'table' then return end
    if type(payload.isAdmin) == 'boolean' then isAdmin = payload.isAdmin end
    if type(payload.blips) == 'table' then blips = payload.blips end
    if type(payload.overrides) == 'table' then overrides = payload.overrides end
    syncedBlips = true
    rebuildNativeBlips()
    forgetMap()
    SendNUIMessage({ action = 'pause:blips', data = PauseBlips.creatorState() })
end)

RegisterNetEvent('cortex-pause:client:blips:result', function(result)
    if type(result) ~= 'table' then return end
    local token = result.token
    local resolver = token and pendingBlips[token] or nil
    if not resolver then
        local firstKey = next(pendingBlips)
        if firstKey then resolver = pendingBlips[firstKey] end
    end
    if resolver then
        resolver({
            ok = result.ok == true,
            id = result.id,
            error = result.error,
        })
    end
end)

RegisterNetEvent('cortex-pause:client:content:sync', function(payload)
    if type(payload) ~= 'table' then return end
    if type(payload.isAdmin) == 'boolean' then isAdmin = payload.isAdmin end
    local defaults = fallbackContent()
    contentState = {
        news = type(payload.news) == 'table' and payload.news or (contentLoaded and contentState.news or defaults.news),
        rules = type(payload.rules) == 'table' and payload.rules or (contentLoaded and contentState.rules or defaults.rules),
        guides = type(payload.guides) == 'table' and payload.guides or (contentLoaded and contentState.guides or defaults.guides),
    }
    contentLoaded = true
    SendNUIMessage({
        action = 'pause:content',
        data = {
            news = contentState.news,
            rules = contentState.rules,
            guides = contentState.guides,
            isAdmin = isAdmin == true,
        },
    })
end)

RegisterNetEvent('cortex-pause:client:content:result', function(result)
    if type(result) ~= 'table' then return end
    local token = result.token
    local resolver = token and pendingContent[token] or nil
    if not resolver then
        local firstKey = next(pendingContent)
        if firstKey then resolver = pendingContent[firstKey] end
    end
    if resolver then
        resolver({
            ok = result.ok == true,
            section = result.section,
            items = result.items,
            error = result.error,
        })
    end
end)

RegisterNUICallback('blipsState', function(_, cb)
    if not syncedBlips then requestSync(false) end
    cb(PauseBlips.creatorState())
end)

RegisterNUICallback('blipsSave', function(data, cb)
    local payload = type(data) == 'table' and type(data.blip) == 'table' and data.blip or data
    awaitServer(pendingBlips, 'cortex-pause:server:blips:save', payload, cb, function(res)
        if res.ok then forgetMap() end
    end)
end)

RegisterNUICallback('blipsDelete', function(data, cb)
    local payload = type(data) == 'table' and data.id or data
    awaitServer(pendingBlips, 'cortex-pause:server:blips:delete', payload, cb, function(res)
        if res.ok then forgetMap() end
    end)
end)

RegisterNUICallback('blipsSaveOverride', function(data, cb)
    local payload = type(data) == 'table' and type(data.override) == 'table' and data.override or data
    awaitServer(pendingBlips, 'cortex-pause:server:blips:saveOverride', payload, cb, function(res)
        if res.ok then forgetMap() end
    end)
end)

RegisterNUICallback('blipsDeleteOverride', function(data, cb)
    local payload = type(data) == 'table' and data.id or data
    awaitServer(pendingBlips, 'cortex-pause:server:blips:deleteOverride', payload, cb, function(res)
        if res.ok then forgetMap() end
    end)
end)

RegisterNUICallback('contentSave', function(data, cb)
    awaitServer(pendingContent, 'cortex-pause:server:content:save', data, cb)
end)

RegisterNetEvent('QBCore:Client:OnJobUpdate', function(job)
    local newJob = type(job) == 'table' and type(job.name) == 'string' and job.name ~= '' and job.name:lower() or nil
    cachedJob = newJob
    rebuildNativeBlips(newJob)
    forgetMap()
end)

local function onPlayerLoaded()
    cachedJob = nil
    requestSync(false)
    rebuildNativeBlips()
    forgetMap()
end

RegisterNetEvent('qbx_core:client:playerLoaded', onPlayerLoaded)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', onPlayerLoaded)

CreateThread(function()
    Wait(500)
    requestSync(true)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= RESOURCE then return end
    clearManagedBlips()
    pendingBlips = {}
    pendingContent = {}
end)
