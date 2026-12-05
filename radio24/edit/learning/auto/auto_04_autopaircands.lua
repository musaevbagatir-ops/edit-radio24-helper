-- radio24/edit/learning/auto/auto_04_autopaircands.lua: часть 4 из 7 файла edit/learning/auto. функции: autoPairCands, autoEval, autoAuditStart. Общее окружение модулей, см. radio24_helper.lua
local norm2, toks, hunks, hcount, candKey, hunkCand, lev1pos, coreOf, gotOf, collectPairs, evalOn, nameInfo = AUTOX.norm2, AUTOX.toks, AUTOX.hunks, AUTOX.hcount, AUTOX.candKey, AUTOX.hunkCand, AUTOX.lev1pos, AUTOX.coreOf, AUTOX.gotOf, AUTOX.collectPairs, AUTOX.evalOn, AUTOX.nameInfo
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


AUTOX.auditEval = auditEval
AUTOX.auditLabel = auditLabel
