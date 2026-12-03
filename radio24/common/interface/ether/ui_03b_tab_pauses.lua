-- Radio24 Ether / ui, часть 3б из 5: вкладка «Рекламные паузы» (ручной список пауз: добавил, отметил, запустил).
local E = ETHER
-- локальные имена соседних частей (передаются через E._L)
if E._L.B == nil then return end
local GRAY, ORANGE, GREEN, RED = E._L.GRAY, E._L.ORANGE, E._L.GREEN, E._L.RED
local V2 = E._L.V2
local imgui = E._L.imgui
local new = E._L.new
local ffi = require('ffi')

local pzBools = {}
local tmB, auB, mnI = new.bool(false), new.bool(false), new.int(10)
local pzBuf = new.char[256]()
local function pzBool(p)   -- «включить в этот эфир»
    if not pzBools[p] then pzBools[p] = new.bool(not E.pauseOff[p]) end
    return pzBools[p]
end
local function esc(s) return (tostring(s):gsub('%%', '%%%%')) end
local function addFromBuf()
    if E.pzAdd(ffi.string(pzBuf)) then ffi.fill(pzBuf, ffi.sizeof(pzBuf), 0)
    else E.say('Пауза не добавлена: пустой текст или такая уже есть.') end
end

local function tabPauses()
    imgui.TextWrapped('Рекламные паузы эфира. Впиши текст паузы вручную и нажми «Добавить»: список сохраняется между запусками. Отмеченные галочкой паузы уйдут в /t кнопкой запуска.')
    imgui.Spacing()

    imgui.TextColored(ORANGE, '1. Добавить паузу вручную')
    E.uih.tipS('pauses', 'Впиши рекламный текст паузы (до 255 символов) и нажми «Добавить» или Enter. Кнопка «Из буфера» вставляет скопированный текст в поле.')
    imgui.PushItemWidth(-250)
    local enter = imgui.InputText('##pznew', pzBuf, ffi.sizeof(pzBuf), imgui.InputTextFlags.EnterReturnsTrue)
    imgui.PopItemWidth()
    imgui.SameLine()
    local clicked = imgui.Button('Добавить##pzadd', V2(110, 22))
    imgui.SameLine()
    if imgui.Button('Из буфера##pzclip', V2(110, 22)) then
        local ok, c = pcall(imgui.GetClipboardText)
        if ok and c ~= nil then
            local s = ffi.string(c):gsub('[\r\n]+', ' ')
            ffi.fill(pzBuf, ffi.sizeof(pzBuf), 0)
            ffi.copy(pzBuf, s, math.min(#s, ffi.sizeof(pzBuf) - 1))
        end
    end
    if enter or clicked then addFromBuf() end

    imgui.Spacing()
    local pz = E.pauses()
    imgui.TextColored(ORANGE, '2. Паузы в этом эфире: ' .. #pz)
    E.uih.tipS('pauses', 'Твои паузы. Снимай галочки у лишних и жми «Запустить рекламную паузу»: в /t уйдёт «[Рекламная пауза] текст». Крестик удаляет паузу из списка.')
    if #pz > 0 then
        imgui.SameLine()
        if imgui.Button('Запустить рекламную паузу##rp', V2(240, 26)) then E.runPauses() end
        for i, p in ipairs(pz) do
            local bl = pzBool(p)
            imgui.Checkbox('##pz' .. i, bl)
            E.pauseOff[p] = not bl[0]
            imgui.SameLine()
            if imgui.Button('X##pzd' .. i, V2(22, 20)) then E.pzDel(i); break end
            imgui.SameLine()
            imgui.TextWrapped(esc(p))
        end
        if #pz > 3 then imgui.TextColored(ORANGE, 'По ППЭ за эфир проводят 1-2 паузы (3 при контракте на 3 паузы): сними галочки с лишних.') end
    else
        imgui.TextColored(GRAY, 'Пока нет: впиши текст паузы выше и нажми «Добавить».')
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
    imgui.TextColored(GRAY, 'Текст паузы - то, что ты впишешь выше. В /t уходит «[Рекламная пауза] текст».')
end

-- для следующих частей
E._L.tabPauses = tabPauses
