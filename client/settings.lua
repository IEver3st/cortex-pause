PauseSettings = {}

local SAMPLE_KEYS = {
    notifyPosition = true, notifyDuration = true, notifyLimit = true, notifySound = true, notifySoundPreset = true,
}
local SAMPLE_DELAY = 350
local OWN_TAB = 'cortex-pause'
local MISSING = -999
local SURVEYED = 'graphics'
local SHOWN = { 6, 7 }
local SURVEY = { 6, 7 }
local HELD = { [6] = { [60] = true, [67] = true }, [7] = true }
local DISPLAY = { [56] = true, [57] = true, [58] = true, [61] = true }
local RESTART = { [6] = { [68] = true, [69] = true, [74] = true, [75] = true, [86] = true } }
local SOURCES = {
    [72] = { item = 83, count = 4 }, [80] = { item = 83, count = 4 }, [75] = { item = 71 }, [86] = { item = 71 },
    [85] = { item = 70 }, [87] = { item = 79 },
    [76] = { labels = { 'GFX_SHARP', 'GFX_SOFT', 'GFX_SOFTER', 'GFX_SOFTEST', 'GFX_AMD', 'GFX_NVIDIA' } },
}
local SWITCH = { pane = 6, item = 62 }
local ORDER = {
    { 68, 69, 70, 76, 71, 72, 73, 74, 75, 86, 87, 88, 83, 84, 85 },
    { 79, 80, 62 },
    { 77, 78, 89 },
    { 90, 91, 92, 93, 94 },
    { 64, 96 },
    { 81, 56, 57, 58, 61, 60, 67, 66 },
}
local RANKED = {}
for _, items in ipairs(ORDER) do
    for _, item in ipairs(items) do RANKED[item] = true end
end
local NOTES = {
    [96] = 'game_limits_note',
    [79] = 'game_fxaa_note',
    [80] = 'game_msaa_note',
    [77] = 'game_density_note',
    [78] = 'game_variety_note',
    [89] = 'game_distance_note',
    [64] = 'game_budget_note',
    [68] = 'game_texture_note',
    [69] = 'game_shader_note',
    [70] = 'game_shadow_note',
    [71] = 'game_reflection_note',
    [72] = 'game_reflection_msaa_note',
    [73] = 'game_water_note',
    [74] = 'game_particles_note',
    [75] = 'game_grass_note',
    [76] = 'game_soft_shadows_note',
    [86] = 'game_postfx_note',
    [88] = 'game_motion_blur_note',
    [87] = 'game_depth_note',
    [83] = 'game_anisotropic_note',
    [84] = 'game_occlusion_note',
    [85] = 'game_tessellation_note',
}

local GAME = {
    { group = 'graphics', rows = {
        { key = 'graphics', kind = 'open', pane = 6, note = 'graphics_failed' },
        { key = 'vsync', convar = 'profile_vidVsync', pane = 6, item = 62, apply = true, kind = 'choice', options = { 'off', 'on', 'half' }, note = 'game_vsync_note' },
        { key = 'focus_pause', convar = 'profile_vidPauseOnFocusLoss', pane = 6, item = 66, apply = true, kind = 'flag', note = 'game_focus_pause_note' },
        { key = 'long_shadows', convar = 'profile_advGfxLongShadows', pane = 7, item = 90, apply = true, kind = 'flag', note = 'game_long_shadows_note' },
        { key = 'sharp_shadows', convar = 'profile_advGfxUltraShadows', pane = 7, item = 91, apply = true, kind = 'flag', note = 'game_sharp_shadows_note' },
        { key = 'flight_detail', convar = 'profile_advGfxHdFlight', pane = 7, item = 92, apply = true, kind = 'flag', note = 'game_flight_detail_note' },
        { key = 'far_detail', convar = 'profile_advGfxMaxLod', pane = 7, item = 93, apply = true, kind = 'level', max = 10, note = 'game_far_detail_note' },
        { key = 'shadow_distance', convar = 'profile_advGfxShadowsDistMult', pane = 7, item = 94, apply = true, kind = 'level', max = 10, note = 'game_shadow_distance_note' },
        { key = 'screen', kind = 'open', pane = 7, note = 'game_screen_note' },
    } },
    { group = 'display', rows = {
        { key = 'radar', convar = 'profile_radarMode', pane = 5, item = 29, first = true, kind = 'choice', options = { 'off', 'on', 'radar_blips' } },
        { key = 'hud', convar = 'profile_displayHud', pane = 5, item = 30, kind = 'flag' },
        { key = 'reticule', convar = 'profile_reticule', pane = 5, item = 31, kind = 'choice', options = { 'simple', 'complex' } },
        { key = 'reticule_size', convar = 'profile_reticuleSize', pane = 5, item = 32, kind = 'level', max = 10 },
        { key = 'gps', convar = 'profile_displayGps', pane = 5, item = 33, kind = 'flag' },
        { key = 'brightness', convar = 'profile_gamma', pane = 5, item = 15, confirm = true, kind = 'level', max = 30 },
        { key = 'safezone', convar = 'profile_safezoneSize', pane = 5, item = 34, kind = 'level', max = 10 },
        { key = 'skfx', convar = 'profile_skfx', pane = 5, item = 27, kind = 'flag' },
        { key = 'subtitles', convar = 'profile_subtitles', pane = 5, item = 28, kind = 'flag' },
        { key = 'units', convar = 'profile_measurementSystem', pane = 5, item = 174, kind = 'choice', options = { 'imperial', 'metric' } },
        { key = 'dof', convar = 'profile_dof', kind = 'flag' },
    } },
    { group = 'audio', rows = {
        { key = 'sfx', convar = 'profile_sfxVolume', pane = 3, item = 8, first = true, kind = 'level', max = 10 },
        { key = 'music', convar = 'profile_musicVolumeInMp', kind = 'level', max = 10, note = 'game_music_note' },
        { key = 'dialogue', convar = 'profile_diagBoost', pane = 3, item = 43, kind = 'level', max = 10 },
        { key = 'focus_mute', convar = 'profile_audioMuteOnFocusLoss', pane = 3, item = 171, kind = 'flag' },
    } },
    { group = 'voice', rows = {
        { key = 'voice', convar = 'profile_voiceEnable', pane = 8, item = 97, first = true, kind = 'flag' },
        { key = 'voice_output', convar = 'profile_voiceOutputVolume', pane = 8, item = 99, kind = 'level', max = 10 },
        { key = 'mic', convar = 'profile_voiceTalkEnabled', pane = 8, item = 102, kind = 'flag' },
        { key = 'mic_volume', convar = 'profile_voiceMicVolume', pane = 8, item = 106, kind = 'level', max = 10 },
        { key = 'mic_sensitivity', convar = 'profile_voiceMicSensitivity', pane = 8, item = 107, kind = 'level', max = 10 },
        { key = 'voice_sfx', convar = 'profile_voiceSoundVolume', pane = 8, item = 100, kind = 'level', max = 10 },
        { key = 'voice_music', convar = 'profile_voiceMusicVolume', pane = 8, item = 101, kind = 'level', max = 10 },
    } },
    { group = 'camera', rows = {
        { key = 'camera_height', convar = 'profile_cameraHeight', pane = 4, item = 17, kind = 'choice', options = { 'low', 'high' } },
        { key = 'fov', convar = 'profile_fpsFieldOfView', pane = 4, item = 122, kind = 'level', max = 10 },
        { key = 'head_bob', convar = 'profile_fpsHeadbob', pane = 4, item = 132, kind = 'flag' },
        { key = 'fp_ragdoll', convar = 'profile_fpsRagdoll', pane = 4, item = 130, kind = 'flag' },
        { key = 'fp_roll', convar = 'profile_fpsCombatroll', pane = 4, item = 131, kind = 'flag' },
        { key = 'fp_level', convar = 'profile_fpsAutoLevel', pane = 4, item = 129, kind = 'flag' },
        { key = 'fp_cover', convar = 'profile_fpsThirdPersonCover', pane = 4, item = 133, kind = 'flag' },
        { key = 'hood_camera', convar = 'profile_hoodCamera', pane = 4, item = 134, kind = 'flag' },
    } },
    { group = 'controls', rows = {
        { key = 'look_sensitivity', convar = 'profile_lookAroundSensitivity', kind = 'level', max = 14 },
        { key = 'aim_sensitivity', convar = 'profile_controllerSensitivity', pane = 0, item = 6, kind = 'level', max = 14 },
        { key = 'fp_look_sensitivity', convar = 'profile_fpsLookSensitivity', pane = 0, item = 123, kind = 'level', max = 14 },
        { key = 'fp_aim_sensitivity', convar = 'profile_fpsAimSensitivity', pane = 0, item = 124, kind = 'level', max = 14 },
        { key = 'mouse_scale', convar = 'profile_mouseOnFootScale', pane = 1, item = 112, kind = 'level', max = 100 },
        { key = 'invert_look', convar = 'profile_invertLook', pane = 0, item = 5, kind = 'flag' },
        { key = 'invert_mouse', convar = 'profile_invertMouse', pane = 1, item = 137, kind = 'flag' },
        { key = 'toggle_aim', convar = 'profile_kbmToggleAim', pane = 1, item = 119, kind = 'flag' },
        { key = 'vibration', convar = 'profile_vibration', pane = 0, item = 3, kind = 'flag' },
        { key = 'keys', kind = 'open' },
    } },
}

local LANDINGS = {}
local PANES = {}
local DRIVEN = {}
for _, entry in ipairs(GAME) do
    for _, row in ipairs(entry.rows) do
        row.note = row.note or ('game_' .. row.key .. '_note')
        LANDINGS[row.key] = row.key == 'keys' and 'keys' or 'game'
        PANES[row.key] = row.pane
        DRIVEN[#DRIVEN + 1] = row
    end
end
PauseGame.rows(DRIVEN, { held = HELD, display = DISPLAY, switch = SWITCH, restart = RESTART, sources = SOURCES })

local sampleToken = 0
local isOpen = function() return false end

local function library()
    if GetResourceState('cortex-lib') ~= 'started' then return nil end
    return exports['cortex-lib']
end

local function ownRow(group, row)
    if row.kind == 'open' then return { key = row.key, group = group, kind = 'open', note = row.note } end
    local value = GetConvarInt(row.convar, MISSING)
    if value == MISSING then return nil end
    local out
    if row.kind == 'flag' then
        out = { key = row.key, group = group, kind = 'flag', value = value ~= 0 }
    elseif row.kind == 'choice' then
        out = { key = row.key, group = group, kind = 'choice', value = math.max(0, math.min(#row.options - 1, value)), options = row.options }
    else
        out = { key = row.key, group = group, kind = 'level', value = math.max(0, math.min(row.max, value)), max = row.max }
    end
    out.live = PauseGame.drivable(row.key)
    out.note = row.note
    if row.pane and not out.live then out.status = 'game_note' end
    return out
end

local function readRow(group, record)
    local row = PauseGame.row(record.key)
    if not row or not row.scan then return nil end
    local out = { key = record.key, group = group, kind = row.kind, label = record.label, live = PauseGame.drivable(record.key) }
    if row.kind == 'flag' then
        out.value = row.value ~= 0
    elseif row.kind == 'choice' then
        out.value, out.labels = row.value, record.options
    elseif row.kind == 'level' then
        out.value, out.max = row.value, row.max
    else
        out.value = row.value
    end
    out.restart = row.restart == true or nil
    out.display = row.display or nil
    out.note = NOTES[record.item]
    if out.display and out.live then out.note = 'display_select' end
    if not record.enabled then
        out.fixed, out.status = true, 'game_fixed_note'
    elseif not out.live then
        out.status = 'game_held_note'
    end
    return out
end

local function surveyedRows(entry)
    if not PauseGame.scanned(SHOWN[1]) then return nil end
    local own, found, rest = {}, {}, {}
    for _, row in ipairs(entry.rows) do own[row.key] = row end
    local function place(item, row)
        if not row then return end
        if item and RANKED[item] then found[item] = row else rest[#rest + 1] = row end
    end
    for _, pane in ipairs(SHOWN) do
        local records = PauseGame.scanned(pane)
        if records then
            for _, record in ipairs(records) do
                if own[record.key] then
                    place(record.item, ownRow(entry.group, own[record.key]))
                elseif record.key then
                    place(record.item, readRow(entry.group, record))
                end
            end
        else
            for _, row in ipairs(entry.rows) do
                if row.pane == pane then place(row.item, ownRow(entry.group, row)) end
            end
        end
    end
    local out = {}
    local function section(list)
        for index, row in ipairs(list) do
            row.gap = index == 1 and #out > 0 or nil
            out[#out + 1] = row
        end
    end
    for _, items in ipairs(ORDER) do
        local list = {}
        for _, item in ipairs(items) do list[#list + 1] = found[item] end
        section(list)
    end
    section(rest)
    return out
end

local function gameRows()
    local out = {}
    for _, entry in ipairs(GAME) do
        local surveyed = entry.group == SURVEYED and surveyedRows(entry)
        if surveyed then
            for _, row in ipairs(surveyed) do out[#out + 1] = row end
        else
            for _, row in ipairs(entry.rows) do out[#out + 1] = ownRow(entry.group, row) end
        end
    end
    return out
end

local function ownTab()
    local fields, values, defaults = {}, {}, {}
    if PauseMinimap then
        values, defaults = PauseMinimap.prefs()
        fields = {
            { key = 'mapStyle', type = 'select', label = Locale.map_style, description = Locale.map_style_note, options = {
                { value = 'auto', label = Locale.map_style_auto },
                { value = 'light', label = Locale.map_style_light },
                { value = 'dark', label = Locale.map_style_dark },
                { value = 'silver', label = Locale.map_style_silver },
                { value = 'atlas', label = Locale.map_style_atlas },
                { value = 'colour', label = Locale.map_style_colour },
            } },
            { key = 'waypointColor', type = 'color', custom = true, label = Locale.map_waypoint_color, description = Locale.map_waypoint_color_note, options = {
                { value = 'accent', label = Locale.map_color_accent },
                { value = '#ab3ce6', label = Locale.map_color_purple },
                { value = '#8fcbbf', label = Locale.map_color_mint },
                { value = '#5db6e5', label = Locale.map_color_sky },
                { value = '#f0c44b', label = Locale.map_color_amber },
                { value = '#e85c5c', label = Locale.map_color_coral },
                { value = '#f0f0e9', label = Locale.map_color_white },
            } },
            { key = 'mapBuildings', type = 'toggle', label = Locale.map_buildings, description = Locale.map_buildings_note },
            { key = 'mapZoomSpeed', type = 'select', label = Locale.map_zoom_speed, description = Locale.map_zoom_speed_note, options = {
                { value = 'slow', label = Locale.map_zoom_slow },
                { value = 'normal', label = Locale.map_zoom_normal },
                { value = 'fast', label = Locale.map_zoom_fast },
            } },
        }
        if PauseMinimap.available() then
            values.minimap3d, defaults.minimap3d = PauseMinimap.enabled(), Config.Minimap.default ~= false
            local shown = { minimap3d = true }
            fields[#fields + 1] = { key = 'minimap3d', type = 'toggle', label = Locale.minimap_3d, description = Locale.minimap_3d_note }
            fields[#fields + 1] = { key = 'minimapZoom', type = 'select', label = Locale.minimap_zoom, description = Locale.minimap_zoom_note, showWhen = shown, options = {
                { value = 'close', label = Locale.minimap_zoom_close },
                { value = 'standard', label = Locale.minimap_zoom_standard },
                { value = 'far', label = Locale.minimap_zoom_far },
            } }
            fields[#fields + 1] = { key = 'minimapSpeedZoom', type = 'toggle', label = Locale.minimap_speed_zoom, description = Locale.minimap_speed_zoom_note, showWhen = shown }
            fields[#fields + 1] = { key = 'minimapNorthUp', type = 'toggle', label = Locale.minimap_north_up, description = Locale.minimap_north_up_note, showWhen = shown }
        end
    end
    PauseLook.fields(fields, values, defaults)
    if #fields == 0 then return nil end
    return { id = OWN_TAB, label = Locale.map, fields = fields, values = values, defaults = defaults }
end

function PauseSettings.bind(openCheck)
    isOpen = openCheck
end

function PauseSettings.snapshot()
    local api = library()
    local tabs = nil
    if api then
        local ok, result = pcall(function() return api:getSettingsSchema() end)
        if ok and type(result) == 'table' then tabs = result end
    end
    tabs = tabs or {}
    local own = ownTab()
    if own then tabs[#tabs + 1] = own end
    local game = gameRows()
    if #tabs == 0 and #game == 0 then return nil end
    return { tabs = tabs, game = game, memory = PauseGame.memory(), graphicsReady = PauseGame.scanned(6) ~= nil }
end

function PauseSettings.landing(key)
    if LANDINGS[key] then return LANDINGS[key], PANES[key] end
    local row = PauseGame.row(key)
    if row and row.scan then return 'game', row.pane end
    return nil
end

function PauseSettings.survey()
    return PauseGame.survey(SURVEY)
end

PauseGame.watch(function()
    if not isOpen() then return end
    for _, entry in ipairs(GAME) do
        local rows = entry.group == SURVEYED and surveyedRows(entry)
        if rows then
            SendNUIMessage({ action = 'settings:rows', data = { group = entry.group, rows = rows, memory = PauseGame.memory() } })
        end
    end
end)

local function sample()
    sampleToken = sampleToken + 1
    local token = sampleToken
    SetTimeout(SAMPLE_DELAY, function()
        if token ~= sampleToken or not isOpen() then return end
        local api = library()
        if not api then return end
        pcall(function()
            api:notify({
                id = 'cortex-pause:sample',
                title = Locale.sample_title,
                description = Locale.sample_body,
                type = 'info',
                important = true,
            })
        end)
    end)
end

function PauseSettings.set(tab, key, value)
    if type(tab) ~= 'string' or type(key) ~= 'string' then return false, nil, 'invalid' end
    local kind = type(value)
    if kind ~= 'boolean' and kind ~= 'number' and kind ~= 'string' then return false, nil, 'invalid' end
    if tab == OWN_TAB then
        if PauseLook.has(key) then
            if not PauseLook.set(key, value) then return false, nil, 'invalid' end
            return true, value, nil
        end
        if key == 'minimap3d' then
            if kind ~= 'boolean' then return false, nil, 'invalid' end
            return true, PauseMinimap.setEnabled(value), nil
        end
        if not PauseMinimap.setPref(key, value) then return false, nil, 'invalid' end
        return true, value, nil
    end
    local api = library()
    if not api then return false, nil, 'unavailable' end
    local called, ok, result = pcall(function() return api:setHostedSetting(tab, key, value) end)
    if not called then return false, nil, 'unavailable' end
    if not ok then return false, nil, result end
    if tab == 'cortex' and SAMPLE_KEYS[key] then sample() end
    return true, result, nil
end

function PauseSettings.act(tab, key, action)
    if type(tab) ~= 'string' or type(key) ~= 'string' then return false, 'invalid' end
    local kind = type(action)
    if kind ~= 'boolean' and kind ~= 'number' and kind ~= 'string' then return false, 'invalid' end
    local api = library()
    if not api then return false, 'unavailable' end
    local called, ok, err = pcall(function() return api:runHostedAction(tab, key, action) end)
    if not called then return false, 'unavailable' end
    return ok == true, err
end
