-- radio24/common/core/state.lua: состояние, статистика правок, буферы, служебные функции. Строки оригинала 2307-2458. Общее окружение модулей, см. radio24_helper.lua
---------------------------------------------------------------------
-- Состояние
--   screen: idle | list | wait | actions | edit | delete | admin
---------------------------------------------------------------------
S = {
    screen = 'idle', msg = '',
    -- текущее объявление (диалог-меню держим открытым, пока человек выбирает)
    menu = nil,            -- { id, opts = {send,edit,delete,admin}, nick }
    author = '', original = '', variants = {}, notes = {}, info = {}, reject = {}, blocked = false,
    -- список объявлений
    listId = nil, items = {},
    -- цепочка действий после нажатия "Принять"
    stage = nil, pendingText = '', stageAt = 0, stageNick = '',
    closing = -100, waitAt = 0, backAt = 0, listAt = 0,
    wantTab = nil,
    -- диагностика
    hookCount = 0, lastTitle = '', lastStyle = -1, lastErr = '',
}
spy = false
SEND_DELAY, INPUT_DELAY = 450, 350
AUTO_DELAY, AUTO_COOLDOWN = AUTO_DELAY or 500, AUTO_COOLDOWN or 0.679   -- v7.33: скорость как у разработчика (/adm -> Скорость)   -- задержки автоответов серверу (мс): слишком быстрые ответы сервер игнорирует
ED = { day = '', cur = '', last = 0, srv = nil, list = {}, pdN = 0, pdV = 0, pdSeen = nil, pdAt = 0 }   -- правки за текущие серверные сутки; pdN/pdV - обычные/VIP за ПД (сбрасываются только при получении ПД), pdSeen - серверное число, с которым сверены
-- local winStats, winEdits

function edSave()
    pcall(function()
        local f = r24OpenW(cfgPath('radio24_edits.txt'), 'wb')
        if not f then return end
        f:write('#\t', u8(ED.day), '\t', tostring(ED.last), '\n')
        f:write('@\t', tostring(ED.pdN or 0), '\t', tostring(ED.pdV or 0), '\t', ED.pdSeen and tostring(ED.pdSeen) or '', '\t', tostring(ED.pdAt or 0), '\n')
        for _, e in ipairs(ED.list) do
            f:write(tostring(e.ts), '\t', u8(flat(e.nick)), '\t', u8(flat(e.orig)), '\t', u8(flat(e.final)), '\t',
                e.ok == nil and '' or (e.ok and '1' or '0'), '\t', e.vip and '1' or '', '\n')
        end
        f:close()
    end)
end

function edLoad()
    pcall(function()
        local f = io.open(cfgPath('radio24_edits.txt'), 'rb')
        if not f then return end
        for line in f:lines() do
            local d, l = line:match('^#\t(.-)\t(%d*)$')
            if d then
                ED.day, ED.last = u8:decode(d), tonumber(l) or 0
            elseif line:sub(1, 2) == '@\t' then
                local pn, pv, ps, pa = line:match('^@\t(%d+)\t(%d+)\t(%d*)\t(%d+)$')
                if pn then ED.pdN, ED.pdV, ED.pdSeen, ED.pdAt = tonumber(pn), tonumber(pv), tonumber(ps), tonumber(pa) end
            else
                local ts, n, o, fi, ok, vp = line:match('^(%d+)\t(.-)\t(.-)\t(.-)\t(%d?)\t?(%d?)$')
                if ts then
                    local okv
                    if ok == '1' then okv = true elseif ok == '0' then okv = false end
                    ED.list[#ED.list + 1] = { ts = tonumber(ts), nick = u8:decode(n), orig = u8:decode(o),
                        final = u8:decode(fi), ok = okv, vip = (vp == '1') or nil }
                end
            end
        end
        f:close()
    end)
end

-- Данные старше ~1,5 суток (скрипт долго не запускали, серверная дата не обновилась) сбрасываем
function edStale()
    local d, m, y = tostring(ED.day or ''):match('^(%d+)%.(%d+)%.(%d+)$')
    if not d then return false end
    local t0 = os.time({ day = tonumber(d), month = tonumber(m), year = tonumber(y), hour = 12 })
    if t0 and os.time() - t0 > 36 * 3600 then
        ED.day, ED.cur, ED.last, ED.srv, ED.list = '', '', 0, nil, {}
        edSave()
        return true
    end
    return false
end

-- Новый день определяется по СЕРВЕРНОЙ дате (из статистики персонажа, "Текущая дата").
-- Запасной признак: серверный счётчик "отредактировано за сегодня" стал меньше прежнего.
function edDay(date, cnt)
    local reset = false
    if date and date ~= '' then
        if ED.day ~= '' and ED.day ~= date then reset = true end
        ED.day, ED.cur = date, date
    elseif cnt and ED.cur == '' and ED.last > 0 and cnt < ED.last then
        reset = true
    end
    if reset then ED.list = {}; ED.last = 0 end
    if cnt then ED.last = cnt end
    edSave()
    return reset
end

function edAdd(nick, orig, final, vip)   -- vip: объявление было с меткой [VIP] в списке (за него платят больше, считает мини-панель)
    ED.list[#ED.list + 1] = { ts = os.time(), nick = nick or '', orig = orig or '', final = final or '', vip = vip and true or nil }
    if #ED.list > 500 then table.remove(ED.list, 1) end
    if vip then ED.pdV = (ED.pdV or 0) + 1 else ED.pdN = (ED.pdN or 0) + 1 end   -- заработок за ПД: правка засчитана сразу, при отказе сервера вернём в edMark
    if ED.pdSeen then ED.pdSeen = ED.pdSeen + 1 end
    edSave()
end

function edMark(ok)
    local e = ED.list[#ED.list]
    if e then
        e.ok = ok
        if ok == false and not e.pdBack then   -- правка не прошла: убираем её из заработка за ПД
            e.pdBack = true
            if e.vip then ED.pdV = math.max(0, (ED.pdV or 0) - 1) else ED.pdN = math.max(0, (ED.pdN or 0) - 1) end
            if ED.pdSeen then ED.pdSeen = math.max(0, ED.pdSeen - 1) end
        elseif ok ~= false and e.pdBack then   -- повтор удался: возвращаем
            e.pdBack = nil
            if e.vip then ED.pdV = (ED.pdV or 0) + 1 else ED.pdN = (ED.pdN or 0) + 1 end
            if ED.pdSeen then ED.pdSeen = ED.pdSeen + 1 end
        end
        edSave()
    end
end

-- ПД получен: заработок за ПД с нуля (за день не трогаем)
function edPdReset()
    ED.pdN, ED.pdV, ED.pdAt = 0, 0, os.time()
    edSave()
end

-- сверка со счётчиком сервера (/editstats): правки, сделанные вне хелпера, попадают в заработок за ПД как обычные;
-- новые сутки (счётчик сервера сильно упал) просто сдвигают точку сверки
function edPdSync(cnt)
    if not cnt then return end
    local seen = ED.pdSeen
    if seen == nil then ED.pdSeen = cnt
    elseif cnt > seen then ED.pdN = (ED.pdN or 0) + (cnt - seen); ED.pdSeen = cnt
    elseif seen - cnt > 5 then ED.pdSeen = cnt end
    edSave()
end

function myNick()
    local ok, n = pcall(function()
        local _, id = sampGetPlayerIdByCharHandle(PLAYER_PED)
        return sampGetPlayerNickname(id)
    end)
    return ok and n or ''
end

ADMIN_PRESETS = {
    'Опечатка',
    'Некорректно',
    'Нарушение правил',
    'Оскорбление',
    'Спам',
    'Подозрение на обман',
    'Запрещённая реклама',
    'Неверный формат',
    'Мат в объявлении',
    'Не по ПРО',
}
for i, r in ipairs(ADMIN_PRESETS) do ADMIN_PRESETS[i] = T(r) end

-- Причины удаления объявления: лимит сервера 20 символов (иначе текст сбрасывается, окно открывается заново)
DEL_REASONS = {
    'Опечатка',
    'Некорректно',
    'Нарушение ПРО',
    'Оскорбление',
    'Спам',
    'Подозрение на обман',
    'Запрещённая реклама',
    'Неверный формат',
    'Мат в объявлении',
    'Не по ПРО',
}
for i, r in ipairs(DEL_REASONS) do DEL_REASONS[i] = T(r) end

-- Сокращение любой причины (в т.ч. из S.reject / старого REASONS) до 20 символов
SHORT_KEYS = {
    { 'опечат', 'Опечатка' }, { 'некоррект', 'Некорректно' }, { 'оскорб', 'Оскорбление' },
    { 'нецензур', 'Мат в объявлении' }, { 'мат', 'Мат в объявлении' }, { 'спам', 'Спам' },
    { 'обман', 'Подозрение на обман' }, { 'мошенн', 'Подозрение на обман' },
    { 'реклам', 'Запрещённая реклама' }, { 'запрещ', 'Запрещённая реклама' },
    { 'формат', 'Неверный формат' }, { 'единых правил', 'Нарушение ПРО' }, { 'нарушени', 'Нарушение ПРО' },
}
function shortReason(r)
    r = trim(r or '')
    if #r <= 20 then return r end
    local l = lo(r)
    for _, k in ipairs(SHORT_KEYS) do
        if l:find(T(k[1]), 1, true) then return T(k[2]) end
    end
    return trim(r:sub(1, 20))
end


-- ===== строки чата с тегами =====
-- R24HELPER - общее (запуск, /adm, обновления, доступ), R24EDIT - /edit, R24ETHER - /nmenu.
-- sayT(вид, текст, цвет): вид 'H' | 'E' | 'R'; текст уже в CP1251 (через T). Тег цветной, дальше цвет текста.
CHAT_TAGS = { H = { 'R24HELPER', 0xFF33CCCC }, E = { 'R24EDIT', 0xFFFFAA33 }, R = { 'R24ETHER', 0xFFCC77FF } }
local function chatHex(c) return string.format('{%06X}', c % 0x1000000) end
function sayT(kind, text, color)
    local t = CHAT_TAGS[kind] or CHAT_TAGS.E
    text = tostring(text or '')
    -- единые названия модулей и в защищённом guard.lua (его не правим)
    text = text:gsub(T('недоступно: эдит и эфиры'), T('недоступно: /edit и /nmenu'))
    text = text:gsub(T('недоступно: эдит'), T('недоступно: /edit'))
    text = text:gsub(T('недоступно: эфиры'), T('недоступно: /nmenu'))
    local c = color or 0xFFE6E6E6
    sampAddChatMessage(chatHex(t[2]) .. '[' .. t[1] .. '] ' .. chatHex(c) .. text, c)
end
function sayH(text, color) sayT('H', text, color) end
function sayE(text, color) sayT('E', text, color) end
function sayR(text, color) sayT('R', text, color) end
-- say() без вида: тег выбирается по файлу, из которого вызвали (updates, guard, interface/hub, security/contracts, dev = общий; ether = /nmenu; остальное = /edit)
function say(text, color)
    local kind = 'E'
    pcall(function()
        -- идём вверх по стеку: пропускаем C-функции (pcall) и сам state.lua, берём первый файл-вызыватель
        for lvl = 2, 10 do
            local info = debug.getinfo(lvl, 'S')
            if not info then break end
            local src = tostring(info.source or ''):lower():gsub('\\', '/')
            if info.what ~= 'C' and not src:find('/core/state.lua', 1, true) then
                if src:find('/updates/', 1, true) or src:find('/security/guard', 1, true) or src:find('/interface/hub/', 1, true) or src:find('/radio24/dev/', 1, true) or src:find('devmenu', 1, true) or src:find('/security/contracts', 1, true) then kind = 'H'
                elseif src:find('/ether/', 1, true) then kind = 'R' end
                break
            end
        end
    end)
    sayT(kind, text, color)
end
-- /edit набрали, а хелпер эдита выключен или закрыт рангом: серверный /edit работает как обычно, в чат пишем почему окно не открылось
function editOffNotice()
    if os.clock() - (S.editOffAt or -10) < 1.5 then return end
    S.editOffAt = os.clock()
    if r24SrvLimited ~= nil and r24SrvLimited('edit') and not (GUARD and GUARD.access and GUARD.access.edit == false) then
        sayE(T('Хелпер /edit пока недоступен на этом сервере. Серверная команда работает как обычно.'), 0xFFFF6666)
    elseif GUARD and GUARD.access and GUARD.access.edit == false then
        sayE(T('Хелпер /edit недоступен: ранг заблокирован. Серверная команда работает как обычно.'), 0xFFFF6666)
    else
        sayE(T('Хелпер /edit выключен (включить: /adm -> Настройки). Серверная команда работает как обычно.'), 0xFFFFAA33)
    end
end

function setScreen(name, msg)
    S.screen = name
    S.msg = msg or ''
    S.waitAt = os.clock()
end

-- local win, srcBuf, editBuf, rejBuf, admBuf, filterBuf, ruleKeyBuf, ruleValBuf, ruleCtxBuf, ruleNegBuf, trFindBuf, trReplBuf, trCtxBuf, trNegBuf, srcEditBuf, ui
if okUi then
    win = imgui.new.bool(false)
    winStats = imgui.new.bool(false)
    winEdits = imgui.new.bool(false)
    srcBuf = imgui.new.char[512]()
    editBuf = imgui.new.char[512]()
    rejBuf = imgui.new.char[256]()
    admBuf = imgui.new.char[256]()
    filterBuf = imgui.new.char[64]()
    ruleKeyBuf = imgui.new.char[128]()
    ruleValBuf = imgui.new.char[128]()
    ruleCtxBuf = imgui.new.char[192]()
    ruleNegBuf = imgui.new.char[192]()
    trFindBuf = imgui.new.char[192]()
    trReplBuf = imgui.new.char[192]()
    trCtxBuf = imgui.new.char[192]()
    trNegBuf = imgui.new.char[192]()
    srcEditBuf = imgui.new.char[512]()
    nameBuf = imgui.new.char[96]()
    ui = {}
    for _, k in ipairs(BOOLS) do ui[k] = imgui.new.bool(cfg[k]) end
end

function setBuf(buf, text)
    local size = ffi.sizeof(buf)
    ffi.fill(buf, size, 0)
    local str = u8(text or '')
    ffi.copy(buf, str, math.min(#str, size - 1))
end

function getBuf(buf) return u8:decode(ffi.string(buf)) end

function isAutoText(text)
    for _, v in ipairs(S.variants) do
        if not v.mem and v.text == text then return true end
    end
    return false
end
