-- Radio24 Ether / hooks, часть 1 из 3: чат сервера, слушатели, список обращающихся.
local E = ETHER

local tr = E.tr
E.pauseOff = E.pauseOff or {}
E.audience = { n = nil, t = 0 }

local function has(text, s) return text:find(tr(s), 1, true) ~= nil end

-- ===== слушатели =====
function E.addCaller(id, name, text, connected)
    id = tonumber(id)
    if not id then return end
    for _, c in ipairs(E.st.callers) do
        if c.id == id then
            if text and text ~= '' then c.text = text end
            if connected then c.connected = true end
            return
        end
    end
    if not name or name == '' then
        local ok, nm = pcall(sampGetPlayerNickname, id)
        name = (ok and nm) or ('ID ' .. id)
    end
    E.st.callers[#E.st.callers + 1] = { id = id, name = name, text = text or '', t = os.time(), connected = connected and true or false }
end
function E.delCaller(id)
    for i, c in ipairs(E.st.callers) do
        if c.id == id then table.remove(E.st.callers, i); return end
    end
end
E.callPatterns = {}

local logged = 0
local function spyLog(text)
    if not E.cfg.spy or logged > 300 then return end
    local t = text:lower()
    if has(text, 'звон') or has(text, 'смс') or has(text, 'СМС') or has(text, 'подключ') or has(text, 'слушател') or has(text, 'эфир') or t:find('sms', 1, true) then
        local f = io.open(E.chatLog, 'a')
        if not f then E.mkdir(); f = io.open(E.chatLog, 'a') end
        if f then f:write(os.date('%H:%M:%S'), ' ', text, '\n'); f:close(); logged = logged + 1 end
    end
end

local function idByNick(nick)
    for i = 0, 1003 do
        local ok, c = pcall(sampIsPlayerConnected, i)
        if ok and c then
            local ok2, n = pcall(sampGetPlayerNickname, i)
            if ok2 and n == nick then return i end
        end
    end
end

-- "Радиослушатель Nick пытается дозвониться в эфир. Принять звонок /incas 353." ; у подключённых тэг [Тел]
-- Чистая функция: возвращает { id, name, connected } или nil и ничего не меняет (её проверяет /adethtest)
function E.parseCallerLine(text)
    local clean = text:gsub('{%x%x%x%x%x%x}', '')
    local nk = clean:match(tr('Радиослушатель') .. '%s+([%w_]+)%s+' .. tr('пытается дозвониться'))
    if nk then
        local cid = tonumber(clean:match('/incas%s+(%d+)')) or idByNick(nk)
        if cid then return { id = cid, name = nk, connected = false } end
        return nil
    end
    local isTel = has(clean, '[Тел]')
    local isCall = (has(clean, 'позвонил') or has(clean, 'звонит')) and not has(clean, 'служб')
    if not (isTel or isCall) then return nil end
    local nick = clean:match('([%a][%w]*_[%w_]+)')
    if not nick then return nil end
    local id = tonumber(clean:match((nick:gsub('%p', '%%%0')) .. '%[(%d+)%]')) or idByNick(nick)
    if not id then return nil end
    return { id = id, name = nick, connected = isTel and true or false }
end
function E.parseCaller(text)
    local r = E.parseCallerLine(text)
    if r then E.addCaller(r.id, r.name, '', r.connected) end
end

-- системные строки эфира: 'enter' | 'leave' | 'callsoff' | 'notair' | nil (чистая функция)
function E.lineKind(text)
    if has(text, 'Вы вошли в эфир') then return 'enter'
    elseif has(text, 'Вы закончили эфир') then return 'leave'
    elseif has(text, 'закончил принятие звонков') then return 'callsoff'
    elseif has(text, 'Вы должны быть в эфире') then return 'notair' end
    return nil
end
-- строка единого чата: 'tel' (слушатель) | 'host' (ведущий) | nil (чистая функция)
function E.feedKind(clean)
    if has(clean, '[Тел]') then return 'tel' end
    if has(clean, '[NEWS]') or has(clean, '[Ведущий]') then return 'host' end
    return nil
end

-- единый чат эфира: kind = 'tel' слушатель ([Тел]), 'host' ведущий ([NEWS]/[Ведущий]), 'me' я
local function feedPush(text, kind)
    local f = E.st.feed
    f[#f + 1] = { t = os.time(), text = text, kind = kind or 'tel' }
    if #f > 150 then table.remove(f, 1) end
    E.st.feedSeq = (E.st.feedSeq or 0) + 1
end
E.feedPush = feedPush
E.raw = E.raw or {}   -- последние строки чата, как их видит хук (меню разработчика -> Состояние)
E.st.sent = E.st.sent or {}
-- моё сообщение в /t (вызывается из E.onSendCommand): в чат эфира + запоминаем, чтобы не дублировать эхо сервера
function E.noteOwn(text)
    if type(text) ~= 'string' or not text:match('%S') then return end
    local body = (text:gsub('^%s*%[[^%]]*%]%s*', ''))
    E.st.sent[#E.st.sent + 1] = { c = os.clock(), body = body }
    if #E.st.sent > 30 then table.remove(E.st.sent, 1) end
    feedPush(text, 'me')
end
function E.isOwnEcho(clean)
    local now = os.clock()
    for i = #E.st.sent, 1, -1 do
        local s = E.st.sent[i]
        if now - s.c > 10 then table.remove(E.st.sent, i)
        elseif s.body ~= '' and clean:find(s.body, 1, true) then return true end
    end
    return false
end

function E.onChat(text)
    if type(text) ~= 'string' then return end
    E.raw[#E.raw + 1] = { t = os.time(), text = text }
    if #E.raw > 80 then table.remove(E.raw, 1) end
    local kind = E.lineKind(text)
    if kind then pcall(E.logC, 'EVENT', kind .. ': ' .. text) end
    if has(text, 'Не флудите') then pcall(E.onFlood) end
    pcall(E.echoCheck, text)
    if kind == 'enter' then
        E.st.onAir = true
        E.st.enterFail = nil
        pcall(E.sessStart)
    elseif kind == 'leave' then
        pcall(E.sessEnd)
        E.st.onAir = false; E.st.callsOn = false; E.st.callers = {}
        E.cfg.lastEnd = os.time(); E.save()
    elseif kind == 'callsoff' then
        E.st.callsOn = false
    elseif kind == 'notair' then
        E.st.onAir = false; E.st.sess = nil
    end
    local clean = (text:gsub('{%x%x%x%x%x%x}', ''))
    local fk = E.feedKind(clean)
    if fk == 'tel' then feedPush(clean, 'tel'); if E.st.sess then E.st.sess.tel = E.st.sess.tel + 1 end
    elseif E.st.onAir and fk == 'host' and not E.isOwnEcho(clean) then feedPush(clean, 'host') end
    for _, p in ipairs(E.callPatterns) do
        local m = { text:match(tr(p.pat)) }
        if m[p.id or 1] then E.addCaller(m[p.id or 1], p.name and m[p.name], p.text and m[p.text]) end
    end
    pcall(E.parseCaller, text)
    spyLog(text)
end

-- для следующих частей
E._L.has, E._L.tr = has, tr
