PauseMinimap = {}

local KVP = 'cortex-pause:minimap3d'
local MASK_RADIUS = { square = 0.0, cortex = 0.03, leonida = 0.075 }
local LAYOUT_MS = 1000
local SETTLED_LAYOUT_MS = 2000
local IDLE_POSE_MS = 30
local IDLE_CHECK_MS = 120
local IDLE_LAYOUT_MS = 2500
local FEED_MS = 1000
local IDLE_MS = 400
local WAKE_MS = 50
local OPEN_LAYER = 2000
local SEND_FPS_MIN = 20
local SEND_FPS_MAX = 240
local RADAR_LAYER = -10

local alive = true
local ready = false
local hudStarted = GetResourceState('cortex-hud') == 'started'
local preference = GetResourceKvpString(KVP)
local rectKey = nil
local zoom = nil
local layerOpen = nil
local layerToken = 0
local nextLayout = 0
local wakeUntil = 0
local hudQuiet = false

local function settings()
    return type(Config.Minimap) == 'table' and Config.Minimap or {}
end

local function mapConfig()
    return type(Config.Map) == 'table' and Config.Map or {}
end

local origWpR, origWpG, origWpB, origWpA = 164, 76, 242, 255
do
    local ok, r, g, b, a = pcall(GetHudColour, 142)
    if ok and r and g and b then
        origWpR, origWpG, origWpB, origWpA = r, g, b, a or 255
    end
end

local function parseHex(hex)
    if type(hex) ~= 'string' then return nil end
    local r, g, b = hex:match('^#(%x%x)(%x%x)(%x%x)$')
    if not r then return nil end
    return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
end

local function applyWaypointHudColor(value)
    if type(ReplaceHudColourWithRgba) ~= 'function' then return end
    local r, g, b = parseHex(value)
    if r and g and b then
        pcall(ReplaceHudColourWithRgba, 142, r, g, b, 255)
    else
        pcall(ReplaceHudColourWithRgba, 142, origWpR, origWpG, origWpB, origWpA)
    end
end

function PauseMinimap.enabled()
    if settings().enabled == false then return false end
    if preference == '0' then return false end
    if preference == '1' then return true end
    return settings().default ~= false
end

function PauseMinimap.available()
    return settings().enabled ~= false
end

function PauseMinimap.setEnabled(on)
    preference = on and '1' or '0'
    SetResourceKvp(KVP, preference)
    rectKey = nil
    return PauseMinimap.enabled()
end

local ZOOM_OFFSETS = { close = 0.45, standard = 0.0, far = -0.55 }
local MAP_STYLES = { auto = true, light = true, dark = true, silver = true, atlas = true, colour = true }
local ZOOM_SPEEDS = { slow = true, normal = true, fast = true }
local MAP_PREF_KEYS = { mapStyle = true, waypointColor = true, mapBuildings = true, mapZoomSpeed = true }

local PREFS = {
    mapStyle = { default = 'auto', choices = MAP_STYLES, mapKey = 'style' },
    waypointColor = { default = 'accent', color = true, mapKey = 'waypointColor' },
    mapBuildings = { default = true, mapKey = 'buildings' },
    mapZoomSpeed = { default = 'normal', choices = ZOOM_SPEEDS, mapKey = 'zoomSpeed' },
    minimapZoom = { default = 'standard', choices = ZOOM_OFFSETS },
    minimapSpeedZoom = { default = true },
    minimapNorthUp = { default = false },
}
local PREF_ORDER = {
    'mapStyle', 'waypointColor', 'mapBuildings', 'mapZoomSpeed',
    'minimapZoom', 'minimapSpeedZoom', 'minimapNorthUp',
}
local prefs = {}

local function validColor(value)
    if type(value) ~= 'string' then return nil end
    local clean = value:gsub('^%s+', ''):gsub('%s+$', ''):lower()
    if clean == 'accent' then return 'accent' end
    if clean:match('^#%x%x%x%x%x%x$') then return clean end
    return nil
end

local function prefDefault(key)
    local spec = PREFS[key]
    local source = spec.mapKey and mapConfig() or settings()
    local configured = source[spec.mapKey or key]
    if spec.color then
        return validColor(configured) or spec.default
    end
    if spec.choices then
        return type(configured) == 'string' and spec.choices[configured] and configured or spec.default
    end
    if type(configured) == 'boolean' then return configured end
    return spec.default
end

for _, key in ipairs(PREF_ORDER) do
    local stored = GetResourceKvpString('cortex-pause:' .. key)
    if PREFS[key].color then
        prefs[key] = validColor(stored) or prefDefault(key)
    elseif PREFS[key].choices then
        prefs[key] = stored and PREFS[key].choices[stored] and stored or prefDefault(key)
    elseif stored == '1' or stored == '0' then
        prefs[key] = stored == '1'
    else
        prefs[key] = prefDefault(key)
    end
end

applyWaypointHudColor(prefs.waypointColor)

function PauseMinimap.mapPrefs()
    return {
        mapStyle = prefs.mapStyle,
        waypointColor = prefs.waypointColor,
        mapBuildings = prefs.mapBuildings == true,
        mapZoomSpeed = prefs.mapZoomSpeed,
    }
end

function PauseMinimap.pushMapPrefs()
    applyWaypointHudColor(prefs.waypointColor)
    SendNUIMessage({ action = 'map:prefs', data = PauseMinimap.mapPrefs() })
end

function PauseMinimap.prefs()
    local values, defaults = {}, {}
    for _, key in ipairs(PREF_ORDER) do
        values[key], defaults[key] = prefs[key], prefDefault(key)
    end
    return values, defaults
end

function PauseMinimap.setPref(key, value)
    local spec = PREFS[key]
    if not spec then return false end
    if spec.color then
        local clean = validColor(value)
        if not clean then return false end
        SetResourceKvp('cortex-pause:' .. key, clean)
        prefs[key] = clean
    elseif spec.choices then
        if type(value) ~= 'string' or not spec.choices[value] then return false end
        SetResourceKvp('cortex-pause:' .. key, value)
        prefs[key] = value
    else
        if type(value) ~= 'boolean' then return false end
        SetResourceKvp('cortex-pause:' .. key, value and '1' or '0')
        prefs[key] = value
    end
    if MAP_PREF_KEYS[key] then PauseMinimap.pushMapPrefs() end
    return true
end

RegisterNUICallback('mapPref', function(data, cb)
    if type(data) ~= 'table' or not MAP_PREF_KEYS[data.key] then
        cb({ ok = false })
        return
    end
    local ok = PauseMinimap.setPref(data.key, data.value)
    cb({ ok = ok, prefs = PauseMinimap.mapPrefs() })
end)

function PauseMinimap.layer(open, delayMs)
    layerToken = layerToken + 1
    if open then
        layerOpen = true
        if SetNuiZindex then pcall(SetNuiZindex, OPEN_LAYER) end
        return
    end
    local token = layerToken
    local waitMs = tonumber(delayMs) or 0
    if waitMs > 0 then
        SetTimeout(waitMs, function()
            if token == layerToken then
                layerOpen = false
                nextLayout = 0
                wakeUntil = GetGameTimer() + 1000
                if SetNuiZindex then pcall(SetNuiZindex, RADAR_LAYER) end
            end
        end)
        return
    end
    layerOpen = false
    nextLayout = 0
    wakeUntil = GetGameTimer() + 1000
    if SetNuiZindex then pcall(SetNuiZindex, RADAR_LAYER) end
end

local menuOpen = false
AddEventHandler('cortex-pause:changed', function(mode)
    menuOpen = mode ~= 'closed'
end)

local function holdLayer()
    if layerOpen ~= true and not menuOpen and not PauseMap.isOpen() then
        layerOpen = false
        if SetNuiZindex then pcall(SetNuiZindex, RADAR_LAYER) end
    end
end

function PauseMinimap.ready()
    PauseMinimap.layer(LocalPlayer.state.cortexPauseOpen == true or PauseMap.isOpen())
    ready = true
    rectKey = nil
    PauseMap.forget()
    PauseMinimap.pushMapPrefs()
end

local function stockLayout()
    local width, height = GetActiveScreenResolution()
    local aspect = GetAspectRatio(false)
    local inset = 0.05 * math.abs(GetSafeZoneSize() - 1.0) * 10
    local mapWidth = 1.0 / (4 * math.max(0.1, aspect))
    local mapHeight = 1.0 / 5.674
    return {
        left = inset, top = 1.0 - inset - mapHeight, width = mapWidth, height = mapHeight, radius = 0.0,
        shown = not IsRadarHidden(), aspect = width / math.max(1, height),
    }
end

local function layout()
    if not hudStarted then return stockLayout() end
    local ok, radar = pcall(function() return exports['cortex-hud']:getRadarLayout() end)
    if not ok or type(radar) ~= 'table' or type(radar.rect) ~= 'table' or type(radar.screen) ~= 'table' then return nil end
    local rect, screen = radar.rect, radar.screen
    local width, height = math.max(1, screen.width or 1920), math.max(1, screen.height or 1080)
    local trim = type(radar.calibration) == 'table' and radar.calibration or {}
    local unit = height / 1080
    local function edge(name)
        return math.max(-64, math.min(64, tonumber(trim[name]) or 0)) * unit
    end
    local left, top = rect.left - edge('left'), rect.top - edge('top')
    local wide, tall = rect.width + edge('left') + edge('right'), rect.height + edge('top') + edge('bottom')
    return {
        left = left / width, top = top / height, width = wide / width, height = tall / height,
        radius = (MASK_RADIUS[radar.mask] or 0.0) * tall / height, shown = radar.shown == true,
    }
end

local function sendRect(current)
    local key = current and ('%.4f|%.4f|%.4f|%.4f|%.4f'):format(current.left, current.top, current.width, current.height, current.radius) or 'off'
    if key == rectKey then return false end
    rectKey = key
    if not current then
        SendNUIMessage({ action = 'map:miniRect', data = { on = false } })
        return true
    end
    SendNUIMessage({ action = 'map:miniRect', data = {
        on = true, left = current.left, top = current.top, width = current.width, height = current.height, radius = current.radius,
    } })
    return true
end

local function radarHidden()
    local hidden = IsRadarHidden()
    return hidden == true or hidden == 1
end

local function visible(current, focused)
    if not current.shown or radarHidden() or layerOpen == true or IsPauseMenuActive() or focused or IsBigmapActive() or IsScreenFadedOut() then return false end
    if menuOpen or PauseMap.isOpen() then return false end
    return true
end

local function targetZoom(ped)
    local options = settings()
    local foot = tonumber(options.zoomOnFoot) or 17.2
    local vehicle = GetVehiclePedIsIn(ped, false)
    local offset = ZOOM_OFFSETS[prefs.minimapZoom] or 0.0
    if vehicle == 0 then return foot + offset, ped, false end
    local slow = tonumber(options.zoomDriving) or 17.0
    local fast = tonumber(options.zoomFast) or 16.3
    local speed = prefs.minimapSpeedZoom and math.min(1.0, GetEntitySpeed(vehicle) / 42.0) or 0.0
    return slow + (fast - slow) * speed + offset, vehicle, true
end

local function quietHud(on, force)
    if hudQuiet == on and not force then return end
    hudQuiet = on
    if not hudStarted then return end
    pcall(function() exports['cortex-hud']:setRadarQuiet(on) end)
end

local hudNorth = false

local function northHud(on, force)
    if hudNorth == on and not force then return end
    hudNorth = on
    if not hudStarted then return end
    pcall(function() exports['cortex-hud']:setRadarNorthUp(on) end)
end

local function angleDiff(a, b)
    return math.abs(((a - b + 540.0) % 360.0) - 180.0)
end

local miniData = { v = true, t = 0, x = 0.0, y = 0.0, pz = 0.0, vx = 0.0, vy = 0.0, h = 0.0, b = 0.0, z = 17.2, d = false }
local miniMsg = { action = 'map:mini', data = miniData }
local miniHideMsg = { action = 'map:mini', data = { v = false } }

local function feedChanged(data, previous)
    if not previous or data.blips or data.route ~= nil or data.waypoint or previous.waypoint
        or data.routeKind or previous.routeKind or data.routeTarget or previous.routeTarget then return true end
    local a, b = data.pose, previous.pose
    return data.metric ~= previous.metric or data.clock.h ~= previous.clock.h or data.clock.m ~= previous.clock.m
        or math.abs(a.x - b.x) > 0.5 or math.abs(a.y - b.y) > 0.5 or math.abs(a.z - b.z) > 0.5
        or angleDiff(a.h, b.h) > 1.0
end

CreateThread(function()
    local lastFeed = nil
    local current = nil
    local nextFeed = 0
    local wasVisible = false
    local wasFocused = false
    local lastInVeh = false
    local sentAt = 0
    local checkAt, poseAt = 0, 0
    local lastPed = nil
    local getTimer, camera, position, headingOf = GetGameTimer, GetGameplayCamRot, GetEntityCoords, GetEntityHeading
    local lx, ly, lpz, lvx, lvy, lh, lb, lz, ld = nil, nil, nil, nil, nil, nil, nil, nil, nil
    local function settled(now)
        if not wasVisible or not lx or not lastPed or layerOpen or menuOpen or radarHidden()
            or now >= checkAt or now >= nextLayout or now >= nextFeed then return false end
        if not prefs.minimapNorthUp and angleDiff(camera(2).z, lb) > 0.02 then return false end
        if now < poseAt then return true end
        poseAt = now + IDLE_POSE_MS
        local pos = position(lastPed)
        return math.abs(pos.x - lx) <= 0.01 and math.abs(pos.y - ly) <= 0.01 and math.abs(pos.z - lpz) <= 0.05
            and angleDiff(headingOf(lastPed), lh) <= 0.05 and not IsNuiFocused()
    end

    while alive do
        local now = getTimer()
        if settled(now) then
            Wait(0)
            goto continue
        end
        local focused = IsNuiFocused()
        if wasFocused and not focused then
            holdLayer()
            nextLayout = 0
            wakeUntil = now + 1000
        end
        wasFocused = focused
        if not ready then
            Wait(500)
        elseif not PauseMinimap.enabled() then
            if rectKey ~= 'off' then sendRect(nil) end
            wasVisible = false
            lx = nil
            quietHud(false)
            northHud(false)
            Wait(1000)
        else
            if not wasVisible then
                local inVeh = IsPedInAnyVehicle(PlayerPedId(), false)
                if inVeh ~= lastInVeh then
                    lastInVeh = inVeh
                    nextLayout = 0
                end
            end
            if now >= nextLayout then
                current = layout()
                local resized = sendRect(current)
                if resized then lx = nil end
                quietHud(current ~= nil)
                northHud(current ~= nil and prefs.minimapNorthUp == true)
                holdLayer()
                if current ~= nil and current.shown then
                    wakeUntil = 0
                    nextLayout = now + (wasVisible and not resized and hudStarted and SETTLED_LAYOUT_MS or LAYOUT_MS)
                else
                    nextLayout = now + (now < wakeUntil and WAKE_MS or IDLE_LAYOUT_MS)
                end
            end
            local show = current ~= nil and visible(current, focused)
            if show then
                local ped = PlayerPedId()
                local target, mover, driving = targetZoom(ped)
                zoom = target
                if not wasVisible or now >= nextFeed then
                    nextFeed = now + FEED_MS + (wasVisible and 0 or 100)
                    if not wasVisible then
                        holdLayer()
                        PauseMap.forget()
                    end
                    local feed = PauseMap.feed(false)
                    if not wasVisible or feedChanged(feed, lastFeed) then
                        SendNUIMessage({ action = 'map:feed', data = feed })
                        lastFeed = feed
                    end
                end
                local rate = math.max(SEND_FPS_MIN, math.min(SEND_FPS_MAX, tonumber(settings().fps) or SEND_FPS_MAX))
                local minGap = rate >= SEND_FPS_MAX and 0 or math.floor(1000 / rate)
                if not wasVisible or minGap == 0 or now - sentAt >= minGap then
                    local coords = GetEntityCoords(mover)
                    local velocity = GetEntityVelocity(mover)
                    if lastInVeh ~= driving then
                        lastInVeh = driving
                        nextLayout = 0
                    end
                    lastPed = ped
                    poseAt = now + IDLE_POSE_MS
                    checkAt = not driving and math.abs(velocity.x) < 0.05 and math.abs(velocity.y) < 0.05 and now + IDLE_CHECK_MS or 0
                    local heading = GetEntityHeading(ped)
                    local bearing = prefs.minimapNorthUp and 0.0 or GetGameplayCamRot(2).z
                    local driveFlag = driving and not prefs.minimapNorthUp
                    local changed = not wasVisible or lx == nil
                        or math.abs(coords.x - lx) > 0.01
                        or math.abs(coords.y - ly) > 0.01
                        or math.abs(coords.z - lpz) > 0.05
                        or math.abs(velocity.x - lvx) > 0.05
                        or math.abs(velocity.y - lvy) > 0.05
                        or angleDiff(bearing, lb) > 0.02
                        or angleDiff(heading, lh) > 0.05
                        or math.abs(zoom - lz) > 0.001
                        or driveFlag ~= ld
                    if changed then
                        sentAt = now
                        lx, ly, lpz = coords.x, coords.y, coords.z
                        lvx, lvy = velocity.x, velocity.y
                        lh, lb, lz, ld = heading, bearing, zoom, driveFlag
                        miniData.t = now
                        miniData.x = coords.x
                        miniData.y = coords.y
                        miniData.pz = coords.z
                        miniData.vx = velocity.x
                        miniData.vy = velocity.y
                        miniData.h = heading
                        miniData.b = bearing
                        miniData.z = zoom
                        miniData.d = driveFlag
                        SendNUIMessage(miniMsg)
                    end
                end
                wasVisible = true
                Wait(0)
            else
                if wasVisible then SendNUIMessage(miniHideMsg) end
                wasVisible = false
                lx = nil
                local waking = not focused and not menuOpen and not PauseMap.isOpen() and (layerOpen == true or now < wakeUntil)
                Wait(waking and WAKE_MS or IDLE_MS)
            end
        end
        ::continue::
    end
end)

local promptOn = false
local promptLift = 0.0

local function hudPrompt(on, lift, force)
    lift = on and math.max(0.0, math.min(0.25, tonumber(lift) or 0.0)) or 0.0
    if promptOn == on and promptLift == lift and not force then return end
    promptOn, promptLift = on, lift
    if not hudStarted then return end
    pcall(function() exports['cortex-hud']:setRadarPrompt(on, lift) end)
end

RegisterNUICallback('mapTurn', function(data, cb)
    local on = type(data) == 'table' and data.on == true
    hudPrompt(on, on and data.lift or 0.0)
    cb({ ok = true })
end)

RegisterNUICallback('mapStreet', function(data, cb)
    local x, y = type(data) == 'table' and tonumber(data.x), type(data) == 'table' and tonumber(data.y)
    if not x or not y then cb({ ok = false }); return end
    local street = GetStreetNameAtCoord(x + 0.0, y + 0.0, (tonumber(data.z) or 0) + 0.0)
    cb({ ok = true, name = street ~= 0 and GetStreetNameFromHashKey(street) or '' })
end)

AddEventHandler('onClientResourceStart', function(resource)
    if resource ~= 'cortex-hud' then return end
    hudStarted = true
    SetTimeout(2000, function()
        if promptOn then hudPrompt(promptOn, promptLift, true) end
        if hudQuiet then quietHud(hudQuiet, true) end
        if hudNorth then northHud(hudNorth, true) end
        holdLayer()
    end)
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource == 'cortex-hud' then hudStarted = false end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    alive = false
    applyWaypointHudColor('accent')
    hudPrompt(false, 0.0)
    quietHud(false)
    northHud(false)
end)

function PauseMinimap.debugState()
    local current = layout()
    return { enabled = PauseMinimap.enabled(), ready = ready, layout = current, visible = current and visible(current, IsNuiFocused()) or false, zoom = zoom }
end
