-- Radio24 Ether / ui, часть 3д: «Проверка перед эфиром» на вкладке «В эфире» (тема, лимит, интервал, поля, место, заявки, редакция, паузы).
-- Файл можно перезагрузить без перезапуска скрипта: /adreload preflight (меню разработчика).
local E = ETHER
if E._L.B == nil then return end
local imgui = E._L.imgui
local GRAY, GREEN, ORANGE, RED, OPEN = E._L.GRAY, E._L.GREEN, E._L.ORANGE, E._L.RED, E._L.OPEN

-- список пунктов: s = true (в порядке), false (мешает), nil (просто сведение)
function E.preflight()
    local out = {}
    local function add(s, t) out[#out + 1] = { s = s, t = t } end
    local st = E.st
    local th = E.THEMES[st.theme or 0]
    if st.onAir then add(nil, 'Сейчас вы в эфире.') end
    if th then add(true, 'Тема: ' .. th.name .. ', тэг ' .. E.tagText(st.tag) .. '.') else add(false, 'Тема не выбрана.') end
    if th then
        local lim = E.LIMITS[th.name]
        if lim then
            local used = E.used(th.name)
            add(used < lim, 'Лимит на сегодня: проведено ' .. used .. ' из ' .. lim .. ' (ППЭ, раздел VI).')
        else add(true, 'Лимита на эту тему нет.') end
        if th.name == 'Собеседование' then add(true, 'Интервал между эфирами не нужен (ППЭ 1.6).')
        elseif st.onAir then add(nil, 'Интервал проверяется до входа в эфир.')
        else
            local last = E.cfg.lastEnd or 0
            local gap = (last > 0) and (os.time() - last) or nil
            if not gap or gap >= 1800 then add(true, 'Интервал между эфирами (30 минут) выдержан.')
            else add(false, 'С прошлого эфира прошло мало времени: подожди ещё ' .. math.ceil((1800 - gap) / 60) .. ' мин (ППЭ 1.5).') end
        end
        local miss = E.missing(th.start) or E.missing(th.fin)
        if miss then add(false, 'Не заполнено: ' .. miss .. '.') else add(true, 'Поля для биндов заполнены.') end
        if #th.start == 0 then add(false, 'У темы нет бинда начала (вкладка «Темы и бинды»).') end
    end
    if st.enterFail and os.time() - st.enterFail < 600 then
        add(false, 'Последний вход в эфир не удался: нужна студия Radio24 на 1-м этаже или транспорт Radio24.')
    elseif not st.onAir then add(nil, 'Место (студия на 1-м этаже или транспорт Radio24) проверится при входе в эфир.') end
    local F = E.forum
    if F and F.at and F.at > 0 and os.time() - F.at < 3600 then
        local c = F.conflict(F.now(), true)
        if c then add(false, 'На форуме есть заявка на ' .. F.hm(c.at) .. ' (' .. c.nick .. ', ' .. c.theme .. '): эфир может пересечься.')
        else add(true, 'По заявкам на форуме рядом никого нет.') end
    elseif F then add(nil, 'Заявки на форуме не загружены (вкладка «Заявки на эфир»).') end
    local ads = E.adCount or 0
    if ads >= 15 then add(false, 'Новых объявлений: ' .. ads .. '. Эфир при заполненной редакции (15 и больше) запрещён (ППЭ 2.5).')
    elseif ads > 0 then add(nil, 'Новых объявлений с последнего /edit: ' .. ads .. ' (при 15 и больше эфир запрещён, ППЭ 2.5).') end
    local pz = E.pauses and #E.pauses() or 0
    if pz > 0 then add(true, 'Рекламных пауз выбрано: ' .. pz .. '.')
    else add(nil, 'Рекламных пауз нет: для отчётности эфир нужен с паузой (ППЭ 1.9).') end
    return out
end

function E.drawPreflight()
    local items = E.preflight()
    local bad = 0
    for _, it in ipairs(items) do if it.s == false then bad = bad + 1 end end
    local title = (bad == 0) and 'Проверка перед эфиром: всё в порядке' or ('Проверка перед эфиром: замечаний ' .. bad)
    if imgui.CollapsingHeader(title .. '###preflight', E.st.onAir and 0 or OPEN) then
        for _, it in ipairs(items) do
            local col = (it.s == true) and GREEN or ((it.s == false) and RED or GRAY)
            imgui.PushStyleColor(imgui.Col.Text, col)
            imgui.PushTextWrapPos(0)
            imgui.TextUnformatted(((it.s == true) and '[ok] ' or ((it.s == false) and '[!] ' or '[i] ')) .. it.t)
            imgui.PopTextWrapPos()
            imgui.PopStyleColor()
        end
    end
end
