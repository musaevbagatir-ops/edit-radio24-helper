-- radio24/edit/learning/auto/auto_03_autocompute.lua: часть 3 из 7 файла edit/learning/auto. функции: autoCompute, autoPreview, autoAccept, autoReject, autoRun. Общее окружение модулей, см. radio24_helper.lua
local norm2, toks, hunks, hcount, candKey, hunkCand, lev1pos, coreOf, typoWord, collectPairs, evalFull, evalOn, tryContext, haveRule, haveStray, candPhrase, wordsKey, nameInfo = AUTOX.norm2, AUTOX.toks, AUTOX.hunks, AUTOX.hcount, AUTOX.candKey, AUTOX.hunkCand, AUTOX.lev1pos, AUTOX.coreOf, AUTOX.typoWord, AUTOX.collectPairs, AUTOX.evalFull, AUTOX.evalOn, AUTOX.tryContext, AUTOX.haveRule, AUTOX.haveStray, AUTOX.candPhrase, AUTOX.wordsKey, AUTOX.nameInfo
-- причина конфликта с текущими правилами / словарём / названиями (nil - конфликтов нет)
local function conflictOf(c, P)
    local f = lo(c.find)
    for _, r in ipairs(TX.rules) do
        if r.on and r.cpat then
            local rf = lo(r.find)
            if rf == f and r.repl ~= c.repl then return T('уже есть правка на это место с другой заменой') end
            if c.kind == 'rep' and #rf >= 3 and rf ~= f and lo(c.repl):find(rf, 1, true) and lo(r.repl) ~= rf then
                return T('результат замены попадёт под правку "') .. r.find .. '"'
            end
        end
    end
    if c.kind == 'rep' then
        local tw, tv = typoWord(c.repl, AUTO.ix)
        if tw then return T('в замене похоже на опечатку слово "') .. tw .. T('" (рядом частое "') .. tv .. '")' end
        local ok, cf = pcall(TX.conflict, { find = c.find, repl = c.repl })
        if ok and cf then return cf end
        if NAMES then                                           -- замена укорачивает существующее название
            local cfc, crc = coreOf(c.find), coreOf(c.repl)
            if cfc ~= '' and crc ~= '' and #cfc > #crc and cfc:find(crc, 1, true) then
                for _, e in pairs(NAMES) do
                    if e.on and coreOf(e.name):find(cfc, 1, true) then
                        return T('убирает часть названия "') .. e.name .. '"'
                    end
                end
            end
        end
    end
    if c.nameNew and NAMES then
        local nk = coreOf(c.nameNew)
        for _, e in pairs(NAMES) do
            local ek = coreOf(e.name)
            if #nk >= 6 and not nk:find('%d') and (ek == nk or lev1pos(nk, ek)) then
                return T('похоже на существующее название "') .. e.name .. T('" (правь его вручную)')
            end
        end
    end
    if c.kind == 'del' then
        local fk = trim(wordsKey(c.find))
        if STRAY_KEEP and STRAY_KEEP[fk] then return T('служебное слово, убирать нельзя') end
        if DICT and DICT[fk] then return T('слово есть в словаре') end
        if NAMES then
            for _, e in pairs(NAMES) do
                if e.on and wordsKey(e.name):find(' ' .. fk .. ' ', 1, true) then return T('слово входит в название "') .. e.name .. '"' end
            end
        end
        for _, p in ipairs(P) do
            if wordsKey(p.final):find(' ' .. fk .. ' ', 1, true) and not wordsKey(p.got):find(' ' .. fk .. ' ', 1, true) then
                return T('слово нужно в других объявлениях (есть в твоих итогах)')
            end
        end
    end
    return nil
end

local function candCtx(c)
    if not c.ex or not c.ex.orig then return '' end
    local w = strayTokens(c.find)[1]
    if not w then return '' end
    local ok, list = pcall(strayCtxList, c.ex.orig, w)
    if ok and type(list) == 'table' and #list > 0 then return table.concat(list, ' ') end
    return ''
end

function autoCompute()
    local P, typo = collectPairs()
    AUTO.P, AUTO.typoPairs = P, typo
    local C, order, unexp, okN = {}, {}, {}, 0
    local before = {}
    for pi, p in ipairs(P) do
        before[pi] = hcount(p.got, p.final)
        if before[pi] == 0 then okN = okN + 1 end
    end
    for pi, p in ipairs(P) do
        if before[pi] > 0 then
            local origSet = {}
            for _, w in ipairs(strayTokens(p.orig)) do origSet[w] = true end
            local bad, any, why = false, false, nil
            local ga = toks(norm2(p.got))
            for _, h in ipairs(hunks(ga, toks(norm2(p.final)))) do
                local kind, find, repl, w = hunkCand(ga, h)
                if kind then
                    any = true
                    local key = candKey(kind, find, repl)
                    local c = C[key]
                    if not c then
                        c = { kind = kind, find = find, repl = repl, key = key, pairs = {}, improved = 0, broken = 0,
                            inOrig = true, ex = { orig = p.orig, src = p.src, final = p.final } }
                        local nq, npre = nameInfo(c, p.final)
                        if nq then
                            c.nameNew = nq
                            c.cat = namesCat(p.final:sub(1, npre - 1))
                        end
                        C[key] = c
                        order[#order + 1] = c
                    end
                    if not c.pairs[pi] then c.pairs[pi] = true; c.support = (c.support or 0) + 1 end
                    for _, ww in ipairs(strayTokens(find)) do if not origSet[ww] then c.inOrig = false end end
                else
                    bad = true
                    why = why or w
                end
            end
            p.why = why or T('не удалось объяснить')
            if bad or not any then
                if #unexp < 30 then unexp[#unexp + 1] = p end
            end
        end
    end
    local res, conf = {}, {}
    for _, c in ipairs(order) do
        if not AUTO.rej[c.key] and not haveRule(c) and not haveStray(c) then
            local imp, brk, hits = evalFull(P, c)
            -- обязательный контекст только если он улучшает результат: меньше сломанных пар
            if brk > 0 and imp >= 1 and not c.find:find('"', 1, true) then
                local ctx = tryContext(c, hits)
                if ctx then
                    local c2 = { find = c.find, repl = c.repl, ctx = ctx }
                    local i2, b2, h2 = evalFull(P, c2)
                    if i2 >= 1 and b2 < brk then c.ctx, imp, brk, hits = ctx, i2, b2, h2 end
                end
            end
            c.improved, c.broken, c.touch = imp, brk, #hits
            if c.improved >= 1 then
                c.target = candTarget(c)
                local why
                if c.broken > 0 then why = T('ломает пар памяти/тестов: ') .. c.broken else why = conflictOf(c, P) end
                if why then
                    if #conf < 40 then conf[#conf + 1] = { c = c, why = why } end
                    AUTO.nConfTmp = (AUTO.nConfTmp or 0) + 1
                else
                    res[#res + 1] = c
                end
            end
        end
    end
    table.sort(res, function(x, y)
        if x.improved ~= y.improved then return x.improved > y.improved end
        return (x.support or 0) > (y.support or 0)
    end)
    local terr = {}
    if AUTO.tests and KB and KB.allTests then
        for _, t in ipairs(KB.allTests()) do
            if #terr >= 40 then break end
            local o, f = T(t.inp), T(t.exp)
            local ok, got = pcall(fixText, o)
            if ok and got ~= f then
                local e = { inp = o, exp = f, got = got, cands = {} }
                for _, c in ipairs(autoPairCands(got, f, o)) do
                    local imp, brk = evalOn(P, c)
                    e.cands[#e.cands + 1] = { c = c, imp = imp, brk = brk }
                end
                terr[#terr + 1] = e
            elseif not ok then
                terr[#terr + 1] = { inp = o, exp = f, got = T('(ошибка разбора) ') .. tostring(got), cands = {} }
            end
        end
    end
    AUTO.terr, AUTO.list, AUTO.conf, AUTO.unexplained = terr, res, conf, unexp
    AUTO.nPairs, AUTO.nOk, AUTO.nConf, AUTO.nConfTmp = #P, okN, #conf, nil
end

---------------------------------------------------------------------
-- Что изменится, если принять предложение (до принятия): список объявлений "сейчас -> станет"
---------------------------------------------------------------------
function autoPreview(c)
    local P = AUTO.P or {}
    local out = {}
    local function put(p, after, st)
        out[#out + 1] = { src = p.src, orig = p.orig, before = p.got, after = after, final = p.final, st = st }
    end
    if candTarget(c) == 'stray' then
        local k = table.concat(strayTokens(c.find), ' ')
        local ctx = {}
        for w in (candCtx(c) or ''):gmatch('%S+') do ctx[#ctx + 1] = w end
        local saved = STRAY[k]
        STRAY[k] = { ctx = ctx, n = 3, time = 0, on = true }
        pcall(function()
            for _, p in ipairs(P) do
                local adNorm = ' ' .. table.concat(strayTokens(p.orig), ' ') .. ' '
                if adNorm:find(' ' .. k .. ' ', 1, true) then
                    local new = strayClean(p.got, p.orig)
                    if new ~= p.got then
                        local b0, b1 = hcount(p.got, p.final), hcount(new, p.final)
                        put(p, new, (b1 < b0) and 1 or ((b1 > b0) and -1 or 0))
                    end
                end
            end
        end)
        STRAY[k] = saved
    else
        local _, _, hits = evalFull(P, c)
        for _, h in ipairs(hits) do put(h.p, h.after, h.st) end
    end
    return out
end

---------------------------------------------------------------------
-- Принять / отклонить
---------------------------------------------------------------------
function autoAccept(c, auto)
    local ok, msg
    JSRC = T('предложение')
    local tg = candTarget(c)
    if tg == 'name' then ok, msg = namesSet(c.nameNew, c.cat, true, nil)
    elseif tg == 'stray' then ok, msg = strayAdd(candPhrase(c.find), candCtx(c), nil)
    else ok, msg = TX.add(c.find, c.repl, c.ctx or '', '', 'r', nil) end
    JSRC = nil
    if ok then
        if tg == 'name' then
            say(T('Принято: название "') .. c.nameNew .. T('" добавлено в список названий'), 0xFF66FF66)
        else
            say(T('Принято: ') .. c.find .. (c.kind == 'rep' and (' -> ' .. c.repl) or T(' (убрать слово)')), 0xFF66FF66)
        end
    else
        say(msg or T('Не удалось добавить правило.'), 0xFFFF6666)
    end
    return ok
end

function autoReject(c)
    AUTO.rej[c.key] = true
    autoSave()
end

function autoRun()
    local saved = STRAYLOG
    STRAYLOG = {}                                        -- пробные разборы не пишем в журнал
    AUTO.computing = true
    local ok, err = pcall(autoCompute)
    AUTO.computing = false
    STRAYLOG = saved
    AUTO.err = ok and '' or tostring(err)
    AUTO.stale = false
    if not ok then say('auto: ' .. AUTO.err, 0xFFFF6666) end
end

