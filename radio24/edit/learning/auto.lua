-- radio24/edit/learning/auto.lua: вкладка "Предложения": самообучение подбирает правку текста или лишнее слово.
-- Общее окружение модулей, см. radio24_helper.lua
---------------------------------------------------------------------
-- Ничего не добавляется само. Для каждой пары памяти (и теста) "исходник -> твой итог" берётся текст хелпера,
-- расхождение в 1-4 слова = кандидат: заменить (в "Правки текста") либо убрать слово (в "Лишние слова").
-- Кандидат показывается, только если он исправляет хотя бы одну пару и НЕ конфликтует: не ломает ни одну пару памяти
-- и ни один тест, не противоречит существующим правкам, словарю и названиям. Решаешь ты: Принять / Отклонить.
-- Всё добавленное попадает в общий журнал (LEARNLOG) и откатывается на вкладке журнала.
-- Дополнено: опечатки в названиях предлагаются в список названий; пары с опечаткой в итоге в обучении не участвуют;
-- контекст подбирается только если уменьшает число ошибок; перед принятием видно, какие объявления изменятся;
-- проверка правил находит дубли, мусор, ничего не меняющие и вредные правила (удаление с копией файла).
---------------------------------------------------------------------
AUTO = { tests = true, terr = {}, list = {}, conf = {}, rej = {}, unexplained = {}, nPairs = 0, nOk = 0, nConf = 0, err = '', stale = true }
JSRC = nil                                   -- откуда пришла правка (для журнала)

local function norm2(s)
    s = trim(s or '')
    return (s:gsub('[%s%.]+$', ''))
end

local function cn(s)
    s = lo(norm2(s))
    return (s:gsub('%s+', ' '))
end

local function toks(s)
    local t = {}
    for w in (s or ''):gmatch('%S+') do t[#t + 1] = w end
    return t
end

-- различающиеся участки двух списков слов (LCS)
local function hunks(a, b)
    local n, m = #a, #b
    local L = {}
    for i = 0, n + 1 do
        L[i] = {}
        for j = 0, m + 1 do L[i][j] = 0 end
    end
    for i = n, 1, -1 do
        for j = m, 1, -1 do
            if a[i] == b[j] then L[i][j] = L[i + 1][j + 1] + 1
            else L[i][j] = math.max(L[i + 1][j], L[i][j + 1]) end
        end
    end
    local res, i, j, cur = {}, 1, 1, nil
    while i <= n or j <= m do
        if i <= n and j <= m and a[i] == b[j] then
            if cur then res[#res + 1] = cur; cur = nil end
            i, j = i + 1, j + 1
        else
            cur = cur or { A = {}, B = {}, ia = i }
            if i <= n and (j > m or L[i + 1][j] >= L[i][j + 1]) then
                cur.A[#cur.A + 1] = a[i]; i = i + 1
            else
                cur.B[#cur.B + 1] = b[j]; j = j + 1
            end
        end
    end
    if cur then res[#res + 1] = cur end
    return res
end

local function hcount(g, f) return #hunks(toks(norm2(g)), toks(norm2(f))) end

local function applyRule(rule, text)
    local new, ch = TX.once(text, rule)
    if not ch or new == text then return text end
    new = new:gsub('%s+', ' ')
    new = new:gsub('%s+([%.,;!%?:])', '%1')
    return (trim(new))
end

local function candKey(kind, find, repl) return kind .. '|' .. lo(find) .. '|' .. repl end

---------------------------------------------------------------------
-- Файл: только отклонённые предложения (старые автоправила переносятся в журнал при первом запуске)
---------------------------------------------------------------------
local function fileRead(p) local f = io.open(p, 'rb'); if not f then return nil end local s = f:read('*a'); f:close(); return s end
local function backupFile(name)
    pcall(function()
        local s = fileRead(cfgPath(name))
        if not s then return end
        local bd = UCFG.dir .. 'radio24_cfgbak\\'
        pcall(function() if not doesDirectoryExist(bd) then createDirectory(bd) end end)
        local f = io.open(bd .. name .. '.bak', 'wb')
        if f then f:write(s); f:close() end
    end)
end

function autoSave()
    pcall(function()
        local f = r24OpenW(cfgPath('radio24_auto.txt'), 'wb')
        if not f then return end
        f:write('#v2\n')
        for k in pairs(AUTO.rej) do f:write('rej\t', u8(k), '\n') end
        f:close()
    end)
end

-- Эталоны удалены полностью: файлы уходят в резервную копию и стираются
local function etalonCleanup()
    for _, nm in ipairs({ 'radio24_src.txt', 'radio24_srclog.txt' }) do
        if fileRead(cfgPath(nm)) then backupFile(nm); pcall(os.remove, cfgPath(nm)) end
    end
end

function autoLoad()
    pcall(etalonCleanup)
    local raw = fileRead(cfgPath('radio24_auto.txt'))
    if not raw then return end
    local legacy, adds = false, {}
    for line in raw:gmatch('[^\r\n]+') do
        if line:match('^%a+=') then legacy = true
        else
            local rj = line:match('^rej\t(.+)$')
            if rj then AUTO.rej[u8:decode(rj)] = true end
            local ts, how, kind, fi, rp = line:match('^add\t(%d+)\t(%a+)\t(%a+)\t(.-)\t(.*)$')
            if ts then
                legacy = true
                adds[#adds + 1] = { ts = tonumber(ts), how = how, kind = kind, find = u8:decode(fi), repl = u8:decode(rp) }
            end
        end
    end
    if not legacy then return end
    backupFile('radio24_auto.txt')
    -- перенос: правило должно существовать (в правках текста или в лишних словах) и попасть в журнал
    local had = {}
    for _, e in ipairs(LEARNLOG) do had[e.kind .. '|' .. e.key .. '|' .. e.val .. '|' .. e.ts] = true end
    for _, a in ipairs(adds) do
        local kindName, key, val
        if a.how == 'stray' then
            kindName, key, val = T('лишнее'), a.find, ''
            local k2 = table.concat(strayTokens(a.find), ' ')
            if k2 ~= '' and not STRAY[k2] then JSRC = T('перенос'); pcall(strayAdd, a.find, '', nil); JSRC = nil end
        else
            kindName, key, val = T('правка'), a.find, (a.kind == 'del') and '' or a.repl
            local exists = false
            for _, r in ipairs(TX.rules) do
                if lo(r.find) == lo(a.find) and r.repl == val then exists = true; break end
            end
            if not exists then JSRC = T('перенос'); pcall(TX.add, a.find, val, '', '', 'r', nil); JSRC = nil end
        end
        if not had[kindName .. '|' .. key .. '|' .. val .. '|' .. a.ts] then
            LEARNLOG[#LEARNLOG + 1] = { ts = a.ts, kind = kindName, key = key, val = val, ad = T('из автоправил') }
        end
    end
    table.sort(LEARNLOG, function(x, y) return x.ts < y.ts end)
    while #LEARNLOG > LEARNLOG_CAP do table.remove(LEARNLOG, 1) end
    pcall(learnLogSave)
    autoSave()
end

---------------------------------------------------------------------
-- Расчёт предложений
---------------------------------------------------------------------
-- кандидат из одного расхождения: kind, find, repl либо nil + причина
local function hunkCand(ga, h)
    local fa, fb = table.concat(h.A, ' '), table.concat(h.B, ' ')
    if #h.A == 0 and #h.B >= 1 and #h.B <= 4 then               -- вставка: цепляем за предыдущее слово
        local anc = ga[h.ia - 1]
        if anc and not anc:find('%d') and not anc:find('%p$') then return 'rep', anc, anc .. ' ' .. fb end
        return nil, nil, nil, T('вставка без опорного слова')
    elseif #h.A >= 1 and #h.A <= 4 and #h.B <= 5 then
        if fa:find('%d') or fb:find('%d') then return nil, nil, nil, T('в правке есть цифры') end
        if lo(fa) == lo(fb) then return nil, nil, nil, T('отличается только регистр') end
        if #fa >= 2 then return ((#h.B == 0) and 'del' or 'rep'), fa, fb end
        local anc = ga[h.ia - 1]                                 -- короткое слово (и, в, с): цепляем за предыдущее
        if anc and not anc:find('%d') and not anc:find('%p$') then
            return 'rep', anc .. ' ' .. fa, anc .. (fb ~= '' and (' ' .. fb) or '')
        end
        return nil, nil, nil, T('короткая правка без опорного слова')
    end
    return nil, nil, nil, T('слишком большая правка')
end

---------------------------------------------------------------------
-- ОПЕЧАТКИ: слово отличается на одну букву от частого слова (итоги памяти, тесты, названия).
-- Пары с такой опечаткой в итоге не участвуют в обучении: скрипт не должен учиться ошибкам.
---------------------------------------------------------------------
AUTO.typoPairs = AUTO.typoPairs or {}
AUTO.P = AUTO.P or {}
AUTO.aud = AUTO.aud or nil

local LET = '[%a\192-\255\168\184]'
local WORDP = LET .. '+'

local function isCyr(w) return w:find('[\192-\255\168\184]') ~= nil end

-- позиция первой отличающейся буквы, если слова различаются ровно одной правкой, иначе nil
local function lev1pos(a, b)
    local la, lb = #a, #b
    if a == b or math.abs(la - lb) > 1 then return nil end
    local i = 1
    while i <= la and i <= lb and a:byte(i) == b:byte(i) do i = i + 1 end
    if la == lb then
        if a:sub(i + 1) == b:sub(i + 1) then return i end
    elseif la > lb then
        if a:sub(i + 1) == b:sub(i) then return i end
    else
        if a:sub(i) == b:sub(i + 1) then return i end
    end
    return nil
end

-- расстояние Левенштейна (3 = "больше 2")
local function dist(a, b)
    local la, lb = #a, #b
    if math.abs(la - lb) > 2 then return 3 end
    local prev = {}
    for j = 0, lb do prev[j] = j end
    for i = 1, la do
        local cur = { [0] = i }
        for j = 1, lb do
            local c = (a:byte(i) == b:byte(j)) and 0 or 1
            cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + c)
        end
        prev = cur
    end
    return prev[lb]
end

-- строчные буквы и цифры через пробел: без кавычек, знаков и регистра
local function coreOf(s)
    local x = lo(stripColors(s or '')):gsub('[^%w\192-\255\168\184]+', ' ')
    return trim((x:gsub('%s+', ' ')))
end

local function typoIndex()
    local cnt = {}
    local function addText(s)
        local seen = {}
        for w in lo(stripColors(s or '')):gmatch(WORDP) do
            if #w >= 4 and not seen[w] then seen[w] = true; cnt[w] = (cnt[w] or 0) + 1 end
        end
    end
    for _, e in pairs(MEM) do addText(e.final) end
    for _, e in pairs(NAMES or {}) do addText(e.name) end
    if KB and KB.allTests then
        for _, t in ipairs(KB.allTests()) do addText(T(t.exp)) end
    end
    local vlist = {}
    for w, n in pairs(cnt) do if n >= 3 then vlist[#vlist + 1] = w end end
    table.sort(vlist)
    return { cnt = cnt, vlist = vlist }
end

-- слово текста, похожее на опечатку (и на какое частое слово), либо nil
local function typoWord(txt, ix)
    if not ix then return nil end
    for w in lo(stripColors(txt or '')):gmatch(WORDP) do
        if #w >= 4 then
            local cw = ix.cnt[w] or 0
            for _, v in ipairs(ix.vlist) do
                local cv = ix.cnt[v]
                if v ~= w and cv >= 3 and cv >= 2 * cw then
                    local pos = lev1pos(w, v)
                    -- русские слова: разница в последних двух буквах - это падеж/окончание, не опечатка
                    if pos and not (isCyr(w) and pos > #w - 2) then return w, v end
                end
            end
        end
    end
    return nil
end

---------------------------------------------------------------------
-- Пары "исходник -> итог" (память + тесты); пары с опечаткой в итоге откладываются отдельно
---------------------------------------------------------------------
-- «по сути одинаково»: без регистра, кавычек, знаков препинания и пробелов
local function looseKey(s)
    s = lo(s or '')
    return (s:gsub('[%s%p\171\187\147\148]+', ''))
end

-- текст движка; если ЛЮБОЙ его вариант уже совпадает с итогом (хелпер и так справляется) - возвращаем сам итог
local function gotOf(orig, final)
    local ok, vars = pcall(buildVariants, orig)
    if ok and type(vars) == 'table' then
        local first
        for _, v in ipairs(vars) do
            if not v.mem and not v.src then
                first = first or v.text
                if final and (v.text == final or looseKey(v.text) == looseKey(final)) then return final end
            end
        end
        -- то же, что видит прогон тестов: итог fixText; если он уже совпал с итогом - пара исправлена, предлагать нечего
        local okf, ft = pcall(fixText, orig)
        if okf and type(ft) == 'string' and final and (ft == final or looseKey(ft) == looseKey(final)) then return final end
        return first
    end
    return nil
end

local function collectPairs()
    local raw, P, typo = {}, {}, {}
    for _, e in pairs(MEM) do
        if e.orig and e.final and trim(e.orig) ~= '' and trim(e.final) ~= '' then
            local got = gotOf(e.orig, e.final)
            if got then raw[#raw + 1] = { orig = e.orig, final = e.final, got = got, src = T('память') } end
        end
    end
    if AUTO.tests and KB and KB.allTests then
        local seen = {}
        for _, p in ipairs(raw) do seen[norm(p.orig)] = true end
        for _, t in ipairs(KB.allTests()) do
            local o, f = T(t.inp), T(t.exp)
            if not seen[norm(o)] then
                local got = gotOf(o, f)
                if got then raw[#raw + 1] = { orig = o, final = f, got = got, src = T('тест'), isTest = true } end
            end
        end
    end
    local ix = typoIndex()
    AUTO.ix = ix
    for _, p in ipairs(raw) do
        local w, v = typoWord(p.final, ix)
        if w then p.typo, p.typoLike = w, v; typo[#typo + 1] = p else P[#P + 1] = p end
    end
    return P, typo
end

---------------------------------------------------------------------
-- Проверка правила на парах. Контекст ("слова из исходника") подбирается только если он улучшает результат.
---------------------------------------------------------------------
local function ruleOf(c)
    return { find = c.find, repl = c.repl, cpat = TX.compile(c.find), ctx = c.ctx or '', neg = '' }
end

-- improved, broken и список затронутых пар { p, after, st (1 лучше, -1 хуже, 0 так же) }
local function evalFull(P, c)
    local imp, brk, hits = 0, 0, {}
    local rule = ruleOf(c)
    if not rule.cpat then return 0, 0, hits end
    for _, p in ipairs(P) do
        if rule.ctx == '' or TX.cond(rule, ctxHaveSet(p.orig)) then
            local a = applyRule(rule, p.got)
            if a ~= p.got then
                local b0, b1 = hcount(p.got, p.final), hcount(a, p.final)
                local st = (b1 < b0) and 1 or ((b1 > b0) and -1 or 0)
                if st > 0 then imp = imp + 1 elseif st < 0 then brk = brk + 1 end
                hits[#hits + 1] = { p = p, after = a, st = st }
            end
        end
    end
    return imp, brk, hits
end

local function evalOn(P, c)
    local i, b = evalFull(P, c)
    return i, b
end

-- слова исходника, которые есть у исправленных пар и нет у испорченных
local function tryContext(c, hits)
    local good, bad = {}, {}
    for _, h in ipairs(hits) do
        local set = {}
        for _, w in ipairs(strayTokens(h.p.orig)) do if #w >= 3 then set[w] = true end end
        if h.st > 0 then
            for w in pairs(set) do good[w] = (good[w] or 0) + 1 end
        elseif h.st < 0 then
            for w in pairs(set) do bad[w] = true end
        end
    end
    local words = {}
    for w in pairs(good) do
        if not bad[w] and not STRAY_KEEP[w] and not (STOPW and STOPW[w]) and not (HINT_STOP and HINT_STOP[w]) then
            words[#words + 1] = w
        end
    end
    if #words == 0 then return nil end
    table.sort(words, function(x, y)
        if good[x] ~= good[y] then return good[x] > good[y] end
        if #x ~= #y then return #x > #y end
        return x < y
    end)
    local pick = {}
    for i = 1, math.min(3, #words) do pick[i] = words[i] end
    return table.concat(pick, ',')
end

local function haveRule(c)
    for _, r in ipairs(TX.rules) do
        if lo(r.find) == lo(c.find) and r.repl == c.repl then return true end
    end
    return false
end

local function haveStray(c)
    local k = table.concat(strayTokens(c.find), ' ')
    return c.kind == 'del' and k ~= '' and STRAY[k] ~= nil
end

-- слова кандидата в виде, в котором их хранит "Лишние слова" (строчные, без знаков)
local function candPhrase(find)
    local s = lo(find or '')
    s = s:gsub('%p+', ' ')
    return trim((s:gsub('%s+', ' ')))
end

-- куда попадёт правило при принятии: name (список названий), stray (лишнее слово) или tx (правка текста)
function candTarget(c)
    if c.nameNew then return 'name' end
    if c.kind == 'del' and c.inOrig then
        local words = strayTokens(c.find)
        if #words >= 1 and #words <= 4 and table.concat(words, ' ') == candPhrase(c.find) then return 'stray' end
    end
    return 'tx'
end

local function wordsKey(s)
    local l = (lo(stripColors(s or '')):gsub('%p', ' '))
    return ' ' .. (l:gsub('%s+', ' ')) .. ' '
end

-- опечатка в названии: слова правки и замены отличаются максимум на 2 буквы, а исправленный текст стоит в кавычках итога.
-- Возвращает название из итога и позицию кавычки, если такого названия ещё нет в списке (иначе nil: остаётся правка текста)
local function nameInfo(c, final)
    if c.kind ~= 'rep' or not final or final == '' then return nil end
    local cf, cr = coreOf(c.find), coreOf(c.repl)
    if cf == '' or cr == '' or cf == cr then return nil end
    local tf, tr = {}, {}
    for w in cf:gmatch('%S+') do tf[#tf + 1] = w end
    for w in cr:gmatch('%S+') do tr[#tr + 1] = w end
    if #tf ~= #tr then return nil end
    local diff = 0
    for i = 1, #tf do
        local d = dist(tf[i], tr[i])
        if d > 2 then return nil end
        if d > 0 then diff = diff + 1 end
    end
    if diff == 0 then return nil end
    for pre, q in final:gmatch('()"(.-)"') do
        if #q >= 2 and #q <= 60 and coreOf(q):find(cr, 1, true) then
            if NAMES and NAMES[lo(q)] then return nil end
            return q, pre
        end
    end
    return nil
end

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

---------------------------------------------------------------------
-- Для вкладки "Тесты": правила из разницы между результатом хелпера и нужным результатом
---------------------------------------------------------------------
function autoPairCands(got, final, orig)
    local res, origSet = {}, {}
    for _, w in ipairs(strayTokens(orig or '')) do origSet[w] = true end
    local ga = toks(norm2(got))
    for _, h in ipairs(hunks(ga, toks(norm2(final)))) do
        local kind, find, repl = hunkCand(ga, h)
        if kind then
            local c = { kind = kind, find = find, repl = repl, key = candKey(kind, find, repl), inOrig = true,
                ex = { orig = orig, final = final } }
            for _, w in ipairs(strayTokens(find)) do if not origSet[w] then c.inOrig = false end end
            local nq, npre = nameInfo(c, final)
            if nq then c.nameNew = nq; c.cat = namesCat(final:sub(1, npre - 1)) end
            res[#res + 1] = c
        end
    end
    return res
end

-- сколько пар памяти правило исправит и сколько сломает
function autoEval(c)
    local saved = STRAYLOG
    STRAYLOG = {}
    local improved, broken = 0, 0
    pcall(function()
        local P = AUTO.P
        if not P or #P == 0 then P = collectPairs() end
        improved, broken = evalOn(P, c)
    end)
    STRAYLOG = saved
    return improved, broken
end

---------------------------------------------------------------------
-- ПРОВЕРКА ПРАВИЛ: дубли, мусор, правила без пользы и вредные.
-- Правило по очереди выключается, пересобираются только те пары, которых оно касается; сравнивается число расхождений с нужным итогом.
--   need - без правила хуже (оставить); harm - без правила лучше; noop - без правила текст не меняется;
--   unclear - текст меняется, но число расхождений то же; untested - тесты и память правила не затрагивают (не удаляем вслепую).
---------------------------------------------------------------------
local function longestLiteral(find)
    local best = ''
    for part in lo(find or ''):gmatch('[^%*%+]+') do if #part > #best then best = part end end
    return best
end

local function auditStatic(res, skip)
    local seen = {}
    for _, r in ipairs(TX.rules) do
        local k = lo(r.find) .. '\1' .. (r.repl or '') .. '\1' .. (r.ctx or '') .. '\1' .. (r.neg or '')
        local why
        if seen[k] then why = T('дубль правки (то же "найти", "заменить" и условия)')
        elseif r.mode == 'r' and lo(r.find) == lo(r.repl) then why = T('замена совпадает с найденным') end
        seen[k] = true
        if why then
            skip[r] = true
            res.junk[#res.junk + 1] = { kind = 'tx', rule = r, why = why,
                label = T('правка "') .. r.find .. '" -> "' .. (r.repl or '') .. '"' }
        end
    end
    for w, e in pairs(STRAY) do
        if not e.lit and STRAY_KEEP[w] then
            skip[e] = true
            res.junk[#res.junk + 1] = { kind = 'stray', key = w, ent = e, why = T('служебное слово, убирать нельзя'),
                label = T('лишнее слово "') .. w .. '"' }
        end
    end
    local keys = {}
    for k in pairs(NAMES) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        local na, nb = NAMES[a].n or 1, NAMES[b].n or 1
        if na ~= nb then return na > nb end
        return a < b
    end)
    local byCore = {}
    for _, k in ipairs(keys) do
        local e = NAMES[k]
        local core = coreOf(e.name)
        local why
        if core == '' then why = T('пустое название')
        elseif byCore[core] then why = T('дубль названия "') .. byCore[core].name .. T('" (отличие только в знаках или регистре)')
        elseif lo(e.name):find(' и$') or e.name:find('[%.,;]$') then why = T('мусорный хвост в названии')
        else byCore[core] = e end
        if why then
            skip[e] = true
            res.junk[#res.junk + 1] = { kind = 'name', key = k, ent = e, why = why, label = T('название "') .. e.name .. '"' }
        end
    end
    for _, k1 in ipairs(keys) do                                   -- название-опечатка: на одну букву отличается от более частого
        local e1 = NAMES[k1]
        local c1 = coreOf(e1.name)
        if not skip[e1] and #c1 >= 8 and not c1:find('%d') then
            for _, k2 in ipairs(keys) do
                local e2 = NAMES[k2]
                local c2 = coreOf(e2.name)
                if e2 ~= e1 and not skip[e2] and (e2.n or 1) > (e1.n or 1) and lev1pos(c1, c2) then
                    skip[e1] = true
                    res.junk[#res.junk + 1] = { kind = 'name', key = k1, ent = e1,
                        why = T('похоже на опечатку названия "') .. e2.name .. '"', label = T('название "') .. e1.name .. '"' }
                    break
                end
            end
        end
    end
end

-- номера пар, которых может касаться правило
local function auditRel(it, P)
    local rel = {}
    for pi, p in ipairs(P) do
        local o, g, f = lo(p.orig), lo(p.got), lo(p.final)
        local hit = false
        if it.kind == 'tx' then
            local fl, rl = longestLiteral(it.rule.find), lo(it.rule.repl or '')
            hit = (#fl >= 2 and (g:find(fl, 1, true) or o:find(fl, 1, true)) ~= nil) or (#rl >= 2 and g:find(rl, 1, true) ~= nil)
        elseif it.kind == 'stray' then
            if it.ent.lit then
                hit = p.orig:find(it.key:sub(2), 1, true) ~= nil
            else
                local adNorm = ' ' .. table.concat(strayTokens(p.orig), ' ') .. ' '
                hit = adNorm:find(' ' .. it.key .. ' ', 1, true) ~= nil
            end
        else
            local nl = lo(it.ent.name)
            local first = coreOf(it.ent.name):match('^(%S+)') or ''
            hit = g:find(nl, 1, true) ~= nil or f:find(nl, 1, true) ~= nil or (#first >= 4 and o:find(first:sub(1, 4), 1, true) ~= nil)
        end
        if hit then rel[#rel + 1] = pi end
    end
    return rel
end

-- само правило/название и его дубли (одинаковые "найти/заменить/условия" либо одинаковое название без знаков)
local function auditHolders(it)
    local list = {}
    if it.kind == 'tx' then
        local function key(r) return lo(r.find) .. '\1' .. (r.repl or '') .. '\1' .. (r.ctx or '') .. '\1' .. (r.neg or '') end
        local k0 = key(it.rule)
        for _, r in ipairs(TX.rules) do
            if r == it.rule or key(r) == k0 then list[#list + 1] = r end
        end
    elseif it.kind == 'name' then
        local c0 = coreOf(it.ent.name)
        for _, e in pairs(NAMES) do
            if e == it.ent or coreOf(e.name) == c0 then list[#list + 1] = e end
        end
    else
        list[1] = it.ent
    end
    return list
end

-- временно убрать правило/название на время пробы. Названия убираем из NAMES по-настоящему: часть кода (кавычки, "и", тюнинг, нечёткий поиск)
-- смотрит на само наличие названия, а не на .on, и кэш транспорта раньше не замечал выключения (отсюда ложное "ничего не меняет")
local function auditOff(it)
    if it.kind == 'name' then
        local c0, undo = coreOf(it.ent.name), {}
        for k, e in pairs(NAMES) do
            if e == it.ent or coreOf(e.name) == c0 then undo[#undo + 1] = { k, e } end
        end
        for _, u in ipairs(undo) do NAMES[u[1]] = nil end
        if vehIndexReset then vehIndexReset() end
        return function()
            for _, u in ipairs(undo) do NAMES[u[1]] = u[2] end
            if vehIndexReset then vehIndexReset() end
        end
    end
    local holders = auditHolders(it)                 -- само правило и его дубли: выключаем вместе
    local raws = {}
    for i, h in ipairs(holders) do raws[i] = h.on; h.on = false end
    return function() for i, h in ipairs(holders) do h.on = raws[i] end end
end

local function auditEval(it, P)
    local rel = auditRel(it, P)
    if #rel == 0 then return 'untested', 0 end
    local back = auditOff(it)
    local imp, brk, changed = 0, 0, 0
    local ok = pcall(function()
        for _, pi in ipairs(rel) do
            local p = P[pi]
            local g2 = gotOf(p.orig)
            if g2 then
                local dd = hcount(g2, p.final) - hcount(p.got, p.final)
                if dd > 0 then brk = brk + 1 elseif dd < 0 then imp = imp + 1 end
                if g2 ~= p.got then changed = changed + 1 end
            end
        end
    end)
    back()
    if not ok then return 'error', 0 end
    if brk > 0 then return 'need', brk end          -- хоть одна пара без правила хуже: оставить
    if imp > 0 then return 'harm', imp end          -- без правила лучше и ничего не хуже
    if changed == 0 then return 'noop', 0 end
    return 'unclear', changed
end

local function auditLabel(it)
    if it.kind == 'tx' then
        local r = it.rule
        return T('правка "') .. r.find .. '" -> "' .. (r.repl or '') .. '"'
            .. ((r.ctx or '') ~= '' and (T('  [если есть: ') .. r.ctx .. ']') or '')
    elseif it.kind == 'stray' then
        return T('лишнее слово "') .. it.key .. '"' .. (#it.ent.ctx > 0 and (T('  [контекст: ') .. table.concat(it.ent.ctx, ' ') .. ']') or '')
    end
    return T('название "') .. it.ent.name .. '"'
end

function autoAuditStart()
    local saved = STRAYLOG
    STRAYLOG = {}
    local ok, P = pcall(collectPairs)
    STRAYLOG = saved
    if not ok then say('audit: ' .. tostring(P), 0xFFFF6666); return end
    local aud = { running = true, P = P, items = {}, idx = 1,
        res = { junk = {}, harm = {}, noop = {}, unclear = {}, untested = {}, need = 0 } }
    local skip = {}
    auditStatic(aud.res, skip)
    for _, r in ipairs(TX.rules) do
        if r.on and not skip[r] then aud.items[#aud.items + 1] = { kind = 'tx', rule = r } end
    end
    local sk = {}
    for w in pairs(STRAY) do sk[#sk + 1] = w end
    table.sort(sk)
    for _, w in ipairs(sk) do
        local e = STRAY[w]
        if e.on ~= false and not skip[e] then aud.items[#aud.items + 1] = { kind = 'stray', key = w, ent = e } end
    end
    local nk = {}
    for k in pairs(NAMES) do nk[#nk + 1] = k end
    table.sort(nk)
    for _, k in ipairs(nk) do
        local e = NAMES[k]
        if e.on and not skip[e] then aud.items[#aud.items + 1] = { kind = 'name', key = k, ent = e } end
    end
    aud.total = #aud.items
    AUTO.aud = aud
end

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

do
    local SNAP = {
        names = [==[
семьи	Gutierrez	3	1
аксессуары	Маска анонимуса	2	1
районы	Idlewood Pizza	1	1
транспорт	NRG 500	1	1
аксессуары	Проклятый Меч с Глазом	2	1
транспорт	Tractor	4	1
аксессуары	Аура черепов	3	1
транспорт	Rolls-Royce Phantom	1	1
купоны	Купон на прокачку навыков работы х1	2	1
транспорт	Rolls-Royce Wraith	1	1
купоны	Купон на зарплату на работах	1	1
аксессуары	Кибер-аура	6	1
аксессуары	Маска Дьявола	2	1
аксессуары	Крылья падшего ангела	2	1
костюмы	Снежный самурай	1	1
аксессуары	Полицейский на спину	2	1
транспорт	Cybertruck Zephyr	3	1
костюмы	Проклятый Бакс	4	1
транспорт	Toyota AE86	1	1
аксессуары	Огненная аура	4	1
купоны	Игровой опыт Х2 на 6ч	1	1
костюмы	Призрак женщина	2	1
транспорт	Mercedes-Benz VISION AVTR	2	1
костюмы	Ник валентай	1	1
транспорт	Skoda Octavia	5	1
купоны	Игровой опыт Х2 на 6ч.	1	1
аксессуары	Мраморное мясо	2	1
купоны	Зарплата Х2 на 3ч.	1	1
транспорт	Zeekr 001	1	1
аксессуары	Осколочные Крылья	1	1
транспорт	Audi TT RS	8	1
семьи	Miller Empire	6	1
транспорт	Acura NSX type S	1	1
транспорт	Volkswagen Beetl	2	1
аксессуары	Крылья ангела	4	1
транспорт	Peterbilt 379 Optimus Prime	31	1
транспорт	Cybertruck Zephur	2	1
аксессуары	Посох ведьмака	1	1
аксессуары	Тыковка	1	1
транспорт	Bentley Flying Spur	2	1
транспорт	Toyota Land Cruiser	8	1
транспорт	Mersedec-Benz и	1	1
аксессуары	Пояс верности	1	1
транспорт	Toyota Tundra	1	1
купоны	Зарплата во фракциях Х1.5 на 3ч	2	1
транспорт	Aston Martin DBS	2	1
купоны	Скидочный купон на покупку т/с 25	6	1
аксессуары	Фонарь душ	3	1
купоны	Купон на прокачку навыков стрельбы	1	1
купоны	Зарплата Х1.7 на 3ч	3	1
транспорт	Mercedes-Benz AMG GT	6	1
купоны	Зарплата во фракциях Х1.5 на 2ч	3	1
аксессуары	Очки ночного видения	5	1
купоны	Купон Игровой опыт х3 на 6ч	1	1
транспорт	Monster Truck	4	1
аксессуары	Факел в руку	2	1
костюмы	Эминем	2	1
костюмы	Паучья королева	7	1
аксессуары	Кока кола на спину	8	1
аксессуары	Снегопад над головой	1	1
марки	Audi	2	1
транспорт	Mercedes-Benz E-class VI W214	3	1
транспорт	Hell Truck	1	1
купоны	Купон на прокачку навыков работы х1.7	1	1
транспорт	Ford Exployer	5	1
аксессуары	Пила	1	1
аксессуары	Вертушка в руку	1	1
аксессуары	Пряничная голова на спину	2	1
аксессуары	Новогодний топор в руку	2	1
транспорт	VAZ 2107	1	1
транспорт	Cadillac Ecto-1	1	1
транспорт	Skoda Octavia A7	17	1
аксессуары	Огненная катана в руку	3	1
транспорт	Land Cruser 100	1	0
транспорт	Audi A80	2	1
костюмы	Спасательница	1	1
аксессуары	Золотая сумка Uber	1	1
костюмы	Крольчиха	1	1
аксессуары	посох некроманта	1	1
прочее	Орел и решка	5	1
транспорт	Toyota Camry V6	6	1
аксессуары	Котел на спину	1	1
костюмы	Бумажный дом	2	1
аксессуары	Катану проклятия	2	1
транспорт	Mercedes Maybach	1	1
аксессуары	Гитара на спину	1	1
аксессуары	Пальма на спину	1	1
костюмы	Спецназ	1	1
аксессуары	Щупальца из спины	1	1
аксессуары	НГ Базука	2	1
транспорт	Hyundai Veloster N	1	1
аксессуары	Голографическая аура	2	1
костюмы	Мумия	1	1
аксессуары	Маска Фредди	2	1
аксессуары	Доллар на спину	1	1
транспорт	Mercedes AMG GT	3	1
транспорт	Toyota	1	1
купоны	Игровой опыт Х3 на 6ч	1	1
аксессуары	Коса с лезвием из бумаги	1	1
л/т	Robinson R44	1	1
аксессуары	Лавовые крылья	1	1
аксессуары	Покемон на плечо	2	1
костюмы	Мистер улыбка	1	1
транспорт	Ferrari California	2	1
аксессуары	Скипетр	1	1
транспорт	Mercedes-Benz Unimog	1	1
костюмы	Смотритель пустоты	1	1
костюмы	Пеннивайз	2	1
костюмы	Скелетон	8	1
аксессуары	Крылья на спину	1	1
аксессуары	Сумка supreme	2	1
аксессуары	Коса смерти	2	1
транспорт	Ferrari	1	1
аксессуары	Рога Малефисенты	2	1
транспорт	Toyota Chaser 100	2	1
костюмы	Санта Клаус	1	1
транспорт	Land Rover Range Rover Long V	1	1
костюмы	Базз лайтер	2	1
купоны	Зарплата Х1.3 на 6ч	7	1
аксессуары	Миниган на спину	2	1
транспорт	Hovercar	3	1
транспорт	Spyder	27	1
купоны	Купон на зарплату во фракциях	1	1
купоны	Скидочный купон на покупку а/с 15%	1	1
транспорт	McLaren 650S	2	1
транспорт	BMW M5 F90	27	1
костюмы	Чумной доктор	3	1
транспорт	Mersedes-Benz AMG GT	1	1
транспорт	Volvo Polistar 2	1	1
купоны	Зарплата Х1.3 на 3ч	3	1
купоны	Купон на прокачку навыков работы х2	1	1
аксессуары	Бензопила на спину	2	1
семьи	Waynes Family	1	1
транспорт	HOT ROD	7	1
костюмы	Крик	1	1
аксессуары	Маску кицуне	2	1
костюмы	Кубик льда	1	1
аксессуары	Огненная аура под ногами	1	1
транспорт	VAZ 2107 Ultratank	1	1
транспорт	Nissan GTR	2	1
аксессуары	Терновый нимб	2	1
костюмы	Билли Айлиш	4	1
транспорт	Mercedes Benz CLS AMG	6	1
аксессуары	Рога оленя	1	1
костюмы	Капитан кларк	2	1
аксессуары	Авра покерных карт	2	1
транспорт	Mercedez Benz GLE	2	1
аксессуары	Сигара в рту	1	1
купоны	Скидочный купон на покупку т/с 15%	1	1
аксессуары	Катана Проклятий	1	1
]==],
        strays = [==[
експлорер	прода форд цена	1	1795555566	1
ковш	прода а м bmw с н з харак	1	1795530726	1
цена	куплю бюджет свободный	3	1795817266	1
los santos	опасн район гетто	3	1795475227	1
=и "Halloween"	продам а м hot rod и halloween цена	3	1795831465	1
тел		1	1795472042	1
лос сантос	опасн район гетто	3	1795475227	1
марки	продп авто hover	1	1795655093	1
банан	прода мерсе цена догов	1	1795622737	1
крузак	куплю а м тайот цена догов	1	1795472152	1
halloween	прода а м spyde с н з цена	1	1795531097	1
vip	особняк golden village	3	1795746185	1
билли	куплю к с бюдже свобо	3	1795560375	0
падшего	куплю а с крыль ангел будже свабо	1	1795628830	1
финка топ		3	1795658858	1
ваша	родам camry full	1	1795795467	1
=,		3	1795526067	1
epire	семья mille ищет дальн родст gps	4	1795548525	1
бар	ищу азартного игрока в орел и решка	3	1795817335	1
марка	куплю а м	3	1795472187	1
по типу формата	прода с к куплю	3	1795549258	1
типу	прода с к по yx xx цена	1	1795531779	1
финка	бизнес бар	3	1795656200	1
транспорт	sultan ft pt цена	3	1795801678	1
договор	цена	3	1795623059	1
лс	опасн район гетто	3	1795475227	1
топ	бизнес бар	3	1795656200	1
шкода	прода а м актав цена догов	1	1795527962	1
актавия	прода а м шкода цена догов	1	1795527962	1
типа	прода а с аура череп цена догов	1	1795530768	1
]==],
        trules = [==[
". (	" (			r	1
$.	$			r	1
ч."	ч"			r	1
Santos".	Santos.			r	1
GT.	GT".			r	1
по типу формата				r	1
"SPYDER HALLOWEEN"	"Spyder"			r	1
Epire"	Empire"			r	1
"Огненая	"Огненная			r	1
"Spydar"	"Spyder"			r	1
"Beliy"	Билли			r	1
и "Land-Cruiser".	Land Cruiser".			r	1
"Магазин 24/7" 	Магазин 24/7 			r	1
" [GPS	". [GPS		alhambra	r	1
хв 26	[HW26]			r	1
"Огненную катану	"Огненная катана			r	1
[HW] 26	[HW26]	hw,26		r	1
Cruiser" 100	Cruiser"			r	1
[PREMIUM]	[Premium]			r	1
[gps>	[GPS>			r	1
п/п "Alhambra"	п/п бар "Alhambra"			r	1
Семейный Дворец	семейный Дворец			r	1
"LSPD"" [PREMIUM].	[Premium].			r	1
"LSPD""				r	1
"Новагодний	"Новогодний			r	1
[FT/PT].	[FT-PT].			r	1
""Beliy"	"Билли			r	1
ft/pt	[FT-PT]	audi		r	1
г.san	г. San	подвальное,помещение,fierro,г.las,venturas		r	1
гетто	опасном районе			r	1
гле	а/м "Mercedez Benz GLE"			r	1
д.golder	д. Golden Village	особняк,village		r	1
дам	дом	эконом,класса,бизнес,комфорт,классе	особняк,дворец	r	1
ищу игрока в бар	Ищу азартного игрока в "Орел и решка"			r	1
к\с	к/с	паучья,королева,бюджет:свободный		r	1
класс бизнес-класса	бизнес класса			r	1
копа на спину	а/с "Полицейский на спину"			r	1
кс	к/с			r	1
куплю транспорт	Куплю а/м любой марки. Бюджет: свободный	куплю,транспорт	а/м	r	1
купоны	купон	зарплата,фракциях,опыт		r	1
н.з	н/з	формата		r	1
противника для игры	азартного игрока	кости,просьба,связаться		r	1
транспорт	покупку т/с	купон		r	1
г.Los	г. Los			r	1
г.Las	г. Las			r	1
Купи	Куплю			r	1
шкоду	а/м "Skoda Octavia"			r	1
"Tayota	"Toyota			r	1
семью любищую	дальних родственников. Просьба связаться			r	1
Куплю а/м "Spyder" [HW26] и "HOT ROD" и "Monster Truck". Бюджет: свободный	Куплю а/м "Spyder" и "HOT ROD" и "Monster Truck" [HW26]. Бюджет: свободный			r	1
]==],
    }


    local function split(line)
        local t = {}
        for f in (line .. '\t'):gmatch('(.-)\t') do t[#t + 1] = f end
        return t
    end
    local function fl(x)
        if type(flat) == 'function' then
            local ok, r = pcall(flat, x)
            if ok and type(r) == 'string' then return (r:gsub('[\t\r\n]', ' ')) end
        end
        if type(x) == 'table' then x = table.concat(x, ' ') end
        return ((tostring(x or '')):gsub('[\t\r\n]', ' '))
    end
    local function logSave()
        pcall(function()
            local f = r24OpenW(cfgPath('radio24_auditlog.txt'), 'wb')
            if not f then return end
            for _, l in ipairs(AUD.log) do f:write(u8(l), '\n') end
            f:close()
        end)
    end
    function auditLogLoad()
        AUD.log = {}
        pcall(function()
            local x = fileRead(cfgPath('radio24_auditlog.txt'))
            if not x then return end
            for l in x:gmatch('[^\r\n]+') do AUD.log[#AUD.log + 1] = u8:decode(l) end
        end)
    end
    local function lineOf(x)
        if x.kind == 'name' then
            return table.concat({ 'N', fl(x.e.cat), fl(x.e.name), tostring(x.e.n or 1), x.e.on and '1' or '0' }, '\t')
        elseif x.kind == 'stray' then
            return table.concat({ 'S', x.key, table.concat(x.e.ctx or {}, ' '), tostring(x.e.n or 1), x.e.on == false and '0' or '1' }, '\t')
        end
        local r = x.r
        return table.concat({ 'T', fl(r.find), fl(r.repl), fl(r.ctx), fl(r.neg), r.mode or 'r', r.on and '1' or '0' }, '\t')
    end
    local function applyLine(l)
        local t = split(l)
        if t[1] == 'N' and t[3] and t[3] ~= '' then
            local k = lo(t[3])
            if not NAMES[k] then NAMES[k] = { cat = t[2], name = t[3], n = tonumber(t[4]) or 1, on = t[5] ~= '0' }; return true end
        elseif t[1] == 'S' and t[2] and t[2] ~= '' then
            if not STRAY[t[2]] then
                local ctx = {}
                for st in (t[3] or ''):gmatch('%S+') do ctx[#ctx + 1] = st end
                STRAY[t[2]] = { ctx = ctx, n = tonumber(t[4]) or 1, time = os.time(), on = t[5] ~= '0', lit = (t[2]:sub(1, 1) == '=') or nil }
                return true
            end
        elseif t[1] == 'T' and t[2] and t[2] ~= '' then
            for _, r in ipairs(TX.rules) do
                if lo(r.find) == lo(t[2]) and r.repl == (t[3] or '') then return false end
            end
            local r = { find = t[2], repl = t[3] or '', ctx = t[4] or '', neg = t[5] or '', mode = (t[6] == 'v') and 'v' or 'r', on = t[7] ~= '0' }
            TX.prep(r)
            if r.cpat then TX.rules[#TX.rules + 1] = r; return true end
        end
        return false
    end
    local function mergeText(kind, text)
        local n = 0
        for line in (text or ''):gmatch('[^\r\n]+') do
            if kind == 'names' then
                local c, nm, cnt, on = line:match('^(.-)\t(.-)\t(%d*)\t?(%d?)$')
                if c and nm and nm ~= '' then
                    nm = u8:decode(nm)
                    local k = lo(nm)
                    if not NAMES[k] then
                        NAMES[k] = { cat = u8:decode(c), name = nm, n = tonumber(cnt) or 1, on = on ~= '0' }
                        n = n + 1
                    end
                end
            elseif kind == 'strays' then
                local w, c, cnt, tm, on = line:match('^(.-)\t(.-)\t(%d+)\t(%d*)\t?(%d?)$')
                if w and w ~= '' then
                    local kk = u8:decode(w)
                    if not STRAY[kk] then
                        local ctx = {}
                        for st in u8:decode(c):gmatch('%S+') do ctx[#ctx + 1] = st end
                        STRAY[kk] = { ctx = ctx, n = tonumber(cnt) or 1, time = tonumber(tm) or os.time(), on = on ~= '0',
                            lit = (kk:sub(1, 1) == '=') or nil }
                        n = n + 1
                    end
                end
            else
                local a, b, c, d, m, o = line:match('^(.-)\t(.-)\t(.-)\t(.-)\t(%a)\t(%d)')
                if a and a ~= '' then
                    a, b = u8:decode(a), u8:decode(b)
                    local have = false
                    for _, r in ipairs(TX.rules) do
                        if lo(r.find) == lo(a) and r.repl == b then have = true; break end
                    end
                    if not have then
                        local r = { find = a, repl = b, ctx = u8:decode(c), neg = u8:decode(d), mode = (m == 'v') and 'v' or 'r', on = o ~= '0' }
                        TX.prep(r)
                        if r.cpat then TX.rules[#TX.rules + 1] = r; n = n + 1 end
                    end
                end
            end
        end
        return n
    end

    function auditRestoreAll(silent)
        local bd = (UCFG and UCFG.dir or '') .. 'radio24_cfgbak\\'
        local files = { names = 'radio24_names.txt', strays = 'radio24_strays.txt', trules = 'radio24_trules.txt' }
        local cnt = { names = 0, strays = 0, trules = 0 }
        for _, kind in ipairs({ 'names', 'strays', 'trules' }) do
            cnt[kind] = mergeText(kind, SNAP[kind])
            local b = fileRead(bd .. files[kind] .. '.audit.bak')
            if b then cnt[kind] = cnt[kind] + mergeText(kind, b) end
        end
        if cnt.names > 0 then pcall(namesSave) end
        if cnt.strays > 0 then pcall(straySave) end
        if cnt.trules > 0 then pcall(TX.save) end
        if vehIndexReset then vehIndexReset() end
        AUTO.stale = true
        AUD.msg = T('Восстановлено: названий ') .. cnt.names .. T(', лишних слов ') .. cnt.strays .. T(', правок текста ') .. cnt.trules
        if not silent then say(AUD.msg, 0xFF66FF66) end
        return cnt
    end
    function auditRestoreOnce()
        local flag = cfgPath('radio24_restore.txt')
        if fileRead(flag) then return end
        local ok = pcall(auditRestoreAll, false)
        if ok then
            local f = r24OpenW(flag, 'wb')
            if f then f:write('r1\n'); f:close() end
        end
    end
    function auditUndo()
        local n = 0
        for _, l in ipairs(AUD.log) do if applyLine(l) then n = n + 1 end end
        AUD.log = {}
        logSave()
        if n > 0 then pcall(namesSave); pcall(straySave); pcall(TX.save) end
        if vehIndexReset then vehIndexReset() end
        AUTO.stale = true
        AUD.msg = T('Возвращено удалённого проверкой: ') .. n
        say(AUD.msg, 0xFF66FF66)
    end

    -- корпус: память + тесты, оценка как в /adtest ПОЛНЫЙ (варианты без памяти)
    local function corpusScores()
        local C, seen, sc = {}, {}, {}
        for _, e in pairs(MEM) do
            if e.orig and e.final and trim(e.orig) ~= '' and trim(e.final) ~= '' then
                local k = norm(e.orig)
                if not seen[k] then seen[k] = true; C[#C + 1] = { orig = e.orig, final = e.final } end
            end
        end
        if KB and KB.allTests then
            for _, t in ipairs(KB.allTests()) do
                local o, f = T(t.inp), T(t.exp)
                local k = norm(o)
                if not seen[k] then seen[k] = true; C[#C + 1] = { orig = o, final = f } end
            end
        end
        for i, c in ipairs(C) do
            local g = gotOf(c.orig)
            sc[i] = g and hcount(g, c.final) or 999
        end
        return C, sc
    end

    -- убрать записи; если после этого хоть одно объявление корпуса хуже - всё вернуть. Возвращает число убранных или nil, сколько стало хуже
    local function groupRemove(items)
        local saved = STRAYLOG
        STRAYLOG = {}
        local C, before = corpusScores()
        auditBackupOnce('radio24_names.txt'); auditBackupOnce('radio24_strays.txt'); auditBackupOnce('radio24_trules.txt')
        local removed = {}
        for _, it in ipairs(items) do
            if it.kind == 'name' then
                if NAMES[it.key] == it.ent then removed[#removed + 1] = { kind = 'name', key = it.key, e = it.ent, it = it }; NAMES[it.key] = nil end
            elseif it.kind == 'stray' then
                if STRAY[it.key] == it.ent then removed[#removed + 1] = { kind = 'stray', key = it.key, e = it.ent, it = it }; STRAY[it.key] = nil end
            else
                for j, r in ipairs(TX.rules) do
                    if r == it.rule then removed[#removed + 1] = { kind = 'tx', r = r, pos = j, it = it }; table.remove(TX.rules, j); break end
                end
            end
        end
        if vehIndexReset then vehIndexReset() end
        local worse = 0
        local ok, err = pcall(function()
            for i, c in ipairs(C) do
                local g = gotOf(c.orig)
                if (g and hcount(g, c.final) or 999) > before[i] then worse = worse + 1 end
            end
        end)
        if worse > 0 or not ok then
            for j = #removed, 1, -1 do
                local x = removed[j]
                if x.kind == 'name' then NAMES[x.key] = x.e
                elseif x.kind == 'stray' then STRAY[x.key] = x.e
                else table.insert(TX.rules, math.min(x.pos, #TX.rules + 1), x.r) end
            end
            if vehIndexReset then vehIndexReset() end
            STRAYLOG = saved
            return nil, ok and worse or -1
        end
        STRAYLOG = saved
        local hN, hS, hT = false, false, false
        for _, x in ipairs(removed) do
            AUD.log[#AUD.log + 1] = lineOf(x)
            if x.kind == 'name' then hN = true elseif x.kind == 'stray' then hS = true else hT = true end
        end
        if hN then pcall(namesSave) end
        if hS then pcall(straySave) end
        if hT then pcall(TX.save) end
        logSave()
        AUTO.stale = true
        return removed
    end

    function autoAuditRemove(it)
        local rem, worse = groupRemove({ it })
        if not rem then
            say(T('Не убрано: стало бы хуже объявлений в тестах и памяти: ') .. tostring(worse) .. T('. Ничего не изменено.'), 0xFFFF6666)
            return false
        end
        return #rem > 0
    end

    -- убрать всё из списка (junk, harm, noop) одной проверяемой пачкой; названия из "ничего не меняет" не удаляются никогда
    function autoAuditRemoveAll(cat)
        local aud = AUTO.aud
        if not aud or not aud.res[cat] then return 0, 0 end
        local lst, cand, skipped = aud.res[cat], {}, 0
        for _, it in ipairs(lst) do
            if cat == 'noop' and it.kind == 'name' then skipped = skipped + 1 else cand[#cand + 1] = it end
        end
        if #cand == 0 then return 0, skipped end
        local rem, worse = groupRemove(cand)
        if not rem then
            say(T('Пачка не убрана: стало бы хуже объявлений: ') .. tostring(worse) .. T('. Убирай по одной.'), 0xFFFF6666)
            return 0, #lst
        end
        local gone = {}
        for _, x in ipairs(rem) do gone[x.it] = true end
        for i = #lst, 1, -1 do if gone[lst[i]] then table.remove(lst, i) end end
        return #rem, skipped + (#cand - #rem)
    end
end

-- v7.34: любое сохранение правил / лишних слов / названий помечает "Предложения" на пересчёт
-- (раньше исправленное объявление висело в списке, пока не нажмёшь "Пересчитать")
do
    local function mark() if not AUTO.computing then AUTO.stale = true end end
    if type(straySave) == 'function' then local o = straySave; straySave = function(...) local a, b = o(...); mark(); return a, b end end
    if type(namesSave) == 'function' then local o = namesSave; namesSave = function(...) local a, b = o(...); mark(); return a, b end end
    if TX and type(TX.save) == 'function' then local o = TX.save; TX.save = function(...) local a, b = o(...); mark(); return a, b end end
end
