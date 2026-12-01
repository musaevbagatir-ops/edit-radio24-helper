-- Radio24 Ether / hub, часть 2в: вкладка «Отчёт» (/adm): одним нажатием копирует сведения для разработчика (версия, доступ, настройки, ошибки).
-- Файл можно перезагрузить без перезапуска скрипта: /adreload report (меню разработчика).
local E = ETHER
local U = E.uih
if not U then return end
local imgui, V2 = U.imgui, U.V2

local function asU8(s)   -- строки ошибок бывают в CP1251: приводим к UTF-8
    s = tostring(s or '')
    if s:find('[\208\209][\128-\191]') then return s end
    local ok, r = pcall(u8, s)
    return ok and r or s
end
local function yn(v) return v and 'да' or 'нет' end

function E.buildReport()
    local L = {}
    local function add(s) L[#L + 1] = s end
    local g = (type(GUARD) == 'table') and GUARD or {}
    local a = g.access or {}
    local c = E.cfg
    add('Radio24 HELPER v' .. tostring(thisScript().version) .. ', ' .. os.date('%Y-%m-%d %H:%M:%S'))
    add('Ник: ' .. tostring(g.nick) .. '  ID: ' .. tostring(g.id) .. '  ранг по /find: ' .. tostring(g.rank))
    add('Доступ: /edit=' .. tostring(a.edit) .. '  /nmenu=' .. tostring(a.ether) .. '  заблокирован проверкой: ' .. tostring(g.locked))
    add('/edit включён: ' .. yn(type(cfg) == 'table' and cfg.enabled) .. '   /nmenu включён: ' .. yn(c.enabled ~= false))
    local keys = {}
    if type(BOOLS) == 'table' and type(cfg) == 'table' then
        for _, k in ipairs(BOOLS) do keys[#keys + 1] = k .. '=' .. (cfg[k] and 1 or 0) end
    end
    add('Настройки /edit: ' .. table.concat(keys, ' '))
    add(string.format('Настройки /nmenu: пауза /t=%s мс, слушатели авто=%s, лог строк=%s, уведомление=%s, клавиши: edit=%s nmenu=%s adm=%s, только после объявления=%s',
        tostring(c.delay), yn(c.audAuto), yn(c.spy), yn(c.adNotify), E.hkName(c.hkEdit), E.hkName(c.hkEther), E.hkName(c.hkHub), yn(c.hkAdOnly)))
    add(string.format('Пауза по таймеру=%s (%s мин, сама=%s), заявки: длина %s мин, кэш %s мин, поправка %s мин', yn(c.pzTimer), tostring(c.pzMin), yn(c.pzAuto), tostring(c.fDur), tostring(c.fCache), tostring(c.fOff)))
    add('Части эфиров: загружено ' .. tostring(E.loaded and #E.loaded or 0) .. ', ошибка загрузки: ' .. tostring(E.failed) .. ', хуки: ' .. yn(E.installed))
    if UPD then add('Автообновление: ' .. (UPD.auto and 'ставить само' or 'только уведомлять') .. ', идёт установка: ' .. yn(UPD.busy)) end
    local F = E.forum
    if F then add('Заявки на форуме: ' .. #F.apps .. ' шт., обновлено ' .. (F.at > 0 and os.date('%H:%M:%S', F.at) or 'никогда') .. ', ошибка: ' .. asU8(F.err ~= '' and F.err or 'нет')) end
    add('Новых объявлений в счётчике: ' .. tostring(E.adCount or 0) .. '   файлов настроек восстановлено при запуске: ' .. tostring(R24_RECOVERED or 0))
    local errs = R24_ERRS or E.errs or {}
    add('Последние ошибки (всего за сессию ' .. #errs .. '):')
    if #errs == 0 then add('  нет') end
    for i = math.max(1, #errs - 7), #errs do
        local e = errs[i]
        local lines = {}
        for l in asU8(e.msg):gmatch('[^\r\n]+') do lines[#lines + 1] = l; if #lines >= 2 then break end end
        add('  ' .. os.date('%H:%M:%S', e.t) .. ' [' .. tostring(e.src) .. '] ' .. table.concat(lines, ' | '):sub(1, 260))
    end
    return table.concat(L, '\n')
end

local R = { txt = '', at = 0, msg = '' }
function E.tabReport()
    if os.clock() - R.at > 2 or R.txt == '' then R.txt, R.at = E.buildReport(), os.clock() end
    imgui.TextWrapped('Если что-то не работает, нажми кнопку и отправь скопированный текст разработчику в VK. В отчёте версия, доступ по рангу, значения настроек и последние ошибки.')
    imgui.Spacing()
    if imgui.Button('Скопировать отчёт для разработчика##rpcopy', V2(320, 32)) then
        pcall(imgui.SetClipboardText, E.buildReport())
        R.msg = 'Отчёт скопирован. Вставь его в сообщение (Ctrl+V).'
    end
    if R.msg ~= '' then imgui.TextColored(U.GREEN, R.msg) end
    imgui.Spacing()
    imgui.TextColored(U.GRAY, 'Что попадёт в отчёт:')
    imgui.BeginChild('##rpprev', V2(-1, 0), true)
    for l in R.txt:gmatch('[^\n]+') do
        imgui.PushTextWrapPos(0)
        imgui.TextUnformatted(l)
        imgui.PopTextWrapPos()
    end
    imgui.EndChild()
end
