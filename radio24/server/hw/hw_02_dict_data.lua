-- radio24/server/hw/hw_02_dict_data.lua: профиль Hawaii (04): словарь, префиксы категорий, WARN/REASONS, перенос данных Техаса. Только при R24_SERVER == 'hw'.
if R24_SERVER ~= 'hw' then return end

-- (к/с -> к/т делает HWX.post, шаг ktFix)
-- 1) аббревиатуры из списка ПРО 04, которых нет в таблице 01 (если игрок сам написал - не трогаем)
for _, a in ipairs({ 'р/к', 'к/т', 'а/д', 'р/и', 'с/о', 'в/ч' }) do
    local have = false
    for _, x in ipairs(ABBR) do if x == T(a) then have = true end end
    if not have then ABBR[#ABBR + 1] = T(a) end
end

-- 2) словарь 04: ЛСД = наборы конфет (п.2.11). Остальное (чай, патроны, материалы, сигареты, гетто) - как у 01, совпадает с ПРО 04
add('лсд', 'наборы конфет', 'ЛСД -> наборы конфет (п.2.11)')

-- 3) купоны у 04 без префикса категории: тэг [Бонусный]/[Скидочный] ставит HWX.post (hw_03_post)
if type(CATTAG) == 'table' then CATTAG[T('купоны')] = nil end

-- 4) слова, которые анализатор лишних слов не должен удалять («нг с ковшом»)
if type(STRAY_KEEP) == 'table' then
    for _, w in ipairs({ 'ковшом', 'ковш', 'ковша' }) do STRAY_KEEP[T(w)] = true end
end

-- 5) предупреждения и причины отказа 04 (п.3.1.2: без комментариев, причины только три)
do
    local newW = {
        { 'собес', 'собеседование: только при контракте (п.2.18); в гос. организации запрещено (п.2.6)' },
        { 'набор', 'набор в семью/организацию: только при заключённом контракте (п.2.18)' },
        { 'вербов', 'набор в семью/организацию: только при заключённом контракте (п.2.18)' },
        { 'кредит', 'кредиты и займы запрещены (п.2.5)' },
        { 'займ', 'кредиты и займы запрещены (п.2.5)' },
        { 'розыгрыш', 'розыгрыш: только по контракту и без условия покупки в п/п (п.2.26, 3.5.4)' },
        { 'стриптиз', 'контент 18+ запрещён (п.2.27)' },
        { '18+', 'контент 18+ запрещён (п.2.27)' },
        { 'самый лучш', 'заведомо преувеличенная информация (п.2.22)' },
        { 'самые низк', 'заведомо преувеличенная информация (п.2.22)' },
        { 'личного охран', 'поиск личных охранников/водителей запрещён (п.3.6.5)' },
        { 'личного водител', 'поиск личных охранников/водителей запрещён (п.3.6.5)' },
        { 'nrp', 'nonRP (п.2.16, причина: Некорректное имя)' },
        { 'nonrp', 'nonRP (п.2.16, причина: Некорректное имя)' },
    }
    for i = #WARN, 1, -1 do WARN[i] = nil end
    for _, w in ipairs(newW) do WARN[#WARN + 1] = { T(w[1]), T(w[2]) } end
    local old = {}
    for _, r in ipairs(REASONS) do old[#old + 1] = r end
    for i = #REASONS, 1, -1 do REASONS[i] = nil end
    for _, r in ipairs({ 'Некорректное объявление', 'Отсутствие контракта', 'Некорректное имя' }) do REASONS[#REASONS + 1] = T(r) end
    for _, r in ipairs(old) do
        local dup = false
        for _, x in ipairs(REASONS) do if x == r then dup = true end end
        if not dup then REASONS[#REASONS + 1] = r end
    end
end

-- 6) п.3.6.3: разрешены только «Кости» и «Монетка» («Орел и решка»): поиск игрока в тир отключён
do
    local oi = KB.intentNew
    if oi then
        KB.intentNew = function(s, low, note, has)
            local r = oi(s, low, note, has)
            if r and r:find(T('в "Тир"'), 1, true) then return nil end
            return r
        end
    end
end

-- 7) один раз: названия, люди и категории Техаса копируются в данные Hawaii (дальше они свои, правки Hawaii не мешают Техасу)
pcall(function()
    for _, n in ipairs({ 'radio24_names.txt', 'radio24_people.txt', 'radio24_cats.txt', 'radio24_catpref.txt' }) do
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

-- 8) разговорные названия из отчёта /adtest 04
for _, w in ipairs({ 'булка', 'булку', 'булки' }) do add(w, 'а/м "Bullet"', nil, 'veh') end
for _, w in ipairs({ 'дастер', 'дастера' }) do add(w, 'а/м "Duster"', nil, 'veh') end
