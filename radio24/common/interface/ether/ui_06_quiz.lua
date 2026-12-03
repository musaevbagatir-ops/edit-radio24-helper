-- Radio24 Ether / ui, часть 6: мини-окно «Викторина SMS» (v7.33).
-- Ответ на вопрос эфира слушатели пишут в SMS ведущему. Окно сверяет первое СМС с верным ответом, показывает, кто ответил первым,
-- копирует ник кликом, ведёт таблицу баллов (балл за ответ и баллы для победы задаются в окне). После верного ответа ответ сбрасывается:
-- нужно ввести новый. Открыть: кнопка «Викторина SMS» во вкладке «В эфире» или команда /nquiz. Данные: config/ether/radio24_ether_quiz.txt.
local E = ETHER
if not okUi or type(imgui) ~= 'table' or type(imgui.OnFrame) ~= 'function' then return end
local okF, ffi = pcall(require, 'ffi')
if not okF then return end
local V2, V4 = imgui.ImVec2, imgui.ImVec4
local new = imgui.new
local tr = E.tr or function(s) return s end
local GREEN, RED, GRAY, ORANGE, GOLD = V4(0.3, 0.9, 0.4, 1), V4(1, 0.35, 0.35, 1), V4(0.65, 0.65, 0.65, 1), V4(1, 0.7, 0.2, 1), V4(1, 0.85, 0.25, 1)

local Q = E.quiz or {}
E.quiz = Q
Q.answer = Q.answer or ''          -- активный ответ (CP1251); несколько вариантов через ;
Q.armed = Q.armed or false         -- ждём SMS с ответом
Q.pts, Q.goal = Q.pts or 1, Q.goal or 3
Q.contains = Q.contains or false   -- ответ может быть частью сообщения
Q.rows = Q.rows or {}              -- журнал верных ответов по порядку
Q.board = Q.board or {}            -- ник -> баллы
Q.sms = Q.sms or {}                -- последние входящие SMS (для контроля)
Q.open = Q.open or new.bool(false)
local bAns = new.char[256]()
local iPts, iGoal = new.int(Q.pts), new.int(Q.goal)
local bCont = new.bool(Q.contains)

local FILE = (E.dir or '') .. 'radio24_ether_quiz.txt'
local function qsave()
    pcall(function()
        local f = io.open(FILE, 'wb')
        if not f and E.mkdir then E.mkdir(); f = io.open(FILE, 'wb') end
        if not f then return end
        f:write('goal=', Q.goal, '\npts=', Q.pts, '\ncontains=', Q.contains and 1 or 0, '\n')
        for nick, p in pairs(Q.board) do f:write('b\t', nick, '\t', p, '\n') end
        for _, r in ipairs(Q.rows) do
            f:write('r\t', r.t, '\t', r.nick, '\t', r.id or '', '\t', r.phone or '', '\t', r.pts, '\t', r.total, '\t', ((r.ans or ''):gsub('[\t\r\n]', ' ')), '\n')
        end
        f:close()
    end)
end
local function qload()
    pcall(function()
        local f = io.open(FILE, 'rb')
        if not f then return end
        for line in f:lines() do
            line = line:gsub('\r$', '')
            local k, v = line:match('^(%a+)=(%d+)$')
            if k == 'goal' then Q.goal = tonumber(v) elseif k == 'pts' then Q.pts = tonumber(v) elseif k == 'contains' then Q.contains = (v == '1')
            else
                local p = {}
                for x in (line .. '\t'):gmatch('(.-)\t') do p[#p + 1] = x end
                if p[1] == 'b' and p[2] and tonumber(p[3]) then Q.board[p[2]] = tonumber(p[3])
                elseif p[1] == 'r' and p[3] then
                    Q.rows[#Q.rows + 1] = { t = tonumber(p[2]) or 0, nick = p[3], id = tonumber(p[4]), phone = (p[5] ~= '' and p[5] or nil),
                        pts = tonumber(p[6]) or 1, total = tonumber(p[7]) or 0, ans = p[8] or '' }
                end
            end
        end
        f:close()
    end)
    iPts[0], iGoal[0], bCont[0] = Q.pts, Q.goal, Q.contains
end
qload()

-- нормализация: регистр, ё=е, без пробелов и знаков
local function qn(s)
    s = lo(stripColors(tostring(s or '')))
    s = s:gsub('\184', '\229'):gsub('[%p%s]+', '')
    return s
end
local function isRight(text)
    local n = qn(text)
    for part in (Q.answer .. ';'):gmatch('(.-);') do
        local a = qn(part)
        if a ~= '' and (n == a or (Q.contains and n:find(a, 1, true))) then return true end
    end
    return false
end

-- строка: "SMS: текст | Отправитель: Nick(34)[т. 777733]" (CP1251, цвета убираем); чистая функция
function E.quizParseSms(text)
    local clean = tostring(text or ''):gsub('{%x%x%x%x%x%x}', '')
    local body, rest = clean:match('^%s*SMS:%s*(.-)%s*|%s*' .. tr('Отправитель:') .. '%s*(.+)$')
    if not body then return nil end
    local nick, id = rest:match('([%w_%.]+)%((%d+)%)')
    if not nick then nick = rest:match('([%w_%.]+)') end
    if not nick then return nil end
    return { text = body, nick = nick, id = tonumber(id), phone = rest:match(tr('т%.') .. '%s*(%d+)') }
end

local function award(sm)
    local total = (Q.board[sm.nick] or 0) + Q.pts
    Q.board[sm.nick] = total
    local row = { t = os.time(), nick = sm.nick, id = sm.id, phone = sm.phone, ans = Q.answer, pts = Q.pts, total = total }
    Q.rows[#Q.rows + 1] = row
    while #Q.rows > 200 do table.remove(Q.rows, 1) end
    local champ = total >= Q.goal
    if champ then
        Q.champ = sm.nick
        if E.st then E.st.winner = (sm.nick:gsub('_', ' ')) end
        pcall(function()
            local B = E._L and E._L.B
            if B and B.winner then ffi.fill(B.winner, ffi.sizeof(B.winner)); ffi.copy(B.winner, (sm.nick:gsub('_', ' '))) end
        end)
    end
    Q.armed, Q.answer = false, ''           -- ответ сброшен: нужен новый
    ffi.fill(bAns, ffi.sizeof(bAns))
    qsave()
    E.say((champ and 'Победитель по баллам: ' or 'Верный ответ: ') .. sm.nick .. ' +' .. Q.pts .. ' (всего ' .. total .. ')')
end

function E.quizOnChat(text)
    local sm = E.quizParseSms(text)
    if not sm then return end
    local ok = Q.armed and Q.answer ~= '' and isRight(sm.text)
    table.insert(Q.sms, 1, { t = os.time(), nick = sm.nick, text = sm.text, ok = ok and true or false, live = Q.armed })
    while #Q.sms > 8 do table.remove(Q.sms) end
    if ok then award(sm) end
end

local function copy(s) pcall(imgui.SetClipboardText, (tostring(s):gsub('_', ' '))) end   -- ник без «_» (так говорят в эфире)
local IB = {}
local function sortedBoard()
    local t = {}
    for nick, p in pairs(Q.board) do t[#t + 1] = { nick = nick, p = p } end
    table.sort(t, function(a, b) if a.p ~= b.p then return a.p > b.p end return a.nick < b.nick end)
    return t
end

local function draw()
    local armed = Q.armed and Q.answer ~= ''
    if armed then
        imgui.TextColored(GREEN, 'Ждём ответ в SMS.')
        imgui.SameLine(); imgui.TextColored(ORANGE, 'Ответ: ' .. u8(Q.answer))
    else
        imgui.TextColored(GRAY, 'Введи верный ответ и нажми «Старт»')
    end
    imgui.PushItemWidth(Q.emb and 205 or 215)
    imgui.InputText('##qans', bAns, ffi.sizeof(bAns))
    imgui.PopItemWidth()
    imgui.SameLine()
    if imgui.Button((armed and 'Заменить' or 'Старт') .. '##qgo', V2(78, 22)) then
        local a = trim(u8:decode(ffi.string(bAns)))
        if a ~= '' then Q.answer, Q.armed = a, true end
    end
    imgui.SameLine()
    if imgui.Button('Сброс##qrs', V2(56, 22)) then Q.armed, Q.answer = false, ''; ffi.fill(bAns, ffi.sizeof(bAns)) end
    if imgui.IsItemHovered() then imgui.SetTooltip('Снять ответ и очистить поле') end
    imgui.TextColored(GRAY, 'Несколько вариантов ответа - через ;')

    imgui.PushItemWidth(90)
    if imgui.InputInt('Балл за ответ##qpts', iPts) then Q.pts = math.max(1, math.min(100, iPts[0])); iPts[0] = Q.pts; qsave() end
    if imgui.InputInt('Баллов для победы##qgoal', iGoal) then Q.goal = math.max(1, math.min(500, iGoal[0])); iGoal[0] = Q.goal; qsave() end
    imgui.PopItemWidth()
    if imgui.Checkbox('Ответ может быть частью SMS##qcont', bCont) then Q.contains = bCont[0]; qsave() end

    imgui.Separator()
    local L = Q.rows[#Q.rows]
    if Q.champ then
        imgui.TextColored(GOLD, 'ПОБЕДИТЕЛЬ: ' .. Q.champ)
        imgui.SameLine()
        if imgui.Button('Копировать ник##qcc', V2(110, 20)) then copy(Q.champ) end
    elseif L then
        imgui.TextColored(GREEN, 'Ответил первым: ' .. L.nick)
        imgui.SameLine()
        if imgui.Button('Копировать ник##qcl', V2(110, 20)) then copy(L.nick) end
        imgui.TextColored(GRAY, '+' .. L.pts .. ', всего ' .. L.total .. (L.phone and ('   т. ' .. L.phone) or '') .. (L.id and ('   ID ' .. L.id) or ''))
    else
        imgui.TextColored(GRAY, 'Пока никто не ответил верно')
    end

    local board = sortedBoard()
    imgui.Text('Баллы (клик по нику копирует, баллы можно править):')
    imgui.BeginChild('##qboard', V2(Q.emb and -1 or 360, math.min(150, 10 + 22 * math.max(1, #board))), true)
    if #board == 0 then imgui.TextColored(GRAY, 'Таблица пуста') end
    for i, e in ipairs(board) do
        local win = e.p >= Q.goal
        imgui.TextColored(GRAY, i .. '.')
        imgui.SameLine()
        imgui.PushStyleColor(imgui.Col.Text, win and GOLD or V4(1, 1, 1, 1))
        if imgui.Selectable(e.nick .. '##qn' .. i, false, 0, V2(Q.emb and 125 or 170, 0)) then copy(e.nick) end
        imgui.PopStyleColor()
        imgui.SameLine()
        local ib = IB[e.nick]
        if not ib then ib = { v = imgui.new.int(e.p), last = e.p }; IB[e.nick] = ib end
        if ib.last ~= e.p then ib.v[0] = e.p; ib.last = e.p end
        imgui.PushItemWidth(85)
        if imgui.InputInt('##qp' .. i, ib.v) then   -- баллы правятся вручную
            local n = math.max(0, math.min(999, ib.v[0]))
            ib.v[0], ib.last = n, n
            Q.board[e.nick] = n
            if n >= Q.goal then Q.champ = e.nick elseif Q.champ == e.nick then Q.champ = nil end
            if Q.champ == e.nick and E.st then E.st.winner = (e.nick:gsub('_', ' ')) end
            qsave()
        end
        imgui.PopItemWidth()
        imgui.SameLine()
        if win then imgui.TextColored(GOLD, '★') ; imgui.SameLine() end
        if imgui.SmallButton('X##qx' .. i) then Q.board[e.nick] = nil; if Q.champ == e.nick then Q.champ = nil end; qsave(); break end
    end
    imgui.EndChild()

    if imgui.CollapsingHeader('Журнал ответов (' .. #Q.rows .. ')##qlog') then
        for i = #Q.rows, math.max(1, #Q.rows - 19), -1 do
            local r = Q.rows[i]
            imgui.TextWrapped(os.date('%H:%M:%S', r.t) .. '  ' .. r.nick .. '  +' .. r.pts .. ' (' .. r.total .. ')  ' .. u8(r.ans or ''))
        end
    end
    if imgui.CollapsingHeader('Входящие SMS (' .. #Q.sms .. ')##qsms') then
        for _, s in ipairs(Q.sms) do
            imgui.TextColored(s.ok and GREEN or GRAY, (s.ok and '[верно] ' or (s.live and '[нет] ' or '')) .. os.date('%H:%M:%S', s.t) .. ' ' .. s.nick .. ': ' .. u8(s.text))
        end
        if #Q.sms == 0 then imgui.TextColored(GRAY, 'SMS ещё не приходили') end
    end

    if imgui.Button('Сбросить таблицу##qclr', V2(130, 22)) then Q.board, Q.rows, Q.champ, Q.sms = {}, {}, nil, {}; qsave() end
    imgui.SameLine()
    if imgui.Button('Копировать таблицу##qcpy', V2(140, 22)) then
        local t = {}
        for i, e in ipairs(board) do t[#t + 1] = i .. '. ' .. e.nick .. ' - ' .. e.p end
        copy(table.concat(t, '\n'))
    end
end

function E.quizDraw() Q.emb = true; local ok, err = pcall(draw); Q.emb = false; if not ok and E.logErr then E.logErr('quiz', err) end end

imgui.OnFrame(function() return Q.open[0] and E.allowed() end, function(self)
    local sw, sh = getScreenResolution()
    imgui.SetNextWindowPos(V2(sw * 0.02, sh * 0.30), imgui.Cond.FirstUseEver)
    if imgui.Begin('Radio24 | Викторина SMS##r24quiz', Q.open, imgui.WindowFlags.AlwaysAutoResize) then
        local ok, err = pcall(draw)
        if not ok and E.logErr then E.logErr('quiz', err) end
    end
    imgui.End()
end)

function E.quizToggle() Q.open[0] = not Q.open[0] end
pcall(lua_thread.create, function()
    while type(isSampAvailable) == 'function' and not isSampAvailable() do wait(300) end
    pcall(sampRegisterChatCommand, 'nquiz', function() if E.allowed() then E.quizToggle() end end)
end)
