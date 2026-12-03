-- Radio24 Ether / ui, часть 5: мини-панель справа на экране (v7.22).
-- Показывает: сколько объявлений в редакции (E.adCount), количество отправленных объявлений, скорость работы (в час, секунд на объявление), время разбора и заработок: за ПД (ED.pdN/pdV, обнуляется через 20 с после банковского чека) и за день (по серверному едитстату). E.PAY за обычное, E.PAYVIP за VIP.
-- Окно без заголовка, не двигается и не ловит мышь; положение: /adm -> Оформление -> "Мини-панель на экране" (E.cfg.hudOn, hudX, hudY).
-- Признак VIP стоит у записи правки (ED.list[i].vip, ставится при выборе объявления из списка по метке [VIP]). Часть создаёт окно, поэтому в /adreload ether её нет.
local E = ETHER
if not okUi or type(imgui) ~= 'table' or type(imgui.OnFrame) ~= 'function' then return end
local V2, V4 = imgui.ImVec2, imgui.ImVec4

-- заработок за одно отправленное объявление: обычное / VIP (долларов)
E.PAY, E.PAYVIP = 250, 500

-- темп по правкам текущих суток (ED.list: ts, ok); чистая функция от ED
function E.tempo(now)
    now = now or os.time()
    local ts = {}
    if type(ED) == 'table' then
        for _, e in ipairs(ED.list or {}) do
            if e.ok ~= false and e.ts then ts[#ts + 1] = e.ts end
        end
    end
    local hour = 0
    for _, t in ipairs(ts) do if now - t <= 3600 then hour = hour + 1 end end
    -- средний интервал по последним 10 правкам; паузы дольше 3 минут (отходил) не считаем
    local sum, n = 0, 0
    for i = #ts, 2, -1 do
        local d = ts[i] - ts[i - 1]
        if d > 0 and d <= 180 then sum = sum + d; n = n + 1 end
        if n >= 10 then break end
    end
    local srv = type(ED) == 'table' and ED.srv or nil
    local last = type(ED) == 'table' and (ED.last or 0) or 0
    local stat = math.max(last, #ts)
    if srv and type(ED) == 'table' then
        local nl = #(ED.list or {})
        stat = srv + math.max(0, nl - (ED.srvN or nl))   -- серверное число + правки, сделанные после сверки
    end
    local vip = 0
    if type(ED) == 'table' then
        for _, e in ipairs(ED.list or {}) do
            if e.vip and e.ok ~= false then vip = vip + 1 end
        end
    end
    if vip > stat then vip = stat end
    local normal = stat - vip   -- правки без признака VIP (в том числе сделанные вне хелпера, но учтённые сервером) считаем обычными
    return { today = #ts, stat = stat, srv = srv, hour = hour, avg = n > 0 and (sum / n) or nil,
        vip = vip, normal = normal, money = normal * E.PAY + vip * E.PAYVIP,
        pd = (type(ED) == 'table') and ((ED.pdN or 0) * E.PAY + (ED.pdV or 0) * E.PAYVIP) or 0 }   -- pd: заработок за ПД, money: за день
end

local function wf(name)
    local ok, v = pcall(function() return imgui.WindowFlags[name] end)
    return (ok and tonumber(v)) or 0
end
local FLAGS = wf('NoTitleBar') + wf('NoResize') + wf('NoMove') + wf('NoScrollbar') + wf('AlwaysAutoResize')
    + wf('NoSavedSettings') + wf('NoFocusOnAppearing') + wf('NoNav') + wf('NoInputs')

local function hudVisible()
    if E.cfg.hudOn == false then return false end
    if type(cfg) == 'table' and not cfg.enabled then return false end
    if E.editBlocked() then return false end
    if type(GUARD) == 'table' and GUARD.locked and not GUARD.dev then return false end
    if type(isSampAvailable) == 'function' then
        local ok, r = pcall(isSampAvailable)
        if ok and not r then return false end
    end
    return true
end

-- 12345 -> "12 345": деньги и числа с пробелами между тысячами
local function spaced(n)
    local r = tostring(math.floor(n or 0)):reverse():gsub('(%d%d%d)', '%1 '):reverse()
    return (r:gsub('^ ', ''))
end

-- 1 объявление, 2 объявления, 5 объявлений
local function adsWord(n)
    local m10, m100 = n % 10, n % 100
    if m10 == 1 and m100 ~= 11 then return n .. ' объявление' end
    if m10 >= 2 and m10 <= 4 and (m100 < 12 or m100 > 14) then return n .. ' объявления' end
    return n .. ' объявлений'
end

local function drawHud()
    local n = E.adCount or 0
    local t = E.tempo()
    local cq
    if n >= 15 then cq = V4(1, 0.35, 0.35, 1) elseif n >= 12 then cq = V4(1, 0.7, 0.2, 1) else cq = V4(0.5, 0.9, 0.55, 1) end
    local gray = V4(0.7, 0.7, 0.7, 1)
    imgui.TextColored(V4(0.62, 0.78, 1, 1), 'Radio24 | редакция')
    imgui.TextColored(cq, 'В редакции ' .. adsWord(n) .. (n >= 15 and '  (эфир нельзя)' or ''))
    imgui.Text('Количество отправленных объявлений: ' .. t.stat .. (t.srv and ('  (сервер ' .. t.srv .. ')') or ''))
    if t.avg then imgui.Text(string.format('Скорость работы: %d/ч, ~%d с на объявление', t.hour, math.floor(t.avg + 0.5)))
    else imgui.Text(string.format('Скорость работы: %d/ч', t.hour)) end
    if n > 0 and t.avg then
        imgui.TextColored(gray, string.format('Разберётся за ~%d мин', math.max(1, math.floor(n * t.avg / 60 + 0.5))))
    end
    imgui.TextColored(V4(0.55, 0.95, 0.6, 1), 'Заработано за PayDay: $' .. spaced(t.pd))
    imgui.TextColored(V4(0.55, 0.95, 0.6, 1), 'Заработано за день: $' .. spaced(t.money))
end

imgui.OnFrame(hudVisible, function(self)
    self.HideCursor = true
    local sw, sh = getScreenResolution()
    imgui.SetNextWindowPos(V2(sw * (E.cfg.hudX or 99) / 100, sh * (E.cfg.hudY or 56) / 100), imgui.Cond.Always, V2(1, 0))
    pcall(imgui.SetNextWindowBgAlpha, 0.6)
    if imgui.Begin('##r24hud', nil, FLAGS) then
        local ok, err = pcall(drawHud)
        if not ok and E.logErr then E.logErr('minihud', err) end
    end
    imgui.End()
end)

-- положение панели сохраняем не на каждый кадр ползунка, а через 1.5 с после последнего движения
pcall(lua_thread.create, function()
    while true do
        wait(700)
        pcall(function()
            if E.hudDirtyAt and os.clock() - E.hudDirtyAt > 1.5 then E.hudDirtyAt = nil; E.save() end
        end)
    end
end)
