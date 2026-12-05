-- radio24/edit/learning/auto/auto_06_part.lua: часть 6 из 7 файла edit/learning/auto. таблицы и локальные функции. Общее окружение модулей, см. radio24_helper.lua
local hcount, fileRead, gotOf, auditBackupOnce = AUTOX.hcount, AUTOX.fileRead, AUTOX.gotOf, AUTOX.auditBackupOnce
do
    local SNAP = {
        names = [==[
семьи	Gutierrez	3	1
аксессуары	Маска анонимуса	2	1
районы	Idlewood Pizza	1	1
транспорт	NRG 500	1	1
аксессуары	Проклятый Меч с Глазом	2	1
транспорт	Tractor	4	1
аксессуары	Аура черепов	3	1
транспорт	Rolls-Royce Phantom	1	1
купоны	Купон на прокачку навыков работы х1	2	1
транспорт	Rolls-Royce Wraith	1	1
купоны	Купон на зарплату на работах	1	1
аксессуары	Кибер-аура	6	1
аксессуары	Маска Дьявола	2	1
аксессуары	Крылья падшего ангела	2	1
костюмы	Снежный самурай	1	1
аксессуары	Полицейский на спину	2	1
транспорт	Cybertruck Zephyr	3	1
костюмы	Проклятый Бакс	4	1
транспорт	Toyota AE86	1	1
аксессуары	Огненная аура	4	1
купоны	Игровой опыт Х2 на 6ч	1	1
костюмы	Призрак женщина	2	1
транспорт	Mercedes-Benz VISION AVTR	2	1
костюмы	Ник валентай	1	1
транспорт	Skoda Octavia	5	1
купоны	Игровой опыт Х2 на 6ч.	1	1
аксессуары	Мраморное мясо	2	1
купоны	Зарплата Х2 на 3ч.	1	1
транспорт	Zeekr 001	1	1
аксессуары	Осколочные Крылья	1	1
транспорт	Audi TT RS	8	1
семьи	Miller Empire	6	1
транспорт	Acura NSX type S	1	1
транспорт	Volkswagen Beetl	2	1
аксессуары	Крылья ангела	4	1
транспорт	Peterbilt 379 Optimus Prime	31	1
транспорт	Cybertruck Zephur	2	1
аксессуары	Посох ведьмака	1	1
аксессуары	Тыковка	1	1
транспорт	Bentley Flying Spur	2	1
транспорт	Toyota Land Cruiser	8	1
транспорт	Mersedec-Benz и	1	1
аксессуары	Пояс верности	1	1
транспорт	Toyota Tundra	1	1
купоны	Зарплата во фракциях Х1.5 на 3ч	2	1
транспорт	Aston Martin DBS	2	1
купоны	Скидочный купон на покупку т/с 25	6	1
аксессуары	Фонарь душ	3	1
купоны	Купон на прокачку навыков стрельбы	1	1
купоны	Зарплата Х1.7 на 3ч	3	1
транспорт	Mercedes-Benz AMG GT	6	1
купоны	Зарплата во фракциях Х1.5 на 2ч	3	1
аксессуары	Очки ночного видения	5	1
купоны	Купон Игровой опыт х3 на 6ч	1	1
транспорт	Monster Truck	4	1
аксессуары	Факел в руку	2	1
костюмы	Эминем	2	1
костюмы	Паучья королева	7	1
аксессуары	Кока кола на спину	8	1
аксессуары	Снегопад над головой	1	1
марки	Audi	2	1
транспорт	Mercedes-Benz E-class VI W214	3	1
транспорт	Hell Truck	1	1
купоны	Купон на прокачку навыков работы х1.7	1	1
транспорт	Ford Exployer	5	1
аксессуары	Пила	1	1
аксессуары	Вертушка в руку	1	1
аксессуары	Пряничная голова на спину	2	1
аксессуары	Новогодний топор в руку	2	1
транспорт	VAZ 2107	1	1
транспорт	Cadillac Ecto-1	1	1
транспорт	Skoda Octavia A7	17	1
аксессуары	Огненная катана в руку	3	1
транспорт	Land Cruser 100	1	0
транспорт	Audi A80	2	1
костюмы	Спасательница	1	1
аксессуары	Золотая сумка Uber	1	1
костюмы	Крольчиха	1	1
аксессуары	посох некроманта	1	1
прочее	Орел и решка	5	1
транспорт	Toyota Camry V6	6	1
аксессуары	Котел на спину	1	1
костюмы	Бумажный дом	2	1
аксессуары	Катану проклятия	2	1
транспорт	Mercedes Maybach	1	1
аксессуары	Гитара на спину	1	1
аксессуары	Пальма на спину	1	1
костюмы	Спецназ	1	1
аксессуары	Щупальца из спины	1	1
аксессуары	НГ Базука	2	1
транспорт	Hyundai Veloster N	1	1
аксессуары	Голографическая аура	2	1
костюмы	Мумия	1	1
аксессуары	Маска Фредди	2	1
аксессуары	Доллар на спину	1	1
транспорт	Mercedes AMG GT	3	1
транспорт	Toyota	1	1
купоны	Игровой опыт Х3 на 6ч	1	1
аксессуары	Коса с лезвием из бумаги	1	1
л/т	Robinson R44	1	1
аксессуары	Лавовые крылья	1	1
аксессуары	Покемон на плечо	2	1
костюмы	Мистер улыбка	1	1
транспорт	Ferrari California	2	1
аксессуары	Скипетр	1	1
транспорт	Mercedes-Benz Unimog	1	1
костюмы	Смотритель пустоты	1	1
костюмы	Пеннивайз	2	1
костюмы	Скелетон	8	1
аксессуары	Крылья на спину	1	1
аксессуары	Сумка supreme	2	1
аксессуары	Коса смерти	2	1
транспорт	Ferrari	1	1
аксессуары	Рога Малефисенты	2	1
транспорт	Toyota Chaser 100	2	1
костюмы	Санта Клаус	1	1
транспорт	Land Rover Range Rover Long V	1	1
костюмы	Базз лайтер	2	1
купоны	Зарплата Х1.3 на 6ч	7	1
аксессуары	Миниган на спину	2	1
транспорт	Hovercar	3	1
транспорт	Spyder	27	1
купоны	Купон на зарплату во фракциях	1	1
купоны	Скидочный купон на покупку а/с 15%	1	1
транспорт	McLaren 650S	2	1
транспорт	BMW M5 F90	27	1
костюмы	Чумной доктор	3	1
транспорт	Mersedes-Benz AMG GT	1	1
транспорт	Volvo Polistar 2	1	1
купоны	Зарплата Х1.3 на 3ч	3	1
купоны	Купон на прокачку навыков работы х2	1	1
аксессуары	Бензопила на спину	2	1
семьи	Waynes Family	1	1
транспорт	HOT ROD	7	1
костюмы	Крик	1	1
аксессуары	Маску кицуне	2	1
костюмы	Кубик льда	1	1
аксессуары	Огненная аура под ногами	1	1
транспорт	VAZ 2107 Ultratank	1	1
транспорт	Nissan GTR	2	1
аксессуары	Терновый нимб	2	1
костюмы	Билли Айлиш	4	1
транспорт	Mercedes Benz CLS AMG	6	1
аксессуары	Рога оленя	1	1
костюмы	Капитан кларк	2	1
аксессуары	Авра покерных карт	2	1
транспорт	Mercedez Benz GLE	2	1
аксессуары	Сигара в рту	1	1
купоны	Скидочный купон на покупку т/с 15%	1	1
аксессуары	Катана Проклятий	1	1
]==],
        strays = [==[
експлорер	прода форд цена	1	1795555566	1
ковш	прода а м bmw с н з харак	1	1795530726	1
цена	куплю бюджет свободный	3	1795817266	1
los santos	опасн район гетто	3	1795475227	1
=и "Halloween"	продам а м hot rod и halloween цена	3	1795831465	1
тел		1	1795472042	1
лос сантос	опасн район гетто	3	1795475227	1
марки	продп авто hover	1	1795655093	1
банан	прода мерсе цена догов	1	1795622737	1
крузак	куплю а м тайот цена догов	1	1795472152	1
halloween	прода а м spyde с н з цена	1	1795531097	1
vip	особняк golden village	3	1795746185	1
билли	куплю к с бюдже свобо	3	1795560375	0
падшего	куплю а с крыль ангел будже свабо	1	1795628830	1
финка топ		3	1795658858	1
ваша	родам camry full	1	1795795467	1
=,		3	1795526067	1
epire	семья mille ищет дальн родст gps	4	1795548525	1
бар	ищу азартного игрока в орел и решка	3	1795817335	1
марка	куплю а м	3	1795472187	1
по типу формата	прода с к куплю	3	1795549258	1
типу	прода с к по yx xx цена	1	1795531779	1
финка	бизнес бар	3	1795656200	1
транспорт	sultan ft pt цена	3	1795801678	1
договор	цена	3	1795623059	1
лс	опасн район гетто	3	1795475227	1
топ	бизнес бар	3	1795656200	1
шкода	прода а м актав цена догов	1	1795527962	1
актавия	прода а м шкода цена догов	1	1795527962	1
типа	прода а с аура череп цена догов	1	1795530768	1
]==],
        trules = [==[
". (	" (			r	1
$.	$			r	1
ч."	ч"			r	1
Santos".	Santos.			r	1
GT.	GT".			r	1
по типу формата				r	1
"SPYDER HALLOWEEN"	"Spyder"			r	1
Epire"	Empire"			r	1
"Огненая	"Огненная			r	1
"Spydar"	"Spyder"			r	1
"Beliy"	Билли			r	1
и "Land-Cruiser".	Land Cruiser".			r	1
"Магазин 24/7" 	Магазин 24/7 			r	1
" [GPS	". [GPS		alhambra	r	1
хв 26	[HW26]			r	1
"Огненную катану	"Огненная катана			r	1
[HW] 26	[HW26]	hw,26		r	1
Cruiser" 100	Cruiser"			r	1
[PREMIUM]	[Premium]			r	1
[gps>	[GPS>			r	1
п/п "Alhambra"	п/п бар "Alhambra"			r	1
Семейный Дворец	семейный Дворец			r	1
"LSPD"" [PREMIUM].	[Premium].			r	1
"LSPD""				r	1
"Новагодний	"Новогодний			r	1
[FT/PT].	[FT-PT].			r	1
""Beliy"	"Билли			r	1
ft/pt	[FT-PT]	audi		r	1
г.san	г. San	подвальное,помещение,fierro,г.las,venturas		r	1
гетто	опасном районе			r	1
гле	а/м "Mercedez Benz GLE"			r	1
д.golder	д. Golden Village	особняк,village		r	1
дам	дом	эконом,класса,бизнес,комфорт,классе	особняк,дворец	r	1
ищу игрока в бар	Ищу азартного игрока в "Орел и решка"			r	1
к\с	к/с	паучья,королева,бюджет:свободный		r	1
класс бизнес-класса	бизнес класса			r	1
копа на спину	а/с "Полицейский на спину"			r	1
кс	к/с			r	1
куплю транспорт	Куплю а/м любой марки. Бюджет: свободный	куплю,транспорт	а/м	r	1
купоны	купон	зарплата,фракциях,опыт		r	1
н.з	н/з	формата		r	1
противника для игры	азартного игрока	кости,просьба,связаться		r	1
транспорт	покупку т/с	купон		r	1
г.Los	г. Los			r	1
г.Las	г. Las			r	1
Купи	Куплю			r	1
шкоду	а/м "Skoda Octavia"			r	1
"Tayota	"Toyota			r	1
семью любищую	дальних родственников. Просьба связаться			r	1
Куплю а/м "Spyder" [HW26] и "HOT ROD" и "Monster Truck". Бюджет: свободный	Куплю а/м "Spyder" и "HOT ROD" и "Monster Truck" [HW26]. Бюджет: свободный			r	1
]==],
    }


    local function split(line)
        local t = {}
        for f in (line .. '\t'):gmatch('(.-)\t') do t[#t + 1] = f end
        return t
    end
    local function fl(x)
        if type(flat) == 'function' then
            local ok, r = pcall(flat, x)
            if ok and type(r) == 'string' then return (r:gsub('[\t\r\n]', ' ')) end
        end
        if type(x) == 'table' then x = table.concat(x, ' ') end
        return ((tostring(x or '')):gsub('[\t\r\n]', ' '))
    end
    local function logSave()
        pcall(function()
            local f = r24OpenW(cfgPath('radio24_auditlog.txt'), 'wb')
            if not f then return end
            for _, l in ipairs(AUD.log) do f:write(u8(l), '\n') end
            f:close()
        end)
    end
    function auditLogLoad()
        AUD.log = {}
        pcall(function()
            local x = fileRead(cfgPath('radio24_auditlog.txt'))
            if not x then return end
            for l in x:gmatch('[^\r\n]+') do AUD.log[#AUD.log + 1] = u8:decode(l) end
        end)
    end
    local function lineOf(x)
        if x.kind == 'name' then
            return table.concat({ 'N', fl(x.e.cat), fl(x.e.name), tostring(x.e.n or 1), x.e.on and '1' or '0' }, '\t')
        elseif x.kind == 'stray' then
            return table.concat({ 'S', x.key, table.concat(x.e.ctx or {}, ' '), tostring(x.e.n or 1), x.e.on == false and '0' or '1' }, '\t')
        end
        local r = x.r
        return table.concat({ 'T', fl(r.find), fl(r.repl), fl(r.ctx), fl(r.neg), r.mode or 'r', r.on and '1' or '0' }, '\t')
    end
    local function applyLine(l)
        local t = split(l)
        if t[1] == 'N' and t[3] and t[3] ~= '' then
            local k = lo(t[3])
            if not NAMES[k] then NAMES[k] = { cat = t[2], name = t[3], n = tonumber(t[4]) or 1, on = t[5] ~= '0' }; return true end
        elseif t[1] == 'S' and t[2] and t[2] ~= '' then
            if not STRAY[t[2]] then
                local ctx = {}
                for st in (t[3] or ''):gmatch('%S+') do ctx[#ctx + 1] = st end
                STRAY[t[2]] = { ctx = ctx, n = tonumber(t[4]) or 1, time = os.time(), on = t[5] ~= '0', lit = (t[2]:sub(1, 1) == '=') or nil }
                return true
            end
        elseif t[1] == 'T' and t[2] and t[2] ~= '' then
            for _, r in ipairs(TX.rules) do
                if lo(r.find) == lo(t[2]) and r.repl == (t[3] or '') then return false end
            end
            local r = { find = t[2], repl = t[3] or '', ctx = t[4] or '', neg = t[5] or '', mode = (t[6] == 'v') and 'v' or 'r', on = t[7] ~= '0' }
            TX.prep(r)
            if r.cpat then TX.rules[#TX.rules + 1] = r; return true end
        end
        return false
    end
    local function mergeText(kind, text)
        local n = 0
        for line in (text or ''):gmatch('[^\r\n]+') do
            if kind == 'names' then
                local c, nm, cnt, on = line:match('^(.-)\t(.-)\t(%d*)\t?(%d?)$')
                if c and nm and nm ~= '' then
                    nm = u8:decode(nm)
                    local k = lo(nm)
                    if not NAMES[k] then
                        NAMES[k] = { cat = u8:decode(c), name = nm, n = tonumber(cnt) or 1, on = on ~= '0' }
                        n = n + 1
                    end
                end
            elseif kind == 'strays' then
                local w, c, cnt, tm, on = line:match('^(.-)\t(.-)\t(%d+)\t(%d*)\t?(%d?)$')
                if w and w ~= '' then
                    local kk = u8:decode(w)
                    if not STRAY[kk] then
                        local ctx = {}
                        for st in u8:decode(c):gmatch('%S+') do ctx[#ctx + 1] = st end
                        STRAY[kk] = { ctx = ctx, n = tonumber(cnt) or 1, time = tonumber(tm) or os.time(), on = on ~= '0',
                            lit = (kk:sub(1, 1) == '=') or nil }
                        n = n + 1
                    end
                end
            else
                local a, b, c, d, m, o = line:match('^(.-)\t(.-)\t(.-)\t(.-)\t(%a)\t(%d)')
                if a and a ~= '' then
                    a, b = u8:decode(a), u8:decode(b)
                    local have = false
                    for _, r in ipairs(TX.rules) do
                        if lo(r.find) == lo(a) and r.repl == b then have = true; break end
                    end
                    if not have then
                        local r = { find = a, repl = b, ctx = u8:decode(c), neg = u8:decode(d), mode = (m == 'v') and 'v' or 'r', on = o ~= '0' }
                        TX.prep(r)
                        if r.cpat then TX.rules[#TX.rules + 1] = r; n = n + 1 end
                    end
                end
            end
        end
        return n
    end

    function auditRestoreAll(silent)
        local bd = (UCFG and UCFG.dir or '') .. 'radio24_cfgbak\\'
        local files = { names = 'radio24_names.txt', strays = 'radio24_strays.txt', trules = 'radio24_trules.txt' }
        local cnt = { names = 0, strays = 0, trules = 0 }
        for _, kind in ipairs({ 'names', 'strays', 'trules' }) do
            cnt[kind] = mergeText(kind, SNAP[kind])
            local b = fileRead(bd .. files[kind] .. '.audit.bak')
            if b then cnt[kind] = cnt[kind] + mergeText(kind, b) end
        end
        if cnt.names > 0 then pcall(namesSave) end
        if cnt.strays > 0 then pcall(straySave) end
        if cnt.trules > 0 then pcall(TX.save) end
        if vehIndexReset then vehIndexReset() end
        AUTO.stale = true
        AUD.msg = T('Восстановлено: названий ') .. cnt.names .. T(', лишних слов ') .. cnt.strays .. T(', правок текста ') .. cnt.trules
        if not silent then say(AUD.msg, 0xFF66FF66) end
        return cnt
    end
    function auditRestoreOnce()
        local flag = cfgPath('radio24_restore.txt')
        if fileRead(flag) then return end
        local ok = pcall(auditRestoreAll, false)
        if ok then
            local f = r24OpenW(flag, 'wb')
            if f then f:write('r1\n'); f:close() end
        end
    end
    function auditUndo()
        local n = 0
        for _, l in ipairs(AUD.log) do if applyLine(l) then n = n + 1 end end
        AUD.log = {}
        logSave()
        if n > 0 then pcall(namesSave); pcall(straySave); pcall(TX.save) end
        if vehIndexReset then vehIndexReset() end
        AUTO.stale = true
        AUD.msg = T('Возвращено удалённого проверкой: ') .. n
        say(AUD.msg, 0xFF66FF66)
    end

    -- корпус: память + тесты, оценка как в /adtest ПОЛНЫЙ (варианты без памяти)
    local function corpusScores()
        local C, seen, sc = {}, {}, {}
        for _, e in pairs(MEM) do
            if e.orig and e.final and trim(e.orig) ~= '' and trim(e.final) ~= '' then
                local k = norm(e.orig)
                if not seen[k] then seen[k] = true; C[#C + 1] = { orig = e.orig, final = e.final } end
            end
        end
        if KB and KB.allTests then
            for _, t in ipairs(KB.allTests()) do
                local o, f = T(t.inp), T(t.exp)
                local k = norm(o)
                if not seen[k] then seen[k] = true; C[#C + 1] = { orig = o, final = f } end
            end
        end
        for i, c in ipairs(C) do
            local g = gotOf(c.orig)
            sc[i] = g and hcount(g, c.final) or 999
        end
        return C, sc
    end

    -- убрать записи; если после этого хоть одно объявление корпуса хуже - всё вернуть. Возвращает число убранных или nil, сколько стало хуже
    local function groupRemove(items)
        local saved = STRAYLOG
        STRAYLOG = {}
        local C, before = corpusScores()
        auditBackupOnce('radio24_names.txt'); auditBackupOnce('radio24_strays.txt'); auditBackupOnce('radio24_trules.txt')
        local removed = {}
        for _, it in ipairs(items) do
            if it.kind == 'name' then
                if NAMES[it.key] == it.ent then removed[#removed + 1] = { kind = 'name', key = it.key, e = it.ent, it = it }; NAMES[it.key] = nil end
            elseif it.kind == 'stray' then
                if STRAY[it.key] == it.ent then removed[#removed + 1] = { kind = 'stray', key = it.key, e = it.ent, it = it }; STRAY[it.key] = nil end
            else
                for j, r in ipairs(TX.rules) do
                    if r == it.rule then removed[#removed + 1] = { kind = 'tx', r = r, pos = j, it = it }; table.remove(TX.rules, j); break end
                end
            end
        end
        if vehIndexReset then vehIndexReset() end
        local worse = 0
        local ok, err = pcall(function()
            for i, c in ipairs(C) do
                local g = gotOf(c.orig)
                if (g and hcount(g, c.final) or 999) > before[i] then worse = worse + 1 end
            end
        end)
        if worse > 0 or not ok then
            for j = #removed, 1, -1 do
                local x = removed[j]
                if x.kind == 'name' then NAMES[x.key] = x.e
                elseif x.kind == 'stray' then STRAY[x.key] = x.e
                else table.insert(TX.rules, math.min(x.pos, #TX.rules + 1), x.r) end
            end
            if vehIndexReset then vehIndexReset() end
            STRAYLOG = saved
            return nil, ok and worse or -1
        end
        STRAYLOG = saved
        local hN, hS, hT = false, false, false
        for _, x in ipairs(removed) do
            AUD.log[#AUD.log + 1] = lineOf(x)
            if x.kind == 'name' then hN = true elseif x.kind == 'stray' then hS = true else hT = true end
        end
        if hN then pcall(namesSave) end
        if hS then pcall(straySave) end
        if hT then pcall(TX.save) end
        logSave()
        AUTO.stale = true
        return removed
    end

    function autoAuditRemove(it)
        local rem, worse = groupRemove({ it })
        if not rem then
            say(T('Не убрано: стало бы хуже объявлений в тестах и памяти: ') .. tostring(worse) .. T('. Ничего не изменено.'), 0xFFFF6666)
            return false
        end
        return #rem > 0
    end

    -- убрать всё из списка (junk, harm, noop) одной проверяемой пачкой; названия из "ничего не меняет" не удаляются никогда
    function autoAuditRemoveAll(cat)
        local aud = AUTO.aud
        if not aud or not aud.res[cat] then return 0, 0 end
        local lst, cand, skipped = aud.res[cat], {}, 0
        for _, it in ipairs(lst) do
            if cat == 'noop' and it.kind == 'name' then skipped = skipped + 1 else cand[#cand + 1] = it end
        end
        if #cand == 0 then return 0, skipped end
        local rem, worse = groupRemove(cand)
        if not rem then
            say(T('Пачка не убрана: стало бы хуже объявлений: ') .. tostring(worse) .. T('. Убирай по одной.'), 0xFFFF6666)
            return 0, #lst
        end
        local gone = {}
        for _, x in ipairs(rem) do gone[x.it] = true end
        for i = #lst, 1, -1 do if gone[lst[i]] then table.remove(lst, i) end end
        return #rem, skipped + (#cand - #rem)
    end
end

