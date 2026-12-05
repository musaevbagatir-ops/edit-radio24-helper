-- radio24/server/hw/hw_03_post.lua: профиль Hawaii (04): постобработка итога поверх разбора 01 (HWX.post), купоны [Бонусный]/[Скидочный], набор, обёртки fixText/buildVariants. Только при R24_SERVER == 'hw'.
-- Принцип: всё, чего нет в ПРО 04, делает общий разбор 01 без изменений. Здесь только отличия 04 (№ вместо «номер», комфорт-класса, п/п "Любой", купоны, чай/пули/ЛСД, [FT/PT], «или», «с ковшом», GPS, набор).
if R24_SERVER ~= 'hw' then return end
HWX = HWX or {}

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
-- вставка перед "Цена:"/"Бюджет:" (или в конец)
local function beforePrice(t, ins)
    local lt = lo(t)
    local a1 = lt:find('. ' .. T('цена'), 1, true)
    local a2 = lt:find('. ' .. T('бюджет'), 1, true)
    local at = (a1 and a2 and math.min(a1, a2)) or a1 or a2
    if at then return t:sub(1, at - 1) .. ins .. t:sub(at) end
    return t .. ins
end
-- фраза целым словом (границы по буквам)
local function findPhrase(lowText, lowPhrase)
    local pos = 1
    while true do
        local a, b = lowText:find(lowPhrase, pos, true)
        if not a then return nil end
        local pc, nc = lowText:sub(a - 1, a - 1), lowText:sub(b + 1, b + 1)
        if (a == 1 or not isLetter(pc)) and (nc == '' or not isLetter(nc)) then return a, b end
        pos = b + 1
    end
end
local function cutPhrase(text, phrase)
    local lt, lp = lo(text), lo(phrase)
    local out, pos = {}, 1
    while true do
        local a, b = lt:find(lp, pos, true)
        if not a then break end
        local pc, nc = text:sub(a - 1, a - 1), text:sub(b + 1, b + 1)
        local okb = (a == 1 or not isLetter(pc)) and (nc == '' or not isLetter(nc))
        out[#out + 1] = text:sub(pos, a - 1)
        if not okb then out[#out + 1] = text:sub(a, b) end
        pos = b + 1
    end
    out[#out + 1] = text:sub(pos)
    return (table.concat(out):gsub('%s%s+', ' '))
end

-- ДОПОЛНЕНИЯ, которые ПРО 04 разрешает писать после марки/тэга (пр. «нг с ковшом»). Список можно дополнять.
-- Фраза вырезается из исходника до разбора (чтобы её не испортил разбор и не удалил анализатор лишних слов) и ставится обратно перед ценой.
HWX.EXTRAS = { 'с ковшом' }

function HWX.pre(ad)
    if type(ad) ~= 'string' or ad == '' then return ad end
    local a = ad
    for _, p in ipairs(HWX.EXTRAS) do a = cutPhrase(a, T(p)) end
    for _, w in ipairs({ 'беху', 'бэху', 'беха', 'бэха' }) do a = repI(a, T(w .. ' м5'), T('бмв м5')) end
    a = repI(a, T('нитро и пт'), T('фт пт'))          -- вместе с пт это [FT/PT]
    a = repI(a, T('пт и нитро'), T('фт пт'))
    -- общий разбор знает костюм только как «к/с»: «к/т» игрока подаём так, HWX.post вернёт «к/т»
    a = repI(repI(a, T('к/т'), T('к/с')), T('к\\т'), T('к/с'))
    return a
end

-- ===== шаги постобработки (каждый безопасен: ошибка шага не ломает остальные) =====
local function cleanFix(t) return (t:gsub('%[%]%s*', '')) end

-- номер дома: «с №63» (у 01: с номером "63")
local function numFix(t)
    t = t:gsub(T('с номером') .. ' "(%d+)"', T('с №') .. '%1')
    t = t:gsub(T('с номером') .. ' (%d+)', T('с №') .. '%1')
    return t
end

-- класс дома по ПРО 04 (п.3.1.6): комфорт-класса
local function classFix(t) return repI(t, T('комфорт класса'), T('комфорт-класса')) end

-- покупка предприятия без типа (п.3.3.4): п/п "Любой"
local function bizAnyFix(t)
    t = rep(t, T('любое п/п в любой точке штата'), T('п/п "Любой"'))
    t = rep(t, T('п/п любого типа в любой точке штата'), T('п/п "Любой"'))
    t = rep(t, T('п/п любого типа'), T('п/п "Любой"'))
    return t
end

-- в примерах ПРО 04 гора пишется «г. Vinewood»
local function vineFix(t)
    for _, g in ipairs({ 'горе', 'горы', 'гору' }) do t = repI(t, T(g) .. ' vinewood', T('г.') .. ' Vinewood') end
    return t
end

-- тюнинг: [FT/PT] (у 02 [FT | PT])
local function tuneFix(t) return (t:gsub('%[FT[%s%-/|]*PT%]', '[FT/PT]')) end

-- покупка одного из нескольких т/с: «или» (п.2.17, пример: Куплю а/м "Shamal" или "Duster")
local function orFix(t, ad)
    local first = lo(t:match('^(%S+)') or '')
    if first == T('куплю') and lo(tostring(ad or '')):find(' ' .. T('или') .. ' ', 1, true) then
        t = t:gsub('" ' .. T('и') .. ' "', '" ' .. T('или') .. ' "')
        t = t:gsub('" ' .. T('и') .. ' ([\224-\255]/[\224-\255] ")', '" ' .. T('или') .. ' %1')
    end
    return t
end

-- пули: цена за пулю (пример 3.4.1)
local function bulletFix(t)
    if t:find(T('пул'), 1, true) and lo(t):find(T('бластер'), 1, true) then t = rep(t, T('за штуку'), T('за пулю')) end
    return t
end

-- чай: количество и цена в пакетиках (п.3.4.3-3.4.4)
local function chaiFix(t)
    if lo(t):find(T('чай'), 1, true) then
        t = rep(t, T('за пачку'), T('за пакетик'))
        for _, w in ipairs({ 'пачек', 'пачки', 'пачка', 'пачку', 'пачке' }) do
            t = t:gsub('(%d[%d%.]*) ' .. T(w), '%1 ' .. T('пакетиков'))
        end
    end
    return t
end

-- ЛСД = наборы конфет, цена за упаковку (п.2.11, пример 3.4.4)
local function candyFix(t, ad)
    if not lo(t):find(T('наборы конфет'), 1, true) then return t end
    t = rep(t, T('за штуку'), T('за упаковку'))
    if not t:find(T('за упаковку'), 1, true) then
        local la = lo(tostring(ad or ''))
        if la:find(' ' .. T('по') .. ' ', 1, true) or la:find(' ' .. T('за') .. ' ', 1, true) then
            t = t:gsub('(' .. T('Цена') .. ': %d[%d%.]*%$)%s*$', '%1 ' .. T('за упаковку'))
        end
    end
    return t
end

-- GPS в квадратных скобках, как в примерах 04: [GPS 3>10]
local function gpsFix(t) return (t:gsub('GPS: (%d+) [>%-] (%d+)', '[GPS %1>%2]')) end

-- «с ковшом» и другие разрешённые дополнения: после марки/тэга, перед ценой
local function extraFix(t, ad)
    local la = lo(tostring(ad or ''))
    for _, p in ipairs(HWX.EXTRAS) do
        local ph = T(p)
        if findPhrase(la, lo(ph)) and not lo(t):find(lo(ph), 1, true) then t = beforePrice(t, ' ' .. ph) end
    end
    return t
end

-- ===== КУПОНЫ ПРО 04 (разд. 3.7): Продам/Куплю купон [Бонусный|Скидочный]. "Название. Время/Множитель". Цена/Бюджет =====
local function hoursWord(n)
    local k = tonumber(n) or 0
    local m10, m100 = k % 10, k % 100
    if m10 == 1 and m100 ~= 11 then return T('час') end
    if m10 >= 2 and m10 <= 4 and (m100 < 12 or m100 > 14) then return T('часа') end
    return T('часов')
end
local function addUniq(list, n)
    if n == '' then return end
    for _, e in ipairs(list) do if e == n then return end end
    list[#list + 1] = n
end
local function couponFix(t, ad)
    local low0 = lo(stripColors(tostring(ad or '')))
    if not low0:find(T('купон'), 1, true) then return t end
    local verb, name, rest = t:match('^(%S+) ' .. T('купон') .. ' "([^"]*)"(.*)$')
    if not verb and not t:find('[', 1, true) then        -- общий разбор не подобрал название («на акс 15%»)
        local v, tail = t:match('^(%S+) ' .. T('купон') .. '(.*)$')
        if v then
            local at = tail:find('%. ' .. T('Цена') .. ':') or tail:find('%. ' .. T('Бюджет') .. ':')
            verb, name, rest = v, '', at and tail:sub(at) or ''
        end
    end
    if not verb then return t end                       -- уже в формате 04 или не купон
    local lv = lo(verb)
    local sale = (lv == T('продам'))
    if not sale and lv ~= T('куплю') then return t end
    local l = ' ' .. (low0:gsub('[%.,;!%?:]', ' ')) .. ' '
    local X = '[x' .. T('х') .. ']'
    local function has(...)
        for _, w in ipairs({ ... }) do if l:find(T(w), 1, true) then return true end end
        return false
    end
    local mults, pcts = {}, {}
    for n in l:gmatch('%s' .. X .. '%s?(%d+)') do addUniq(mults, n) end
    if #mults == 0 then for n in l:gmatch('%s(%d+)%s?' .. X .. '%s') do addUniq(mults, n) end end
    for n in l:gmatch('(%d+)%s?%%') do addUniq(pcts, n) end
    for n in l:gmatch('(%d+)%s?' .. T('процент')) do addUniq(pcts, n) end
    local tgtVeh = has(' тс ', ' т/с ', 'транспорт', 'машин', 'авто')
    local tgtAcc = (not tgtVeh) and has(' ас ', ' а/с ', 'аксесс', ' акс ')   -- «акс» = аксессуары
    local tgtClo = (not tgtVeh) and (not tgtAcc) and has('одежд')
    local hint = (#pcts > 0) or has('скидк', 'скидоч') or tgtVeh or tgtAcc or tgtClo
    if hint then                                        -- «25 или 15 процентов на тс»: голые 15/25 тоже скидка
        for st, num, en in low0:gmatch('()(%d+)()') do
            local bef, aft = low0:sub(st - 1, st - 1), low0:sub(en, en)
            if (num == '15' or num == '25') and not bef:match('[%.,%d]') and not aft:match('[%.,]%d') then addUniq(pcts, num) end
        end
    end
    local disc = (#pcts > 0) or has('скидк', 'скидоч')
    local fs = has('стрельб', ' тир ')
    local fz = has(' зп ', 'зарплат', 'зарпл')
    local fo = has('опыт')
    local fw = (not fz) and has('навык', 'скилл', 'работ', 'прокач')
    local nk = (fs and 1 or 0) + (fz and 1 or 0) + (fo and 1 or 0) + (fw and 1 or 0)
    local tag, nm
    if disc then
        if nk > 0 then return t end                     -- п.4.9: скидочный + бонусный в одном купоне = некорректное
        table.sort(pcts, function(a, b) return tonumber(a) < tonumber(b) end)
        if #pcts == 0 then
            local p = name:match('(%d+)%%?$')
            if p and lo(name):find(T('скидоч'), 1, true) then pcts[1] = p end
        end
        local tgt = (tgtVeh and T('транспорт')) or (tgtAcc and T('аксессуары')) or (tgtClo and T('одежду')) or nil
        if #pcts >= 2 then
            nm = table.concat(pcts, ' ' .. T('либо') .. ' ') .. '%'
            if tgt then nm = nm .. ' ' .. T('на') .. ' ' .. tgt end
        elseif #pcts == 1 then
            if tgt then nm = T('На') .. ' ' .. tgt .. '. ' .. pcts[1] .. '%' else nm = T('Скидка') .. ' ' .. pcts[1] .. '%' end
        elseif tgt then
            nm = T('На') .. ' ' .. tgt
        else
            return t
        end
        tag = T('Скидочный')
    elseif nk > 0 then
        if nk > 1 then return t end                     -- п.4.5: несколько видов купонов нельзя
        local kind, where = nil, ''
        if fs then kind = T('Прокачка навыков стрельбы')
        elseif fz then
            kind = T('Зарплата')
            if has('фракц', 'фрак') then where = ' ' .. T('во фракциях') elseif has('работ') then where = ' ' .. T('на работе') end
        elseif fo then kind = T('Опыт')
        else kind = T('Прокачка навыков работы') end
        if #mults == 0 then
            local m = name:match('[' .. T('Хх') .. 'Xx](%d+)')   -- множитель из названия 01 (там по умолчанию Х2)
            if m then mults[1] = m end
        end
        local ms = {}
        for _, m in ipairs(mults) do ms[#ms + 1] = T('Х') .. m end
        local multStr = table.concat(ms, ' ' .. T('либо') .. ' ')
        local hrs = l:match('(%d+)%s?' .. T('час')) or l:match('(%d+)%s?' .. T('ч') .. '%s')
        if not hrs and sale then                        -- п.4.2: при продаже срок указывается обязательно (по списку 01: зп 3 ч, опыт 6 ч)
            if fz then hrs = '3' elseif fo then hrs = '6' end
        end
        local timeStr = hrs and (T('На') .. ' ' .. hrs .. ' ' .. hoursWord(hrs)) or nil
        if #mults >= 2 then
            nm = multStr .. ' ' .. lo(kind) .. where
        else
            nm = kind .. where
            if #mults == 1 then nm = nm .. '. ' .. multStr end
        end
        if timeStr then nm = nm .. '. ' .. timeStr end
        tag = T('Бонусный')
    else
        return t
    end
    return verb .. ' ' .. T('купон') .. ' [' .. tag .. ']. "' .. nm .. '"' .. rest
end

-- костюм: у 04 префикс к/т вместо к/с (как купоны: меняется только на 04)
local function ktFix(t) return rep(t, T('к/с'), T('к/т')) end

-- правки по отчёту /adtest 04 (последний шаг; повторный прогон текст не меняет)
local function reportFix(t, ad)
    local la = lo(tostring(ad or ''))
    local first = t:match('^(%S+)') or ''
    -- «фуловый» у дома -> «с евроремонтом»
    if lo(t):find(T('дом'), 1, true) or lo(t):find(T('особняк'), 1, true) then
        for _, w in ipairs({ 'фулловый', 'фуловый', 'фулловая', 'фуловая' }) do t = repI(t, T(w), T('с евроремонтом')) end
    end
    -- «или» и добавленное следом «и»: остаётся только «или»
    t = rep(t, T(' или и '), T(' или '))
    -- покупка бизнеса без типа
    if first == T('Куплю') then
        for _, w in ipairs({ 'бизнес', 'биз' }) do
            local head = T('Куплю ' .. w)
            local nxt = t:sub(#head + 1, #head + 1)
            if lo(t:sub(1, #head)) == lo(head) and (nxt == '' or nxt == '.') then
                t = T('Куплю п/п "Любой"') .. t:sub(#head + 1)
                break
            end
        end
    end
    -- чай без количества, но с ценой за пакетик
    t = rep(t, T('чай в большом кол-ве'), T('чай в большом количестве'))
    local bare = T('Продам чай. Цена:')
    if t:sub(1, #bare) == bare and t:find(T('за пакетик'), 1, true) then
        t = T('Продам чай в большом количестве. Цена:') .. t:sub(#bare + 1)
    end
    -- запятая перед «лавка №»
    t = t:gsub('([^,%.%s]) (' .. T('лавка') .. ' \185)', '%1, %2')
    -- «а/с» повторяется перед вторым названием
    t = t:gsub('(' .. T('а/с') .. ' "[^"]*" ' .. T('и') .. ') "', '%1 ' .. T('а/с') .. ' "')
    -- Мэрия с большой буквы
    for _, w in ipairs({ 'ия', 'ии', 'ию', 'ией' }) do t = rep(t, T('мэр' .. w), T('Мэр' .. w)) end
    -- VIP особняк -> «Особняк»
    if la:find('vip ' .. T('особняк'), 1, true) or la:find(T('вип особняк'), 1, true) then
        t = rep(t, T('особняк'), T('Особняк'))
    end
    -- «Любой» перед сокращением категории: без кавычек (п/п "Любой" не затрагивается)
    t = t:gsub('"' .. T('Любой') .. '" ([\224-\255]/[\224-\255])', T('любой') .. ' %1')
    -- «а/с и к/т»: союз из исходника не теряется
    local as, kt = T('а/с'), T('к/т')
    if la:find(as .. ' ' .. T('и') .. ' ', 1, true) then t = rep(t, as .. ' ' .. kt, as .. ' ' .. T('и') .. ' ' .. kt) end
    -- обмен: «с доплатой» всегда
    if first == T('Обменяю') and not t:find(T('доплат'), 1, true) then t = beforePrice(t, T(' с доплатой')) end
    return t
end

local STEPS = { cleanFix, ktFix, couponFix, numFix, classFix, bizAnyFix, vineFix, tuneFix, orFix, bulletFix, chaiFix, candyFix, gpsFix, extraFix, reportFix }
function HWX.post(text, ad)
    if type(text) ~= 'string' or text == '' then return text end
    local t = text
    for _, fn in ipairs(STEPS) do
        local ok, r = pcall(fn, t, ad)
        if ok and type(r) == 'string' and r ~= '' then t = r end
    end
    return trim((t:gsub('%s+', ' ')))
end

-- ===== НАБОР (разд. 3.4.5, 3.5): банда/якудза -> прикрытие, формат [GPS 1-2]; семья -> «Проходит набор в семью» =====
-- keys - как пишет игрок, pre - что проходит, name - название заведения. Список можно дополнять.
HWX.CRIME = {
    { keys = { 'якудза', 'якудзу', 'якудзы', 'якудзе', 'yakuza' }, pre = 'собеседование в суши-бар ', name = 'Wasabi' },
    { keys = { 'грув стрит', 'гроув стрит', 'грув', 'гроув', 'grove' }, pre = 'заселение в мотель ', name = 'Ganton' },
    { keys = { 'баллас', 'баллазы', 'балласы', 'ballas' }, pre = 'заселение в мотель ', name = 'Glen Park' },
    { keys = { 'рифа', 'rifa' }, pre = 'заселение в мотель ', name = 'Idlewood' },
    { keys = { 'вагос', 'вагосы', 'vagos' }, pre = 'заселение в мотель ', name = 'East Beach' },
    { keys = { 'ацтек', 'ацтеки', 'ацтекас', 'aztec' }, pre = 'заселение в мотель ', name = 'El Corona' },
}
function HWX.crime(ad)
    local la = lo(tostring(ad or ''))
    if not (la:find(T('набор'), 1, true) or la:find(T('собес'), 1, true)) then return nil end
    local x, y = la:match('gps%D-(%d+)%s*[>%-%s]%s*(%d+)')
    if not x then x, y = la:match(T('гпс') .. '%D-(%d+)%s*[>%-%s]%s*(%d+)') end
    if not x then return nil end
    for _, e in ipairs(HWX.CRIME) do
        for _, k in ipairs(e.keys) do
            local a = la:find(T(k), 1, true)
            if a and (a == 1 or not isLetter(la:sub(a - 1, a - 1))) then
                return T('Проходит ') .. T(e.pre) .. '"' .. e.name .. '". [GPS ' .. x .. '-' .. y .. ']'
            end
        end
    end
    return nil
end

-- семья: у 01 «Семья "X" ищет дальних родственников. ...», у 04 «Проходит набор в семью "X". Место встречи: ...»
local NOM = {}
for k, v in pairs({ ['маяке'] = 'маяк', ['маяку'] = 'маяк' }) do NOM[T(k)] = T(v) end
local origFam = familyFix
if type(origFam) == 'function' then
    function familyFix(text, ad)
        local t, changed = origFam(text, ad)
        if type(t) == 'string' then
            local fam, key = T('семья'), T('ищет дальних родственников')
            local lt = lo(t)
            if lt:sub(1, #fam) == fam then
                local a, b = t:find('^%S+%s+"[^"]+"')
                if a and lt:sub(b + 2, b + 1 + #key) == key then
                    local nm = t:match('"([^"]+)"')
                    local tail = trim((t:sub(b + 2 + #key):gsub('^[%.%s]+', '')))
                    local out = T('Проходит набор в семью') .. ' "' .. nm .. '"'
                    if tail ~= '' then
                        local place = tail:match('^' .. T('Мы у') .. '%s+(.+)$')
                        local p2 = tail:match('^' .. T('На') .. '%s+(%S+)$')
                        if place then tail = T('Место встречи') .. ': ' .. T('у') .. ' ' .. place
                        elseif p2 then tail = T('Место встречи') .. ': ' .. (NOM[lo(p2)] or p2) end
                        out = out .. '. ' .. tail
                    end
                    return out, true
                end
            end
        end
        return t, changed
    end
end

-- «собес/набор в фаму "X" на маяке» -> набор в семью (только понятное окончание, иначе общий разбор)
function HWX.famInvite(ad)
    local a = trim((stripColors(tostring(ad or '')):gsub('%s+', ' ')))
    local la = lo(a)
    if not (la:find('^' .. T('собес')) or la:find('^' .. T('набор'))) then return nil end
    if not (la:find(T(' в фаму '), 1, true) or la:find(T(' в семью '), 1, true)) then return nil end
    local nm, tail = a:match('"([^"]+)"(.*)$')
    if not nm then return nil end
    tail = trim((lo(tail):gsub('[%.,!]', ' '):gsub('%s+', ' ')))
    local out = T('Проходит набор в семью') .. ' "' .. nm .. '"'
    if tail == '' then return out end
    if tail == T('на маяке') or tail == T('у маяка') then return out .. T('. Место встречи: маяк') end
    return nil
end

-- заметки, потерявшие смысл после доработки текста
local function dropNotes(notes, part)
    if type(notes) ~= 'table' then return end
    for i = #notes, 1, -1 do
        if tostring(notes[i]):find(T(part), 1, true) then table.remove(notes, i) end
    end
end

-- обёртки: fixText (до разбора вырезаются «дополнения», после - HWX.post и набор) и buildVariants (повторный проход по вариантам)
local origFix = fixText
function fixText(ad, opts)
    local ad0 = ad
    local okp, adp = pcall(HWX.pre, ad)
    if okp and type(adp) == 'string' and adp ~= '' then ad = adp end
    local text, notes, info = origFix(ad, opts)
    if type(text) == 'string' and text ~= '' then
        local ok, t = pcall(HWX.post, text, ad0)
        if ok and type(t) == 'string' and t ~= '' then text = t end
    end
    local okc, ct = pcall(HWX.crime, ad0)
    if okc and type(ct) == 'string' and ct ~= '' then text = ct end
    local okf, ft = pcall(HWX.famInvite, ad0)
    if okf and type(ft) == 'string' then text = ft; dropNotes(notes, 'тип сделки не определён') end
    if type(text) == 'string' and text:find(T('купон ['), 1, true) then dropNotes(notes, 'не удалось определить название бонуса') end
    return text, notes, info
end
local origBV = buildVariants
function buildVariants(ad)
    local res, notes, info = origBV(ad)
    local plain = trim((stripColors(ad or ''):gsub('%s+', ' ')))
    local okf, ft = pcall(HWX.famInvite, ad)
    for _, v in ipairs(res or {}) do
        if not v.mem and not v.src and trim(v.text or '') ~= plain then
            local ok, t = pcall(HWX.post, v.text, ad)
            if ok and type(t) == 'string' and t ~= '' then v.text = t end
            if okf and type(ft) == 'string' then v.text = ft end
        end
    end
    return res, notes, info
end
