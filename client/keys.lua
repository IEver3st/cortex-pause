PauseKeys = {}

local PANE = 148
local FIVEM = 1279515836
local ROWS_MENU = 150
local CATEGORY_MENU = 149
local LIST = '_level0.TIMELINE.currentPage.bindingList'
local DATA = LIST .. '.model.viewList.0.dataList'
local ARMED, LABEL, PRIMARY, SECONDARY = 3, 6, 7, 8
local UP, DOWN, ACCEPT, CANCEL, DECLINE, DELETE = 188, 187, 201, 202, 203, 214
local CHUNK, NARROW = 60, 20
local STREAM_MAX = 80000
local MAX_ROWS = 600
local MAX_CATEGORIES = 24
local ENTER_WAIT = 450
local FILL_WAIT = 250
local ARM_WAIT = 700
local DISARM_WAIT = 600
local POLL = 60
local LISTEN_TIMEOUT = 20000
local STORE = 'keys:rows'
local READBACK_WAIT = 500
local CLEAR_WAIT = 800
local CLEAR_TRIES = 2
local BATCH = 6
local HASHED = 0x80000000
local UNBOUND = 'b_995'
local GAME = {
    { 32, 'forward' }, { 33, 'backward' }, { 34, 'left' }, { 35, 'right' }, { 21, 'sprint' }, { 22, 'jump' },
    { 23, 'enter' }, { 36, 'stealth' }, { 44, 'cover' }, { 45, 'reload' }, { 24, 'attack' }, { 25, 'aim' },
    { 37, 'weapon_wheel' }, { 140, 'melee' }, { 26, 'look_behind' }, { 0, 'camera' }, { 27, 'phone' },
    { 19, 'character_wheel' }, { 20, 'player_list' }, { 51, 'context' }, { 47, 'detonate' },
    { 71, 'accelerate' }, { 72, 'brake' }, { 76, 'handbrake' }, { 75, 'exit' }, { 86, 'horn' }, { 74, 'headlights' },
    { 73, 'vehicle_duck' }, { 80, 'cinematic' }, { 85, 'radio_wheel' }, { 81, 'radio_next' }, { 82, 'radio_previous' },
    { 244, 'interaction' }, { 245, 'chat' }, { 246, 'team_chat' }, { 249, 'talk' }, { 199, 'pause' },
}

local stamp = function() return nil end
local cache = nil
local dirty = true
local level = nil
local batch = BATCH
local keeping = false
local listen = nil
local busy = false
local serial = 0
local stopAt = 0
local current = nil
local active = 0
local jobs = {}
local loading = false
local epoch = 0
local armTook = nil
local loadTook = nil
local warming = false
local tail = nil

local function halted()
    return current ~= nil and current <= stopAt
end

local function waiting()
    local count = active
    for _ in pairs(jobs) do count = count + 1 end
    return count
end

local function emit(action, data)
    local mark = stamp()
    if not mark then return end
    data = data or {}
    data.generation = mark
    SendNUIMessage({ action = action, data = data })
end

local function keep(on)
    if keeping == on then return end
    keeping = on
    SetNuiFocusKeepInput(on)
end

local function pieces(d, head, from, size, count)
    local calls = {}
    for index = 1, count do
        local call = { table.unpack(head) }
        call[#call + 1] = from + (index - 1) * size
        call[#call + 1] = size
        calls[index] = call
    end
    if count > 1 then
        local got = d.fetchMany(calls)
        if got then return got end
        batch = 1
    end
    local out = {}
    for index = 1, count do
        local part = d.fetch(false, table.unpack(calls[index]))
        if not part then break end
        out[index] = part
    end
    return out
end

local function text(d, head, single, force)
    local parts, from = {}, 0
    while from < STREAM_MAX do
        if not force and halted() then return nil end
        local got = pieces(d, head, from, CHUNK, single and 1 or batch)
        if #got == 0 then
            if from == 0 then return nil end
            break
        end
        local ended = false
        for _, part in ipairs(got) do
            if #part > CHUNK then
                local fine = pieces(d, head, from, NARROW, CHUNK // NARROW)
                if #fine == 0 then return nil end
                part = table.concat(fine)
            end
            parts[#parts + 1] = part
            local length = utf8.len(part)
            if not length or length < CHUNK then
                ended = true
                break
            end
            from = from + CHUNK
        end
        if ended then break end
    end
    return table.concat(parts)
end

local function lines(whole)
    if not whole then return nil end
    local out = {}
    for line in whole:gmatch('(.-)\n') do out[#out + 1] = line end
    return out
end

local function cell(d, row, field, force)
    return text(d, { 'cg', ('%s.%d.%d'):format(DATA, row, field) }, true, force)
end

local function total(d)
    local value = tonumber(d.fetch(false, 'cg', DATA .. '.length', 0, 8) or '')
    return value and math.tointeger(value) or nil
end

local function button(token)
    local hex = token and token:match('^~INPUT_(%x+)~$')
    local hash = hex and tonumber(hex, 16)
    if not hash then return nil end
    local ok, value = pcall(GetControlInstructionalButton, 2, hash | HASHED, true)
    if not ok or type(value) ~= 'string' or value == '' then return nil end
    return value
end

local function resolve(item)
    item.button = button(item.token)
    item.alt = button(item.second)
end

local function entry(row, label, primary, secondary)
    local plain = (label or ''):gsub('<[^>]->', '')
    local source, name = plain:match('^%((.-)%)%s*(.*)$')
    local item = {
        row = row,
        plain = plain,
        label = name and name ~= '' and name or plain,
        source = source,
        token = primary ~= nil and primary ~= '' and primary or nil,
        second = secondary ~= nil and secondary ~= '' and secondary or nil,
    }
    resolve(item)
    return item
end

local function read(d)
    local count = total(d)
    if not count or count < 1 or count > MAX_ROWS then return nil end
    local rows = {}
    local labels = lines(text(d, { 'cj', DATA, LABEL }))
    local primary = labels and #labels == count and lines(text(d, { 'cj', DATA, PRIMARY }))
    local secondary = primary and #primary == count and lines(text(d, { 'cj', DATA, SECONDARY }))
    if secondary and #secondary == count then
        for index = 1, count do rows[index] = entry(index - 1, labels[index], primary[index], secondary[index]) end
    else
        for row = 0, count - 1 do
            if not d.alive() then return nil end
            local label = cell(d, row, LABEL)
            if not label then return nil end
            rows[row + 1] = entry(row, label, cell(d, row, PRIMARY), cell(d, row, SECONDARY))
        end
    end
    return { rows = rows, total = count }
end

local function refresh(d, item, force)
    local primary = cell(d, item.row, PRIMARY, force)
    if primary == nil then return false end
    local secondary = cell(d, item.row, SECONDARY, force)
    if secondary == nil then return false end
    item.token = primary ~= '' and primary or nil
    item.second = secondary ~= '' and secondary or nil
    resolve(item)
    return true
end

local function armed(d, row)
    return d.fetch(false, 'cg', ('%s.%d.%d'):format(DATA, row, ARMED), 0, 4)
end

local function nudge(d)
    if not d.press(DOWN) or not d.press(UP) then return nil end
    local _, item = d.spot()
    return item
end

local function menuAt(d)
    if not d.press(DOWN) or not d.press(UP) then return nil end
    return d.spot()
end

local function lost(d)
    level = nil
    d.place(nil)
    return false
end

local function inside(d, fresh)
    if not d.open() or not d.attach() then return false end
    local menu, spot
    if d.where() == 'keys' then
        menu, spot = menuAt(d)
        if not menu then return false end
        if menu ~= ROWS_MENU and menu ~= CATEGORY_MENU then
            if spot ~= PANE then
                d.close()
                return false
            end
            d.place('list')
        end
    end
    if d.where() ~= 'keys' then
        level = nil
        if not d.toEntry(PANE) or not d.press(ACCEPT) then return false end
        d.place('keys')
        Wait(ENTER_WAIT)
        menu = CATEGORY_MENU
    end
    if menu == ROWS_MENU then
        if not fresh then
            level = 'rows'
            return true
        end
        if not d.press(CANCEL) then return false end
        Wait(FILL_WAIT)
    end
    level = 'categories'
    local item = nudge(d)
    local tries = 0
    while item and item ~= FIVEM and tries < MAX_CATEGORIES do
        if not d.press(UP) then return false end
        local _
        _, item = d.spot()
        tries = tries + 1
    end
    if item ~= FIVEM then return lost(d) end
    Wait(FILL_WAIT)
    if not d.press(ACCEPT) then return false end
    Wait(ENTER_WAIT)
    if menuAt(d) ~= ROWS_MENU then return lost(d) end
    level = 'rows'
    return d.alive()
end

local function select(d, row, count)
    if row < 0 or row >= count then return false end
    if count == 1 then
        d.send('cc1', LIST, 'SET_HIGHLIGHT', 0)
        Wait(0)
        if not d.press(DOWN) then return false end
        local menu, item = d.spot()
        return menu == ROWS_MENU and item == 0
    end
    local from, control, back = row - 1, DOWN, UP
    if row == 0 then from, control, back = 1, UP, DOWN end
    d.send('cc1', LIST, 'SET_HIGHLIGHT', from)
    Wait(0)
    if not d.press(control) then return false end
    local menu, item = d.spot()
    if menu == ROWS_MENU and item == row then return true end
    if not d.press(back) or not d.press(control) then return false end
    menu, item = d.spot()
    return menu == ROWS_MENU and item == row
end

local function matches(d, item)
    if total(d) ~= cache.total then return false end
    local label = cell(d, item.row, LABEL)
    if not label or label:gsub('<[^>]->', '') ~= item.plain then return false end
    local primary = cell(d, item.row, PRIMARY)
    return primary ~= nil and (primary ~= '' and primary or nil) == item.token
end

local function holds(item)
    return item.token ~= nil and item.button ~= UNBOUND
end

local function packed(item)
    local bound = holds(item)
    local alt = item.second and item.second ~= item.token and item.alt ~= UNBOUND and item.alt or nil
    return { id = item.row, label = item.label, source = item.source, button = bound and item.button or nil, bound = bound, alt = alt }
end

local function payload()
    local rows, game = {}, {}
    for index, item in ipairs(cache.rows) do
        resolve(item)
        rows[index] = packed(item)
    end
    for _, control in ipairs(GAME) do
        local ok, value = pcall(GetControlInstructionalButton, 0, control[1], true)
        if ok and type(value) == 'string' and value ~= '' and value ~= UNBOUND then game[#game + 1] = { name = control[2], button = value } end
    end
    return { rows = rows, game = game }
end

local function remember()
    local rows = {}
    for index, item in ipairs(cache.rows) do rows[index] = { item.plain, item.token or '', item.second or '' } end
    SetResourceKvp(STORE, json.encode(rows))
end

local function recall()
    local raw = GetResourceKvpString(STORE)
    if not raw then return nil end
    local ok, rows = pcall(json.decode, raw)
    if not ok or type(rows) ~= 'table' or #rows == 0 or #rows > MAX_ROWS then return nil end
    local out = {}
    for index, row in ipairs(rows) do
        if type(row) ~= 'table' or type(row[1]) ~= 'string' or type(row[2]) ~= 'string' or type(row[3]) ~= 'string' then return nil end
        out[index] = entry(index - 1, row[1], row[2], row[3])
    end
    return { rows = out, total = #out }
end

local function load(d)
    if halted() then return false end
    local started = GetGameTimer()
    batch = BATCH
    if not inside(d, true) then return false end
    local fresh = read(d)
    if not fresh then return false end
    cache, dirty = fresh, false
    loadTook = GetGameTimer() - started
    emit('keys:list', payload())
    remember()
    return true
end

local function ready(d, id)
    if halted() then return nil, 'cancelled' end
    if dirty or not cache then
        load(d)
        return nil, halted() and 'cancelled' or 'stale'
    end
    local item = cache.rows[id + 1]
    if not item then return nil, 'missing' end
    local quick = level == 'rows' and d.where() == 'keys' and d.alive() and not d.warned()
    if not (quick and select(d, item.row, cache.total)) then
        if halted() then return nil, 'cancelled' end
        if not inside(d, false) then return nil, halted() and 'cancelled' or 'failed' end
        if d.warned() then return nil, 'failed' end
        if halted() then return nil, 'cancelled' end
        if not select(d, item.row, cache.total) then return nil, halted() and 'cancelled' or 'failed' end
        quick = false
    end
    armTook = { quick = quick }
    if not matches(d, item) then
        if halted() then return nil, 'cancelled' end
        dirty = true
        load(d)
        return nil, halted() and 'cancelled' or 'stale'
    end
    return item
end

local function calm(d)
    local deadline = GetGameTimer() + DISARM_WAIT
    while d.warned() and GetGameTimer() < deadline and d.alive() do Wait(POLL) end
    return not d.warned()
end

local function disarm(d, row)
    for _ = 1, 3 do
        if d.warned() then
            d.press(DECLINE, true)
            calm(d)
        end
        local flag = armed(d, row)
        if flag == '0' and not d.warned() then return true end
        if flag == '1' then
            d.press(CANCEL, true)
            local deadline = GetGameTimer() + DISARM_WAIT
            while armed(d, row) ~= '0' and GetGameTimer() < deadline and d.alive() do Wait(POLL) end
        end
    end
    return armed(d, row) == '0' and not d.warned()
end

local function settle(d)
    if not d.alive() or d.warned() then return end
    local started = GetGameTimer()
    warming = true
    local ok, menu, item = pcall(menuAt, d)
    local fixed = false
    if ok and menu == CATEGORY_MENU and item == FIVEM and d.press(ACCEPT) then
        Wait(ENTER_WAIT)
        level = 'rows'
        fixed = 'quick'
    elseif not ok or menu ~= ROWS_MENU then
        level = nil
        fixed = pcall(inside, d, false)
    end
    warming = false
    tail = { menu = ok and menu or false, fixed = fixed, took = GetGameTimer() - started }
end

local function abandon(d, id, token)
    emit('keys:idle', { id = id, token = token, reason = 'failed' })
    d.modal(true)
    d.close()
end

local function bind(d, id, token)
    local started = GetGameTimer()
    local item, reason = ready(d, id)
    local took = armTook or {}
    took.ready = GetGameTimer() - started
    if not item or halted() then
        emit('keys:idle', { id = id, token = token, reason = (item or halted()) and 'cancelled' or reason })
        return
    end
    if not d.press(ACCEPT) then
        emit('keys:idle', { id = id, token = token, reason = halted() and 'cancelled' or 'failed' })
        return
    end
    local deadline = GetGameTimer() + ARM_WAIT
    local flag = armed(d, item.row)
    while flag ~= '1' and GetGameTimer() < deadline and d.alive() do
        Wait(0)
        flag = armed(d, item.row)
    end
    local stopped = halted()
    if flag ~= '1' or stopped then
        if flag ~= '0' and not disarm(d, item.row) then return abandon(d, id, token) end
        emit('keys:idle', { id = id, token = token, reason = stopped and 'cancelled' or 'failed' })
        return
    end
    local mine = { id = id, token = token, cancel = false, since = GetGameTimer(), dead = false }
    local before = item.button
    listen = mine
    d.modal(true)
    d.idle(true)
    keep(true)
    took.total = GetGameTimer() - started
    armTook = took
    emit('keys:armed', { id = id, token = token })
    local outcome
    while not outcome do
        Wait(POLL)
        local state = armed(d, item.row)
        if mine.dead or not d.alive() then
            outcome = 'closed'
        elseif d.warned() then
            outcome = 'refused'
        elseif state == '0' then
            outcome = 'captured'
        elseif mine.cancel then
            outcome = 'cancelled'
        elseif GetGameTimer() - mine.since > LISTEN_TIMEOUT then
            outcome = 'timeout'
        end
    end
    keep(false)
    d.idle(false)
    if listen == mine then listen = nil end
    if outcome == 'closed' then
        dirty = true
        if not mine.dead then emit('keys:idle', { id = id, token = token, reason = 'closed' }) end
        return
    end
    if outcome ~= 'captured' and not disarm(d, item.row) then return abandon(d, id, token) end
    d.modal(false)
    local stop = GetGameTimer() + READBACK_WAIT
    local fresh = false
    repeat
        Wait(0)
        fresh = refresh(d, item, true)
        if not fresh then break end
    until item.button ~= before or outcome ~= 'captured' or GetGameTimer() >= stop
    if outcome == 'captured' and not fresh then
        dirty = true
        local reloaded = not halted() and d.alive() and load(d)
        emit('keys:idle', { id = id, token = token, reason = reloaded and 'stale' or (halted() and 'cancelled' or 'failed') })
        return
    end
    if outcome == 'captured' and (item.button ~= before or not mine.cancel) then
        emit('keys:bound', { id = id, token = token, row = packed(item), changed = item.button ~= before })
    else
        emit('keys:idle', { id = id, token = token, reason = outcome == 'captured' and 'cancelled' or outcome, row = packed(item) })
    end
    settle(d)
end

local function clear(d, ids)
    busy = true
    local result = 'done'
    local suspect = false
    for index, id in ipairs(ids) do
        if halted() then
            result = 'cancelled'
            break
        end
        local item, reason = ready(d, id)
        if reason == 'stale' then
            result = 'stale'
            break
        end
        local done = false
        if item and not holds(item) then
            done = true
        elseif item then
            local key = item.button
            local pressed, fresh = false, true
            for attempt = 1, CLEAR_TRIES do
                if halted() or not d.press(DELETE, true) then break end
                pressed = true
                local deadline = GetGameTimer() + CLEAR_WAIT
                repeat
                    Wait(POLL)
                    fresh = refresh(d, item, true)
                until not holds(item) or GetGameTimer() >= deadline or not d.alive() or halted()
                if not holds(item) or halted() or not d.alive() or attempt == CLEAR_TRIES then break end
                if not select(d, item.row, cache.total) then break end
            end
            done = not holds(item) and not (item.second and item.second ~= item.token and item.alt == key)
            if pressed and holds(item) and (halted() or not d.alive() or not fresh) then suspect = true end
        end
        if not done then result = halted() and 'cancelled' or 'failed' end
        emit('keys:cleared', { id = id, ok = done, row = item and packed(item) or nil, left = #ids - index })
    end
    if suspect then dirty = true end
    busy = false
    emit('keys:idle', { reason = result })
    if dirty and not halted() and d.alive() then load(d) end
end

local function run(job)
    serial = serial + 1
    local mine = serial
    local wrapper
    wrapper = function(d)
        jobs[wrapper] = nil
        active = active + 1
        current = mine
        local ok, err = pcall(job, d)
        current = nil
        active = math.max(0, active - 1)
        if not ok then
            busy, listen = false, nil
            keep(false)
            d.idle(false)
            emit('keys:idle', { reason = 'failed' })
            d.modal(true)
            d.close()
            error(err, 0)
        end
    end
    jobs[wrapper] = true
    local queued = PauseGame.task(wrapper)
    if not queued then jobs[wrapper] = nil end
    return queued
end

PauseGame.guest({
    shut = function(teardown)
        level = nil
        keeping = false
        SetNuiFocusKeepInput(false)
        if listen then
            listen.dead = true
            emit('keys:idle', { id = listen.id, token = listen.token, reason = 'closed' })
            listen = nil
        end
        if not teardown then return end
        stopAt = serial
        epoch = epoch + 1
        loading = false
        warming = false
        for job in pairs(jobs) do
            if not PauseGame.queued(job) then jobs[job] = nil end
        end
        if busy then emit('keys:idle', { reason = 'closed' }) end
        busy = false
    end,
    leave = function(d)
        level = nil
        for _ = 1, 3 do
            if not d.press(DOWN) or not d.press(UP) then return nil end
            local menu, item = d.spot()
            if menu ~= ROWS_MENU and menu ~= CATEGORY_MENU then return item == PANE and PANE or nil end
            if not d.press(CANCEL) then return nil end
            Wait(FILL_WAIT)
        end
        return nil
    end,
})

function PauseKeys.bind(mark)
    stamp = mark
end

function PauseKeys.open()
    if cache and not dirty then
        emit('keys:list', payload())
        if level ~= 'rows' and not warming then
            warming = run(function(d)
                pcall(inside, d, false)
                warming = false
            end) == true
        end
        return true
    end
    if not cache then
        cache = recall()
        dirty = true
    end
    if cache then
        local known = payload()
        known.checking = true
        emit('keys:list', known)
    end
    if loading then return true end
    loading = true
    local mine = epoch
    local queued = run(function(d)
        local ok, done = pcall(load, d)
        if mine == epoch or not loading then
            loading = false
            if not (ok and done) then emit('keys:list', { failed = true }) end
        end
        if not ok then error(done, 0) end
    end)
    if not queued then loading = false end
    return queued
end

function PauseKeys.rebind(id, token)
    if math.type(id) ~= 'integer' then return false end
    if waiting() > (warming and 1 or 0) or listen or busy then return false, 'busy' end
    return run(function(d) bind(d, id, token) end)
end

function PauseKeys.clear(ids)
    if type(ids) ~= 'table' or waiting() > (warming and 1 or 0) or listen or busy then return false end
    local list = {}
    for _, id in ipairs(ids) do
        local value = math.tointeger(id)
        if value and #list < MAX_ROWS then list[#list + 1] = value end
    end
    if #list == 0 then return false end
    return run(function(d) clear(d, list) end)
end

function PauseKeys.cancel()
    stopAt = serial
    if listen then
        listen.cancel = true
        keep(false)
    end
end

function PauseKeys.keeping()
    return keeping
end

function PauseKeys.release()
    keeping = false
    SetNuiFocusKeepInput(false)
end

function PauseKeys.stale()
    dirty = true
end

AddEventHandler('onClientResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then dirty = true end
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then dirty = true end
end)

PauseKeys.debug = {
    state = function()
        local sum, bound = 0, 0
        for _, item in ipairs(cache and cache.rows or {}) do
            local line = item.plain .. '|' .. (item.token or '') .. '|' .. (item.button or '')
            for index = 1, #line do sum = (sum * 31 + line:byte(index)) % 2147483647 end
            if holds(item) then bound = bound + 1 end
        end
        return { rows = cache and cache.total or 0, dirty = dirty, level = level, batch = batch, keeping = keeping,
            listening = listen and listen.id or false, busy = busy, pending = waiting(), digest = sum, bound = bound,
            armTook = armTook, loadTook = loadTook, tail = tail }
    end,
    batch = function(size) batch = size end,
    rows = function(from, to)
        local out = {}
        for index = from, math.min(to, cache and #cache.rows or 0) do out[#out + 1] = cache.rows[index] end
        return out
    end,
    payload = function() return cache and payload() or nil end,
}
