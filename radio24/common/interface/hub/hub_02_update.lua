-- Radio24 Ether / hub, часть 2 из 3: вкладка «Обновление»: проверка, установка, прогресс.
local E = ETHER
-- локальные имена соседних частей (передаются через E._L)
if E._L.U == nil then return end
local U = E._L.U
local V2 = E._L.V2
local imgui = E._L.imgui
local new = E._L.new

-- вкладка "Обновление": проверка версии, установка (то же, что /adupd), прогресс и автообновление
local HU = { m = nil, msg = '', busy = false, at = 0, old = 0, auto = new.bool(true) }

local function txt(s)   -- ответы updFetch приходят в CP1251
    local ok, r = pcall(function() return u8(s) end)
    return ok and r or s
end
local function oldOnDisk(m)   -- сколько устаревших файлов из del= ещё лежит на диске
    local n = 0
    for _, f in ipairs(m.del or {}) do
        if doesFileExist(getWorkingDirectory() .. '\\' .. f:gsub('/', '\\')) then n = n + 1 end
    end
    return n
end
local function checkUpd()
    if HU.busy or (UPD and UPD.busy) then return end
    HU.busy, HU.msg = true, ''
    local ok = pcall(lua_thread.create, function()
        local ok2, m, err = pcall(updFetch)
        HU.busy = false
        if not ok2 or not m then
            HU.m, HU.msg = nil, 'Не удалось проверить: ' .. txt(tostring(ok2 and err or m))
            return
        end
        HU.m, HU.at, HU.old = m, os.time(), oldOnDisk(m)
    end)
    if not ok then HU.busy = false end
end
local function installUpd()
    if HU.busy or (UPD and UPD.busy) then return end
    pcall(lua_thread.create, function() updRun(true) end)   -- сам скачает, проверит, запишет и перезапустит скрипт
end

local function tabUpdate()
    local cur = tostring(thisScript().version)
    imgui.Text('Установлена версия: ' .. cur)
    if not UPD then imgui.TextColored(U.GRAY, 'Модуль обновления не загружен.'); return end
    if UPD.busy then
        imgui.TextColored(U.ORANGE, 'Идёт установка, не выходи из игры...')
        local p = UPD.progress or 0
        imgui.ProgressBar(p / 100, V2(-1, 22), p .. '%')
        return
    end
    imgui.Spacing()
    if HU.busy then imgui.TextColored(U.GRAY, 'Проверяю...')
    elseif imgui.Button('Проверить обновление##updchk', V2(240, 30)) then checkUpd() end
    local m = HU.m
    if m then
        local okc, c = pcall(verCmp, m.version, cur)
        local locData = tonumber((ucfgRead('radio24_dataver.txt') or ''):match('%d+')) or 0
        local dataNew = #m.data > 0 and m.dataver > locData
        imgui.Spacing()
        if okc and c > 0 then
            imgui.TextColored(U.GREEN, 'Доступна версия ' .. m.version)
            imgui.Text('Файлов кода к обновлению: ' .. #m.files)
            if HU.old > 0 then imgui.Text('Устаревших файлов уйдёт в корзину: ' .. HU.old) end
        elseif dataNew then
            imgui.TextColored(U.GREEN, 'Есть новые данные самообучения (код актуален).')
        else
            imgui.TextColored(U.GREEN, 'У вас последняя версия.')
        end
        if (okc and c > 0) or dataNew then
            imgui.Spacing()
            if imgui.Button('Установить обновление##updgo', V2(240, 34)) then installUpd() end
            imgui.TextWrapped('Скрипт скачает и проверит файлы, заменит их (старые копии останутся в бэкапе) и сам перезапустится. Конфиги и твои данные сохраняются.')
        end
        imgui.TextColored(U.GRAY, 'Проверено: ' .. os.date('%H:%M:%S', HU.at))
    end
    if HU.msg ~= '' then imgui.TextWrapped(HU.msg) end
    if type(updNotes) == 'function' then   -- «Что нового» (строки notes= из version.txt, сохраняются при обновлении)
        local okn, nt = pcall(updNotes)
        if okn and nt and #nt.lines > 0 then
            imgui.Separator()
            imgui.TextColored(U.ORANGE, 'Что нового в версии ' .. nt.version)
            for _, l in ipairs(nt.lines) do imgui.TextWrapped('- ' .. (l:gsub('%%', '%%%%'))) end
            if imgui.Button('Показать в чате##updnew', V2(180, 22)) and type(updShowNotes) == 'function' then pcall(updShowNotes, true) end
        end
    end
    imgui.Separator()
    HU.auto[0] = UPD.auto and true or false
    if imgui.Checkbox('Ставить новые версии автоматически (иначе только уведомление в чате)##updauto', HU.auto) then
        UPD.auto = HU.auto[0]
        pcall(updSaveCfg)
    end
    imgui.TextWrapped('Команды: /adupd - проверить и установить, /adupd check - только проверить.')
end

-- для следующих частей
E._L.tabUpdate = tabUpdate
