-- Radio24 Ether: загрузчик частей эфиров и общего меню /adm. Пути в списке PARTS считаются от папки radio24: общие части лежат в common/ (core/ether, interface/ether, interface/hub), свои данные эфиров в ether/.
-- Каждая часть - отдельный файл (одна тема, до ~250 строк). Локальные функции соседних частей передаются через ETHER._L.
-- Ошибка в эфирах НЕ ломает хелпер: она пишется в консоль MoonLoader и один раз в чат.
ETHER = ETHER or {}
ETHER._L = {}
local env = getfenv(1)
local dir = getWorkingDirectory() .. '\\radio24\\'
local PARTS = {
    'common/core/ether/core_01_config_access',
    'common/core/ether/core_02_time_text_send',
    'ether/data/data_01_theme_defaults',
    'ether/data/data_02_theme_store',
    'ether/data/data_03_limits_ppe_faq',
    'ether/data/data_04_stats',
    'common/core/ether/hooks_01_chat_callers',
    'common/core/ether/hooks_02_commands_install',
    'common/core/ether/hooks_03_ether_flow_pauses',
    'common/core/ether/hooks_04_hotkeys',
    'common/interface/ether/ui_01_helpers_window_api',
    'common/interface/ether/ui_02_tab_themes',
    'common/interface/ether/ui_03_tab_live',
    'common/interface/ether/ui_03b_tab_pauses',
    'common/interface/ether/ui_03c_tab_stats',
    'common/interface/ether/ui_04_tab_ppe_main_window',
    'common/interface/hub/hub_01_home_settings',
    'common/interface/hub/hub_02_update',
    'common/interface/hub/hub_03_style_faq_window',
    -- ниже новые части (v7.20): их сбой не ломает меню выше; они не создают окон и перезагружаются: /adreload ether
    'ether/forum/forum_01_parse',
    'ether/forum/forum_02_status',
    'common/interface/ether/ui_03d_tab_forum',
    'common/interface/ether/ui_03e_preflight',
    'common/interface/ether/ui_03f_tab_log',
    'common/interface/hub/hub_02c_report',
    'ether/tests/tests_01_ether',
    'common/interface/ether/ui_05_minihud',   -- v7.22: мини-панель на экране (окно без заголовка)
    'common/interface/ether/ui_06_quiz',   -- v7.22: мини-панель на экране (окно без заголовка)
}
ETHER.loaded = {}
for _, name in ipairs(PARTS) do
    local f, err = loadfile(dir .. (name:gsub('/', '\\')) .. '.lua')
    if not f then
        print('[radio24] ether: ' .. name .. ' не загружен: ' .. tostring(err))
        ETHER.failed, ETHER.err = name, tostring(err)
        break
    end
    setfenv(f, env)
    local ok, e = pcall(f)
    if not ok then
        print('[radio24] ether: ' .. name .. ': ' .. tostring(e))
        ETHER.failed, ETHER.err = name, tostring(e)
        break
    end
    ETHER.loaded[#ETHER.loaded + 1] = name
end
if ETHER.failed then
    pcall(lua_thread.create, function()
        while type(isSampAvailable) == 'function' and not isSampAvailable() do wait(200) end
        wait(3000)
        local msg = '/nmenu не загружен (' .. tostring(ETHER.failed) .. '): ' .. tostring(ETHER.err):sub(1, 180)
        local ok, r = pcall(T, msg)
        local txt = ok and r or msg
        if type(sayR) == 'function' then pcall(sayR, txt, 0xFFFF6666) else pcall(sampAddChatMessage, '[R24ETHER] ' .. txt, 0xFFFF6666) end
    end)
end
