-- Radio24 Ether / core, часть 2 из 2: дни и счётчики, ник, подстановки в бинды, очередь отправки в /t.
local E = ETHER
-- локальные имена соседних частей (передаются через E._L)
if E._L.tr == nil then return end
local tr = E._L.tr

function E.today() return os.date('%Y-%m-%d') end
function E.rollDay()
    if E.cfg.day ~= E.today() then E.cfg.day = E.today(); E.cfg.cnt = {} end
end
function E.used(name) E.rollDay(); return E.cfg.cnt[name] or 0 end
function E.count(name) E.rollDay(); E.cfg.cnt[name] = (E.cfg.cnt[name] or 0) + 1; E.save() end

function E.nick()
    local n
    if type(myNick) == 'function' then
        local ok, r = pcall(myNick)
        if ok and type(r) == 'string' and r ~= '' then n = r end
    end
    if not n then
        local ok, id = pcall(function() local _, i = sampGetPlayerIdByCharHandle(PLAYER_PED); return i end)
        if ok and id then
            local ok2, nm = pcall(sampGetPlayerNickname, id)
            if ok2 and nm then n = nm end
        end
    end
    local s = (n or 'ведущий'):gsub('_', ' ')
    return s
end

-- подстановки в бинды: {nick} {nick2} {num} {winner} {theme}
function E.fmt(s)
    local nick = E.nick()
    local th = E.THEMES and E.THEMES[E.st.theme or 0]
    local map = { nick = nick, nick2 = ((E.st.nick2 or '') ~= '' and E.st.nick2) or nick, theme = th and th.name or '',
        num = E.cfg.num or '', winner = E.st.winner or '' }
    return (s:gsub('{(%w+)}', function(k) return map[k] end))
end
-- не хватает данных для подстановки? вернёт название поля
function E.missing(lines)
    for _, l in ipairs(lines or {}) do
        if l:find('{winner}', 1, true) and (E.st.winner or '') == '' then return 'победителя (поле «Победитель»)' end
        if l:find('{num}', 1, true) and (E.cfg.num or '') == '' then return 'свой игровой номер (поле «Мой номер»)' end
    end
end

-- отправка: очередь с паузой между сообщениями.
-- Потоки создаются ОДИН раз при загрузке (воркеры ниже), а не на каждый клик: создание потоков из кадра imgui и спящие потоки
-- при выгрузке скрипта - известный источник падений. Кнопки только кладут строки в очередь / задачи в E.jobs.
E.q = {}
function E.cmd(utf8) pcall(E.log, 'CMD>', utf8); pcall(sampSendChat, tr(utf8)) end
function E.push(cp1251)
    if #E.q >= 80 then E.log('WARN', 'очередь /t переполнена (80), строка пропущена'); return end
    E.q[#E.q + 1] = cp1251
    E.pump()
end
function E.pushU(utf8) E.push(tr(utf8)) end
function E.pushT(utf8, tag) E.pushU('/t ' .. E.withTag(utf8, tag)) end
function E.sendLine(line) E.pushT(E.fmt(line)) end
function E.pump() E.wake = true end   -- обрабатывает воркер ниже

-- антифлуд: сервер ответил «Не флудите» - строку, которую он не принял, отправляем ещё раз после паузы
function E.onFlood()
    E.log('FLOOD', 'сервер: «Не флудите»')
    local lq = E.lastQ
    if lq and not lq.ok and not lq.retried and os.clock() - lq.at < 3.5 then
        lq.retried = true
        table.insert(E.q, 1, lq.line)
        E.log('RETRY', 'повтор строки после «Не флудите»')
    end
    E.floodUntil = os.clock() + 2.5
end
function E.echoCheck(text)   -- эхо своей строки от сервера = она принята
    local lq = E.lastQ
    if lq and not lq.ok and lq.body ~= '' and type(text) == 'string' and text:find(lq.body, 1, true) then lq.ok = true; E.echoWorks = true end
end

pcall(lua_thread.create, function()   -- воркер очереди /t
    while true do
        wait(100)
        pcall(function()
            if #E.q == 0 then E.pumping = false; return end
            E.pumping = true
            while #E.q > 0 do
                if E.floodUntil and os.clock() < E.floodUntil then wait(100)
                else
                    local l = table.remove(E.q, 1)
                    local body = (l:gsub('^/[tT]%s*', ''):gsub('^%s*%[[^%]]*%]%s*', ''))
                    E.lastQ = { line = l, at = os.clock(), ok = false, body = (#body >= 4) and body or '' }
                    if #l > 250 then
                        E.log('WARN', 'строка длиннее 250 байт не отправлена (может вылететь игра): ' .. #l)
                        E.say('Строка слишком длинная (' .. #l .. ' символов), не отправлена: сократи реплику во вкладке «Темы и бинды».')
                    else
                        if #l > 144 then E.log('WARN', 'строка длиннее 144 символов, сервер может её обрезать: ' .. #l) end
                        E.logC('SEND', l)
                        local okc, e = pcall(sampSendChat, l)
                        if not okc then E.log('ERR', 'sampSendChat: ' .. tostring(e)) end
                    end
                    local dl = E.cfg.delay or 2200
                    if (E.bindLeft or 0) > 0 then   -- строки биндов начала и конца эфира идут с общей скоростью E.cfg.bindDelay
                        E.bindLeft = E.bindLeft - 1
                        dl = math.floor((E.cfg.bindDelay or 2.5) * 1000)
                    end
                    -- сервер иногда молча теряет строку (без «Не флудите»): нет эха своей строки - один повтор
                    local lqr, t0 = E.lastQ, os.clock()
                    while os.clock() - t0 < dl / 1000 do
                        wait(100)
                        if lqr and E.lastQ == lqr and E.echoWorks and not lqr.ok and not lqr.retried and lqr.body ~= ''
                            and os.clock() - lqr.at >= 1.8 and not (E.floodUntil and os.clock() < E.floodUntil) then
                            lqr.retried = true
                            table.insert(E.q, 1, lqr.line)
                            if (E.bindLeft or 0) > 0 then E.bindLeft = E.bindLeft + 1 end
                            E.log('RETRY', 'нет эха строки от сервера, повтор')
                        end
                    end
                end
            end
            E.pumping = false
        end)
    end
end)

-- задачи с ожиданием (вход в эфир, реплики по порядку, выход): выполняет один воркер, по одной
E.jobs = {}
function E.job(name, fn)
    if #E.jobs >= 10 then E.log('WARN', 'очередь задач переполнена, пропущено: ' .. tostring(name)); return false end
    E.jobs[#E.jobs + 1] = { name = name, fn = fn }
    return true
end
pcall(lua_thread.create, function()
    while true do
        wait(50)
        local j = table.remove(E.jobs, 1)
        if j then
            E.log('JOB', 'старт: ' .. j.name)
            local ok, e = pcall(j.fn)
            if ok then E.log('JOB', 'конец: ' .. j.name) else E.logErr('задача ' .. j.name, e) end
        end
    end
end)

pcall(r24RecoverFile, E.file)
E.load()
E.log('START', 'эфиры загружены, скрипт v' .. tostring((pcall(function() return thisScript().version end) and thisScript().version) or '?'))
