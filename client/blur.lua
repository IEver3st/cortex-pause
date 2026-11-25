PauseBlur = {}

local MODIFIER = GetCurrentResourceName() .. '_blur'
local FADE_MS = 220.0
local POSTFX = 'MenuMGSelectionIn'

local created = false
local modifierIndex = nil
local screenblur = false
local postfx = false
local suspended = false
local wanted = true

local function modifier()
    if created then return MODIFIER end
    if CloneTimecycleModifier('hud_def_blur', MODIFIER) == -1 then return 'hud_def_blur' end
    created = true
    local scale = tonumber(Config.BlurScale) or 8.0
    for index = 0, GetTimecycleModifierVarCount('hud_def_blur') - 1 do
        local name = GetTimecycleModifierVarNameByIndex('hud_def_blur', index)
        if name:find('blur', 1, true) and not name:find('vignet', 1, true) and not name:find('motion', 1, true) then
            local ok, value, blend = GetTimecycleModifierVar('hud_def_blur', name)
            if ok and value > 0 then SetTimecycleModifierVar(MODIFIER, name, value * scale, blend) end
        end
    end
    return MODIFIER
end

function PauseBlur.want(on)
    if wanted == (on == true) then return end
    wanted = on == true
    if not wanted then PauseBlur.off(true) end
end

function PauseBlur.on()
    if suspended or not wanted then return end
    if modifierIndex == nil and GetExtraTimecycleModifierIndex() == -1 then
        SetExtraTimecycleModifier(modifier())
        local index = GetExtraTimecycleModifierIndex()
        if index ~= -1 then modifierIndex = index end
    end
    if not screenblur and not IsScreenblurFadeRunning() then
        TriggerScreenblurFadeIn(FADE_MS)
        screenblur = true
    end
    if not postfx and not AnimpostfxIsRunning(POSTFX) then
        AnimpostfxPlay(POSTFX, 0, true)
        postfx = true
    end
end

function PauseBlur.tick()
    if screenblur or suspended or not wanted then return end
    if not IsScreenblurFadeRunning() then
        TriggerScreenblurFadeIn(FADE_MS)
        screenblur = true
    end
end

function PauseBlur.off(instant)
    if modifierIndex ~= nil then
        if GetExtraTimecycleModifierIndex() == modifierIndex then ClearExtraTimecycleModifier() end
        modifierIndex = nil
    end
    if screenblur then
        if instant then DisableScreenblurFade() else TriggerScreenblurFadeOut(FADE_MS) end
        screenblur = false
    end
    if postfx then
        if AnimpostfxIsRunning(POSTFX) then AnimpostfxStop(POSTFX) end
        postfx = false
    end
end

function PauseBlur.renew()
    if not wanted then return end
    if IsScreenblurFadeRunning() then DisableScreenblurFade() end
    TriggerScreenblurFadeIn(1.0)
    screenblur = true
    PauseBlur.on()
end

function PauseBlur.suspend(on, quiet)
    if suspended == (on == true) then return end
    suspended = on == true
    if suspended then PauseBlur.off(true) elseif not quiet then PauseBlur.on() end
end

function PauseBlur.state()
    return { modifier = modifierIndex ~= nil, screenblur = screenblur, postfx = postfx,
        extraIndex = GetExtraTimecycleModifierIndex() }
end

function PauseBlur.destroy()
    PauseBlur.off(true)
    if created then RemoveTimecycleModifier(MODIFIER); created = false end
end
