-- Radio24 Ether / core, часть 2 из 2: дни и счётчики, ник, подстановки в бинды, очередь отправки в /t.
local E = ETHER
-- локальные имена соседних частей (передаются через E._L)
if E._L.tr == nil then return end
local tr = E._L.tr

function E.today() return os.date('%Y-%m-%d') end
function E.rollDay()
    if E.cfg.day ~= E.today() then E.cfg.day = E.today(); E.cfg.cnt = {} end
end
function E.used(name) E.rollDay(); return E.cfg.cnt[name] or 0 end
function E.count(name) E.rollDay(); E.cfg.cnt[name] = (E.cfg.cnt[name] or 0) + 1; E.save() end

function E.nick()
    local n
    if type(myNick) == 'function' then
        local ok, r = pcall(myNick)
        if ok and type(r) == 'string' and r ~= '' then n = r end
    end
    if not n then
        local ok, id = pcall(function() local _, i = sampGetPlayerIdByCharHandle(PLAYER_PED); return i end)
        if ok and id then
            local ok2, nm = pcall(sampGetPlayerNickname, id)
            if ok2 and nm then n = nm end
        end
    end
    local s = (n or 'ведущий'):gsub('_', ' ')
    return s
end

-- подстановки в бинды: {nick} {nick2} {num} {winner} {theme}
function E.fmt(s)
    local nick = E.nick()
    local th = E.THEMES and E.THEMES[E.st.theme or 0]
    local map = { nick = nick, nick2 = ((E.st.nick2 or '') ~= '' and E.st.nick2) or nick, theme = th and th.name or '',
        num = E.cfg.num or '', winner = E.st.winner or '' }
    return (s:gsub('{(%w+)}', function(k) return map[k] end))
end
-- не хватает данных для подстановки? вернёт название поля
function E.missing(lines)
    for _, l in ipairs(lines or {}) do
        if l:find('{winner}', 1, true) and (E.st.winner or '') == '' then return 'победителя (поле «Победитель»)' end
        if l:find('{num}', 1, true) and (E.cfg.num or '') == '' then return 'свой игровой номер (поле «Мой номер»)' end
    end
end

-- отправка: очередь с паузой между сообщениями
E.q = {}
function E.cmd(utf8) pcall(sampSendChat, tr(utf8)) end
function E.push(cp1251) E.q[#E.q + 1] = cp1251; E.pump() end
function E.pushU(utf8) E.push(tr(utf8)) end
function E.pushT(utf8, tag) E.pushU('/t ' .. E.withTag(utf8, tag)) end
function E.sendLine(line) E.pushT(E.fmt(line)) end
function E.pump()
    if E.pumping then return end
    E.pumping = true
    local ok = pcall(lua_thread.create, function()
        while #E.q > 0 do
            local l = table.remove(E.q, 1)
            pcall(sampSendChat, l)
            wait(E.cfg.delay or 2200)
        end
        E.pumping = false
    end)
    if not ok then E.pumping = false end
end

pcall(r24RecoverFile, E.file)
E.load()
