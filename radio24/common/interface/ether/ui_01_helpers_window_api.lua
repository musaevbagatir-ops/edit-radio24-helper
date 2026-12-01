-- Radio24 Ether / ui, часть 1 из 4: общие помощники окон (E.uih), оформление, E.openMain.
local E = ETHER

local okI, imgui = pcall(require, 'mimgui')
local okF, ffi = pcall(require, 'ffi')
if not (okI and okF) then
    print('[radio24] ether: нет mimgui/ffi, окно эфиров недоступно')
    return
end
local new = imgui.new
local V2, V4 = imgui.ImVec2, imgui.ImVec4

E.ui = { main = new.bool(false), hub = new.bool(false), goLive = false, dirty = false, lastSave = 0 }

local B = {
    say = new.char[1024](), id = new.char[16](), price = new.char[16](), num = new.char[16](),
    search = new.char[64](), caller = new.char[16](), newName = new.char[64](),
    winner = new.char[64](), nick2 = new.char[64](), mynum = new.char[32](E.cfg.num or ''),
    start = new.char[4096](), mid = new.char[4096](), fin = new.char[4096](),
    feedSeq = -1,
}
local SEL = (imgui.TabItemFlags and imgui.TabItemFlags.SetSelected) or 0
local OPEN = (imgui.TreeNodeFlags and imgui.TreeNodeFlags.DefaultOpen) or 0
local GREEN, RED, GRAY, ORANGE = V4(0.3, 0.9, 0.4, 1), V4(1, 0.35, 0.35, 1), V4(0.65, 0.65, 0.65, 1), V4(1, 0.7, 0.2, 1)

local function str(buf) return ffi.string(buf) end
local function clear(buf) ffi.fill(buf, ffi.sizeof(buf)) end
local function setbuf(buf, s)
    ffi.fill(buf, ffi.sizeof(buf))
    ffi.copy(buf, s:sub(1, ffi.sizeof(buf) - 2))
end
local function lowU(s)
    if type(lowUtf) == 'function' then
        local ok, r = pcall(lowUtf, s)
        if ok and type(r) == 'string' then return r end
    end
    return s:lower()
end
local function num(buf) return str(buf):match('^%s*(%d+)%s*$') end
local function cut(s, n)
    local out, c = {}, 0
    for ch in s:gmatch('[\1-\127\194-\244][\128-\191]*') do
        c = c + 1
        if c > n then out[#out + 1] = '...'; break end
        out[#out + 1] = ch
    end
    return table.concat(out)
end
local function lines(buf)
    local r = {}
    for line in (str(buf) .. '\n'):gmatch('(.-)\n') do
        line = line:gsub('\r', ''):gsub('^%s+', ''):gsub('%s+$', '')
        if line ~= '' then r[#r + 1] = line end
    end
    return r
end
-- в этой версии mimgui радиокнопка называется RadioButtonBool
local function radio(label, active)
    local f = imgui.RadioButtonBool or imgui.RadioButton
    if f then return f(label, active) end
    return imgui.Button((active and '(*) ' or '( ) ') .. label)
end

-- оформление: цвета ищем по имени (нет в этой версии mimgui - пропускаем)
local COLS = { { 'TitleBgActive', 0.6 }, { 'Button', 0.7 }, { 'ButtonHovered', 1.0 }, { 'ButtonActive', 0.5 },
    { 'Header', 0.6, 0.8 }, { 'HeaderHovered', 0.9, 0.9 }, { 'HeaderActive', 1.0 },
    { 'Tab', 0.5 }, { 'TabHovered', 0.9 }, { 'TabActive', 0.8 }, { 'TabSelected', 0.8 } }
local function themeOn() return type(THEME_ON) == 'function' and THEME_ON() end   -- общее оформление эдита включено
local nPushC, nPushV = 0, 0
local function pushTheme()
    local a = E.cfg.accent
    nPushC, nPushV = 0, 0
    if themeOn() then return end   -- цвета задаёт общее оформление (style), свои не накладываем
    for _, c in ipairs(COLS) do
        local okk, k = pcall(function() return imgui.Col[c[1]] end)
        if okk and k ~= nil then
            imgui.PushStyleColor(k, V4(math.min(a[1] * c[2], 1), math.min(a[2] * c[2], 1), math.min(a[3] * c[2], 1), c[3] or 1))
            nPushC = nPushC + 1
        end
    end
    for _, name in ipairs({ 'WindowRounding', 'FrameRounding' }) do
        local okk, k = pcall(function() return imgui.StyleVar[name] end)
        local pv = imgui.PushStyleVarFloat or imgui.PushStyleVar   -- в mimgui это PushStyleVarFloat
        if okk and k ~= nil and pv then
            local okp = pcall(pv, k, E.cfg.round)
            if okp then nPushV = nPushV + 1 end
        end
    end
end
local function popTheme()
    if nPushC > 0 then imgui.PopStyleColor(nPushC) end
    if nPushV > 0 then imgui.PopStyleVar(nPushV) end
    nPushC, nPushV = 0, 0
end

local lastErr
local function report(err)
    err = tostring(err)
    if err ~= lastErr then
        lastErr = err
        print('[radio24] ether ui: ' .. err)
        E.logErr('ui', err)
        E.say('Ошибка окна эфиров: ' .. err:sub(1, 160))
    end
end
local function safe(fn)
    local ok, err = pcall(fn)
    if not ok then report(err) end
end
local function guarded(fn)
    return function(self)
        local ok, err = pcall(fn, self)
        if not ok then report(err) end
    end
end
local function flush()   -- сохраняем настройки не чаще раза в секунду
    if E.ui.dirty and os.clock() - (E.ui.lastSave or 0) > 1 then
        E.save(); E.ui.dirty = false; E.ui.lastSave = os.clock()
    end
end
local function tabItem(label, fn, flags)
    if imgui.BeginTabItem(label, nil, flags or 0) then
        safe(fn)
        imgui.EndTabItem()
    end
end

local function drawFaqShared()   -- единый F.A.Q. хелпера (common/interface/faq.lua), запасной - E.FAQ
    if type(drawFaq) == 'function' then drawFaq(); return end
    for i, f in ipairs(E.FAQ or {}) do
        if imgui.CollapsingHeader(f.q .. '##sf' .. i) then imgui.TextWrapped(f.a) end
    end
end

-- подсказки как в /edit: серое «(помощь)», при наведении - текст. tipS ставит их в ту же строку
local function hintOn(p) return E.hintOn == nil or E.hintOn(p) end
local function tip(page, text)
    if not hintOn(page) then return end
    imgui.PushStyleColor(imgui.Col.Text, V4(0.58, 0.58, 0.62, 1))
    pcall(imgui.SetWindowFontScale, 0.85)
    imgui.Text('(помощь)')
    pcall(imgui.SetWindowFontScale, 1.0)
    imgui.PopStyleColor()
    if imgui.IsItemHovered() then
        imgui.BeginTooltip()
        imgui.PushTextWrapPos(460)
        imgui.TextUnformatted(text)
        imgui.PopTextWrapPos()
        imgui.EndTooltip()
    end
end
local function tipS(page, text) if hintOn(page) then imgui.SameLine(); tip(page, text) end end

E.uih = { imgui = imgui, ffi = ffi, new = new, V2 = V2, V4 = V4, GREEN = GREEN, RED = RED, GRAY = GRAY, ORANGE = ORANGE,
    pushTheme = pushTheme, popTheme = popTheme, themeOn = themeOn, drawFaq = drawFaqShared, safe = safe, guarded = guarded, flush = flush, tabItem = tabItem, radio = radio, tip = tip, tipS = tipS }

function E.openMain()
    if E.rankBlocked() then E.noAccess('R'); return end
    if not E.allowed() then E.say('/nmenu: меню эфиров в разработке.'); return end
    if E.cfg.enabled == false then E.say('Эфиры выключены (включить: /adm -> Настройки). Серверная команда /nmenu работает как обычно.'); return end
    E.ui.main[0] = true
end

-- для следующих частей
E._L.B, E._L.GRAY, E._L.GREEN, E._L.OPEN, E._L.ORANGE, E._L.RED, E._L.SEL, E._L.V2, E._L.V4, E._L.clear, E._L.cut, E._L.drawFaqShared, E._L.ffi, E._L.flush, E._L.guarded, E._L.imgui, E._L.lines, E._L.lowU, E._L.new, E._L.num, E._L.popTheme, E._L.pushTheme, E._L.radio, E._L.safe, E._L.setbuf, E._L.str, E._L.tabItem, E._L.themeOn = B, GRAY, GREEN, OPEN, ORANGE, RED, SEL, V2, V4, clear, cut, drawFaqShared, ffi, flush, guarded, imgui, lines, lowU, new, num, popTheme, pushTheme, radio, safe, setbuf, str, tabItem, themeOn
E._L.tipS = tipS
