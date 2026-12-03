-- radio24/common/security/guard.lua: защита хелпера по рангу и от подмены.
-- 1) сверяет себя с копией на GitHub; 2) после спавна открывает /find и читает свой ранг;
-- 3) запрещённый ранг или подмена: скрипт выгружается, будто его нет.
-- Эталон - файлы на GitHub. Адрес берётся из upd_install.lua (GH_USER / GH_REPO / GH_BRANCH).
-- Выпуск правки: поднять script_version и version= в version.txt, залить файлы на GitHub.
-- Ранги: RANKS - заблокирован ЭДИТ, ERANKS - заблокированы ЭФИРЫ (у заблокированного скрипт не выгружается: GUARD.access.edit/ether = false,
-- работают только /adm, F.A.Q. и оформление; остальное пишет "Нет доступа, ранг заблокирован"). Подписи RSIG/ERSIG считает меню разработчика.
local RANKS, RSIG = '1', 3522041097 --@ranks
local ERANKS, ERSIG = '1,2,3,4', 1434457178 --@eranks
-- v7.33: ранги, которым РАЗРЕШЕНЫ автоотправка и «Следующее» (остальным «Нет доступа»); у разработчика ограничения нет
local ARANKS, ARSIG = '9,10', 4127664542 --@aranks
-- v7.33: ранги, которым ЗАКРЫТ помощник подбора объявлений (пусто = всем открыт)
local HRANKS, HRSIG = '', 4142248977 --@hranks
GUARD = { token = 'r24ok', rank = nil, nick = '', id = -1, dev = false, locked = true,
    checked = false, checking = false, ranksOk = false, blocked = {}, ranksStr = RANKS, sim = nil,
    eranksOk = false, eblocked = {}, eranksStr = ERANKS, access = { edit = true, ether = true, auto = false, helper = true },
    aranksOk = false, aallowed = {}, aranksStr = ARANKS, hranksOk = false, hblocked = {}, hranksStr = HRANKS }
local E = getfenv(1)
local REPO_BASE = 'https://raw.githubusercontent.com/musaevbagatir-ops/edit-radio24-helper/main/'   -- второй замок: адрес репозитория зашит и здесь
local SALT = 'r24:ranks:'
local ESALT = 'r24:eranks:'
local ASALT = 'r24:aranks:'
local HSALT = 'r24:hranks:'
local DEVA, DEVB = 1114720514, 38514187   -- отпечаток ключа из devmenu.lua

local function hA(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i) + 7) % 4294967291 end
    return h
end
local function hB(s)
    local h = 52711
    for i = #s, 1, -1 do h = (h * 131 + s:byte(i) + 3) % 4294967279 end
    return h
end
local function parseSet(str)
    local set = {}
    for n in str:gmatch('%d+') do set[tonumber(n)] = true end
    return set
end
local function parseRanks()
    GUARD.ranksOk = (hA(SALT .. RANKS) == RSIG)
    GUARD.blocked, GUARD.ranksStr = parseSet(RANKS), RANKS
    GUARD.eranksOk = (hA(ESALT .. ERANKS) == ERSIG)
    GUARD.eblocked, GUARD.eranksStr = parseSet(ERANKS), ERANKS
    GUARD.aranksOk = (hA(ASALT .. ARANKS) == ARSIG)
    GUARD.aallowed, GUARD.aranksStr = parseSet(ARANKS), ARANKS
    GUARD.hranksOk = (hA(HSALT .. HRANKS) == HRSIG)
    GUARD.hblocked, GUARD.hranksStr = parseSet(HRANKS), HRANKS
end
parseRanks()

-- что доступно рангу r (nil = всё): эдит и эфиры блокируются отдельными списками; /adm, F.A.Q. и оформление доступны всегда
local function computeAccess(r)
    if r == nil then return { edit = true, ether = true, auto = true, helper = true } end
    return { edit = (GUARD.ranksOk and not GUARD.blocked[r]) and true or false,
        ether = (GUARD.ranksOk and GUARD.eranksOk and not GUARD.eblocked[r]) and true or false,
        auto = (GUARD.aranksOk and GUARD.aallowed[r]) and true or false,          -- автоотправка и «Следующее»: только ранги из списка
        helper = (GUARD.hranksOk and not GUARD.hblocked[r]) and true or false }   -- помощник подбора: закрыт рангам из списка
end
GUARD.computeAccess = computeAccess

-- v7.33: ограничения функций по рангу. Разработчик (computeAccess(nil)) их игнорирует.
GUARD.canAuto = function() local a = GUARD.access; return type(a) == 'table' and a.auto == true end
GUARD.canHelper = function() local a = GUARD.access; return type(a) ~= 'table' or a.helper ~= false end
local limSaved = {}   -- настоящие значения настроек, пока функция принудительно выключена
GUARD.limSaved = limSaved
local function limitsApply()
    if type(cfg) ~= 'table' then return end
    local a = GUARD.access or {}
    local function force(k, deny)
        if deny then
            if limSaved[k] == nil then limSaved[k] = cfg[k] and true or false end
            if cfg[k] then cfg[k] = false end
            if type(ui) == 'table' and ui[k] then ui[k][0] = false end
        elseif limSaved[k] ~= nil then
            cfg[k] = limSaved[k]
            if type(ui) == 'table' and ui[k] then ui[k][0] = limSaved[k] end
            limSaved[k] = nil
        end
    end
    force('helperOn', a.helper == false)
    force('autoSendMemory', a.auto ~= true)
    force('autoNext', a.auto ~= true)
end
if type(cfgSave) == 'function' then   -- в файл пишем настоящие значения, а не принудительно выключенные
    local oldCfgSave = cfgSave
    cfgSave = function(...)
        local tmp = {}
        for k, v in pairs(limSaved) do tmp[k] = cfg[k]; cfg[k] = v end
        local ok, r = pcall(oldCfgSave, ...)
        for k, v in pairs(tmp) do cfg[k] = v end
        if not ok then error(r, 0) end
        return r
    end
end

local function myId()
    local ok, r, id = pcall(sampGetPlayerIdByCharHandle, PLAYER_PED)
    return (ok and r and id) or -1
end

local function warn(s) say(T(s), 0xFFFF6666) end

local function shutdown(reason, chat)
    GUARD.locked = true
    print('[radio24] guard: ' .. reason)
    if chat then warn(chat) end
    thisScript():unload()
    wait(-1)
end

---------------------------------------------------------------------
-- Проверка ранга через /find
---------------------------------------------------------------------
-- Строка: ID - Уровень - Телефон - Ранг - Выговоры - Имя   (94 - 18 - 247347 - 7 - 0/3 - Leo_Moretto [AFK: 1:00])
local function parseFindRank(text, nick, id)
    local wanted = (nick or ''):lower()
    for line in stripColors(text or ''):gmatch('[^\r\n]+') do
        local pid, rank, name = line:match('^%s*(%d+)%s*%-%s*%d+%s*%-%s*%d+%s*%-%s*(%d+)%s*%-%s*[%d/]+%s*%-%s*([%w_%[%]%.%$@=%(%)]+)')
        if name and name:lower() == wanted and (id == nil or tonumber(pid) == id) then
            return tonumber(rank)
        end
    end
    return nil
end
GUARD.parse = parseFindRank

function guardDialog(id, style, title, button1, button2, text)
    if not GUARD.checking then return false end
    -- T() обязателен: сервер присылает CP1251, а файл записан в UTF-8
    if not lo(stripColors(title or '')):find(T('члены организации'), 1, true) then return false end
    GUARD.found = parseFindRank(text, GUARD.nick, GUARD.id)
    GUARD.answered = true
    if not GUARD.found then      -- на случай другого формата: сохраняем окно для разбора
        local f = io.open(cfgPath('radio24_find.txt'), 'wb')
        if f then f:write(tostring(GUARD.nick), ' ', tostring(GUARD.id), '\n', tostring(text)); f:close() end
    end
    GUARD.checking = false
    lua_thread.create(function()
        wait(100)
        pcall(sampSendDialogResponse, id, 0, -1, '')
    end)
    return true
end

-- возвращает ранг или nil; вызывать только из потока
local function askRank()
    for _ = 1, 3 do
        GUARD.nick, GUARD.id = myNick(), myId()
        if GUARD.nick ~= '' and GUARD.id >= 0 then
            GUARD.found, GUARD.answered, GUARD.checking = nil, false, true
            sampSendChat('/find')
            local till = os.clock() + 6
            while not GUARD.answered and os.clock() < till do wait(100) end
            GUARD.checking = false
            if GUARD.answered then wait(400) end   -- дать потоку guardDialog закрыть окно /find до возможной выгрузки скрипта
            if GUARD.found then return GUARD.found end
        end
        wait(3000)
    end
    return nil
end

GUARD.ask = function()
    if GUARD.checking then return end
    lua_thread.create(function()
        GUARD.rank = askRank()
        say(T('Ваш ранг по /find: ') .. tostring(GUARD.rank or '?'))
    end)
end

---------------------------------------------------------------------
-- Сверка с GitHub
---------------------------------------------------------------------
local function readFile(path)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local s = f:read('*a'); f:close()
    return s
end

local function writeFile(path, s)
    local f = io.open(path, 'wb')
    if not f then return false end
    f:write(s); f:close()
    return true
end

local function normalize(s)
    return (s:gsub('^\239\187\191', ''):gsub('\r\n', '\n'):gsub('%s+$', ''))
end

-- файлы, которые должны совпадать с GitHub байт в байт (кроме переводов строк)
local PROTECTED = { 'radio24_helper.lua', 'radio24/common/security/guard.lua', 'radio24/common/updates/upd_install.lua',
    'radio24/common/security/radio24_logedit.lua' }

local function verifyRemote()
    if UPD.base ~= REPO_BASE then
        shutdown('адрес репозитория в upd_install.lua не совпадает с guard.lua', 'У вас изменены файлы хелпера. Скрипт отключён.')
    end
    if UPD.base:find('/USER/REPO/', 1, true) then
        shutdown('в upd_install.lua не указан репозиторий', 'Защита не настроена: не указан репозиторий GitHub.')
    end
    local m
    for _ = 1, 3 do
        m = updFetch()
        if m then break end
        wait(3000)
    end
    if not m then
        shutdown('не получен version.txt с GitHub', 'Не удалось проверить защиту через GitHub. Перезайдите позже.')
    end

    -- на GitHub новее: ставим официальные файлы (занижение версии обход не даёт - всё перезапишется)
    if verCmp(m.version, thisScript().version) > 0 then
        updInstall(m)          -- при успехе сам перезагружает скрипт
        shutdown('обновление не установилось', 'Нужно обновление, но оно не установилось. Перезайдите позже.')
    end

    -- версия та же или "новее" опубликованной: файлы обязаны совпадать
    for _, rel in ipairs(PROTECTED) do
        local mine = readFile(getWorkingDirectory() .. '\\' .. rel:gsub('/', '\\'))
        local theirs = updDownload(UPD.base .. rel .. '?t=' .. os.time(), UCFG.dir .. 'radio24_upd_tmp.dat')
        if not theirs then
            shutdown('не скачался ' .. rel, 'Не удалось проверить защиту через GitHub. Перезайдите позже.')
        end
        if not mine or normalize(mine) ~= normalize(theirs) then
            shutdown(rel .. ' отличается от GitHub', 'У вас изменены файлы хелпера. Скрипт отключён.')
        end
    end
end

---------------------------------------------------------------------
-- Меню разработчика: сохранение рангов
---------------------------------------------------------------------
local function installDevSave()
    GUARD.devSave = function(list, which)
        local ether = (which == 'ether')
        local seen, arr = {}, {}
        for _, n in ipairs(list) do
            n = tonumber(n)
            if n and n > 0 and not seen[n] then seen[n] = true; arr[#arr + 1] = n end
        end
        table.sort(arr)
        local str = table.concat(arr, ',')
        local salt = ({ ether = ESALT, auto = ASALT, helper = HSALT })[which] or SALT
        local tag = ({ ether = 'eranks', auto = 'aranks', helper = 'hranks' })[which] or 'ranks'
        local var = ({ ether = 'ERANKS, ERSIG', auto = 'ARANKS, ARSIG', helper = 'HRANKS, HRSIG' })[which] or 'RANKS, RSIG'
        local sig = hA(salt .. str)
        local path = getWorkingDirectory() .. '\\radio24\\common\\security\\guard.lua'
        local src = readFile(path)
        if not src then return false, 'guard.lua не найден' end
        local pat = 'local ' .. var .. " = '[%d,]*', %d+ %-%-@" .. tag
        local line = 'local ' .. var .. " = '" .. str .. "', " .. string.format('%d', sig) .. ' --@' .. tag
        local n
        src, n = src:gsub(pat, function() return line end, 1)
        if n ~= 1 then return false, 'строка рангов не найдена' end
        if not writeFile(path, src) then return false, 'нет доступа на запись' end
        if which == 'ether' then ERANKS, ERSIG = str, sig elseif which == 'auto' then ARANKS, ARSIG = str, sig
        elseif which == 'helper' then HRANKS, HRSIG = str, sig else RANKS, RSIG = str, sig end
        parseRanks()
        return true, str
    end
end

-- доступ разработчика: в radio24\dev лежит devmenu.lua с правильным ключом (пустой/чужой файл не подойдёт)
local function hasDevAccess()
    local s = readFile(getWorkingDirectory() .. '\\radio24\\dev\\devmenu.lua')
    local key = s and s:match("%-%-@devkey (%x+)")
    return key ~= nil and hA(key) == DEVA and hB(key) == DEVB
end
GUARD.hasDevAccess = hasDevAccess

---------------------------------------------------------------------
-- Запуск
---------------------------------------------------------------------
local function spawned()
    local ok, v = pcall(sampIsLocalPlayerSpawned)
    return ok and v == true
end

-- пока проверка не пройдена, все хуки хелпера молчат и не трогают игру
local function wrapHooks()
    local names = {}
    for k, v in pairs(sampev) do
        if type(k) == 'string' and k:find('^on') and type(v) == 'function' then names[k] = v end
    end
    names.onShowDialog = names.onShowDialog or function() end
    for k, o in pairs(names) do
        sampev[k] = function(...)
            if k == 'onShowDialog' and guardDialog(...) then return false end
            if GUARD.locked or GUARD.access.edit == false then return nil end   -- эдит заблокирован рангом: его хуки молчат
            return o(...)
        end
    end
end
if sampev then wrapHooks() end

-- заблокированному рангу эфиров окно эфиров закрывается (сами эфирные хуки гасит ETHER.active())
local function clampEther()
    if type(ETHER) == 'table' and type(ETHER.ui) == 'table' and ETHER.ui.main then ETHER.ui.main[0] = false end
end
local function limitedNotice()
    local a = GUARD.access
    if a.edit and a.ether then return end
    local what = (not a.edit and not a.ether) and 'эдит и эфиры' or (not a.edit and 'эдит' or 'эфиры')
    say(T('Для вашего ранга недоступно: ') .. T(what) .. T('. Работают /adm, F.A.Q. и оформление.'), 0xFFFFAA33)
end

local origMain = main
main = function()
    while not isSampAvailable() do wait(200) end
    while not spawned() do wait(500) end
    wait(2000)

    GUARD.nick, GUARD.id = myNick(), myId()
    GUARD.dev = hasDevAccess()

    if GUARD.dev then
        say(T('Доступ разработчика выдан.'), 0xFF66FF66)
        installDevSave()
        if type(E.DEVMENU_START) == 'function' then pcall(E.DEVMENU_START) end
    else
        verifyRemote()
        GUARD.vrf = hA('r24:vrf:' .. tostring(GUARD.nick))   -- метка для якоря (radio24_logedit)
        GUARD.rank = askRank()
        if not GUARD.rank then
            shutdown('ранг не определён', 'Не удалось определить ранг через /find. Перезагрузите скрипт (Ctrl+R).')
        end
        if not (GUARD.ranksOk and GUARD.eranksOk and GUARD.aranksOk and GUARD.hranksOk) then shutdown('подпись списка рангов неверна', 'У вас изменены файлы хелпера. Скрипт отключён.') end
        GUARD.access = computeAccess(GUARD.rank)   -- заблокированный ранг не выгружает скрипт: он видит только /adm, F.A.Q. и оформление
    end
    GUARD.checked, GUARD.locked = true, false
    if GUARD.dev then GUARD.access = computeAccess(GUARD.sim) end
    limitedNotice()

    -- разработчику ранг нужен только для показа в меню, блокировки по нему нет
    if GUARD.dev then
        lua_thread.create(function() GUARD.rank = askRank() end)
    end

    lua_thread.create(function()
        local was, nick = true, GUARD.nick
        while true do
            wait(500)
            if GUARD.dev then GUARD.access = computeAccess(GUARD.sim) end   -- режим "как игрок": доступ по подставленному рангу
            pcall(limitsApply)
            if GUARD.access.ether == false then pcall(clampEther) end
            local now = spawned()
            if now and not was then
                wait(2000)
                if myNick() ~= nick then thisScript():reload() end
                if not GUARD.dev then
                    local r = askRank()
                    if r then
                        GUARD.rank = r
                        GUARD.access = computeAccess(r)
                    end
                end
            end
            was = now
        end
    end)

    origMain()
end
