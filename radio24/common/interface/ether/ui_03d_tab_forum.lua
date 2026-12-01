-- Radio24 Ether / ui, часть 3г: вкладка «Заявки на эфир» (форум Online RP: кто и когда занял эфир, свободное время, готовый текст заявки).
-- Файл можно перезагрузить без перезапуска скрипта: /adreload forum (меню разработчика).
local E = ETHER
if E._L.B == nil then return end
local F = E.forum
if not F or not F.parsePage then return end
local GRAY, GREEN, ORANGE, RED = E._L.GRAY, E._L.GREEN, E._L.ORANGE, E._L.RED
local V2, V4 = E._L.V2, E._L.V4
local imgui, ffi, new, str, setbuf = E._L.imgui, E._L.ffi, E._L.new, E._L.str, E._L.setbuf
local tipS = E._L.tipS
local BLUE = V4(0.45, 0.75, 1, 1)

local tBuf, posBuf, syncBuf = new.char[8](), new.char[64](), new.char[8]()
local oneB, durI, cacheI = new.bool(true), new.int(30), new.int(5)
local S = { theme = nil, init = false, tFilled = false, msg = '', syncMsg = '' }

local function ctext(col, s)
    imgui.PushStyleColor(imgui.Col.Text, col)
    imgui.TextUnformatted(s)
    imgui.PopStyleColor()
end
local function cwrap(col, s)
    imgui.PushStyleColor(imgui.Col.Text, col)
    imgui.PushTextWrapPos(0)
    imgui.TextUnformatted(s)
    imgui.PopTextWrapPos()
    imgui.PopStyleColor()
end

-- полоса времени: час назад ... 7 часов вперёд, заявки блоками (оранжевые чужие, синие мои), белая линия - сейчас
local function timeline(now, dur)
    local okw, av = pcall(function() return imgui.GetContentRegionAvail().x end)
    local w = (okw and type(av) == 'number' and av > 120) and (av - 6) or 500
    local H = 30
    pcall(function()
        local cu = imgui.ColorConvertFloat4ToU32 or imgui.GetColorU32Vec4 or imgui.GetColorU32
        local dl = imgui.GetWindowDrawList()
        local p = imgui.GetCursorScreenPos()
        local t0, span = now - 3600, 8 * 3600
        local function X(t) return p.x + math.max(0, math.min(1, (t - t0) / span)) * w end
        dl:AddRectFilled(V2(p.x, p.y), V2(p.x + w, p.y + H), cu(V4(0.13, 0.13, 0.16, 1)))
        for _, a in ipairs(F.sorted()) do
            if a.at + dur > t0 and a.at < t0 + span then
                local col = F.isMine(a) and V4(0.3, 0.6, 1, 0.9) or V4(1, 0.55, 0.15, 0.85)
                dl:AddRectFilled(V2(X(a.at), p.y + 4), V2(math.max(X(a.at) + 2, X(a.at + dur)), p.y + H - 4), cu(col))
            end
        end
        local hour = math.ceil(t0 / 3600) * 3600
        while hour < t0 + span do
            local _, _, _, hh = F.fields(hour)
            dl:AddLine(V2(X(hour), p.y + H), V2(X(hour), p.y + H + 4), cu(V4(0.7, 0.7, 0.7, 1)), 1)
            dl:AddText(V2(X(hour) - 6, p.y + H + 4), cu(V4(0.7, 0.7, 0.7, 1)), string.format('%02d', hh))
            hour = hour + 3600
        end
        dl:AddLine(V2(X(now), p.y), V2(X(now), p.y + H), cu(V4(1, 1, 1, 1)), 2)
    end)
    imgui.Dummy(V2(w, H + 20))
end

local function appRow(a, now)
    local st = F.state(a, now)
    local col = (st == 'live') and ORANGE or ((st == 'done') and GRAY or GREEN)
    if F.isMine(a) then col = BLUE end
    ctext(col, F.hm(a.at))
    imgui.SameLine(58); imgui.TextUnformatted(a.nick)
    imgui.SameLine(230); imgui.TextUnformatted(a.theme)
    local tag = (st == 'live') and 'идёт сейчас' or ((st == 'wait') and 'ждёт' or 'прошла')
    imgui.SameLine(440); ctext(col, tag .. (F.isMine(a) and ' (моя)' or ''))
end

function E.tabForum()
    F.refresh(false)
    if not S.init then setbuf(posBuf, E.cfg.fPos or ''); S.init = true end
    local now = F.now()
    local dur = F.dur()
    local y, m, d, h, mi = F.fields(now)

    -- шапка: время, статус
    imgui.TextUnformatted(string.format('Сейчас (МСК): %02d:%02d    Дата: %02d.%02d.%04d', h, mi, d, m, y))
    imgui.SameLine()
    ctext(GRAY, ((E.cfg.fOff or 0) ~= 0) and ('поправка ' .. E.cfg.fOff .. ' мин к часам ПК') or 'часы компьютера')
    local cur = F.current(now)
    pcall(imgui.SetWindowFontScale, 1.2)
    if F.at == 0 then ctext(GRAY, 'Данных с форума ещё нет. Нажми «Обновить».')
    elseif cur then
        local _, left = F.state(cur, now)
        ctext(ORANGE, 'По заявке сейчас идёт: ' .. cur.nick .. ', ' .. cur.theme .. ' (ещё ' .. math.ceil(left / 60) .. ' мин)')
    else
        local nx = F.nextApp(now)
        ctext(GREEN, 'По заявкам эфир сейчас свободен' .. (nx and (', ближайшая заявка в ' .. F.hm(nx.at)) or ''))
    end
    pcall(imgui.SetWindowFontScale, 1.0)
    ctext(GRAY, 'Это подсказка по заявкам: кто реально в эфире, форум не показывает.')
    if F.at > 0 and os.time() - F.at > 1800 then ctext(ORANGE, 'Данные старше 30 минут, обнови.') end

    -- обновление
    if imgui.Button((F.busy and 'Загружаю...' or 'Обновить с форума') .. '##fref', V2(190, 26)) and not F.busy then F.refresh(true) end
    imgui.SameLine()
    if imgui.Button('Скопировать ссылку на тему##flink', V2(220, 26)) then pcall(imgui.SetClipboardText, F.URL) end
    if F.at > 0 then
        imgui.SameLine()
        ctext(GRAY, 'Обновлено ' .. os.date('%H:%M:%S', F.at) .. ', заявок: ' .. #F.apps .. ', страниц в теме: ' .. tostring(F.pages or 0))
    end
    if F.err ~= '' then cwrap(RED, F.err) end
    imgui.Spacing()
    timeline(now, dur)

    -- заявки на сегодня
    local list = F.today(now)
    imgui.TextColored(ORANGE, 'Заявки на сегодня: ' .. #list)
    tipS('forum', 'Зелёные: ещё впереди, оранжевые: идут сейчас по длине эфира, серые: прошли, синие: ваши. Длину эфира можно поменять внизу, в настройках заявок.')
    imgui.BeginChild('##fapps', V2(-1, math.max(56, math.min(190, 14 + #list * 20))), true)
    if #list == 0 then ctext(GRAY, (F.at == 0) and 'Пока нет данных.' or 'На сегодня заявок нет.') end
    for _, a in ipairs(list) do appRow(a, now) end
    imgui.EndChild()
    local later = F.later(now)
    if #later > 0 and imgui.CollapsingHeader('Заявки на завтра и позже (' .. #later .. ')##flater') then
        for i, a in ipairs(later) do
            if i > 15 then break end
            ctext(GRAY, F.dmy(a.at) .. ' ' .. F.hm(a.at))
            imgui.SameLine(130); imgui.TextUnformatted(a.nick)
            imgui.SameLine(300); imgui.TextUnformatted(a.theme)
        end
    end
    imgui.Spacing()

    -- моя заявка
    imgui.TextColored(ORANGE, 'Моя заявка')
    tipS('forum', 'Выбери тему, впиши должность и время: хелпер проверит, свободно ли оно по заявкам, и соберёт готовый текст. Скопируй его и опубликуй на форуме сам: из игры хелпер на форум не пишет.')
    if not S.theme then S.theme = E.st.theme or 1 end
    local th = E.THEMES[S.theme]
    imgui.PushItemWidth(260)
    if imgui.BeginCombo('Тема##fth', th and th.name or '-') then
        for i, t in ipairs(E.THEMES) do
            if imgui.Selectable(t.name .. '##fth' .. i, S.theme == i) then S.theme = i end
        end
        imgui.EndCombo()
    end
    if imgui.InputText('Должность##fpos', posBuf, ffi.sizeof(posBuf)) then E.cfg.fPos = str(posBuf); E.ui.dirty = true end
    imgui.PopItemWidth()
    local fs = F.freeSlots(6, now)
    if str(tBuf) == '' and not S.tFilled and fs[1] then setbuf(tBuf, F.hm(fs[1])); S.tFilled = true end
    imgui.PushItemWidth(80)
    imgui.InputText('Время (чч:мм)##ftm', tBuf, ffi.sizeof(tBuf))
    imgui.PopItemWidth()
    local at = F.planned(str(tBuf))
    if not at then ctext(GRAY, 'Введи время в формате 14:55.')
    else
        local c = F.conflict(at)
        if c then cwrap(RED, 'Занято: рядом заявка на ' .. F.hm(c.at) .. ' (' .. c.nick .. ', ' .. c.theme .. '). Между эфирами нужно не меньше ' .. (E.cfg.fDur or 30) .. ' мин.')
        else ctext(GREEN, 'По заявкам это время свободно: ' .. F.hm(at) .. ', ' .. F.dmy(at) .. '.') end
    end
    if #fs > 0 then
        ctext(GRAY, 'Ближайшее свободное время:')
        for i, t in ipairs(fs) do
            imgui.SameLine()
            if imgui.Button(F.hm(t) .. '##ffree' .. i, V2(58, 22)) then setbuf(tBuf, F.hm(t)); S.tFilled = true end
        end
    end
    if at then
        oneB[0] = E.cfg.fOneLine ~= false
        local txt = F.buildText(th and th.name or '', str(posBuf), at, oneB[0])
        imgui.BeginChild('##fprev', V2(-1, oneB[0] and 48 or 84), true)
        imgui.PushTextWrapPos(0); imgui.TextUnformatted(txt); imgui.PopTextWrapPos()
        imgui.EndChild()
        if str(posBuf) == '' then ctext(ORANGE, 'Впиши должность: она нужна в тексте заявки.') end
        if imgui.Button('Скопировать текст заявки##fcopy', V2(240, 28)) then
            pcall(imgui.SetClipboardText, txt)
            S.msg = 'Текст заявки скопирован.'
        end
        imgui.SameLine()
        if imgui.Checkbox('Одной строкой через запятую##fone', oneB) then E.cfg.fOneLine = oneB[0]; E.ui.dirty = true end
        if S.msg ~= '' then ctext(GREEN, S.msg) end
    end
    imgui.Spacing()

    -- настройки
    if imgui.CollapsingHeader('Настройки заявок##fset') then
        durI[0] = E.cfg.fDur or 30
        if imgui.SliderInt('Длина эфира, мин##fdur', durI, 10, 60) then E.cfg.fDur = durI[0]; E.ui.dirty = true end
        tipS('forum', 'По ППЭ интервал между эфирами не меньше 30 минут. Заявка занимает это время, пересечение считается конфликтом.')
        cacheI[0] = E.cfg.fCache or 5
        if imgui.SliderInt('Обновлять не чаще, мин##fcache', cacheI, 1, 30) then E.cfg.fCache = cacheI[0]; E.ui.dirty = true end
        imgui.Spacing()
        local _, _, _, ph, pm = F.fields(os.time())
        ctext(GRAY, string.format('Часы компьютера (МСК): %02d:%02d, поправка: %d мин', ph, pm, E.cfg.fOff or 0))
        imgui.PushItemWidth(80)
        imgui.InputText('Время в игре сейчас (чч:мм)##fsync', syncBuf, ffi.sizeof(syncBuf))
        imgui.PopItemWidth()
        imgui.SameLine()
        if imgui.Button('Сверить##fsyncb', V2(90, 22)) then
            local diff, err = F.syncServer(str(syncBuf))
            S.syncMsg = diff and ('Поправка к часам компьютера: ' .. diff .. ' мин.') or err
        end
        imgui.SameLine()
        if imgui.Button('Сбросить##fsyncr', V2(90, 22)) then E.cfg.fOff = 0; E.save(); S.syncMsg = 'Поправка сброшена.' end
        tipS('forum', 'Если часы компьютера врут или в игре другое время: посмотри время в игре, впиши сюда и нажми «Сверить». Все сравнения заявок пойдут с этой поправкой.')
        if S.syncMsg ~= '' then ctext(GRAY, S.syncMsg) end
    end
end
