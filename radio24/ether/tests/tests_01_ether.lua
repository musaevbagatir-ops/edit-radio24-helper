-- Radio24 Ether / tests: тесты разборщиков эфиров (как /adtest у эдита): строки сервера, заявки на форуме, время.
-- /adethtest (только разработчик) или меню разработчика -> Выпуск и тесты. Свои строки: файл radio24_ether_samples.txt (создаётся сам),
-- формат: ожидание, TAB, строка. Ожидания: enter leave callsoff notair tel host none ad:Ник sent:Ник checked:Ник caller:ID:Ник:T (T - подключён, F - нет).
-- Файл можно перезагрузить без перезапуска скрипта: /adreload etests (меню разработчика).
local E = ETHER
local tr = E.tr
local openW = r24OpenW or function(p, m) return io.open(p, m) end
E.SAMPLES = E.dir .. 'radio24_ether_samples.txt'

local DEFAULT = {
    'enter\tВы вошли в эфир',
    'leave\tВы закончили эфир',
    'callsoff\tИгрок Ivan_Petrov закончил принятие звонков',
    'notair\tВы должны быть в эфире',
    'tel\t[Тел] Ivan_Petrov[353]: Здравствуйте',
    'host\t[NEWS] Misha_Hennessy: Добрый день',
    'caller:353:Ivan_Petrov:F\tРадиослушатель Ivan_Petrov пытается дозвониться в эфир. Принять звонок /incas 353.',
    'caller:353:Ivan_Petrov:T\t[Тел] Ivan_Petrov[353]: Привет',
    'ad:Ivan_Petrov\t[R] Пришло новое объявление от Ivan_Petrov[44] | Подробнее /edit',
    'ad:Lil_Chromee\t[R] Пришло новое объявление от Lil_Chromee[305] | Подробнее /edit',
    'sent:Riley_Henson\tVIP Объявление: Продам а/с "Звёзды над головой". Цена: договорная.. Отправил: Riley_Henson (тел. 6666)',
    'sent:Vladislav_Filipas\tОбъявление: Куплю а/м "BMW X7M". Бюджет: свободный. Отправил: Vladislav_Filipas (тел. 989842)',
    'checked:Miniato_Casanova\tПроверил сотрудник Радио24: Miniato_Casanova',
    'none\tОбычная строка чата про эфир без команд',
}

local function samples()
    if not io.open(E.SAMPLES, 'r') then
        E.mkdir()
        local f = openW(E.SAMPLES, 'w')
        if f then
            f:write('# ожидание TAB строка (UTF-8). Сюда можно вставлять реальные строки из лога шпиона.\n')
            for _, l in ipairs(DEFAULT) do f:write(l, '\n') end
            f:close()
        end
    end
    local out = {}
    local f = io.open(E.SAMPLES, 'r')
    if not f then for _, l in ipairs(DEFAULT) do out[#out + 1] = l end return out end
    for line in f:lines() do
        line = line:gsub('\r', '')
        if line:match('^[^#%s][^\t]*\t.+') then out[#out + 1] = line end
    end
    f:close()
    return out
end

local function checkLine(expect, text)
    local t = tr(text)
    local clean = (t:gsub('{%x%x%x%x%x%x}', ''))
    if expect == 'none' then
        local k, f, c, a = E.lineKind(t), E.feedKind(clean), E.parseCallerLine(t), E.parseAdNotice(t)
        if k or f or c or a then return false, 'ожидалось «ничего», разобрано: ' .. tostring(k or f or (c and 'звонок') or a) end
        return true
    elseif expect:match('^ad:') then
        local got = E.parseAdNotice(t)
        return got == expect:sub(4), 'получено: ' .. tostring(got)
    elseif expect:match('^checked:') then
        local got = E.parseAdChecked(t)
        return got == expect:sub(9), 'получено: ' .. tostring(got)
    elseif expect:match('^sent:') then
        local got = E.parseAdSent(t)
        return got == expect:sub(6), 'получено: ' .. tostring(got)
    elseif expect:match('^caller:') then
        local id, name, con = expect:match('^caller:(%d+):([%w_]+):(%a)$')
        local r = E.parseCallerLine(t)
        if not r then return false, 'звонок не распознан' end
        local ok = (r.id == tonumber(id)) and r.name == name and (r.connected == (con == 'T'))
        return ok, string.format('получено: id=%s ник=%s подключён=%s', tostring(r.id), tostring(r.name), tostring(r.connected))
    elseif expect == 'tel' or expect == 'host' then
        local got = E.feedKind(clean)
        return got == expect, 'получено: ' .. tostring(got)
    end
    local got = E.lineKind(t)
    return got == expect, 'получено: ' .. tostring(got)
end

local HTML = [==[
<html><body>
<article class="message message--post js-post js-inlineModContainer " data-author="Misha Hennessy" data-content="post-1001" id="js-post-1001">
<header><time class="u-dt" datetime="2026-07-03T14:20:11+0300" data-timestamp="@TS1@" data-time="14:20">3 июля</time></header>
<div class="bbWrapper">Тема: Погода<br />
Должность: Помощник редактора<br />
Время: 14:55<br />
Дата: 03.07.2026</div>
</article>
<article class="message message--post js-post" data-author="Ivan_Petrov" data-content="post-1002" id="js-post-1002">
<time class="u-dt" data-timestamp="@TS2@">x</time>
<div class="bbWrapper">Тема: Новости, Должность: Редактор, Время: 12^20, Дата: 03.07.2026</div>
</article>
<article class="message message--post js-post" data-author="Anna_Lee" data-content="post-1003" id="js-post-1003">
<time class="u-dt" data-timestamp="@TS3@">x</time>
<div class="bbWrapper"><blockquote class="bbCodeBlock"><div>Тема: Старое<br />Время: 10:00</div></blockquote>Согласна, тоже хочу.</div>
</article>
<article class="message message--post js-post" data-author="Olga_Ray" data-content="post-1004" id="js-post-1004">
<time class="u-dt" data-timestamp="@TS3@">x</time>
<div class="bbWrapper">Тема: Здоровье&nbsp;и спорт<br />Должность: Оператор<br />Время: 17: 20</div>
</article>
</body></html>]==]

function E.selfTest()
    local res = {}
    local function add(name, ok, detail) res[#res + 1] = { name = name, ok = ok and true or false, detail = detail } end
    for _, line in ipairs(samples()) do
        local expect, text = line:match('^([^\t]+)\t(.*)$')
        if expect then
            local okc, ok, d = pcall(checkLine, expect, text)
            if okc then add(expect .. ': ' .. text:sub(1, 60), ok, d) else add(expect .. ': ' .. text:sub(1, 60), false, 'ошибка: ' .. tostring(ok)) end
        end
    end
    local F = E.forum
    if not (F and F.parsePage) then add('заявки на форуме', false, 'часть forum не загружена'); return res end
    -- время и дата
    local function eq(name, got, want) add(name, got == want, 'получено: ' .. tostring(got) .. ', ожидалось: ' .. tostring(want)) end
    local h, m = F.parseHM('14:55'); eq('время 14:55', h .. ':' .. m, '14:55')
    h, m = F.parseHM('12^20'); eq('время 12^20', h .. ':' .. m, '12:20')
    h, m = F.parseHM('17: 20'); eq('время 17: 20', h .. ':' .. m, '17:20')
    h, m = F.parseHM('1455'); eq('время 1455', h .. ':' .. m, '14:55')
    eq('время 25:00 отвергается', F.parseHM('25:00'), nil)
    local d, mo, y = F.parseDMY('03.07.2026'); eq('дата 03.07.2026', d .. '.' .. mo .. '.' .. y, '3.7.2026')
    d, mo, y = F.parseDMY('3/7/26'); eq('дата 3/7/26', d .. '.' .. mo .. '.' .. y, '3.7.2026')
    d, mo, y = F.parseDMY('3 июля 2026'); eq('дата 3 июля 2026', d .. '.' .. mo .. '.' .. y, '3.7.2026')
    eq('эпоха 1970-01-01 03:00 МСК', F.epoch(1970, 1, 1, 3, 0, 10800), 0)
    eq('эпоха 2000-03-01 UTC', F.epoch(2000, 3, 1, 0, 0, 0), 951868800)
    local fy, fm, fd, fh = F.fields(951868800, 0); eq('поля 2000-03-01 00', fy .. '-' .. fm .. '-' .. fd .. ' ' .. fh, '2000-3-1 0')
    -- страница форума
    local html = HTML:gsub('@TS1@', '@TSV1@'):gsub('@TS2@', '@TSV2@'):gsub('@TS3@', '@TSV3@')
    html = html:gsub('@TSV1@', tostring(1783077611)):gsub('@TSV2@', tostring(1783077900)):gsub('@TSV3@', tostring(1783078200))
    local apps, posts = F.parsePage(html)
    eq('страница: сообщений', posts, 4)
    eq('страница: заявок (цитата и ответ не считаются)', #apps, 3)
    local a = apps[1] or {}
    eq('заявка 1: тема', a.theme, 'Погода'); eq('заявка 1: должность', a.pos, 'Помощник редактора')
    eq('заявка 1: ник', a.nick, 'Misha Hennessy'); eq('заявка 1: момент (14:55 МСК 03.07.2026)', a.at, 1783079700)
    a = apps[2] or {}
    eq('заявка 2: тема в одну строку', a.theme, 'Новости'); eq('заявка 2: время 12^20', a.h and (a.h .. ':' .. a.mi), '12:20')
    a = apps[3] or {}
    eq('заявка 3: тема с nbsp', a.theme, 'Здоровье и спорт'); eq('заявка 3: время 17: 20', a.h and (a.h .. ':' .. a.mi), '17:20')
    eq('заявка 3: дата взята из времени сообщения', a.dated, false)
    -- конфликты и свободное время (на копии данных)
    local keepApps, keepDur, keepOff = F.apps, E.cfg.fDur, E.cfg.fOff
    E.cfg.fDur, E.cfg.fOff = 30, 0
    F.apps = { { id = 'x', nick = 'Test_Nick', author = 'Test_Nick', theme = 'T', pos = '', at = 1800000000, post = 0, h = 0, mi = 0 } }
    eq('конфликт: на 20 минут позже', F.conflict(1800000000 + 1200) ~= nil, true)
    eq('конфликт: ровно через 30 минут свободно', F.conflict(1800000000 + 1800), nil)
    local fs = F.freeSlots(3, 1800000000 - 600)
    eq('свободное время: после 15 минут до заявки ничего рядом', fs[1] and (fs[1] <= 1800000000 - 1800 or fs[1] >= 1800000000 + 1800), true)
    F.apps, E.cfg.fDur, E.cfg.fOff = keepApps, keepDur, keepOff
    return res
end

function E.runSelfTest()
    local okc, res = pcall(E.selfTest)
    if not okc then E.say('Тесты эфиров: ошибка ' .. tostring(res)); return end
    local bad = 0
    for _, r in ipairs(res) do if not r.ok then bad = bad + 1 end end
    E.say('Тесты эфиров: пройдено ' .. (#res - bad) .. ' из ' .. #res .. (bad > 0 and (', провалено ' .. bad .. ':') or '.'))
    local shown = 0
    for _, r in ipairs(res) do
        if not r.ok and shown < 6 then shown = shown + 1; E.say('  ' .. r.name .. ' - ' .. tostring(r.detail)) end
    end
end

pcall(lua_thread.create, function()
    while type(isSampAvailable) == 'function' and not isSampAvailable() do wait(300) end
    wait(3000)
    pcall(sampRegisterChatCommand, 'adethtest', function()
        if type(GUARD) == 'table' and GUARD.dev then E.runSelfTest() end
    end)
end)
