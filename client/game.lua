PauseGame = {}

local MENU = GetHashKey('FE_MENU_VERSION_LANDING_MENU')
local UP, DOWN, LEFT, RIGHT, ACCEPT, CANCEL, DECLINE = 188, 187, 189, 190, 201, 202, 203
local EVENT = { [UP] = 8, [DOWN] = 9, [LEFT] = 10, [RIGHT] = 11 }
local DEPTH = { [ACCEPT] = 1, [CANCEL] = -1 }
local LIST = { 0, 1, 148, 3, 4, 5, 6, 7, 8, 9 }
local GROUP = 2
local PRESS_FRAMES = 2
local PRESS_GAP = 90
local TURN_GAP = 240
local PRESS_SETTLE_FRAMES = 3
local SETTLE = 350
local READY_TIMEOUT = 4000
local ENTER_WAIT = 200
local GLANCE_WAIT = 500
local INTERFACE = '_global.com.rockstargames.ui.game.GameInterface'
local PAUSE_TYPE = 6
local DIRECT_TRIES = 3
local CLOSE_TIMEOUT = 1200
local OPEN_DELAY = 80
local VALUE_WAIT = 260
local CONFIRM_WAIT = 600
local WARNING_WAIT = 450
local APPLY_WAIT = 4000
local REVERT_WAIT = 150
local SYNC_SEQ = 0x7fffffff
local ESCAPE_TIMEOUT = 1500
local ABANDON_TIMEOUT = 1500
local ECHO_WINDOW = 180
local MAX_LIST = 16
local MAX_ITEMS = 44
local MAX_PRESSES = 48
local MISSING = -999
local READER = 'cortex_pause_reader'
local READER_WAIT = 2500
local READER_TRIES = 2
local RETURN_WAIT = 400
local WIDE, NARROW, LINE_MAX = 60, 20, 480
local MAX_ROWS = 64
local SCAN_BATCH = 6
local MAX_STEP = 8
local ROW_TEXT, ROW_LEVEL = 1, 2
local MEMORY_PANE = 6
local APPLY_ALERT = 1993207683
local KEEP_ALERT = -475703709
local NOTICE_ALERT = 2055607490
local NOTICE_WAIT = 150
local RESTART_ALERT = 635308749
local RESTART_WAIT = 30000
local HUSH_SCENE = 'MUTES_FRONTEND_SCENE'
local HUSH_LINGER = 500

local rows = {}
local queue = {}
local order = {}
local wanted = false
local opened = false
local working = false
local running = false
local where = nil
local listAt = nil
local itemAt = nil
local pending = nil
local lastControl = nil
local lastAt = 0
local warmToken = 0
local calibrating = false
local recent = {}
local held = function() return false end
local inSettings = function() return false end
local kept = function() return false end
local guarded = {}
local claimed = {}
local fenced = {}
local scans = {}
local survey = {}
local retried = {}
local toggle = nil
local words = nil
local sources, lists = {}, {}
local memory = nil
local reader = nil
local attached = false
local consent = false
local asking = nil
local displayItems = {}
local preview = nil
local restarts = {}
local misses = 0
local watcher = function() end
local report
local begin
local tasks = {}
local idle = false
local modal = false
local guest = nil
local driver
local hushed = false

local function yes(value)
    return value == true or value == 1
end

local function selection()
    local _, item = GetPauseMenuSelection()
    return item
end

local function ours()
    return yes(IsPauseMenuActive()) and GetCurrentFrontendMenuVersion() == MENU
end

local escape

local function unhush()
    if not hushed then return end
    hushed = false
    StopAudioScene(HUSH_SCENE)
end

local function hush()
    if hushed then return end
    hushed = true
    StartAudioScene(HUSH_SCENE)
    CreateThread(function()
        local quietUntil = GetGameTimer() + HUSH_LINGER
        while hushed do
            local now = GetGameTimer()
            if opened or ours() then quietUntil = now + HUSH_LINGER
            elseif now >= quietUntil then unhush() end
            Wait(50)
        end
    end)
end

local function shut(teardown)
    local stuck = opened and (calibrating or modal)
    if opened and yes(IsPauseMenuActive()) then SetFrontendActive(false) end
    opened, where, listAt, itemAt, pending, calibrating, attached = false, nil, nil, nil, nil, false, false
    modal = false
    if guest then guest.shut(teardown == true) end
    if stuck then escape() end
end

function PauseGame.frame()
    local press = pending
    if not press then return end
    recent[press.control] = GetGameTimer()
    EnableControlAction(GROUP, press.control, true)
    if press.fresh then
        SetControlNormal(GROUP, press.control, 1.0)
        press.fresh = false
    end
    press.frames = press.frames - 1
    if press.frames <= 0 then pending = nil end
end

escape = function()
    CreateThread(function()
        local started, nextPress = GetGameTimer(), 0
        while not opened and ours() and GetGameTimer() - started < ESCAPE_TIMEOUT do
            if not pending and GetGameTimer() >= nextPress then
                pending = { control = CANCEL, frames = PRESS_FRAMES, fresh = true }
                nextPress = GetGameTimer() + TURN_GAP
            end
            if not held() then PauseGame.frame() end
            SetFrontendActive(false)
            Wait(0)
        end
        if not opened then pending = nil end
    end)
end

local function alert()
    return Citizen.InvokeNative(0x81DF9ABA6C83DFF9, Citizen.ResultAsInteger())
end

local function whisper(control)
    if yes(IsWarningMessageActive()) then return false end
    local method, value = 'SET_INPUT_EVENT', EVENT[control]
    if not value then method, value = 'MENU_SHIFT_DEPTH', DEPTH[control] end
    if not value or not begin(method, value) then return false end
    EndScaleformMovieMethod()
    return true
end

local function press(control, aloud, navigate)
    if not opened then return false end
    if control == ACCEPT and not consent and yes(IsWarningMessageActive()) then return false end
    if not navigate and control ~= lastControl then
        local rest = TURN_GAP - (GetGameTimer() - lastAt)
        if rest > 0 then Wait(rest) end
        if not opened then return false end
    end
    local started = GetGameTimer()
    local physical = aloud or not whisper(control)
    if physical then
        pending = { control = control, frames = PRESS_FRAMES, fresh = true }
        while pending and GetGameTimer() - started < 500 do
            if not held() then PauseGame.frame() end
            Wait(0)
        end
        pending = nil
    else
        for _ = 1, PRESS_FRAMES do Wait(0) end
    end
    for _ = 1, PRESS_SETTLE_FRAMES do Wait(0) end
    local left = (navigate and not physical and 0 or PRESS_GAP) - (GetGameTimer() - started)
    if left > 0 then Wait(left) end
    lastControl, lastAt = control, GetGameTimer()
    return opened and yes(IsPauseMenuActive())
end

local function warned(wait)
    local deadline = GetGameTimer() + wait
    repeat
        if yes(IsWarningMessageActive()) then return true end
        Wait(0)
    until GetGameTimer() >= deadline
    return false
end

local function answer(control)
    for _ = 1, 3 do
        if not yes(IsWarningMessageActive()) then return true end
        if not press(control) then return false end
        local deadline = GetGameTimer() + CONFIRM_WAIT
        while yes(IsWarningMessageActive()) and GetGameTimer() < deadline do Wait(0) end
        lastControl = nil
    end
    return not yes(IsWarningMessageActive())
end

local function acknowledge(wait)
    if not warned(wait) or alert() ~= NOTICE_ALERT then return false end
    consent = true
    press(ACCEPT)
    consent = false
    local deadline = GetGameTimer() + CONFIRM_WAIT
    while yes(IsWarningMessageActive()) and GetGameTimer() < deadline do Wait(0) end
    lastControl = nil
    return true
end

local function ask(key, display)
    local mine = { key = key }
    asking = mine
    local expected = display and KEEP_ALERT or RESTART_ALERT
    SendNUIMessage({ action = 'settings:restart', data = { key = key, display = display } })
    local deadline = GetGameTimer() + (display and 10000 or RESTART_WAIT)
    while mine.answer == nil and opened and wanted and inSettings() and yes(IsWarningMessageActive()) and alert() == expected and GetGameTimer() < deadline do Wait(25) end
    asking = nil
    local go = mine.answer == true and opened and wanted and inSettings() and yes(IsWarningMessageActive()) and alert() == expected
    SendNUIMessage({ action = 'settings:restart', data = { key = key, done = true } })
    return go
end

local function apply(key)
    for _ = 1, 4 do
        if not yes(IsWarningMessageActive()) then return true end
        local shown = alert()
        if shown ~= APPLY_ALERT and shown ~= KEEP_ALERT then return false end
        if shown == KEEP_ALERT and not ask(key, true) then
            if rows[key] then rows[key].declined = true end
            if yes(IsWarningMessageActive()) and alert() == KEEP_ALERT then answer(CANCEL) end
            return false
        end
        consent = true
        local sent = press(ACCEPT)
        consent = false
        if not sent then return false end
        local deadline = GetGameTimer() + APPLY_WAIT
        while yes(IsWarningMessageActive()) and alert() == shown and GetGameTimer() < deadline do Wait(0) end
        lastControl = nil
        local resize = shown == APPLY_ALERT and rows[key] and rows[key].display
        if not warned(resize and APPLY_WAIT or WARNING_WAIT) then return true end
    end
    return not yes(IsWarningMessageActive())
end

local function mark(pane)
    for _, entry in ipairs(survey) do
        if entry == pane then return end
    end
    survey[#survey + 1] = pane
end

local function resync()
    Wait(REVERT_WAIT)
    for key, row in pairs(rows) do
        if row.apply and not row.scan and not queue[key] then report(key, { seq = SYNC_SEQ }, true) end
    end
    for pane in pairs(scans) do mark(pane) end
end

local function abandon()
    local started = GetGameTimer()
    while not opened and not kept() and GetGameTimer() - started < ABANDON_TIMEOUT do
        if ours() then
            SetFrontendActive(false)
            return
        end
        Wait(0)
    end
end

local function ensureOpen()
    if opened and ours() and where then return true end
    if opened then shut() end
    local closing = GetGameTimer()
    while yes(IsPauseMenuActive()) and GetGameTimer() - closing < CLOSE_TIMEOUT do Wait(50) end
    if not wanted or yes(IsPauseMenuActive()) then return false end
    opened = true
    hush()
    ActivateFrontendMenu(MENU, false, -1)
    local started = GetGameTimer()
    while opened and wanted and GetGameTimer() - started < READY_TIMEOUT do
        if ours() and yes(IsFrontendReadyForControl()) then
            Wait(SETTLE)
            if not opened or not wanted or not ours() then break end
            lastControl, lastAt = nil, GetGameTimer()
            if yes(IsWarningMessageActive()) then
                if not answer(DECLINE) then break end
                resync()
                if not opened or not wanted or not ours() then break end
            end
            where, listAt, itemAt = 'list', selection(), nil
            lastControl, lastAt = nil, GetGameTimer()
            return true
        end
        Wait(50)
    end
    local dropped = not opened
    shut()
    if dropped then abandon() end
    return false
end

local function listIndex(id)
    for index, entry in ipairs(LIST) do
        if entry == id then return index end
    end
    return nil
end

local function toList()
    if where == 'list' then return true end
    if where == 'keys' then
        local pane = guest and guest.leave(driver)
        if not pane then
            shut()
            return false
        end
        where, listAt, itemAt, lastControl = 'list', pane, nil, nil
        return true
    end
    local from = where
    for _ = 1, 3 do
        if not press(CANCEL) then return false end
        if guarded[from] and warned(WARNING_WAIT) then
            if not answer(DECLINE) then return false end
            resync()
        end
        if selection() == -1 then
            where, listAt, itemAt = 'list', from, nil
            lastControl = nil
            return true
        end
        lastControl = nil
    end
    return false
end

local function toEntry(pane)
    if not toList() then return false end
    local from, to = listIndex(listAt), listIndex(pane)
    local control = DOWN
    if from and to and (from - to) % #LIST < (to - from) % #LIST then control = UP end
    local tries = 0
    while listAt ~= pane and tries < MAX_LIST do
        if not press(control, false, pane == 6 or pane == 7) then return false end
        local now = selection()
        if now ~= -1 then listAt = now end
        tries = tries + 1
    end
    return listAt == pane
end

local function toPane(pane)
    if where == pane then return true end
    if not toEntry(pane) then return false end
    if not press(ACCEPT) then return false end
    where, itemAt = pane, nil
    local scanned = scans[pane]
    if scanned then
        local deadline = GetGameTimer() + ENTER_WAIT
        while not scanned.at[selection()] and GetGameTimer() < deadline do Wait(0) end
        if not scanned.at[selection()] and not press(DOWN) then return false end
        itemAt = selection()
        return scanned.at[itemAt] ~= nil
    end
    local deadline = GetGameTimer() + ENTER_WAIT
    while selection() == pane and GetGameTimer() < deadline do Wait(0) end
    if selection() == pane and not (press(DOWN) and press(UP)) then return false end
    lastControl = nil
    return true
end

local function toward(row, from)
    local scanned = scans[row.pane]
    local here, there = scanned and scanned.at[from], scanned and scanned.at[row.item]
    if not here or not there then return DOWN end
    local count = #scanned.list
    if (here - there) % count < (there - here) % count then return UP end
    return DOWN
end

local function toItem(row)
    local at = selection()
    if at == row.item then
        itemAt = at
        return true
    end
    if itemAt == row.item then itemAt = at end
    if row.scan and row.index ~= nil and attached then
        local from, control = row.index - 1, DOWN
        if row.index == 0 then from, control = 1, UP end
        if begin('cc1', '_level0.TIMELINE.currentPage.column2', 'SET_HIGHLIGHT', from) then
            EndScaleformMovieMethod()
            Wait(0)
            if not press(control, false, true) then return false end
            itemAt = selection()
            if itemAt == row.item then return true end
        end
    end
    if itemAt == nil and row.first then
        if not press(DOWN) or not press(UP) then return false end
        itemAt = selection()
        if itemAt == row.item then return true end
    end
    local control = toward(row, itemAt or at)
    local seen, presses = {}, 0
    while presses < MAX_ITEMS do
        if not press(control) then return false end
        presses = presses + 1
        local item = selection()
        itemAt = item
        if item == row.item then return true end
        if seen[item] then
            if control == DOWN then return false end
            control, seen = DOWN, {}
        end
        seen[item] = true
    end
    return false
end

begin = function(method, ...)
    if BeginScaleformMovieMethodOnFrontend(method) == false then return false end
    for _, argument in ipairs({ ... }) do
        if math.type(argument) == 'integer' then ScaleformMovieMethodAddParamInt(argument)
        elseif type(argument) == 'boolean' then ScaleformMovieMethodAddParamBool(argument)
        else ScaleformMovieMethodAddParamTextureNameString(tostring(argument)) end
    end
    return true
end

local function send(method, ...)
    if begin(method, ...) then EndScaleformMovieMethod() end
end

local function fetch(numeric, method, ...)
    if not begin(method, ...) then return nil end
    local handle = EndScaleformMovieMethodReturnValue()
    local deadline = GetGameTimer() + RETURN_WAIT
    while not yes(IsScaleformMovieMethodReturnValueReady(handle)) do
        if GetGameTimer() >= deadline then return nil end
        Wait(0)
    end
    if numeric then return GetScaleformMovieMethodReturnValueInt(handle) end
    return GetScaleformMovieMethodReturnValueString(handle)
end

local function fetchMany(calls)
    local handles = {}
    for index, call in ipairs(calls) do
        if not begin(table.unpack(call)) then return nil end
        handles[index] = EndScaleformMovieMethodReturnValue()
    end
    local out, deadline = {}, GetGameTimer() + RETURN_WAIT
    for index, handle in ipairs(handles) do
        while not yes(IsScaleformMovieMethodReturnValueReady(handle)) do
            if GetGameTimer() >= deadline then return nil end
            Wait(0)
        end
        out[index] = GetScaleformMovieMethodReturnValueString(handle)
    end
    return out
end

local function attach()
    if attached then return true end
    if misses >= READER_TRIES then return false end
    if not reader then reader = RequestScaleformMovie(READER) end
    local deadline = GetGameTimer() + READER_WAIT
    while not yes(HasScaleformMovieLoaded(reader)) do
        if GetGameTimer() >= deadline then
            misses = misses + 1
            return false
        end
        Wait(0)
    end
    send('contextMenu.createEmptyMovieClip', 'cx', 9000)
    Wait(0)
    send('contextMenu.cx.loadMovie', READER:upper())
    deadline = GetGameTimer() + READER_WAIT
    repeat
        Wait(50)
        if not opened then return false end
        if fetch(true, 'cn') then
            attached, misses = true, 0
            return true
        end
    until GetGameTimer() >= deadline
    misses = misses + 1
    return false
end

local function line(index, first)
    local parts, from = {}, 0
    while from < LINE_MAX do
        local size = WIDE
        local part = from == 0 and first or fetch(false, 'cr', index, from, size)
        if part and #part > size then
            size = NARROW
            part = fetch(false, 'cr', index, from, size)
        end
        if not part then
            if from == 0 then return nil end
            break
        end
        parts[#parts + 1] = part
        local length = utf8.len(part)
        if not length or length < size then break end
        from = from + size
    end
    return table.concat(parts)
end

local function whole(text)
    local number = tonumber(text)
    if not number or number ~= math.floor(number) then return nil end
    return math.tointeger(number)
end

local function parse(text, index)
    local fields = {}
    for field in (text .. '|'):gmatch('(.-)|') do fields[#fields + 1] = field end
    local item, kind = whole(fields[3]), whole(fields[4])
    if not item or not kind or not fields[7] then return nil end
    local record = { index = index, item = item, type = kind, value = whole(fields[5]) or 0,
        enabled = whole(fields[6]) ~= 0, label = fields[7], options = {} }
    for at = 8, #fields do record.options[#record.options + 1] = fields[at] end
    return record
end

local function barred(pane, item)
    local rule = fenced[pane]
    return rule == true or (type(rule) == 'table' and rule[item] == true)
end

local function expand(record)
    local list = #record.options == 1 and lists[record.item]
    if not list then return end
    for at, option in ipairs(list) do
        if option == record.options[1] then
            record.value, record.options = at - 1, list
            return
        end
    end
end

local function absorb(row, record)
    expand(record)
    row.index = record.index
    row.enabled = record.enabled
    if record.type == ROW_LEVEL then
        row.kind, row.max = 'level', whole(record.options[1]) or 10
        row.value = math.max(0, math.min(row.max, record.value))
    elseif words and #record.options == 2 and record.options[1] == words[1] and record.options[2] == words[2] then
        row.kind, row.value = 'flag', record.value ~= 0 and 1 or 0
    elseif #record.options > 1 then
        row.kind, row.options = 'choice', record.options
        row.value = math.max(0, math.min(#record.options - 1, record.value))
    else
        row.kind, row.value = 'step', record.options[1] or ''
    end
end

local function adopt(pane, list)
    local live = {}
    if toggle and toggle.pane == pane then
        for _, record in ipairs(list) do
            if record.item == toggle.item and #record.options >= 2 then words = { record.options[1], record.options[2] } end
        end
    end
    local full = {}
    for _, record in ipairs(list) do
        if #record.options > 1 then full[record.item] = record.options end
    end
    for _, record in ipairs(list) do
        local source = sources[record.item]
        local options = source and full[source.item]
        if source and source.labels then
            options = {}
            for at, label in ipairs(source.labels) do options[at] = GetLabelText(label) end
        end
        if options then lists[record.item] = { table.unpack(options, 1, source.count or #options) } end
    end
    for _, record in ipairs(list) do
        local own = claimed[pane] and claimed[pane][record.item]
        if own then
            record.key = own
        elseif record.type == ROW_TEXT or record.type == ROW_LEVEL then
            local key = ('gfx_%d'):format(record.item)
            local row = rows[key] or { key = key, pane = pane, item = record.item, apply = true, scan = true }
            absorb(row, record)
            row.display = displayItems[record.item]
            row.barred = not row.display and barred(pane, record.item)
            row.restart = row.restart or (restarts[pane] ~= nil and restarts[pane][record.item] == true)
            rows[key], live[key], record.key = row, true, key
            guarded[pane] = true
        end
    end
    for key, row in pairs(rows) do
        if row.scan and row.pane == pane and not live[key] then
            if queue[key] then report(key, queue[key], false) end
            if preview and preview.key == key then preview = nil end
            rows[key], queue[key] = nil, nil
        end
    end
end

local function gauge()
    local used, total = (fetch(false, 'cm') or ''):match('(%d+)%D+(%d+)')
    used, total = whole(used), whole(total)
    memory = used and total and total > 0 and { used = used, total = total } or nil
end

local function glance(pane)
    if where == pane then return attach() end
    if not toList() or not attach() then return false end
    if listAt == pane then return true end
    local stale = line(0)
    if not toEntry(pane) then return false end
    local deadline = GetGameTimer() + GLANCE_WAIT
    repeat
        Wait(0)
        local now = line(0)
        if now and now ~= stale then
            for _ = 1, PRESS_SETTLE_FRAMES do Wait(0) end
            return opened and where == 'list' and listAt == pane
        end
    until not opened or GetGameTimer() >= deadline
    return toPane(pane)
end

local function scan(pane)
    if not glance(pane) then return false end
    local count = fetch(true, 'cn')
    if not count or count < 1 then return false end
    local list, at = {}, {}
    count = math.min(count, MAX_ROWS)
    for start = 0, count - 1, SCAN_BATCH do
        local calls = {}
        for index = start, math.min(start + SCAN_BATCH, count) - 1 do
            calls[#calls + 1] = { 'cr', index, 0, WIDE }
        end
        local batch = fetchMany(calls)
        for offset = 1, #calls do
            local index = start + offset - 1
            local text = line(index, batch and batch[offset])
            if not opened or (where ~= pane and (where ~= 'list' or listAt ~= pane)) then return false end
            local record = text and parse(text, index)
            if record then
                list[#list + 1] = record
                at[record.item] = #list
            end
        end
    end
    if #list == 0 or (pane == MEMORY_PANE and not at[68]) or (pane == 7 and not at[90]) then return false end
    scans[pane] = { list = list, at = at }
    adopt(pane, list)
    if pane == MEMORY_PANE then gauge() end
    return true
end

local function read(row)
    if row.scan then return row.value end
    return GetConvarInt(row.convar, MISSING)
end

local function same(row, current, goal)
    if row.kind == 'flag' then return (current ~= 0) == (goal ~= 0) end
    return current == goal
end

local function changed(row, before, wait)
    local deadline = GetGameTimer() + (wait or VALUE_WAIT)
    local now = read(row)
    while now == before and GetGameTimer() < deadline do
        Wait(0)
        now = read(row)
    end
    return now
end

local function confirm(row, key)
    local job = queue[key]
    local current = read(row)
    if not job or current == MISSING or current == job.value then return true end
    local control = job.value < current and LEFT or RIGHT
    calibrating = true
    for _ = 1, math.min(MAX_PRESSES, math.abs(job.value - current) + 1) do
        if not press(control, true) then return false end
    end
    if not press(ACCEPT, true) then return false end
    calibrating = false
    changed(row, current, CONFIRM_WAIT)
    return read(row) == job.value
end

local function adjust(row, key)
    if row.confirm then return confirm(row, key) end
    local presses, stalls = 0, 0
    local control = RIGHT
    while presses < MAX_PRESSES do
        local job = queue[key]
        local current = read(row)
        if not job or current == MISSING or same(row, current, job.value) then return true end
        if row.kind == 'level' then control = job.value < current and LEFT or RIGHT end
        if not press(control) then return false end
        presses = presses + 1
        local now = changed(row, current)
        if now ~= current then
            stalls = 0
            if row.kind == 'level' and queue[key] == job and (job.value - current) * (job.value - now) <= 0 then return true end
        else
            stalls = stalls + 1
            if row.kind == 'level' then
                lastControl = nil
                if stalls >= 2 then
                    local back = control == RIGHT and LEFT or RIGHT
                    if press(back) and changed(row, current) ~= current then press(control) end
                    return false
                end
            else
                if stalls >= 2 then return false end
                control = control == RIGHT and LEFT or RIGHT
            end
        end
    end
    return false
end

local function direct(row, key)
    if row.scan or row.apply or row.confirm or not row.convar or not row.item or not attach() then return false end
    for _ = 1, DIRECT_TRIES do
        local job = queue[key]
        local current = read(row)
        if not job or current == MISSING or job.value == nil then return false end
        if same(row, current, job.value) then return true end
        if not opened or yes(IsWarningMessageActive()) then return false end
        if not begin('cc4', INTERFACE, 'call', 'SET_PAUSE_MENU_PREF', PAUSE_TYPE, row.item, job.value) then return false end
        EndScaleformMovieMethod()
        if changed(row, current) == current then return false end
    end
    local job = queue[key]
    return job ~= nil and same(row, read(row), job.value)
end

local function tune(row, key)
    local presses, stalls, touched = 0, 0, false
    while presses < MAX_PRESSES do
        local text = line(row.index)
        local job = queue[key]
        local record = text and parse(text, row.index)
        if not job or not record or record.item ~= row.item then return false, touched end
        local scanned = scans[row.pane]
        record.key = key
        scanned.list[scanned.at[row.item]] = record
        absorb(row, record)
        local way
        if row.kind == 'step' then way = job.step or 0 else way = (job.value or row.value) - row.value end
        local loop = lists[row.item]
        if loop and row.kind ~= 'step' and math.abs(way) * 2 > #loop then way = -way end
        if way == 0 then return true, touched end
        if selection() ~= row.item or not record.enabled then return false, touched end
        if row.display and (not preview or preview.decision == false) then return false, touched end
        if not press(way < 0 and LEFT or RIGHT, loop ~= nil or row.kind == 'step', true) then return false, touched end
        presses = presses + 1
        local deadline = GetGameTimer() + VALUE_WAIT
        local now = line(row.index)
        while now == text and GetGameTimer() < deadline do
            Wait(0)
            now = line(row.index)
        end
        local latest = queue[key]
        if row.kind == 'flag' and acknowledge(row.notice and WARNING_WAIT or NOTICE_WAIT) then row.notice = true end
        if now and now ~= text then
            stalls, touched = 0, true
            local moved = loop and row.kind ~= 'step' and parse(now, row.index)
            if moved then
                expand(moved)
                if #moved.options < 2 or (moved.value - row.value) % #loop ~= (way < 0 and #loop - 1 or 1) then lists[row.item], sources[row.item] = nil, nil end
            end
            if row.kind == 'step' and latest and latest.step then
                latest.step = latest.step - (way < 0 and -1 or 1)
                local updated = parse(now, row.index)
                if updated and updated.item == row.item then
                    absorb(row, updated)
                    report(key, latest, true, true)
                end
            end
        else
            stalls = stalls + 1
            lastControl = nil
            if stalls >= 2 then
                if latest and latest.step then latest.step = 0 end
                return false, touched
            end
        end
    end
    return false, touched
end

local function commit(row, key)
    if acknowledge(0) then row.notice = true end
    if not press(CANCEL) then return false end
    if warned(WARNING_WAIT) and not apply(key) then
        if row.display and not yes(IsWarningMessageActive()) then
            if selection() == -1 then where, listAt = 'list', row.pane end
            itemAt, lastControl = nil, nil
            return false
        end
        if yes(IsWarningMessageActive()) then
            local restart = alert() == RESTART_ALERT
            if restart then row.restart = true else row.refused = true end
            local agreed = restart and row.scan and ask(key)
            row.declined = restart and not agreed or nil
            if agreed then
                for _ = 1, 3 do
                    if alert() ~= RESTART_ALERT then break end
                    consent = true
                    press(ACCEPT)
                    consent = false
                    local deadline = GetGameTimer() + APPLY_WAIT
                    while yes(IsWarningMessageActive()) and GetGameTimer() < deadline do Wait(0) end
                    if not yes(IsWarningMessageActive()) then
                        Wait(RESTART_WAIT)
                        return true
                    end
                    lastControl = nil
                end
            end
            answer(CANCEL)
            if yes(IsWarningMessageActive()) then
                if selection() == -1 then where, listAt = 'list', row.pane end
                itemAt, lastControl = nil, nil
            else
                shut()
            end
        end
        return false
    end
    Wait(0)
    if not opened then return false end
    if selection() == -1 then where, listAt = 'list', row.pane end
    itemAt, lastControl = nil, nil
    if row.scan then return true end
    local job = queue[key]
    return job == nil or same(row, read(row), job.value)
end

local function editDisplay(row, key)
    local edit, before = preview, row.value
    if not edit or edit.key ~= key then return false end
    local touched, ok = false, true
    while preview == edit and wanted and opened and inSettings() and edit.decision ~= false do
        local changed
        ok, changed = tune(row, key)
        touched = touched or changed
        local current = queue[key]
        if not ok or not current or edit.decision ~= nil then break end
        report(key, current, true, true, true)
        local deadline = GetGameTimer() + 30000
        while queue[key] == current and edit.decision == nil and opened and wanted and inSettings() and GetGameTimer() < deadline do Wait(0) end
        if queue[key] == current then break end
    end
    local applyChange = ok and edit.decision == true and preview == edit and wanted and opened and inSettings()
    if touched and applyChange then
        ok = commit(row, key)
    else
        if touched and opened and where == row.pane then toList() end
        row.declined = ok or row.declined
        ok = false
    end
    if not ok then row.value = before end
    if touched and applyChange and row.item == 57 and wanted and opened then
        local width, height = tostring(row.value):match('(%d+)%s*[xX]%s*(%d+)')
        local deadline = GetGameTimer() + APPLY_WAIT
        while width and wanted and opened and GetGameTimer() < deadline do
            local w, h = GetActualScreenResolution()
            if w == tonumber(width) and h == tonumber(height) then break end
            Wait(0)
        end
    end
    if wanted and opened then
        if selection() == -1 then where, listAt, itemAt = 'list', row.pane, nil end
        if not scan(row.pane) then mark(row.pane) else watcher() end
        if touched and applyChange then mark(row.pane == MEMORY_PANE and 7 or MEMORY_PANE) end
    end
    return ok
end

local function run(key)
    local row = rows[key]
    row.declined = nil
    for _ = 1, 2 do
        if not wanted then return false end
        if ensureOpen() and direct(row, key) then return true end
        if ensureOpen() and toPane(row.pane) and (not row.scan or attach()) and toItem(row) then
            if row.display then return editDisplay(row, key) end
            if row.scan then
                local before = row.value
                local ok, touched = tune(row, key)
                if not touched then return ok end
                if row.pane == MEMORY_PANE then gauge() end
                report(key, queue[key] or { seq = 0 }, ok, true)
                local done = commit(row, key)
                if not done then row.value = before end
                mark(row.pane)
                return ok and done
            end
            local ok = adjust(row, key)
            if not row.apply then return ok end
            if ok and commit(row, key) then
                if scans[row.pane] then mark(row.pane) end
                return true
            end
            if opened and where == row.pane then toList() end
            return false
        end
        shut()
    end
    return false
end

report = function(key, job, ok, interim, staged)
    local row = rows[key]
    if not row then return end
    local value = read(row)
    if row.kind == 'flag' then value = value ~= 0 end
    SendNUIMessage({ action = 'settings:game', data = { key = key, seq = job.seq, value = value, pending = interim == true,
        failed = not interim and not ok and not row.declined,
        staged = staged, memory = row.scan and memory or nil } })
end

local function work()
    if working then return end
    working = true
    CreateThread(function()
        if wanted and inSettings() then ensureOpen() end
        local fresh = false
        while (#tasks > 0 or #order > 0 or #survey > 0) and wanted and inSettings() do
            if #tasks > 0 then
                local job = table.remove(tasks, 1)
                running = true
                local ok, err = pcall(job, driver)
                running, idle = false, false
                if not ok then print(('^1[cortex-pause] keys: %s^0'):format(tostring(err))) end
            elseif #order > 0 then
                local key = table.remove(order, 1)
                local job = queue[key]
                if job and rows[key] then
                    local mine = queue
                    running = true
                    local ok = run(key)
                    running = false
                    if queue == mine then
                        local latest = queue[key]
                        if preview and preview.key == key then
                            preview, queue[key] = nil, nil
                            report(key, latest or job, ok)
                        elseif latest and latest ~= job and wanted and inSettings() then
                            order[#order + 1] = key
                        else
                            queue[key] = nil
                            report(key, latest or job, ok)
                        end
                    end
                end
            else
                local pane = table.remove(survey, 1)
                if ensureOpen() and scan(pane) then
                    fresh, retried[pane] = true, nil
                elseif opened and wanted and misses < READER_TRIES and not retried[pane] then
                    retried[pane] = true
                    mark(pane)
                end
                if fresh and #survey == 0 then
                    fresh = false
                    watcher()
                end
            end
        end
        working = false
        if not wanted or not inSettings() then PauseGame.rest() end
    end)
end

function PauseGame.bind(options)
    held = options.held
    inSettings = options.settings
    kept = options.kept
end

function PauseGame.watch(handler)
    watcher = handler
end

function PauseGame.rows(list, options)
    displayItems = options.display or {}
    rows, claimed, fenced, toggle, restarts = {}, {}, options.held or {}, options.switch, options.restart or {}
    sources, lists = options.sources or {}, {}
    for _, row in ipairs(list) do
        if row.convar and row.pane and row.item and GetConvarInt(row.convar, MISSING) ~= MISSING then
            rows[row.key] = row
            claimed[row.pane] = claimed[row.pane] or {}
            claimed[row.pane][row.item] = row.key
            if row.apply then guarded[row.pane] = true end
        end
    end
end

function PauseGame.drivable(key)
    local row = rows[key]
    return row ~= nil and not (row.scan and (row.barred or row.refused or not row.enabled))
end

function PauseGame.scanned(pane)
    return scans[pane] and scans[pane].list or nil
end

function PauseGame.row(key)
    return rows[key]
end

function PauseGame.memory()
    return memory
end

function PauseGame.survey(panes)
    if misses >= READER_TRIES then return false end
    for _, pane in ipairs(panes) do
        retried[pane] = nil
        mark(pane)
    end
    if wanted and inSettings() then work() end
    return true
end

function PauseGame.active()
    return opened
end

function PauseGame.pending()
    return #order + #tasks + ((running and not idle) and 1 or 0)
end

function PauseGame.progress()
    return lastAt
end

function PauseGame.pressing(control)
    local at = recent[control]
    return at ~= nil and GetGameTimer() - at < ECHO_WINDOW
end

function PauseGame.warm(on)
    warmToken = warmToken + 1
    if on ~= true then
        PauseGame.rest()
        return
    end
    wanted = true
    local token = warmToken
    SetTimeout(OPEN_DELAY, function()
        if token == warmToken and wanted and inSettings() then work() end
    end)
end

function PauseGame.rest()
    wanted = false
    preview = nil
    local dropped = queue
    queue, order, survey, tasks = {}, {}, {}, {}
    if asking then
        asking.answer = false
        if guest then guest.shut(true) end
    else
        shut(true)
    end
    for key, job in pairs(dropped) do report(key, job, false) end
end

function PauseGame.answer(key, go)
    if not asking or asking.key ~= key then return false end
    asking.answer = go == true
    return true
end

function PauseGame.finishDisplay(key, applyChange)
    if not preview or preview.key ~= key or preview.decision ~= nil then return false end
    preview.decision = applyChange == true
    return true
end

function PauseGame.handover(pane)
    if working or running then return false end
    wanted = true
    for _ = 1, 2 do
        if ensureOpen() and toPane(pane) then
            wanted, opened, where, listAt, itemAt, pending, attached = false, false, nil, nil, nil, nil, false
            queue, order, survey, tasks, modal = {}, {}, {}, {}, false
            if guest then guest.shut(true) end
            unhush()
            return true
        end
        shut()
        if not wanted then break end
    end
    wanted = false
    return false
end

function PauseGame.stop()
    wanted = false
    queue, order, survey, tasks = {}, {}, {}, {}
    if (opened or ours()) and not kept() then SetFrontendActive(false) end
    opened, attached, modal = false, false, false
    if guest then guest.shut(true) end
    unhush()
end

driver = {
    press = press,
    send = send,
    fetch = fetch,
    fetchMany = fetchMany,
    attach = attach,
    open = ensureOpen,
    toEntry = toEntry,
    close = shut,
    spot = function()
        local menu, item = GetPauseMenuSelection()
        return menu, item
    end,
    where = function() return where end,
    place = function(spot) where, itemAt, lastControl = spot, nil, nil end,
    alive = function() return opened and wanted and inSettings() and ours() end,
    warned = function() return yes(IsWarningMessageActive()) end,
    modal = function(on) modal = on == true end,
    idle = function(on) idle = on == true end,
}

function PauseGame.guest(hooks)
    guest = hooks
    return driver
end

function PauseGame.task(job)
    if not inSettings() or misses >= READER_TRIES then return false end
    wanted = true
    warmToken = warmToken + 1
    tasks[#tasks + 1] = job
    work()
    return true
end

function PauseGame.queued(job)
    for _, entry in ipairs(tasks) do
        if entry == job then return true end
    end
    return false
end

function PauseGame.set(key, value, seq)
    local row = rows[key]
    if not row or not wanted or not PauseGame.drivable(key) then return false end
    if preview and (preview.key ~= key or preview.decision ~= nil) then return false end
    if type(value) == 'number' and value ~= math.floor(value) then return false end
    local job = { seq = type(seq) == 'number' and math.tointeger(seq) or 0 }
    if row.kind == 'flag' then
        if type(value) ~= 'boolean' then return false end
        job.value = value and 1 or 0
    elseif type(value) ~= 'number' then
        return false
    elseif row.kind == 'step' then
        local owed = queue[key] and queue[key].step or 0
        job.step = math.max(-MAX_STEP, math.min(MAX_STEP, owed + math.tointeger(value)))
    else
        local top = row.kind == 'choice' and #row.options - 1 or row.max
        job.value = math.max(0, math.min(top, math.tointeger(value)))
    end
    if row.display and not preview then preview = { key = key } end
    if not queue[key] then order[#order + 1] = key end
    queue[key] = job
    work()
    return true
end

function PauseGame.debugWalk(payload)
    wanted = true
    local out = { open = ensureOpen(), list = {}, rows = {} }
    if not out.open then return out end
    local steps = math.type(payload.list) == 'integer' and math.min(MAX_LIST, payload.list) or 0
    out.list[1] = selection()
    for _ = 1, steps do
        if not press(DOWN) then break end
        out.list[#out.list + 1] = selection()
    end
    if math.type(payload.pane) == 'integer' and toPane(payload.pane) then
        out.rows[1] = selection()
        for _ = 1, math.type(payload.rows) == 'integer' and math.min(MAX_ITEMS, payload.rows) or 0 do
            if not press(DOWN) then break end
            out.rows[#out.rows + 1] = selection()
        end
    end
    out.warning = yes(IsWarningMessageActive())
    if payload.close == true then
        toList()
        PauseGame.rest()
    end
    return out
end

function PauseGame.debugScan(panes)
    wanted = true
    local out = { open = ensureOpen(), panes = {}, took = {} }
    if not out.open then return out end
    for _, pane in ipairs(panes) do
        local started = GetGameTimer()
        out.panes[tostring(pane)] = scan(pane) and scans[pane].list or false
        out.took[tostring(pane)] = GetGameTimer() - started
    end
    out.memory, out.attached, out.misses = memory, attached, misses
    watcher()
    return out
end

function PauseGame.debugNudge(key, presses, stay)
    wanted = true
    local row = rows[key]
    local out = { lines = {} }
    if not row or not row.scan then return out end
    out.open = ensureOpen() and toPane(row.pane) and attach() and toItem(row)
    if not out.open then return out end
    out.lines[1] = line(row.index)
    for _, control in ipairs(presses) do
        if (control ~= LEFT and control ~= RIGHT) or not press(control) then break end
        Wait(VALUE_WAIT)
        out.lines[#out.lines + 1] = line(row.index)
    end
    out.memory = fetch(false, 'cm')
    if stay ~= true then out.left = toList() end
    return out
end

function PauseGame.debugAlert(control, wait)
    local out = {}
    if math.type(control) == 'integer' then
        if opened then
            consent = true
            out.pressed = press(control)
            consent = false
        else
            pending = { control = control, frames = PRESS_FRAMES, fresh = true }
            while pending do
                if not held() then PauseGame.frame() end
                Wait(0)
            end
            out.pressed = 'raw'
        end
        Wait(400)
    end
    out.warning = warned(math.type(wait) == 'integer' and wait or WARNING_WAIT)
    out.hash = Citizen.InvokeNative(0x81DF9ABA6C83DFF9, Citizen.ResultAsInteger())
    out.selection = selection()
    lastControl = nil
    return out
end

function PauseGame.debugOps(ops)
    wanted = true
    local out = {}
    local function long(method, path, limit)
        local parts, from = {}, 0
        while from < (limit or 1500) do
            local part = fetch(false, method, path, from, 60)
            if not part or part == '' then break end
            parts[#parts + 1] = part
            local length = utf8.len(part)
            if not length or length < 60 then break end
            from = from + 60
        end
        return table.concat(parts)
    end
    for _, op in ipairs(ops) do
        local kind, value = op[1], nil
        if kind == 'open' then value = ensureOpen()
        elseif kind == 'press' then value = press(op[2], op[3] == true)
        elseif kind == 'sel' then
            local a, b, c = GetPauseMenuSelection()
            value = { a, b, c }
        elseif kind == 'attach' then value = attach()
        elseif kind == 'get' then value = long('cg', op[2], op[3])
        elseif kind == 'keys' then value = long('ck', op[2], op[3])
        elseif kind == 'call' then value = fetch(op[2] == 'int', table.unpack(op, 3))
        elseif kind == 'set' then value = PauseGame.set(op[2], op[3], 0)
        elseif kind == 'cvar' then value = GetConvarInt(op[2], MISSING)
        elseif kind == 'busy' then value = { working = working, queued = #order, survey = #survey }
        elseif kind == 'wait' then Wait(op[2])
        elseif kind == 'keep' then SetNuiFocusKeepInput(op[2] == true)
        elseif kind == 'focus' then SetNuiFocus(op[2] == true, op[2] == true)
        elseif kind == 'button' then value = GetControlInstructionalButton(2, joaat(op[2]) | 0x80000000, true)
        elseif kind == 'warn' then value = { yes(IsWarningMessageActive()), alert() }
        elseif kind == 'state' then value = { opened = opened, where = where, active = yes(IsPauseMenuActive()), ready = yes(IsFrontendReadyForControl()) }
        elseif kind == 'place' then where, listAt, itemAt = op[2], op[3], nil
        elseif kind == 'rest' then PauseGame.rest()
        end
        if value == nil then value = 'nil' end
        out[#out + 1] = value
    end
    return out
end

function PauseGame.debugState()
    local width, height = GetActualScreenResolution()
    return { opened = opened, wanted = wanted, working = working, where = where, listAt = listAt, itemAt = itemAt,
        selected = opened and selection() or nil, warning = yes(IsWarningMessageActive()) and alert() or nil, width = width, height = height, asking = asking and asking.key or nil,
        queued = #order, survey = #survey, attached = attached, misses = misses,
        active = yes(IsPauseMenuActive()), version = GetCurrentFrontendMenuVersion() == MENU }
end

function PauseGame.debugSweep(keys, span, force)
    wanted = true
    local out = {}
    for _, key in ipairs(keys) do
        local row = rows[key]
        if not row or (force ~= true and not PauseGame.drivable(key)) then
            out[key] = 'locked'
        elseif row.kind == 'step' then
            local before = read(row)
            queue[key] = { step = 1, seq = 0 }
            local there = run(key)
            local mid = read(row)
            queue[key] = { step = -1, seq = 0 }
            local back = run(key)
            queue[key] = nil
            out[key] = { there = there, back = back, values = { before, mid, read(row) }, refused = row.refused }
        else
            local before = read(row)
            local top = row.kind == 'flag' and 1 or row.kind == 'choice' and #row.options - 1 or row.max
            local step = math.type(span) == 'integer' and span or 1
            local goal = before + step <= top and before + step or before - step
            queue[key] = { value = goal, seq = 0 }
            local there = run(key)
            local mid = read(row)
            queue[key] = { value = before, seq = 0 }
            local back = run(key)
            queue[key] = nil
            out[key] = { there = there, back = back, values = { before, mid, read(row) }, refused = row.refused }
        end
    end
    return out
end

function PauseGame.debugValues()
    local out = {}
    for key, row in pairs(rows) do out[key] = read(row) end
    return out
end
