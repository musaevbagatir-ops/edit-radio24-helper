-- radio24/edit/learning/auto/auto_07_part.lua: часть 7 из 7 файла edit/learning/auto. таблицы и локальные функции. Общее окружение модулей, см. radio24_helper.lua
-- v7.34: любое сохранение правил / лишних слов / названий помечает "Предложения" на пересчёт
-- (раньше исправленное объявление висело в списке, пока не нажмёшь "Пересчитать")
do
    local function mark() if not AUTO.computing then AUTO.stale = true end end
    if type(straySave) == 'function' then local o = straySave; straySave = function(...) local a, b = o(...); mark(); return a, b end end
    if type(namesSave) == 'function' then local o = namesSave; namesSave = function(...) local a, b = o(...); mark(); return a, b end end
    if TX and type(TX.save) == 'function' then local o = TX.save; TX.save = function(...) local a, b = o(...); mark(); return a, b end end
end
