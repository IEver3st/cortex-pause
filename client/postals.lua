PausePostals = {}

local own = GetCurrentResourceName()
local config = Config.Postals
if config == nil then config = 'auto' end
local automatic = config == 'auto'
local dirty, revision = true, 0
local watched = {}
local active

function PausePostals.ready()
    revision = revision + 1
    dirty = true
    active = false
end

local function candidate(resource)
    local declared = GetResourceMetadata(resource, 'postal_file', 0) or GetResourceMetadata(resource, 'postalFile', 0)
    if declared then return { resource = resource, file = declared, declared = true } end
    local found
    for i = 0, GetNumResourceMetadata(resource, 'file') - 1 do
        local path = GetResourceMetadata(resource, 'file', i)
        local name = path and path:lower():match('([^/\\]+)%.json$')
        if name and (name:find('postal', 1, true) or name:find('zipcode', 1, true)) then
            if found and found.file ~= path then return { resource = resource, ambiguous = true } end
            found = { resource = resource, file = path }
        end
    end
    return found
end

local function discover()
    local raw = LoadResourceFile(own, 'data/postals.json')
    if raw and not raw:match('^%s*%[%s*%]%s*$') then return { points = raw } end
    local declared, files = {}, {}
    for i = 0, GetNumResources() - 1 do
        local resource = GetResourceByFindIndex(i)
        if resource and resource ~= own and GetResourceState(resource) == 'started' then
            local source = candidate(resource)
            if source then
                watched[resource] = true
                local list = source.declared and declared or files
                list[#list + 1] = source
            end
        end
    end
    local list = #declared > 0 and declared or files
    if #list > 1 or (list[1] and list[1].ambiguous) then
        print('[cortex-pause] Multiple postal grids. Select one with Config.Postals.')
        return nil
    end
    return list[1]
end

local function loadGrid()
    watched = {}
    local source = config
    if automatic then source = discover() end
    if not source then return nil end
    if type(source) ~= 'table' then error('Invalid Config.Postals') end
    if source.points then return source.points end
    local resource = source.resource or own
    watched[resource] = true
    if GetResourceState(resource) ~= 'started' then return nil end
    if source.export then
        local api = exports[resource]
        local grid = api[source.export](api)
        if not grid then error('Postal export unavailable in ' .. resource) end
        return grid
    end
    local file = source.file or GetResourceMetadata(resource, 'postal_file', 0)
    if not file then error('Missing postal file for ' .. resource) end
    local raw = LoadResourceFile(resource, file)
    if not raw then error(('Cannot read %s/%s. Check the resource files list.'):format(resource, file)) end
    return raw
end

function PausePostals.sync()
    if not dirty or config == false then return end
    dirty = false
    local token = revision
    CreateThread(function()
        local ok, grid = pcall(loadGrid)
        if token ~= revision then return end
        if not ok then
            print('[cortex-pause] Postal source failed: ' .. tostring(grid))
            grid = nil
            dirty = true
        end
        if not grid and not active then return end
        local sent = pcall(SendNUIMessage, { action = 'map:postals', data = grid or false })
        if not sent then
            print('[cortex-pause] Cannot serialize postal grid')
            SendNUIMessage({ action = 'map:postals', data = false })
        end
        active = sent and grid ~= nil
    end)
end

local function changed(resource)
    if resource == own or config == false or dirty then return end
    if not watched[resource] and not (automatic and candidate(resource)) then return end
    revision = revision + 1
    dirty = true
    if PauseMap and PauseMap.isOpen() then
        SetTimeout(100, PausePostals.sync)
    end
end

AddEventHandler('onClientResourceStart', changed)
AddEventHandler('onClientResourceStop', changed)
