-- Radio24 Ether / hooks, часть 4 из 4: горячие клавиши (/edit, /nmenu, /adm) и уведомление о новом объявлении.
-- По умолчанию назначена только R для /edit: после строки "[R] Пришло новое объявление от Ник[ID]" хелпер пишет
-- "Нажмите R..." и R в течение минуты открывает /edit (список объявлений). Не срабатывает, пока открыт чат, диалог или поле ввода.
local E = ETHER
local tr = E.tr

E.HK_LIST = {
    { id = 'hkEdit', cmd = '/edit', title = '/edit (хелпер объявлений)' },
    { id = 'hkEther', cmd = '/nmenu', title = '/nmenu (эфиры)' },
    { id = 'hkHub', cmd = '/adm', title = '/adm (общее меню)' },
}
local NAMES = { [0x08] = 'Backspace', [0x09] = 'Tab', [0x0D] = 'Enter', [0x20] = 'Space', [0x21] = 'PageUp', [0x22] = 'PageDown',
    [0x23] = 'End', [0x24] = 'Home', [0x25] = 'Left', [0x26] = 'Up', [0x27] = 'Right', [0x28] = 'Down', [0x2D] = 'Insert', [0x2E] = 'Delete',
    [0xBA] = ';', [0xBB] = '=', [0xBC] = ',', [0xBD] = '-', [0xBE] = '.', [0xBF] = '/', [0xC0] = '~', [0xDB] = '[', [0xDC] = '\\', [0xDD] = ']', [0xDE] = "'" }
function E.hkName(vk)
    vk = tonumber(vk) or 0
    if vk == 0 then return 'не назначена' end
    if (vk >= 0x30 and vk <= 0x39) or (vk >= 0x41 and vk <= 0x5A) then return string.char(vk) end
    if vk >= 0x70 and vk <= 0x7B then return 'F' .. (vk - 0x6F) end
    if vk >= 0x60 and vk <= 0x69 then return 'Num ' .. (vk - 0x60) end
    return NAMES[vk] or ('код ' .. vk)
end

-- нельзя назначать: мышь, Esc (отмена), Shift/Ctrl/Alt/Win
local SKIP = { [1] = true, [2] = true, [4] = true, [5] = true, [6] = true, [0x10] = true, [0x11] = true, [0x12] = true,
    [0x5B] = true, [0x5C] = true, [0xA0] = true, [0xA1] = true, [0xA2] = true, [0xA3] = true, [0xA4] = true, [0xA5] = true }

function E.hkStart(id) E.hkCap = id; E.hkCapT = os.clock() end
function E.hkClear(id) E.cfg[id] = 0; E.save() end

local function typing()
    if type(sampIsChatInputActive) == 'function' then local ok, r = pcall(sampIsChatInputActive); if ok and r then return true end end
    if type(sampIsDialogActive) == 'function' then local ok, r = pcall(sampIsDialogActive); if ok and r then return true end end
    local im = E.uih and E.uih.imgui
    if im then
        local ok, r = pcall(function() return im.GetIO().WantTextInput end)
        if ok and r then return true end
    end
    return false
end

function E.hkFire(h)
    if os.clock() - (E.hkLast or 0) < 0.6 then return end
    if typing() then return end
    -- с зажатыми Ctrl/Alt/Shift клавиша не срабатывает (Ctrl+R и т.п. - это не наша горячая клавиша)
    if type(isKeyDown) == 'function' and (isKeyDown(0x11) or isKeyDown(0x12) or isKeyDown(0x10)) then return end
    -- закрытый раздел (ранг, сервер, выключенный хелпер, блокировка): горячая клавиша молчит
    if h.id == 'hkEdit' then
        local okb, blk = pcall(function() return E.editBlocked() or (type(cfg) == 'table' and not cfg.enabled) end)
        if okb and blk then return end
    elseif h.id == 'hkEther' then
        local oka, al = pcall(E.allowed)
        if oka and not al then return end
    end
    if h.id == 'hkEdit' then
        if (type(GUARD) == 'table' and GUARD.locked and not GUARD.dev) then return end
        if E.cfg.hkAdOnly ~= false and not (E.adPending and os.clock() - E.adPending < 60) then return end
        local okw, opened = pcall(function() return win[0] end)
        if okw and opened then return end   -- окно /edit уже открыто
        E.adPending = nil
    end
    E.hkLast = os.clock()
    pcall(sampProcessChatInput, h.cmd)
end

-- ник и ID из строки "[R] Пришло новое объявление от Ник[ID] | Подробнее /edit" (чистая функция, её проверяет /adethtest)
function E.parseAdNotice(text)
    if type(text) ~= 'string' then return nil end
    local clean = (text:gsub('{%x%x%x%x%x%x}', ''))
    return clean:match(tr('Пришло новое объявление от') .. '%s+([%w_]+)%[(%d+)%]')
end

-- ник из строки "[VIP ]Объявление: ... Отправил: Ник (тел. 123456)": объявление ушло в чат (чистая функция)
function E.parseAdSent(text)
    if type(text) ~= 'string' then return nil end
    local clean = (text:gsub('{%x%x%x%x%x%x}', ''))
    if not clean:find(tr('Объявление'), 1, true) then return nil end
    return clean:match(tr('Отправил:') .. '%s*([%w_]+)')
end

-- редактор из строки "Проверил сотрудник Радио24: Имя_Фамилия": приходит сразу после строки "Отправил" (чистая функция)
function E.parseAdChecked(text)
    if type(text) ~= 'string' then return nil end
    local clean = (text:gsub('{%x%x%x%x%x%x}', ''))
    return clean:match(tr('Проверил сотрудник') .. '[^:]*:%s*([%w_]+)')
end

-- ===== очередь необработанных объявлений =====
-- E.adQ = { {nick=, at=}, ... } по порядку прихода; E.adCount всегда равен #E.adQ (меню, мини-панель, отчёт, проверка эфира ППЭ 2.5).
--   + уведомление "[R] Пришло новое объявление"           -> adPush (два уведомления от одного ника = два объявления в очереди)
--   - строка "Объявление: ... Отправил: Ник"              -> adSentEvent -> adRemove (самое раннее объявление этого ника);
--     сразу за ней сервер пишет "Проверил сотрудник Радио24: Имя" -> adCheckedEvent (подтверждение, что объявление ушло)
--   - удалить / "администрации" из окна хелпера            -> adRemove (menuAct в common/core/edit/dialogs.lua)
--   = список диалога "Объявления" (/edit)                 -> adSync: очередь заменяется реальным списком сервера (handleList в common/core/edit/dialogs.lua)
-- Гонка "список обновился раньше строки Отправил": ник, пропавший при сверке, записывается в E.adGone на 6 секунд,
-- и пришедшая следом строка "Отправил" этого ника очередь повторно не уменьшает.
-- Все расхождения пишутся в журнал radio24/config/processing/radio24_adqlog.txt (вкладка разработчика "Очередь").
E.adQ = E.adQ or {}
E.adCount = #E.adQ
E.adGone = E.adGone or {}
E.adStat = E.adStat or { sync = 0, diff = 0, unmatched = 0, nocheck = 0, credit = 0, dup = 0, checked = 0 }
local GONE_TTL, CHECK_TTL = 6, 4
local adqN = 0

function E.adqLog(kind, text)
    pcall(function()
        local p = cfgPath('radio24_adqlog.txt')
        local f = io.open(p, 'ab')
        if not f then return end
        f:write(os.date('%Y-%m-%d %H:%M:%S'), ' ', kind, ' ', tostring(text or ''), '\n')
        f:close()
        adqN = adqN + 1
        if adqN % 40 == 1 then   -- ограничение размера: оставляем последние 300 строк
            local r = io.open(p, 'rb')
            if r then
                local s = r:read('*a'); r:close()
                if #s > 60000 then
                    local lines = {}
                    for l in s:gmatch('[^\r\n]+') do lines[#lines + 1] = l end
                    local keep = {}
                    for i = math.max(1, #lines - 299), #lines do keep[#keep + 1] = lines[i] end
                    local w = io.open(p, 'wb')
                    if w then w:write(table.concat(keep, '\n'), '\n'); w:close() end
                end
            end
        end
    end)
end

local function adKey(n) return (tostring(n or ''):lower():gsub('%s+', '_')) end
function E.adNickCount(nick)
    local k, n = adKey(nick), 0
    for _, a in ipairs(E.adQ) do if adKey(a.nick) == k then n = n + 1 end end
    return n
end
function E.adPush(nick)
    local had = E.adNickCount(nick)
    E.adQ[#E.adQ + 1] = { nick = nick, at = os.clock() }
    E.adCount = #E.adQ
    if had > 0 then
        E.adStat.dup = E.adStat.dup + 1
        E.adqLog('DUP_NOTICE', nick .. ' queued=' .. (had + 1) .. ' total=' .. E.adCount)
    end
    return had + 1
end
function E.adRemove(nick)
    local k = adKey(nick)
    for i, a in ipairs(E.adQ) do
        if adKey(a.nick) == k then table.remove(E.adQ, i); E.adCount = #E.adQ; return true end
    end
    return false
end
function E.adReset() E.adQ = {}; E.adGone = {}; E.adCount = 0 end

function E.adSync(items)
    local q = {}
    for _, line in ipairs(items or {}) do
        local clean = (tostring(line):gsub('{%x%x%x%x%x%x}', ''))
        local nick = clean:match('(%a[%w]*_[%w_]+)')
        if not nick then nick = (clean:gsub('^%s*%d+[%.%)]%s*', '')) end
        if nick ~= '' then q[#q + 1] = { nick = nick, at = os.clock() } end
    end
    local old, new, now = {}, {}, os.clock()
    for _, a in ipairs(E.adQ) do local k = adKey(a.nick); old[k] = (old[k] or 0) + 1 end
    for _, a in ipairs(q) do local k = adKey(a.nick); new[k] = (new[k] or 0) + 1 end
    local gone, unseen = {}, {}
    for k, n in pairs(old) do
        local d = n - (new[k] or 0)
        if d > 0 then
            gone[#gone + 1] = k .. 'x' .. d
            local g = E.adGone[k]
            E.adGone[k] = { n = ((g and now - g.at < GONE_TTL) and g.n or 0) + d, at = now }
        end
    end
    for k, n in pairs(new) do
        local d = n - (old[k] or 0)
        if d > 0 then unseen[#unseen + 1] = k .. 'x' .. d end
    end
    E.adStat.sync = E.adStat.sync + 1
    if #gone > 0 or #unseen > 0 then
        E.adStat.diff = E.adStat.diff + 1
        E.adqLog('SYNC_DIFF', 'local=' .. #E.adQ .. ' real=' .. #q .. ' gone=[' .. table.concat(gone, ',') .. '] unseen=[' .. table.concat(unseen, ',') .. ']')
    end
    E.adQ = q
    E.adCount = #q
end

-- строка "Объявление: ... Отправил: Ник"
function E.adSentEvent(nick)
    local now = os.clock()
    local p = E.adSentPend
    if p then   -- предыдущая "Отправил" так и не получила строку "Проверил сотрудник"
        E.adStat.nocheck = E.adStat.nocheck + 1
        E.adqLog('SENT_WITHOUT_CHECKER', p.nick)
    end
    local k = adKey(nick)
    local g = E.adGone[k]
    if g and g.n > 0 and now - g.at < GONE_TTL then
        g.n = g.n - 1
        E.adStat.credit = E.adStat.credit + 1
        E.adqLog('SENT_ALREADY_SYNCED', nick)
    elseif not E.adRemove(nick) then
        E.adStat.unmatched = E.adStat.unmatched + 1
        E.adqLog('SENT_NOT_IN_QUEUE', nick .. ' queue=' .. E.adCount)
    end
    E.adSentPend = { nick = nick, at = now }
end
-- строка "Проверил сотрудник Радио24: Имя"
function E.adCheckedEvent(name)
    local p = E.adSentPend
    if p and os.clock() - p.at < CHECK_TTL then
        E.adSentPend = nil
        E.adStat.checked = E.adStat.checked + 1
    end
end

local function adOff()
    return E.editBlocked() or (type(cfg) == 'table' and not cfg.enabled)
        or (type(GUARD) == 'table' and GUARD.locked and not GUARD.dev)
end

-- Разбор строки чата. Возвращает true, только если вместо синей строки сервера выведена строка хелпера:
-- тогда обёртка onServerMessage (common/core/ether/hooks_02_commands_install.lua) скрывает синюю строку.
function E.onAdNotice(text)
    if adOff() then return false end
    local nick, id = E.parseAdNotice(text)
    if nick then
        local nth = E.adPush(nick)
        if E.cfg.adNotify == false then return false end
        E.adPending = os.clock()
        local who = nick .. (id and ('[' .. id .. ']') or '')
        local vk = E.cfg.hkEdit or 0
        local msg
        if vk > 0 then msg = 'Новое объявление от ' .. who .. '. Нажмите ' .. E.hkName(vk) .. ', чтобы открыть /edit и отредактировать.'
        else msg = 'Новое объявление от ' .. who .. '. Откройте /edit, чтобы отредактировать.' end
        msg = msg .. ' Необработанных: ' .. (E.adCount or 0)
        if nth > 1 then msg = msg .. ' (от ' .. nick .. ': ' .. nth .. ')' end
        msg = msg .. '.'
        if type(sayE) ~= 'function' then return false end
        return pcall(sayE, tr(msg), 0xFFE6E6E6) and true or false
    end
    local sent = E.parseAdSent(text)
    if sent then E.adSentEvent(sent); return false end
    local who = E.parseAdChecked(text)
    if who then E.adCheckedEvent(who) end
    return false
end

local prev = {}
pcall(lua_thread.create, function()
    while true do
        wait(0)
        pcall(function()
            if type(isKeyDown) ~= 'function' then return end
            if E.hkCap then   -- режим назначения: ждём любую клавишу
                if os.clock() - (E.hkCapT or 0) > 10 then E.hkCap = nil; return end
                for vk = 8, 222 do
                    local down = isKeyDown(vk)
                    if down and not prev[vk] and not SKIP[vk] then
                        prev[vk] = true
                        if vk ~= 0x1B then E.cfg[E.hkCap] = vk; E.save() end
                        E.hkCap = nil
                        return
                    end
                    prev[vk] = down
                end
                return
            end
            for _, h in ipairs(E.HK_LIST) do
                local vk = E.cfg[h.id]
                if vk and vk > 0 then
                    local down = isKeyDown(vk)
                    if down and not prev[vk] then E.hkFire(h) end
                    prev[vk] = down
                end
            end
        end)
    end
end)

-- таймеры очереди: "Отправил" без строки "Проверил сотрудник" и устаревшие записи E.adGone
pcall(lua_thread.create, function()
    while true do
        wait(1000)
        pcall(function()
            local p = E.adSentPend
            if p and os.clock() - p.at >= CHECK_TTL then
                E.adSentPend = nil
                E.adStat.nocheck = E.adStat.nocheck + 1
                E.adqLog('SENT_WITHOUT_CHECKER', p.nick)
            end
            for k, g in pairs(E.adGone) do
                if os.clock() - g.at >= GONE_TTL then E.adGone[k] = nil end
            end
        end)
    end
end)
