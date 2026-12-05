-- radio24/edit/learning/auto/auto_01_autosave.lua: часть 1 из 7 файла edit/learning/auto. функции: autoSave, autoLoad. Общее окружение модулей, см. radio24_helper.lua
-- Локальные, нужные соседним частям, передаются через таблицу AUTOX (в конце части экспорт, в начале следующих - повторное объявление).
AUTOX = {}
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


AUTOX.norm2 = norm2
AUTOX.toks = toks
AUTOX.hunks = hunks
AUTOX.hcount = hcount
AUTOX.applyRule = applyRule
AUTOX.candKey = candKey
AUTOX.fileRead = fileRead
AUTOX.hunkCand = hunkCand
AUTOX.lev1pos = lev1pos
AUTOX.dist = dist
AUTOX.coreOf = coreOf
AUTOX.typoIndex = typoIndex
AUTOX.typoWord = typoWord
