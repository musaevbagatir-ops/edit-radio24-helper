-- radio24/server/nv/nv_02_dict_data.lua: профиль Nevada (03): словарь, префиксы, WARN, перенос данных Техаса. Только при R24_SERVER == 'nv'.
if R24_SERVER ~= 'nv' then return end

-- 1) сокращения ПРО 03 (раздел 7)
for _, a in ipairs({ 'с/в', 'а/д', 'с/о', 'в/ч', 'в/т', 'к/с', 'с/к' }) do
    local have = false
    for _, x in ipairs(ABBR) do if x == T(a) then have = true end end
    if not have then ABBR[#ABBR + 1] = T(a) end
end

-- 2) разговорные названия машин из списка RealCars (раздел 8)
local CARS = {
    ['BMW M5'] = { 'бмв м5' },
    ['BMW M5 F90'] = { 'бмв м5 ф90', 'бмв м5 f90', 'м5 ф90' },
    ['Toyota Camry V6'] = { 'камри в6', 'камри v6', 'тойота камри', 'камри' },
    ['Porsche Taycan'] = { 'порше тайкан', 'тайкан' },
    ['Porsche Cayenne'] = { 'порше кайен', 'кайен', 'каен' },
    ['Lamborghini Urus'] = { 'ламборгини урус', 'ламба урус', 'урус' },
    ['Mercedes-Benz G65'] = { 'гелик', 'гелика', 'гелендваген', 'мерс г65' },
    ['Cadillac Escalade'] = { 'кадиллак эскалейд', 'эскалейд', 'эскалада' },
    ['Lexus LX 570'] = { 'лексус лх570', 'лексус лх 570', 'лх570' },
    ['Mazda RX7'] = { 'мазду рх7', 'мазда рх7', 'мазду rx7', 'мазда rx7', 'рх7' },
    ['BMW 5 E34'] = { 'бмв м5 е34', 'бмв е34', 'м5 е34', 'бмв 5 е34' },
    ['BMW 3 E30'] = { 'бмв е30', 'бмв 3 е30' },
    ['Nissan Skyline'] = { 'ниссан скайлайн', 'скайлайн', 'nissan skyline' },
    ['Toyota Land Cruiser 200'] = { 'крузак 200', 'крузер 200', 'ленд крузер 200' },
    ['Lada Priora'] = { 'лада приора', 'приора', 'приору' },
    ['Tesla Cybertruck'] = { 'кибертрак', 'сайбертрак' },
    ['Chevrolet Camaro SS'] = { 'камаро', 'шевроле камаро' },
    ['Ford Mustang Premium'] = { 'мустанг', 'форд мустанг' },
    ['Audi RSQ8'] = { 'ауди рску8', 'рску8' },
    ['Toyota Supra A80'] = { 'тойота супра', 'супра', 'супру' },
    ['Dodge Challenger'] = { 'додж челленджер', 'челленджер' },
    ['Volvo XC90'] = { 'вольво хс90', 'хс90' },
}
for name, keys in pairs(CARS) do
    for _, k in ipairs(keys) do add(k, 'а/м "' .. name .. '"', nil, 'veh') end
end

-- 3) предупреждения по пунктам ПРО 03
do
    local newW = {
        { 'кредит', 'объявления о кредиторах запрещены (п.2.16)' },
        { 'займ', 'объявления о кредиторах запрещены (п.2.16)' },
        { 'медкарт', 'покупка мед. карт и лицензий запрещена (п.2.15)' },
        { 'мед карт', 'покупка мед. карт и лицензий запрещена (п.2.15)' },
        { 'лицензи', 'покупка мед. карт и лицензий запрещена (п.2.15)' },
        { 'не голосуй', 'анти-пиар запрещён (п.2.21)' },
        { 'не покупайте', 'анти-пиар запрещён (п.2.21)' },
        { '18+', 'контент 18+ запрещён (п.2.25)' },
    }
    for i = #WARN, 1, -1 do WARN[i] = nil end
    for _, w in ipairs(newW) do WARN[#WARN + 1] = { T(w[1]), T(w[2]) } end
end

-- 4) один раз: накопленная база Техаса копируется в данные Nevada (дальше она своя)
pcall(function()
    for block, list in pairs({ learning = { 'names', 'people', 'cats', 'catpref' }, processing = { 'trules', 'strays', 'tags' } }) do
        for _, n in ipairs(list) do
            local file = 'radio24_' .. n .. '.txt'
            local dst = cfgPath(file)
            local f = io.open(dst, 'rb')
            if f then f:close()
            else
                local src = io.open(CFG_ROOT .. block .. CFG_SEP .. file, 'rb')
                if src then
                    local s = src:read('*a'); src:close()
                    if n == 'names' then   -- заведомые опечатки из базы Техаса на Nevada не переносим
                        for _, bad in ipairs({ 'Авра покерных карт', 'Volkswagen Beetl', 'Mersedec-Benz и', 'Ford Exployer', 'Toyota pav4', 'Land Cruser 100', 'Катану проклятия' }) do
                            s = s:gsub('[^\n]*\t' .. bad:gsub('%p', '%%%0') .. '\t[^\n]*\n', '')
                        end
                    end
                    if n == 'trules' then   -- правила Техаса про [FT-PT] противоречат ПРО 03 ([FT/PT])
                        s = s:gsub('[^\n]*%[FT%-PT%][^\n]*\n', '')
                    end
                    local g = io.open(dst, 'wb')
                    if g then g:write(s); g:close() end
                end
            end
        end
    end
end)
