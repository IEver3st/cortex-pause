PauseStage = {}

local HEAD_BONE = 31086
local DISTANCE = 1.3
local MIN_DISTANCE = 0.8
local SIDE = 0.36
local FOV = 32.0
local PUSH_MS = 1600
local PUSH_FROM = 1.14
local PROBE_FLAGS = 1 | 2 | 16

local cam = nil
local yielding = nil
local startCam = nil
local token = 0
local allowed = function() return false end

local function clearance(ped, from, to)
    local probe = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, PROBE_FLAGS, ped, 7)
    local _, hit, at = GetShapeTestResult(probe)
    if hit == 1 then return #(at - from) end
    return #(to - from)
end

local function canStage(ped)
    return DoesEntityExist(ped) and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, true)
        and not IsPedRagdoll(ped) and not IsPedSwimming(ped) and not IsPedFalling(ped)
end

local function portraitCam(at, target, focus)
    local handle = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', at.x, at.y, at.z, 0.0, 0.0, 0.0, FOV, false, 0)
    PointCamAtCoord(handle, target.x, target.y, target.z)
    SetCamUseShallowDofMode(handle, true)
    SetCamNearDof(handle, focus - 0.4)
    SetCamFarDof(handle, focus + 0.6)
    SetCamDofStrength(handle, 1.0)
    return handle
end

function PauseStage.bind(predicate)
    allowed = predicate
end

function PauseStage.active()
    return cam ~= nil
end

function PauseStage.hide(leaving)
    if not cam then return end
    token = token + 1
    yielding = nil
    local ped = PlayerPedId()
    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(cam, false)
    if startCam then DestroyCam(startCam, false) end
    cam = nil
    startCam = nil
    if DoesEntityExist(ped) then TaskClearLookAt(ped) end
    PauseBlur.suspend(false, leaving)
end

function PauseStage.yield()
    if not cam then return end
    token = token + 1
    local mine = cam
    yielding = mine
    SetTimeout(3000, function()
        if cam == mine and yielding == mine then PauseStage.hide(true) end
    end)
end

AddEventHandler('cortex-multicharacter:client:cameraTaking', function()
    if cam and yielding == cam then PauseStage.hide(true) end
end)

function PauseStage.show(side)
    if cam and yielding == cam then PauseStage.hide(true) end
    if cam then return true end
    if not allowed() then return false end
    local ped = PlayerPedId()
    if not canStage(ped) then return false end
    local head = GetPedBoneCoords(ped, HEAD_BONE, 0.0, 0.0, 0.0)
    local forward = GetEntityForwardVector(ped)
    local right = vector3(forward.y, -forward.x, 0.0)
    local lift = vector3(0.0, 0.0, 0.03)
    local distance = math.min(DISTANCE, clearance(ped, head + lift, head + lift + forward * DISTANCE) - 0.15)
    if distance < MIN_DISTANCE then return false end
    local eye = head + lift + forward * distance
    local target = head + right * ((side or 1.0) * SIDE * distance / DISTANCE) - vector3(0.0, 0.0, 0.08)
    local from = head + lift + forward * (distance * PUSH_FROM)
    startCam = portraitCam(from, target, distance * PUSH_FROM)
    cam = portraitCam(eye, target, distance)
    SetCamActive(startCam, true)
    RenderScriptCams(true, false, 0, true, true)
    SetCamActiveWithInterp(cam, startCam, PUSH_MS, 1, 1)
    TaskLookAtCoord(ped, eye.x, eye.y, eye.z, -1, 0, 2)
    PauseBlur.suspend(true)
    token = token + 1
    local mine = token
    CreateThread(function()
        while cam and token == mine do
            if not allowed() then
                PauseStage.hide(true)
                return
            end
            SetUseHiDof()
            Wait(0)
        end
    end)
    return true
end
