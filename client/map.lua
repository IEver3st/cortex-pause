PauseMap = {}

local RESOURCE = GetCurrentResourceName()
local FEED_MS = 1000
local PAUSE_GUARD_MS = 100
local SCAN_MS = 2000
local MAX_SPRITE = 966
local BLIPS_PER_SPRITE = 400
local WAYPOINT_SPRITE = 8
local SKIP_SPRITES = { [6] = true, [7] = true, [8] = true, [9] = true, [10] = true }
local HIDDEN_DISPLAYS = { [0] = true, [5] = true }
local WORLD = { minX = -4200.0, minY = -4400.0, maxX = 4600.0, maxY = 8400.0 }
local PLACE_REACH = { minX = -9000.0, minY = -9000.0, maxX = 9000.0, maxY = 12000.0 }
local PAD_INPUTS = { { 188, 'up' }, { 187, 'down' }, { 189, 'left' }, { 190, 'right' },
    { 201, 'accept' }, { 202, 'back' }, { 205, 'prev' }, { 206, 'next' }, { 203, 'alt' } }
local PAD_REPEATABLE = { [188] = true, [187] = true, [189] = true, [190] = true }
local PAD_REPEAT_DELAY_MS = 360
local PAD_REPEAT_RATE_MS = 100
local PAD_AXIS = { x = 195, y = 196, rotate = 197, zoomOut = 207, zoomIn = 208 }
local GPS_SLOT_WAYPOINT = 0
local GPS_SLOT_BLIP = 1
local GPS_SLOT_DISCRETE = 2
local ROUTE_STEP = 8.0
local ROUTE_FAR_STEP = 20.0
local ROUTE_NEAR_METRES = 1600.0
local ROUTE_MAX_POINTS = 800
local ROUTE_END_GAP = 0.5
local ROUTE_MOVE_GAP = 2.0
local ROUTE_LEN_GAP = 12.0
local WAYPOINT_FEEDS = { 250, 450, 700 }
local DISTANCE_ASK_MS = 900
local DISTANCE_KEEP_MS = 4000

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
local routeSlot = nil
local routeFrom = nil
local routeLen = nil
local routeFound = false
local prevWaypoint = nil

local mapAreas = { WORLD }
local addonsActive = false
local distance = { id = 0, askedAt = -DISTANCE_ASK_MS }

local function inArea(area, x, y)
    return x >= area.minX and x <= area.maxX and y >= area.minY and y <= area.maxY
end

local function inWorld(x, y)
    for i = 1, #mapAreas do
        if inArea(mapAreas[i], x, y) then return true end
    end
    return false
end

function PauseMap.setAddonBounds(bounds, active)
    addonsActive = active
    distance.metres = nil
    mapAreas = { WORLD }
    for _, area in ipairs(bounds) do mapAreas[#mapAreas + 1] = area end
    scannedAt = -SCAN_MS
    lastSignature = nil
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

local refreshToken
local activeCount
local observed = {}
local known = {}
local checkedAt = 0
local STYLE_REFRESH_MS = 4000
local DISCOVERY_MS = 8000
local function scanSprites(sliced)
    local list = {}
    for sprite = 1, MAX_SPRITE do
        if sliced and sprite % 32 == 0 then
            Wait(0)
            if sliced ~= refreshToken then return false end
        end
        if not SKIP_SPRITES[sprite] then
            local handle = GetFirstBlipInfoId(sprite)
            if handle ~= 0 and DoesBlipExist(handle) then list[#list + 1] = sprite end
        end
    end
    sprites = list
    return true
end

local function hashText(sig, text)
    if type(text) ~= 'string' then return sig end
    for i = 1, #text do
        sig = (sig * 31 + text:byte(i)) % 2147483647
    end
    return sig
end

local function hashEntry(sig, entry)
    sig = (sig * 31 + (entry.sprite or 0) * 7 + (entry.origSprite or 0) * 5
        + (entry.spriteOverridden and 1 or 0)
        + math.floor(entry.x or 0) * 3 + math.floor(entry.y or 0)
        + math.floor((entry.scale or 1.0) * 100)) % 2147483647
    sig = hashText(sig, entry.name)
    sig = hashText(sig, entry.color)
    sig = hashText(sig, entry.category)
    sig = hashText(sig, entry.imageUrl)
    return sig
end

local function gather(sliced)
    local now = GetGameTimer()
    local count = GetNumberOfActiveBlips and GetNumberOfActiveBlips()
    local interval = sliced and count and count == activeCount and DISCOVERY_MS or SCAN_MS
    if now - scannedAt >= interval or count ~= activeCount or scannedAt < 0 then
        if not scanSprites(sliced) then return end
        scannedAt = now
        activeCount = count
    end
    local blips, signature, watching, fresh = {}, 0, {}, {}
    local cache = known
    local handles = {}
    for index, sprite in ipairs(sprites) do
        if sliced and index % 2 == 0 then
            Wait(0)
            if sliced ~= refreshToken then return end
        end
        local seen = {}
        local size = 0
        local handle = GetFirstBlipInfoId(sprite)
        while handle ~= 0 and DoesBlipExist(handle) and size < BLIPS_PER_SPRITE do
            size = size + 1
            handles[size] = handle
            handle = GetNextBlipInfoId(sprite)
        end
        for i = 1, size do
            local blip = handles[i]
            if sliced and i % 4 == 0 then
                Wait(0)
                if sliced ~= refreshToken then return end
            end
            if (not sliced or i < 4 or (DoesBlipExist(blip) and GetBlipSprite(blip) == sprite))
                and not (PauseBlips and PauseBlips.isManagedHandle(blip))
                and not HIDDEN_DISPLAYS[GetBlipInfoIdDisplay(blip)] and GetBlipAlpha(blip) > 0 then
                local coords = GetBlipInfoIdCoord(blip)
                watching[#watching + 1] = blip
                watching[#watching + 1] = coords
                local x, y = coords.x, coords.y
                if inWorld(x, y) then
                    local spot = math.floor(x) * 16384 + math.floor(y)
                    if not seen[spot] then
                        seen[spot] = true
                        local colour = hudColour(blip)
                        local record = cache[blip]
                        if not record or record.sprite ~= sprite or record.x ~= x or record.y ~= y or record.colour ~= colour then
                            local entry = {
                                id = ('%d:%d'):format(sprite, blip),
                                x = math.floor(x * 10 + 0.5) / 10,
                                y = math.floor(y * 10 + 0.5) / 10,
                                sprite = sprite,
                                color = colour,
                                name = spriteName(sprite),
                                area = areaOf(x, y, coords.z),
                            }
                            if PauseBlips then
                                entry = PauseBlips.applyOverride(entry)
                            end
                            record = { sprite = sprite, x = x, y = y, colour = colour, entry = entry or false, hash = entry and hashEntry(0, entry) or 0 }
                        end
                        fresh[blip] = record
                        if record.entry then
                            blips[#blips + 1] = record.entry
                            signature = (signature * 31 + record.hash) % 2147483647
                        end
                    end
                end
            end
        end
    end
    for key, place in pairs(external) do
        if inWorld(place.x, place.y) and GetResourceState(place.owner) == 'started' then
            local entry = {
                id = 'place:' .. key,
                x = place.x,
                y = place.y,
                sprite = place.sprite,
                color = place.color,
                name = place.label,
                area = areaOf(place.x, place.y, 0.0),
                category = place.category,
            }
            blips[#blips + 1] = entry
            signature = hashEntry(signature, entry)
        end
    end
    if PauseBlips then
        if sliced then
            Wait(0)
            if refreshToken ~= sliced then return end
        end
        local customList = PauseBlips.customEntries(areaOf)
        for i = 1, #customList do
            local entry = customList[i]
            if inWorld(entry.x, entry.y) then
                blips[#blips + 1] = entry
                signature = hashEntry(signature, entry)
            end
        end
    end
    if not sliced or refreshToken == sliced then
        observed = watching
        if known == cache then known = fresh end
        checkedAt = now
    end
    return blips, signature
end

local function locationsChanged(token)
    if not activeCount or scannedAt < 0 or GetGameTimer() - checkedAt >= STYLE_REFRESH_MS
        or GetNumberOfActiveBlips() ~= activeCount then return true end
    local snapshot = observed
    for i = 1, #snapshot, 2 do
        if i % 24 == 23 then
            Wait(0)
            if token ~= refreshToken then return false end
        end
        local handle = snapshot[i]
        if not DoesBlipExist(handle) or #(GetBlipInfoIdCoord(handle) - snapshot[i + 1]) >= 0.5 then return true end
    end
    return false
end

local function waypoint()
    if not IsWaypointActive() then return false end
    local blip = GetFirstBlipInfoId(WAYPOINT_SPRITE)
    if not DoesBlipExist(blip) then return false end
    local coords = GetBlipInfoIdCoord(blip)
    return { x = coords.x, y = coords.y }
end

local function gpsRoute(slot, step, farStep, limit)
    local startAtPlayer = true
    local hasFirst = GetPosAlongGpsTypeRoute(true, 0.0, slot)
    if not hasFirst then
        startAtPlayer = false
        hasFirst = GetPosAlongGpsTypeRoute(false, 0.0, slot)
        if not hasFirst then return false end
    end
    local points, travelled, last = {}, 0.0, nil
    while #points < limit * 3 do
        local found, spot = GetPosAlongGpsTypeRoute(startAtPlayer, travelled, slot)
        if not found or not spot then break end
        if last and #(spot - last) < ROUTE_END_GAP then break end
        points[#points + 1] = math.floor(spot.x * 10 + 0.5) / 10
        points[#points + 1] = math.floor(spot.y * 10 + 0.5) / 10
        points[#points + 1] = math.floor(spot.z + 0.5)
        last = spot
        travelled = travelled + (travelled < ROUTE_NEAR_METRES and step or farStep)
    end
    if #points == 3 then
        local ok, tail = GetPosAlongGpsTypeRoute(startAtPlayer, 99999.0, slot)
        if ok and tail and last and #(tail - last) >= ROUTE_END_GAP then
            points[#points + 1] = math.floor(tail.x * 10 + 0.5) / 10
            points[#points + 1] = math.floor(tail.y * 10 + 0.5) / 10
            points[#points + 1] = math.floor(tail.z + 0.5)
        end
    end
    return #points >= 6 and points or false
end

local function probeScriptSlot(slot)
    local startAtPlayer = true
    local found, head = GetPosAlongGpsTypeRoute(true, 0.0, slot)
    if not found or not head then
        startAtPlayer = false
        found, head = GetPosAlongGpsTypeRoute(false, 0.0, slot)
        if not found or not head then return false, nil end
    end
    local hasTail, tail = GetPosAlongGpsTypeRoute(startAtPlayer, 99999.0, slot)
    if not hasTail or not tail then tail = head end
    return true, tail
end

local function resolveRoute(target, coords)
    local gpsLen = GetGpsBlipRouteLength() or 0
    if target then
        local key = ('0:%d:%d'):format(math.floor(target.x), math.floor(target.y))
        local targetChanged = key ~= routeKey or routeSlot ~= GPS_SLOT_WAYPOINT
        if targetChanged then scannedAt = -SCAN_MS end
        local lenChanged = routeLen == nil or math.abs(gpsLen - routeLen) >= ROUTE_LEN_GAP
        if not targetChanged and not lenChanged and routeFrom and #(coords - routeFrom) < ROUTE_MOVE_GAP and routeFound then
            return nil, false, 'waypoint'
        end
        local points = gpsRoute(GPS_SLOT_WAYPOINT, ROUTE_STEP, ROUTE_FAR_STEP, ROUTE_MAX_POINTS)
        if points and prevWaypoint and targetChanged then
            local tailX, tailY = points[#points - 2], points[#points - 1]
            local toOld = math.sqrt((tailX - prevWaypoint.x) ^ 2 + (tailY - prevWaypoint.y) ^ 2)
            local toNew = math.sqrt((tailX - target.x) ^ 2 + (tailY - target.y) ^ 2)
            if toOld < 40.0 and toNew > 80.0 then
                routeKey = key
                routeSlot = GPS_SLOT_WAYPOINT
                routeFrom = coords
                routeLen = gpsLen
                routeFound = false
                return nil, false, 'waypoint'
            end
        end
        routeKey = key
        routeSlot = GPS_SLOT_WAYPOINT
        routeFrom = coords
        routeLen = gpsLen
        routeFound = points ~= false
        prevWaypoint = target
        return points, false, 'waypoint'
    end

    for _, slot in ipairs({ GPS_SLOT_BLIP, GPS_SLOT_DISCRETE }) do
        local active, tail = probeScriptSlot(slot)
        if active and tail then
            local kind = slot == GPS_SLOT_BLIP and 'blip' or 'discrete'
            local scriptTarget = {
                x = math.floor(tail.x * 10 + 0.5) / 10,
                y = math.floor(tail.y * 10 + 0.5) / 10,
            }
            local key = ('%d:%d:%d'):format(slot, math.floor(tail.x), math.floor(tail.y))
            local targetChanged = key ~= routeKey or routeSlot ~= slot
            if targetChanged then scannedAt = -SCAN_MS end
            local lenChanged = slot == GPS_SLOT_BLIP and (routeLen == nil or math.abs(gpsLen - routeLen) >= ROUTE_LEN_GAP)
            if not targetChanged and not lenChanged and routeFrom and #(coords - routeFrom) < ROUTE_MOVE_GAP and routeFound then
                return nil, scriptTarget, kind
            end
            local points = gpsRoute(slot, ROUTE_STEP, ROUTE_FAR_STEP, ROUTE_MAX_POINTS)
            routeKey = key
            routeSlot = slot
            routeFrom = coords
            routeLen = gpsLen
            routeFound = points ~= false
            prevWaypoint = nil
            return points, scriptTarget, kind
        end
    end

    if routeSlot ~= nil then
        routeKey = nil
        routeSlot = nil
        routeFrom = nil
        routeLen = nil
        routeFound = false
        prevWaypoint = nil
        return false, false, false
    end
    return nil, false, false
end

local function refreshBlips()
    if refreshToken then return end
    local token = {}
    refreshToken = token
    CreateThread(function()
        Wait(0)
        if refreshToken ~= token then return end
        if not locationsChanged(token) then
            if refreshToken == token then refreshToken = nil end
            return
        end
        local blips, signature = gather(token)
        if refreshToken ~= token then return end
        if lastSignature ~= nil and signature ~= lastSignature then
            Wait(0)
            if refreshToken ~= token then return end
        end
        refreshToken = nil
        if lastSignature ~= nil and signature ~= lastSignature then
            lastSignature = signature
            SendNUIMessage({ action = 'map:feed', data = { blips = blips } })
        end
    end)
end

function PauseMap.feed(force)
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local target = waypoint()
    local routePoints, routeTarget, routeKind = resolveRoute(target, coords)
    local data = {
        pose = { x = coords.x, y = coords.y, z = coords.z, h = GetEntityHeading(ped) },
        waypoint = target,
        route = routePoints,
        routeTarget = routeTarget,
        routeKind = routeKind,
        clock = { h = GetClockHours(), m = GetClockMinutes() },
        metric = ShouldUseMetricMeasurements() == true,
    }
    if force or lastSignature == nil then
        refreshToken = nil
        local blips, signature = gather()
        lastSignature = signature
        data.blips = blips
    else
        refreshBlips()
    end
    return data
end

function PauseMap.forget()
    known = {}
    lastSignature = nil
    routeKey = nil
    routeSlot = nil
    routeFrom = nil
    routeLen = nil
    routeFound = false
    prevWaypoint = nil
end

function PauseMap.debugRoute(step, slot)
    local out = { active = tostring(IsWaypointActive()), length = GetGpsBlipRouteLength(), found = tostring(GetGpsBlipRouteFound()),
        radarHidden = tostring(IsRadarHidden()), vehicle = GetVehiclePedIsIn(PlayerPedId(), false), slots = {} }
    for _, kind in ipairs({ 0, 1, 2 }) do
        local found, spot = GetPosAlongGpsTypeRoute(true, 50.0, kind)
        out.slots[#out.slots + 1] = { slot = kind, found = tostring(found), x = spot and spot.x, y = spot and spot.y }
    end
    local points = gpsRoute(slot or GPS_SLOT_WAYPOINT, step or ROUTE_STEP, step or ROUTE_FAR_STEP, 4000)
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
local padHeld = nil
local padNextAt = 0

local function current(data)
    return session ~= nil and type(data) == 'table' and data.generation == session.generation and data.key == session.key
end

local function pad()
    local now = GetGameTimer()
    local fired = false
    for _, binding in ipairs(PAD_INPUTS) do
        local code, name = binding[1], binding[2]
        if IsDisabledControlJustPressed(2, code) then
            SendNUIMessage({ action = 'pause:input', data = { input = name } })
            if PAD_REPEATABLE[code] then
                padHeld = binding
                padNextAt = now + PAD_REPEAT_DELAY_MS
            else
                padHeld = nil
            end
            fired = true
            break
        end
    end
    if not fired and padHeld then
        local code, name = padHeld[1], padHeld[2]
        if IsDisabledControlPressed(2, code) then
            if now >= padNextAt then
                SendNUIMessage({ action = 'pause:input', data = { input = name } })
                padNextAt = now + PAD_REPEAT_RATE_MS
            end
        else
            padHeld = nil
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
    refreshToken = nil
    lastSignature = nil
    padHeld = nil
    SendNUIMessage({ action = 'map:close' })
    if token.onExit then token.onExit(reason) end
end

function PauseMap.isOpen()
    return session ~= nil
end

function PauseMap.close(reason)
    finish(reason or 'closed')
end

function PauseMap.open(onExit, generation, key, opts)
    if session then return false end
    session = { onExit = onExit, generation = generation, key = key, opened = GetGameTimer() }
    local token = session
    local data = PauseMap.feed(true)
    PausePostals.sync()
    SendNUIMessage({ action = 'map:open', data = {
        generation = generation,
        key = key,
        categories = categories(),
        metric = data.metric,
        zones = zones(),
        prefs = PauseMinimap and PauseMinimap.mapPrefs() or nil,
        isAdmin = PauseBlips and PauseBlips.isAdmin() or false,
        openCreator = type(opts) == 'table' and opts.openCreator == true or false,
        feed = data,
    } })
    SetNuiFocus(true, true)
    PauseMinimap.layer(true)
    CreateThread(function()
        local player = PlayerId()
        local hideHud, disableControls = HideHudAndRadarThisFrame, DisableAllControlActions
        local disableFrontend, disableFiring = DisableFrontendThisFrame, DisablePlayerFiring
        local paused, keyboard, timer = IsPauseMenuActive, IsUsingKeyboard, GetGameTimer
        local nextFeed = GetGameTimer() + FEED_MS
        local nextGuard = 0
        local lastPose = data.pose
        local lastWp = data.waypoint
        local lastRouteKind = data.routeKind
        local lastRouteTarget = data.routeTarget
        local lastClock = data.clock
        local lastMetric = data.metric
        while session == token do
            hideHud()
            disableControls(0)
            disableControls(2)
            disableFrontend()
            disableFiring(player, true)
            if not keyboard(2) then pad() else padHeld = nil end
            local now = timer()
            if now >= nextGuard then
                nextGuard = now + PAUSE_GUARD_MS
                if paused() then SetFrontendActive(false) end
            end
            if now >= nextFeed or lastSignature == nil then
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
                local routeTargetChanged = next.routeKind ~= lastRouteKind
                    or (next.routeTarget == false) ~= (lastRouteTarget == false)
                    or (type(next.routeTarget) == 'table' and type(lastRouteTarget) == 'table'
                        and (math.abs(next.routeTarget.x - lastRouteTarget.x) > 1.0 or math.abs(next.routeTarget.y - lastRouteTarget.y) > 1.0))
                local clockChanged = not lastClock or next.clock.h ~= lastClock.h or next.clock.m ~= lastClock.m
                local metricChanged = next.metric ~= lastMetric
                if next.blips ~= nil or next.route ~= nil or poseMoved or wpChanged or routeTargetChanged or clockChanged or metricChanged then
                    lastPose = next.pose
                    lastWp = next.waypoint
                    lastRouteKind = next.routeKind
                    lastRouteTarget = next.routeTarget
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

RegisterNUICallback('mapNative', function(data, cb)
    cb({ ok = true })
    if current(data) then finish('native') end
end)

local function validId(value)
    return type(value) == 'string' and #value <= 64 and value:match('^[%w_%-]+$') ~= nil
end

local function validColour(value)
    return type(value) == 'string' and value:match('^#%x%x%x%x%x%x$') ~= nil
end

exports('getRouteDistance', function(x, y)
    if not addonsActive or type(x) ~= 'number' or type(y) ~= 'number' then return false end
    local now = GetGameTimer()
    if distance.x ~= x or distance.y ~= y then
        distance.x, distance.y, distance.metres = x, y, nil
        distance.id = distance.id + 1
        distance.askedAt = now - DISTANCE_ASK_MS
    end
    if now - distance.askedAt >= DISTANCE_ASK_MS then
        distance.askedAt = now
        local coords = GetEntityCoords(PlayerPedId())
        SendNUIMessage({ action = 'map:distance', data = {
            id = distance.id, from = { x = coords.x, y = coords.y, z = coords.z }, to = { x = x, y = y },
        } })
    end
    if distance.metres ~= nil and now - distance.answeredAt < DISTANCE_KEEP_MS then return distance.metres end
    return nil
end)

RegisterNUICallback('mapDistance', function(data, cb)
    cb({ ok = true })
    if data.id ~= distance.id then return end
    distance.metres = tonumber(data.metres) or false
    distance.answeredAt = GetGameTimer()
end)

exports('addPlace', function(definition)
    if type(definition) ~= 'table' or not validId(definition.id) or type(definition.label) ~= 'string'
        or #definition.label == 0 or #definition.label > 64
        or type(definition.x) ~= 'number' or type(definition.y) ~= 'number' or not inArea(PLACE_REACH, definition.x, definition.y) then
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
        if place.owner == resource then
            external[key] = nil
            lastSignature = nil
        end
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
