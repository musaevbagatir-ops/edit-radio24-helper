-- Radio24 Ether / ui, часть 3б из 5: вкладка «Рекламные паузы» (контракты, включённые в рекламные паузы эфира).
local E = ETHER
-- локальные имена соседних частей (передаются через E._L)
if E._L.B == nil then return end
local GRAY, ORANGE, GREEN, RED = E._L.GRAY, E._L.ORANGE, E._L.GREEN, E._L.RED
local V2 = E._L.V2
local imgui = E._L.imgui
local new = E._L.new

local pzBools, selBools = {}, {}
local tmB, auB, mnI = new.bool(false), new.bool(false), new.int(10)
local function pzBool(p)   -- «включить в этот эфир»
    if not pzBools[p] then pzBools[p] = new.bool(not E.pauseOff[p]) end
    return pzBools[p]
end
local function selBool(key)   -- «контракт идёт паузой»
    if not selBools[key] then selBools[key] = new.bool(false) end
    return selBools[key]
end
local function toU8(s) local ok, r = pcall(u8, s or ''); return ok and r or tostring(s or '') end
local function esc(s) return (tostring(s):gsub('%%', '%%%%')) end

local function tabPauses()
    imgui.TextWrapped('Контракты, включённые в рекламные паузы эфира. Отметь контракты, которые проводишь паузой: они попадут в список «Паузы в этом эфире» и уйдут в /t кнопкой запуска. Список активных контрактов тот же, что во вкладке «Контракты» в /edit.')
    imgui.Spacing()

    local act = {}
    if type(ctrActive) == 'function' then
        local ok, r = pcall(ctrActive)
        if ok and type(r) == 'table' then act = r end
    end
    imgui.TextColored(ORANGE, '1. Активные контракты (' .. #act .. ')')
    E.uih.tipS('pauses', 'Отметь галочкой контракт, который идёт рекламной паузой. Цвет: меньше часа до конца - оранжевый, меньше 15 минут - красный.')
    imgui.SameLine()
    local busy = type(CTR) == 'table' and CTR.busy
    if imgui.Button((busy and 'Загружаю...' or 'Обновить контракты') .. '##pzref', V2(170, 22)) then
        if type(ctrRefresh) == 'function' then pcall(ctrRefresh) end
    end
    imgui.BeginChild('##pzctr', V2(-1, 190), true)
    if #act == 0 then imgui.TextColored(GRAY, 'Активных контрактов нет или список не загружен (кнопка «Обновить контракты»).') end
    for i, c in ipairs(act) do
        local on = E.isPauseContract(c)
        local b = selBool(E.pzKey(c))
        b[0] = on
        if imgui.Checkbox('##pzs' .. i, b) then E.setPauseContract(c, b[0]) end
        imgui.SameLine()
        local left = ''
        if type(ctrLeft) == 'function' and c.et then local okl, r = pcall(ctrLeft, c.et); if okl and r then left = ', ' .. tostring(r) end end
        local lsec = (c.et or 0) - os.time()
        imgui.PushStyleColor(imgui.Col.Text, (lsec < 900) and RED or ((lsec < 3600) and ORANGE or GREEN))   -- меньше часа - оранжевый, меньше 15 минут - красный
        imgui.TextWrapped(esc(toU8(c.title) .. '   ' .. toU8(c.signer) .. ' | ' .. toU8(c.loc) .. ' | ' .. toU8(c.cat) .. (c.et and (' | до ' .. os.date('%d.%m %H:%M', c.et)) or '') .. left))
        imgui.PopStyleColor()
    end
    imgui.EndChild()

    imgui.Spacing()
    local pz = E.pauses()
    imgui.TextColored(ORANGE, '2. Паузы в этом эфире: ' .. #pz)
    E.uih.tipS('pauses', 'Выбранные контракты. Снимай галочки у лишних и жми «Запустить рекламную паузу»: в /t уйдёт «[Рекламная пауза] текст».')
    if #pz > 0 then
        imgui.SameLine()
        if imgui.Button('Запустить рекламную паузу##rp', V2(240, 26)) then E.runPauses() end
        for i, p in ipairs(pz) do
            local bl = pzBool(p)
            imgui.Checkbox('##pz' .. i, bl)
            E.pauseOff[p] = not bl[0]
            imgui.SameLine()
            imgui.TextWrapped(esc(p))
        end
        if #pz > 3 then imgui.TextColored(ORANGE, 'По ППЭ за эфир проводят 1-2 паузы (3 при контракте на 3 паузы): сними галочки с лишних.') end
    else
        imgui.TextColored(GRAY, 'Пока нет: отметь контракты выше.')
    end
    imgui.Spacing()
    imgui.TextColored(ORANGE, '3. Пауза по таймеру')
    E.uih.tipS('pauses', 'Через N минут после входа в эфир хелпер напомнит в чате. С галочкой «Запускать паузу сама» он запустит её без напоминания.')
    tmB[0] = E.cfg.pzTimer and true or false
    if imgui.Checkbox('Через N минут после входа в эфир##pztm', tmB) then E.cfg.pzTimer = tmB[0]; E.ui.dirty = true end
    mnI[0] = E.cfg.pzMin or 10
    imgui.PushItemWidth(220)
    if imgui.SliderInt('минут##pzmin', mnI, 1, 60) then E.cfg.pzMin = mnI[0]; E.ui.dirty = true end
    imgui.PopItemWidth()
    auB[0] = E.cfg.pzAuto and true or false
    if imgui.Checkbox('Запускать паузу сама (иначе только напомнить в чате)##pzau', auB) then E.cfg.pzAuto = auB[0]; E.ui.dirty = true end
    local pr = E.pzRemain and E.pzRemain()
    if pr then imgui.TextColored(GRAY, pr > 0 and string.format('До паузы: %d:%02d', math.floor(pr / 60), pr % 60) or 'Время паузы пришло.') end
    imgui.Spacing()
    imgui.TextColored(GRAY, 'Текст паузы: рекламный текст контракта (если сайт его отдаёт), иначе название контракта. В /t уходит «[Рекламная пауза] текст».')
end

-- для следующих частей
E._L.tabPauses = tabPauses
