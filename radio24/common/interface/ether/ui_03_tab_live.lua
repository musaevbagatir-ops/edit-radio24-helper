-- Radio24 Ether / ui, часть 3 из 5: вкладка «В эфире» (управление, панель подключения в ряд, единый чат, обращающиеся).
local E = ETHER
-- локальные имена соседних частей (передаются через E._L)
if E._L.B == nil then return end
local B = E._L.B
local GRAY = E._L.GRAY
local GREEN = E._L.GREEN
local OPEN = E._L.OPEN
local ORANGE = E._L.ORANGE
local RED = E._L.RED
local V2 = E._L.V2
local V4 = E._L.V4
local clear = E._L.clear
local cut = E._L.cut
local ffi = E._L.ffi
local imgui = E._L.imgui
local num = E._L.num
local radio = E._L.radio
local str = E._L.str
local tipS = E._L.tipS
local new = E._L.new

local ENTER = (imgui.InputTextFlags and imgui.InputTextFlags.EnterReturnsTrue) or 0
-- цвета чата: слушатель / ведущий / я
local KCOL = { tel = V4(1, 0.7, 0.2, 1), host = V4(0.45, 0.75, 1, 1), me = V4(0.3, 0.9, 0.4, 1) }
local show = { tel = new.bool(true), host = new.bool(true), me = new.bool(true) }
local function esc(s) return (tostring(s):gsub('%%', '%%%%')) end
local function tt(text)   -- всплывающая подпись у поля
    if imgui.IsItemHovered() then imgui.BeginTooltip(); imgui.TextUnformatted(text); imgui.EndTooltip() end
end

local cbNoBind, cbAuto, sGap, sEnt, sBind = new.bool(false), new.bool(false), new.int(4), new.int(3), new.float(2.5)

-- ===== панель подключения (как /nmenu), одним рядом по порядку =====
local function panelRow()
    local st = E.st
    imgui.Text('Панель подключения:')
    tipS('live', 'Ряд по порядку: ID игрока -> «Подключить» (/incas) и «Убрать» (/uncas); цена -> «Звонки вкл» (/cas) и «Звонки выкл» (/offcas); номер -> «№ эфира» (/numether). Наведи курсор на поле, чтобы увидеть, что это.')
    imgui.SameLine()
    imgui.TextColored(st.callsOn and GREEN or GRAY, st.callsOn and 'приём звонков включён' or 'приём звонков выключен')
    imgui.PushItemWidth(50)
    imgui.InputText('##pid', B.id, ffi.sizeof(B.id))
    imgui.PopItemWidth()
    tt('ID игрока')
    imgui.SameLine()
    if imgui.Button('Подключить##inc', V2(90, 22)) then
        local n = num(B.id); if n then E.cmd('/incas ' .. n) else E.say('Введи ID цифрами.') end
    end
    imgui.SameLine()
    if imgui.Button('Убрать##unc', V2(60, 22)) then
        local n = num(B.id); if n then E.cmd('/uncas ' .. n) else E.say('Введи ID цифрами.') end
    end
    imgui.SameLine()
    imgui.PushItemWidth(55)
    imgui.InputText('##ppr', B.price, ffi.sizeof(B.price))
    imgui.PopItemWidth()
    tt('Цена звонка')
    imgui.SameLine()
    if imgui.Button('Звонки вкл##cas', V2(80, 22)) then
        local n = num(B.price); if n then E.cmd('/cas ' .. n) else E.say('Введи цену звонка цифрами.') end
    end
    imgui.SameLine()
    if imgui.Button('Звонки выкл##off', V2(85, 22)) then E.cmd('/offcas') end
    imgui.SameLine()
    imgui.PushItemWidth(45)
    imgui.InputText('##pnm', B.num, ffi.sizeof(B.num))
    imgui.PopItemWidth()
    tt('Номер эфира')
    imgui.SameLine()
    if imgui.Button('№ эфира##nmb', V2(70, 22)) then
        local n = num(B.num); if n then E.cmd('/numether ' .. n) else E.say('Введи номер цифрами.') end
    end
end

-- ===== единый чат эфира =====
local function drawChat()
    local st = E.st
    imgui.Text('Чат эфира:')
    tipS('live', 'Один общий чат: оранжевые - слушатели ([Тел]), синие - ведущие ([NEWS], [Ведущий]), зелёные - ваши сообщения. Внизу строка ввода: Enter или кнопка отправляют в /t с тэгом.')
    imgui.SameLine()
    imgui.Checkbox('Слушатели##fl1', show.tel)
    imgui.SameLine()
    imgui.Checkbox('Ведущие##fl2', show.host)
    imgui.SameLine()
    imgui.Checkbox('Мои##fl3', show.me)
    imgui.SameLine()
    if imgui.Button('Очистить##fclr', V2(80, 20)) then st.feed = {}; st.feedSeq = (st.feedSeq or 0) + 1 end
    imgui.SameLine()
    if imgui.Button('Сохранить##fsave', V2(85, 20)) then E.exportChat() end

    local h = 200
    local okA, av = pcall(function() return imgui.GetContentRegionAvail().y end)
    if okA and type(av) == 'number' then h = math.max(110, av - 215) end   -- внизу оставляем место под ввод и список обращающихся
    imgui.BeginChild('##feed', V2(-1, h), true)
    for _, m in ipairs(st.feed) do
        local k = m.kind or 'tel'
        if show[k] == nil or show[k][0] then
            local okc, s = pcall(u8, m.text)
            imgui.PushStyleColor(imgui.Col.Text, KCOL[k] or GRAY)
            imgui.TextWrapped(esc(os.date('%H:%M:%S', m.t) .. ' ' .. (okc and s or m.text)))
            imgui.PopStyleColor()
        end
    end
    if (st.feedSeq or 0) ~= B.feedSeq then
        B.feedSeq = st.feedSeq or 0
        pcall(imgui.SetScrollHereY, 1.0)
    end
    imgui.EndChild()

    imgui.PushItemWidth(-190)
    local enter = imgui.InputText('##say', B.say, ffi.sizeof(B.say), ENTER)
    imgui.PopItemWidth()
    imgui.SameLine()
    local click = imgui.Button('Отправить в /t##send', V2(180, 22))
    if enter or click then
        local s = str(B.say)
        if s:match('%S') then E.pushT(s); clear(B.say) end
        if enter then pcall(imgui.SetKeyboardFocusHere, -1) end
    end
end

-- ===== обращающиеся за подключением =====
local function drawCallers()
    local st = E.st
    imgui.BeginChild('##callers', V2(-1, 0), true)
    imgui.Text('Обращаются за подключением (' .. #st.callers .. ')')
    tipS('live', 'Кто звонит в эфир. «Подключить» принимает звонок (/incas), «Убрать» отключает (/uncas). Можно добавить игрока вручную по ID.')
    local doConn, doDel
    for i, c in ipairs(st.callers) do
        imgui.Text(c.name .. ' [' .. c.id .. ']')
        if c.text and c.text ~= '' then imgui.SameLine(); imgui.TextColored(GRAY, c.text) end
        imgui.SameLine()
        if c.connected then imgui.TextColored(GREEN, 'в эфире') else
            if imgui.Button('Подключить##ci' .. i, V2(110, 22)) then doConn = c.id end
        end
        imgui.SameLine()
        if imgui.Button('Убрать##cd' .. i, V2(80, 22)) then doDel = c.id end
    end
    if #st.callers == 0 then imgui.TextColored(GRAY, 'Пока никто не обращался.') end
    if doConn then E.cmd('/incas ' .. doConn); E.addCaller(doConn, nil, nil, true) end
    if doDel then E.cmd('/uncas ' .. doDel); E.delCaller(doDel) end
    imgui.PushItemWidth(80)
    imgui.InputText('Добавить вручную (ID)##cadd', B.caller, ffi.sizeof(B.caller))
    imgui.PopItemWidth()
    imgui.SameLine()
    if imgui.Button('Добавить##cadb', V2(90, 22)) then
        local n = num(B.caller); if n then E.addCaller(n); clear(B.caller) end
    end
    imgui.EndChild()
end

local function tabLiveBody()
    local st = E.st
    local th = E.THEMES[st.theme or 0]
    imgui.Text('Статус:')
    imgui.SameLine()
    imgui.TextColored(st.onAir and GREEN or RED, st.onAir and 'в эфире' or 'не в эфире')
    imgui.SameLine()
    local a = E.audience
    imgui.Text('   Слушателей:')
    imgui.SameLine()
    imgui.TextColored(a.n and GREEN or GRAY, a.n and tostring(a.n) or '-')
    if a.n then
        imgui.SameLine()
        imgui.TextColored(GRAY, '(' .. math.floor(os.clock() - a.t) .. ' с назад)')
    end
    imgui.SameLine()
    if imgui.Button('Обновить##aud', V2(90, 22)) then E.reqAudience() end
    imgui.Separator()

    imgui.PushItemWidth(260)
    if imgui.BeginCombo('Тема эфира##cmb', th and th.name or 'выбери тему') then
        for i, t in ipairs(E.THEMES) do
            if imgui.Selectable(t.name .. '##c' .. i, st.theme == i) then E.pickTheme(i) end
        end
        imgui.EndCombo()
    end
    imgui.PopItemWidth()
    imgui.SameLine()
    imgui.Text('Тэг:')
    imgui.SameLine()
    if radio('[NEWS]##ltg1', st.tag == 'NEWS') then st.tag = 'NEWS' end
    imgui.SameLine()
    if radio('[Ведущий]##ltg2', st.tag == 'HOST') then st.tag = 'HOST' end
    if E.themeLimitHit() then imgui.TextColored(RED, 'Лимит эфиров на эту тему сегодня исчерпан (ППЭ, раздел VI).') end
    if E.drawPreflight then E.drawPreflight() end

    imgui.PushItemWidth(150)
    if imgui.InputText('Мой номер##mn', B.mynum, ffi.sizeof(B.mynum)) then E.cfg.num = str(B.mynum); E.ui.dirty = true end
    imgui.SameLine()
    if imgui.InputText('Победитель##win', B.winner, ffi.sizeof(B.winner)) then st.winner = str(B.winner) end
    imgui.SameLine()
    if imgui.InputText('2-й ведущий##n2', B.nick2, ffi.sizeof(B.nick2)) then st.nick2 = str(B.nick2) end
    imgui.PopItemWidth()

    if imgui.Button((st.onAir and 'Начать (бинд начала)' or 'Начать эфир') .. '##go', V2(190, 28)) then E.startEther() end
    imgui.SameLine()
    if imgui.Button('Завершить эфир (прощание)##fin', V2(210, 28)) then E.finishEther() end
    imgui.SameLine()
    if imgui.Button('Выйти без прощания##leave', V2(180, 28)) then E.leaveEther() end
    imgui.Spacing()
    if imgui.Button('Войти без бинда##gonb', V2(190, 26)) then E.startEther(true) end
    tt('Входит в эфир и ничего не пишет в /t: бинд начала не отправляется.')
    imgui.SameLine()
    cbNoBind[0] = E.cfg.noStartBind and true or false
    if imgui.Checkbox('«Начать эфир» без бинда начала##nb', cbNoBind) then E.cfg.noStartBind = cbNoBind[0]; E.ui.dirty = true end
    imgui.SameLine()
    if imgui.Button('Реплики по порядку##runmids', V2(170, 26)) then E.runMids() end
    tt('Отправляет реплики темы одну за другой с паузой (настройка ниже).')
    imgui.SameLine()
    if imgui.Button('Стоп##stopmids', V2(60, 26)) then E.stopMids() end
    imgui.SameLine()
    imgui.PushStyleColor(imgui.Col.Button, V4(0.70, 0.15, 0.15, 1))
    if imgui.Button('Тех. неполадки##tech', V2(150, 26)) then E.techFault() end
    imgui.PopStyleColor()
    tt('Сразу пишет в /t «*Технические неполадки*», очищает очередь отправки и останавливает реплики по порядку.')
    cbAuto[0] = E.cfg.autoMids and true or false
    if imgui.Checkbox('Реплики сами по порядку после начала эфира (погода, собеседование)##am', cbAuto) then E.cfg.autoMids = cbAuto[0]; E.ui.dirty = true end
    imgui.PushItemWidth(150)
    sGap[0] = E.cfg.midGap or 4
    if imgui.SliderInt('Пауза между репликами, с##mg', sGap, 2, 30) then E.cfg.midGap = sGap[0]; E.ui.dirty = true end
    imgui.SameLine()
    sEnt[0] = E.cfg.enterWait or 3
    if imgui.SliderInt('Ожидание после входа, с##ew', sEnt, 1, 10) then E.cfg.enterWait = sEnt[0]; E.ui.dirty = true end
    sBind[0] = E.cfg.bindDelay or 2.5
    if imgui.SliderFloat('Скорость биндов начала и конца: пауза между строками, с##bd', sBind, 1.0, 6.0, '%.1f') then E.cfg.bindDelay = sBind[0]; E.ui.dirty = true end
    imgui.PopItemWidth()
    imgui.TextColored(ORANGE, 'Внимание: слишком малые паузы (меньше 3 с) могут привести к «Не флудите», потерянным строкам и сбоям эфира.')
    if E.midRun then imgui.TextColored(ORANGE, string.format('Реплики идут: %d из %d', E.midRun.i or 0, E.midRun.n or 0)) end
    imgui.Spacing()

    panelRow()
    imgui.Spacing()

    local pz = E.pauses()
    imgui.Text('Рекламные паузы: ' .. #pz)
    imgui.SameLine()
    if #pz > 0 and imgui.Button('Запустить паузу##rp', V2(150, 22)) then E.runPauses() end
    if #pz > 0 then imgui.SameLine() end
    if imgui.Button('Настроить паузы##rpset', V2(150, 22)) then E.ui.page = 'pauses' end
    local pr = E.pzRemain and E.pzRemain()
    if pr then
        imgui.SameLine()
        imgui.TextColored(pr > 0 and GRAY or ORANGE, pr > 0 and string.format('пауза по таймеру через %d:%02d', math.floor(pr / 60), pr % 60) or 'пора проводить паузу')
    end
    imgui.Separator()

    if th and #th.mid > 0 then
        if imgui.CollapsingHeader('Реплики по ходу эфира##mids', OPEN) then
            for i, line in ipairs(th.mid) do
                if imgui.Button(cut(i .. '. ' .. line, 95) .. '##mid' .. i, V2(-1, 22)) then E.sendMid(i) end
            end
        end
    end

    drawChat()
    drawCallers()
end

-- викторина SMS встроена справа от вкладки (на узком окне - кнопкой, как отдельное окно)
local QW = 400
local lastChamp
local function tabLive()
    local ch = E.quiz and E.quiz.champ
    if ch ~= lastChamp then   -- победитель викторины сам встаёт в поле «Победитель» (ник без «_»)
        lastChamp = ch
        if ch then
            local n = ch:gsub('_', ' ')
            E.st.winner = n
            ffi.fill(B.winner, ffi.sizeof(B.winner)); ffi.copy(B.winner, n)
        end
    end
    local w = imgui.GetContentRegionAvail().x
    if E.quizDraw and w > 1000 then
        imgui.BeginChild('##lvleft', V2(w - QW - 8, 0), false)
        tabLiveBody()
        imgui.EndChild()
        imgui.SameLine()
        imgui.BeginChild('##lvquiz', V2(0, 0), true)
        imgui.TextColored(ORANGE, 'Викторина SMS')
        imgui.SameLine(); imgui.TextColored(GRAY, (E.quiz and E.quiz.armed) and 'ждём ответ...' or 'победитель по SMS')
        imgui.Separator()
        E.quizDraw()
        imgui.EndChild()
    else
        if imgui.Button('Викторина SMS (окно)##quizopen', V2(220, 24)) then if E.quizToggle then E.quizToggle() end end
        tabLiveBody()
    end
end

-- для следующих частей
E._L.tabLive = tabLive
