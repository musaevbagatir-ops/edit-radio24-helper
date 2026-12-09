script_name('Radio24 AdHelper')
script_author('Bagatir_Wayne')
script_version('7.44')

-- Защита от падений lua51.dll (JIT): отключаем JIT-компиляцию для этого скрипта
if jit then pcall(jit.off, true, true) end

-- Модули лежат в папке moonloader\radio24\: common (общее для /edit и /nmenu: core, interface, security, updates), edit (processing, learning, tests), ether (эфиры), dev (меню разработчика, есть только у разработчика). Грузятся по порядку ниже.
-- brain разбит на подмодули в radio24\edit\processing\brain\ (этапы разбора объявления st_*.lua).
-- Все они работают в ОДНОМ общем окружении (как будто это один файл),
-- поэтому функции и таблицы видны между модулями без require.
-- upd_cfg / upd_install / upd_check - автообновление (должны идти ПОСЛЕ app).
-- guard - защита по рангу и от подмены, грузится последним. devmenu - необязательное меню разработчика.
local MODDIR = getWorkingDirectory() .. '\\radio24\\'
local ENV = setmetatable({}, { __index = _G })
local ORDER = {
    'common/core/core', 'edit/processing/dictionary/dictionary_01_words', 'edit/processing/dictionary/dictionary_02_kb_vehicles',
    'edit/processing/dictionary/dictionary_03_kb_places_items', 'edit/processing/dictionary/dictionary_04_tables_money', 'edit/processing/kb_logic/kb_logic_01_numbers_transport',
    'edit/processing/kb_logic/kb_logic_02_typos_helpers', 'edit/processing/kb_logic/kb_logic_03_games_job_people', 'edit/learning/learn/learn_01_rules_stats',
    'edit/learning/learn/learn_02_names_people_cats', 'edit/processing/brain/brain', 'edit/processing/brain/text_utils',
    'edit/processing/brain/special', 'edit/processing/brain/st_01_prep', 'edit/processing/brain/st_02_price',
    'edit/processing/brain/st_03_dictionary', 'edit/processing/brain/st_04_deal', 'edit/processing/brain/st_05_order',
    'edit/processing/brain/st_06_vehicles', 'edit/processing/brain/st_07_house', 'edit/processing/brain/st_08_tune',
    'edit/processing/brain/st_09_assemble', 'edit/processing/brain/st_10_final', 'edit/tests/tests',
    'edit/learning/memory', 'common/core/state', 'edit/processing/textrules',
    'edit/processing/variants/variants_01_stray_data', 'edit/processing/variants/variants_02_stray_clean', 'edit/processing/variants/variants_03_order_case', 'edit/processing/variants/variants_04_family_recheck', 'edit/processing/variants/variants_05_build', 'edit/processing/variants/variants_06_loadad', 'common/core/edit/dialogs', 'common/core/edit/hooks_01_trace_diag',
    'common/core/edit/hooks_02_confirm_send', 'edit/processing/reference', 'server/server_detect', 'server/fl/fl_01_ref_tests', 'server/fl/fl_02_dict_data', 'server/fl/fl_03_post', 'server/fl/fl_04_fuzzy', 'server/hw/hw_01_ref_tests', 'server/hw/hw_02_dict_data', 'server/hw/hw_03_post', 'server/nv/nv_01_ref_tests', 'server/nv/nv_02_dict_data', 'common/security/contracts', 'server/nv/nv_03_post', 'edit/processing/safety',
    'common/interface/faq', 'edit/learning/auto/auto_01_autosave', 'edit/learning/auto/auto_02_candtarget', 'edit/learning/auto/auto_03_autocompute', 'edit/learning/auto/auto_04_autopaircands', 'edit/learning/auto/auto_05_autoauditstep', 'edit/learning/auto/auto_06_part', 'edit/learning/auto/auto_07_part', 'edit/processing/fuzzy/fuzzy_01_skeleton_tags',
    'edit/processing/fuzzy/fuzzy_02_names_ru_cipher', 'common/interface/edit/ui_01_helpers_screens', 'common/interface/edit/ui_02_tabs_ads_memory_ref',
    'common/interface/edit/ui_03_tabs_stray_tags_tests_auto', 'common/interface/edit/ui_04_theme_contracts_settings_menu', 'common/interface/edit/refbook', 'ether/ether',
    'common/core/app', 'common/updates/upd_cfg', 'common/updates/upd_install',
    'common/updates/upd_check', 'common/security/guard',
}
for _, name in ipairs(ORDER) do
    local f, err = loadfile(MODDIR .. (name:gsub('/', '\\')) .. '.lua')
    if not f then error('[radio24] модуль ' .. name .. ' не загружен: ' .. tostring(err), 0) end
    setfenv(f, ENV)
    local ok, e = pcall(f)
    if not ok then error('[radio24] модуль ' .. name .. ': ' .. tostring(e), 0) end
end

-- меню разработчика: есть только у разработчика, у остальных файла нет - это нормально
do
    local f = loadfile(MODDIR .. 'dev\\devmenu.lua')
    if f then
        setfenv(f, ENV)
        local ok, e = pcall(f)
        if not ok then print('[radio24] devmenu: ' .. tostring(e)) end
    end
end

-- журнал правок: обязательный служебный модуль
do
    local f, err = loadfile(MODDIR .. 'common\\security\\radio24_logedit.lua')
    if not f then error('[radio24] модуль log не загружен: ' .. tostring(err), 0) end
    setfenv(f, ENV)
    local ok, e = pcall(f)
    if not ok then error('[radio24] модуль log: ' .. tostring(e), 0) end
end

if type(ENV.main) ~= 'function' then error('[radio24] в модулях не найдена main()', 0) end
if type(ENV.GUARD) ~= 'table' or ENV.GUARD.token ~= 'r24ok' then error('[radio24] защита не загружена - скрипт остановлен', 0) end
if type(ENV.ANCHOR) ~= 'table' or ENV.ANCHOR.token ~= 'r24anc' then error('[radio24] модуль log не загружен', 0) end
local realMain = ENV.main
main = function()
    if type(ENV.GUARD) ~= 'table' or ENV.GUARD.token ~= 'r24ok' then thisScript():unload(); return end
    realMain()
end
