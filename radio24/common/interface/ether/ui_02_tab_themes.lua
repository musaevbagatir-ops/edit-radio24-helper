-- Radio24 Ether / ui, часть 2 из 4: вкладка «Темы и бинды».
local E = ETHER
-- локальные имена соседних частей (передаются через E._L)
if E._L.B == nil then return end
local B = E._L.B
local ORANGE = E._L.ORANGE
local GRAY, RED = E._L.GRAY, E._L.RED
local V2 = E._L.V2
local V4 = E._L.V4
local clear = E._L.clear
local ffi = E._L.ffi
local imgui = E._L.imgui
local lines = E._L.lines
local radio = E._L.radio
local setbuf = E._L.setbuf
local str = E._L.str

-- ===== вкладка «Темы и бинды» =====
local edIdx
local function loadEditor(i)
    local t = E.THEMES[i]
    if not t then return end
    edIdx = i
    setbuf(B.start, table.concat(t.start, '\n'))
    setbuf(B.mid, table.concat(t.mid, '\n'))
    setbuf(B.fin, table.concat(t.fin, '\n'))
end

local function tabThemes()
    imgui.BeginChild('##th', V2(260, 0), true)
    for i, th in ipairs(E.THEMES) do
        local lim = E.LIMITS[th.name]
        local label = th.name .. (th.tag == 'NEWS' and '  [N]' or '')
        if lim then label = label .. '  ' .. E.used(th.name) .. '/' .. lim end
        if imgui.Selectable(label .. '##t' .. i, E.st.theme == i) then E.pickTheme(i); loadEditor(i) end
    end
    imgui.Separator()
    imgui.Text('Своя тема:')
    imgui.PushItemWidth(-1)
    imgui.InputText('##newn', B.newName, ffi.sizeof(B.newName))
    imgui.PopItemWidth()
    if imgui.Button('Добавить тему##addth', V2(-1, 24)) then
        local idx, err = E.themeAdd(str(B.newName))
        if idx then clear(B.newName); E.pickTheme(idx); loadEditor(idx) else E.say(err) end
    end
    imgui.EndChild()
    imgui.SameLine()
    imgui.BeginChild('##thd', V2(0, 0), true)
    local th = E.THEMES[E.st.theme or 0]
    if th then
        if edIdx ~= E.st.theme then loadEditor(E.st.theme) end
        imgui.TextColored(V4(E.cfg.accent[1], E.cfg.accent[2], E.cfg.accent[3], 1), th.name)
        if th.desc and th.desc ~= '' then imgui.TextWrapped(th.desc) end
        imgui.Text('Тэг темы:')
        imgui.SameLine()
        if radio('[NEWS]##tg1', th.tag == 'NEWS') then th.tag = 'NEWS'; E.st.tag = 'NEWS'; E.themesSave() end
        imgui.SameLine()
        if radio('[Ведущий]##tg2', th.tag == 'HOST') then th.tag = 'HOST'; E.st.tag = 'HOST'; E.themesSave() end
        imgui.Separator()
        imgui.Text('Начало эфира (одна строка = одно сообщение в /t):')
        E.uih.tipS('themes', 'Подстановки: {nick} - твой ник, {nick2} - второй ведущий, {num} - твой номер, {winner} - победитель, {theme} - тема. Строка с точки или с «[» уходит без тэга.')
        imgui.InputTextMultiline('##edstart', B.start, ffi.sizeof(B.start), V2(-1, 110))
        imgui.Text('Реплики по ходу эфира (кнопки в окне «В эфире»):')
        imgui.InputTextMultiline('##edmid', B.mid, ffi.sizeof(B.mid), V2(-1, 70))
        imgui.Text('Конец эфира (победитель, прощание, заставка):')
        imgui.InputTextMultiline('##edfin', B.fin, ffi.sizeof(B.fin), V2(-1, 90))
        if imgui.Button('Сохранить бинды##savebinds', V2(180, 26)) then
            th.start, th.mid, th.fin = lines(B.start), lines(B.mid), lines(B.fin)
            E.themesSave()
            E.say('Бинды темы «' .. th.name .. '» сохранены.')
        end
        imgui.SameLine()
        if th.custom then
            local armed = E.st.delAsk and os.clock() - E.st.delAsk < 5
            if imgui.Button((armed and 'Точно удалить?' or 'Удалить тему') .. '##delth', V2(160, 26)) then
                if armed then
                    E.st.delAsk = nil
                    if E.themeDel(E.st.theme) then edIdx = nil end
                else
                    E.st.delAsk = os.clock()
                end
            end
        else
            if imgui.Button('Вернуть стандарт##rstth', V2(180, 26)) then
                if E.themeReset(E.st.theme) then loadEditor(E.st.theme); E.say('Стандартные бинды возвращены.') end
            end
        end
        imgui.Spacing()
        imgui.TextWrapped('Подстановки: {nick} - твой ник, {nick2} - второй ведущий, {num} - твой номер, {winner} - победитель, {theme} - тема. Тэг ставится сам; строка, начинающаяся с точки (заставка) или с «[», уходит как написана.')
        if imgui.CollapsingHeader('Предпросмотр: как уйдёт в /t (с подстановками)##prev') then
            local function pv(title, arr)
                imgui.TextColored(ORANGE, title)
                if #arr == 0 then imgui.TextColored(GRAY, '  (пусто)') end
                for _, l in ipairs(arr) do
                    local miss = E.missing({ l })
                    local out = '/t ' .. E.withTag(E.fmt(l), th.tag)
                    imgui.PushStyleColor(imgui.Col.Text, miss and RED or V4(1, 1, 1, 1))
                    imgui.TextWrapped((out:gsub('%%', '%%%%')))
                    imgui.PopStyleColor()
                    if miss then imgui.TextColored(RED, '    не заполнено: ' .. miss) end
                end
            end
            pv('Начало', th.start); pv('По ходу эфира', th.mid); pv('Конец', th.fin)
        end
        local lastEnd = E.cfg.lastEnd or 0
        if lastEnd > 0 then
            local mins = math.floor((os.time() - lastEnd) / 60)
            if mins < 30 then imgui.TextColored(ORANGE, 'С прошлого эфира прошло ' .. mins .. ' мин, нужно не менее 30 (п. 1.5).') end
        end
    else
        imgui.TextWrapped('Выбери тему слева: здесь же меняются её бинды и тэг. Своя тема добавляется кнопкой под списком.')
    end
    imgui.EndChild()
end

-- для следующих частей
E._L.tabThemes = tabThemes
