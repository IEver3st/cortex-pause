PauseMinimap = {}

local KVP = 'cortex-pause:minimap3d'
local MASK_RADIUS = { square = 0.0, cortex = 0.03, leonida = 0.075 }
local LAYOUT_MS = 1000
local IDLE_LAYOUT_MS = 2500
local RESEND_MS = 5000
local FEED_MS = 1000
local IDLE_MS = 400
local OPEN_LAYER = 2000
local SEND_FPS_MIN = 20
local SEND_FPS_MAX = 120
local RADAR_LAYER = -10

local alive = true
local ready = false
local hudStarted = GetResourceState('cortex-hud') == 'started'
local preference = GetResourceKvpString(KVP)
local rectKey = nil
local rectSentAt = 0
local zoom = nil
local layerOpen = nil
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
    local configured = spec.mapKey and mapConfig()[spec.mapKey] or settings()[key]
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

function PauseMinimap.layer(open)
    layerOpen = open == true
    if SetNuiZindex then pcall(SetNuiZindex, open and OPEN_LAYER or RADAR_LAYER) end
end

local function holdLayer()
    if layerOpen == false then PauseMinimap.layer(false) end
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

local function sendRect(current, now)
    local key = current and ('%.4f|%.4f|%.4f|%.4f|%.4f'):format(current.left, current.top, current.width, current.height, current.radius) or 'off'
    if key == rectKey then return end
    rectKey = key
    rectSentAt = now
    if not current then
        SendNUIMessage({ action = 'map:miniRect', data = { on = false } })
        return
    end
    SendNUIMessage({ action = 'map:miniRect', data = {
        on = true, left = current.left, top = current.top, width = current.width, height = current.height, radius = current.radius,
    } })
end

local function visible(current)
    if not current.shown or IsPauseMenuActive() or IsNuiFocused() or IsBigmapActive() or IsScreenFadedOut() then return false end
    if LocalPlayer.state.cortexPauseOpen == true or PauseMap.isOpen() then return false end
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

CreateThread(function()
    local current = nil
    local nextLayout, nextFeed = 0, 0
    local wasVisible = false
    local lastInVeh = false
    local sentAt = 0
    while alive do
        local now = GetGameTimer()
        if not ready then
            Wait(500)
        elseif not PauseMinimap.enabled() then
            if rectKey ~= 'off' then sendRect(nil, now) end
            wasVisible = false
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
                sendRect(current, now)
                quietHud(current ~= nil)
                northHud(current ~= nil and prefs.minimapNorthUp == true)
                nextLayout = now + ((current ~= nil and current.shown) and LAYOUT_MS or IDLE_LAYOUT_MS)
            end
            local show = current ~= nil and visible(current)
            if show then
                local ped = PlayerPedId()
                local target, mover, driving = targetZoom(ped)
                zoom = target
                if not wasVisible or now >= nextFeed then
                    nextFeed = now + FEED_MS
                    if not wasVisible then
                        holdLayer()
                        PauseMap.forget()
                    end
                    SendNUIMessage({ action = 'map:feed', data = PauseMap.feed(false) })
                end
                local rate = math.max(SEND_FPS_MIN, math.min(SEND_FPS_MAX, tonumber(settings().fps) or 90))
                if not wasVisible or now - sentAt >= math.floor(1000 / rate) then
                    sentAt = now
                    local coords = GetEntityCoords(mover)
                    local velocity = GetEntityVelocity(mover)
                    SendNUIMessage({ action = 'map:mini', data = {
                        v = true, t = now, x = coords.x, y = coords.y, pz = coords.z, vx = velocity.x, vy = velocity.y, h = GetEntityHeading(ped),
                        b = prefs.minimapNorthUp and 0.0 or GetGameplayCamRot(2).z, z = zoom, d = driving and not prefs.minimapNorthUp,
                    } })
                end
                wasVisible = true
                Wait(0)
            else
                if wasVisible then SendNUIMessage({ action = 'map:mini', data = { v = false } }) end
                wasVisible = false
                Wait(IDLE_MS)
            end
        end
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
    return { enabled = PauseMinimap.enabled(), ready = ready, layout = current, visible = current and visible(current) or false, zoom = zoom }
end
