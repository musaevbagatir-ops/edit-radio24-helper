-- Radio24 Ether / hooks, часть 3 из 3: запуск и конец эфира, бинды, рекламные паузы.
local E = ETHER

-- ===== эфир =====
function E.pickTheme(i)
    local th = E.THEMES[i]
    if not th then return end
    E.st.theme = i
    E.st.tag = th.tag
    E.st.limitAsk = nil
end

function E.themeLimitHit()
    local th = E.THEMES[E.st.theme or 0]
    if not th then return false end
    local lim = E.LIMITS[th.name]
    return lim ~= nil and E.used(th.name) >= lim
end

function E.sendLines(lines)
    for _, l in ipairs(lines or {}) do E.sendLine(l) end
end

function E.startEther()
    local th = E.THEMES[E.st.theme or 0]
    if not th then E.say('Сначала выбери тему эфира.'); return end
    local miss = E.missing(th.start)
    if miss then E.say('Укажи ' .. miss .. '.'); return end
    if E.themeLimitHit() and not (E.st.limitAsk and os.clock() - E.st.limitAsk < 10) then
        E.st.limitAsk = os.clock()
        E.say('Лимит эфиров на тему «' .. th.name .. '» на сегодня исчерпан (ППЭ, раздел VI). Нажми «Начать эфир» ещё раз в течение 10 сек, если всё равно нужно.')
        return
    end
    E.st.limitAsk = nil
    if E.forum and E.forum.warnNow then   -- мягкое предупреждение: на форуме есть заявка рядом по времени
        local okw, w = pcall(E.forum.warnNow)
        if okw and w then E.say(w) end
    end
    local ok = pcall(lua_thread.create, function()
        if not E.st.onAir then
            E.panelPick(0)
            local t0 = os.clock()
            while not E.st.onAir and os.clock() - t0 < 6 do wait(100) end
            if not E.st.onAir then
                E.st.enterFail = os.time()
                E.say('Не удалось войти в эфир: вести эфир можно только в студии Radio24 на 1-м этаже или в транспорте Radio24.')
                return
            end
            wait(1000)
        end
        E.st.enterFail = nil
        E.count(th.name)
        if #th.start > 0 then E.sendLines(th.start)
        else E.say('У темы «' .. th.name .. '» пока нет бинда начала: впиши его во вкладке «Темы и бинды».') end
    end)
    if not ok then E.say('Не удалось запустить эфир (поток).') end
end

function E.sendMid(i)
    local th = E.THEMES[E.st.theme or 0]
    if not th or not th.mid[i] then return end
    if not E.st.onAir then E.say('Сначала войди в эфир.'); return end
    local miss = E.missing({ th.mid[i] })
    if miss then E.say('Укажи ' .. miss .. '.'); return end
    E.sendLine(th.mid[i])
end

-- конец эфира: бинд конца (победитель, прощание, заставка) и выход из эфира
function E.finishEther()
    if not E.st.onAir then E.say('Ты не в эфире.'); return end
    local th = E.THEMES[E.st.theme or 0]
    if th then
        local miss = E.missing(th.fin)
        if miss then E.say('Укажи ' .. miss .. '.'); return end
        E.sendLines(th.fin)
    end
    pcall(lua_thread.create, function()
        wait(300)
        local t0 = os.clock()
        while (#E.q > 0 or E.pumping) and os.clock() - t0 < 40 do wait(100) end
        E.panelPick(0)
    end)
end

-- просто выйти из эфира, без прощания
function E.leaveEther()
    if not E.st.onAir then E.say('Ты не в эфире.'); return end
    E.panelPick(0)
end

-- ===== рекламные паузы (контракты) =====
-- Паузой становится активный контракт (ctrActive), который отмечен галочкой во вкладке «Рекламные паузы».
-- Отметки хранятся в E.cfg.pzOn (ключ - hex названия контракта) и сохраняются в radio24_ether.txt.
function E.pzKey(c)
    local t = (type(c) == 'table' and c.title) or ''
    return (tostring(t):gsub('.', function(ch) return string.format('%02x', ch:byte()) end))
end
function E.isPauseContract(c) return E.cfg.pzOn ~= nil and E.cfg.pzOn[E.pzKey(c)] == true end
function E.setPauseContract(c, on)
    E.cfg.pzOn = E.cfg.pzOn or {}
    E.cfg.pzOn[E.pzKey(c)] = on and true or nil
    E._pzT = 0
    E.save()
end
function E.pauses()
    local now = os.clock()
    if E._pz and now - (E._pzT or 0) < 2 then return E._pz end
    local out = {}
    if type(ctrActive) == 'function' then
        local ok, list = pcall(ctrActive)
        if ok and type(list) == 'table' then
            for _, c in ipairs(list) do
                if type(c) == 'table' and E.isPauseContract(c) then
                    local txt = (type(c.ad) == 'string' and c.ad:match('%S')) and c.ad or c.title
                    if type(txt) == 'string' and txt:match('%S') then
                        local okc, conv = pcall(u8, txt)          -- CP1251 -> UTF-8
                        out[#out + 1] = okc and conv or txt
                    end
                end
            end
        end
    end
    E._pz, E._pzT = out, now
    return out
end

function E.runPauses()
    if not E.st.onAir then E.say('Сначала войди в эфир.'); return end
    E._pzT = 0
    local all, list = E.pauses(), {}
    for _, t in ipairs(all) do if not E.pauseOff[t] then list[#list + 1] = t end end
    if #all == 0 then E.say('Активных рекламных пауз нет - ничего не запущено.'); return end
    if #list == 0 then E.say('Ни одна пауза не выбрана - ничего не запущено.'); return end
    E.pushT('А сейчас переключимся на рекламную паузу...', 'HOST')
    for _, txt in ipairs(list) do E.pushU('/t [Рекламная пауза] ' .. txt) end
    E.pushT('Продолжим.', 'HOST')
end

-- ===== пауза по таймеру: через N минут после входа в эфир напомнить или запустить =====
function E.pzRemain()   -- секунд до паузы (может быть <= 0) или nil, если таймер не работает
    local s = E.st.sess
    if not (E.cfg.pzTimer and E.st.onAir and s and not s.pzDone) then return nil end
    return s.t0 + (E.cfg.pzMin or 10) * 60 - os.time()
end
pcall(lua_thread.create, function()
    while true do
        wait(1000)
        pcall(function()
            local r = E.pzRemain()
            if r and r <= 0 then
                E.st.sess.pzDone = true
                if #E.pauses() == 0 then E.say('Время рекламной паузы, но паузы не выбраны (вкладка «Рекламные паузы»).')
                elseif E.cfg.pzAuto then E.say('Автозапуск рекламной паузы по таймеру.'); E.runPauses()
                else E.say('Пора провести рекламную паузу: кнопка «Запустить паузу» на вкладке «В эфире».') end
            end
        end)
    end
end)
