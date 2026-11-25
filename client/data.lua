PauseData = {}

local WEATHER_LABELS = {
    CLEAR = 'Clear', EXTRASUNNY = 'Sunny', CLOUDS = 'Cloudy', OVERCAST = 'Overcast', RAIN = 'Rain',
    CLEARING = 'Clearing', THUNDER = 'Thunderstorm', SMOG = 'Smog', FOGGY = 'Fog', XMAS = 'Snow',
    SNOW = 'Snow', SNOWLIGHT = 'Light snow', BLIZZARD = 'Blizzard', HALLOWEEN = 'Stormy', NEUTRAL = 'Hazy',
    RAIN_HALLOWEEN = 'Storm', SNOW_HALLOWEEN = 'Snowstorm',
}

local WEATHER_ICONS = {
    CLEAR = 'sun', EXTRASUNNY = 'sun', CLOUDS = 'cloud', OVERCAST = 'cloud', RAIN = 'rain', CLEARING = 'rain',
    THUNDER = 'storm', SMOG = 'fog', FOGGY = 'fog', XMAS = 'snow', SNOW = 'snow', SNOWLIGHT = 'snow',
    BLIZZARD = 'snow', HALLOWEEN = 'storm', NEUTRAL = 'fog', RAIN_HALLOWEEN = 'storm', SNOW_HALLOWEEN = 'snow',
}

local DAYS = { [0] = 'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday' }

local weatherHashes = {}
for name in pairs(WEATHER_LABELS) do weatherHashes[GetHashKey(name)] = name end

local bankBrand = nil
local headshot = nil

local function started(resource)
    return GetResourceState(resource) == 'started'
end

local function playerData()
    if not started('qbx_core') then return nil end
    local ok, data = pcall(function() return exports.qbx_core:GetPlayerData() end)
    return ok and type(data) == 'table' and data or nil
end

local function currentWeather()
    if started('cortex-weather') then
        local ok, current = pcall(function() return exports['cortex-weather']:getCurrentWeather() end)
        if ok and type(current) == 'table' and type(current.weather) == 'string' then
            return current.weather:upper()
        end
    end
    return weatherHashes[GetPrevWeatherTypeHashName()] or 'CLEAR'
end

function PauseData.zoneLabel(x, y, z)
    local label = GetLabelText(GetNameOfZone(x, y, z or 0.0))
    if not label or label == 'NULL' or label == '' then return 'San Andreas' end
    return label
end

function PauseData.streetLabel(x, y, z)
    local street, crossing = GetStreetNameAtCoord(x, y, z or 0.0)
    local name = GetStreetNameFromHashKey(street)
    local cross = crossing ~= 0 and GetStreetNameFromHashKey(crossing) or nil
    if cross and cross ~= '' and cross ~= name then return name .. ' & ' .. cross end
    return name ~= '' and name or nil
end

function PauseData.distanceLabel(metres)
    local miles = metres / 1609.344
    if miles < 0.1 then return ('%d ft'):format(math.floor(metres * 3.28084 / 10 + 0.5) * 10) end
    return ('%.1f mi'):format(miles)
end

function PauseData.place()
    local coords = GetEntityCoords(PlayerPedId())
    local weather = currentWeather()
    return {
        zone = PauseData.zoneLabel(coords.x, coords.y, coords.z),
        street = PauseData.streetLabel(coords.x, coords.y, coords.z),
        hours = GetClockHours(),
        minutes = GetClockMinutes(),
        day = DAYS[GetClockDayOfWeek()] or '',
        weather = WEATHER_LABELS[weather] or 'Clear',
        weatherIcon = WEATHER_ICONS[weather] or 'sun',
    }
end

local function licences(metadata)
    local list = {}
    if type(metadata) ~= 'table' or type(metadata.licences) ~= 'table' then return list end
    for name, held in pairs(metadata.licences) do
        if held then list[#list + 1] = (tostring(name):gsub('_', ' ')) end
    end
    table.sort(list)
    return list
end

function PauseData.character()
    local data = playerData()
    if not data then
        return { name = GetPlayerName(PlayerId()), cash = nil, bank = nil, bankBrand = bankBrand }
    end
    local info = type(data.charinfo) == 'table' and data.charinfo or {}
    local job = type(data.job) == 'table' and data.job or {}
    local gang = type(data.gang) == 'table' and data.gang or {}
    local money = type(data.money) == 'table' and data.money or {}
    local grade = type(job.grade) == 'table' and job.grade.name or nil
    local name = ('%s %s'):format(info.firstname or '', info.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
    return {
        name = name ~= '' and name or GetPlayerName(PlayerId()),
        citizenid = data.citizenid,
        born = info.birthdate,
        nationality = info.nationality,
        phone = info.phone,
        job = job.label,
        grade = grade,
        onduty = job.onduty == true,
        gang = gang.name ~= 'none' and gang.label or nil,
        cash = tonumber(money.cash),
        bank = tonumber(money.bank),
        bankBrand = bankBrand,
        licences = licences(data.metadata),
        portrait = headshot and headshot.url or nil,
    }
end

function PauseData.brand()
    local brand = Config.Brand or {}
    local name = brand.name or GlobalState.cortexPauseServerName or ''
    if name == '' then name = 'Los Santos' end
    return {
        image = type(brand.image) == 'string' and brand.image or nil,
        monogram = tostring(brand.monogram or 'CX'):sub(1, 3):upper(),
        name = name:gsub('%^%d', ''):sub(1, 40),
        color = type(brand.color) == 'string' and brand.color or nil,
    }
end

function PauseData.requestHeadshot(onReady)
    if headshot then
        if headshot.url then onReady(headshot.url) end
        return
    end
    local ped = PlayerPedId()
    local handle = RegisterPedheadshotTransparent(ped)
    headshot = { handle = handle }
    CreateThread(function()
        local deadline = GetGameTimer() + 4000
        while headshot and headshot.handle == handle and GetGameTimer() < deadline do
            if IsPedheadshotValid(handle) and IsPedheadshotReady(handle) then
                local txd = GetPedheadshotTxdString(handle)
                headshot.url = ('https://nui-img/%s/%s'):format(txd, txd)
                onReady(headshot.url)
                return
            end
            Wait(50)
        end
    end)
end

function PauseData.releaseHeadshot()
    if headshot and headshot.handle then UnregisterPedheadshot(headshot.handle) end
    headshot = nil
end

local function cleanBrand(input)
    if type(input) ~= 'table' or type(input.id) ~= 'string' or not input.id:match('^[%w_%-]+$') then return nil end
    local function text(value, max)
        return type(value) == 'string' and value ~= '' and #value <= max and value or nil
    end
    return { id = input.id, label = text(input.label, 32), colour = text(input.colour, 7),
        trim = text(input.trim, 7), icon = text(input.icon, 160) }
end

RegisterNetEvent('cortex-hud:client:bank', function(brand)
    bankBrand = cleanBrand(brand)
end)
