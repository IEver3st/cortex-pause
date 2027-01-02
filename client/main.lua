local RESOURCE = GetCurrentResourceName()
local LANDING = {
    game = GetHashKey('FE_MENU_VERSION_LANDING_MENU'),
    keys = GetHashKey('FE_MENU_VERSION_LANDING_KEYMAPPING_MENU'),
    map = GetHashKey('FE_MENU_VERSION_MP_PAUSE'),
}
local PAUSE_CONTROLS = { { 0, 199, target = 'map' }, { 0, 200, target = 'home' } }
local PAD_INPUTS = { { 188, 'up' }, { 187, 'down' }, { 189, 'left' }, { 190, 'right' },
    { 201, 'accept' }, { 202, 'back' }, { 205, 'prev' }, { 206, 'next' }, { 203, 'alt' } }
local PAD_REPEATABLE = { [188] = true, [187] = true, [189] = true, [190] = true }
local PAD_REPEAT_DELAY_MS = 360
local PAD_REPEAT_RATE_MS = 100

local mode = 'closed'
local nuiReady = false
local generation = 0
local nextOpenAt = 0
local alive = true
local armed199 = false
local armed200 = false
local musicOn = false
local hudHidden = false
local serverInfo = nil

local function hud(visible)
    if GetResourceState('cortex-hud') ~= 'started' then return end
    pcall(function() exports['cortex-hud']:setHudVisibleReason(RESOURCE, visible) end)
end

local muffled = nil

local function muffle(on)
    local scene = Config.MuffleScene
    if on then
        if muffled or type(scene) ~= 'string' or IsAudioSceneActive(scene) then return end
        if StartAudioScene(scene) then muffled = scene end
    elseif muffled then
        StopAudioScene(muffled)
        muffled = nil
    end
end

local function music(on)
    muffle(on)
    if not Config.Music then return end
    if on == musicOn then return end
    musicOn = on
    SetAudioFlag('PlayMenuMusic', on)
end

local function publishState()
    if LocalPlayer and LocalPlayer.state then LocalPlayer.state:set('cortexPauseOpen', mode ~= 'closed', false) end
    TriggerEvent('cortex-pause:changed', mode)
end

local function menuRows()
    return PauseLook.rows()
end

local function shownCharacter()
    local character = PauseData.character()
    if PauseLook.get('pauseHideMoney') then character.cash, character.bank = nil, nil end
    return character
end

local function menuLinks()
    local out = {}
    if type(Config.Links) ~= 'table' then return out end
    for _, entry in ipairs(Config.Links) do
        if type(entry) == 'table' then
            local label = type(entry.label) == 'string' and entry.label or ''
            local url = type(entry.url) == 'string' and entry.url or ''
            if label ~= '' then
                out[#out + 1] = { label = label, url = url }
            end
        end
    end
    return out
end

local function snapshot()
    local content = PauseBlips and PauseBlips.content() or {
        news = Config.News or {},
        rules = Config.Rules or {},
        guides = Config.Help or {},
    }
    return {
        generation = generation,
        brand = PauseData.brand(),
        rows = menuRows(),
        look = PauseLook.state(),
        character = shownCharacter(),
        place = PauseData.place(),
        server = serverInfo,
        isAdmin = PauseBlips and PauseBlips.isAdmin() or false,
        news = content.news,
        rules = content.rules,
        help = content.guides,
        links = menuLinks(),
        store = type(Config.StoreUrl) == 'string' and Config.StoreUrl or nil,
        locale = Locale,
    }
end

local function syncAnim()
    if not PauseAnim then return end
    if (mode == 'home' or mode == 'map' or mode == 'settings') and not PauseStage.active() then
        PauseAnim.start(PauseLook.get('pauseAnim'))
    else
        PauseAnim.stop()
    end
end

local LAYER_DROP_MS = 320

local function setFocus(on, immediateLayer)
    PauseKeys.release()
    SetNuiFocus(on, on)
    if on then
        PauseMinimap.layer(true)
        return
    end
    PauseMinimap.layer(false, immediateLayer and 0 or LAYER_DROP_MS)
end

local holding = false

local function holdWorld()
    if holding then return end
    holding = true
    CreateThread(function()
        local padHeld = nil
        local padNextAt = 0
        local padMode = mode
        while alive and (mode == 'home' or mode == 'settings' or mode == 'switching') do
            PauseBlur.tick()
            HideHudAndRadarThisFrame()
            DisableAllControlActions(0)
            DisableAllControlActions(2)
            local driving = PauseGame.active()
            if driving and mode ~= 'settings' then
                PauseGame.rest()
                driving = false
            end
            if not driving then DisableFrontendThisFrame() end
            DisablePlayerFiring(PlayerId(), true)
            if mode ~= padMode then
                padMode = mode
                padHeld = nil
            end
            if not IsUsingKeyboard(2) and not PauseKeys.keeping() then
                local now = GetGameTimer()
                local fired = false
                for _, binding in ipairs(PAD_INPUTS) do
                    local code, name = binding[1], binding[2]
                    if IsDisabledControlJustPressed(2, code) and not PauseGame.pressing(code) then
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
                    if IsDisabledControlPressed(2, code) and not PauseGame.pressing(code) then
                        if now >= padNextAt then
                            SendNUIMessage({ action = 'pause:input', data = { input = name } })
                            padNextAt = now + PAD_REPEAT_RATE_MS
                        end
                    else
                        padHeld = nil
                    end
                end
            else
                padHeld = nil
            end
            if not driving and IsPauseMenuActive() and not PauseMap.isOpen() then SetFrontendActive(false) end
            PauseGame.frame()
            Wait(0)
        end
        holding = false
    end)
end

local function hold()
    PauseBlur.want(mode ~= 'home' or PauseLook.get('pauseBackdrop') == 'blurred')
    PauseBlur.on()
    music(true)
    if not hudHidden then hud(false); hudHidden = true end
    setFocus(true)
end

local pageKey = nil
local direct = false

local function newKey()
    return ('%08x%08x%08x'):format(math.random(0, 0x7fffffff), math.random(0, 0x7fffffff), GetGameTimer() & 0x7fffffff)
end

local function enterHome(fresh, focus)
    direct = false
    mode = 'home'
    generation = generation + 1
    pageKey = newKey()
    local data = snapshot()
    data.key = pageKey
    data.focus = focus or (fresh and PauseLook.landing()) or nil
    hold()
    SendNUIMessage({ action = fresh and 'pause:open' or 'pause:return', data = data })
    TriggerServerEvent('cortex-pause:server:info')
    PauseData.requestHeadshot(function(url)
        if mode == 'home' then SendNUIMessage({ action = 'pause:portrait', data = { url = url } }) end
    end)
    holdWorld()
    syncAnim()
    publishState()
end

local function enterSettings(fresh)
    local page = PauseSettings.snapshot()
    if not page then return false end
    PauseStage.hide(true)
    mode = 'settings'
    generation = generation + 1
    pageKey = newKey()
    page.key = pageKey
    page.generation = generation
    page.fresh = fresh == true
    page.direct = direct
    page.locale = Locale
    page.brand = PauseData.brand()
    hold()
    SendNUIMessage({ action = 'settings:open', data = page })
    holdWorld()
    syncAnim()
    publishState()
    return true
end

PauseSettings.bind(function() return mode == 'settings' end)
PauseGame.bind({
    held = function() return holding end,
    settings = function() return alive and mode == 'settings' end,
    kept = function() return mode == 'landing' end,
})
PauseStage.bind(function() return alive and mode == 'home' end)
PauseKeys.bind(function() return alive and mode == 'settings' and generation or nil end)

local function close(handoff)
    if mode == 'closed' then return end
    PauseGame.rest()
    if PauseAnim then PauseAnim.stop() end
    pageKey = nil
    if handoff == true then PauseStage.yield() else PauseStage.hide(true) end
    local wasMap = mode == 'map' or PauseMap.isOpen()
    if PauseMap.isOpen() then
        mode = 'closing'
        PauseMap.close('closed')
    end
    if mode == 'library' and GetResourceState('cortex-lib') == 'started' then
        mode = 'closing'
        pcall(function() exports['cortex-lib']:closeSettingsMenu() end)
    end
    mode = 'closed'
    direct = false
    generation = generation + 1
    setFocus(false, wasMap)
    SendNUIMessage({ action = 'pause:close' })
    PauseBlur.off(false)
    music(false)
    if hudHidden then hud(true); hudHidden = false end
    PauseData.releaseHeadshot()
    nextOpenAt = GetGameTimer() + 300
    armed199, armed200 = false, false
    PlaySoundFrontend(-1, 'BACK', 'CORTEX_PAUSE_SOUNDSET', true)
    publishState()
end

local function playerLoggedIn()
    local state = LocalPlayer and LocalPlayer.state
    if state then
        if state.isLoggedIn == true then return true end
        if state.isLoggedIn == false then return false end
    end
    if GetResourceState('qbx_core') == 'started' then
        local ok, data = pcall(function() return exports.qbx_core:GetPlayerData() end)
        return ok and type(data) == 'table' and data.citizenid ~= nil
    end
    if GetResourceState('qb-core') == 'started' then
        local ok, data = pcall(function()
            local core = exports['qb-core']:GetCoreObject()
            return core and core.Functions and core.Functions.GetPlayerData() or nil
        end)
        return ok and type(data) == 'table' and data.citizenid ~= nil
    end
    if GetResourceState('es_extended') == 'started' then
        local ok, loaded = pcall(function()
            local esx = exports.es_extended:getSharedObject()
            if type(esx) ~= 'table' then return nil end
            if type(esx.IsPlayerLoaded) == 'function' then return esx.IsPlayerLoaded() == true end
            if esx.PlayerLoaded ~= nil then return esx.PlayerLoaded == true end
            if type(esx.GetPlayerData) == 'function' then
                local data = esx.GetPlayerData()
                return type(data) == 'table' and (data.identifier ~= nil or next(data) ~= nil)
            end
            return nil
        end)
        if ok and type(loaded) == 'boolean' then return loaded end
    end
    if GetResourceState('ox_core') == 'started' then
        local ok, player = pcall(function() return exports.ox_core:GetPlayer() end)
        if ok then return type(player) == 'table' and (player.charId ~= nil or player.charid ~= nil) end
    end
    local active = NetworkIsPlayerActive(PlayerId())
    return active == true or active == 1
end

local function occupied()
    if IsPauseMenuActive() or IsNuiFocused() or UpdateOnscreenKeyboard() == 0 or IsWarningMessageActive()
        or IsScreenFadedOut() or IsPlayerSwitchInProgress() then return true end
    local state = LocalPlayer and LocalPlayer.state
    if state and (state.cortexSpawnSelect == true or state.cortexSwitching == true) then return true end
    return not playerLoggedIn()
end

local function busy()
    if occupied() then return true end
    for _, binding in ipairs(PAUSE_CONTROLS) do
        if not IsControlEnabled(binding[1], binding[2]) then return true end
    end
    return false
end

local function resume(from)
    if from ~= 'settings' or not enterSettings(false) then enterHome(false) end
end

local turnTarget = nil

local function leaveMap(reason)
    if not alive or mode ~= 'map' then return end
    local target = turnTarget
    turnTarget = nil
    if reason == 'native' then
        close()
        SetTimeout(50, function()
            if alive and mode == 'closed' then
                ActivateFrontendMenu(LANDING.map, false, -1)
            end
        end)
        return
    end
    if reason == 'back' and (target or not PauseLook.leonida()) then
        enterHome(false, target or 'map')
    else
        close()
    end
end

local function openMap(direct, opts)
    if mode ~= 'home' and not (direct == true and mode == 'closed') then return false end
    PauseStage.hide(true)
    music(true)
    if not hudHidden then hud(false); hudHidden = true end
    PauseBlur.off(true)
    mode = 'map'
    generation = generation + 1
    pageKey = newKey()
    turnTarget = nil
    syncAnim()
    publishState()
    SendNUIMessage({ action = 'pause:glance', data = PauseLook.glance() })
    if PauseMap.open(leaveMap, generation, pageKey, opts) then return true end
    enterHome(direct == true)
    return false
end

local function open(target, opts)
    if not alive or mode ~= 'closed' or GetGameTimer() < nextOpenAt or busy() then return false end
    if not nuiReady then return false end
    PlaySoundFrontend(-1, 'SELECT', 'CORTEX_PAUSE_SOUNDSET', true)
    if target == 'map' then
        openMap(true, opts)
    else
        enterHome(true)
    end
    return true
end

local LANDING_CLEAR_MS = 1600
local LANDING_SETTLE_MS = 300
local GAME_SETTLE_MS = 3000

local function settleGame()
    local from = mode
    local left, mark, since = PauseGame.pending(), PauseGame.progress(), GetGameTimer()
    while left > 0 and alive and mode == from and GetGameTimer() - since < GAME_SETTLE_MS do
        Wait(50)
        local now, step = PauseGame.pending(), PauseGame.progress()
        if now < left or step ~= mark then since = GetGameTimer() end
        left, mark = now, step
    end
    return alive and mode == from
end

local function openLanding(kind, pane)
    if mode ~= 'home' and mode ~= 'settings' then return end
    local hash = LANDING[kind]
    if not hash then return end
    PauseKeys.cancel()
    if kind == 'keys' or kind == 'game' then PauseKeys.stale() end
    if not settleGame() then return end
    local from = mode
    local handed = kind == 'game' and pane ~= nil and from == 'settings' and PauseGame.handover(pane)
    if not alive or mode ~= from then
        if handed then SetFrontendActive(false) end
        return
    end
    if not handed then
        local driving = PauseGame.active() or IsPauseMenuActive()
        PauseGame.rest()
        if driving then
            local waited = GetGameTimer()
            while (IsPauseMenuActive() or GetGameTimer() - waited < LANDING_SETTLE_MS) and GetGameTimer() - waited < LANDING_CLEAR_MS do Wait(50) end
            if not alive or mode ~= from then return end
        end
    end
    PauseStage.hide(true)
    if PauseAnim then PauseAnim.stop() end
    mode = 'landing'
    setFocus(false)
    SendNUIMessage({ action = 'pause:hide' })
    PauseBlur.off(true)
    publishState()
    if not handed then ActivateFrontendMenu(hash, false, -1) end
    local token = generation
    CreateThread(function()
        local started, seen = GetGameTimer(), false
        while alive and mode == 'landing' and token == generation do
            local active = IsPauseMenuActive()
            if active and GetCurrentFrontendMenuVersion() == hash then
                seen = true
            elseif active then
                close()
                return
            elseif seen or GetGameTimer() - started > 3000 then
                SetTimeout(150, function()
                    if not alive or mode ~= 'landing' or generation ~= token then return end
                    if occupied() then close(); return end
                    resume(from)
                end)
                return
            end
            Wait(100)
        end
    end)
end

local libraryFrom = 'home'
local NATIVE_RETURN_GRACE = 600
local libraryNative = false
local libraryToken = 0

local function returnFromLibrary()
    if not alive or mode ~= 'library' then return end
    if occupied() then close(); return end
    PauseBlur.renew()
    resume(libraryFrom)
end

local function openLibrary()
    if (mode ~= 'home' and mode ~= 'settings') or GetResourceState('cortex-lib') ~= 'started' then return end
    PauseKeys.cancel()
    if not settleGame() then return end
    libraryFrom = mode
    PauseGame.rest()
    PauseStage.hide(true)
    if PauseAnim then PauseAnim.stop() end
    mode = 'library'
    libraryNative = false
    libraryToken = libraryToken + 1
    setFocus(false)
    SendNUIMessage({ action = 'pause:hide' })
    publishState()
    local ok, opened = pcall(function() return exports['cortex-lib']:openSettingsMenu() end)
    if not ok or opened == false then
        PlaySoundFrontend(-1, 'ERROR', 'CORTEX_PAUSE_SOUNDSET', true)
        returnFromLibrary()
    end
end

local function libraryShowing()
    local ok, open = pcall(function() return exports['cortex-lib']:isPauseMenuOpen() end)
    return ok and open == true
end

AddEventHandler('cortex-lib:pauseChanged', function(active, reason)
    if mode ~= 'library' then return end
    if active then
        if reason == 'native' then libraryNative = true end
        return
    end
    local grace = libraryNative and NATIVE_RETURN_GRACE or 0
    libraryNative = false
    local token = libraryToken
    SetTimeout(grace, function()
        if token ~= libraryToken or libraryShowing() then return end
        returnFromLibrary()
    end)
end)

local function openSettings()
    if mode ~= 'home' then return end
    if not enterSettings(true) then openLibrary() end
end

local function replacing()
    return Config.ReplaceNative and (PauseDevGate == nil or PauseDevGate.open)
end

local function openSettingsDirect()
    if not alive or not nuiReady or not replacing() then return nil end
    if mode == 'settings' then return true end
    if mode == 'home' then
        if not enterSettings(true) then return nil end
        return true
    end
    if mode ~= 'closed' or GetGameTimer() < nextOpenAt or occupied() then return false end
    direct = true
    if not enterSettings(true) then
        direct = false
        return nil
    end
    PlaySoundFrontend(-1, 'SELECT', 'CORTEX_PAUSE_SOUNDSET', true)
    return true
end

local function closeSettings()
    if mode ~= 'settings' then return false end
    close()
    return true
end

local function current(data, wanted)
    return mode == (wanted or 'home') and type(data) == 'table' and data.generation == generation
        and pageKey ~= nil and data.key == pageKey
end

local function settingsCall(data)
    return current(data, 'settings')
end

local ADDON_MAPS = {
    { id = 'drift', setting = 'driftMountain', resource = 'KC_3_KushPark' },
    { id = 'roxwood', setting = 'roxwood', resource = 'amb-roxwood',
        bounds = { minX = -6500.0, minY = 5400.0, maxX = 1050.0, maxY = 9650.0 } },
}

local function addonResource(addon)
    local resource = Config.Map and Config.Map[addon.setting]
    if resource == nil then return addon.resource end
    return resource
end

local function isAddonResource(resource)
    for _, addon in ipairs(ADDON_MAPS) do
        if addonResource(addon) == resource then return true end
    end
    return false
end

local function syncAddonMaps(stopped)
    local active, bounds = {}, {}
    for _, addon in ipairs(ADDON_MAPS) do
        local resource = addonResource(addon)
        if resource == true or (type(resource) == 'string' and resource ~= stopped and GetResourceState(resource) == 'started') then
            active[#active + 1] = addon.id
            bounds[#bounds + 1] = addon.bounds
        end
    end
    PauseMap.setAddonBounds(bounds, #active > 0)
    SendNUIMessage({ action = 'map:addons', data = { active = active } })
    return active
end

local function pushPrefs()
    if not nuiReady or GetResourceState('cortex-lib') ~= 'started' then return end
    local ok, scale, textSize = pcall(function()
        local api = exports['cortex-lib']
        return api:getSetting('uiScale'), api:getSetting('textSize')
    end)
    if ok then SendNUIMessage({ action = 'pause:prefs', data = { scale = tonumber(scale), textSize = textSize } }) end
end

AddEventHandler('cortex-lib:settingChanged', function(key, _, tab)
    if (key == 'uiScale' or key == 'textSize') and (tab == nil or tab == 'cortex') then pushPrefs() end
end)

AddEventHandler('onClientResourceStart', function(resource)
    if nuiReady and isAddonResource(resource) then syncAddonMaps() end
    if resource == 'cortex-lib' then pushPrefs() end
end)

AddEventHandler('onClientResourceStop', function(resource)
    if nuiReady and isAddonResource(resource) then syncAddonMaps(resource) end
end)

RegisterNUICallback('pauseReady', function(_, cb)
    nuiReady = true
    pushPrefs()
    PausePostals.ready()
    syncAddonMaps()
    PauseMinimap.ready()
    PauseLook.push()
    cb({ ok = true })
    if mode == 'settings' then
        if not enterSettings(true) then enterHome(true) end
    elseif mode == 'home' then
        enterHome(true)
    elseif mode == 'map' then
        PauseMap.close('close')
    end
end)

RegisterNUICallback('pauseStage', function(data, cb)
    if not current(data) then
        cb({ live = false })
        return
    end
    if data.on == true then
        if PauseAnim then PauseAnim.stop() end
        local live = PauseStage.show(PauseLook.pedSide())
        if not live then syncAnim() end
        cb({ live = live })
    else
        PauseStage.hide(false)
        syncAnim()
        cb({ live = false })
    end
end)

RegisterNUICallback('pauseClose', function(data, cb)
    if current(data) then close() end
    cb({ ok = true })
end)

RegisterNUICallback('pauseSelect', function(data, cb)
    if not current(data) then cb({ ok = false, error = 'stale' }); return end
    local target = data.target
    cb({ ok = true })
    if target == 'map' then openMap()
    elseif target == 'settings' then openSettings()
    elseif target == 'settings:game' then openLanding('game')
    elseif target == 'leave' and data.confirmed == true then
        close()
        ExecuteCommand('disconnect')
    elseif type(target) == 'string' and target:sub(1, 7) == 'custom:' then
        local run = PauseLook.action(target:sub(8))
        if run then
            close()
            run()
        end
    end
end)

RegisterNUICallback('pauseTurn', function(data, cb)
    local target = type(data) == 'table' and data.target
    if not current(data, 'map') or type(target) ~= 'string' or target == 'map' or not PauseLook.hasRow(target) then
        cb({ ok = false })
        return
    end
    cb({ ok = true })
    turnTarget = target
    PauseMap.close('back')
end)

local function started(name) return GetResourceState(name) == 'started' end

RegisterNUICallback('pauseCharacter', function(data, cb)
    if not current(data) then cb({ ok = false }); return end
    local out = { ok = true, roster = nil, poses = {}, suggestions = Config.PoseSuggestions or {} }
    if started('cortex-multicharacter') then
        local ok, roster = pcall(function() return exports['cortex-multicharacter']:roster() end)
        if ok and type(roster) == 'table' and roster.ok then out.roster = roster end
    end
    if started('cortex-emotemenu') then
        local ok, poses = pcall(function() return exports['cortex-emotemenu']:listPoses() end)
        if ok and type(poses) == 'table' then out.poses = poses end
    end
    if not current(data) then cb({ ok = false }); return end
    cb(out)
end)

RegisterNUICallback('pausePose', function(data, cb)
    if not current(data) or not started('cortex-multicharacter') then cb({ ok = false }); return end
    local command = type(data.command) == 'string' and data.command or nil
    local ok, result = pcall(function() return exports['cortex-multicharacter']:setPose(command) end)
    cb(ok and type(result) == 'table' and result or { ok = false, reason = 'The pose could not be saved.' })
end)

RegisterNUICallback('pauseSwitch', function(data, cb)
    if not current(data) or not started('cortex-multicharacter') or type(data.citizenid) ~= 'string' then cb({ ok = false }); return end
    local ok, result = pcall(function() return exports['cortex-multicharacter']:switchTo(data.citizenid) end)
    if not ok or type(result) ~= 'table' then cb({ ok = false, reason = 'Switching is unavailable right now.' }); return end
    cb(result)
    if result.ok then close(true) end
end)

RegisterNUICallback('settingsSet', function(data, cb)
    if not settingsCall(data) then cb({ ok = false, error = 'stale' }); return end
    local ok, value, err = PauseSettings.set(data.tab, data.field, data.value)
    cb({ ok = ok, value = value, error = err })
end)

RegisterNUICallback('settingsGo', function(data, cb)
    if not settingsCall(data) then cb({ ok = false, error = 'stale' }); return end
    cb({ ok = true })
    local target = type(data.target) == 'string' and data.target or ''
    if target == 'library' then openLibrary()
    elseif PauseSettings.landing(target) then openLanding(PauseSettings.landing(target)) end
end)

RegisterNUICallback('settingsGame', function(data, cb)
    if not settingsCall(data) then cb({ ok = false, error = 'stale' }); return end
    if data.warm ~= nil then
        PauseGame.warm(data.warm == true)
        cb({ ok = true })
        return
    end
    if data.survey == true then
        cb({ ok = PauseSettings.survey() })
        return
    end
    if data.applyDisplay ~= nil then
        cb({ ok = type(data.row) == 'string' and PauseGame.finishDisplay(data.row, data.applyDisplay) })
        return
    end
    if data.restart ~= nil then
        cb({ ok = type(data.row) == 'string' and PauseGame.answer(data.row, data.restart == true) })
        return
    end
    cb({ ok = type(data.row) == 'string' and PauseGame.set(data.row, data.value, data.seq) })
end)

RegisterNUICallback('settingsKeys', function(data, cb)
    if not settingsCall(data) then cb({ ok = false, error = 'stale' }); return end
    local ok, why = false, nil
    if data.open == true then ok = PauseKeys.open()
    elseif data.bind ~= nil then ok, why = PauseKeys.rebind(math.tointeger(data.bind), math.tointeger(data.token))
    elseif data.clear ~= nil then ok = PauseKeys.clear(data.clear)
    elseif data.cancel == true then
        PauseKeys.cancel()
        ok = true
    end
    cb({ ok = ok == true, error = why })
end)

RegisterNUICallback('settingsBack', function(data, cb)
    if settingsCall(data) then
        PauseKeys.cancel()
        settleGame()
        local driving = PauseGame.active()
        PauseGame.rest()
        if driving then Wait(120) end
        if mode == 'settings' then
            if direct then close() else enterHome(false) end
        end
    end
    cb({ ok = true })
end)

RegisterNUICallback('settingsAction', function(data, cb)
    if not settingsCall(data) then cb({ ok = false, error = 'stale' }); return end
    local ok, err = PauseSettings.act(data.tab, data.field, data.value)
    cb({ ok = ok, error = err })
end)

RegisterNUICallback('pauseSound', function(data, cb)
    local sounds = { move = 'NAV_UP_DOWN', select = 'SELECT', back = 'BACK', tab = 'NAV_LEFT_RIGHT' }
    local name = type(data) == 'table' and sounds[data.sound]
    if name and mode ~= 'closed' then PlaySoundFrontend(-1, name, 'CORTEX_PAUSE_SOUNDSET', true) end
    cb({ ok = true })
end)

RegisterNetEvent('cortex-pause:client:info', function(info)
    if type(info) ~= 'table' then return end
    serverInfo = info
    if mode == 'home' then SendNUIMessage({ action = 'pause:server', data = info }) end
end)

AddEventHandler('cortex-pause:lookChanged', function(key)
    if key == 'pauseAnim' then syncAnim() end
end)

RegisterCommand('cortexpausemenu', function() open('home') end, false)
RegisterCommand('cortexpausemap', function() open('map') end, false)
RegisterCommand('blipcreator', function()
    if not PauseBlips or not PauseBlips.isAdmin() then return end
    if mode == 'map' then
        SendNUIMessage({ action = 'map:creator', data = { open = true } })
    elseif mode == 'home' then
        openMap(false, { openCreator = true })
    else
        open('map', { openCreator = true })
    end
end, false)

exports('open', function() return open('home') end)
exports('openMap', function() return open('map') end)
exports('close', close)
exports('isOpen', function() return mode ~= 'closed' end)
exports('openSettings', openSettingsDirect)
exports('closeSettings', closeSettings)

CreateThread(function()
    local justPressed = IsControlJustPressed
    local justReleased = IsControlJustReleased
    local disableFrontend = DisableFrontendThisFrame
    local getTimer = GetGameTimer
    local wait = Wait
    local replaceNative = Config.ReplaceNative == true
    while alive do
        if mode == 'closed' and replaceNative and (PauseDevGate == nil or PauseDevGate.open) then
            if justPressed(0, 199) or justPressed(0, 200) or armed199 or armed200 then
                local p199 = justPressed(0, 199)
                local p200 = justPressed(0, 200)
                local free = not busy()
                if free then disableFrontend() end
                if free and nuiReady and getTimer() >= nextOpenAt then
                    if p199 then armed199 = true end
                    if p200 then armed200 = true end
                    local requested = nil
                    if armed199 and justReleased(0, 199) then
                        requested = 'map'
                        armed199 = false
                    end
                    if armed200 and justReleased(0, 200) then
                        requested = 'home'
                        armed200 = false
                    end
                    if requested == 'home' and PauseLook.opensOnMap() then requested = 'map' end
                    if requested then open(requested) end
                else
                    armed199, armed200 = false, false
                end
            end
            wait(0)
        elseif mode == 'closed' then
            wait(250)
        else
            wait(100)
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == 'cortex-lib' and mode == 'library' then SetTimeout(0, returnFromLibrary) end
    if resource ~= RESOURCE then return end
    alive = false
    if PauseAnim then PauseAnim.stop() end
    PauseGame.stop()
    PauseKeys.release()
    if PauseMap.isOpen() then PauseMap.close('stopped') end
    PauseStage.hide(true)
    if mode ~= 'closed' then SetNuiFocus(false, false) end
    PauseBlur.destroy()
    if musicOn then SetAudioFlag('PlayMenuMusic', false) end
    muffle(false)
    if hudHidden then hud(true) end
    PauseData.releaseHeadshot()
    if LocalPlayer and LocalPlayer.state then LocalPlayer.state:set('cortexPauseOpen', false, false) end
end)

PauseDebug = {
    mode = function() return mode end,
    ready = function() return nuiReady end,
    syncAddonMaps = syncAddonMaps,
    open = open,
    openMap = function() return open('map') end,
    close = close,
    select = function(target)
        if mode ~= 'home' and mode ~= 'settings' then return false end
        if target == 'map' then openMap() elseif target == 'settings' then openSettings()
        elseif target == 'settings:game' then openLanding('game')
        elseif target == 'settings:library' then openLibrary() end
        return true
    end,
}
