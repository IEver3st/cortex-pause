PauseLook = {}

local PREFIX = 'cortex-pause:'
local BUILT_IN = { map = true, character = true, server = true, store = true, help = true, settings = true, leave = true }
local OPENS = { map = true, settings = true, store = true, leave = true }
local SPECS = {
    pauseDesign = { config = 'design', default = 'cortex', choices = { cortex = true, leonida = true }, aliases = { tabbed = 'leonida' } },
    pauseMirror = { config = 'mirror', default = false },
    pauseBackdrop = { config = 'backdrop', default = 'blurred', choices = { blurred = true, sharp = true, dimmed = true } },
    pauseHideMoney = { config = 'hideMoney', default = false },
    pauseOpenOn = { config = 'openOn', default = 'menu', choices = { menu = true, map = true } },
    pauseAnim = { config = 'anim', default = 'map', choices = { off = true, map = true, tablet = true, phone = true, clipboard = true } },
}
local ORDER = { 'pauseDesign', 'pauseMirror', 'pauseBackdrop', 'pauseHideMoney', 'pauseOpenOn', 'pauseAnim' }

local values = {}
local actions = {}
local rowCache = nil

local function configured()
    return type(Config.Look) == 'table' and Config.Look or {}
end

local function normalizeChoice(spec, value)
    if type(value) ~= 'string' then return nil end
    if spec.aliases and spec.aliases[value] then value = spec.aliases[value] end
    return spec.choices[value] and value or nil
end

local function fallback(key)
    local spec = SPECS[key]
    local value = configured()[spec.config]
    if spec.choices then
        return normalizeChoice(spec, value) or spec.default
    end
    if type(value) == 'boolean' then return value end
    return spec.default
end

for _, key in ipairs(ORDER) do
    local stored = GetResourceKvpString(PREFIX .. key)
    if SPECS[key].choices then
        values[key] = normalizeChoice(SPECS[key], stored) or fallback(key)
    elseif stored == '1' or stored == '0' then
        values[key] = stored == '1'
    else
        values[key] = fallback(key)
    end
end

local function locked(key)
    return key == 'pauseDesign' and configured().lockDesign == true
end

function PauseLook.has(key)
    return SPECS[key] ~= nil
end

function PauseLook.get(key)
    if not SPECS[key] then return nil end
    if locked(key) then return fallback(key) end
    return values[key]
end

function PauseLook.leonida()
    return PauseLook.get('pauseDesign') == 'leonida'
end

local function text(value, max)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('^%s+', ''):gsub('%s+$', '')
    if value == '' or #value > max then return nil end
    return value
end

local function customRow(entry)
    local id = text(entry.id, 24)
    if not id or not id:match('^[%w_%-]+$') or BUILT_IN[id] then return nil end
    local label = text(entry.label, 28)
    if not label then return nil end
    local url = text(entry.url, 300)
    if url and not url:match('^https://') then url = nil end
    local command = text(entry.command, 120)
    local event = text(entry.event, 120)
    if not url and not command and not event then return nil end
    if not url then
        local args = type(entry.args) == 'table' and entry.args or {}
        actions[id] = function()
            if command then
                ExecuteCommand((command:gsub('^/', '')))
            else
                TriggerEvent(event, table.unpack(args))
            end
        end
    end
    return {
        id = id, label = label, custom = true, url = url,
        icon = text(entry.icon, 24), description = text(entry.description, 200),
    }
end

function PauseLook.rows()
    if rowCache then return rowCache end
    local rows, seen = {}, {}
    actions = {}
    local hasStore = type(Config.StoreUrl) == 'string' and Config.StoreUrl ~= ''
    for _, entry in ipairs(type(Config.Menu) == 'table' and Config.Menu or {}) do
        local row = nil
        if type(entry) == 'string' then
            if BUILT_IN[entry] and (entry ~= 'store' or hasStore) then
                row = { id = entry, label = Locale[entry] or entry }
            end
        elseif type(entry) == 'table' then
            row = customRow(entry)
        end
        if row and not seen[row.id] then
            seen[row.id] = true
            rows[#rows + 1] = row
        end
    end
    rowCache = rows
    return rows
end

function PauseLook.hasRow(id)
    for _, row in ipairs(PauseLook.rows()) do
        if row.id == id then return true end
    end
    return false
end

function PauseLook.action(id)
    PauseLook.rows()
    return actions[id]
end

function PauseLook.landing()
    if not PauseLook.leonida() then return nil end
    for _, row in ipairs(PauseLook.rows()) do
        if not OPENS[row.id] and not row.custom then return row.id end
    end
    return nil
end

function PauseLook.opensOnMap()
    return PauseLook.get('pauseOpenOn') == 'map' and PauseLook.hasRow('map')
end

function PauseLook.pedSide()
    local left = PauseLook.leonida()
    if PauseLook.get('pauseMirror') then left = not left end
    return left and -1.0 or 1.0
end

local function artPath(value)
    local path = text(value, 300)
    if not path then return nil end
    if path:match('^https://') then return path end
    if path:find('..', 1, true) or path:find(':', 1, true) or path:sub(1, 1) == '/' then return nil end
    return path
end

local function art()
    local source = Config.Art
    if type(source) == 'string' then source = { default = source } end
    if type(source) ~= 'table' then return nil end
    local out, any = {}, false
    for key, value in pairs(source) do
        local path = type(key) == 'string' and #key <= 24 and artPath(value)
        if path then
            out[key] = path
            any = true
        end
    end
    return any and out or nil
end

function PauseLook.state()
    return {
        design = PauseLook.get('pauseDesign'),
        mirror = PauseLook.get('pauseMirror') == true,
        backdrop = PauseLook.get('pauseBackdrop'),
        hideMoney = PauseLook.get('pauseHideMoney') == true,
        openOn = PauseLook.get('pauseOpenOn'),
        rows = PauseLook.rows(),
        art = art(),
        brand = PauseData.brand(),
    }
end

function PauseLook.push()
    SendNUIMessage({ action = 'pause:look', data = PauseLook.state() })
end

function PauseLook.glance()
    local character = PauseData.character()
    local place = PauseData.place()
    local hide = PauseLook.get('pauseHideMoney') == true
    return {
        name = character.name,
        cash = not hide and character.cash or nil,
        bank = not hide and character.bank or nil,
        bankBrand = character.bankBrand,
        hours = place.hours,
        minutes = place.minutes,
    }
end

function PauseLook.set(key, value)
    local spec = SPECS[key]
    if not spec or locked(key) then return false end
    if spec.choices then
        value = normalizeChoice(spec, value)
        if not value then return false end
        SetResourceKvp(PREFIX .. key, value)
    else
        if type(value) ~= 'boolean' then return false end
        SetResourceKvp(PREFIX .. key, value and '1' or '0')
    end
    values[key] = value
    PauseLook.push()
    TriggerEvent('cortex-pause:lookChanged', key, value)
    return true
end

function PauseLook.fields(into, shown, defaults)
    local function option(value, label) return { value = value, label = Locale[label] or value } end
    local specs = {
        pauseDesign = { type = 'select', options = { option('cortex', 'pause_design_cortex'), option('leonida', 'pause_design_leonida') } },
        pauseMirror = { type = 'toggle' },
        pauseBackdrop = { type = 'select', options = {
            option('blurred', 'pause_backdrop_blurred'), option('sharp', 'pause_backdrop_sharp'), option('dimmed', 'pause_backdrop_dimmed'),
        } },
        pauseHideMoney = { type = 'toggle' },
        pauseOpenOn = { type = 'select', options = { option('menu', 'pause_open_menu'), option('map', 'pause_open_map') } },
        pauseAnim = { type = 'select', options = {
            option('off', 'off'),
            option('map', 'pause_anim_map'),
            option('tablet', 'pause_anim_tablet'),
            option('phone', 'pause_anim_phone'),
            option('clipboard', 'pause_anim_clipboard'),
        } },
    }
    for _, key in ipairs(ORDER) do
        if not locked(key) and (key ~= 'pauseOpenOn' or PauseLook.hasRow('map')) then
            local name = key:gsub('^pause', 'pause_'):gsub('%u', function(letter) return '_' .. letter:lower() end):gsub('__', '_')
            local field = specs[key]
            field.key = key
            field.category = 'interface'
            field.label = Locale[name] or key
            field.description = Locale[name .. '_note']
            into[#into + 1] = field
            shown[key], defaults[key] = PauseLook.get(key), fallback(key)
        end
    end
end
