-- Radio24 Ether / ui, часть 3е: вкладка «Журнал эфиров» (что делали эфиры, ошибки, ответы сервера).
local E = ETHER
if E._L.B == nil then return end
local GRAY, ORANGE, RED, GREEN = E._L.GRAY, E._L.ORANGE, E._L.RED, E._L.GREEN
local V2 = E._L.V2
local imgui = E._L.imgui
local new = E._L.new

local onlyErr = new.bool(false)
local view, lastN = nil, 0   -- view: строки, загруженные из файла (после вылета); nil = живой журнал
local BAD = { ERR = true, FLOOD = true, RETRY = true, TECH = true, WARN = true }
local COL = { ERR = RED, TECH = RED, WARN = ORANGE, FLOOD = ORANGE, RETRY = ORANGE, CLICK = GREEN, EVENT = GREEN, START = GREEN, FINISH = GREEN }
local function esc(s) return (tostring(s):gsub('%%', '%%%%')) end

local function shown()
    local src = view or E.logRing
    local out = {}
    for _, r in ipairs(src) do
        if not onlyErr[0] or BAD[r.k] then out[#out + 1] = r end
    end
    return out
end

function E.tabLog()
    imgui.TextWrapped('Полный журнал эфиров: клики по репликам, отправка в /t, вход и выход, ответы сервера («Не флудите»), ошибки. Каждая запись сразу пишется на диск: после вылета игры открой эту вкладку и нажми «Загрузить из файла» - последние строки покажут, что было перед вылетом.')
    imgui.TextColored(GRAY, 'Файл: moonloader\\radio24\\config\\ether\\radio24_ether_log.txt (до ~400 КБ, старый - .old)')
    if imgui.Button('Загрузить из файла##lgf', V2(170, 22)) then view = E.logTail(300); lastN = -1 end
    imgui.SameLine()
    if imgui.Button('Живой журнал##lgl', V2(130, 22)) then view = nil; lastN = -1 end
    imgui.SameLine()
    if imgui.Button('Копировать 60 строк##lgc', V2(170, 22)) then
        local a, t = shown(), {}
        for i = math.max(1, #a - 59), #a do t[#t + 1] = a[i].s end
        pcall(imgui.SetClipboardText, table.concat(t, '\n'))
        E.say('Последние строки журнала скопированы в буфер обмена.')
    end
    imgui.SameLine()
    if imgui.Button('Очистить окно##lgx', V2(130, 22)) then E.logRing = {}; view = nil; lastN = -1 end
    imgui.SameLine()
    imgui.Checkbox('Только ошибки и сбои##lge', onlyErr)
    local a = shown()
    imgui.TextColored(GRAY, (view and 'Из файла' or 'Живой журнал') .. ': ' .. #a .. ' строк')
    imgui.BeginChild('##elog', V2(-1, -1), true)
    for _, r in ipairs(a) do
        local c = COL[r.k]
        if c then imgui.PushStyleColor(imgui.Col.Text, c) end
        imgui.TextWrapped(esc(r.s))
        if c then imgui.PopStyleColor() end
    end
    if #a ~= lastN then lastN = #a; pcall(imgui.SetScrollHereY, 1.0) end
    imgui.EndChild()
end
