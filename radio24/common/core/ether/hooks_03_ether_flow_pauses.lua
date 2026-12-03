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
    E.bindLeft = (E.bindLeft or 0) + #(lines or {})   -- сколько строк очереди отправляются со скоростью биндов
    for _, l in ipairs(lines or {}) do E.sendLine(l) end
end

function E.startEther(noBind)
    -- noBind == true: войти без бинда начала. Иначе решает галочка «Начать эфир без бинда начала» (E.cfg.noStartBind)
    if noBind ~= true then noBind = E.cfg.noStartBind and true or false end
    local th = E.THEMES[E.st.theme or 0]
    if not th and not noBind then E.say('Сначала выбери тему эфира.'); return end
    if th and not noBind then
        local miss = E.missing(th.start)
        if miss then E.say('Укажи ' .. miss .. '.'); return end
    end
    if th and E.themeLimitHit() and not (E.st.limitAsk and os.clock() - E.st.limitAsk < 10) then
        E.st.limitAsk = os.clock()
        E.say('Лимит эфиров на тему «' .. th.name .. '» на сегодня исчерпан (ППЭ, раздел VI). Нажми «Начать эфир» ещё раз в течение 10 сек, если всё равно нужно начать.')
        return
    end
    E.st.limitAsk = nil
    if E.forum and E.forum.warnNow then   -- мягкое предупреждение: на форуме есть заявка рядом по времени
        local okw, w = pcall(E.forum.warnNow)
        if okw and w then E.say(w) end
    end
    E.log('START', 'начать эфир: тема=' .. tostring(th and th.name or '-') .. ', без бинда=' .. tostring(noBind) .. ', авто-реплики=' .. tostring(E.cfg.autoMids))
    local ok = E.job('startEther', function()
        if not E.st.onAir then
            E.panelPick(0)
            local t0 = os.clock()
            while not E.st.onAir and os.clock() - t0 < 6 do wait(100) end
            if not E.st.onAir then
                E.st.enterFail = os.time()
                E.say('Не удалось войти в эфир: вести эфир можно только в студии Radio24 на 1-м этаже или в транспорте Radio24.')
                return
            end
            -- сервер сразу после входа отвечает «Не флудите» на первое сообщение: ждём (настройка «Ожидание после входа»)
            wait(math.floor((E.cfg.enterWait or 3) * 1000))
        end
        E.st.enterFail = nil
        if th then E.count(th.name) end
        if noBind then E.say('Эфир начат без бинда начала.')
        elseif th and #th.start > 0 then E.sendLines(th.start)
        elseif th then E.say('У темы «' .. th.name .. '» пока нет бинда начала: впиши его во вкладке «Темы и бинды».') end
        if E.cfg.autoMids and th and #th.mid > 0 then
            local t1 = os.clock()
            while (#E.q > 0 or E.pumping) and os.clock() - t1 < 60 do wait(100) end   -- ждём, пока уйдёт бинд начала
            E.midsBody(th)
        end
    end)
    if not ok then E.say('Не удалось запустить эфир: очередь задач занята, попробуй через пару секунд.') end
end

function E.sendMid(i)
    local th = E.THEMES[E.st.theme or 0]
    if not th or not th.mid[i] then return end
    local now = os.clock()
    if now - (E._midClick or 0) < 0.5 then E.log('CLICK', 'реплика ' .. i .. ' пропущена: повторный клик быстрее 0,5 с'); return end
    E._midClick = now
    E.log('CLICK', 'реплика ' .. i .. ': ' .. th.mid[i])   -- запись ДО действия: при вылете она останется последней
    if not E.st.onAir then E.say('Сначала войди в эфир.'); return end
    local miss = E.missing({ th.mid[i] })
    if miss then E.say('Укажи ' .. miss .. '.'); return end
    E.sendLine(th.mid[i])
end

-- реплики по порядку: сами, одна за другой с паузой E.cfg.midGap (погода, собеседование)
function E.midsBody(th)
    if E.midRun then E.say('Реплики по порядку уже идут.'); return end
    local run = { i = 0, n = #th.mid, stop = false }
    E.midRun = run
    E.log('MIDS', 'старт: реплик ' .. run.n .. ', пауза ' .. tostring(E.cfg.midGap or 4) .. ' с')
    local okb, eb = pcall(function()
        for i, line in ipairs(th.mid) do
            if run.stop or not E.st.onAir then break end
            if i > 1 then
                local t0 = os.clock()
                while os.clock() - t0 < (E.cfg.midGap or 4) and not run.stop and E.st.onAir do wait(100) end
                if run.stop or not E.st.onAir then break end
            end
            run.i = i
            local miss = E.missing({ line })
            if miss then E.say('Реплика ' .. i .. ' пропущена: укажи ' .. miss .. '.')
            else E.log('MIDS', 'реплика ' .. i .. ': ' .. line); E.sendLine(line) end
        end
    end)
    if not okb then E.logErr('реплики по порядку', eb) end
    E.log('MIDS', run.stop and 'остановлено' or 'конец')
    E.midRun = nil
end
function E.runMids()
    local th = E.THEMES[E.st.theme or 0]
    if not th or #th.mid == 0 then E.say('У темы нет реплик по ходу эфира.'); return end
    if not E.st.onAir then E.say('Сначала войди в эфир.'); return end
    if E.midRun then E.say('Реплики по порядку уже идут (кнопка «Стоп» останавливает).'); return end
    E.job('mids', function() E.midsBody(th) end)
end
function E.stopMids()
    if E.midRun then E.midRun.stop = true; E.log('MIDS', 'стоп по кнопке') end
end

-- быстрый откат: «*Технические неполадки*» в /t сразу, очередь очищена, реплики по порядку остановлены
function E.techFault()
    E.stopMids()
    E.q = {}
    E.bindLeft = 0
    E.floodUntil = nil
    E.log('TECH', 'кнопка «Технические неполадки»')
    if not E.st.onAir then E.say('Ты не в эфире: сообщение не отправлено.'); return end
    pcall(sampSendChat, E.tr('/t ' .. E.withTag('*Технические неполадки*')))
end

-- конец эфира: бинд конца (победитель, прощание, заставка) и выход из эфира
function E.finishEther()
    if not E.st.onAir then E.say('Ты не в эфире.'); return end
    local th = E.THEMES[E.st.theme or 0]
    E.log('FINISH', 'завершить эфир: тема=' .. tostring(th and th.name or '-'))
    E.stopMids()
    if th then
        local miss = E.missing(th.fin)
        if miss then E.say('Укажи ' .. miss .. '.'); return end
        E.sendLines(th.fin)
    end
    E.job('finishEther', function()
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

-- ===== рекламные паузы (ручной список) =====
-- Паузы добавляются вручную во вкладке «Рекламные паузы» и хранятся в E.cfg.pzList (radio24_ether.txt, строки pzt:N=текст, UTF-8).
function E.pauses()
    local out = {}
    for _, t in ipairs(E.cfg.pzList or {}) do
        if type(t) == 'string' and t:match('%S') then out[#out + 1] = t end
    end
    return out
end
function E.pzAdd(text)
    text = tostring(text or ''):gsub('[\r\n]+', ' ')
    text = text:gsub('^%s+', ''):gsub('%s+$', '')
    if text == '' then return false end
    E.cfg.pzList = E.cfg.pzList or {}
    for _, t in ipairs(E.cfg.pzList) do if t == text then return false end end
    if #E.cfg.pzList >= 30 then E.say('В списке уже 30 пауз: удали лишние.'); return false end
    E.cfg.pzList[#E.cfg.pzList + 1] = text
    E.save()
    return true
end
function E.pzDel(i)
    local t = E.cfg.pzList and E.cfg.pzList[i]
    if not t then return end
    table.remove(E.cfg.pzList, i)
    E.pauseOff[t] = nil
    E.save()
end

function E.runPauses()
    if not E.st.onAir then E.say('Сначала войди в эфир.'); return end
    local all, list = E.pauses(), {}
    for _, t in ipairs(all) do if not E.pauseOff[t] then list[#list + 1] = t end end
    if #all == 0 then E.say('Список пауз пуст: добавь паузу во вкладке «Рекламные паузы».'); return end
    if #list == 0 then E.say('Ни одна пауза не выбрана - ничего не запущено.'); return end
    E.log('PAUSE', 'запуск пауз: ' .. #list)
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
