-- Radio24 Ether / data, часть 4 из 4: статистика эфиров по дням, сессия эфира, сохранение чата эфира в файл.
local E = ETHER

E.statsFile = E.dir .. 'radio24_ether_stats.txt'
E.stats = {}   -- по порядку: { day, t0, t1, theme, peak, tel, callers }
local function clean(s) return (tostring(s or ''):gsub('[|\r\n]', ' ')) end

function E.statsLoad()
    local f = io.open(E.statsFile, 'r')
    if not f then return end
    for line in f:lines() do
        line = line:gsub('\r', '')
        local d, a, b, th, pk, tl, cl = line:match('^([^|]*)|(%d+)|(%d+)|([^|]*)|(%d+)|(%d+)|(%d+)$')
        if d then E.stats[#E.stats + 1] = { day = d, t0 = tonumber(a), t1 = tonumber(b), theme = th, peak = tonumber(pk), tel = tonumber(tl), callers = tonumber(cl) } end
    end
    f:close()
end
function E.statsSave()
    E.mkdir()
    local f = r24OpenW(E.statsFile, 'w')
    if not f then return end
    for i = math.max(1, #E.stats - 399), #E.stats do
        local s = E.stats[i]
        f:write(string.format('%s|%d|%d|%s|%d|%d|%d\n', s.day, s.t0, s.t1, clean(s.theme), s.peak or 0, s.tel or 0, s.callers or 0))
    end
    f:close()
end

-- сессия: от «Вы вошли в эфир» до «Вы закончили эфир»
function E.sessStart()
    if E.st.sess then return end
    local th = E.THEMES and E.THEMES[E.st.theme or 0]
    E.st.sess = { t0 = os.time(), theme = th and th.name or 'Без темы', peak = 0, tel = 0, pzDone = false }
end
function E.sessEnd()
    local s = E.st.sess
    if not s then return end
    E.st.sess = nil
    if os.time() - s.t0 < 20 then return end   -- заход меньше 20 секунд не считаем
    E.stats[#E.stats + 1] = { day = os.date('%Y-%m-%d', s.t0), t0 = s.t0, t1 = os.time(), theme = s.theme, peak = s.peak or 0, tel = s.tel or 0, callers = #E.st.callers }
    E.statsSave()
end

-- сводка за последние n дней (новые сверху)
function E.statsDays(n)
    local by, order = {}, {}
    for i = #E.stats, 1, -1 do
        local s = E.stats[i]
        local d = by[s.day]
        if not d then
            if #order >= n then break end
            d = { day = s.day, n = 0, secs = 0, peak = 0, tel = 0, callers = 0 }
            by[s.day] = d
            order[#order + 1] = d
        end
        d.n = d.n + 1
        d.secs = d.secs + math.max(0, s.t1 - s.t0)
        d.peak = math.max(d.peak, s.peak)
        d.tel = d.tel + s.tel
        d.callers = d.callers + s.callers
    end
    return order
end

-- чат эфира в файл: radio24\config\ether\chats\chat_ДАТА.txt (кодировка CP1251, открывается блокнотом)
function E.exportChat()
    local feed = E.st.feed
    if #feed == 0 then E.say('Чат эфира пуст: сохранять нечего.'); return end
    E.mkdir()
    pcall(createDirectory, E.dir .. 'chats')
    local name = 'chat_' .. os.date('%Y%m%d_%H%M%S') .. '.txt'
    local f = io.open(E.dir .. 'chats\\' .. name, 'wb')
    if not f then E.say('Не удалось сохранить чат эфира.'); return end
    local lab = { tel = 'слушатель', host = 'ведущий', me = 'я' }
    for _, m in ipairs(feed) do
        f:write(os.date('%H:%M:%S', m.t), ' [', E.tr(lab[m.kind or 'tel'] or '?'), '] ', m.text, '\r\n')
    end
    f:close()
    E.say('Чат эфира сохранён: radio24\\config\\ether\\chats\\' .. name)
end

pcall(r24RecoverFile, E.statsFile)
E.statsLoad()
