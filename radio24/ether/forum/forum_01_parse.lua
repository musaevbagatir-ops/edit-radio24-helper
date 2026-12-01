-- Radio24 Ether / forum, часть 1 из 2: разбор страницы темы «заявления на занятие эфира» (HTML) и время МСК.
-- Файл можно перезагрузить без перезапуска скрипта: /adreload forum (меню разработчика).
local E = ETHER
E.forum = E.forum or { apps = {}, at = 0, busy = false, err = '', pages = 0, posts = 0, tryAt = -999 }
local F = E.forum

F.URL = 'https://forum.onlinerp.com/threads/1245035/'
F.MSK = 3 * 3600   -- часы форума и игры: московское время (UTC+3)

-- ===== текст =====
function F.low(s)   -- нижний регистр для ASCII и кириллицы в UTF-8 (длина строки не меняется)
    s = tostring(s or '')
    s = s:gsub('\208([\144-\175])', function(c)
        local b = c:byte()
        if b <= 159 then return '\208' .. string.char(b + 32) end
        return '\209' .. string.char(b - 32)
    end)
    s = s:gsub('\208\129', '\209\145')
    s = s:gsub('[A-Z]', function(c) return string.char(c:byte() + 32) end)
    return s
end
function F.nk(s) return (F.low(s):gsub('[_%s]+', '')) end   -- ник для сравнения: без пробелов и подчёркиваний

local function utf8char(n)
    if n < 128 then return string.char(n)
    elseif n < 2048 then return string.char(192 + math.floor(n / 64), 128 + n % 64)
    elseif n < 65536 then return string.char(224 + math.floor(n / 4096), 128 + math.floor(n / 64) % 64, 128 + n % 64) end
    return string.char(240 + math.floor(n / 262144), 128 + math.floor(n / 4096) % 64, 128 + math.floor(n / 64) % 64, 128 + n % 64)
end
local ENT = { amp = '&', lt = '<', gt = '>', quot = '"', apos = "'", nbsp = ' ', laquo = '«', raquo = '»', ndash = '-', mdash = '-', hellip = '...' }
function F.decode(s)
    s = s:gsub('&#[xX](%x+);', function(h) local n = tonumber(h, 16); if n and n < 1114112 then return utf8char(n) end end)
    s = s:gsub('&#(%d+);', function(d) local n = tonumber(d); if n and n < 1114112 then return utf8char(n) end end)
    s = s:gsub('&(%a+);', function(n) return ENT[n] end)
    return s
end
function F.text(h)   -- HTML сообщения -> простой текст со строками
    h = h:gsub('<[Ss][Cc][Rr][Ii][Pp][Tt].-</[Ss][Cc][Rr][Ii][Pp][Tt]>', '')
    h = h:gsub('<[Bb][Rr]%s*/?>', '\n')
    h = h:gsub('</[Pp]>', '\n'):gsub('</[Dd][Ii][Vv]>', '\n'):gsub('</[Ll][Ii]>', '\n')
    h = h:gsub('<[^>]*>', '')
    h = F.decode(h)
    h = h:gsub('\194\160', ' '):gsub('\r', ''):gsub('[ \t]+', ' '):gsub(' *\n *', '\n'):gsub('\n\n+', '\n')
    return (h:gsub('^%s+', ''):gsub('%s+$', ''))
end

-- ===== дата и время (без os.time/os.date: не зависят от часового пояса компьютера) =====
local function dfc(y, m, d)
    if m <= 2 then y = y - 1 end
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local mp = (m + 9) % 12
    local doy = math.floor((153 * mp + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end
local function civil(z)
    z = z + 719468
    local era = math.floor(z / 146097)
    local doe = z - era * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local y = yoe + era * 400
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    local d = doy - math.floor((153 * mp + 2) / 5) + 1
    local m = mp + 3
    if m > 12 then m = m - 12 end
    if m <= 2 then y = y + 1 end
    return y, m, d
end
function F.epoch(y, mo, d, h, mi, tz)   -- момент UTC для даты и времени в поясе tz (секунды к востоку от UTC, по умолчанию МСК)
    return dfc(y, mo, d) * 86400 + h * 3600 + mi * 60 - (tz or F.MSK)
end
function F.fields(epoch, tz)   -- момент UTC -> год, месяц, день, час, минута, секунда в поясе tz (по умолчанию МСК)
    local t = epoch + (tz or F.MSK)
    local days = math.floor(t / 86400)
    local rem = t - days * 86400
    local y, m, d = civil(days)
    return y, m, d, math.floor(rem / 3600), math.floor(rem % 3600 / 60), rem % 60
end

function F.parseHM(v)   -- "14:55", "12^20", "17: 20", "14.55", "1455" -> час, минута
    v = tostring(v or ''):gsub('[%^;,]', ':')
    local h, m = v:match('(%d%d?)%s*[:%.%-]%s*(%d%d)')
    if not h then h, m = v:match('^%s*(%d%d)(%d%d)%s*$') end
    if not h then h, m = v:match('(%d%d?)%s+(%d%d)') end
    h, m = tonumber(h), tonumber(m)
    if not h or h > 23 or m > 59 then return nil end
    return h, m
end
local MONTHS = { { 'январ', 1 }, { 'феврал', 2 }, { 'март', 3 }, { 'апрел', 4 }, { 'ма', 5 }, { 'июн', 6 }, { 'июл', 7 }, { 'август', 8 },
    { 'сентябр', 9 }, { 'октябр', 10 }, { 'ноябр', 11 }, { 'декабр', 12 } }
function F.parseDMY(v)   -- "03.07.2026", "3/7/26", "3 июля 2026" -> день, месяц, год (год может быть nil)
    v = F.low(v or '')
    local d, m, y = v:match('(%d%d?)%s*[%./%-]%s*(%d%d?)%s*[%./%-]%s*(%d%d%d?%d?)')
    if not d then
        local dd, word, yy = v:match('(%d%d?)%s+(%S+)%s*(%d*)')
        if dd then
            for _, mm in ipairs(MONTHS) do
                if word:sub(1, #mm[1]) == mm[1] then d, m, y = dd, mm[2], yy; break end
            end
        end
    end
    d, m, y = tonumber(d), tonumber(m), tonumber(y)
    if not d or not m then return nil end
    if y and y < 100 then y = y + 2000 end
    if y and y < 2000 then y = nil end
    if d < 1 or d > 31 or m < 1 or m > 12 then return nil end
    return d, m, y
end

-- ===== разбор страницы =====
function F.lastPage(html)
    local best = 0
    for n in html:gmatch('/page%-(%d+)') do
        n = tonumber(n)
        if n and n > best then best = n end
    end
    return best
end
function F.blocked(html)   -- true, если это не страница темы (заглушка, защита от ботов)
    return not html or #html < 200 or not html:find('message%-%-post')
end
function F.blockReason(html)
    if not html or #html < 200 then return 'Форум вернул пустой ответ.' end
    if html:find('Cloudflare') or html:find('captcha') or html:find('Just a moment') then
        return 'Форум показал страницу защиты от ботов: curl не пропущен. Заявки загрузить не получится.'
    end
    return 'На странице нет сообщений темы: форум изменил разметку или показал заглушку.'
end

local LAB = {
    { 'theme', { 'тема%s*:', 'тема эфира%s*:' } },
    { 'pos', { 'должность%s*:' } },
    { 'time', { 'время%s*:', 'время занятия%s*:', 'время эфира%s*:' } },
    { 'date', { 'дата%s*:', 'дата занятия%s*:', 'дата эфира%s*:' } },
    { 'nick', { 'ник%s*:', 'никнейм%s*:', 'ник и фамилия%s*:' } },
}
local function findLabel(low, pat)   -- метка должна стоять в начале строки или после пробела/запятой (не внутри слова)
    local init = 1
    while true do
        local s, e = low:find(pat, init)
        if not s then return nil end
        local prev = (s > 1) and low:sub(s - 1, s - 1) or ' '
        if prev:match('[%s,;%(%[%-]') then return s, e end
        init = s + 1
    end
end

function F.parseFields(txt, author, id, ts)   -- текст сообщения -> заявка или nil
    local low = F.low(txt)
    local hits = {}
    for _, lab in ipairs(LAB) do
        local best
        for _, pat in ipairs(lab[2]) do
            local s, e = findLabel(low, pat)
            if s and (not best or s < best.s) then best = { k = lab[1], s = s, e = e } end
        end
        if best then hits[#hits + 1] = best end
    end
    if #hits == 0 then return nil end
    table.sort(hits, function(a, b) return a.s < b.s end)
    local val = {}
    for i, h in ipairs(hits) do
        local stop = hits[i + 1] and (hits[i + 1].s - 1) or #txt
        local seg = txt:sub(h.e + 1, stop)
        seg = seg:match('^[^\n]*') or ''
        seg = seg:gsub('^%s+', ''):gsub('[%s,;%.]+$', '')
        val[h.k] = seg
    end
    local tm = val.time
    if not tm and val.theme then tm = txt:match('%d%d?%s*[:%^%.]%s*%d%d') end
    if not (val.theme and val.theme ~= '' and tm) then return nil end
    local h, mi = F.parseHM(tm)
    if not h then return nil end
    local pst = ts or os.time()
    local py, pm, pd = F.fields(pst)
    local d, mo, y = F.parseDMY(val.date or '')
    local dated = (d ~= nil)
    if not d then d, mo, y = pd, pm, py end
    y = y or py
    local who = val.nick
    if not who or who == '' then who = author or '?' end
    return { id = tostring(id or ''), nick = who, author = author or '', theme = val.theme, pos = val.pos or '', h = h, mi = mi,
        at = F.epoch(y, mo, d, h, mi, F.MSK), post = ts or 0, dated = dated }
end

function F.parsePost(block)
    local tag = block:match('^<article[^>]*>') or ''
    local author = tag:match('data%-author="([^"]*)"')
    author = author and F.decode(author) or nil
    local id = tag:match('data%-content="post%-(%d+)"') or tag:match('js%-post%-(%d+)')
    local ts = tonumber(block:match('<time[^>]-data%-timestamp="(%d+)"'))
    if not ts then
        local y, mo, d, h, mi, s, sg, th, tm = block:match('<time[^>]-datetime="(%d+)%-(%d+)%-(%d+)T(%d+):(%d+):(%d+)([%+%-])(%d%d):?(%d%d)"')
        if y then
            local off = (tonumber(th) * 3600 + tonumber(tm) * 60) * ((sg == '-') and -1 or 1)
            ts = F.epoch(tonumber(y), tonumber(mo), tonumber(d), tonumber(h), tonumber(mi), off) + tonumber(s)
        end
    end
    local bs = block:find('class="bbWrapper"', 1, true)
    if not bs then return nil end
    local body = block:sub(bs)
    body = body:gsub('^[^>]*>', '')
    body = body:gsub('<blockquote.-</blockquote>', '')   -- цитаты чужих заявок не считаем
    return F.parseFields(F.text(body), author, id, ts)
end

function F.parsePage(html)   -- -> список заявок, число сообщений на странице
    local starts, pos = {}, 1
    while true do
        local a = html:find('<article[^>]-message%-%-post', pos)
        if not a then break end
        starts[#starts + 1] = a
        pos = a + 8
    end
    local apps = {}
    for i, a in ipairs(starts) do
        local b = (starts[i + 1] or (#html + 1)) - 1
        local app = F.parsePost(html:sub(a, b))
        if app then apps[#apps + 1] = app end
    end
    return apps, #starts
end
