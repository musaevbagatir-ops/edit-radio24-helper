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
    hud = new.bool(E.cfg.hudOn ~= false), hudx = new.int(E.cfg.hudX or 99), hudy = new.int(E.cfg.hudY or 56),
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

local function tabHome()
    imgui.Spacing()
    local w = halfW()
    if imgui.Button('/edit  -  хелпер объявлений' .. ((E.adCount or 0) > 0 and ('\nнеобработанных: ' .. E.adCount) or '') .. '##hubedit', V2(w, 90)) then openEdit() end
    imgui.SameLine()
    if imgui.Button('/nmenu  -  эфиры##hubeth', V2(w, 90)) then openEther() end
    if (E.adCount or 0) > 0 and imgui.Button('Сбросить счётчик объявлений##adcnt0', V2(240, 22)) then E.adReset() end
    imgui.Spacing()
    local editOn = type(cfg) == 'table' and cfg.enabled
    if E.editBlocked() then imgui.TextColored(U.RED, '/edit: заблокирован (ранг)')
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
    imgui.TextWrapped('Автообновление: вкладка «Обновление». Цвета, прозрачность и размер окон: вкладка «Оформление».')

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
    B.adn[0] = E.cfg.adNotify ~= false
    if imgui.Checkbox('Клавиша /edit работает только в течение минуты после уведомления об объявлении##hkad', B.hkad) then E.cfg.hkAdOnly = B.hkad[0]; E.ui.dirty = true end
    if imgui.Checkbox('Заменять синюю строку «Пришло новое объявление» уведомлением R24EDIT##adn', B.adn) then E.cfg.adNotify = B.adn[0]; E.ui.dirty = true end
    B.hud[0] = E.cfg.hudOn ~= false
    if imgui.Checkbox('Мини-панель справа: в редакции, отправлено, скорость, заработок##hud', B.hud) then E.cfg.hudOn = B.hud[0]; E.save() end
    if E.cfg.hudOn ~= false then
        if imgui.SliderInt('Мини-панель: правый край, % ширины экрана##hudx', B.hudx, 10, 100) then E.cfg.hudX = B.hudx[0]; E.hudDirtyAt = os.clock() end
        if imgui.SliderInt('Мини-панель: верх, % высоты экрана##hudy', B.hudy, 0, 95) then E.cfg.hudY = B.hudy[0]; E.hudDirtyAt = os.clock() end
    end

    sect('/edit - хелпер объявлений')
    if E.editBlocked() then
        if imgui.Selectable('Хелпер /edit: нет доступа (ранг заблокирован)##setedit') then E.noAccess('E') end
    elseif imgui.Checkbox('Хелпер /edit включён##setedit', B.edit) then E.setEdit(B.edit[0]) end
    if type(ui) == 'table' and type(SETTING_LABELS) == 'table' and type(SETTING_ORDER) == 'table' then
        for _, k in ipairs(SETTING_ORDER) do
            if ui[k] and SETTING_LABELS[k] then
                if imgui.Checkbox(SETTING_LABELS[k] .. '##set_' .. k, ui[k]) then
                    cfg[k] = ui[k][0]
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
        if imgui.Checkbox('Обновлять число слушателей автоматически##setaud', B.aud) then E.cfg.audAuto = B.aud[0]; E.ui.dirty = true end
        if imgui.Checkbox('Писать в лог строки чата про звонки и эфир (для настройки)##setspy', B.spy) then E.cfg.spy = B.spy[0]; E.ui.dirty = true end
        if imgui.SliderInt('Пауза между сообщениями в /t, мс##setdl', B.delay, 1000, 6000) then E.cfg.delay = B.delay[0]; E.ui.dirty = true end
    end
end

-- для следующих частей
E._L.B, E._L.U, E._L.V2, E._L.V4, E._L.imgui, E._L.new, E._L.tabHome, E._L.tabSettings = B, U, V2, V4, imgui, new, tabHome, tabSettings
