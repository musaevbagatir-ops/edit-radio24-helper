-- Radio24 Ether / core, часть 1 из 2: настройки, конфиг, доступ по рангу, тэги.
local E = ETHER

-- ДОСТУП: пока меню эфиров только у разработчика (GUARD.dev). Когда закончишь работу: поставь false.
E.DEV_ONLY = false
E.ver = '0.2'

local function tr(s)
    if type(T) == 'function' then
        local ok, r = pcall(T, s)
        if ok and type(r) == 'string' then return r end
    end
    return s
end
E.tr = tr

function E.say(s)   -- строка чата с тегом R24ETHER
    pcall(E.log, 'SAY', s)
    if type(sayR) == 'function' then pcall(sayR, tr(s), 0xFFE6E6E6)
    else pcall(sampAddChatMessage, tr('[R24ETHER] ' .. s), 0xFFCC77FF) end
end
-- ===== полный журнал эфиров =====
-- Каждая запись сразу пишется на диск (flush): после вылета игры последние строки файла показывают, что было перед ним.
-- Файл: radio24\config\ether\radio24_ether_log.txt (до ~400 КБ, старый - .old). Смотреть: /nmenu -> «Журнал эфиров».
E.logRing = E.logRing or {}
E.LOG_MAX = 400000
function E.log(kind, text)
    return pcall(function()
        text = (tostring(text == nil and '' or text):gsub('[\r\n]+', ' | '))
        if #text > 700 then text = text:sub(1, 700):gsub('[\192-\255][\128-\191]*$', '') .. '...' end
        local line = os.date('%d.%m %H:%M:%S') .. ' [' .. tostring(kind) .. '] ' .. text
        local r = E.logRing
        r[#r + 1] = { k = tostring(kind), s = line }
        if #r > 400 then table.remove(r, 1) end
        local p = (E.dir or '') .. 'radio24_ether_log.txt'
        local f = io.open(p, 'ab')
        if not f and E.mkdir then E.mkdir(); f = io.open(p, 'ab') end
        if not f then return end
        f:write(line, '\n'); f:flush()
        local sz = f:seek('end')
        f:close()
        if sz and sz > E.LOG_MAX then pcall(os.remove, p .. '.old'); pcall(os.rename, p, p .. '.old') end
    end)
end
function E.logC(kind, cp1251)   -- текст из чата/очереди (CP1251) -> UTF-8
    local ok, s = pcall(u8, tostring(cp1251 or ''))
    return E.log(kind, ok and s or cp1251)
end
function E.logTail(n)   -- последние n записей из файла (после вылета)
    local out = {}
    local f = io.open((E.dir or '') .. 'radio24_ether_log.txt', 'rb')
    if not f then return out end
    local s = f:read('*a') or ''
    f:close()
    for l in s:gmatch('[^\r\n]+') do out[#out + 1] = { k = l:match('%[(%w+)%]') or '?', s = l } end
    while #out > (n or 300) do table.remove(out, 1) end
    return out
end
-- все ошибки хелпера (R24_ERR) дублируем в журнал эфиров
if type(R24_ERR) == 'function' and not R24_ERR_WRAPPED then
    local oldErr = R24_ERR
    R24_ERR = function(src, err) pcall(E.log, 'ERR', tostring(src) .. ': ' .. tostring(err)); return oldErr(src, err) end
    R24_ERR_WRAPPED = true
end

function E.isDev()
    if type(GUARD) == 'table' then return GUARD.dev == true and GUARD.sim == nil end   -- в режиме "как игрок" разработчик не считается
    return doesFileExist(getWorkingDirectory() .. '\\radio24\\dev\\devmenu.lua')
end
-- ранг заблокирован для эфиров / для эдита (списки рангов: common/security/guard.lua, считает GUARD.access)
function E.rankBlocked() return type(GUARD) == 'table' and GUARD.access ~= nil and GUARD.access.ether == false end
function E.editBlocked() return (type(GUARD) == 'table' and GUARD.access ~= nil and GUARD.access.edit == false) or (r24SrvLimited ~= nil and r24SrvLimited('edit') == true) end   -- ранг или ограничение сервера
function E.noAccess(kind)   -- заблокированному рангу: /adm, F.A.Q. и оформление работают, остальное пишет это. kind: 'E' | 'R' | 'H'
    local msg = 'Нет доступа, ранг заблокирован.'
    local byRank = type(GUARD) == 'table' and GUARD.access ~= nil and ((kind == 'E' and GUARD.access.edit == false) or (kind == 'R' and GUARD.access.ether == false))
    if not byRank and r24SrvLimited ~= nil and ((kind == 'E' and r24SrvLimited('edit')) or (kind == 'R' and r24SrvLimited('ether'))) then msg = 'Пока недоступно на этом сервере.' end
    if type(sayT) == 'function' and type(T) == 'function' then pcall(sayT, kind or 'H', T(msg), 0xFFFF6666)
    else E.say(msg) end
end
function E.allowed()   -- доступ (разработчик / ранг не заблокирован)
    if E.rankBlocked() then return false end
    if r24SrvLimited ~= nil and r24SrvLimited('ether') then return false end   -- ограничение по серверу (меню разработчика -> Серверы)
    if type(GUARD) == 'table' and GUARD.locked and not GUARD.dev then return false end
    return (not E.DEV_ONLY) or E.isDev()
end
function E.active() return E.allowed() and E.cfg.enabled ~= false end   -- доступ + включено в /adm -> Настройки

-- журнал ошибок: общий для всех потоков хелпера (common/core/core.lua: R24_ERRS, R24_ERR); смотреть: меню разработчика -> Журнал, /adm -> Отчёт
E.errs = R24_ERRS or {}
function E.logErr(src, err)
    if type(R24_ERR) == 'function' then R24_ERR(src, err)
    else
        E.errs[#E.errs + 1] = { t = os.time(), src = tostring(src), msg = tostring(err) }
        if #E.errs > 100 then table.remove(E.errs, 1) end
    end
end

-- состояние эфира
E.st = { theme = nil, tag = 'HOST', onAir = false, callsOn = false, callers = {}, feed = {}, feedSeq = 0, winner = '', nick2 = '' }
E.TAGS = { NEWS = '[NEWS]', HOST = '[Ведущий]' }
function E.tagText(tag) return E.TAGS[tag] or E.TAGS.HOST end
-- сообщение уже с тэгом "[..." или заставка "....." - тэг не добавляем
function E.hasTag(text) return text:match('^%s*[%[%.]') ~= nil end
function E.withTag(text, tag)
    text = text:gsub('^%s+', '')
    if E.hasTag(text) then return text end
    return E.tagText(tag or E.st.tag) .. ' ' .. text
end

-- конфиг
E.dir = getWorkingDirectory() .. '\\radio24\\config\\ether\\'
E.file = E.dir .. 'radio24_ether.txt'
E.chatLog = E.dir .. 'radio24_ether_chat.txt'
E.cfg = { day = '', cnt = {}, lastEnd = 0, accent = { 0.20, 0.55, 0.95 }, alpha = 0.96, round = 6, delay = 2200,
    spy = true, enabled = true, editOn = true, audAuto = true, num = '', pzList = {}, pzTimer = false, pzMin = 10, pzAuto = false, noStartBind = false, autoMids = false, midGap = 4, enterWait = 3, bindDelay = 2.5,
    hkEdit = 82, hkEther = 0, hkHub = 0, hkAdOnly = true, adNotify = true, hudOn = true, hudX = 99, hudY = 56, hints = {},
    fDur = 30, fCache = 5, fOff = 0, fPos = '', fOneLine = true }   -- hkEdit 82 = клавиша R

local function mkdir()
    pcall(ensureDir, E.dir)
    pcall(createDirectory, getWorkingDirectory() .. '\\radio24\\config')
    pcall(createDirectory, E.dir)
end
E.mkdir = mkdir

function E.save()
    mkdir()
    local f = r24OpenW(E.file, 'w')
    if not f then return end
    local c = E.cfg
    f:write('day=', tostring(c.day), '\n')
    f:write('lastEnd=', tostring(c.lastEnd), '\n')
    f:write('accent=', c.accent[1], ',', c.accent[2], ',', c.accent[3], '\n')
    f:write('alpha=', c.alpha, '\n')
    f:write('round=', c.round, '\n')
    f:write('delay=', c.delay, '\n')
    f:write('spy=', c.spy and '1' or '0', '\n')
    f:write('enabled=', c.enabled and '1' or '0', '\n')
    f:write('editOn=', c.editOn and '1' or '0', '\n')
    f:write('audAuto=', c.audAuto and '1' or '0', '\n')
    f:write('num=', tostring(c.num or ''), '\n')
    f:write('pzTimer=', c.pzTimer and '1' or '0', '\n')
    f:write('pzMin=', tostring(c.pzMin or 10), '\n')
    f:write('pzAuto=', c.pzAuto and '1' or '0', '\n')
    f:write('noStartBind=', c.noStartBind and '1' or '0', '\n')
    f:write('autoMids=', c.autoMids and '1' or '0', '\n')
    f:write('midGap=', tostring(c.midGap or 4), '\n')
    f:write('enterWait=', tostring(c.enterWait or 3), '\n')
    f:write('bindDelay=', tostring(c.bindDelay or 2.5), '\n')
    f:write('hkEdit=', tostring(c.hkEdit or 0), '\n')
    f:write('hkEther=', tostring(c.hkEther or 0), '\n')
    f:write('hkHub=', tostring(c.hkHub or 0), '\n')
    f:write('hkAdOnly=', c.hkAdOnly and '1' or '0', '\n')
    f:write('adNotify=', c.adNotify and '1' or '0', '\n')
    f:write('hudOn=', (c.hudOn ~= false) and '1' or '0', '\n')
    f:write('hudX=', tostring(c.hudX or 99), '\n')
    f:write('hudY=', tostring(c.hudY or 56), '\n')
    f:write('fDur=', tostring(c.fDur or 30), '\n')
    f:write('fCache=', tostring(c.fCache or 5), '\n')
    f:write('fOff=', tostring(c.fOff or 0), '\n')
    f:write('fPos=', ((c.fPos or ''):gsub('[\r\n]', ' ')), '\n')
    f:write('fOneLine=', (c.fOneLine ~= false) and '1' or '0', '\n')
    for k, v in pairs(c.hints or {}) do if v == false then f:write('hint:', k, '=0\n') end end
    for k, v in pairs(c.cnt) do f:write('cnt:', k, '=', v, '\n') end
    for i, t in ipairs(c.pzList or {}) do f:write('pzt:', i, '=', (tostring(t):gsub('[\r\n]', ' ')), '\n') end   -- рекламные паузы, добавленные вручную
    f:close()
end

function E.load()
    local f = io.open(E.file, 'r')
    if not f then return end
    local c = E.cfg
    for line in f:lines() do
        line = line:gsub('\r', '')
        local k, v = line:match('^([^=]+)=(.*)$')
        if k then
            if k == 'day' then c.day = v
            elseif k == 'lastEnd' then c.lastEnd = tonumber(v) or 0
            elseif k == 'accent' then
                local a, b, d = v:match('([%d%.]+),([%d%.]+),([%d%.]+)')
                if a then c.accent = { tonumber(a), tonumber(b), tonumber(d) } end
            elseif k == 'alpha' then c.alpha = tonumber(v) or c.alpha
            elseif k == 'round' then c.round = tonumber(v) or c.round
            elseif k == 'delay' then c.delay = tonumber(v) or c.delay
            elseif k == 'spy' then c.spy = (v == '1')
            elseif k == 'enabled' then c.enabled = (v == '1')
            elseif k == 'editOn' then c.editOn = (v == '1')
            elseif k == 'audAuto' then c.audAuto = (v == '1')
            elseif k == 'num' then c.num = v
            elseif k == 'pzTimer' then c.pzTimer = (v == '1')
            elseif k == 'pzMin' then c.pzMin = math.max(1, math.min(60, tonumber(v) or 10))
            elseif k == 'pzAuto' then c.pzAuto = (v == '1')
            elseif k == 'noStartBind' then c.noStartBind = (v == '1')
            elseif k == 'autoMids' then c.autoMids = (v == '1')
            elseif k == 'midGap' then c.midGap = math.max(2, math.min(30, tonumber(v) or 4))
            elseif k == 'enterWait' then c.enterWait = math.max(1, math.min(10, tonumber(v) or 3))
            elseif k == 'bindDelay' then c.bindDelay = math.max(1, math.min(6, tonumber(v) or 2.5))
            elseif k == 'hkEdit' then c.hkEdit = tonumber(v) or 0
            elseif k == 'hkEther' then c.hkEther = tonumber(v) or 0
            elseif k == 'hkHub' then c.hkHub = tonumber(v) or 0
            elseif k == 'hkAdOnly' then c.hkAdOnly = (v == '1')
            elseif k == 'adNotify' then c.adNotify = (v == '1')
            elseif k == 'hudOn' then c.hudOn = (v == '1')
            elseif k == 'hudX' then c.hudX = math.max(10, math.min(100, tonumber(v) or 99))
            elseif k == 'hudY' then c.hudY = math.max(0, math.min(95, tonumber(v) or 56))
            elseif k == 'fDur' then c.fDur = math.max(10, math.min(60, tonumber(v) or 30))
            elseif k == 'fCache' then c.fCache = math.max(1, math.min(30, tonumber(v) or 5))
            elseif k == 'fOff' then c.fOff = math.max(-720, math.min(720, tonumber(v) or 0))
            elseif k == 'fPos' then c.fPos = v
            elseif k == 'fOneLine' then c.fOneLine = (v == '1')
            elseif k:sub(1, 5) == 'hint:' then if v == '0' then c.hints[k:sub(6)] = false end
            elseif k:sub(1, 4) == 'pzt:' then c.pzList = c.pzList or {}; if v:match('%S') then c.pzList[#c.pzList + 1] = v end
            elseif k:sub(1, 4) == 'cnt:' then c.cnt[k:sub(5)] = tonumber(v) or 0
            end
        end
    end
    f:close()
end

-- подсказки окна эфиров (как в /edit): по страницам, хранятся в radio24_ether.txt
E.HINT_PAGES = { 'live', 'forum', 'pauses', 'stats', 'themes', 'ref' }
function E.hintOn(p) return E.cfg.hints[p] ~= false end
function E.hintSet(p, on)
    if on then E.cfg.hints[p] = nil else E.cfg.hints[p] = false end
    if E.ui then E.ui.dirty = true end
end
function E.hintSetAll(on)
    for _, p in ipairs(E.HINT_PAGES) do E.hintSet(p, on) end
    E.save()
end

-- для следующих частей
E._L.tr = tr
