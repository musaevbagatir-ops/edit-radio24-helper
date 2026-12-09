-- Radio24 Ether / hub, часть 1 из 3: общее меню /adm: главная и настройки (разделы: общие, /edit, /nmenu).
local E = ETHER

local U = E.uih
if not U then return end
local imgui, ffi, new, V2, V4 = U.imgui, U.ffi, U.new, U.V2, U.V4

local B = {
    acc = new.float[3](E.cfg.accent[1], E.cfg.accent[2], E.cfg.accent[3]),
    alpha = new.float(E.cfg.alpha), round = new.int(E.cfg.round), delay = new.int(E.cfg.delay),
    edit = new.bool(true), eth = new.bool(true), aud = new.bool(E.cfg.audAuto ~= false), spy = new.bool(E.cfg.spy and true or false),
    hkad = new.bool(E.cfg.hkAdOnly ~= false), adn = new.bool(E.cfg.adNotify ~= false),
}

-- /adm: открыть/закрыть общее меню; fn - как открыть окно /edit (задаёт app.lua). tab: 'home' | 'set' | 'upd' | 'style' | 'faq'
function E.admChoice(fn)
    E.admHelper = fn
    E.ui.hub[0] = not E.ui.hub[0]
end
function E.openHub(tab) E.ui.hubGo = tab; E.ui.hub[0] = true end
local function openEdit()
    if E.editBlocked() then E.noAccess('E'); return end
    if type(cfg) == 'table' and not cfg.enabled then
        if type(editOffNotice) == 'function' then pcall(editOffNotice) end
        return
    end
    E.ui.hub[0] = false
    if E.admHelper then pcall(E.admHelper) elseif type(win) ~= 'nil' then pcall(function() win[0] = true end) end
end
local function openEther()
    if E.allowed() and E.cfg.enabled ~= false then E.ui.hub[0] = false end
    E.openMain()   -- если нельзя, сам скажет почему (ранг / в разработке / выключено)
end
local function halfW()
    local ok, v = pcall(function() return imgui.GetContentRegionAvail().x end)
    return (ok and type(v) == 'number' and v > 200) and (v - 10) / 2 or 320
end

-- выбор сервера: обычно определяется сам (server_detect.lua); вручную только у разработчика: кнопки в меню разработчика
-- (dev/dev_02_access.lua, вкладка «Обзор», srvPickDev), здесь остался только E.setServer
function E.setServer(id, manual)
    if id == (R24_SERVER or 'tx') then return end
    if manual and type(r24SrvLock) == 'function' then r24SrvLock(true) end
    if type(r24SetServer) == 'function' and r24SetServer(id) then
        sayH(T('Сервер: ') .. (id == 'fl' and T('Флорида') or id == 'hw' and T('Гавайи') or id == 'nv' and T('Невада') or T('Техас')) .. T('. Скрипт перезагружается...'), 0xFF66CCFF)
        E.ui.hub[0] = false
        if type(win) ~= 'nil' then pcall(function() win[0] = false end) end
        lua_thread.create(function() wait(400); thisScript():reload() end)
    end
end
local function tabHome()
    imgui.Spacing()
    local w = halfW()
    if imgui.Button('/edit  -  хелпер объявлений' .. ((E.adCount or 0) > 0 and ('\nнеобработанных: ' .. E.adCount) or '') .. '##hubedit', V2(w, 90)) then openEdit() end
    imgui.SameLine()
    if imgui.Button('/nmenu  -  эфиры##hubeth', V2(w, 90)) then openEther() end
    if (E.adCount or 0) > 0 and imgui.Button('Сбросить счётчик объявлений##adcnt0', V2(240, 22)) then E.adReset() end
    imgui.Spacing()
    local editOn = type(cfg) == 'table' and cfg.enabled
    if E.editBlocked() then imgui.TextColored(U.RED, (GUARD and GUARD.access and GUARD.access.edit == false) and '/edit: заблокирован (ранг)' or '/edit: пока недоступен на этом сервере')
    else imgui.TextColored(editOn and U.GREEN or U.GRAY, editOn and '/edit: включён' or '/edit: выключен') end
    if E.rankBlocked() then imgui.TextColored(U.RED, '/nmenu: заблокирован (ранг)')
    elseif not E.allowed() then imgui.TextColored(U.GRAY, '/nmenu: в разработке')
    else imgui.TextColored(E.cfg.enabled ~= false and U.GREEN or U.GRAY, E.cfg.enabled ~= false and '/nmenu: включён' or '/nmenu: выключен') end
    imgui.Spacing()
    imgui.TextWrapped('/adm - это общее меню, /edit - сразу хелпер объявлений, /nmenu - сразу меню эфиров, /adh - включить или выключить весь хелпер. Отдельно /edit и /nmenu включаются во вкладке «Настройки».')
end

local function sect(t)
    imgui.Spacing()
    imgui.TextColored(U.ORANGE, t)
    imgui.Separator()
end

local function tabSettings()
    B.edit[0] = type(cfg) == 'table' and cfg.enabled and true or false
    B.eth[0] = E.cfg.enabled ~= false

    sect('Общие')
    if imgui.Button('Включить / выключить весь хелпер (/adh)##setall', V2(360, 28)) then E.toggleAll() end
    if imgui.Button('Подсказки: включить везде##shon', V2(240, 26)) then
        if type(HLP) == 'table' and HLP.setAll then HLP.setAll(true) end
        E.hintSetAll(true)
    end
    imgui.SameLine()
    if imgui.Button('Подсказки: выключить везде##shoff', V2(240, 26)) then
        if type(HLP) == 'table' and HLP.setAll then HLP.setAll(false) end
        E.hintSetAll(false)
    end
    imgui.TextWrapped('Автообновление: вкладка «Обновление». Цвета, прозрачность, размер окон и мини-панель справа: вкладка «Оформление».')

    sect('Горячие клавиши')
    imgui.TextWrapped('«Назначить», затем нажми клавишу (Esc - отмена). Клавиши не срабатывают, пока открыт чат, диалог или поле ввода. По умолчанию назначена только R для /edit: она открывает /edit после уведомления о новом объявлении.')
    for _, h in ipairs(E.HK_LIST or {}) do
        local cap = (E.hkCap == h.id)
        imgui.Text(h.title)
        imgui.SameLine(250)
        imgui.TextColored(cap and U.ORANGE or U.GREEN, cap and 'нажми клавишу...' or E.hkName(E.cfg[h.id]))
        imgui.SameLine(420)
        if imgui.Button('Назначить##hkset' .. h.id, V2(100, 22)) then E.hkStart(h.id) end
        imgui.SameLine()
        if imgui.Button('Сбросить##hkclr' .. h.id, V2(90, 22)) then E.hkClear(h.id) end
    end
    B.hkad[0] = E.cfg.hkAdOnly ~= false
    E.cfg.adNotify = true; E.cfg.audAuto = true; E.cfg.spy = true   -- всегда включено
    if imgui.Checkbox('Клавиша /edit работает только в течение минуты после уведомления об объявлении##hkad', B.hkad) then E.cfg.hkAdOnly = B.hkad[0]; E.ui.dirty = true end

    sect('/edit - хелпер объявлений')
    if E.editBlocked() then
        if imgui.Selectable('Хелпер /edit: нет доступа (ранг заблокирован)##setedit') then E.noAccess('E') end
    elseif imgui.Checkbox('Хелпер /edit включён##setedit', B.edit) then E.setEdit(B.edit[0]) end
    if type(ui) == 'table' and type(SETTING_LABELS) == 'table' and type(SETTING_ORDER) == 'table' then
        for _, k in ipairs(SETTING_ORDER) do
            if ui[k] and SETTING_LABELS[k] and type(r24ForcedLabel) == 'function' and r24ForcedLabel(SETTING_LABELS[k]) then
                cfg[k] = true; ui[k][0] = true   -- всегда включено, в меню не показываем
            elseif ui[k] and SETTING_LABELS[k] then
                if imgui.Checkbox(SETTING_LABELS[k] .. '##set_' .. k, ui[k]) then
                    local A = (type(GUARD) == 'table' and GUARD.access) or {}
                    if ui[k][0] and ((k == 'helperOn' and A.helper == false) or ((k == 'autoSendMemory' or k == 'autoNext') and A.auto ~= true)) then
                        ui[k][0] = false
                        pcall(sayE or say, T('Нет доступа: ваш ранг не входит в список разрешённых для этой функции.'), 0xFFFF6666)
                    end
                    cfg[k] = ui[k][0]
                    if k == 'helperOn' and S and S.original and S.original ~= '' and type(loadAd) == 'function' then pcall(loadAd, S.original, S.author) end
                    if type(cfgSave) == 'function' then cfgSave() end
                end
            end
        end
    end

    sect('/nmenu - эфиры')
    if E.rankBlocked() then
        if imgui.Selectable('Эфиры: нет доступа (ранг заблокирован)##seteth') then E.noAccess('R') end
    elseif not E.allowed() then
        imgui.TextColored(U.GRAY, 'Эфиры: в разработке')
    else
        if imgui.Checkbox('Эфиры включены##seteth', B.eth) then E.setEther(B.eth[0]) end
    end
end

-- для следующих частей
E._L.B, E._L.U, E._L.V2, E._L.V4, E._L.imgui, E._L.new, E._L.tabHome, E._L.tabSettings = B, U, V2, V4, imgui, new, tabHome, tabSettings
