-- radio24/common/core/app.lua: main: команды чата. Строки оригинала 3802-3891. Общее окружение модулей, см. radio24_helper.lua
---------------------------------------------------------------------
-- main: только команды чата, горячих клавиш нет
---------------------------------------------------------------------
-- при входе на сервер (ещё до спавна) предупреждаем: первые секунды хелпер сам открывает служебные диалоги (/find, /editstats, /stats)
pcall(lua_thread.create, function()
    local t0 = os.clock()
    while not isSampAvailable() do wait(100) end
    while os.clock() - t0 < 120 do
        local ok, gs = pcall(sampGetGamestate)
        if not ok or gs == 3 then break end   -- 3 = подключён к серверу
        wait(200)
    end
    pcall(sayH, T('Скрипт запускается, не открывайте диалоги пока не придет уведомление об успешном запуске'), 0xFFFFAA33)
end)

function main()
    while not isSampAvailable() do wait(100) end
    ensureDir()
    cfgLoad()
    if okUi then for _, k in ipairs(BOOLS) do ui[k][0] = cfg[k] end end
    memLoad()
    learnLoad()
    namesLoad()
    catsLoad()
    peopleLoad()
    catPrefLoad()
    ctrLoadCfg()
    ctrLoadCache()
    TX.load()
    statLoad()
    strayLoad()
    if okUi then themeLoad() end
    refBuild()
    refSeedNames()
    pcall(namesPurgeBad)
    edLoad()
    pcall(edStale)
    autoLoad()
    testsLoad()
    tagsLoad()

    local function guardHard()   -- хелпер ещё не проверен: недоступно всё
        if GUARD and GUARD.locked and not GUARD.dev then
            sayH(GUARD.checked and T('Хелпер недоступен для вашего ранга.') or T('Хелпер заблокирован: ожидается автоматическая проверка ранга через /find.'), 0xFFFF6666)
            return true
        end
        return false
    end
    local function editRankBlocked() return (GUARD and GUARD.access and GUARD.access.edit == false) or (r24SrvLimited ~= nil and r24SrvLimited('edit') == true) end
    local function guardCmdBlocked()   -- команды эдита: ещё и по рангу (/adm, /adh, /adfaq, /adupd работают у всех)
        if guardHard() then return true end
        if editRankBlocked() then
            local byRank = GUARD and GUARD.access and GUARD.access.edit == false
            sayE(T(byRank and 'Нет доступа, ранг заблокирован.' or 'Хелпер /edit пока недоступен на этом сервере.'), 0xFFFF6666)
            return true
        end
        return false
    end

    sampRegisterChatCommand('adfix', function(arg)
        if guardCmdBlocked() then return end
        if arg == '' then say(T('Использование: /adfix [текст объявления]')); return end
        loadAd(arg, '')
        if okUi then
            S.menu = nil
            setScreen('edit')
            win[0] = true
            S.wantTab = 'ads'
        end
    end)

    sampRegisterChatCommand('adnames', function(arg)
        if guardCmdBlocked() then return end
        arg = trim(arg or '')
        local d = arg:match('^del%s+(.+)$')
        if d then
            say(namesDel(d) and T('Название удалено.') or T('Такого названия нет.'))
            return
        end
        local by, order = namesSummary()
        if #order == 0 then say(T('Названий в памяти пока нет.')); return end
        for _, c in ipairs(order) do
            table.sort(by[c])
            say(c .. ' (' .. #by[c] .. '): ' .. table.concat(by[c], ', '))
        end
        say(T('Удалить: /adnames del название'))
    end)

    sampRegisterChatCommand('adm', function()
        if guardHard() then return end
        if not okUi then sayH(T('mimgui не найден.'), 0xFFFF6666); return end
        -- /adm - общее меню Radio24 HELPER: оттуда открываются /edit и /nmenu; если открыто окно /edit, /adm его закрывает
        if win[0] then win[0] = false
        elseif ETHER and ETHER.admChoice and ETHER.ui then ETHER.admChoice(function() win[0] = true end)
        elseif editRankBlocked() then sayH(T('Нет доступа, ранг заблокирован.'), 0xFFFF6666)
        else win[0] = true end
    end)

    sampRegisterChatCommand('adfaq', function()
        if guardHard() then return end
        if ETHER and ETHER.openHub and ETHER.ui then ETHER.openHub('faq'); return end   -- F.A.Q. теперь только в общем меню /adm
        if okUi then win[0] = true; S.wantTab = 'faq' else sayH(T('mimgui не найден.'), 0xFFFF6666) end
    end)

    sampRegisterChatCommand('adref', function()
        if guardCmdBlocked() then return end
        if okUi then win[0] = true; S.wantTab = 'ref'; S.refSec = 'pro' else sayH(T('mimgui не найден.'), 0xFFFF6666) end
    end)

    sampRegisterChatCommand('adh', function()
        if guardHard() then return end
        -- общий выключатель: эдит и эфиры вместе (раздельно: /adm -> Настройки)
        if ETHER and ETHER.toggleAll then ETHER.toggleAll()
        elseif editRankBlocked() then sayH(T('Нет доступа, ранг заблокирован.'), 0xFFFF6666)
        else
            cfg.enabled = not cfg.enabled
            sayH(cfg.enabled and T('Хелпер включён (/edit).') or T('Хелпер выключен (/edit).'), cfg.enabled and 0xFF66FF66 or 0xFFFFAA33)
        end
    end)

    sampRegisterChatCommand('adspy', function()
        if guardCmdBlocked() then return end
        spy = not spy
        sayH(spy and T('Лог диалогов включён: moonloader/radio24/config/core/radio24_dialogs.txt')
            or T('Лог диалогов выключен.'))
    end)

    sampRegisterChatCommand('adtest', function(arg)
        if guardCmdBlocked() then return end
        -- /adtest [pro] [страница]: по умолчанию ПОЛНЫЙ режим (buildVariants: названия, тэги, правки текста, лишние слова);
        -- "pro" - только основная логика ПРО (fixText). Память, статистика и обученные правила не меняются.
        local a = lo(trim(arg or ''))
        local mode = a:find('pro', 1, true) and 'pro' or (a:find('noctr', 1, true) and 'noctr' or (a:find('names', 1, true) and 'names' or 'full'))
        local page = math.max(1, tonumber(a:match('%d+')) or 1)
        local ok, bad = KB.selftest(mode)
        say(({ pro = T('[ПРО] как раньше (fixText): верно='),
               full = T('[ПОЛНЫЙ] как в меню, без памяти и обучения: верно='),
               names = T('[ПОЛНЫЙ+НАЗВАНИЯ] + названия из других тестов: верно='),
               noctr = T('[ПОЛНЫЙ без контрактов]: верно=') })[mode]
            .. ok .. T(', ошибок=') .. #bad .. T(', всего=') .. (ok + #bad))
        pcall(function()                                   -- полный отчёт в файл (UTF-8)
            local f = r24OpenW(cfgPath('radio24_adtest.txt'), 'wb')
            if not f then return end
            f:write('Режим: ', ({ pro = 'ПРО (fixText, как раньше)', full = 'ПОЛНЫЙ (buildVariants, без памяти и обучения)',
                names = 'ПОЛНЫЙ + НАЗВАНИЯ (временно из ожидаемых текстов других тестов)',
                noctr = 'ПОЛНЫЙ без шага "контракты"' })[mode], '\n\n')
            for i, b in ipairs(bad) do
                f:write(i, '.\nВход:  ', b[1], '\nНужно: ', b[2], '\nВышло: ', u8(b[3]), '\n')
                local x = b[5]
                if x then
                    if x.label ~= '' then f:write('Вариант: ', u8(x.label), '\n') end
                    f:write('Сработало: ', x.notes ~= '' and u8(x.notes) or '(ничего)', '\n')
                    if #x.alts > 0 then f:write('Ожидаемый текст есть среди вариантов: ', u8(table.concat(x.alts, ', ')), '\n') end
                    for _, w in ipairs(x.why) do f:write('Не применилось: ', u8(w), '\n') end
                end
                f:write('\n')
            end
            f:close()
        end)
        local from = (page - 1) * 4 + 1
        for i = from, math.min(#bad, from + 3) do
            say(i .. '. ' .. T('Вход: ') .. T(bad[i][1])); say(T('Нужно: ') .. T(bad[i][2])); say(T('Вышло: ') .. bad[i][3], 0xFFFF6666)
            local x = bad[i][5]
            if x then
                if x.notes ~= '' then say(T('Сработало: ') .. x.notes) end
                if #x.alts > 0 then say(T('Нужный текст есть среди вариантов: ') .. table.concat(x.alts, ', ')) end
                for _, w in ipairs(x.why) do say(T('Не применилось: ') .. w) end
            end
        end
        if #bad > from + 3 then say(T('Дальше: /adtest ') .. (mode ~= 'full' and (mode .. ' ') or '') .. (page + 1) .. T('. Все ошибки в radio24/config/security/radio24_adtest.txt')) end
    end)

    sampRegisterChatCommand('adstatus', function()
        if guardCmdBlocked() then return end
        local n = 0
        for _ in pairs(MEM) do n = n + 1 end
        sayH(string.format('mimgui=%s enabled=%s hook=%d memory=%d stage=%s screen=%s',
            tostring(okUi), tostring(cfg.enabled), S.hookCount, n, tostring(S.stage), S.screen))
        local ln = 0
        for _ in pairs(LEARN) do ln = ln + 1 end
        sayH('learned rules=' .. ln)
        sayH(string.format('last dialog: style=%d title=%s', S.lastStyle, S.lastTitle))
        sayH('menu=' .. tostring(S.menu ~= nil) .. ' list=' .. tostring(#S.items))
        if S.lastErr ~= '' then sayH('error: ' .. S.lastErr, 0xFFFF4444) end
    end)

    -- ===== сводка при запуске (теги: R24HELPER общее, R24EDIT /edit, R24ETHER /nmenu) =====
    local function bn(color, s) return '{' .. color .. '}' .. T(s) .. '{E6E6E6}' end
    local function helperBanner()
        sayH(T('Radio24 HELPER v') .. tostring(thisScript().version) .. T(' запущен.   Общее меню: ') .. bn('FFD966', '/adm') .. T('   Справка: ') .. bn('FFD966', '/adfaq'), 0xFFE6E6E6)
        sayH(T('Сервер ПРО: ') .. (R24_SERVER == 'fl' and T('Флорида (02)') or R24_SERVER == 'hw' and T('Hawaii (04)') or R24_SERVER == 'nv' and T('Nevada (03)') or T('Техас (01)')) .. T('   Сменить: /adm'), 0xFFE6E6E6)
        if not okUi then sayH(T('mimgui не найден - окна недоступны. Установи mimgui.'), 0xFFFF6666) end
        local es
        if r24SrvLimited ~= nil and r24SrvLimited('edit') then es = bn('FF6666', 'пока недоступен на этом сервере')
        elseif GUARD and GUARD.access and GUARD.access.edit == false then es = bn('FF6666', 'недоступен для вашего ранга')
        elseif not cfg.enabled then es = bn('AAAAAA', 'выключен (/adm -> Настройки)')
        else es = bn('66FF66', 'включён') end
        sayE(T('Хелпер объявлений: ') .. es .. T('   Команда: ') .. bn('FFD966', '/edit'), 0xFFE6E6E6)
        local ts
        if not (type(ETHER) == 'table' and ETHER.cfg and ETHER.ui and ETHER.allowed) then ts = bn('FF6666', 'не загружены')
        elseif ETHER.rankBlocked() then ts = bn('FF6666', 'недоступны для вашего ранга')
        elseif not ETHER.allowed() then ts = bn('AAAAAA', 'в разработке')
        elseif ETHER.cfg.enabled == false then ts = bn('AAAAAA', 'выключены (/adm -> Настройки)')
        else ts = bn('66FF66', 'включены') end
        sayR(T('Эфиры: ') .. ts .. T('   Команда: ') .. bn('FFD966', '/nmenu'), 0xFFE6E6E6)
        sayH(T('Разработчик: Bagatir_Wayne. Нашли баг или есть идея - VK: @bagatir_wayne'), 0xFF999999)
    end
    lua_thread.create(function() wait(3500); pcall(helperBanner) end)

    sampRegisterChatCommand('adstray', function()
        if guardCmdBlocked() then return end
        if okUi then win[0] = true; S.wantTab = 'stray' else sayH(T('mimgui не найден.'), 0xFFFF6666) end
    end)

    sampRegisterChatCommand('adstats', function()
        if guardCmdBlocked() then return end
        if okUi then win[0] = true; S.wantTab = 'estats' else sayH(T('mimgui не найден.'), 0xFFFF6666) end
    end)

    sampRegisterChatCommand('adedits', function()
        if guardCmdBlocked() then return end
        if okUi then win[0] = true; S.wantTab = 'estats' else sayH(T('mimgui не найден.'), 0xFFFF6666) end
    end)

    -- серверная дата для суточного сброса: тихо открываем статистику персонажа и закрываем её
    lua_thread.create(function()
        wait(8000)
        for _ = 1, 3 do   -- до трёх попыток, пока серверная дата не получена (раньше была одна)
            if ED.cur ~= '' then break end
            if cfg.enabled and okUi and not S.stage and not S.menu and S.screen == 'idle' then
                S.silentStats = true
                sampSendChat('/stats')
                wait(4000)
                S.silentStats = false
            end
            wait(30000)
        end
    end)

    sampRegisterChatCommand('adctr', function()
        if guardCmdBlocked() then return end
        if okUi then win[0] = true; S.wantTab = 'ctr' else sayH(T('mimgui не найден.'), 0xFFFF6666) end
    end)

    -- автопроверка /editstats при входе в игру (как /find у охраны): после спавна и проверки ранга, тихо (окно закрывается само);
    -- от серверного числа считается заработок за день и определяются новые сутки
    lua_thread.create(function()
        local t0 = os.clock()
        while type(sampIsLocalPlayerSpawned) == 'function' and not sampIsLocalPlayerSpawned() and os.clock() - t0 < 120 do wait(500) end
        local t1 = os.clock()
        while not (GUARD and GUARD.checked) and os.clock() - t1 < 45 do wait(500) end   -- сначала /find
        wait(11000)                                                                     -- после стартового /stats (8 с)
        local started = false
        local function okMsg() if not started then started = true; pcall(sayH, T('Скрипт успешно включен, можете работать'), 0xFF66FF66) end end
        for _ = 1, 4 do
            if cfg.enabled and okUi and type(HLP) == 'table' and HLP.edsReq and not editRankBlocked() then
                if not S.stage and not S.menu and (S.screen == 'idle' or S.screen == 'list') then
                    pcall(HLP.edsReq)
                    wait(9000)
                    okMsg()   -- последний служебный диалог (/editstats) закрыт
                    if not S.edsAuto and ED.srv then break end
                end
            end
            wait(20000)
        end
        okMsg()
    end)

    -- контракты: первая загрузка и обновление по таймеру
    lua_thread.create(function()
        wait(5000)
        while true do
            if CTR.on then ctrRefresh('auto') end
            wait(CTR.interval * 1000)
        end
    end)

    sampRegisterChatCommand('adtests', function()
        if guardCmdBlocked() then return end
        if okUi then win[0] = true; S.wantTab = 'tests' else sayH(T('mimgui не найден.'), 0xFFFF6666) end
    end)

    sampRegisterChatCommand('adauto', function()
        if guardCmdBlocked() then return end
        if okUi then win[0] = true; S.wantTab = 'auto' else sayH(T('mimgui не найден.'), 0xFFFF6666) end
    end)

    sampRegisterChatCommand('adlog', function()
        if guardCmdBlocked() then return end
        if okUi then win[0] = true; S.wantTab = 'jrnl' else sayH(T('mimgui не найден.'), 0xFFFF6666) end
    end)

    while true do
        wait(30)
        pcall(laterPump)
    end
end
