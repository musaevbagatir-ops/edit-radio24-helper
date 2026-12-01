-- Radio24 Ether / forum, часть 2 из 2: загрузка темы заявок, кэш, занято или свободно, свободное время, текст заявки.
-- Файл можно перезагрузить без перезапуска скрипта: /adreload forum (меню разработчика).
local E = ETHER
local F = E.forum
if not F or not F.parsePage then return end

F.file = E.dir .. 'radio24_ether_forum.txt'
local openW = r24OpenW or function(p, m) return io.open(p, m) end
local UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'

-- ===== кэш (чтобы вкладка сразу показывала данные после запуска) =====
local function clean(s) return (tostring(s or ''):gsub('[|\r\n]', ' ')) end
function F.save()
    E.mkdir()
    local f = openW(F.file, 'w')
    if not f then return end
    f:write('T|', tostring(F.at), '|', tostring(F.pages or 0), '|', tostring(F.posts or 0), '\n')
    for _, a in ipairs(F.apps) do
        f:write(string.format('A|%s|%s|%s|%s|%d|%d\n', clean(a.id), clean(a.nick), clean(a.theme), clean(a.pos), a.at, a.post or 0))
    end
    f:close()
end
function F.load()
    pcall(r24RecoverFile, F.file)
    local f = io.open(F.file, 'r')
    if not f then return end
    local apps = {}
    for line in f:lines() do
        line = line:gsub('\r', '')
        local at, pg, ps = line:match('^T|(%d+)|(%d+)|(%d+)$')
        if at then F.at, F.pages, F.posts = tonumber(at), tonumber(pg), tonumber(ps)
        else
            local id, nick, theme, pos, a, post = line:match('^A|([^|]*)|([^|]*)|([^|]*)|([^|]*)|(%d+)|(%d+)$')
            if id then
                a = tonumber(a)
                local _, _, _, h, mi = F.fields(a)
                apps[#apps + 1] = { id = id, nick = nick, author = nick, theme = theme, pos = pos, at = a, post = tonumber(post), h = h, mi = mi, dated = true }
            end
        end
    end
    f:close()
    F.apps = apps
end

-- ===== время и статус =====
function F.now() return os.time() + (E.cfg.fOff or 0) * 60 end   -- «сейчас» по часам компьютера с поправкой на время в игре
function F.dur() return (E.cfg.fDur or 30) * 60 end
function F.hm(epoch) local _, _, _, h, mi = F.fields(epoch); return string.format('%02d:%02d', h, mi) end
function F.dmy(epoch) local y, m, d = F.fields(epoch); return string.format('%02d.%02d.%04d', d, m, y) end
function F.isMine(a)
    local me = F.nk(E.nick())
    return me ~= '' and (F.nk(a.nick) == me or F.nk(a.author or '') == me)
end
function F.sorted()
    local l = {}
    for _, a in ipairs(F.apps) do l[#l + 1] = a end
    table.sort(l, function(x, y) return x.at < y.at end)
    return l
end
function F.today(now)
    local ty, tm, td = F.fields(now or F.now())
    local out = {}
    for _, a in ipairs(F.sorted()) do
        local y, m, d = F.fields(a.at)
        if y == ty and m == tm and d == td then out[#out + 1] = a end
    end
    return out
end
function F.later(now)   -- заявки на завтра и позже
    local ty, tm, td = F.fields(now or F.now())
    local limit = F.epoch(ty, tm, td, 0, 0, F.MSK) + 86400
    local out = {}
    for _, a in ipairs(F.sorted()) do if a.at >= limit then out[#out + 1] = a end end
    return out
end
function F.state(a, now)   -- 'wait' | 'live' | 'done' и секунды до начала / до конца / с конца
    now = now or F.now()
    if now < a.at then return 'wait', a.at - now end
    if now < a.at + F.dur() then return 'live', a.at + F.dur() - now end
    return 'done', now - (a.at + F.dur())
end
function F.current(now)   -- заявка, чьё время идёт прямо сейчас
    now = now or F.now()
    for _, a in ipairs(F.sorted()) do
        if now >= a.at and now < a.at + F.dur() then return a end
    end
end
function F.nextApp(now)
    now = now or F.now()
    for _, a in ipairs(F.sorted()) do if a.at > now then return a end end
end
function F.conflict(t, skipMine)   -- ближайшая заявка ближе, чем длина эфира, к моменту t
    local best, bd
    for _, a in ipairs(F.apps) do
        local d = math.abs(a.at - t)
        if d < F.dur() and not (skipMine and F.isMine(a)) and (not bd or d < bd) then best, bd = a, d end
    end
    return best
end
function F.freeSlots(n, now)   -- ближайшие свободные времена с шагом 5 минут
    now = now or F.now()
    local out = {}
    local t = math.ceil(now / 300) * 300
    for _ = 1, 144 do
        if not F.conflict(t) then
            out[#out + 1] = t
            if #out >= n then break end
        end
        t = t + 300
    end
    return out
end
function F.planned(hm)   -- "чч:мм" -> момент на ближайшее такое время (если сегодня уже прошло, то завтра)
    local h, mi = F.parseHM(hm)
    if not h then return nil end
    local now = F.now()
    local y, m, d = F.fields(now)
    local at = F.epoch(y, m, d, h, mi, F.MSK)
    if at < now - 60 then at = at + 86400 end
    return at
end
function F.syncServer(hm)   -- время в игре сейчас (чч:мм) -> поправка к часам компьютера, минуты
    local h, mi = F.parseHM(hm)
    if not h then return nil, 'Введи время как чч:мм.' end
    local _, _, _, ph, pm = F.fields(os.time())
    local diff = (h * 60 + mi) - (ph * 60 + pm)
    while diff > 720 do diff = diff - 1440 end
    while diff < -720 do diff = diff + 1440 end
    E.cfg.fOff = diff
    E.save()
    return diff
end
function F.warnNow()   -- строка-предупреждение для начала эфира или nil
    if F.at == 0 or os.time() - F.at > 1800 then return nil end
    local c = F.conflict(F.now(), true)
    if not c then return nil end
    return string.format('На форуме есть заявка на %s (%s, %s): эфир может пересечься.', F.hm(c.at), c.nick, c.theme)
end
function F.buildText(theme, pos, at, oneLine)   -- готовый текст заявки по шаблону темы
    local f = { 'Тема: ' .. theme, 'Должность: ' .. pos, 'Время: ' .. F.hm(at), 'Дата: ' .. F.dmy(at) }
    return table.concat(f, oneLine and ', ' or '\n')
end

-- ===== загрузка (внутри lua_thread) =====
local function fetch(url)
    local tmp = E.dir .. 'radio24_forum_tmp.dat'
    pcall(os.remove, tmp); pcall(os.remove, tmp .. '.done')
    pcall(ffi.cdef, 'unsigned int WinExec(const char* cmd, unsigned int show);')
    local cmd = 'cmd /c curl.exe -s -L --ssl-no-revoke -m 30 -A "' .. UA .. '" -H "Accept-Language: ru-RU,ru;q=0.9" -o "' .. tmp
        .. '" "' .. url .. '" & echo 1> "' .. tmp .. '.done"'
    pcall(function() ffi.C.WinExec(cmd, 0) end)
    for _ = 1, 90 do
        wait(500)
        local d = io.open(tmp .. '.done', 'rb')
        if d then d:close(); break end
    end
    pcall(os.remove, tmp .. '.done')
    local s
    local f = io.open(tmp, 'rb')
    if f then s = f:read('*a'); f:close() end
    pcall(os.remove, tmp)
    if not s or #s == 0 then
        local ok, requests = pcall(require, 'requests')
        if ok and requests then
            local ok2, r = pcall(function() return requests.get(url, { headers = { ['User-Agent'] = UA } }) end)
            if ok2 and r and r.status_code == 200 and r.text and #r.text > 0 then s = r.text end
        end
    end
    if s and #s == 0 then s = nil end
    return s
end

function F.doRefresh()
    local first = fetch(F.URL)
    if not first then F.err = 'Форум не ответил. Проверь интернет и попробуй позже.'; return end
    if F.blocked(first) then F.err = F.blockReason(first); return end
    local last = F.lastPage(first)
    local pages = {}
    if last > 1 then
        local pl = fetch(F.URL .. 'page-' .. last)
        if not pl or F.blocked(pl) then F.err = 'Не удалось загрузить последнюю страницу темы (' .. last .. ').'; return end
        if last > 2 then
            local pp = fetch(F.URL .. 'page-' .. (last - 1))
            if pp and not F.blocked(pp) then pages[#pages + 1] = pp end
        end
        pages[#pages + 1] = pl
    else
        pages[1] = first
    end
    local apps, posts, seen = {}, 0, {}
    for _, html in ipairs(pages) do
        local list, n = F.parsePage(html)
        posts = posts + n
        for _, x in ipairs(list) do
            local key = (x.id ~= '') and x.id or (x.nick .. x.at)
            if not seen[key] then seen[key] = true; apps[#apps + 1] = x end
        end
    end
    if posts == 0 then F.err = F.blockReason(pages[#pages]); return end
    F.apps, F.at, F.pages, F.posts, F.err = apps, os.time(), last, posts, ''
    pcall(F.save)
end

function F.refresh(force)   -- не чаще раза в минуту и не чаще кэша (настройка), force - по кнопке
    if F.busy then return end
    if not force then
        if os.clock() - (F.tryAt or -999) < 60 then return end
        if F.at > 0 and os.time() - F.at < (E.cfg.fCache or 5) * 60 then return end
    end
    F.busy, F.tryAt, F.err = true, os.clock(), ''
    local ok = pcall(lua_thread.create, function()
        local okp, e = pcall(F.doRefresh)
        F.busy = false
        if not okp then F.err = 'Внутренняя ошибка: ' .. tostring(e):sub(1, 120); E.logErr('forum', e) end
    end)
    if not ok then F.busy = false; F.err = 'Не удалось запустить загрузку.' end
end

pcall(F.load)
