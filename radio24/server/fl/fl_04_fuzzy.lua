-- radio24/server/fl/fl_04_fuzzy.lua: Флорида (02): опечатки и сленг именно 02, названия 02, правила ПРО 02 (чай, ЛСД, набор, цена за единицу). Только при R24_SERVER == 'fl'.
-- Подключается из fl_03_post: FLX.pre2 (до разбора), FLX.post2 (после постобработки), FLX.crime (набор в банды). Общий разбор 01 не меняется.
if R24_SERVER ~= 'fl' then return end
FLX = FLX or {}

local function rI(text, from, to)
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

-- 1) названия 02: перед ними в post2 ставится "типа:" / "марки:"
pcall(function()
    if KB.addNamed then
        KB.addNamed('в/в', 'Пасхальные яйца|пасхальные яйца,пасхальное яйцо,пасхальных яиц')
        KB.addNamed('в/с', 'Городской|велик городской,велосипед городской,городской велик,городской велосипед')
        KB.addNamed('р/у', 'RC Car|рк кар,рц кар,rc car,рк машинка,рц машинка')
        KB.addNamed('а/с', 'Нимб|нимб,нимбы')
    end
end)
add('кампер', 'а/д "Camper"', nil, 'veh')

-- 2) опечатки сленга 02 (одна ошибка: замена, пропуск/лишняя буква, перестановка). Известные слова словаря не трогаем
local function near1(a, b)
    local la, lb = #a, #b
    if a == b or math.abs(la - lb) > 1 then return false end
    local i = 1
    while i <= la and i <= lb and a:sub(i, i) == b:sub(i, i) do i = i + 1 end
    if la == lb then
        if a:sub(i + 1) == b:sub(i + 1) then return true end
        if a:sub(i, i) == b:sub(i + 1, i + 1) and a:sub(i + 1, i + 1) == b:sub(i, i) and a:sub(i + 2) == b:sub(i + 2) then return true end
        return false
    elseif la > lb then return a:sub(i + 1) == b:sub(i)
    else return b:sub(i + 1) == a:sub(i) end
end
local VOC = {}
for _, w in ipairs({ 'бизак', 'автоугон', 'автоугоне', 'лосантосе', 'булочку', 'турик', 'фкачен', 'автодом' }) do VOC[#VOC + 1] = T(w) end
function FLX.typos(ad)
    return (ad:gsub('[\192-\255\168\184]+', function(w)
        local l = lo(w)
        if #l < 5 or DICT[l] or OPS[l] then return nil end
        local hit, n = nil, 0
        for _, v in ipairs(VOC) do
            if l:sub(1, 1) == v:sub(1, 1) and near1(l, v) then hit = v; n = n + 1 end
        end
        if n == 1 then return hit end
        return nil
    end))
end

-- v7.33: опечатки в латинских названиях машин (bulet -> bullet), одна ошибка
local VOCL = { 'bullet', 'turismo', 'infernus', 'sultan', 'clover', 'cheetah', 'banshee', 'elegy', 'stratum', 'buffalo', 'phoenix', 'comet',
    'hotknife', 'maverick', 'camper', 'sanchez', 'huntley', 'landstalker', 'admiral', 'premier', 'washington' }
function FLX.typosLat(ad)
    return (ad:gsub('%a+', function(w)
        local l = w:lower()
        if #l < 5 or DICT[l] or OPS[l] then return nil end
        local hit, n = nil, 0
        for _, v in ipairs(VOCL) do
            if l ~= v and l:sub(1, 1) == v:sub(1, 1) and near1(l, v) then hit = v; n = n + 1 end
        end
        if n == 1 then return hit end
        return nil
    end))
end
-- замена целого слова (границы по буквам), cond(следующий_текст) - необязательное условие
local function repWord(text, from, to, cond)
    local lt, lf = lo(text), lo(from)
    local out, pos = {}, 1
    while true do
        local a, b = lt:find(lf, pos, true)
        if not a then break end
        local pc, nc = text:sub(a - 1, a - 1), text:sub(b + 1, b + 1)
        local okb = (a == 1 or not isLetter(pc)) and (nc == '' or not isLetter(nc)) and (not cond or cond(lt:sub(b + 1)))
        out[#out + 1] = text:sub(pos, a - 1); out[#out + 1] = okb and to or text:sub(a, b); pos = b + 1
    end
    out[#out + 1] = text:sub(pos)
    return table.concat(out)
end

function FLX.pre2(a)
    a = FLX.typos(a)
    a = FLX.typosLat(a)
    a = repWord(a, T('знакомлюсь'), T('познакомлюсь'))
    -- «бизнес» без слова «дом/особняк/класс» - предприятие (п/п), а не класс дома
    if not lo(a):find(T('дом'), 1, true) and not lo(a):find(T('особняк'), 1, true) then
        a = repWord(a, T('бизнес'), T('биз'), function(rest) return not rest:find('^%s*%-?%s*' .. T('класс')) end)
    end
    a = a:gsub('(%s)([\205\237])%s+(%d+)', '%1%2.%3')   -- "н 63" -> "н.63" (номер дома)
    a = rI(a, T('нарко лсд'), T('лсд')); a = rI(a, T('наркотики лсд'), T('лсд'))
    for _, w in ipairs({ 'бюджет', 'цена', 'за', 'есть' }) do a = rI(a, T(w .. ' миллион'), T(w .. ' 1кк')) end
    return a
end

-- 3) постобработка 02
local BR2 = {}
for _, b in ipairs({ 'toyota', 'honda', 'bmw', 'mercedes', 'audi', 'ferrari', 'ford', 'nissan', 'porsche', 'chevrolet', 'dodge',
    'mazda', 'subaru', 'lexus', 'bentley', 'tesla', 'lamborghini', 'volvo' }) do BR2[b] = true end
local UNIT = {}
for k, v in pairs({ ['штуку'] = 'штуку', ['шт'] = 'штуку', ['штука'] = 'штуку', ['один'] = 'одну', ['одну'] = 'одну', ['одно'] = 'одну',
    ['пачку'] = 'пачку', ['пакетик'] = 'пакетик' }) do UNIT[T(k)] = T(v) end

function FLX.post2(t, ad)
    if not lo(tostring(ad or '')):find(T('н/з'), 1, true) then       -- ПРО 4.1: с номерами "H777HG" (если игрок сам написал н/з - оставляем)
        t = t:gsub(T('с н/з "'), T('с номерами "'))
    end
    t = t:gsub(T('с номерами') .. ' "(%w+)"', function(n) return T('с номерами') .. ' "' .. n:upper() .. '"' end)   -- h777hg -> H777HG
    t = t:gsub(T('с н/з') .. ' "(%w+)"', function(n) return T('с н/з') .. ' "' .. n:upper() .. '"' end)
    t = t:gsub('"([^"]-%-(%d+))" (%d+)', function(nm, d1, d2) if d1 == d2 then return '"' .. nm .. '"' end end)   -- "FCR-900" 900 -> "FCR-900"
    local BIKET = { [T('городской')] = true, [T('горный')] = true, [T('спортивный')] = true, [T('детский')] = true, [T('складной')] = true }
    t = t:gsub(T('в/с') .. ' (' .. T('марки: ') .. ')"([^"]+)"', function(pf, n)     -- v7.33: «в/с марки: "Городской"» -> типа (тип велосипеда, не марка)
        if BIKET[lo(n)] then return T('в/с типа: "') .. n .. '"' end
    end)
    t = t:gsub(T('в/с') .. ' "([^"]+)"', function(n)                  -- в/с марки: "Ferrari" / в/с типа: "Городской"
        local w = lo(n):match('^[%w%-]+')
        return T('в/с') .. ' ' .. ((w and BR2[w]) and T('марки') or T('типа')) .. ': "' .. n .. '"'
    end)
    t = t:gsub(T('в/в') .. ' "', T('в/в типа: "'))
    t = t:gsub(T('р/у') .. ' "', T('р/у типа: "'))
    if (t:find(T('а/с типа: "'), 1, true) or t:find(T('к/с пошива: "'), 1, true)) and not t:find(T('а/м'), 1, true) then
        t = t:gsub('"%s' .. T('и') .. '%s"', '", "')                  -- одна категория: "Пила", "Гринч" (2.23)
    end
    do   -- чай: чай типа: "Lipton", цена за пакетик
        local lt = lo(t)
        for _, lab in ipairs({ 'цена', 'бюджет' }) do
            local a, b = lt:find(T(' чай. ' .. lab .. ': '), 1, true)
            if a then
                local L = (lab == 'цена') and T('Цена за пакетик') or T('Бюджет')
                t = t:sub(1, a - 1) .. T(' чай типа: "Lipton". ') .. L .. ': ' .. t:sub(b + 1)
                break
            end
        end
    end
    -- цена за единицу: "Цена: X за W" и "... за W. Цена: X" -> "Цена за W: X"
    t = t:gsub(T('Цена') .. ': (%S+) ' .. T('за') .. ' (%S+)', function(x, w)
        local u = UNIT[lo((w:gsub('[%.,;]+$', '')))]
        if u then return T('Цена за') .. ' ' .. u .. ': ' .. x end
    end)
    if not t:find(T('Цена за'), 1, true) then
        for k, u in pairs(UNIT) do
            local a, b = t:find(' ' .. T('за') .. ' ' .. k, 1, true)
            if a then
                local nc = t:sub(b + 1, b + 1)
                local c = t:find('. ' .. T('Цена') .. ': ', 1, true)
                if (nc == '' or not isLetter(nc)) and c and a < c then
                    t = t:sub(1, a - 1) .. t:sub(b + 1)
                    t = t:gsub(T('Цена') .. ': ', T('Цена за') .. ' ' .. u .. ': ', 1)
                    break
                end
            end
        end
    end
    -- v7.33: знакомство без «О себе» -> «О себе: при встрече»
    if t:find(T('Познакомлюсь с девушкой'), 1, true) or t:find(T('Познакомлюсь с парнем'), 1, true) then
        if not t:find(T('О себе'), 1, true) and not lo(tostring(ad or '')):find(T('о себе'), 1, true) then t = t .. T('. О себе: при встрече') end
    end
    return t
end

-- 4) набор в банды (4.5): банда -> заведение; список можно дополнять (keys - как пишет игрок, pre - тип заведения, name - название)
FLX.CRIME = {
    { keys = { 'грув стрит', 'гроув стрит', 'грув', 'гроув' }, pre = 'бойцовский клуб: ', name = 'Grove Street' },
    { keys = { 'якудза', 'якудзу', 'якудзы', 'якудзе' }, pre = 'академию ', name = 'Koren' },
}
function FLX.crime(ad)
    local la = lo(tostring(ad or ''))
    if not la:find(T('набор'), 1, true) then return nil end
    local x, y = la:match('gps%D-(%d+)%s*[>%-%s]%s*(%d+)')
    if not x then x, y = la:match(T('гпс') .. '%D-(%d+)%s*[>%-%s]%s*(%d+)') end
    if not x then return nil end
    for _, e in ipairs(FLX.CRIME) do
        for _, k in ipairs(e.keys) do
            local a = la:find(T(k), 1, true)
            if a and (a == 1 or not isLetter(la:sub(a - 1, a - 1))) then
                return T('Проходит набор в ') .. T(e.pre) .. '"' .. e.name .. '". ' .. T('Мы по') .. ' [GPS ' .. x .. '>' .. y .. ']'
            end
        end
    end
    return nil
end
