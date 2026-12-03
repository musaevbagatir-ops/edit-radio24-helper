-- Radio24 Ether / ui, часть 4 из 4: справочник (как в /edit: список разделов), страницы и окно /nmenu.
local E = ETHER
-- локальные имена соседних частей (передаются через E._L)
if E._L.B == nil then return end
local B = E._L.B
local OPEN = E._L.OPEN
local V2 = E._L.V2
local GRAY, ORANGE = E._L.GRAY, E._L.ORANGE
local ffi = E._L.ffi
local flush = E._L.flush
local guarded = E._L.guarded
local imgui = E._L.imgui
local lowU = E._L.lowU
local popTheme = E._L.popTheme
local pushTheme = E._L.pushTheme
local safe = E._L.safe
local str = E._L.str
local tabLive = E._L.tabLive
local tabThemes = E._L.tabThemes
local tabPauses = E._L.tabPauses
local tabStats = E._L.tabStats
local themeOn = E._L.themeOn

-- ===== раздел справочника "ППЭ" =====
local function drawPPE()
    imgui.Text('Поиск:')
    imgui.SameLine()
    imgui.PushItemWidth(300)
    imgui.InputText('##ppes', B.search, ffi.sizeof(B.search))
    imgui.PopItemWidth()
    local q = lowU(str(B.search))
    imgui.BeginChild('##ppec', V2(0, 0), true)
    for si, sec in ipairs(E.PPE) do
        local ls = {}
        for line in (sec.text .. '\n'):gmatch('(.-)\n') do
            if q == '' or lowU(line):find(q, 1, true) then ls[#ls + 1] = line end
        end
        if #ls > 0 then
            if imgui.CollapsingHeader(sec.title .. '##ppe' .. si, (q ~= '') and OPEN or 0) then
                for _, l in ipairs(ls) do
                    if l ~= '' then imgui.TextWrapped(l) end
                end
            end
        end
    end
    imgui.EndChild()
end

-- ===== справочник: список разделов, как вкладка "Справочник" в /edit (common/interface/edit/refbook.lua) =====
-- Новый раздел: E.refbookAdd('id', 'Название', 'подсказка', function() ... end)
E.REFBOOK = { { id = 'ppe', title = 'ППЭ', hint = 'Правила проведения эфиров, есть поиск', draw = drawPPE } }
function E.refbookAdd(id, title, hint, draw)
    for _, s in ipairs(E.REFBOOK) do
        if s.id == id then s.title, s.hint, s.draw = title, hint, draw; return end
    end
    E.REFBOOK[#E.REFBOOK + 1] = { id = id, title = title, hint = hint, draw = draw }
end

local function drawRef()
    local sec
    if E.ui.refSec then for _, s in ipairs(E.REFBOOK) do if s.id == E.ui.refSec then sec = s end end end
    if not sec then
        E.ui.refSec = nil
        imgui.TextWrapped('Выбери раздел справочника.')
        imgui.Spacing()
        for _, s in ipairs(E.REFBOOK) do
            if imgui.Button(s.title .. '##eref' .. s.id, V2(260, 32)) then E.ui.refSec = s.id end
            if s.hint and s.hint ~= '' then imgui.SameLine(); imgui.TextColored(GRAY, s.hint) end
        end
        return
    end
    if imgui.Button('< К разделам##erefback') then E.ui.refSec = nil; return end
    imgui.SameLine()
    imgui.TextColored(ORANGE, sec.title)
    imgui.Separator()
    safe(sec.draw)
end

-- ===== меню слева по группам (как в /edit) =====
local NAV = {
    { 'ЭФИР', { 'live', 'В эфире' }, { 'forum', 'Заявки на эфир' }, { 'pauses', 'Рекламные паузы' }, { 'stats', 'Статистика' }, { 'themes', 'Темы и бинды' } },
    { 'ПОМОЩЬ', { 'log', 'Журнал эфиров' }, { 'ref', 'Справочник' } },
}
local TITLE = { live = 'В эфире', forum = 'Заявки на эфир', pauses = 'Рекламные паузы', stats = 'Статистика', themes = 'Темы и бинды', log = 'Журнал эфиров', ref = 'Справочник' }
local PAGE_FN = { log = function() if E.tabLog then E.tabLog() else imgui.TextColored(GRAY, 'Модуль журнала не загружен.') end end, live = tabLive, forum = function() if E.tabForum then E.tabForum() else imgui.TextColored(GRAY, 'Модуль заявок не загружен (смотри журнал разработчика).') end end, pauses = tabPauses, stats = tabStats, themes = tabThemes, ref = drawRef }
-- подсказки страниц (как в /edit): серое «(помощь)» у заголовка, галочка «Подсказки» справа
local HELP = {
    log = 'Всё, что делают эфиры: клики по репликам, отправка в /t, вход и выход, «Не флудите», ошибки. Пишется на диск сразу, после вылета нажми «Загрузить из файла».',
    live = 'Порядок: выбери тему, впиши «Мой номер» (и победителя, если нужен), нажми «Начать эфир». Реплики по ходу эфира - кнопки ниже. Ряд кнопок под ними - панель подключения слушателей. Ниже общий чат эфира и список обращающихся. «Завершить эфир» отправит бинд конца и выйдет из эфира.',
    pauses = 'Отметь галочками контракты, которые идут рекламной паузой. Выбранные попадут в список «Паузы в этом эфире»: снимай галочки с лишних и жми «Запустить рекламную паузу». Можно включить таймер: напоминание или автозапуск через N минут после входа в эфир.',
    stats = 'Эфиры за сегодня и за 14 дней. Запись делается, когда эфир закончен. Здесь же кнопка сохранения чата эфира в файл.',
    themes = 'Слева темы, справа их бинды: начало, реплики по ходу эфира и конец. Одна строка - одно сообщение в /t. Внизу «Предпросмотр» показывает, как строки уйдут с подстановками.',
    forum = 'Здесь видно, кто и на какое время подал заявку на занятие эфира на форуме (тема, ник, дата, время), занят ли эфир сейчас по заявкам, где свободно, и можно собрать готовый текст своей заявки. Форум не показывает, кто реально в эфире: это подсказка по заявкам.',
    ref = 'Справочник по разделам. Нажми на раздел, чтобы открыть, «< К разделам» вернёт назад.',
}
local hintCb = imgui.new.bool(true)
E.ui.page = E.ui.page or 'live'

imgui.OnFrame(function()
    flush()
    return E.ui.main[0]
end, guarded(function(self)
    if type(THEME_TICK) == 'function' then pcall(THEME_TICK) end
    local sw, sh = getScreenResolution()
    imgui.SetNextWindowPos(V2(sw / 2, sh / 2), imgui.Cond.FirstUseEver, V2(0.5, 0.5))
    if type(WIN_SIZE) == 'function' then WIN_SIZE('ether', 860, 620) else imgui.SetNextWindowSize(V2(860, 620), imgui.Cond.FirstUseEver) end
    if not themeOn() then imgui.SetNextWindowBgAlpha(E.cfg.alpha) end
    pushTheme()
    if imgui.Begin('Radio24 | /nmenu', E.ui.main, imgui.WindowFlags.NoCollapse) then
        if E.ui.goLive then E.ui.page = 'live'; E.ui.goLive = false end
        if not PAGE_FN[E.ui.page] then E.ui.page = 'live' end
        if E._lastPage ~= E.ui.page then E._lastPage = E.ui.page; pcall(E.log, 'UI', 'страница ' .. tostring(E.ui.page)) end
        imgui.BeginChild('##enav', V2(190, 0), true)
        if imgui.Button('< Radio24 HELPER##back', V2(-1, 24)) then E.ui.main[0] = false; E.ui.hub[0] = true end
        imgui.Spacing()
        for _, g in ipairs(NAV) do
            imgui.TextColored(GRAY, g[1])
            for i = 2, #g do
                local p = g[i]
                if imgui.Selectable(p[2] .. '##enav' .. p[1], E.ui.page == p[1]) then E.ui.page = p[1] end
            end
            imgui.Spacing()
        end
        imgui.EndChild()
        imgui.SameLine()
        imgui.BeginChild('##epage', V2(0, 0), false)
        imgui.TextColored(ORANGE, TITLE[E.ui.page] or '')
        if HELP[E.ui.page] then E.uih.tipS(E.ui.page, HELP[E.ui.page]) end
        do
            local wcb = imgui.CalcTextSize('Подсказки').x + 40
            imgui.SameLine(math.max(160, imgui.GetWindowWidth() - wcb - 12))
            hintCb[0] = E.hintOn(E.ui.page)
            if imgui.Checkbox('Подсказки##ehintcb', hintCb) then E.hintSet(E.ui.page, hintCb[0]) end
        end
        imgui.Separator()
        safe(PAGE_FN[E.ui.page])
        imgui.EndChild()
    end
    imgui.End()
    popTheme()
end))
