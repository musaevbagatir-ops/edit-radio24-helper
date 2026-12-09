-- radio24/server/nv/nv_03_post.lua: профиль Nevada (03): особые объявления (NVX.special), постобработка итога поверх разбора 01 (NVX.post),
-- отключение контрактов, обёртки fixText/buildVariants. Грузится ПОСЛЕ common/security/contracts. Только при R24_SERVER == 'nv'.
if R24_SERVER ~= 'nv' then return end
NVX = NVX or {}

-- ===== контракты на Nevada пока не подключены: ничего не качаем и не пишем «контракта нет» =====
function ctrCheck() return nil end
function ctrRefresh() CTR.err = T('для Nevada контракты пока не подключены'); CTR.busy = false end
function ctrRefreshForum() ctrRefresh() end
CTR.on = false

local function has(l, ...)
    for _, w in ipairs({ ... }) do if l:find(T(w), 1, true) then return true end end
    return false
end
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

-- исходник: нижний регистр, пробелы по краям, «1 000 000» склеено
local function norm(ad)
    local l = ' ' .. lo(stripColors(tostring(ad or ''))):gsub('[!%?;]', ' '):gsub('%s+', ' ') .. ' '
    local n = 1
    while n > 0 do l, n = l:gsub('(%d)[ ](%d%d%d)%f[%D]', '%1%2') end
    return l
end
local function money(v)
    local s = string.format('%.0f', v)
    local n = 1
    while n > 0 do s, n = s:gsub('^(%d+)(%d%d%d)', '%1.%2') end
    return s .. '$'
end
-- цена: последнее число, которое не является количеством, граммами или процентами
local MULT = { ['кк'] = 1e6, ['kk'] = 1e6, ['млн'] = 1e6, ['к'] = 1e3, ['k'] = 1e3, ['тыс'] = 1e3, ['$'] = 1, [''] = 1 }
local SKIP = { ['шт'] = true, ['гр'] = true, ['г'] = true, ['%'] = true, ['ч'] = true }
local function price(l, ignore)
    local found
    for num, suf in l:gmatch('(%d[%d%.,]*)%s?([^%s%d%.,]*)') do
        local su = u8(suf):gsub('%$$', '')
        local clean = num:gsub('[%.,]+$', '')
        if not SKIP[su] and not (ignore and ignore[clean]) then
            local m = MULT[su] or 1
            if clean:match('^%d+[%.,]%d%d%d') then clean = clean:gsub('[%.,]', '') else clean = clean:gsub(',', '.') end
            local v = tonumber(clean)
            if v and v * m >= 100 then found = v * m end
        end
    end
    if has(l, 'торг', 'договор') then return nil end
    return found
end
local function tail(verb, p, unit)
    local head = (verb == 'Куплю') and 'Бюджет' or 'Цена'
    local v = p and money(p) or ((verb == 'Куплю') and T('свободный') or T('договорная'))
    return '. ' .. T(head) .. ((p and unit) and T(unit) or '') .. ': ' .. v
end
local function verbOf(l)
    if has(l, ' куплю ', ' купить ', ' приобрету ') then return 'Куплю' end
    if has(l, ' продам ', ' продаю ', ' продать ', ' продается ') then return 'Продам' end
    if has(l, ' обменяю ', ' обмен ', ' меняю ', ' обменять ') then return 'Обменяю' end
end

-- ===== сигареты (п.3.13): на Nevada пишутся как есть, не «табачные изделия» =====
local CIG = { { 'Winston', 'винстон', 'winston' }, { 'Parlament', 'парламент', 'parlament', 'parliament' }, { 'Marlboro', 'мальборо', 'marlboro' },
    { 'Kent', ' кент ', ' kent ' }, { 'Camel', 'кэмел', 'camel' } }
local function cigarettes(l)
    if not has(l, 'сигарет') then return nil end
    local verb = verbOf(l)
    if verb ~= 'Продам' and verb ~= 'Куплю' then return nil end
    local brand
    for _, c in ipairs(CIG) do
        for i = 2, #c do if has(l, c[i]) then brand = c[1] end end
    end
    local qty = tonumber(l:match('(%d+)%s?' .. T('шт'))) or tonumber(l:match('(%d+)%s' .. T('пач')))
    local many = (qty and qty > 1) or has(l, ' пачки ', ' пачек ')
    local out = T(verb) .. ' ' .. T(many and 'пачки' or 'пачку') .. ' ' .. T('сигарет') .. (brand and (' "' .. brand .. '"') or '')
    if qty and qty > 1 then out = out .. ' ' .. qty .. ' ' .. T('шт') end
    local unit = many and (has(l, ' по ', 'за шт', 'за пач', 'за штук')) and ' за шт' or nil
    return out .. tail(verb, price(l, qty and { [tostring(qty)] = true }), unit)
end

-- ===== складные велосипеды с/в (п.3.14) =====
local BIKES = { { 'Ferrari', 'феррари', 'ферари', 'ferrari' }, { 'BMX', 'бмх', 'bmx' }, { 'Mountain Bike', 'горный', 'mountain' } }
local function bikeName(part)
    for _, b in ipairs(BIKES) do
        for i = 2, #b do if has(part, b[i]) then return b[1] end end
    end
end
local function isFold(l) return has(l, ' с/в ', ' с\\в ', ' св ') or (has(l, 'складн') and has(l, 'вел')) end
local function foldBike(l)
    if not isFold(l) then return nil end
    local verb = verbOf(l)
    if not verb then return nil end
    if verb == 'Обменяю' then
        local a, b = l:match('^(.-) ' .. T('на') .. ' (.+)$')
        if not a then return nil end
        local n1, n2 = bikeName(a), bikeName(b)
        if not n1 or not (n2 or has(b, ' ваш ')) then return nil end
        local out = T('Обменяю с/в') .. ' "' .. n1 .. '" ' .. T('на') .. ' ' .. (n2 and (T('с/в') .. ' "' .. n2 .. '"') or T('ваш'))
        if has(l, 'доплат') then
            local p = price(b)
            out = out .. T(' с доплатой') .. (p and (' ' .. money(p)) or '')
        end
        return out
    end
    local nm = bikeName(l)
    if not nm then return nil end
    return T(verb .. ' с/в') .. ' "' .. nm .. '"' .. tail(verb, price(l))
end

-- ===== чай и конфеты с маркой (п.3.3) =====
local function teaCandy(l)
    local verb = verbOf(l)
    if verb ~= 'Продам' and verb ~= 'Куплю' then return nil end
    local item, unit
    if has(l, 'липтон', 'lipton') then item = 'чай "Lipton"'
    elseif has(l, ' тесс ', 'tess') then item = 'чай "Tess"'
    elseif has(l, 'лакомк') then item = 'конфеты "Лакомка"' end
    if not item then return nil end
    if has(l, 'за пакет') then unit = ' за пакетик' elseif has(l, '100гр', '100 гр', '100г ') then unit = ' за 100гр' end
    return T(verb) .. ' ' .. T(item) .. tail(verb, price(l, { ['100'] = unit == ' за 100гр' or nil }), unit)
end

-- ===== скидочные купоны (п.3.12). Бонусные оформляет общий разбор =====
local function coupon(l)
    if not has(l, 'купон') or not (has(l, '%', 'скид', 'процент')) then return nil end
    local verb = verbOf(l)
    if verb ~= 'Продам' and verb ~= 'Куплю' then return nil end
    local tgt = (has(l, 'одежд') and 'Одежду') or (has(l, 'транспорт', ' тс ', ' т/с ', 'машин', 'авто') and 'Транспорт')
        or (has(l, 'аксесс', ' акс ', ' а/с ') and 'Аксессуары')
    local pct = l:match('(%d+)%s?%%') or l:match('(%d+)%s?' .. T('процент')) or l:match(' ([12]5) ')
    if not tgt or not pct then return nil end
    return T(verb .. ' скидочный купон на') .. ' "' .. T(tgt) .. ' ' .. pct .. '%"' .. tail(verb, price(l, { [pct] = true }))
end

-- ===== набор: банды открыто (п.3.4), мафии под прикрытием (п.3.6) =====
NVX.GANGS = { { 'Vagos', 'вагос', 'vagos' }, { 'Ballas', 'баллас', 'балас', 'ballas' }, { 'Grove', 'грув', 'гроув', 'grove' },
    { 'Aztecas', 'ацтек', 'aztec' }, { 'Rifa', ' рифа', ' рифу', 'rifa' } }
NVX.MAFIA = {
    { keys = { 'якудз', 'yakuza' }, out = 'Проходит набор в Японский ресторан "4 Дракона"' },
    { keys = { ' lcn ', ' лкн ', 'коза ностр', 'коса ностр', 'cosa nostra', 'итальянск' }, out = 'Проходит собеседование в Итальянский отель "Nostra"' },
    { keys = { 'русскую мафи', 'русская мафи', 'русской мафи', ' рм ', 'русское посольств' }, out = 'Проходит собеседование в "Русское посольство"' },
}
local function recruit(l)
    if not has(l, 'набор', 'собес', 'вербов') then return nil end
    local x, sep, y = l:match('gps%D-(%d+)%s*([>%-%s])%s*(%d+)')
    if not x then x, sep, y = l:match(T('гпс') .. '%D-(%d+)%s*([>%-%s])%s*(%d+)') end
    local gps = x and (T('. Мы по ') .. '[GPS ' .. x .. (sep == '>' and '>' or '-') .. y .. ']') or ''   -- без GPS объявление помечается ЗАПРЕЩЕНО
    for _, m in ipairs(NVX.MAFIA) do
        for _, k in ipairs(m.keys) do if has(l, k) then return T(m.out) .. gps end end
    end
    for _, g in ipairs(NVX.GANGS) do
        for i = 2, #g do
            if has(l, g[i]) then
                local club = (has(l, ' фк ') and 'ФК') or (has(l, ' лк ') and 'ЛК') or 'БК'
                return T('Проходит собеседование в ' .. club) .. ' "' .. g[1] .. '"' .. gps
            end
        end
    end
end

-- ===== поиск родственников (п.3.5) =====
local function family(l, ad)
    if not (has(l, 'родствен') and has(l, 'семь', 'фаму', 'фама', 'family')) then return nil end
    local a = stripColors(tostring(ad or ''))
    local nm = a:match('"([^"]+)"') or a:match('(%u%a+[ _]Family)') or a:match('(%u%a+ %u%a+)')
    if not nm then return nil end
    local out = T('Семья') .. ' "' .. nm .. '" ' .. T('ищет дальних родственников')
    if has(l, 'маяк') then out = out .. T('. Место встречи: Маяк') end
    return out
end

-- ===== знакомства и поиск (п.6.1, 6.3), азартные игроки (п.6.2) =====
local function search(l, ad)
    if has(l, 'азартн') and has(l, ' бар ') and has(l, 'гетто', 'опасн') then return T('Бар в "Опасном районе" ждет азартных игроков') end
    if has(l, ' ищу друга ') then return T('Ищу друга для общения. Просьба позвонить') end
    if has(l, ' ищу семью ') then return T('Ищу семью. Просьба связаться') end
end

-- ===== автодом только с полным названием (п.4.10), даже если написано «кемпер» =====
local function motorhome(l)
    if not has(l, 'автодом', ' а/д ', 'кемпер', 'camper', 'дом на кол') then return nil end
    local verb = verbOf(l)
    if verb ~= 'Продам' and verb ~= 'Куплю' then return nil end
    for _, h in ipairs(NVX.HOMES) do
        for i = 2, #h do
            if has(l, h[i]) then return T(verb .. ' а/д') .. ' "' .. h[1] .. '"' .. tail(verb, price(l, { ['2'] = true })) end
        end
    end
end

-- ===== бластер вместе с патронами =====
local function gunAmmo(l)
    if not has(l, 'патрон', ' пули ') or not has(l, ' и ') then return nil end
    local verb = verbOf(l)
    if verb ~= 'Продам' and verb ~= 'Куплю' then return nil end
    for key, name in pairs({ ['дигл'] = 'Desert Eagle', ['м4'] = 'M4', ['калаш'] = 'AK-47', ['шотган'] = 'Shotgun', ['мп5'] = 'MP-5' }) do
        if has(l, key) then
            return T(verb .. ' бластер') .. ' "Nerf" ' .. T('с наклейкой') .. ' "' .. name .. '" ' .. T('и пули для бластеров') .. tail(verb, price(l))
        end
    end
end

-- ===== запреты ПРО 03: пометка «ЗАПРЕЩЕНО» и причина отказа =====
local function forbidden(l, ad)
    local recr = has(l, 'набор', 'собес', 'вербов')
    local verb = verbOf(l)
    if recr and has(l, 'полици', 'lspd', 'sfpd', 'lvpd', ' лспд', ' сфпд', ' лвпд', 'мэри', 'армию', 'армии', 'фбр', 'fbi', 'больниц', 'минздрав', 'правительств') then
        return 'набор в гос. структуры (п.2.4)' end
    if verb == 'Куплю' and has(l, 'мед карт', 'медкарт', 'мед. карт', 'лицензи') then return 'покупка мед. карт и лицензий (п.2.15)' end
    if has(l, 'кредит', ' займ') then return 'объявление о кредитах (п.2.16)' end
    if has(l, 'ищу человека', 'разыскиваю') or (has(l, ' ищу ') and tostring(ad):match('%u%l+_%u%l+')) then return 'поиск людей по Nick Name (п.2.2, 2.24)' end
    if has(l, 'розыгрыш') and has(l, 'купи', 'покуп') then return 'розыгрыш с условием покупки (п.2.19)' end
    if (verb == 'Продам' or verb == 'Куплю') and has(l, 'автодом', 'дом на колес', 'дом на колёс') then
        local named = false
        for _, h in ipairs(NVX.HOMES) do for i = 2, #h do if has(l, h[i]) then named = true end end end
        if not named then return 'автодом без полного названия (п.4.10)' end
    end
    local gps = has(l, 'gps', 'гпс')
    if recr and not gps then
        for _, g in ipairs(NVX.GANGS) do for i = 2, #g do if has(l, g[i]) then return 'набор без GPS (п.3.4)' end end end
        for _, m in ipairs(NVX.MAFIA) do for _, k in ipairs(m.keys) do if has(l, k) then return 'набор без GPS (п.3.6)' end end end
    end
    if verb ~= 'Продам' then return nil end
    local place = l:find(' [' .. T('гд') .. ']%.%s?%a') or has(l, 'gps', 'гпс', 'polomino', 'creek') or has(l, ' лс ', ' сф ', ' лв ', ' ls ', ' sf ', ' lv ', 'los', 'san ', 'las ', 'лос', 'сан', 'лас', 'возле', 'около', 'рядом', 'напротив', ' у ', ' на ', 'деревн', ' д. ', ' г. ', ' г.',
        'жд', 'цр', 'мэри', 'vine', 'вайнвуд', ' вв ', 'palomino', 'паломино', 'dillimore', 'диллимор', 'blueberry', 'блуберри', 'montgomery', 'монтгомери', 'angel', 'энджел', 'bayside', 'бейсайд', 'fort', ' форт', 'golden', 'голден')
    local house = has(l, ' дом ', 'особняк') and not has(l, 'на колес', 'автодом', 'к/с', ' кс ', ' к с ', 'костюм', 'а/с', 'бумаж', 'бумад')
    if house then
        if not (has(l, 'эконом', 'комфорт', 'бизнес', 'премиум', 'элит', 'особняк', 'дворец')) then return 'продажа дома без класса (п.5.11)' end
        if not (place or l:find('\185%s?%d') or has(l, 'номер') or l:find(' %d%d?%d?%d? ')) then return 'продажа дома без местоположения или номера (п.5.8)' end
    elseif has(l, 'подвал') then
        if not place then return 'продажа подвала без местоположения (п.5.7)' end
    elseif has(l, 'бизнес', ' п/п ', ' биз ', ' азс', '24/7', 'пиццери', 'закусочн') then
        if not place then return 'продажа бизнеса без местоположения (п.5.1, 5.6)' end
    end
end
function NVX.forbid(ad, notes, info)
    local l = norm(ad)
    if type(notes) == 'table' and has(l, 'набор', 'собес', 'вербов', 'родствен') then   -- напоминание, отправку не блокирует
        local hint = T('Проверь контракт директора: банды, мафии, поиск родственников (п.3.4-3.6)')
        local have = false
        for _, n in ipairs(notes) do if n == hint then have = true end end
        if not have then notes[#notes + 1] = hint end
    end
    local ok, why = pcall(forbidden, norm(ad), ad)
    if not ok or not why then return end
    local note = T('ЗАПРЕЩЕНО: ' .. why)
    if type(notes) == 'table' then
        for _, n in ipairs(notes) do if n == note then return end end
        notes[#notes + 1] = note
    end
    if type(info) == 'table' then
        info.reject = info.reject or {}
        table.insert(info.reject, 1, T('Нарушение ПРО'))
    end
end

function NVX.special(ad)
    local l = norm(ad)
    for _, fn in ipairs({ recruit, family, search, coupon, cigarettes, foldBike, motorhome, gunAmmo, teaCandy }) do
        local ok, r = pcall(fn, l, ad)
        if ok and r then return r end
    end
end

-- ===================== постобработка обычного разбора =====================
-- бластеры (п.3.2): бластер "Nerf" с наклейкой "X"
local STICK = { ['colt 45'] = 'Colt 45', ['combat shotgun'] = 'Combat SG', ['combat sg'] = 'Combat SG', ['desert eagle'] = 'Desert Eagle',
    ['sniper rifle'] = 'Sniper Rifle', ['m4'] = 'M4', ['mp5'] = 'MP-5', ['mp-5'] = 'MP-5', ['micro smg'] = 'Micro Uzi', ['micro uzi'] = 'Micro Uzi',
    ['tec-9'] = 'Tec-9', ['sawn-off shotgun'] = 'Sawnoff', ['sawnoff'] = 'Sawnoff', ['shotgun'] = 'Shotgun', ['ak-47'] = 'AK-47',
    ['country rifle'] = 'Country Rifle', ['sd pistol 9 mm'] = 'SD Pistol 9 Mm' }
local function gunFix(t)
    local B = T('бластер')
    t = rep(t, B .. T('ы ') .. B .. ' "', B .. T('ы') .. ' "')
    t = rep(t, B .. ' ' .. B .. ' "', B .. ' "')
    t = t:gsub('(' .. B .. '[\224-\255]*) "([^"]+)"', function(w, n)
        local s = STICK[n:lower()]
        if s then return w .. ' "Nerf" ' .. T('с наклейкой') .. ' "' .. s .. '"' end
    end)
    return t
end

-- дома (раздел 5): дом класса "Комфорт" с евроремонтом, особняк №68, подвал
local CLS = { ['эконом'] = 'Эконом', ['комфорт'] = 'Комфорт', ['бизнес'] = 'Бизнес', ['премиум'] = 'Премиум', ['элит'] = 'Элит' }
local function houseFix(t)
    t = t:gsub(T(' с с '), T(' с '))   -- задвоения общего разбора
    t = t:gsub('("%d+")"', '%1')
    t = t:gsub(T('дом') .. ' "([\224-\255]+)%-' .. T('класса') .. '"', function(c)
        if CLS[u8(c)] then return T('дом класса') .. ' "' .. T(CLS[u8(c)]) .. '"' end
    end)
    t = t:gsub(T('дом') .. ' "([\224-\255]+) ' .. T('класса') .. '"', function(c)
        if CLS[u8(c)] then return T('дом класса') .. ' "' .. T(CLS[u8(c)]) .. '"' end
    end)
    for k, v in pairs(CLS) do
        local to = T('дом класса') .. ' "' .. T(v) .. '"'
        t = rep(t, T('дом ' .. k .. '-класса'), to)
        t = rep(t, T('дом ' .. k .. ' класса'), to)
    end
    for _, w in ipairs({ 'Продам', 'Куплю' }) do
        for _, o in ipairs({ ' особняк', ' Особняк', ' дом особняк' }) do t = rep(t, T(w .. o), T(w .. ' дом класса "Особняк"')) end
    end
    t = t:gsub(T('с номером') .. ' "?(%d+)"?', '\185%1')
    t = t:gsub(' ' .. T('с евроремонтом') .. ' (' .. T('дом класса') .. ' "[^"]+")', ' %1 ' .. T('с евроремонтом'))
    -- п.5.9: количество гаражей не указывается («с 2х гаражом», «гаражом х6», «3 гаражами» -> «с гаражом»)
    local G, X = T('гараж') .. '[\224-\255]*', '[xX' .. T('хХ') .. ']'
    for _, num in ipairs({ '%d+' .. X, X .. '%d+', '%d+' }) do
        t = t:gsub(' ' .. num .. ' ' .. G, ' ' .. T('гаражом'))
    end
    for _, num in ipairs({ '%d+' .. X, X .. '%d+' }) do t = t:gsub('(' .. T('гаражом') .. ') ' .. num, '%1') end
    t = t:gsub(' ' .. T('и') .. ' ' .. T('гаражом'), ' ' .. T('с гаражом'))
    t = t:gsub('([^%s]+) ' .. T('гаражом'), function(w)
        if w ~= T('с') then return w .. ' ' .. T('с гаражом') end
    end)
    for _, p in ipairs({ { 'подвальное помещение', 'подвал' }, { 'подвальным помещением', 'подвалом' }, { 'подвального помещения', 'подвала' } }) do
        t = rep(t, T(p[1]), T(p[2]))
    end
    local head = T('Куплю подвал.')
    if t:sub(1, #head) == head then t = T('Куплю подвал в любой точке штата.') .. t:sub(#head + 1) end
    for _, w in ipairs({ 'биз.', 'бизнес.', 'п/п.' }) do
        local h = T('Куплю ' .. w)
        if t:sub(1, #h) == h then t = T('Куплю п/п любого типа в любой точке штата.') .. t:sub(#h + 1) end
    end
    return t
end

local function tuneFix(t) return (t:gsub('%[FT[%s%-/\\|]*PT%]', '[FT/PT]')) end

-- п.7.2: в/т на Nevada это ВОЗДУШНЫЙ транспорт (на 01 «в/т» = водный, воздушный «л/т»)
local BOATS = { 'Marquis', 'Jetmax', 'Speeder', 'Squalo', 'Tropic', 'Reefer', 'Dinghy', 'Predator', 'Launch', 'Coastguard' }
local function airFix(t)
    for _, b in ipairs(BOATS) do t = rep(t, T('в/т') .. ' "' .. b .. '"', T('т/с') .. ' "' .. b .. '"') end
    return rep(t, T('л/т'), T('в/т'))
end

-- номерные знаки (п.4.2, 4.4): с н/з "X777XX"
local function plateFix(t)
    t = t:gsub('" ' .. T('и') .. ' "([%a\192-\255]%d%d%d[%a\192-\255][%a\192-\255])"', '" ' .. T('с н/з') .. ' "%1"')
    t = t:gsub('" (' .. T('н/з') .. ' ")', '" ' .. T('с') .. ' %1')
    return t
end

-- коллекции (п.4.11): из коллекции "HW 2022"
local function collFix(t)
    if t:find(T('из коллекции'), 1, true) then
        t = t:gsub(' ' .. T('любой марки') .. ' (' .. T('из коллекции') .. ')', ' %1')
        t = t:gsub('(' .. T('из коллекции') .. ') ([%a][%a ]-%d%d%d%d)', '%1 "%2"')
    end
    return t
end

local function gpsFix(t)
    return (t:gsub('GPS: (%d+) ([>%-]) (%d+)', '[GPS %1%2%3]'))
end

-- автодома только с полным названием (п.4.10)
NVX.HOMES = { { 'Trailer Camper', 'trailer camper', 'трейлер кемпер' },
    { 'Volkswagen Camper 2', 'volkswagen camper', 'фольксваген кемпер', 'кемпер 2', 'camper 2' },
    { 'Fleetwood Bounder', 'fleetwood', 'bounder', 'флитвуд', 'баундер' },
    { 'Fiat Ducato Camper', 'ducato', 'дукато' }, { 'MAN TGE Camper', 'man tge', 'ман тге' } }
local function homeFix(t, ad)
    local head = t:match('^(%S+) ' .. T('а/д'))
    if not head then return t end
    local l = norm(ad)
    for _, h in ipairs(NVX.HOMES) do
        for i = 2, #h do
            if has(l, h[i]) then
                local at = t:find('%. ' .. T('Цена') .. ':') or t:find('%. ' .. T('Бюджет') .. ':')
                return head .. ' ' .. T('а/д') .. ' "' .. h[1] .. '"' .. (at and t:sub(at) or '')
            end
        end
    end
    return t
end

local function miscFix(t, ad)
    local l = norm(ad)
    if has(l, 'буллет 900', 'bullet 900', 'булка 900') and not t:find('"Bullet 900"', 1, true) then
        t = t:gsub('(%[%u+%]) 900"?', '%1')
        t = rep(t, '"Bullet"', '"Bullet 900"')
    end
    -- тэг коллекции не теряется (п.4.7-4.9): ставится после марки
    for _, g in ipairs({ { 'BP', ' бп ', ' bp ' }, { 'HW', ' хв ', ' hw ' }, { 'NY', ' нг ', ' ny ' } }) do
        if (has(l, g[2]) or has(l, g[3])) and not t:find('[' .. g[1], 1, true) and not t:find(g[1] .. ' 20', 1, true) then
            t = t:gsub('(' .. T('а/м') .. ' "[^"]+")', '%1 [' .. g[1] .. ']', 1)
        end
    end
    if has(l, 'такси') and has(l, 'звон') and t:find('^' .. T('Работает такси')) and not has(lo(t), 'звон') then
        t = t:gsub('[%.!%s]+$', '') .. T('. Звоните!')
    end
    t = t:gsub('(%[%u+%])%s+%1', '%1')
    -- игрок написал «а м», «а с» без черты: не оставляем дубль перед префиксом
    for _, d in ipairs({ { 'а м', 'а/м' }, { 'а с', 'а/с' }, { 'к с', 'к/с' }, { 'м ц', 'м/ц' }, { 'л т', 'в/т' } }) do
        t = rep(t, ' ' .. T(d[1]) .. ' ' .. T(d[2]) .. ' ', ' ' .. T(d[2]) .. ' ')
    end
    return t
end

-- мелочи по ПРО: цена за единицу, «на ваш», «а/м любой», евроремонт, гаражные места, тип п/п в кавычках
local BIZ = { { 'АЗС', 'азс', 'АЗС' }, { 'Пиццерия', 'пиццерию', 'пиццерия', 'пиццерии' }, { 'Бар', 'бар' }, { '24/7', '24/7' } }
local function ruleFix(t, ad)
    for _, p in ipairs({ { 'Познакомлюсь с парнем', 'Ищу парня' }, { 'Познакомлюсь с девушкой', 'Ищу девушку' } }) do
        t = rep(t, T(p[1]), T(p[2]))
    end
    if t:find('^' .. T('Ищу')) and norm(ad):find(T('при встрече'), 1, true) and not t:find(T('при встрече'), 1, true) then
        t = t:gsub('[%.%s]+$', '') .. T('. О себе: при встрече')
    end
    -- «Бар" "Alhambra"»: лишний союз между двумя названиями, которого не было в исходнике
    if tostring(ad):find('" "', 1, true) then t = rep(t, '" ' .. T('и') .. ' "', '" "') end
    t = t:gsub(T('Цена') .. ': (%d[%d%.]*%$) ' .. T('за') .. ' ([\224-\255]+)', function(v, u) return T('Цена за') .. ' ' .. u .. ': ' .. v end)
    local l = norm(ad)
    if t:find(T('пули'), 1, true) and has(l, ' по ') and t:find(T('штук'), 1, true) then t = rep(t, T('Цена') .. ':', T('Цена за пулю') .. ':') end
    t = rep(t, T(' на и '), T(' на '))
    t = rep(t, T('любую а/м любой марки'), T('а/м любой'))
    t = rep(t, T('с улучшениями'), T('с евроремонтом'))
    t = t:gsub(T('гаражом') .. ' ' .. T('на') .. ' %d+ ' .. T('мест') .. '[\224-\255]*', T('гаражом'))
    for _, b in ipairs(BIZ) do
        for i = 2, #b do
            local w = b[i]:find('[\128-\255]') and T(b[i]) or b[i]
            t = t:gsub('(' .. T('п/п') .. ') ' .. w:gsub('%p', '%%%0') .. '%f[%z%s%.]', '%1 "' .. T(b[1]) .. '"')
        end
    end
    if t:find('^' .. T('Обменяю п/п')) then t = rep(t, T(' на бар '), T(' на "Бар" ')) end
    return t
end

local STEPS = { ruleFix, gunFix, houseFix, tuneFix, airFix, plateFix, collFix, gpsFix, homeFix, miscFix }
function NVX.post(text, ad)
    if type(text) ~= 'string' or text == '' then return text end
    local t = text
    for _, fn in ipairs(STEPS) do
        local ok, r = pcall(fn, t, ad)
        if ok and type(r) == 'string' and r ~= '' then t = r end
    end
    return trim((t:gsub('%s+', ' ')))
end

function NVX.pre(ad)
    local a = tostring(ad or ''):gsub('/[Gg][Pp][Ss]', 'GPS')
    for _, w in ipairs({ 'батл паса', 'батл пасса', 'батлпаса', 'баттл паса', 'батл пас' }) do a = a:gsub(T(w), T('бп')) end
    return a
end
local origFix = fixText
function fixText(ad, opts)
    local text, notes, info = origFix(NVX.pre(ad), opts)
    NVX.forbid(ad, notes, info)
    local oks, sp = pcall(NVX.special, ad)
    if oks and sp then return sp, notes, info end
    if type(text) == 'string' and text ~= '' then
        local ok, t = pcall(NVX.post, text, ad)
        if ok and type(t) == 'string' and t ~= '' then text = t end
    end
    return text, notes, info
end
local origBV = buildVariants
function buildVariants(ad)
    local res, notes, info = origBV(NVX.pre(ad))
    NVX.forbid(ad, notes, info)
    local plain = trim((stripColors(ad or ''):gsub('%s+', ' ')))
    local oks, sp = pcall(NVX.special, ad)
    for _, v in ipairs(res or {}) do
        if not v.mem and not v.src and trim(v.text or '') ~= plain then
            if oks and sp then v.text = sp
            else
                local ok, t = pcall(NVX.post, v.text, ad)
                if ok and type(t) == 'string' and t ~= '' then v.text = t end
            end
        end
    end
    return res, notes, info
end
