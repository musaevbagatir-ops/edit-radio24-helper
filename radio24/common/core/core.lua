-- radio24/common/core/core.lua: основа: подключения, настройки, утилиты. Строки оригинала 1-104. Общее окружение модулей, см. radio24_helper.lua




-- Хелпер редактирования объявлений Radio24 (Online RP) по ПРО.
-- Нужны: MoonLoader, SAMP.Lua, SAMPFUNCS, mimgui. Файл хранить в UTF-8.
-- Порядок работы в окне:  Список -> выбрал объявление -> действия
--   (Отправить как есть / Редактировать / Удалить / Админам) -> "Принять" -> готово.
-- На каждом шаге есть кнопка "Назад".
-- Команды:
--   /edit   - (серверная команда) + открывает окно хелпера
--   /adm    - открыть/закрыть окно        /adref   - справочник
--   /adfix [текст] - разобрать любой текст /adh     - включить/выключить хелпер
--   /adspy  - лог диалогов в moonloader/radio24/config/core/radio24_dialogs.txt
--   /adstatus - диагностика        /adtest  - прогон примеров ПРО (самопроверка)

sampev = require 'lib.samp.events'
encoding = require 'encoding'
ffi = require 'ffi'
encoding.default = 'CP1251'
u8 = encoding.UTF8
function T(s) return u8:decode(s) end          -- UTF-8 литерал -> CP1251
okUi, imgui = pcall(require, 'mimgui')

---------------------------------------------------------------------
-- НАСТРОЙКИ
---------------------------------------------------------------------
cfg = {
    enabled        = true,
    dialogTitle    = T('объявлен'),  -- часть заголовка списка объявлений
    maxLength      = 80,
    minPrice       = 100,
    maxPrice       = 100000000,
    -- переключатели (сохраняются)
    autoRemember   = true,   -- запоминать "исходник -> отправленный текст"
    autoSendMemory = false,  -- автоотправка, если объявление есть в памяти
    autoNext       = false,  -- после отправки сразу открывать следующее объявление (только разработчик)
    dollarPrefix   = false,  -- false: 1.500.000$   true: $1.500.000
    adIsRow        = true,   -- строка с текстом объявления в меню - тоже пункт списка (влияет на номера пунктов)
    verifyEdit     = true,   -- не отправлять, если сервер не применил правку (в меню остался старый текст)
    helperOn       = true,   -- помощник подбора объявлений (разбор по ПРО, варианты, комментарии); false: только память, копирование и быстрая правка исходника
    learn          = true,   -- умная память: учиться на моих правках и отказах
}
BOOLS = { 'autoRemember', 'autoSendMemory', 'autoNext', 'dollarPrefix', 'adIsRow', 'verifyEdit', 'learn', 'helperOn' }
-- подсказки (помощь) включаются отдельно для каждой вкладки меню, по умолчанию ВКЛ
HINTPAGES = { 'ads', 'estats', 'mem', 'names', 'stray', 'tr', 'auto', 'jrnl', 'tests', 'ctr', 'faq', 'ref', 'cfg' }
HINTKEYS = {}
for _, id in ipairs(HINTPAGES) do HINTKEYS[#HINTKEYS + 1] = 'hint' .. id; cfg['hint' .. id] = true end

-- @@cfgpaths begin
-- Все конфиги лежат в moonloader\radio24\config\<блок>\ (папки блоков: core, processing, learning, security, interface, updates, ether; к папкам кода они не привязаны). Путь к файлу: cfgPath('radio24_имя.txt').
-- Какой файл в каком блоке - таблица CFG_BLOCK ниже. Новый файл конфига: допиши его сюда, иначе он ляжет в корень radio24\config.
-- Старая папка moonloader\config переносится сама один раз при первом запуске (cfgMigrate).
DIR = ''
CFG_SEP = package.config:sub(1, 1)
CFG_ROOT = getWorkingDirectory() .. CFG_SEP .. 'radio24' .. CFG_SEP .. 'config' .. CFG_SEP
CFG_OLD = getWorkingDirectory() .. CFG_SEP .. 'config' .. CFG_SEP
-- Сервер ПРО: 'tx' (Техас, 01) или 'fl' (Флорида, 02) или 'hw' (Hawaii, 04) или 'nv' (Nevada, 03). Выбор лежит в config\radio24_server.txt (переключатель в /adm).
R24_SERVER = 'tx'
pcall(function()
    local f = io.open(CFG_ROOT .. 'radio24_server.txt', 'rb')
    if f then local v = f:read('*a'); f:close(); if v and v:find('fl', 1, true) then R24_SERVER = 'fl' elseif v and v:find('hw', 1, true) then R24_SERVER = 'hw' elseif v and v:find('nv', 1, true) then R24_SERVER = 'nv' end end
end)
CFG_BLOCKS = { 'core', 'processing', 'learning', 'security', 'interface', 'updates' }
CFG_BLOCK = {
    ['radio24_settings.txt'] = 'core',
    ['radio24_edits.txt'] = 'core',
    ['radio24_dialogs.txt'] = 'core',
    ['radio24_confirm.txt'] = 'core',
    ['radio24_moved.txt'] = 'core',
    ['radio24_trules.txt'] = 'processing',
    ['radio24_tags.txt'] = 'processing',
    ['radio24_strays.txt'] = 'processing',
    ['radio24_errors.txt'] = 'processing',
    ['radio24_adqlog.txt'] = 'processing',   -- журнал расхождений очереди необработанных объявлений
    ['radio24_refseed.txt'] = 'processing',
    ['radio24_learn.txt'] = 'learning',
    ['radio24_learnlog.txt'] = 'learning',
    ['radio24_stats.txt'] = 'learning',
    ['radio24_catpref.txt'] = 'learning',
    ['radio24_names.txt'] = 'learning',
    ['radio24_people.txt'] = 'learning',
    ['radio24_cats.txt'] = 'learning',
    ['radio24_auto.txt'] = 'learning',
    ['radio24_memory.txt'] = 'learning',
    ['radio24_src.txt'] = 'learning',
    ['radio24_srclog.txt'] = 'learning',
    ['radio24_tests.txt'] = 'security',
    ['radio24_adtest.txt'] = 'security',
    ['radio24_ctr.txt'] = 'security',
    ['radio24_contracts.json'] = 'security',
    ['radio24_contracts_dl.json'] = 'security',
    ['radio24_find.txt'] = 'security',
    ['radio24_theme.txt'] = 'interface',
    ['radio24_upd.txt'] = 'updates',
    ['radio24_updated.txt'] = 'updates',
    ['radio24_updblock.txt'] = 'updates',
    ['radio24_cfgver.txt'] = 'updates',
    ['radio24_dataver.txt'] = 'updates',
    ['radio24_migout.txt'] = 'updates',
    ['radio24_notes.txt'] = 'updates',
    ['radio24_upd_tmp.dat'] = 'updates',
}
CFG_OLDDIRS = { 'radio24_cfgbak', 'radio24_backup', 'radio24_base', 'radio24_pending' }
-- данные игрока, которые у каждого сервера свои: для не-Техаса лежат в config\<сервер>\<блок>\
FL_DATA = {}
for _, n in ipairs({ 'names', 'trules', 'tags', 'strays', 'cats', 'catpref', 'tests', 'learn', 'learnlog', 'stats', 'people',
    'auto', 'memory', 'src', 'srclog', 'refseed', 'ctr' }) do FL_DATA['radio24_' .. n .. '.txt'] = true end
FL_DATA['radio24_dataver.txt'] = true    -- номер набора данных у каждого сервера свой
FL_DATA['radio24_contracts.json'] = true   -- контракты у каждого сервера свои
local cfgMade = {}
function cfgMkdir(path)
    path = path:gsub('[\\/]+$', '')
    if cfgMade[path] then return end
    local parent = path:match('^(.*)[\\/][^\\/]+$')
    if parent and parent ~= '' and not parent:match('^%a:$') then cfgMkdir(parent) end
    pcall(function() if not doesDirectoryExist(path) then createDirectory(path) end end)
    cfgMade[path] = true
end
function cfgPath(name)
    local b = CFG_BLOCK[name]
    if b then
        local root = CFG_ROOT
        if R24_SERVER ~= 'tx' and FL_DATA[name] then root = CFG_ROOT .. R24_SERVER .. CFG_SEP end
        local d = root .. b .. CFG_SEP; cfgMkdir(d); return d .. name
    end
    if name:find('[\\/]') then local d = CFG_ROOT .. 'updates' .. CFG_SEP; cfgMkdir(d); return d .. name end   -- подпапки обновлений
    cfgMkdir(CFG_ROOT); return CFG_ROOT .. name
end
function r24SetServer(id)   -- сохранить выбор сервера (перезагрузку делает вызывающий)
    cfgMkdir(CFG_ROOT)
    local f = io.open(CFG_ROOT .. 'radio24_server.txt', 'wb')
    if not f then return false end
    f:write((id == 'fl' or id == 'hw' or id == 'nv') and id or 'tx'); f:close()
    return true
end
local function cfgExists(p) local f = io.open(p, 'rb'); if f then f:close(); return true end return false end
local function cfgMove(old, new)
    if not cfgExists(old) or cfgExists(new) then return end      -- чужое не затираем
    if os.rename(old, new) then return end
    local f = io.open(old, 'rb'); if not f then return end
    local s = f:read('*a'); f:close()
    local g = io.open(new, 'wb'); if not g then return end
    g:write(s); g:close()
    pcall(os.remove, old)
end
function cfgMigrate()
    local flag = cfgPath('radio24_moved.txt')
    if cfgExists(flag) then return end
    for name in pairs(CFG_BLOCK) do cfgMove(CFG_OLD .. name, cfgPath(name)) end
    for _, d in ipairs(CFG_OLDDIRS) do
        local o, n = CFG_OLD .. d, CFG_ROOT .. 'updates' .. CFG_SEP .. d
        if doesDirectoryExist(o) and not doesDirectoryExist(n) then pcall(os.rename, o, n) end
    end
    pcall(function()                                             -- остальные radio24_* файлы старой папки
        local lfs = require('lfs')
        for nm in lfs.dir(CFG_OLD) do
            if nm:match('^radio24_') and lfs.attributes(CFG_OLD .. nm, 'mode') == 'file' then cfgMove(CFG_OLD .. nm, cfgPath(nm)) end
        end
    end)
    local f = io.open(flag, 'wb'); if f then f:write('moved from moonloader\\config\n'); f:close() end
end
function ensureDir()
    DIR = CFG_ROOT
    cfgMkdir(CFG_ROOT)
    for _, b in ipairs(CFG_BLOCKS) do cfgMkdir(CFG_ROOT .. b .. CFG_SEP) end
    pcall(cfgMigrate)
    pcall(r24RecoverAll)   -- если вылет пришёлся между записью и переименованием: вернуть файл из .tmp или .bak
end
-- @@cfgpaths end

function cfgSave()
    if not R24_CFG_LOADED then return end   -- до cfgLoad в памяти значения по умолчанию: ими нельзя затирать файл
    pcall(function()
        local f = r24OpenW(cfgPath('radio24_settings.txt'), 'wb')
        if not f then return end
        for _, k in ipairs(BOOLS) do f:write(k, '=', cfg[k] and '1' or '0', '\n') end
        for _, k in ipairs(HINTKEYS) do f:write(k, '=', cfg[k] and '1' or '0', '\n') end
        f:close()
    end)
end

function cfgLoad()
    pcall(function()
        local f = io.open(cfgPath('radio24_settings.txt'), 'rb')
        if not f then return end
        for line in f:lines() do
            local k, v = line:match('^(%w+)=(%d)')
            if k and cfg[k] ~= nil then cfg[k] = (v == '1') end
        end
        f:close()
    end)
    R24_CFG_LOADED = true
end

---------------------------------------------------------------------
-- Регистр в CP1251
---------------------------------------------------------------------
function lo(s)
    s = s:gsub('[\192-\223]', function(c) return string.char(c:byte() + 32) end)
    s = s:gsub('\168', '\184')
    return s:lower()
end

function up(s)
    s = s:gsub('[\224-\255]', function(c) return string.char(c:byte() - 32) end)
    s = s:gsub('\184', '\168')
    return s:upper()
end

function isLetter(c)
    local b = c:byte()
    return c:match('%a') ~= nil or (b and (b >= 192 or b == 168 or b == 184))
end

function isUpper(c)
    local b = c:byte()
    return c:match('%u') ~= nil or (b and ((b >= 192 and b <= 223) or b == 168))
end

function stripColors(s) return (s:gsub('{%x%x%x%x%x%x}', '')) end
function trim(s) return (s:match('^%s*(.-)%s*$')) end

function set(list)
    local r = {}
    for _, w in ipairs(list) do r[T(w)] = true end
    return r
end

---------------------------------------------------------------------
-- Журнал ошибок (все потоки) и безопасная запись файлов
---------------------------------------------------------------------
-- R24_ERRS: общий журнал за сессию (меню разработчика -> Журнал, /adm -> Отчёт). R24_ERR('имя', ошибка) добавляет запись.
R24_ERRS = R24_ERRS or {}
function R24_ERR(src, err)
    R24_ERRS[#R24_ERRS + 1] = { t = os.time(), src = tostring(src), msg = tostring(err) }
    if #R24_ERRS > 100 then table.remove(R24_ERRS, 1) end
    pcall(print, '[radio24] ' .. tostring(src) .. ': ' .. tostring(err))
end

-- Каждый поток хелпера (lua_thread.create) идёт через xpcall: необработанная ошибка попадает в журнал с трассировкой,
-- а не только в консоль MoonLoader. Подмена действует только в общем окружении модулей хелпера.
do
    local baseThread = lua_thread
    if type(baseThread) == 'table' and type(baseThread.create) == 'function' then
        local origCreate = baseThread.create
        local function where()
            for lvl = 3, 8 do
                local ok, info = pcall(debug.getinfo, lvl, 'Sl')
                if not ok or not info then break end
                if info.what ~= 'C' then
                    local src = tostring(info.short_src or ''):gsub('\\', '/')
                    return (src:match('radio24/(.+)%.lua$') or src:match('([^/]+)$') or '?') .. ':' .. tostring(info.currentline or '?')
                end
            end
            return '?'
        end
        lua_thread = setmetatable({
            create = function(fn, ...)
                if type(fn) ~= 'function' then return origCreate(fn, ...) end
                local at = where()
                local n, args = select('#', ...), { ... }
                return origCreate(function()
                    local ok, e = xpcall(function() return fn(unpack(args, 1, n)) end, function(m) return debug.traceback(tostring(m), 2) end)
                    if not ok then R24_ERR('поток ' .. at, e) end
                end)
            end,
        }, { __index = baseThread })
    end
end

local function r24Size(p)
    local f = io.open(p, 'rb')
    if not f then return nil end
    local n = f:seek('end')
    f:close()
    return n
end
local function r24Slurp(p)
    local f = io.open(p, 'rb')
    if not f then return nil end
    local s = f:read('*a')
    f:close()
    return s
end

-- Запись через временный файл: пишем в <файл>.tmp, потом переименовываем; прошлая версия остаётся рядом как <файл>.bak.
-- Вылет игры посреди записи оставляет рабочий файл целым. Использование: local f = r24OpenW(путь, 'wb'); f:write(...); f:close()
function r24OpenW(path, mode)
    mode = mode or 'wb'
    local tmp = path .. '.tmp'
    local f = io.open(tmp, mode)
    if not f then return io.open(path, mode) end   -- как раньше
    local w = { _f = f }
    function w:write(...) self._f:write(...); return self end
    function w:flush() self._f:flush() end
    function w:close()
        self._f:close()
        local bak = path .. '.bak'
        local done = false
        if r24Size(tmp) then
            local had = r24Size(path)
            if had then pcall(os.remove, bak) end
            if (not had) or os.rename(path, bak) then
                if os.rename(tmp, path) then done = true
                elseif had then pcall(os.rename, bak, path) end
            end
        end
        if not done then   -- не вышло: пишем напрямую, как раньше
            local s = r24Slurp(tmp)
            if s then
                local g = io.open(path, 'wb')
                if g then g:write(s); g:close() end
            end
            pcall(os.remove, tmp)
        end
        return true
    end
    return w
end

-- файла нет, а рядом лежит .tmp (запись дошла до конца) или .bak: возвращаем его на место
function r24RecoverFile(p)
    if r24Size(p) then return false end
    local s = r24Slurp(p .. '.tmp')
    if not s or #s == 0 then s = r24Slurp(p .. '.bak') end
    if not s or #s == 0 then return false end
    local g = io.open(p, 'wb')
    if not g then return false end
    g:write(s); g:close()
    R24_RECOVERED = (R24_RECOVERED or 0) + 1
    return true
end
function r24RecoverAll()
    for name in pairs(CFG_BLOCK) do pcall(r24RecoverFile, cfgPath(name)) end
end
