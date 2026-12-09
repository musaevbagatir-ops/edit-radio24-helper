-- radio24/edit/processing/safety.lua: СТРАХОВКА результата для всех серверов. Грузится после профилей серверов.
-- Ничего не оформляет по ПРО, только не даёт выдать испорченный текст: чинит битые кавычки, возвращает потерянные GPS, часы купона и «Мы у дома»,
-- а при поломке структуры отдаёт исходник и пишет «Проверь вручную». Пометки не блокируют отправку.
SAFE = {}

local function rep(t, a, b)
    local out, pos = {}, 1
    while true do
        local i, j = t:find(a, pos, true)
        if not i then break end
        out[#out + 1] = t:sub(pos, i - 1); out[#out + 1] = b; pos = j + 1
    end
    out[#out + 1] = t:sub(pos)
    return table.concat(out)
end

-- кавычки непарные или внутри названия оказался префикс (а/с "Механические а/с "крылья")
function SAFE.broken(t)
    local _, n = t:gsub('"', '')
    if n % 2 == 1 then return true end
    local i = 0
    for seg in (t .. '"'):gmatch('([^"]*)"') do
        i = i + 1
        if i % 2 == 0 and seg:find('[\224-\255]/[\224-\255] $') then return true end
    end
    return false
end

local function beforePrice(t, ins)
    local a = t:find('%. ' .. T('Цена')) or t:find('%. ' .. T('Бюджет'))
    if a then return t:sub(1, a - 1) .. ins .. t:sub(a) end
    return (t:gsub('[%.%s]+$', '')) .. ins
end

function SAFE.fix(text, ad)
    local warn
    if type(text) ~= 'string' or text == '' or type(ad) ~= 'string' then return text end
    local src = trim((stripColors(ad):gsub('%s+', ' ')))
    local t = text
    -- задвоения
    t = rep(t, T(' с с '), T(' с '))
    t = t:gsub('("%d+")"', '%1')
    t = rep(t, T('для бластера для бластера'), T('для бластера'))
    t = rep(t, T('для бластеров для бластеров'), T('для бластеров'))
    if NVX and NVX.post and t ~= text then t = NVX.post(t, ad) end
    -- сломанная структура: лучше исходник, чем испорченный текст
    if SAFE.broken(t) and not SAFE.broken(src) then
        t = up(src:sub(1, 1)) .. src:sub(2)
        local buy = t:find('^' .. T('Куплю'))
        if (buy or t:find('^' .. T('Продам'))) and not (lo(t):find(T('цена'), 1, true) or lo(t):find(T('бюджет'), 1, true)) then
            t = (t:gsub('[%.%s]+$', '')) .. T(buy and '. Бюджет: свободный' or '. Цена: договорная')
        end
        for _, X in ipairs({ FLX or false, HWX or false, NVX or false }) do   -- исходник оформляем по правилам СВОЕГО сервера
            if X and X.post then
                local ok, r = pcall(X.post, t, ad)
                if ok and type(r) == 'string' and r ~= '' and not SAFE.broken(r) then t = r end
            end
        end
        warn = T('Проверь вручную: автоправка испортила бы название, оставлен исходный текст')
    end
    -- часы купона не меняем, если игрок их указал
    local H = '(%d+)%s?' .. T('ч')
    local h = lo(src):match(H)
    if h and lo(src):find(T('купон'), 1, true) then
        t = t:gsub('(' .. T('на') .. ' )%d+(' .. T('ч') .. ')', '%1' .. h .. '%2')
    end
    -- семья: «Мы у дома ...» из исходника не теряется
    local tail = src:match(T('родственников') .. '%.%s*(' .. T('Мы') .. ' .+)$')
    if tail and not t:find(T('Мы '), 1, true) then t = (t:gsub('[%.%s]+$', '')) .. '. ' .. tail end
    -- GPS не должен пропадать
    local gps = src:match('%[[Gg][Pp][Ss][^%]]*%d[^%]]*%]')
    if gps and not lo(t):find('gps', 1, true) then t = beforePrice(t, '. ' .. (gps:gsub('[Gg][Pp][Ss]', 'GPS'))) end
    -- цена была числом, а стала «договорная»: только предупреждаем
    local l = lo(src)
    if (src:find('%d[%d%.]%d%d%$') or src:find('%$%d')) and t:find(T(': договорная'), 1, true)
        and not (l:find(T('торг'), 1, true) or l:find(T('договор'), 1, true)) then
        warn = warn or T('Проверь цену: в исходнике есть сумма, а в тексте «договорная»')
    end
    return t, warn
end

local function addNote(notes, w)
    if type(notes) ~= 'table' or not w then return end
    for _, n in ipairs(notes) do if n == w then return end end
    notes[#notes + 1] = w
end

-- только итог buildVariants: промежуточный текст fixText следующие шаги ещё могут поправить сами
local origBV = buildVariants
function buildVariants(ad)
    local res, notes, info = origBV(ad)
    local plain = trim((stripColors(ad or ''):gsub('%s+', ' ')))
    for _, v in ipairs(res or {}) do
        if not v.mem and not v.src and not v.raw and trim(v.text or '') ~= plain then
            local ok, t, w = pcall(SAFE.fix, v.text, ad)
            if ok and type(t) == 'string' then v.text = t; addNote(notes, w) end
        end
    end
    return res, notes, info
end
