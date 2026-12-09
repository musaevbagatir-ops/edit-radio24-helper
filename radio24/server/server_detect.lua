-- Автоопределение сервера по синей строке "Вы подключились на ONLINE RP [Сервер: 1 - Texas]".
-- Сменился сервер -> профиль переключается и скрипт перезагружается (одно сообщение в чат). Совпал -> тишина.
-- Вручную сервер выбирает только разработчик (DEVX, кнопка в /adm); его выбор закрепляется замком radio24_srvlock.txt.
local MAP_N = { ['1'] = 'tx', ['2'] = 'fl', ['3'] = 'nv', ['4'] = 'hw' }
local MAP_NAME = { texas = 'tx', florida = 'fl', nevada = 'nv', hawaii = 'hw' }
local function lockPath() return CFG_ROOT .. 'radio24_srvlock.txt' end
function r24SrvLocked() local f = io.open(lockPath(), 'rb'); if f then f:close(); return true end return false end
function r24SrvLock(on)
    if on then local f = io.open(lockPath(), 'wb'); if f then f:write('1'); f:close() end
    else pcall(os.remove, lockPath()) end
end
-- ОГРАНИЧЕНИЯ ПО СЕРВЕРАМ: что доступно игрокам (не разработчику) на каждом сервере. 1 = доступно, 0 = закрыто.
-- Менять в меню разработчика, вкладка «Серверы» (кнопка «Записать в выпуск» переписывает следующую строку), потом поднять версию и залить файл.
R24_SRVLIM_CODE = 'tx.edit=1;tx.ether=1;fl.edit=1;fl.ether=0;nv.edit=1;nv.ether=0;hw.edit=1;hw.ether=0'
function r24SrvLimParse(code)
    local t = { tx = { edit = true, ether = true }, fl = { edit = true, ether = true }, nv = { edit = true, ether = true }, hw = { edit = true, ether = true } }
    for sv, k, v in tostring(code or ''):gmatch('(%a+)%.(%a+)=(%d)') do
        if t[sv] and t[sv][k] ~= nil then t[sv][k] = (v == '1') end
    end
    return t
end
R24_SRVLIM = r24SrvLimParse(R24_SRVLIM_CODE)
function r24SrvLimCode()
    local parts = {}
    for _, sv in ipairs({ 'tx', 'fl', 'nv', 'hw' }) do
        for _, k in ipairs({ 'edit', 'ether' }) do parts[#parts + 1] = sv .. '.' .. k .. '=' .. (R24_SRVLIM[sv][k] and '1' or '0') end
    end
    return table.concat(parts, ';')
end
-- kind: 'edit' | 'ether'. Закрыто ли это для игрока на текущем сервере. Разработчика не касается (кроме режима «как игрок»).
function r24SrvLimited(kind)
    if type(GUARD) == 'table' and GUARD.dev and GUARD.sim == nil then return false end
    local s = R24_SRVLIM[R24_SERVER or 'tx']
    return s ~= nil and s[kind] == false
end
function r24SrvLimWrite()   -- вносит текущие значения в строку R24_SRVLIM_CODE этого файла (для выпуска)
    local p = getWorkingDirectory() .. '\\radio24\\server\\server_detect.lua'
    local fh = io.open(p, 'rb'); if not fh then return false end
    local s = fh:read('*a'); fh:close()
    local code = r24SrvLimCode()
    local new, n = s:gsub("(R24_SRVLIM_CODE = ')[^']*(')", function(a, b) return a .. code .. b end, 1)
    if n ~= 1 then return false end
    local g = io.open(p, 'wb'); if not g then return false end
    g:write(new); g:close()
    R24_SRVLIM_CODE = code
    return true
end

-- настройки, которые теперь всегда включены (в меню их нет)
local FORCED = { 'Умная память', 'Запоминать', 'Не отправлять' }
function r24ForcedLabel(l)
    if type(l) ~= 'string' then return false end
    for _, w in ipairs(FORCED) do if l:find(w, 1, true) then return true end end
    return false
end
local function detect()
    local joined, pat = T('Вы подключились на'), T('Сервер:') .. '%s*(%d+)%s*%-%s*(%a+)'
    for i = 99, 0, -1 do
        local ok, txt = pcall(sampGetChatString, i)
        if ok and type(txt) == 'string' and txt:find(joined, 1, true) then
            local n, nm = txt:match(pat)
            if n then return MAP_N[n] or MAP_NAME[(nm or ''):lower()] end
        end
    end
end
local function forceOpts()
    pcall(function()
        if type(E) == 'table' and type(E.cfg) == 'table' then
            E.cfg.adNotify = true; E.cfg.audAuto = true; E.cfg.spy = true
            if E.save then E.save() end
        end
        if type(cfg) == 'table' and type(SETTING_LABELS) == 'table' then
            for k, l in pairs(SETTING_LABELS) do
                if r24ForcedLabel(l) then cfg[k] = true; if type(ui) == 'table' and ui[k] then ui[k][0] = true end end
            end
            if type(cfgSave) == 'function' then cfgSave() end
        end
    end)
end
lua_thread.create(function()
    wait(4000)
    lua_thread.create(function()                -- обязательные настройки применяем только после чтения файла
        while not R24_CFG_LOADED do wait(500) end
        forceOpts()
    end)
    while true do
        wait(5000)
        local ok, id = pcall(detect)
        if ok and id and id ~= R24_SERVER and not (type(DEVX) == 'table' and r24SrvLocked()) then
            if r24SetServer(id) then
                sayH(T('Сервер определён: ') .. (id == 'fl' and T('Флорида') or id == 'hw' and T('Гавайи') or id == 'nv' and T('Невада') or T('Техас')) .. T('. Скрипт перезагружается...'), 0xFF66CCFF)
                wait(500)
                thisScript():reload()
                return
            end
        end
    end
end)
