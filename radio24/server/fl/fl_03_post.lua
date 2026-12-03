-- radio24/server/fl/fl_03_post.lua: профиль Флориды (02): постобработка итогового текста (FLX.post), обёртки fixText/buildVariants, заливка старых исходников как тестов. Только при R24_SERVER == 'fl'.
if R24_SERVER ~= 'fl' then return end
FLX = FLX or {}

local function rep(text, from, to)
    local out, pos = {}, 1
    while true do
        local a, b = text:find(from, pos, true)
        if not a then break end
        out[#out + 1] = text:sub(pos, a - 1); out[#out + 1] = to; pos = b + 1
    end
    out[#out + 1] = text:sub(pos)
    return table.concat(out)
end
local function repI(text, from, to)
    local lt, lf = lo(text), lo(from)
    local out, pos = {}, 1
    while true do
        local a, b = lt:find(lf, pos, true)
        if not a then break end
        out[#out + 1] = text:sub(pos, a - 1); out[#out + 1] = to; pos = b + 1
    end
    out[#out + 1] = text:sub(pos)
    return table.concat(out)
end
local function hasWord(ad, stem)
    local l = ' ' .. (lo(tostring(ad or '')):gsub('%p', ' ')) .. ' '
    return l:find(' ' .. stem, 1, true) ~= nil
end

-- ===== v7.28: помощники для разбора /adtest 02 =====
local function beforePrice(t, ins)
    local lt = lo(t)
    local a1 = lt:find('. ' .. T('цена'), 1, true)
    local a2 = lt:find('. ' .. T('бюджет'), 1, true)
    local at = (a1 and a2 and math.min(a1, a2)) or a1 or a2
    if at then return t:sub(1, at - 1) .. ins .. t:sub(at) end
    return t .. ins
end
-- "акс а/с" -> "а/с", "кс к/с" -> "к/с"
local function akFix(t)
    local t2 = ' ' .. t
    for _, p in ipairs({ { 'акс а/с', 'а/с' }, { 'кс к/с', 'к/с' } }) do
        t2 = repI(t2, ' ' .. T(p[1]), ' ' .. T(p[2]))
    end
    return t2:sub(2)
end
-- многословное название марки без а/м: Продам "BMW M5 E60" -> Продам а/м "BMW M5 E60"
local BRD = {}
for _, b in ipairs({ 'toyota', 'honda', 'bmw', 'mercedes', 'audi', 'ferrari', 'ford', 'nissan', 'porsche', 'chevrolet', 'dodge',
    'mazda', 'subaru', 'lexus', 'bentley', 'tesla', 'lamborghini', 'volvo', 'rolls-royce' }) do BRD[b] = true end
local function brandFix(t)
    local lt = lo(t)
    for _, v in ipairs({ 'продам', 'куплю', 'обменяю', 'меняю', 'сдам' }) do
        local a, b = lt:find(T(v) .. ' "', 1, true)
        if a then
            local nm = t:match('^"([^"]+)"', b)
            local w = nm and lo(nm):match('^[%w%-]+')
            if w and BRD[w] and nm:find('%s') then return t:sub(1, b - 1) .. T('а/м') .. ' ' .. t:sub(b) end
        end
    end
    return t
end
-- числа с "баксов/долларов" -> "300$"
local function moneyUnits(ad)
    local la = lo(ad)
    if #la ~= #ad then return ad end
    for _, u in ipairs({ 'баксов', 'бакса', 'бакс', 'долларов', 'доллара', 'доллар' }) do
        local tu, pos = T(u), 1
        while true do
            local a, b, num = la:find('(%d[%d%.,]*)%s*' .. tu, pos)
            if not a then break end
            local nc = la:sub(b + 1, b + 1)
            if nc ~= '' and isLetter(nc) then pos = b + 1
            else
                local r = num .. '$'
                ad = ad:sub(1, a - 1) .. r .. ad:sub(b + 1)
                la = la:sub(1, a - 1) .. r .. la:sub(b + 1)
                pos = a + #r
            end
        end
    end
    return ad
end
-- латиница вместо русского глагола: prodam / kuplyu ...
local TLV = {}
for k, v in pairs({ prodam = 'продам', prodayu = 'продаю', kuplyu = 'куплю', kuplu = 'куплю', obmenyayu = 'обменяю',
    menyayu = 'меняю', sdam = 'сдам', sdayu = 'сдаю' }) do TLV[k] = T(v) end
-- "Ищу Евгения Джокина" -> "Ищу Evgeny Jokin" (мужские имена в винительном падеже -> именительный -> латиница)
local NM = {}
for _, n in ipairs({ 'Евгений', 'Дмитрий', 'Андрей', 'Алексей', 'Сергей', 'Николай', 'Игорь', 'Артём', 'Иван', 'Максим',
    'Александр', 'Владимир', 'Михаил', 'Виктор', 'Антон', 'Олег', 'Роман', 'Денис', 'Павел', 'Кирилл', 'Георгий', 'Василий',
    'Вадим', 'Руслан', 'Тимур', 'Даниил', 'Егор', 'Степан', 'Григорий', 'Матвей', 'Юрий', 'Константин' }) do
    local nom = T(n)
    NM[lo(nom)] = nom
    local last, stem = nom:sub(-1), nom:sub(1, -2)
    local acc
    if last == T('й') or last == T('ь') then acc = stem .. T('я') else acc = nom .. T('а') end
    NM[lo(acc)] = nom
end
local SUR = {}
for _, p in ipairs({ { 'ского', 'ский' }, { 'цкого', 'цкий' }, { 'ина', 'ин' }, { 'ова', 'ов' }, { 'ева', 'ев' }, { 'ёва', 'ёв' }, { 'ына', 'ын' } }) do
    SUR[#SUR + 1] = { T(p[1]), T(p[2]) }
end
local TRM = {}
for k, v in pairs({ ['а'] = 'a', ['б'] = 'b', ['в'] = 'v', ['г'] = 'g', ['д'] = 'd', ['е'] = 'e', ['ё'] = 'e', ['ж'] = 'zh', ['з'] = 'z',
    ['и'] = 'i', ['й'] = 'y', ['к'] = 'k', ['л'] = 'l', ['м'] = 'm', ['н'] = 'n', ['о'] = 'o', ['п'] = 'p', ['р'] = 'r', ['с'] = 's',
    ['т'] = 't', ['у'] = 'u', ['ф'] = 'f', ['х'] = 'kh', ['ц'] = 'ts', ['ч'] = 'ch', ['ш'] = 'sh', ['щ'] = 'sch', ['ъ'] = '',
    ['ы'] = 'y', ['ь'] = '', ['э'] = 'e', ['ю'] = 'yu', ['я'] = 'ya' }) do TRM[T(k)] = v end
local function translit(w)
    local l = lo(w)
    local out, i, n = {}, 1, #l
    while i <= n do
        local c, c2 = l:sub(i, i), l:sub(i, i + 1)
        if c2 == T('дж') then out[#out + 1] = 'j'; i = i + 2
        elseif i == n - 1 and c2 == T('ий') then out[#out + 1] = 'y'; i = i + 2
        elseif i == n - 1 and c2 == T('ей') then out[#out + 1] = 'ey'; i = i + 2
        elseif i == n - 1 and c2 == T('ай') then out[#out + 1] = 'ay'; i = i + 2
        elseif i == n - 1 and c2 == T('ой') then out[#out + 1] = 'oy'; i = i + 2
        else out[#out + 1] = TRM[c] or c; i = i + 1 end
    end
    local r = table.concat(out)
    return r:sub(1, 1):upper() .. r:sub(2)
end
local function nameFix(ad)
    local a1, w1, w2 = ad:match('^%s*(%S+)%s+(%S+)%s+(%S+)[%s%.]*$')
    if not a1 or lo(a1) ~= T('ищу') then return ad end
    w1 = (w1:gsub('[%.,;!]+$', '')); w2 = (w2:gsub('[%.,;!]+$', ''))
    local nom = NM[lo(w1)]
    if not nom then return ad end
    if not w1:match('^[\192-\255\168\184][\224-\255\184]*$') or not w2:match('^[\192-\255\168\184][\224-\255\184]+$') then return ad end
    local sur = w2
    if lo(w1) ~= lo(nom) then   -- имя в винительном падеже: фамилия тоже
        local ls = lo(sur)
        for _, p in ipairs(SUR) do
            if #ls > #p[1] and ls:sub(-#p[1]) == p[1] then sur = sur:sub(1, #sur - #p[1]) .. p[2]; break end
        end
    end
    return a1 .. ' ' .. translit(nom) .. ' ' .. translit(sur)
end
function FLX.pre(ad)
    if type(ad) ~= 'string' or ad == '' then return ad end
    local a = ad
    local first = a:match('^%s*(%a+)')
    local tl = first and TLV[lo(first)]
    if tl then a = (a:gsub('^(%s*)%a+', '%1' .. tl, 1)) end
    a = repI(a, T('с торгом'), T('торг'))
    a = (a:gsub('!+', ' '))
    a = moneyUnits(a)
    a = nameFix(a)
    if FLX.pre2 then local okq, r = pcall(FLX.pre2, a); if okq and type(r) == 'string' and r ~= '' then a = r end end
    return a
end

-- транспорт: а/м марки: "A", "B"; разные типы - т/с типа: "A", "B"
local VAB = {}
for _, a in ipairs({ 'а/м', 'м/ц', 'л/д', 'в/т', 'в/с', 'а/д', 'т/с' }) do VAB[#VAB + 1] = T(a) end
local KWS = {}
for _, a in ipairs({ 'марки', 'типа', 'формата' }) do KWS[T(a)] = true end
local function abAt(text, p)
    if p > 1 and not text:sub(p - 1, p - 1):match('[%s%(]') then return nil end
    for _, ab in ipairs(VAB) do
        if text:sub(p, p + #ab - 1) == ab and text:sub(p + #ab, p + #ab) == ' ' then return ab end
    end
    return nil
end
local function readName(text, p)
    local q, kw = p, nil
    while text:sub(q, q) == ' ' do q = q + 1 end
    local w = text:match('^([^%s"]+)', q)
    if w then
        local c = lo((w:gsub(':$', '')))
        if KWS[c] then kw = c; q = q + #w; while text:sub(q, q) == ' ' do q = q + 1 end else return nil end
    end
    local nm = text:match('^"([^"]+)"', q)
    if not nm then return nil end
    return nm, q + #nm + 2, kw
end
local function vehFix(text)
    local out, i, n = {}, 1, #text
    while i <= n do
        local best, bab
        local p = i
        while p <= n do
            local ab = abAt(text, p)
            if ab then best, bab = p, ab; break end
            p = p + 1
        end
        if not best then out[#out + 1] = text:sub(i); break end
        local nm, q, kw1 = readName(text, best + #bab)
        if not nm then
            out[#out + 1] = text:sub(i, best + #bab - 1); i = best + #bab
        else
            local names, abs, nab, pos = { nm }, { [bab] = true }, 1, q
            while true do
                local s = text:sub(pos)
                local m = s:match('^%s*,%s*') or s:match('^%s+' .. T('и') .. '%s+')
                if not m then break end
                local r = pos + #m
                local ab2 = abAt(text, r)
                local nm2, q2
                if ab2 then nm2, q2 = readName(text, r + #ab2)
                elseif text:sub(r, r) == '"' then nm2, q2 = readName(text, r) end
                if not nm2 then break end
                names[#names + 1] = nm2
                if ab2 and not abs[ab2] then abs[ab2] = true; nab = nab + 1 end
                pos = q2
            end
            local pre
            if nab > 1 then pre = T('т/с типа: ')
            else pre = bab .. ' ' .. ((kw1 == T('типа')) and T('типа: ') or T('марки: ')) end
            local quoted = {}
            for _, x in ipairs(names) do quoted[#quoted + 1] = '"' .. x .. '"' end
            out[#out + 1] = text:sub(i, best - 1) .. pre .. table.concat(quoted, ', ')
            i = pos
        end
    end
    return table.concat(out)
end

local BT = {}
for _, w in ipairs({ 'азс', 'закусочная', 'клуб', 'бар', 'казино', 'мастерская', 'автосалон', 'ресторан', 'кафе', 'пиццерия', 'банк', 'тюнинг' }) do BT[T(w)] = true end
local function bizFix(t)
    local lt = lo(t)
    local a, b = lt:find(T('п/п '), 1, true)
    if not a then return t end
    if t:sub(b + 1, b + 1) == '"' then return t:sub(1, b) .. T('типа: ') .. t:sub(b + 1) end
    local rest = lt:sub(b + 1)
    local s = T('магазин 24/7')
    if rest:sub(1, #s) == s then return t:sub(1, b) .. T('типа: "24/7"') .. t:sub(b + #s + 1) end
    if rest:sub(1, 4) == '24/7' and rest:sub(6, 6) ~= '"' then return t:sub(1, b) .. T('типа: "24/7"') .. t:sub(b + 5) end
    local tok = rest:match('^(%S+)')
    if tok then
        local core = (tok:gsub('[%.,;:!%?]+$', ''))
        if BT[core] then return t:sub(1, b) .. T('типа: "') .. t:sub(b + 1, b + #core) .. '"' .. t:sub(b + #core + 1) end
    end
    return t
end

function FLX.post(text, ad)
    if type(text) ~= 'string' or text == '' then return text end
    local t = (text:gsub('%[%]%s*', ''))
    t = brandFix(t)
    t = vehFix(t)
    t = akFix(t)
    t = t:gsub('%[FT[%s%-/|]*PT%]', '[FT | PT]')
    t = t:gsub('"' .. T('класса') .. ' "([^"]+)""', function(n) return T('класса') .. ' "' .. up(n:sub(1, 1)) .. n:sub(2) .. '"' end)
    -- v7.33: без закрывающей кавычки: дом "класса "бизнес" -> дом класса "Бизнес" (цена/слова между «дом» и «бизнес класс»)
    t = t:gsub('"' .. T('класса') .. ' "([^"]+)"', function(n) return T('класса') .. ' "' .. up(n:sub(1, 1)) .. n:sub(2) .. '"' end)
    -- дом: класс в кавычках
    for _, c in ipairs({ { 'эконом-класса', 'Эконом' }, { 'бизнес-класса', 'Бизнес' }, { 'комфорт-класса', 'Комфорт' },
        { 'комфорт класса', 'Комфорт' }, { 'эконом класса', 'Эконом' }, { 'бизнес класса', 'Бизнес' } }) do
        t = repI(t, T(c[1]), T('класса "' .. c[2] .. '"'))
    end
    do   -- особняк = дом класса "Особняк"
        local lt, k = lo(t), T('особняк')
        -- v7.33: VIP-"Особняк" остаётся как есть (не превращаем в VIP-дом класса)
        local isVipQ = lt:find('vip%-"' .. k .. '"') or lt:find('vip "' .. k .. '"')
        if not lt:find(T('класса "особняк"'), 1, true) and not isVipQ then
            local a, b = lt:find(T('дом ') .. k, 1, true)
            local qa, qb = lt:find('"' .. k .. '"', 1, true)
            if not a and qa then
                local pre = t:sub(1, qa - 1)
                if lo(pre):sub(-#T('дом ')) == T('дом ') then pre = pre:sub(1, #pre - #T('дом ')) end
                t = pre .. T('дом класса "Особняк"') .. t:sub(qb + 1)
            elseif a then t = t:sub(1, a - 1) .. T('дом класса "Особняк"') .. t:sub(b + 1)
            else
                a, b = lt:find(' ' .. k, 1, true)
                if a then
                    local nc = t:sub(b + 1, b + 1)
                    if nc == '' or not isLetter(nc) then t = t:sub(1, a - 1) .. T(' дом класса "Особняк"') .. t:sub(b + 1) end
                end
            end
        end
    end
    do   -- номер дома: после места, перед ценой: "номер 63"
        local a, b, num = t:find(T('с номером') .. ' "(%d+)"')
        if not a and not t:find(T('н/з'), 1, true) then a, b, num = t:find(' ' .. T('номер') .. ' (%d+)') end
        if a and (t:find(T('дом'), 1, true) or lo(t):find(T('особняк'), 1, true) or lo(t):find(T('дворец'), 1, true)) then
            t = (t:sub(1, a - 1):gsub('%s+$', '')) .. t:sub(b + 1)
            local lt = lo(t)
            local a1 = lt:find('. ' .. T('цена'), 1, true)
            local a2 = lt:find('. ' .. T('бюджет'), 1, true)
            local at = (a1 and a2 and math.min(a1, a2)) or a1 or a2
            local ins = ' ' .. T('номер') .. ' ' .. num
            if at then t = t:sub(1, at - 1) .. ins .. t:sub(at) else t = t .. ins end
        end
    end
    t = t:gsub('(' .. T('дом') .. ')%. (' .. T('в любой точке') .. ')', '%1 %2')   -- v7.33: "Куплю дом. в любой точке" -> без точки после «дом»
    t = rep(t, T('дом любого класса в любой точке штата'), T('дом в любой точке нашего штата'))
    t = rep(t, T('любое п/п в любой точке штата'), T('п/п любого типа в любой точке штата'))
    t = rep(t, T('дом в любой точке штата'), T('дом в любой точке нашего штата'))
    if not lo(t):find(T('любой п/п'), 1, true) then   -- v7.33: «любой п/п в любой точке» не превращаем в «любой п/п любого типа»
        t = rep(t, T('п/п в любой точке штата'), T('п/п любого типа в любой точке штата'))
    end
    if lo(t):find(T('в любой точке'), 1, true) then
        t = repI(t, T('. в любом месте'), ''); t = repI(t, T(' в любом месте'), '')
    end
    t = rep(t, T('евроремонтом'), T('Евро-ремонтом'))
    t = repI(t, T('евро-ремонтом'), T('Евро-ремонтом'))
    if t:find(T('п/п'), 1, true) and not lo(t):find(T('дом'), 1, true) then t = rep(t, T('с Евро-ремонтом'), T('с полными улучшениями')) end
    for _, c in ipairs({ 'Los Santos', 'San Fierro', 'Las Venturas' }) do t = rep(t, c, (c:gsub(' ', '-'))) end
    for _, p in ipairs(PLACES or {}) do
        if not p.city and not p.plain then
            local cn = T(p.canon)
            local nm = (cn:gsub('^%S+%s+', ''))
            t = rep(t, ' ' .. T('в') .. ' ' .. cn, ' ' .. T('в деревне: "') .. nm .. '"')
            t = rep(t, cn, T('в деревне: "') .. nm .. '"')
        end
    end
    t = rep(t, T('подвальное помещение'), T('н/ж типа: "Подвал"'))
    t = bizFix(t)
    if t:find(T('п/п'), 1, true) and not lo(t):find(T('дом'), 1, true) and not t:find(T('полными улучшениями'), 1, true)
        and (hasWord(ad, T('фул')) or hasWord(ad, 'full') or hasWord(ad, T('фкач'))) then
        t = beforePrice(t, T(' с полными улучшениями'))
    end
    -- префиксы категорий, купоны, р/у
    t = rep(t, T('а/с "'), T('а/с типа: "'))
    t = rep(t, T('к/с "'), T('к/с пошива: "'))
    t = rep(t, T('купон "'), T('с/к типа: "'))
    t = rep(t, 'RC-' .. T('игрушку "'), T('р/у типа: "'))
    -- криминал: игрушки и детальки Lego
    t = t:gsub(T('пули для бластера') .. ' "[^"]+"', T('детальки Lego'))
    t = repI(t, T('пули для бластеров'), T('детальки Lego'))
    t = repI(t, T('пульки для бластера'), T('детальки Lego'))
    if not t:find(T('игрушечный бластер'), 1, true) then t = t:gsub(T('бластер') .. ' "[^"]+"', T('игрушечный бластер "Nerf"')) end
    -- поиск: имя без кавычек, Просьба
    t = rep(t, T('по имени '), T('по имени: '))
    t = rep(t, T('по имени: : '), T('по имени: '))
    t = rep(t, T('. Перезвони по возможности'), T('. Просьба: перезвонить'))
    t = rep(t, T('Познакомлюсь с друзьями для общения'), T('Ищу друга. Просьба связаться'))
    -- приставки: [Срочно] в начале, [торг] после объекта (только если слово было в исходнике)
    if hasWord(ad, T('срочн')) then
        local words = {}
        for w in t:gmatch('%S+') do
            if not lo(w):find('^%[?' .. T('срочн')) then words[#words + 1] = w end
        end
        t = T('[Срочно] ') .. table.concat(words, ' ')
    end
    if hasWord(ad, T('торг')) and not lo(tostring(ad)):find(T('без торг'), 1, true) and not lo(t):find('%[' .. T('торг') .. '%]') then
        local lt = lo(t)
        local a1 = lt:find('. ' .. T('цена'), 1, true)
        local a2 = lt:find('. ' .. T('бюджет'), 1, true)
        local at = (a1 and a2 and math.min(a1, a2)) or a1 or a2
        if at then t = t:sub(1, at - 1) .. ' [' .. T('торг') .. ']' .. t:sub(at) else t = t .. ' [' .. T('торг') .. ']' end
    end
    do   -- Цена за штуку: 300$
        t = t:gsub(T('Цена') .. ': (%S+) ' .. T('за штуку'), T('Цена за штуку') .. ': %1')
        local a, b = t:find(T(' за штуку'), 1, true)
        local c = t:find('. ' .. T('Цена') .. ': ', 1, true)
        if a and c and a < c and not t:find(T('Цена за штуку'), 1, true) then
            t = t:sub(1, a - 1) .. t:sub(b + 1)
            t = t:gsub(T('Цена') .. ': ', T('Цена за штуку') .. ': ', 1)
        end
    end
    do   -- одинокая кавычка между словами
        local _, q = t:gsub('"', '')
        if q % 2 == 1 then t = trim((' ' .. t .. ' '):gsub('%s"%s', ' ')) end
    end
    if FLX.post2 then local okq, r = pcall(FLX.post2, t, ad); if okq and type(r) == 'string' and r ~= '' then t = r end end
    t = trim((t:gsub('%s+', ' ')))
    return t
end

-- обёртки: fixText (цена при торге сохраняется, как в 02) и buildVariants (повторный проход: поздние этапы могли сдвинуть формат)
local origFix = fixText
function fixText(ad, opts)
    opts = opts or {}
    local ad0 = ad
    if opts.forcePrice == nil and not opts.dogovor and hasWord(ad, T('торг')) and not lo(tostring(ad)):find(T('без торг'), 1, true) then
        local o = {}
        for k, v in pairs(opts) do o[k] = v end
        o.forcePrice = true
        opts = o
    end
    local okp, adp = pcall(FLX.pre, ad)
    if okp and type(adp) == 'string' and adp ~= '' then ad = adp end
    local text, notes, info = origFix(ad, opts)
    if type(text) == 'string' and text ~= '' then
        local ok, t = pcall(FLX.post, text, ad0)
        if ok and type(t) == 'string' and t ~= '' then text = t end
    end
    if FLX.crime then local okc, ct = pcall(FLX.crime, ad0); if okc and type(ct) == 'string' and ct ~= '' then text = ct end end
    return text, notes, info
end
local origBV = buildVariants
function buildVariants(ad)
    local res, notes, info = origBV(ad)
    local plain = trim((stripColors(ad or ''):gsub('%s+', ' ')))
    for _, v in ipairs(res or {}) do
        if not v.mem and not v.src and trim(v.text or '') ~= plain then
            local ok, t = pcall(FLX.post, v.text, ad)
            if ok and type(t) == 'string' and t ~= '' then v.text = t end
        end
    end
    return res, notes, info
end

-- один раз: исходники из памяти Техаса прогоняются как тесты Флориды (нужный вариант = результат хелпера: проверьте и поправьте во вкладке Тесты)
lua_thread.create(function()
    wait(25000)
    pcall(function()
        local flag = cfgPath('radio24_flseed.txt')
        local f = io.open(flag, 'rb')
        if f then f:close(); return end
        local src = io.open(CFG_ROOT .. 'learning' .. CFG_SEP .. 'radio24_memory.txt', 'rb')
        local lines = {}
        if src then for l in src:lines() do lines[#lines + 1] = l end; src:close() end
        local have = {}
        for _, t in ipairs(KB.user.list) do have[t[1]] = true end
        local n = 0
        for _, l in ipairs(lines) do
            local _, raw = l:match('^(.-)\t(.-)\t')
            raw = raw and trim(raw) or ''
            if raw ~= '' and not have[raw] and n < 160 then
                local ok, vars = pcall(buildVariants, T(raw))
                if ok and type(vars) == 'table' then
                    for _, v in ipairs(vars) do
                        if not v.mem and not v.src then testsAddUser(raw, u8(v.text), true); n = n + 1; break end
                    end
                end
                if n % 5 == 0 then wait(0) end
            end
        end
        if n > 0 then testsSave() end
        local w = io.open(flag, 'wb'); if w then w:write('seeded ' .. n); w:close() end
        if n > 0 then say(T('Флорида: старые исходники добавлены как тесты (') .. n .. T('). Проверьте нужные варианты во вкладке Тесты.')) end
    end)
end)
