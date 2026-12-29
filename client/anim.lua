PauseAnim = {}

local RESOURCE = GetCurrentResourceName()
local ANIM_FLAG = 49
local ASSET_TIMEOUT_MS = 2000
local MONITOR_MS = 150

local MODES = { 'off', 'map', 'tablet', 'phone', 'clipboard' }
local PRESETS = {
    map = {
        dict = 'amb@world_human_tourist_map@male@base',
        anim = 'base',
        prop = 'prop_tourist_map_01',
        bone = 28422,
        offset = { 0.0, 0.0, 0.0 },
        rot = { 0.0, 0.0, 0.0 },
    },
    tablet = {
        dict = 'amb@world_human_seat_wall_tablet@female@base',
        anim = 'base',
        prop = 'prop_cs_tablet',
        bone = 28422,
        offset = { 0.0, 0.0, 0.03 },
        rot = { 0.0, 0.0, 0.0 },
    },
    phone = {
        dict = 'cellphone@',
        anim = 'cellphone_text_read_base',
        prop = 'prop_npc_phone_02',
        bone = 28422,
        offset = { 0.0, 0.0, 0.0 },
        rot = { 0.0, 0.0, 0.0 },
    },
    clipboard = {
        dict = 'missfam4',
        anim = 'base',
        prop = 'p_amb_clipboard_01',
        bone = 36029,
        offset = { 0.16, 0.08, 0.1 },
        rot = { -130.0, -50.0, 0.0 },
    },
}

local activeMode = nil
local pendingMode = nil
local activeProp = nil
local activeDict = nil
local activeAnim = nil
local token = 0

local function isCuffedState()
    local st = LocalPlayer and LocalPlayer.state
    if not st then return false end
    return st.isHandcuffed == true or st.cuffed == true or st.isDead == true
end

local function isPlaced(ped)
    if not DoesEntityExist(ped) or IsEntityDead(ped) then return false end
    return not IsPedInAnyVehicle(ped, true) and not IsPedSwimming(ped) and not IsPedSwimmingUnderWater(ped)
end

local function isSteady(ped)
    return not IsPedRagdoll(ped) and not IsPedFalling(ped) and not IsPedCuffed(ped)
end

local function canPlay(ped)
    return isPlaced(ped) and isSteady(ped) and not isCuffedState()
end

local function loadDict(dict, mine)
    if not HasAnimDictLoaded(dict) then
        RequestAnimDict(dict)
        local deadline = GetGameTimer() + ASSET_TIMEOUT_MS
        while not HasAnimDictLoaded(dict) and GetGameTimer() < deadline do
            if token ~= mine then
                RemoveAnimDict(dict)
                return false
            end
            Wait(25)
        end
    end
    if token ~= mine or not HasAnimDictLoaded(dict) then
        RemoveAnimDict(dict)
        return false
    end
    return true
end

local function loadModel(modelName, mine)
    local hash = GetHashKey(modelName)
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then return nil end
    if not HasModelLoaded(hash) then
        RequestModel(hash)
        local deadline = GetGameTimer() + ASSET_TIMEOUT_MS
        while not HasModelLoaded(hash) and GetGameTimer() < deadline do
            if token ~= mine then
                SetModelAsNoLongerNeeded(hash)
                return nil
            end
            Wait(25)
        end
    end
    if token ~= mine or not HasModelLoaded(hash) then
        SetModelAsNoLongerNeeded(hash)
        return nil
    end
    return hash
end

local function cleanupActive()
    local prop = activeProp
    local dict = activeDict
    local anim = activeAnim
    activeMode = nil
    pendingMode = nil
    activeProp = nil
    activeDict = nil
    activeAnim = nil

    if dict and anim then
        local ped = PlayerPedId()
        if DoesEntityExist(ped) and IsEntityPlayingAnim(ped, dict, anim, 3) then
            StopAnimTask(ped, dict, anim, 2.0)
        end
        RemoveAnimDict(dict)
    end

    if prop and prop ~= 0 and DoesEntityExist(prop) then
        DetachEntity(prop, true, true)
        SetEntityAsMissionEntity(prop, false, true)
        DeleteObject(prop)
        if DoesEntityExist(prop) then DeleteEntity(prop) end
    end
end

function PauseAnim.isValid(mode)
    return mode == 'off' or PRESETS[mode] ~= nil
end

function PauseAnim.modes()
    local copy = {}
    for i = 1, #MODES do copy[i] = MODES[i] end
    return copy
end

function PauseAnim.active()
    return activeMode
end

function PauseAnim.stop()
    token = token + 1
    cleanupActive()
end

function PauseAnim.start(mode)
    if mode == nil and type(Config) == 'table' then mode = Config.PauseAnim end
    if mode == 'off' or not PRESETS[mode] then
        PauseAnim.stop()
        return false
    end

    local ped = PlayerPedId()
    if not canPlay(ped) then
        PauseAnim.stop()
        return false
    end

    if pendingMode == mode then return true end
    if activeMode == mode and activeProp and activeProp ~= 0 and DoesEntityExist(activeProp)
        and activeDict and activeAnim and IsEntityPlayingAnim(ped, activeDict, activeAnim, 3) then
        return true
    end

    token = token + 1
    local mine = token
    cleanupActive()
    pendingMode = mode

    local preset = PRESETS[mode]
    CreateThread(function()
        if not loadDict(preset.dict, mine) then
            if token == mine then pendingMode = nil end
            return
        end

        local hash = loadModel(preset.prop, mine)
        if not hash then
            RemoveAnimDict(preset.dict)
            if token == mine then pendingMode = nil end
            return
        end

        local currentPed = PlayerPedId()
        if token ~= mine or not canPlay(currentPed) then
            SetModelAsNoLongerNeeded(hash)
            RemoveAnimDict(preset.dict)
            if token == mine then pendingMode = nil end
            return
        end

        local coords = GetEntityCoords(currentPed)
        local obj = CreateObject(hash, coords.x, coords.y, coords.z + 0.2, true, true, false)
        SetModelAsNoLongerNeeded(hash)

        if not obj or obj == 0 or not DoesEntityExist(obj) then
            RemoveAnimDict(preset.dict)
            if token == mine then pendingMode = nil end
            return
        end

        if token ~= mine or not canPlay(currentPed) then
            SetEntityAsMissionEntity(obj, false, true)
            DeleteObject(obj)
            if DoesEntityExist(obj) then DeleteEntity(obj) end
            RemoveAnimDict(preset.dict)
            if token == mine then pendingMode = nil end
            return
        end

        SetEntityCollision(obj, false, false)
        local boneIndex = GetPedBoneIndex(currentPed, preset.bone)
        AttachEntityToEntity(
            obj, currentPed, boneIndex,
            preset.offset[1], preset.offset[2], preset.offset[3],
            preset.rot[1], preset.rot[2], preset.rot[3],
            true, true, false, true, 1, true
        )

        TaskPlayAnim(currentPed, preset.dict, preset.anim, 3.0, 3.0, -1, ANIM_FLAG, 0.0, false, false, false)

        pendingMode = nil
        activeMode = mode
        activeProp = obj
        activeDict = preset.dict
        activeAnim = preset.anim

        local turn = 0
        while activeMode == mode and token == mine do
            Wait(MONITOR_MS)
            if token ~= mine then return end
            local checkPed = PlayerPedId()
            turn = turn % 3 + 1
            local fine
            if turn == 1 then
                fine = isPlaced(checkPed)
            elseif turn == 2 then
                fine = isSteady(checkPed) and DoesEntityExist(activeProp)
            else
                fine = not isCuffedState()
            end
            if not fine then
                PauseAnim.stop()
                return
            end
            if turn == 3 and not IsEntityPlayingAnim(checkPed, activeDict, activeAnim, 3) then
                TaskPlayAnim(checkPed, activeDict, activeAnim, 3.0, 3.0, -1, ANIM_FLAG, 0.0, false, false, false)
            end
        end
    end)

    return true
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= RESOURCE then return end
    PauseAnim.stop()
end)
