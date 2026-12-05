-- radio24/edit/learning/auto/auto_05_autoauditstep.lua: часть 5 из 7 файла edit/learning/auto. функции: autoAuditStep, learnLogUndo, learnMigrate. Общее окружение модулей, см. radio24_helper.lua
local fileRead, auditEval, auditLabel = AUTOX.fileRead, AUTOX.auditEval, AUTOX.auditLabel
-- вызывать каждый кадр, пока running: обрабатывает правила небольшими порциями, окно не зависает
function autoAuditStep()
    local aud = AUTO.aud
    if not aud or not aud.running then return end
    local saved = STRAYLOG
    STRAYLOG = {}
    local t0 = os.clock()
    while aud.idx <= #aud.items and os.clock() - t0 < 0.012 do
        local it = aud.items[aud.idx]
        aud.idx = aud.idx + 1
        local ok, verdict = pcall(auditEval, it, aud.P)
        if ok then
            if verdict == 'noop' and it.kind == 'name' then verdict = 'untested' end   -- название без подтверждения корпусом не трогаем
            if verdict == 'need' then aud.res.need = aud.res.need + 1
            elseif aud.res[verdict] then
                it.label = auditLabel(it)
                local lst = aud.res[verdict]
                lst[#lst + 1] = it
            end
        end
    end
    STRAYLOG = saved
    if aud.idx > #aud.items then aud.running = false end
end

local function auditBackupOnce(name)
    AUTO.auditBak = AUTO.auditBak or {}
    if AUTO.auditBak[name] then return end
    AUTO.auditBak[name] = true
    pcall(function()
        local s = fileRead(cfgPath(name))
        if not s then return end
        local bd = UCFG.dir .. 'radio24_cfgbak\\'
        pcall(function() if not doesDirectoryExist(bd) then createDirectory(bd) end end)
        if not fileRead(bd .. name .. '.audit.bak') then      -- самая первая копия не перезаписывается
            local f = io.open(bd .. name .. '.audit.bak', 'wb'); if f then f:write(s); f:close() end
        end
        local f = io.open(bd .. name .. '.audit_last.bak', 'wb'); if f then f:write(s); f:close() end
    end)
end

---------------------------------------------------------------------
-- ЖУРНАЛ ИЗМЕНЕНИЙ АВТО-РЕДАКТИРОВАНИЯ: общий LEARNLOG (названия, тэги, правки текста, лишние слова, выученные замены)
---------------------------------------------------------------------
do
    local oldTxAdd = TX.add
    TX.add = function(find, repl, ctx, neg, mode, idx)
        local ok, msg = oldTxAdd(find, repl, ctx, neg, mode, idx)
        if ok then pcall(learnLogAdd, T('правка'), find, repl or '', JSRC or (idx and T('изменено') or T('вручную'))) end
        return ok, msg
    end
    local oldStrayAdd = strayAdd
    strayAdd = function(word, ctxText, oldWord)
        local ok, msg = oldStrayAdd(word, ctxText, oldWord)
        if ok then pcall(learnLogAdd, T('лишнее'), trim(word or ''), '', JSRC or (oldWord and T('изменено') or T('вручную'))) end
        return ok, msg
    end
end

-- откат записи журнала i: правило/название/тэг убирается из настроек, запись из журнала удаляется
function learnLogUndo(i)
    local l = LEARNLOG[i]
    if not l then return false end
    local k = l.kind
    if k == T('название') then
        pcall(namesDel, l.val)
    elseif k == T('тег') then
        pcall(function() TAGS[l.val] = nil; TAGS[lo(l.val)] = nil; tagsSave() end)
    elseif k == T('правка') then
        for j, r in ipairs(TX.rules) do
            if lo(r.find) == lo(l.key) and r.repl == l.val then table.remove(TX.rules, j); TX.save(); break end
        end
    elseif k == T('лишнее') then
        for part in (l.key):gmatch('[^,;\n]+') do
            local p = trim(part)
            pcall(strayDel, p)
            pcall(strayDel, table.concat(strayTokens(p), ' '))
        end
    else
        LEARN[l.key] = nil
        pcall(learnSave)
    end
    table.remove(LEARNLOG, i)
    learnLogSave()
    AUTO.stale = true
    return true
end

---------------------------------------------------------------------
-- МИГРАЦИЯ ВЫУЧЕННЫХ ПРАВИЛ (LEARN): работающие правила переезжают в "Лишние слова" (удаление одного слова без стоп-слов)
-- или в "Правки текста" (замены, удаления со стоп-словами и фразы). Запись остаётся в журнале. LEARN после этого пуст.
---------------------------------------------------------------------
function learnMigrate()
    -- старые записи журнала про выученные замены больше не нужны (их откатывать нечем)
    do
        local named = { [T('название')] = true, [T('тег')] = true, [T('правка')] = true, [T('лишнее')] = true }
        local keep, drop = {}, 0
        for _, l in ipairs(LEARNLOG) do
            if named[l.kind] then keep[#keep + 1] = l else drop = drop + 1 end
        end
        if drop > 0 then LEARNLOG = keep; pcall(learnLogSave) end
    end
    local keys = {}
    for k in pairs(LEARN) do keys[#keys + 1] = k end
    if #keys == 0 then return end
    table.sort(keys)
    pcall(function()                                           -- копия файла выученных правил (один раз)
        local bd = UCFG.dir .. 'radio24_cfgbak\\'
        pcall(function() if not doesDirectoryExist(bd) then createDirectory(bd) end end)
        if not fileRead(bd .. 'radio24_learn.txt.bak') then
            local s = fileRead(cfgPath('radio24_learn.txt'))
            if s then local o = io.open(bd .. 'radio24_learn.txt.bak', 'wb'); if o then o:write(s); o:close() end end
        end
    end)
    local nStray, nTx, nSkip, nFail, nPending = 0, 0, 0, 0, 0
    JSRC = T('из выученных')
    for _, ck in ipairs(keys) do
        local e = LEARN[ck]
        if e.n < learnNeed(e) then
            nPending = nPending + 1                            -- ещё не подтверждено повторами: не действовало, не переносим
        else
            local phrase, ctx, neg = ctxSplit(ck)
            local ctxS, negS = (ctx:gsub(',', ' ')), (neg:gsub(',', ' '))
            local done = false
            if e.val == '' and neg == '' then
                local k2 = table.concat(strayTokens(phrase), ' ')
                if k2 ~= '' and STRAY[k2] then nSkip = nSkip + 1; done = true
                else
                    local ok = false
                    pcall(function() ok = strayAdd(phrase, (ctx:gsub(',', ', ')), nil) end)   -- каждое слово контекста - своя группа (любое из них)
                    if ok then nStray = nStray + 1; done = true end
                end
            end
            if not done then
                local exists = false
                for _, r in ipairs(TX.rules) do
                    if lo(r.find) == lo(phrase) and r.repl == e.val then exists = true; break end
                end
                if exists then nSkip = nSkip + 1
                else
                    local ok = false
                    pcall(function() ok = TX.add(phrase, e.val, ctxS, negS, 'r', nil) end)
                    if ok then nTx = nTx + 1 else nFail = nFail + 1 end
                end
            end
        end
    end
    JSRC = nil
    LEARN, LCTX = {}, {}
    pcall(learnSave)
    pcall(autoSave)
    AUTO.stale = true
    pcall(say, T('Выученные правила перенесены: в Лишние слова ') .. nStray .. T(', в Правки текста ') .. nTx
        .. T(', уже были ') .. nSkip .. T(', не перенесено ') .. nFail .. T(', неподтверждённых отброшено ') .. nPending
        .. T('. Копия: radio24\\config\\updates\\radio24_cfgbak\\radio24_learn.txt.bak'), 0xFF66FF66)
end

do                                                         -- миграция запускается сразу после загрузки всех настроек
    local oldAutoLoad = autoLoad
    autoLoad = function()
        oldAutoLoad()
        pcall(learnMigrate)
        pcall(auditLogLoad)
        pcall(auditRestoreOnce)               -- один раз: вернуть удалённые названия, лишние слова и правки
        pcall(function()
            sampRegisterChatCommand('adrestore', function() auditRestoreAll(false) end)
            sampRegisterChatCommand('adundo', function() auditUndo() end)
        end)
    end
end

---------------------------------------------------------------------
-- УДАЛЕНИЕ С ПРОВЕРКОЙ, ЖУРНАЛ УДАЛЁННОГО, ВОССТАНОВЛЕНИЕ (v7.24)
-- Удаление (одно или пачкой): пересчитывается весь корпус (память + тесты, как /adtest ПОЛНЫЙ); если хоть одно объявление
-- стало хуже, всё откатывается. Удалённое пишется в radio24_auditlog.txt: команда /adundo возвращает, /adrestore возвращает
-- названия, лишние слова и правки из встроенного снимка и из radio24_cfgbak\*.audit.bak (только добавляет недостающее).
---------------------------------------------------------------------
AUD = { msg = '', log = {} }


AUTOX.auditBackupOnce = auditBackupOnce
