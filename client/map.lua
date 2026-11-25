PauseMap = {}

local RESOURCE = GetCurrentResourceName()
local FEED_MS = 2000
local SCAN_MS = 30000
local MAX_SPRITE = 966
local BLIPS_PER_SPRITE = 400
local WAYPOINT_SPRITE = 8
local SKIP_SPRITES = { [6] = true, [7] = true, [8] = true, [9] = true, [10] = true }
local HIDDEN_DISPLAYS = { [0] = true, [5] = true }
local WORLD = { minX = -4200.0, minY = -4400.0, maxX = 4600.0, maxY = 8400.0 }
local PAD_INPUTS = { { 188, 'up' }, { 187, 'down' }, { 189, 'left' }, { 190, 'right' },
    { 201, 'accept' }, { 202, 'back' }, { 205, 'prev' }, { 206, 'next' }, { 203, 'alt' } }
local PAD_AXIS = { x = 195, y = 196, rotate = 197, zoomOut = 207, zoomIn = 208 }
local GPS_SLOT_WAYPOINT = 0
local ROUTE_STEP = 8.0
local ROUTE_FAR_STEP = 20.0
local ROUTE_NEAR_METRES = 1600.0
local ROUTE_MAX_POINTS = 800
local ROUTE_END_GAP = 0.5
local ROUTE_MOVE_GAP = 2.0
local WAYPOINT_FEEDS = { 250, 450, 700 }

local session = nil
local external = {}
local sprites = {}
local scannedAt = -SCAN_MS
local hudColours = {}
local spriteNames = {}
local areas = {}
local AREA_CELL = 10
local zoneNames = nil
local lastSignature = nil
local routeKey = nil
local routeFrom = nil
local routeFound = false

local function inWorld(x, y)
    return x == x and y == y and x >= WORLD.minX and x <= WORLD.maxX and y >= WORLD.minY and y <= WORLD.maxY
end

local function hudColour(blip)
    local ok, index = pcall(GetBlipHudColour, blip)
    if not ok or type(index) ~= 'number' then return '#f0f0e9' end
    local cached = hudColours[index]
    if cached then return cached end
    local read, r, g, b = pcall(GetHudColour, index)
    cached = read and r and ('#%02x%02x%02x'):format(r, g, b) or '#f0f0e9'
    hudColours[index] = cached
    return cached
end

local function spriteName(sprite)
    local cached = spriteNames[sprite]
    if cached ~= nil then return cached or nil end
    local label = GetLabelText(('BLIP_%d'):format(sprite))
    cached = label and label ~= 'NULL' and label ~= '' and label or false
    spriteNames[sprite] = cached
    return cached or nil
end

local function areaOf(x, y, z)
    local cell = ('%d:%d'):format(x // AREA_CELL, y // AREA_CELL)
    local cached = areas[cell]
    if cached then return cached end
    cached = PauseData.zoneLabel(x, y, z)
    areas[cell] = cached
    return cached
end

local function scanSprites()
    local list = {}
    for sprite = 1, MAX_SPRITE do
        if not SKIP_SPRITES[sprite] and DoesBlipExist(GetFirstBlipInfoId(sprite)) then list[#list + 1] = sprite end
    end
    sprites = list
end

local function gather()
    local now = GetGameTimer()
    if now - scannedAt >= SCAN_MS then
        scanSprites()
        scannedAt = now
    end
    local blips, seen, signature = {}, {}, 0
    for _, sprite in ipairs(sprites) do
        local blip = GetFirstBlipInfoId(sprite)
        local guard = 0
        while DoesBlipExist(blip) and guard < BLIPS_PER_SPRITE do
            guard = guard + 1
            if not HIDDEN_DISPLAYS[GetBlipInfoIdDisplay(blip)] and GetBlipAlpha(blip) > 0 then
                local coords = GetBlipInfoIdCoord(blip)
                local x, y = coords.x, coords.y
                if inWorld(x, y) then
                    local spot = ('%d:%d:%d'):format(sprite, math.floor(x), math.floor(y))
                    if not seen[spot] then
                        seen[spot] = true
                        local id = ('%d:%d'):format(sprite, blip)
                        local colour = hudColour(blip)
                        blips[#blips + 1] = { id = id, x = math.floor(x * 10 + 0.5) / 10, y = math.floor(y * 10 + 0.5) / 10,
                            sprite = sprite, color = colour, name = spriteName(sprite), area = areaOf(x, y, coords.z) }
                        signature = (signature * 31 + sprite * 7 + math.floor(x) * 3 + math.floor(y) + #colour) % 2147483647
                    end
                end
            end
            blip = GetNextBlipInfoId(sprite)
        end
    end
    for key, place in pairs(external) do
        if GetResourceState(place.owner) == 'started' then
            local id = 'place:' .. key
            blips[#blips + 1] = { id = id, x = place.x, y = place.y, sprite = place.sprite, color = place.color,
                name = place.label, area = areaOf(place.x, place.y, 0.0), category = place.category }
            signature = (signature * 31 + math.floor(place.x) * 3 + math.floor(place.y) + #place.label) % 2147483647
        end
    end
    return blips, signature
end

local function waypoint()
    if not IsWaypointActive() then return false end
    local blip = GetFirstBlipInfoId(WAYPOINT_SPRITE)
    if not DoesBlipExist(blip) then return false end
    local coords = GetBlipInfoIdCoord(blip)
    return { x = coords.x, y = coords.y }
end

local function gpsRoute(step, farStep, limit)
    local points, travelled, last = {}, 0.0, nil
    while #points < limit * 3 do
        local found, spot = GetPosAlongGpsTypeRoute(true, travelled, GPS_SLOT_WAYPOINT)
        if not found or not spot then break end
        if last and #(spot - last) < ROUTE_END_GAP then break end
        points[#points + 1] = math.floor(spot.x * 10 + 0.5) / 10
        points[#points + 1] = math.floor(spot.y * 10 + 0.5) / 10
        points[#points + 1] = math.floor(spot.z + 0.5)
        last = spot
        travelled = travelled + (travelled < ROUTE_NEAR_METRES and step or farStep)
    end
    return #points >= 6 and points or false
end

local function route(target, coords)
    if not target then
        routeKey = nil
        return nil
    end
    local key = ('%d:%d'):format(math.floor(target.x), math.floor(target.y))
    if key == routeKey and routeFrom and #(coords - routeFrom) < ROUTE_MOVE_GAP and routeFound then return nil end
    local points = gpsRoute(ROUTE_STEP, ROUTE_FAR_STEP, ROUTE_MAX_POINTS)
    routeKey = key
    routeFrom = coords
    routeFound = points ~= false
    return points
end

function PauseMap.feed(force)
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local target = waypoint()
    local data = {
        pose = { x = coords.x, y = coords.y, z = coords.z, h = GetEntityHeading(ped) },
        waypoint = target,
        route = route(target, coords),
        clock = { h = GetClockHours(), m = GetClockMinutes() },
        metric = ShouldUseMetricMeasurements() == true,
    }
    local blips, signature = gather()
    if force or signature ~= lastSignature then
        lastSignature = signature
        data.blips = blips
    end
    return data
end

function PauseMap.forget()
    lastSignature = nil
    routeKey = nil
end

function PauseMap.debugRoute(step, slot)
    local out = { active = tostring(IsWaypointActive()), length = GetGpsBlipRouteLength(), found = tostring(GetGpsBlipRouteFound()),
        radarHidden = tostring(IsRadarHidden()), vehicle = GetVehiclePedIsIn(PlayerPedId(), false), slots = {} }
    for _, kind in ipairs({ 0, 1, 2 }) do
        local found, spot = GetPosAlongGpsTypeRoute(true, 50.0, kind)
        out.slots[#out.slots + 1] = { slot = kind, found = tostring(found), x = spot and spot.x, y = spot and spot.y }
    end
    local points = gpsRoute(step or ROUTE_STEP, step or ROUTE_FAR_STEP, 4000)
    out.count = points and #points // 3 or 0
    if points then
        out.head = { table.unpack(points, 1, math.min(#points, 18)) }
        out.tail = { table.unpack(points, math.max(1, #points - 17), #points) }
        local total = 0.0
        for i = 4, #points, 3 do
            total = total + math.sqrt((points[i] - points[i - 3]) ^ 2 + (points[i + 1] - points[i - 2]) ^ 2)
        end
        out.metres = math.floor(total)
    end
    local past, spot = GetPosAlongGpsTypeRoute(true, 99999.0, slot or GPS_SLOT_WAYPOINT)
    out.past = { found = past == true, x = spot and spot.x, y = spot and spot.y }
    local loose, near = GetPosAlongGpsTypeRoute(false, 0.0, slot or GPS_SLOT_WAYPOINT)
    out.loose = { found = loose == true, x = near and near.x, y = near and near.y }
    local coords = GetEntityCoords(PlayerPedId())
    out.from = { x = coords.x, y = coords.y, z = coords.z }
    out.target = waypoint()
    return out
end

local function categories()
    local list = {}
    for index, category in ipairs(Config.Categories or {}) do
        list[index] = { id = category.id, label = category.label, icon = category.icon or 'pin',
            sprites = category.sprites or {}, icons = category.icons or {} }
    end
    return list
end

local function zones()
    if zoneNames then return zoneNames end
    zoneNames = {}
    local raw = LoadResourceFile(RESOURCE, 'web/dist/map/labels.json')
    local ok, labels = pcall(json.decode, raw or '[]')
    if not ok or type(labels) ~= 'table' then return zoneNames end
    for _, label in ipairs(labels) do
        if type(label) == 'table' and type(label.code) == 'string' then
            local name = GetLabelText(label.code)
            if name and name ~= 'NULL' and name ~= '' then zoneNames[label.code] = name end
        end
    end
    return zoneNames
end

local MAX_PLACES = 200
local PAD_STEP = 1 / 60
local padElapsed = 0.0

local function current(data)
    return session ~= nil and type(data) == 'table' and data.generation == session.generation and data.key == session.key
end

local function pad()
    for _, binding in ipairs(PAD_INPUTS) do
        if IsDisabledControlJustPressed(2, binding[1]) then
            SendNUIMessage({ action = 'pause:input', data = { input = binding[2] } })
            break
        end
    end
    padElapsed = padElapsed + GetFrameTime()
    if padElapsed < PAD_STEP then return end
    local scale = math.min(4.0, padElapsed * 60.0)
    padElapsed = 0.0
    local x = GetDisabledControlNormal(2, PAD_AXIS.x)
    local y = GetDisabledControlNormal(2, PAD_AXIS.y)
    local push = math.min(1.0, math.sqrt(x * x + y * y))
    x, y = x * push, y * push
    local rotate = GetDisabledControlNormal(2, PAD_AXIS.rotate)
    local zoom = GetDisabledControlNormal(2, PAD_AXIS.zoomIn) - GetDisabledControlNormal(2, PAD_AXIS.zoomOut)
    if math.abs(x) > 0.15 or math.abs(y) > 0.15 or math.abs(rotate) > 0.2 or math.abs(zoom) > 0.1 then
        SendNUIMessage({ action = 'map:pad', data = {
            x = math.abs(x) > 0.15 and x * scale or 0.0, y = math.abs(y) > 0.15 and y * scale or 0.0,
            rotate = math.abs(rotate) > 0.2 and rotate * scale or 0.0, zoom = zoom * scale,
        } })
    end
end

local function finish(reason)
    local token = session
    if not token then return end
    session = nil
    lastSignature = nil
    SendNUIMessage({ action = 'map:close' })
    if token.onExit then token.onExit(reason) end
end

function PauseMap.isOpen()
    return session ~= nil
end

function PauseMap.close(reason)
    finish(reason or 'closed')
end

function PauseMap.open(onExit, generation, key)
    if session then return false end
    session = { onExit = onExit, generation = generation, key = key, opened = GetGameTimer() }
    local token = session
    local data = PauseMap.feed(true)
    SendNUIMessage({ action = 'map:open', data = {
        generation = generation, key = key, categories = categories(), metric = data.metric, zones = zones(), feed = data,
    } })
    SetNuiFocus(true, true)
    PauseMinimap.layer(true)
    CreateThread(function()
        local nextFeed = GetGameTimer() + FEED_MS
        local lastPose = data.pose
        local lastWp = data.waypoint
        local lastClock = data.clock
        local lastMetric = data.metric
        while session == token do
            HideHudAndRadarThisFrame()
            DisableAllControlActions(0)
            DisableAllControlActions(2)
            DisableFrontendThisFrame()
            DisablePlayerFiring(PlayerId(), true)
            if IsPauseMenuActive() then SetFrontendActive(false) end
            if not IsUsingKeyboard(2) then pad() end
            local now = GetGameTimer()
            if now >= nextFeed then
                nextFeed = now + FEED_MS
                local next = PauseMap.feed(false)
                local poseMoved = not lastPose
                    or math.abs(next.pose.x - lastPose.x) > 0.5
                    or math.abs(next.pose.y - lastPose.y) > 0.5
                    or math.abs((next.pose.z or 0) - (lastPose.z or 0)) > 0.5
                    or math.abs(next.pose.h - lastPose.h) > 1.0
                local wpChanged = (next.waypoint == false) ~= (lastWp == false)
                    or (type(next.waypoint) == 'table' and type(lastWp) == 'table'
                        and (math.abs(next.waypoint.x - lastWp.x) > 1.0 or math.abs(next.waypoint.y - lastWp.y) > 1.0))
                local clockChanged = not lastClock or next.clock.h ~= lastClock.h or next.clock.m ~= lastClock.m
                local metricChanged = next.metric ~= lastMetric
                if next.blips ~= nil or next.route ~= nil or poseMoved or wpChanged or clockChanged or metricChanged then
                    lastPose = next.pose
                    lastWp = next.waypoint
                    lastClock = next.clock
                    lastMetric = next.metric
                    SendNUIMessage({ action = 'map:feed', data = next })
                end
            end
            Wait(0)
        end
    end)
    return true
end

RegisterNUICallback('mapWaypoint', function(data, cb)
    if not current(data) then cb({ ok = false, error = 'stale' }); return end
    if data.clear == true then
        SetWaypointOff()
        PlaySoundFrontend(-1, 'CANCEL', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
        cb({ ok = true })
        return
    end
    local x, y = tonumber(data.x), tonumber(data.y)
    if not x or not y or not inWorld(x, y) then cb({ ok = false, error = 'range' }); return end
    SetNewWaypoint(x + 0.0, y + 0.0)
    PlaySoundFrontend(-1, 'WAYPOINT_SET', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
    cb({ ok = true })
    local token = session
    CreateThread(function()
        for _, gap in ipairs(WAYPOINT_FEEDS) do
            Wait(gap)
            if session ~= token then return end
            routeKey = nil
            SendNUIMessage({ action = 'map:feed', data = PauseMap.feed(false) })
        end
    end)
end)

RegisterNUICallback('mapClose', function(data, cb)
    cb({ ok = true })
    if current(data) then finish(data.reason == 'close' and 'close' or 'back') end
end)

local function validId(value)
    return type(value) == 'string' and #value <= 64 and value:match('^[%w_%-]+$') ~= nil
end

local function validColour(value)
    return type(value) == 'string' and value:match('^#%x%x%x%x%x%x$') ~= nil
end

exports('addPlace', function(definition)
    if type(definition) ~= 'table' or not validId(definition.id) or type(definition.label) ~= 'string'
        or #definition.label == 0 or #definition.label > 64
        or type(definition.x) ~= 'number' or type(definition.y) ~= 'number' or not inWorld(definition.x, definition.y) then
        return false, 'invalid_place'
    end
    local owner = GetInvokingResource() or RESOURCE
    local slot = owner .. ':' .. definition.id
    if not external[slot] then
        local count = 0
        for _, place in pairs(external) do
            if place.owner == owner then count = count + 1 end
        end
        if count >= MAX_PLACES then return false, 'too_many_places' end
    end
    external[slot] = {
        owner = owner, label = definition.label, x = definition.x + 0.0, y = definition.y + 0.0,
        category = validId(definition.category) and definition.category or nil,
        sprite = math.type(definition.sprite) == 'integer' and definition.sprite or 1,
        color = validColour(definition.color) and definition.color:lower() or '#f0f0e9',
    }
    lastSignature = nil
    return true
end)

exports('removePlace', function(id)
    local owner = GetInvokingResource() or RESOURCE
    external[owner .. ':' .. tostring(id)] = nil
    lastSignature = nil
    return true
end)

AddEventHandler('onResourceStop', function(resource)
    for key, place in pairs(external) do
        if place.owner == resource then external[key] = nil end
    end
end)

function PauseMap.debugBlips()
    local blips = gather()
    local counts, order = {}, {}
    for _, blip in ipairs(blips) do
        local entry = counts[blip.sprite]
        if not entry then
            entry = { sprite = blip.sprite, name = blip.name, color = blip.color, count = 0 }
            counts[blip.sprite] = entry
            order[#order + 1] = entry
        end
        entry.count = entry.count + 1
    end
    return order
end

function PauseMap.debugState()
    return {
        open = session ~= nil,
        focused = IsNuiFocused(),
        sprites = #sprites,
        waypoint = waypoint(),
        frontend = IsPauseMenuActive(),
    }
end
