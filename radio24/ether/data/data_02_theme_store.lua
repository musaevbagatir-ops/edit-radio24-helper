-- Radio24 Ether / data, часть 2 из 3: хранилище тем: загрузка, сохранение, добавление, сброс.
local E = ETHER

local function copyT(t)
    local c = { name = t.name, desc = t.desc, tag = t.tag, custom = t.custom, start = {}, mid = {}, fin = {} }
    for _, k in ipairs({ 'start', 'mid', 'fin' }) do
        for i, v in ipairs(t[k] or {}) do c[k][i] = v end
    end
    return c
end
E.copyTheme = copyT
E.THEMES = {}
for _, t in ipairs(E.DEFAULTS) do E.THEMES[#E.THEMES + 1] = copyT(t) end

E.themesFile = E.dir .. 'radio24_ether_themes.txt'
function E.themesSave()
    E.mkdir()
    local f = r24OpenW(E.themesFile, 'w')
    if not f then return end
    for _, t in ipairs(E.THEMES) do
        f:write('[', t.name, ']\n', 'tag=', t.tag or 'HOST', '\n')
        if t.custom then f:write('custom=1\n') end
        f:write('desc=', ((t.desc or ''):gsub('\n', ' ')), '\n')
        for _, k in ipairs({ 'start', 'mid', 'fin' }) do
            for _, line in ipairs(t[k] or {}) do f:write(k, '=', line, '\n') end
        end
    end
    f:close()
end
function E.themesLoad()
    local f = io.open(E.themesFile, 'r')
    if not f then return end
    local list, cur = {}, nil
    for line in f:lines() do
        line = line:gsub('\r', '')
        local h = line:match('^%[([^%]=]+)%]$')
        if h then
            cur = { name = h, tag = 'HOST', desc = '', start = {}, mid = {}, fin = {} }
            list[#list + 1] = cur
        elseif cur then
            local k, v = line:match('^(%w+)=(.*)$')
            if k == 'tag' then cur.tag = (v == 'NEWS') and 'NEWS' or 'HOST'
            elseif k == 'custom' then cur.custom = true
            elseif k == 'desc' then cur.desc = v
            elseif (k == 'start' or k == 'mid' or k == 'fin') and v ~= '' then cur[k][#cur[k] + 1] = v
            end
        end
    end
    f:close()
    for _, t in ipairs(list) do
        local idx
        for i, x in ipairs(E.THEMES) do
            if x.name == t.name then idx = i; break end
        end
        if idx then
            t.custom = E.THEMES[idx].custom
            E.THEMES[idx] = t
        else
            t.custom = true
            E.THEMES[#E.THEMES + 1] = t
        end
    end
end
function E.themeAdd(name)
    name = (name or ''):gsub('[%[%]=\r\n]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    if name == '' then return nil, 'Введи название темы.' end
    for _, t in ipairs(E.THEMES) do
        if t.name == name then return nil, 'Такая тема уже есть.' end
    end
    E.THEMES[#E.THEMES + 1] = { name = name, tag = 'HOST', custom = true, desc = 'Своя тема.',
        start = { '.....::::: Музыкальная заставка Radio24 :::::.....', 'Всем привет! У микрофона {nick}.', 'Сегодня проведу эфир на тему "{theme}".' },
        mid = {},
        fin = { 'На этом наш эфир подходит к концу, всем спасибо!', 'У микрофона был {nick}, пока-пока!', '.....::::: Музыкальная заставка Radio24 :::::.....' } }
    E.themesSave()
    return #E.THEMES
end
function E.themeDel(i)
    local t = E.THEMES[i]
    if not t or not t.custom then return false end
    table.remove(E.THEMES, i)
    if E.st.theme == i then E.st.theme = nil
    elseif E.st.theme and E.st.theme > i then E.st.theme = E.st.theme - 1 end
    E.themesSave()
    return true
end
function E.themeReset(i)
    local t = E.THEMES[i]
    if not t or t.custom then return false end
    for _, d in ipairs(E.DEFAULTS) do
        if d.name == t.name then E.THEMES[i] = copyT(d); E.themesSave(); return true end
    end
    return false
end
pcall(r24RecoverFile, E.themesFile)
E.themesLoad()
