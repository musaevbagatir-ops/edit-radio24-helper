-- radio24/edit/processing/variants/variants_04_family_recheck.lua: часть 4 из 6 файла edit/processing/variants. семья (familyFix) и перепроверка после удаления слов (recheckClean). Общее окружение модулей, см. radio24_helper.lua
-- familyFix: семья - всегда «Семья "Название" ищет дальних родственников», дальше как написал игрок (Мы у дома "N", GPS, [скобки])
function familyFix(text, ad)
    local low = lo(text)
    local fam, key = T('семья'), T('ищет дальних родственников')
    if low:sub(1, #fam) ~= fam or low:find(key, 1, true) then return text, false end
    local head, rest
    local a, b = text:find('^%S+%s+"[^"]+"')
    if a then
        head, rest = text:sub(1, b), trim(text:sub(b + 1))
    else
        local vpos
        for _, v in ipairs({ 'ждет', 'ждёт', 'ждем', 'ждём', 'ищет', 'ищем', 'приглаша', 'набира', 'мы у ', 'gps', '[' }) do
            local p = low:find(T(v), #fam + 2, true)
            if p and (not vpos or p < vpos) then vpos = p end
        end
        if not vpos then return text, false end
        local name = trim(text:sub(#fam + 1, vpos - 1))
        if name == '' or name:find('["%[]') or select(2, name:gsub('%S+', '')) > 5 then return text, false end
        head, rest = text:sub(1, #fam) .. ' "' .. name .. '"', trim(text:sub(vpos))
    end
    local lr = lo(rest)
    local tail
    local mu = lr:find(T('мы у '), 1, true)
    local gp = lr:find('gps', 1, true)
    local br = rest:find('[', 1, true)
    local num = lr:match(T('дом') .. '[\224-\255]*%s*[#\185]?%s*"?(%d+)"?')
    local extra
    if gp then extra = trim(rest:sub(gp)) elseif br then extra = trim(rest:sub(br)) end
    if mu then
        tail = trim(rest:sub(mu))
        if not tail:find('"', 1, true) then
            tail = tail:gsub('(' .. T('дом') .. '[\224-\255]*)%s+[#\185]?(%d+)', '%1 "%2"')
        end
    elseif num then
        tail = T('Мы у дома') .. ' "' .. num .. '"'
        if extra and extra ~= '' then tail = tail .. '. ' .. extra end
    elseif extra and extra ~= '' then
        tail = extra
    else
        local FW = {}
        for _, w in ipairs({ 'ждет', 'ждёт', 'ждем', 'ждём', 'вас', 'всех', 'ищет', 'ищем', 'приглашает', 'приглашаем', 'нас', 'к', 'себе' }) do FW[T(w)] = true end
        local r2 = rest
        while true do
            local tk = r2:match('^(%S+)')
            if tk and FW[(lo(tk):gsub('%p+$', ''))] then r2 = trim(r2:sub(#tk + 1)) else break end
        end
        if r2 ~= '' then tail = r2 end
    end
    if tail then
        tail = trim((tail:gsub('[%s%.,;]+$', '')))
        if tail ~= '' then tail = up(tail:sub(1, 1)) .. tail:sub(2) end
    end
    return head .. ' ' .. key .. ((tail and tail ~= '') and ('. ' .. tail) or ''), true
end

-- recheckClean: после удаления лишних слов результат ПРО прогоняем через разбор ещё раз
-- (название могло не опознаться из-за хвоста: "кс пинивайс ... есть еще много кс и ас"). Возвращает новый текст или nil
function recheckClean(c)
    local oldCtx = CTXHAVE
    local ok, t = pcall(fixText, c)
    CTXHAVE = oldCtx
    if not ok or type(t) ~= 'string' or t == '' or t == c then return nil end
    for _, fn in ipairs({ catPrefFix, andFix, caseFix }) do
        local ok2, r = pcall(fn, t)
        if ok2 and type(r) == 'string' and r ~= '' then t = r end
    end
    if t == c then return nil end
    if lo(c:match('^%S+') or '') ~= lo(t:match('^%S+') or '') then return nil end          -- сделка не должна смениться
    local lc, lt = lo(c), lo(t)
    for _, lab in ipairs(STRAY_LW) do                                                        -- Цена:/Бюджет: сохраняются
        if (lc:find(lab .. ':', 1, true) ~= nil) ~= (lt:find(lab .. ':', 1, true) ~= nil) then return nil end
    end
    local _, q1 = c:gsub('"', '')
    local _, q2 = t:gsub('"', '')
    if q2 < q1 or #t < #c * 0.6 then return nil end                                          -- кавычки/текст не теряем
    return t
end
-- ===== ПОРЯДОК ОБЪЯВЛЕНИЯ / РЕГИСТР / "И" МЕЖДУ НАЗВАНИЯМИ (конец) =====

---------------------------------------------------------------------
-- АНАЛИЗАТОРЫ ГОТОВОГО ТЕКСТА (вызываются из buildVariants после всех правок)
---------------------------------------------------------------------
-- quoteTagFix: названия и тэги. "Event [HW26]" -> [HW26]; monster HW 2026 -> "Monster truck" [HW26]
function quoteTagFix(text, ad)
    do                                                -- пробел перед открывающей кавычкой: магазин"Lays." -> магазин "Lays."
        local _, nq = text:gsub('"', '')
        if nq > 0 and nq % 2 == 0 then
            local o, inQ = {}, false
            for i = 1, #text do
                local ch = text:sub(i, i)
                if ch == '"' then
                    if not inQ and i > 1 and text:sub(i - 1, i - 1):match('[%w\192-\255\168\184]') then o[#o + 1] = ' ' end
                    inQ = not inQ
                end
                o[#o + 1] = ch
            end
            text = table.concat(o)
        end
    end
    do                                                -- "[NY25 // vinil cola]": всё после // внутри скобки лишнее
        local tg, extra = tostring(ad or ''):match('%[%s*([%a]+%d+)%s*//%s*([^%]]-)%s*%]')
        if tg and extra and extra ~= '' then
            local lt = lo(text)
            local p = lt:find('//', 1, true)
            if p then
                local _, q2 = lt:find(lo(extra), p, true)
                if q2 then
                    local e = q2
                    if text:sub(e + 1, e + 1) == '"' then e = e + 1 end
                    local s0 = p
                    while s0 > 1 and text:sub(s0 - 1, s0 - 1) == ' ' do s0 = s0 - 1 end
                    text = text:sub(1, s0 - 1) .. text:sub(e + 1)
                end
            end
        end
    end
    -- один и тот же тэг у двух названий ("A"[HW26] и "B"[HW26]): возвращаем тэг второму
    local seen, twice = {}, nil
    for t in tostring(ad or ''):gmatch('%[%s*([%a]+%d+)%s*%]') do
        t = t:upper()
        if seen[t] then twice = t end
        seen[t] = true
    end
    if twice and select(2, text:gsub('%[' .. twice .. '%]', '')) == 1 then
        local a, b = text:find('%[' .. twice .. '%] ' .. T('и') .. ' "[^"]+"')
        if b and not text:sub(b + 1):match('^%s*%[') then text = text:sub(1, b) .. ' [' .. twice .. ']' .. text:sub(b + 1) end
    end
    text = text:gsub('"([^"%[%]]-)%s*(%[[^%]"]+%])"', function(word, tag)
        local w = lo(trim(word))
        if w == 'event' or w == T('ивент') then return tag end
    end)
    local a, b, yy = lo(text):find('monster%s+hw%s*%-?%s*(%d+)')
    if a and (#yy == 2 or #yy == 4) and select(2, text:sub(1, a - 1):gsub('"', '')) % 2 == 0 then
        text = text:sub(1, a - 1) .. '"Monster truck" [HW' .. yy:sub(-2) .. ']' .. text:sub(b + 1)
    end
    for _ = 1, 3 do                                   -- [tune: диски и "dollar"] -> [tune: диски]
        text = text:gsub('(%[[Tt][Uu][Nn][Ee]:[^%]]-)%s+' .. T('и') .. '%s+"[^"]*"(%])', '%1%2')
    end
    text = text:gsub('"%.%s*(%[([%a%-/]+)%d*[^%]]*%])', function(all, nm)   -- "Bullet".[NY22] -> "Bullet" [NY22] (GPS с точкой не трогаем)
        if nm:upper():find('^GPS') then return nil end
        return '" ' .. all
    end)
    if lo(ad or ''):find('%f[%w]bp%f[%W]') then       -- ... и "Bp" -> [BP], если Bp был в исходнике
        text = text:gsub('%s+' .. T('и') .. '%s+"(%a%a)"', function(w)
            if w:upper() == 'BP' then return ' [BP]' end
        end)
    end
    return text
end

-- dupFix: случайные повторы вне кавычек и двойные скобки. Повтор, который есть в исходнике, не трогаем
function dupFix(text, ad)
    text = text:gsub('%[%[+', '['):gsub('%]%]+', ']')
    local twice = T('любой марки')
    text = text:gsub(twice .. '%s+' .. twice, twice)
    local src = ' ' .. lo(ad or ''):gsub('%s+', ' ') .. ' '
    local out, prev, q = {}, nil, 0
    for w in text:gmatch('%S+') do
        local key = lo(w)
        local dup = q % 2 == 0 and prev == key and #key >= 3 and key:match('^[\224-\255]+$')
            and not src:find(key .. ' ' .. key, 1, true)
        if not dup then out[#out + 1] = w end
        prev = key
        q = q + select(2, w:gsub('"', ''))
    end
    return table.concat(out, ' ')
end

-- sloganAd: рекламный слоган (есть [GPS] и "!" или "?", это не купля-продажа, не семья и не набор).
-- Такое объявление не переписываем: возвращаем исходник. Запрещённое только отмечается в заметках (WARN)
function sloganAd(ad)
    local s = trim((stripColors(ad or ''):gsub('%s+', ' ')))
    local l = lo(s)
    if not l:find('%[%s*gps') or not l:find('[!%?]') then return nil end
    for _, w in ipairs({ 'прод', 'купл', 'купи', 'сдам', 'сдаю', 'арендую', 'обмен', 'меняю', 'ищу', 'семь', 'собес', 'набор' }) do
        if l:sub(1, #T(w)) == T(w) then return nil end
    end
    if l:find(T('собеседован'), 1, true) then return nil end
    return s
end

-- interviewAd: собеседование по активному контракту организации ->
-- «Проходит собеседование в <тип> "Название". [GPS>x>y]»
function interviewAd(ad)
    local l = lo(trim(stripColors(ad or '')))
    local starts = false
    for _, w in ipairs({ 'собес', 'проходит собес', 'идет собес', 'идёт собес' }) do
        if l:sub(1, #T(w)) == T(w) then starts = true end
    end
    if not starts or not ctrCheck then return nil end
    local res = ctrCheck(ad)
    if not res or #res.matches ~= 1 then return nil end
    local c = res.matches[1]
    local nm = ctrOrgName(c.title)
    local kind = trim((c.title:gsub('".-"', '')))
    if not nm or kind == '' or not c.title:find('"', 1, true) or lo(kind):find(T('семь'), 1, true) then return nil end
    kind = kind:gsub('[\192-\223\168]', function(ch) return lo(ch) end)
    kind = kind:gsub(T('ия') .. '$', T('ию'))
    local x, y = l:match('gps%D-(%d+)%s*[>%-%s]%s*(%d+)')
    if not x then x, y = l:match(T('гпс') .. '%D-(%d+)%s*[>%-%s]%s*(%d+)') end
    if not x then x, y = c.loc:match('^%[?(%d+)%s*>%s*(%d+)%]?$') end
    local text = T('Проходит собеседование в ') .. kind .. ' "' .. nm .. '"'
    if x then text = text .. '. [GPS>' .. x .. '>' .. y .. ']' end
    return text
end
