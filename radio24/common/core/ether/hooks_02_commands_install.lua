-- Radio24 Ether / hooks, часть 2 из 3: команды (/nmenu, /t), диалоги, установка хуков, выключатели эдита и эфиров.
local E = ETHER
-- локальные имена соседних частей (передаются через E._L)
if E._L.has == nil then return end
local has = E._L.has
local tr = E._L.tr

-- ===== команды =====
-- возврат: nil = без изменений, строка = заменить команду, false = не отправлять
function E.onSendCommand(cmd)
    local low = cmd:lower()
    if low:match('^/t%s') or low:match('^/nmenu') or low:match('^/[iu]n?cas') or low:match('^/offcas') or low:match('^/cas%s') or low:match('^/numether') or low:match('^/audience') then pcall(E.logC, 'CMD', cmd) end
    if low:match('^/nmenu%s*$') then
        if E.active() then E.wantMenu = os.clock() end
        return nil
    end
    local body = cmd:match('^/[tT]%s+(.+)$')
    if body then
        local out, res = body, nil
        if E.st.onAir and E.st.theme and not E.hasTag(body) then
            out = tr(E.tagText(E.st.tag)) .. ' ' .. body
            res = '/t ' .. out
        end
        pcall(E.noteOwn, out)   -- моё сообщение: в единый чат эфира
        if res then return res end
    end
    if low:match('^/cas%s+%d') then E.st.callsOn = true end
    if low:match('^/offcas') then E.st.callsOn = false end
    return nil
end

-- Вход и выход из эфира: серверная панель /nmenu (диалог News Panel id 66), пункт 1.
function E.panelPick(item)
    E.autoPick = { item = item or 0, t = os.clock() }
    E.log('PANEL', 'вход/выход: пункт ' .. tostring(item or 0))
    E.cmd('/nmenu')
end

-- онлайн-статистика слушателей: /audience, окно скрываем и читаем число
function E.reqAudience()
    if type(sampIsDialogActive) == 'function' and sampIsDialogActive() then return false end
    E.audPending = os.clock()
    E.cmd('/audience')
    return true
end

function E.onDialog(id, style, title, b1, b2, text)
    local ap = E.autoPick
    if ap and os.clock() - ap.t < 5 and style == 2 and type(title) == 'string' and title:find('News Panel', 1, true) then
        E.autoPick = nil
        E.wantMenu = nil
        E.log('PANEL', 'News Panel: выбран пункт ' .. tostring(ap.item))
        pcall(lua_thread.create, function() wait(250); pcall(sampSendDialogResponse, id, 1, ap.item, '') end)
        return false
    end
    if E.audPending and os.clock() - E.audPending < 6 and type(title) == 'string' and has(title, 'Слушатели') then
        E.audPending = nil
        local n = type(text) == 'string' and tonumber(text:match('|%s*(%d+)')) or nil
        E.audience = { n = n, t = os.clock() }
        if n and E.st.sess and n > (E.st.sess.peak or 0) then E.st.sess.peak = n end
        pcall(lua_thread.create, function() wait(150); pcall(sampSendDialogResponse, id, 1, -1, '') end)
        return false
    end
    if E.wantMenu and os.clock() - E.wantMenu < 5 and style == 2 and type(title) == 'string' and title:find('News Panel', 1, true) then
        E.wantMenu = nil
        pcall(lua_thread.create, function() wait(50); pcall(sampSendDialogResponse, id, 0, -1, '') end)
        E.openMain()
        return false
    end
end

function E.install()
    if E.installed then return true end
    -- ВАЖНО: та же таблица событий, что у хелпера (core.lua: sampev = require 'lib.samp.events')
    local sev = sampev
    if type(sev) ~= 'table' then
        local ok, r = pcall(require, 'lib.samp.events')
        sev = ok and r or nil
    end
    if type(sev) ~= 'table' then return false end
    E.installed = true
    local pc, ps, pd = sev.onSendCommand, sev.onServerMessage, sev.onShowDialog
    sev.onSendCommand = function(cmd, ...)
        local lw = cmd:lower()
        if (lw == '/edit' or lw:find('^/edit%s')) and type(editOffNotice) == 'function'
            and ((type(cfg) == 'table' and not cfg.enabled) or E.editBlocked()) then pcall(editOffNotice) end
        local ok2, r = false, nil
        if E.active() then ok2, r = pcall(E.onSendCommand, cmd); if not ok2 then E.logErr('onSendCommand', r) end end   -- заблокированному рангу эфирные хуки не работают
        local newcmd = cmd
        if ok2 then
            if r == false then return false end
            if type(r) == 'string' then newcmd = r end
        end
        local res
        if pc then res = pc(newcmd, ...) end
        if res == nil and newcmd ~= cmd then return { newcmd } end
        return res
    end
    sev.onServerMessage = function(color, text)
        local okn, hid = pcall(E.onAdNotice, text)   -- уведомление о новом объявлении работает и без эфиров
        if okn and hid == true then
            -- вместо синей строки сервера уже выведена строка R24EDIT: серверную скрываем (остальным обработчикам хелпера строку отдаём)
            if ps then pcall(ps, color, text) end
            return false
        end
        if E.active() then local okc, ec = pcall(E.onChat, text); if not okc then E.logErr('onChat', ec) end end
        if E.active() and E.quizOnChat then pcall(E.quizOnChat, text) end   -- v7.33: SMS-викторина
        if ps then return ps(color, text) end
    end
    sev.onShowDialog = function(id, style, title, b1, b2, text)
        local ok2, r = false, nil
        if E.active() then ok2, r = pcall(E.onDialog, id, style, title, b1, b2, text) end
        if ok2 and r == false then return false end
        if pd then return pd(id, style, title, b1, b2, text) end
    end
    pcall(sampRegisterChatCommand, 'adether', function() E.openMain() end)
    return true
end

-- ===== общий выключатель (/adh) и раздельные: /edit и /nmenu =====
-- заблокированный рангом модуль включить нельзя: пишем "Нет доступа, ранг заблокирован"
function E.setEdit(on, quiet)
    on = on and true or false
    if on and E.editBlocked() then E.noAccess('E'); return false end
    E.cfg.editOn = on
    if type(cfg) == 'table' then cfg.enabled = on end
    E.save()
    if not quiet and type(sayE) == 'function' then
        pcall(sayE, T(on and 'Хелпер /edit включён.' or 'Хелпер /edit выключен. Серверная команда работает как обычно.'), on and 0xFF66FF66 or 0xFFFFAA33)
    end
    return true
end
function E.setEther(on, quiet)
    on = on and true or false
    if on and E.rankBlocked() then E.noAccess('R'); return false end
    E.cfg.enabled = on
    E.save()
    if not quiet and type(sayR) == 'function' then
        pcall(sayR, T(on and 'Эфиры включены.' or 'Эфиры выключены. Серверная команда /nmenu работает как обычно.'), on and 0xFF66FF66 or 0xFFFFAA33)
    end
    return true
end
function E.toggleAll()
    local eb, tb = E.editBlocked(), E.rankBlocked()
    if eb and tb then E.noAccess('H'); return end
    local anyOn = ((not eb) and type(cfg) == 'table' and cfg.enabled) or ((not tb) and E.cfg.enabled ~= false)
    if not eb then E.setEdit(not anyOn, true) end
    if not tb then E.setEther(not anyOn, true) end
    local what = (eb and '/nmenu') or (tb and '/edit') or '/edit и /nmenu'
    pcall(sayH, T(anyOn and ('Хелпер выключен (' .. what .. ').') or ('Хелпер включён (' .. what .. ').')), anyOn and 0xFFFFAA33 or 0xFF66FF66)
end

function E.diag()
    local g = (type(GUARD) == 'table') and GUARD or {}
    E.say(string.format('модуль: %s, окна: %s, хуки: %s, доступ: %s, включён: %s (dev=%s, locked=%s)',
        E.failed and ('ОШИБКА в ' .. tostring(E.failed)) or 'загружен', E.ui and 'есть' or 'НЕТ', E.installed and 'да' or 'НЕТ',
        E.allowed() and 'да' or 'НЕТ', E.cfg.enabled ~= false and 'да' or 'НЕТ', tostring(g.dev), tostring(g.locked)))
    if g.access then E.say('доступ по рангу: эдит=' .. tostring(g.access.edit) .. ', эфиры=' .. tostring(g.access.ether)) end
end

-- хуки ставим чуть позже старта, чтобы обернуть уже готовые обработчики хелпера
pcall(lua_thread.create, function()
    local t0 = os.clock()
    while type(isSampAvailable) == 'function' and not isSampAvailable() and os.clock() - t0 < 60 do wait(200) end
    wait(2500)
    pcall(E.install)
    if E.cfg.editOn == false and type(cfg) == 'table' then cfg.enabled = false end
    pcall(sampRegisterChatCommand, 'adethdiag', function() E.diag() end)
end)
-- онлайн-обновление числа слушателей, пока открыто меню эфиров и мы в эфире
pcall(lua_thread.create, function()
    while true do
        wait(1000)
        if E.cfg.audAuto ~= false and E.ui and E.ui.main[0] and E.st.onAir and os.clock() - (E.audience.t or 0) > 20
            and not (E.audPending and os.clock() - E.audPending < 6) then
            E.reqAudience()
        end
    end
end)
