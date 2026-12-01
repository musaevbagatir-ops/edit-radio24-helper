-- Radio24 Ether / ui, часть 3в из 5: вкладка «Статистика» (эфиры за сегодня и за 14 дней).
local E = ETHER
-- локальные имена соседних частей (передаются через E._L)
if E._L.B == nil then return end
local GRAY, ORANGE, GREEN = E._L.GRAY, E._L.ORANGE, E._L.GREEN
local V2 = E._L.V2
local imgui = E._L.imgui

local function cols(n, id) pcall(imgui.Columns, n, id, true) end
local function row(...)
    for _, v in ipairs({ ... }) do imgui.Text(tostring(v)); imgui.NextColumn() end
end
local function hdr(...)
    for _, v in ipairs({ ... }) do imgui.TextColored(ORANGE, tostring(v)); imgui.NextColumn() end
end
local function mins(sec) return math.floor((sec or 0) / 60) .. ' мин' end

local function tabStats()
    local today = E.today()
    local s = E.st.sess
    if s then imgui.TextColored(GREEN, 'Идёт эфир: ' .. s.theme .. ', ' .. mins(os.time() - s.t0) .. ', слушателей (пик) ' .. tostring(s.peak or 0) .. ', сообщений слушателей ' .. tostring(s.tel or 0)) end
    if imgui.Button('Сохранить чат эфира в файл##stsave', V2(260, 24)) then E.exportChat() end
    imgui.SameLine()
    imgui.TextColored(GRAY, 'radio24\\config\\ether\\chats')
    imgui.Separator()

    imgui.TextColored(ORANGE, 'Сегодня, ' .. today)
    E.uih.tipS('stats', 'Сколько эфиров проведено сегодня по темам и список завершённых эфиров: время, длительность, пик слушателей, сообщения слушателей, число обращавшихся.')
    cols(3, '##stt')
    hdr('Тема', 'Проведено', 'Лимит')
    local any = false
    for _, th in ipairs(E.THEMES) do
        local used = E.used(th.name)
        if used > 0 then any = true; row(th.name, used, E.LIMITS[th.name] or '-') end
    end
    cols(1, '##stt1')
    if not any then imgui.TextColored(GRAY, 'Сегодня эфиров ещё не было.') end
    imgui.Spacing()
    cols(6, '##stg')
    hdr('Время', 'Тема', 'Длительность', 'Пик слуш.', 'Сообщ. [Тел]', 'Обращались')
    local n = 0
    for i = #E.stats, 1, -1 do
        local r = E.stats[i]
        if r.day == today then
            n = n + 1
            row(os.date('%H:%M', r.t0) .. '-' .. os.date('%H:%M', r.t1), r.theme, mins(r.t1 - r.t0), r.peak, r.tel, r.callers)
        end
    end
    cols(1, '##stg1')
    if n == 0 then imgui.TextColored(GRAY, 'Завершённых эфиров сегодня нет.') end

    imgui.Separator()
    imgui.TextColored(ORANGE, 'Последние 14 дней')
    E.uih.tipS('stats', 'Сводка по дням. Заходы короче 20 секунд не считаются.')
    cols(6, '##std')
    hdr('Дата', 'Эфиров', 'Время', 'Пик слуш.', 'Сообщ. [Тел]', 'Обращались')
    local days = E.statsDays(14)
    for _, d in ipairs(days) do row(d.day, d.n, mins(d.secs), d.peak, d.tel, d.callers) end
    cols(1, '##std1')
    if #days == 0 then imgui.TextColored(GRAY, 'Пока нет данных: статистика пишется, когда эфир закончен.') end
end

-- для следующих частей
E._L.tabStats = tabStats
