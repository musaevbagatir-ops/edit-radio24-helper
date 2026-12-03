-- radio24/server/fl/fl_02_dict_data.lua: профиль Флориды (02): словарь, префиксы категорий, WARN/REASONS, перенос данных Техаса. Только при R24_SERVER == 'fl'.
if R24_SERVER ~= 'fl' then return end

-- 1) префиксы транспорта: у 02 в/т = воздушный, л/д = водный (у 01 наоборот: л/т воздушный, в/т водный)
pcall(function()
    local a, b = T('л/т "'), T('в/т "')
    local function swap(v)
        if type(v) ~= 'string' then return v end
        if v:sub(1, #a) == a then return T('в/т "') .. v:sub(#a + 1) end
        if v:sub(1, #b) == b then return T('л/д "') .. v:sub(#b + 1) end
        return v
    end
    for _, e in pairs(DICT) do if type(e) == 'table' then e.val = swap(e.val) end end
    for _, e in ipairs(KB.vehfuzz or {}) do e.val = swap(e.val) end
end)
VEHABBR[T('а/д')] = true; VEHABBR[T('л/д')] = true
for _, a in ipairs({ 'л/д', 'а/д', 'н/ж', 'р/у', 'в/в' }) do ABBR[#ABBR + 1] = T(a) end

-- 2) словарь 02
for _, w in ipairs({ 'автоугон', 'автоугоне', 'на автоугоне', 'в автоугоне', 'у автоугона', 'около автоугона', 'возле автоугона', 'на автоугон' }) do
    add(w, 'у Дяди Ламара', 'автоугон -> у Дяди Ламара')
end
for _, w in ipairs({ 'оружие', 'оружия', 'оружием' }) do add(w, 'игрушки', 'оружие -> игрушки (п.2.5)') end
for _, w in ipairs({ 'боеприпасы', 'боеприпасов' }) do add(w, 'детальки Lego', 'боеприпасы -> детальки Lego (п.2.7)') end
add('лсд', 'таблетки "Aspirin"', 'ЛСД -> таблетки (п.3.21)', 'tob')
add('крэк', 'крекеры "Cheez-It"'); add('крек', 'крекеры "Cheez-It"')
for _, w in ipairs({ 'сигареты', 'сигарет', 'сиги', 'сигарету', 'сигаретки' }) do add(w, 'т/и "Camel"', nil, 'tob') end

-- 3) префиксы категорий названий
CATTAG[T('аксессуары')] = T('а/с типа:')
CATTAG[T('костюмы')] = T('к/с пошива:')
CATTAG[T('купоны')] = T('с/к типа:')
CATTAG[T('rc-игрушки')] = T('р/у типа:')
CATTAG[T('игрушки')] = nil

-- 4) предупреждения и причины отказа 02
do
    local newW = {
        { 'собес', 'собеседование в гос. структуры запрещено (п.2.11); семья/организация - только по контракту (РБК, п.2.17)' },
        { 'майк', 'объявления про майки с надписями запрещены (п.2.13, 2.20)' },
        { 'discord', 'упоминание Discord запрещено (п.2.20)' },
        { '/edit', 'nonRP /edit (п.2.3)' },
        { 'nrp', 'nonRP (п.2.3)' },
        { 'nonrp', 'nonRP (п.2.3)' },
        { 'ooc', 'OOC лексика (п.2.3)' },
        { 'донат', 'не подлежит показу игрокам (п.2.3)' },
    }
    for i = #WARN, 1, -1 do WARN[i] = nil end
    for _, w in ipairs(newW) do WARN[#WARN + 1] = { T(w[1]), T(w[2]) } end
    local old = {}
    for _, r in ipairs(REASONS) do old[#old + 1] = r end
    for i = #REASONS, 1, -1 do REASONS[i] = nil end
    for _, r in ipairs({ 'Уточните', 'Бред', 'Опечатка в паспорте', 'Антиреклама', 'РБК (нет контракта)', 'Не редактируем' }) do REASONS[#REASONS + 1] = T(r) end
    for _, r in ipairs(old) do
        local dup = false
        for _, x in ipairs(REASONS) do if x == r then dup = true end end
        if not dup and not r:find(T('бластер'), 1, true) then REASONS[#REASONS + 1] = r end
    end
end

-- 5) во Флориде нет азартных игр и тира
do
    local oi = KB.intentNew
    if oi then
        KB.intentNew = function(s, low, note, has)
            local r = oi(s, low, note, has)
            if r and (r:find(T('азартного игрока'), 1, true) or r:find(T('в "Тир"'), 1, true)) then return nil end
            return r
        end
    end
end

-- 6) один раз: названия, люди и категории Техаса копируются в данные Флориды (префиксы и правки Флориды свои)
pcall(function()
    for _, n in ipairs({ 'radio24_names.txt', 'radio24_people.txt', 'radio24_cats.txt' }) do
        local dst = cfgPath(n)
        local f = io.open(dst, 'rb')
        if f then f:close()
        else
            local src = io.open(CFG_ROOT .. 'learning' .. CFG_SEP .. n, 'rb')
            if src then
                local s = src:read('*a'); src:close()
                local g = io.open(dst, 'wb')
                if g then g:write(s); g:close() end
            end
        end
    end
end)

-- 7) v7.28 (по /adtest 02): сленг, названия, слова-паразиты
for _, w in ipairs({ 'биз', 'бизак', 'бизик' }) do add(w, 'п/п') end
add('денег', ''); add('фкачен', ''); add('фкаченный', ''); add('фкаченное', '')
add('номерами', 'н/з'); add('номерам', 'н/з')
pcall(function()
    local addVeh = DICTX and DICTX.addVeh
    if not addVeh then return end
    for _, spec in ipairs({
        'Bullet*|булка,булку,булочка,булочку,булочки',
        'Turismo*|турик,турисмо',
        'Audi A80*|ауди а80,ауди а 80,ауди а-80',
        'BMW M5 E60*|бмв м5 е60,бмв м5 e60,бмв м5 е 60,бмв м5 e 60,м5 е60,м5 e60',
    }) do addVeh('car', spec) end
end)
