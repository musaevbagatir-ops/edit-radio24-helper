-- Radio24 Ether / hub, часть 3 из 3: оформление, F.A.Q., окно /adm.
local E = ETHER
-- локальные имена соседних частей (передаются через E._L)
if E._L.B == nil then return end
local B = E._L.B
local U = E._L.U
local V2 = E._L.V2
local V4 = E._L.V4
local imgui = E._L.imgui
local tabHome = E._L.tabHome
local tabSettings = E._L.tabSettings
local tabUpdate = E._L.tabUpdate
local tabBackup = E._L.tabBackup

local SEL = (imgui.TabItemFlags and imgui.TabItemFlags.SetSelected) or 0

local function tabStyle()
    if type(THEME_DRAW) == 'function' then   -- оформление эдита: общее для всех окон хелпера
        imgui.TextWrapped('Оформление общее для всех окон хелпера: /adm, /edit и /nmenu.')
        THEME_DRAW()
        return
    end
    if imgui.ColorEdit3('Цвет оформления##acc', B.acc) then
        E.cfg.accent = { B.acc[0], B.acc[1], B.acc[2] }; E.ui.dirty = true
    end
    if imgui.SliderFloat('Прозрачность окна##al', B.alpha, 0.5, 1.0, '%.2f') then E.cfg.alpha = B.alpha[0]; E.ui.dirty = true end
    if imgui.SliderInt('Скругление##rd', B.round, 0, 16) then E.cfg.round = B.round[0]; E.ui.dirty = true end
    imgui.Spacing()
    imgui.TextWrapped('Оформление общее для меню /adm, /edit и /nmenu.')
end

local function tabFaq()   -- единый F.A.Q. хелпера (common/interface/faq.lua)
    imgui.BeginChild('##hubfaq', V2(0, 0), false)
    U.drawFaq()
    imgui.EndChild()
end

imgui.OnFrame(function()
    U.flush()
    return E.ui.hub[0]
end, U.guarded(function(self)
    if type(THEME_TICK) == 'function' then pcall(THEME_TICK) end
    local sw, sh = getScreenResolution()
    imgui.SetNextWindowPos(V2(sw / 2, sh / 2), imgui.Cond.FirstUseEver, V2(0.5, 0.5))
    if type(WIN_SIZE) == 'function' then WIN_SIZE('hub', 760, 520) else imgui.SetNextWindowSize(V2(760, 520), imgui.Cond.FirstUseEver) end
    if not U.themeOn() then imgui.SetNextWindowBgAlpha(E.cfg.alpha) end
    U.pushTheme()
    if imgui.Begin('Radio24 HELPER##hub', E.ui.hub, imgui.WindowFlags.NoCollapse) then
        pcall(imgui.SetWindowFontScale, 1.5)
        imgui.TextColored(V4(E.cfg.accent[1], E.cfg.accent[2], E.cfg.accent[3], 1), 'Radio24 HELPER')
        pcall(imgui.SetWindowFontScale, 1.0)
        if type(DEVMENU_OPEN) == 'function' and type(GUARD) == 'table' and GUARD.dev then   -- меню разработчика: мелкая кнопка справа вверху, у крестика (папка radio24/dev есть только у разработчика)
            local okW, bw = pcall(function() return imgui.CalcTextSize('Меню разработчика').x + 14 end)
            imgui.SameLine(imgui.GetWindowWidth() - ((okW and bw) or 130) - 16)
            if imgui.SmallButton('Меню разработчика##hubdev') then DEVMENU_OPEN() end
        end
        local go = E.ui.hubGo   -- перейти на вкладку (E.openHub('faq'))
        E.ui.hubGo = nil
        if imgui.BeginTabBar('##hubtabs') then
            U.tabItem('Главная##hh', tabHome, go == 'home' and SEL or 0)
            U.tabItem('Настройки##hs', tabSettings, go == 'set' and SEL or 0)
            U.tabItem('Обновление##hu', tabUpdate, go == 'upd' and SEL or 0)
            U.tabItem('Оформление##ho', tabStyle, go == 'style' and SEL or 0)
            if tabBackup then U.tabItem('Резерв##hb', tabBackup, go == 'backup' and SEL or 0) end
            U.tabItem('Отчёт##hr', function() if E.tabReport then E.tabReport() else imgui.Text('Модуль отчёта не загружен.') end end, go == 'report' and SEL or 0)
            U.tabItem('F.A.Q.##hq', tabFaq, go == 'faq' and SEL or 0)
            imgui.EndTabBar()
        end
    end
    imgui.End()
    U.popTheme()
end))
