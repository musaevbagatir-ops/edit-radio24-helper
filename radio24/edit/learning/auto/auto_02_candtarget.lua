-- radio24/edit/learning/auto/auto_02_candtarget.lua: часть 2 из 7 файла edit/learning/auto. функции: candTarget. Общее окружение модулей, см. radio24_helper.lua
local hcount, applyRule, dist, coreOf, typoIndex, typoWord = AUTOX.hcount, AUTOX.applyRule, AUTOX.dist, AUTOX.coreOf, AUTOX.typoIndex, AUTOX.typoWord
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


AUTOX.gotOf = gotOf
AUTOX.collectPairs = collectPairs
AUTOX.evalFull = evalFull
AUTOX.evalOn = evalOn
AUTOX.tryContext = tryContext
AUTOX.haveRule = haveRule
AUTOX.haveStray = haveStray
AUTOX.candPhrase = candPhrase
AUTOX.wordsKey = wordsKey
AUTOX.nameInfo = nameInfo
