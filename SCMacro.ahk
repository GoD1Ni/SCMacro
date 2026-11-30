#NoEnv
#SingleInstance Force
#MaxThreadsPerHotkey 1
SetWorkingDir %A_ScriptDir%
CoordMode, Pixel, Screen
CoordMode, Mouse, Screen
global version := "1.0"

#Include %A_ScriptDir%\lib\Gdip_All.ahk
#Include %A_ScriptDir%\lib\Gdip_ImageSearch.ahk
#Include %A_ScriptDir%\lib\OCR\OCR.ahk

; if not A_IsAdmin
; {
;     RunArgs := ""
;     for _, Arg in A_Args
;         RunArgs .= " """ . Arg . """"
;     Run *RunAs "%A_ScriptFullPath%"%RunArgs%
;     ExitApp
; }

global delayLoop := 1000

global isRunning := false
global isTradeRunning := false
global isChecking := false
global isPaused := false
global discordLink := "https://discord.gg/AKUtsqddVX"
global funpayLink := "https://funpay.com/users/20494621/"

global SetingsMsg := ""
global SetingsCur := 0
global PostTradeWaitEnable := 1    ; 1 — ждать новое предложение после сделки, 0 — сразу продолжать поиск
global PostTradeWaitSec := 30      ; сколько секунд ждать после трейда (0 — не ждать)

global WebhookURL := ""
global WebHookCheckBox := 0
global WebHookCheckBoxAlarmEnd := 0
global WebHookCheckBoxMsgTradeStart := 0
global WebHookCheckBoxMsgTradeEnd := 0
global WebHookCheckBoxScreenshotTrade := 0

global MaxLogLines := 10  
global hLogBox := 0       
global LogTextData := ""  

global TradeX := 0
global TradeY := 565
global TradeW := 280
global TradeH := 335

; --- Параметры и зоны трейда (1920x1080) ---
global TradeTimeoutMs := 300000
global MaxReprice := 3
global PriceFieldX1 := 693
global PriceFieldY1 := 140
global PriceFieldX2 := 915
global PriceFieldY2 := 175
global PriceFieldClickX := 900
global PriceFieldClickY := 155

global TradeStatusX1 := 325
global TradeStatusY1 := 445
global TradeStatusX2 := 910
global TradeStatusY2 := 544
global TradeStatusLast := -2       
global TradeStatusCacheTick := 0
global TradeStatusCacheResult := 2

global DryRun := 0
global VerifyPriceField := 0
global PrepMaskNative := false  ; false — исходный порядок апскейла (пиксели как раньше); true — маска до апскейла
global PrepUseNativeMask := true ; нативный (машинный код x64) цикл маски; false — AHK-фолбэк
global isWorkerActive := false
global NotifyLast := 0
global TitleDragHeight := 56
global TitleDragRightMargin := 96

if (A_Args.Length() >= 1 && (A_Args[1] = "/grab" || A_Args[1] = "/test-price")) {
    Quiet := false
    Loop, % A_Args.Length() {
        if (A_Args[A_Index] = "quiet")
            Quiet := true
    }
    if (A_Args[1] = "/grab") {
        OutFile := (A_Args.Length() >= 2 && A_Args[2] != "quiet" ? A_Args[2] : "")
        GrabScreen(OutFile, Quiet)
    } else {
        TestRegion := (A_Args.Length() >= 2 && A_Args[2] != "quiet" ? A_Args[2] : "")
        TestPriceFromFile(TestRegion, Quiet)
    }
    ExitApp
}

if (A_Args.Length() >= 2 && (A_Args[1] = "/test-lot" || A_Args[1] = "/test-parse")) {
    Quiet := false
    Loop, % A_Args.Length() {
        if (A_Args[A_Index] = "quiet")
            Quiet := true
    }
    if (A_Args[1] = "/test-lot") {
        TestRegion := (A_Args.Length() >= 3 ? A_Args[3] : "")
        TestPrepare := (A_Args.Length() >= 4 ? A_Args[4] + 0 : 1)
        TestScale := (A_Args.Length() >= 5 ? A_Args[5] + 0 : 3)
        TestLotFromFile(A_Args[2], TestRegion, TestPrepare, TestScale, Quiet)
    } else {
        TestParseFromFile(A_Args[2], Quiet)
    }
    ExitApp
}

if (A_Args.Length() >= 1 && A_Args[1] = "/trade-status") {
    Quiet := false
    Loop, % A_Args.Length() {
        if (A_Args[A_Index] = "quiet")
            Quiet := true
    }
    TestTimeout := (A_Args.Length() >= 2 && A_Args[2] != "quiet" ? A_Args[2] + 0 : 15000)
    TestTradeStatus(TestTimeout, Quiet)
    ExitApp
}

if (A_Args.Length() >= 1 && A_Args[1] = "/bench-lot") {
    Quiet := false
    Loop, % A_Args.Length() {
        if (A_Args[A_Index] = "quiet")
            Quiet := true
    }
    BenchSrc := (A_Args.Length() >= 2 && A_Args[2] != "quiet" ? A_Args[2] : "")
    BenchIters := (A_Args.Length() >= 3 && A_Args[3] != "quiet" ? A_Args[3] + 0 : 5)
    BenchLot(BenchSrc, BenchIters, Quiet)
    ExitApp
}

SysGet, screenWidth, 0
SysGet, screenHeight, 1
if (screenWidth != 1920 || screenHeight != 1080) {
    LogMessage("Screen Resolution: " screenWidth "x" screenHeight " (Required: 1920x1080)")
}

OnMessage(0x0201, "WM_LBUTTONDOWN")

; ---------- Окно ----------
Gui, -Caption +Border
Gui, Color, 080808
Gui, Font, s10 c9CA3AF, Segoe UI

Gui, Add, Progress, x0 y0 w640 h57 c0F0F0F, 100
Gui, Add, Progress, x0 y57 w640 h5 cC1121F, 100

Gui, Font, s20 bold cC1121F, Segoe UI
Gui, Add, Text, x18 y8 w380 h40 +BackgroundTrans, HolyMacro
Gui, Font, s9 c6B7280, Segoe UI


Gui, Tab, 1
Gui, Font, s10 cE5E7EB, Segoe UI
Gui, Add, Tab3, x14 y72 w612 h340 vMainTab, Главная|Товар|Настройки|Вебхук

; --- Главная ---
Gui, Add, Progress, x34 y108 w572 h118 c1E1E1E, 100
Gui, Add, Progress, x34 y108 w4 h118 cC1121F, 100
Gui, Font, s9 bold cC1121F, Segoe UI
Gui, Add, Text, x50 y124 w520 h18 +BackgroundTrans, ГОТОВ К РАБОТЕ
Gui, Font, s9 normal c9CA3AF, Segoe UI
Gui, Add, Text, x50 y146 w540 h54 +BackgroundTrans, Нажмите ЗАПУСТИТЬ — макрос начнёт искать предложения обмена и работать по вашим ценам. Лот проверяется перед каждым подтверждением.

Gui, Font, s14 bold, Segoe UI
Gui, Add, Button, x180 y248 w280 h54 vStartButton gStartMacro, ▶  ЗАПУСТИТЬ

Gui, Font, s9 c6B7280, Segoe UI
Gui, Add, Text, x34 y332 w572 h18 Center +BackgroundTrans, F3 — пауза   ·   Ctrl+Alt+Esc — выход

; --- Товар ---
Gui, Tab, 2
; карточки-описания (кнопки НЕ должны пересекаться с Progress — иначе клик забирает Progress)
Gui, Add, Progress, x34 y106 w280 h52 c1E1E1E, 100
Gui, Add, Progress, x324 y106 w280 h52 c1E1E1E, 100
Gui, Add, Progress, x34 y192 w280 h52 c1E1E1E, 100
Gui, Add, Progress, x324 y192 w280 h52 c1E1E1E, 100
; Gui, Add, Progress, x34 y278 w280 h52 c1E1E1E, 100
; Gui, Add, Progress, x324 y278 w280 h52 c1E1E1E, 100

Gui, Font, s10 bold cE5E7EB, Segoe UI
Gui, Add, Text, x48 y114 w250 h18 +BackgroundTrans, Крафт
Gui, Add, Text, x338 y114 w250 h18 +BackgroundTrans, Мякоть и трава
; Gui, Add, Text, x48 y286 w250 h18 +BackgroundTrans, Протоартефакты
; Gui, Add, Text, x338 y286 w250 h18 +BackgroundTrans, Сезонные ящики
Gui, Add, Text, x48 y200 w250 h18 +BackgroundTrans, Инструменты и запчасти
Gui, Add, Text, x338 y200 w250 h18 +BackgroundTrans, Подарки и кейсы

Gui, Font, s8 normal c6B7280, Segoe UI
Gui, Add, Text, x48 y133 w250 h16 +BackgroundTrans, еда · реагенты · дроп
Gui, Add, Text, x338 y133 w250 h16 +BackgroundTrans, мякоть · минералы · трава
; Gui, Add, Text, x48 y219 w250 h16 +BackgroundTrans, протоартефакты · фрагменты
; Gui, Add, Text, x338 y219 w250 h16 +BackgroundTrans, сезонные контейнеры
Gui, Add, Text, x48 y219 w250 h16 +BackgroundTrans, запчасти · компоненты
Gui, Add, Text, x338 y219 w250 h16 +BackgroundTrans, подарки · кейсы

Gui, Font, s9, Segoe UI
Gui, Add, Button, x34 y162 w120 h26 gOpenSetingsWindowCraft, Настроить
Gui, Add, Button, x324 y162 w120 h26 gOpenSetingsWindowGrass, Настроить
; Gui, Add, Button, x34 y248 w120 h26 gOpenSetingsWindowProtoartifacts, Настроить
; Gui, Add, Button, x324 y248 w120 h26 gOpenSetingsWindowSeasonBox, Настроить
Gui, Add, Button, x34 y248 w120 h26 gOpenSetingsWindowTools, Настроить
Gui, Add, Button, x324 y248 w120 h26 gOpenSetingsWindowGifts, Настроить


GetSavedPrice(itemName, ByRef isChecked, defaultVal := "0") {
    pricesFile := A_ScriptDir . "\config\Prices.ini"
    selectedFile := A_ScriptDir . "\config\SelectedItems.ini"
    
    isChecked := 0
    val := ""

    if FileExist(selectedFile) {
        IniRead, selVal, %selectedFile%, Selected, %itemName%, MISSING
        
        if (selVal != "MISSING") {
            isChecked := 1 
            val := selVal
        }
    }

    if (val = "" || val = "ERROR") {
        if FileExist(pricesFile) {
            IniRead, val, %pricesFile%, Prices, %itemName%, %defaultVal%
        }
    }

    return (val = "ERROR" || val = "") ? defaultVal : val
}

SettingsWindowHeader(guiName, winW, headerNote) {
    minX := winW - 84
    closeX := winW - 46
    noteX := 168
    noteW := winW - noteX - 100

    Gui, %guiName%:Destroy
    Gui, %guiName%:+AlwaysOnTop -Caption +Border
    Gui, %guiName%:Color, 1E1E1E

    Gui, %guiName%:Add, Progress, x0 y0 w%winW% h57 c0F0F0F, 100
    Gui, %guiName%:Add, Progress, x0 y57 w%winW% h5 cC1121F, 100

    Gui, %guiName%:Font, s20 bold cC1121F, Segoe UI
    Gui, %guiName%:Add, Text, x18 y8 w150 h40 +BackgroundTrans, HolyMacro
    Gui, %guiName%:Font, s10 c9CA3AF, Segoe UI
    Gui, %guiName%:Add, Text, x%noteX% y20 w%noteW% h22 +BackgroundTrans, %headerNote%


    Gui, %guiName%:Color, , FFFFFF
}

SettingsWindowSection(guiName, x, y, w, h, title, withTopLine) {
    titleX := x + 16
    titleY := y + 12
    titleW := w - 32

    if (withTopLine)
        Gui, %guiName%:Add, Progress, x%x% y%y% w%w% h1 c2F2F2F, 100
    Gui, %guiName%:Add, Progress, x%x% y%y% w4 h%h% cC1121F, 100
    Gui, %guiName%:Font, s10 bold cE5E7EB, Segoe UI
    Gui, %guiName%:Add, Text, x%titleX% y%titleY% w%titleW% h18 +BackgroundTrans, %title%
}

SettingsWindowGroups(guiName, groups, prefix) {
    global  
    idx := 0

    for g, grp in groups {
        chkX := grp.chkX
        chkW := grp.chkW
        editX := grp.editX
        editW := grp.editW
        startY := grp.startY
        step := grp.step

        SettingsWindowSection(guiName, grp.cardX, grp.cardY, grp.cardW, grp.cardH, grp.title, g > 1)

        y := startY
        for i, it in grp.list {
            idx++
            name := it.name
            h := it.h ? it.h : 20
            editY := y + (h - 20) // 2

            savedPrice := GetSavedPrice(name, isChecked, "0")

            Gui, %guiName%:Font, s9 cE5E7EB, Segoe UI
            Gui, %guiName%:Add, Checkbox, Checked%isChecked% v%prefix%Chk%idx% x%chkX% y%y% w%chkW% h%h%, %name%
            Gui, %guiName%:Font, s10 c1F2937, Segoe UI
            Gui, %guiName%:Add, Edit, v%prefix%Price%idx% x%editX% y%editY% w%editW% h20 -E0x200 +Border, %savedPrice%

            y += step
        }
    }
}

SettingsWindowButtons(guiName, winW, winH, saveLabel, hintText) {
    btnY := winH - 48
    hintW := winW - 364

    Gui, %guiName%:Font, s10 bold, Segoe UI
    Gui, %guiName%:Add, Button, x16 y%btnY% w150 h32 g%saveLabel%, Сохранить
    Gui, %guiName%:Add, Button, x182 y%btnY% w150 h32 gSettingsClose, Отмена
    Gui, %guiName%:Font, s9 c9CA3AF, Segoe UI
    Gui, %guiName%:Add, Text, x348 y%btnY% w%hintW% h32 +BackgroundTrans, %hintText%
}

SettingsMinimize() {
    Gui, %A_Gui%:Minimize
}

SettingsClose() {
    Gui, %A_Gui%:Destroy
}

OpenSetingsWindowCraft() {
    global

    col1 := []
    col1.Push(Object("name", "Набор специй"))
    col1.Push(Object("name", "Дрожжи"))
    col1.Push(Object("name", "Помидор"))
    col1.Push(Object("name", "Чеснок"))
    col1.Push(Object("name", "Полутухая рыба"))
    col1.Push(Object("name", "Животный жир"))
    col1.Push(Object("name", "Колбасная нарезка"))
    col1.Push(Object("name", "Масло кабана"))
    col1.Push(Object("name", "Масло хрюши"))
    col1.Push(Object("name", "Масло шавки"))
    col1.Push(Object("name", "Копыто сильного кабана"))
    col1.Push(Object("name", "Банка с пшеном"))
    col1.Push(Object("name", "Молоко"))
    col1.Push(Object("name", "Фасолевый суп"))
    col1.Push(Object("name", "Жаркое из мутантов"))
    col1.Push(Object("name", "Армейские галеты"))
    col1.Push(Object("name", "Тесто"))
    col1.Push(Object("name", "Протёртые овощи"))
    col1.Push(Object("name", "Пломбир"))
    col1.Push(Object("name", "Лимон"))
    col1.Push(Object("name", "Хорог"))
    col1.Push(Object("name", "Боевой горох"))
    col1.Push(Object("name", "Варёный тунец"))
    col1.Push(Object("name", "Кофе"))
    col1.Push(Object("name", "Красная икра"))
    col1.Push(Object("name", "Отличная тушёнка"))
    col1.Push(Object("name", "Шпроты"))
    col1.Push(Object("name", "Аномальное шампанское"))
    col1.Push(Object("name", "Игристое шампанское"))


    col2 := []
    col2.Push(Object("name", "Реагенты"))
    col2.Push(Object("name", "Ртуть"))
    col2.Push(Object("name", "Нефть"))
    col2.Push(Object("name", "Нитроглицерин"))
    col2.Push(Object("name", "Глицерин"))
    col2.Push(Object("name", "Ацетилхлорид"))
    col2.Push(Object("name", "Хлор"))
    col2.Push(Object("name", "Психореагент"))
    col2.Push(Object("name", "Аминокислота"))
    col2.Push(Object("name", "Раствор йода"))
    col2.Push(Object("name", "Плазма крови"))
    col2.Push(Object("name", "Мутаген"))
    col2.Push(Object("name", "Теломераза"))
    col2.Push(Object("name", "Протромбин"))
    col2.Push(Object("name", "Водород"))
    col2.Push(Object("name", "Метан"))
    col2.Push(Object("name", "Нашатырь"))
    col2.Push(Object("name", "Углекислый газ"))
    col2.Push(Object("name", "Адреналин"))
    col2.Push(Object("name", "Гормоны"))
    col2.Push(Object("name", "Алюминиевый порошок"))
    col2.Push(Object("name", "Селитра"))
    col2.Push(Object("name", "Порох"))
    col2.Push(Object("name", "Дымный порох"))
    col2.Push(Object("name", "Хлорид алюминия"))
    col2.Push(Object("name", "Поташ"))
    col2.Push(Object("name", "Серная соль"))
    col2.Push(Object("name", "Промышленный растворитель"))


    col3 := []
    col3.Push(Object("name", "Остатки приборов «Шепота»"))
    col3.Push(Object("name", "Набор болтов"))
    col3.Push(Object("name", "Мультитул"))
    col3.Push(Object("name", "Железо"))
    col3.Push(Object("name", "Консервная банка"))
    col3.Push(Object("name", "Скворвода"))
    col3.Push(Object("name", "Кастрюля"))
    col3.Push(Object("name", "Сменный аккумулятор"))
    col3.Push(Object("name", "Сталь"))
    col3.Push(Object("name", "Набор кухонных ножей"))
    col3.Push(Object("name", "Газовый баллон"))
    col3.Push(Object("name", "Защитное снаряжение"))
    col3.Push(Object("name", "Аммиак"))
    col3.Push(Object("name", "Азотная кислота"))
    col3.Push(Object("name", "Серная кислота"))
    col3.Push(Object("name", "Колба с раствором"))
    col3.Push(Object("name", "Кровяная сыворотка"))
    col3.Push(Object("name", "Голова крысы"))
    col3.Push(Object("name", "Глаз зомби"))
    col3.Push(Object("name", "Опухоль мертвеца"))
    col3.Push(Object("name", "Гипофиз мертвеца"))
    col3.Push(Object("name", "Сердце Линь"))
    col3.Push(Object("name", "Тёмный Линь"))
    col3.Push(Object("name", "Чёрная селезёнка"))
    col3.Push(Object("name", "Селезенка мутанта из Любеча"))
    col3.Push(Object("name", "Сердце мутанта из Любеча"))
    col3.Push(Object("name", "Зажигательное покрытие"))
    col3.Push(Object("name", "Нейродетегенар"))
    col3.Push(Object("name", "Мутировавшие ферменты"))


    col4 := []
    col4.Push(Object("name", "Светящийся сахар"))
    col4.Push(Object("name", "Аномальная пыль"))
    col4.Push(Object("name", "Хрононыль"))
    col4.Push(Object("name", "Пыль изменения"))
    col4.Push(Object("name", "Странный артефакт"))
    col4.Push(Object("name", "Электросмесь"))
    col4.Push(Object("name", "Термическая смесь"))
    col4.Push(Object("name", "Морозная смесь"))
    col4.Push(Object("name", "Ноотроп"))
    col4.Push(Object("name", "Коагулянт"))
    col4.Push(Object("name", "Полимеры"))
    col4.Push(Object("name", "Ткань"))
    col4.Push(Object("name", "Клей"))
    col4.Push(Object("name", "Перчатки"))
    col4.Push(Object("name", "Гнилые доски"))
    col4.Push(Object("name", "Смазочные материалы"))
    col4.Push(Object("name", "Древесный уголь"))
    col4.Push(Object("name", "Технический спирт"))
    col4.Push(Object("name", "Борная кислота"))
    col4.Push(Object("name", "Едкий натрий"))
    col4.Push(Object("name", "Гремучая ртуть"))
    col4.Push(Object("name", "Динамит"))
    col4.Push(Object("name", "Гипс"))
    col4.Push(Object("name", "Самодельный светощум"))
    col4.Push(Object("name", "Граната «Кустарник-1»"))
    col4.Push(Object("name", "Бутылка чистой воды"))
    col4.Push(Object("name", "Пластиковая бутылка"))


    _craftGroups := []
    _craftGroups.Push(Object("title", "Кулинария", "list", col1, "cardX", 16, "cardY", 76, "cardW", 390, "cardH", 806, "chkX", 32, "chkW", 212, "editX", 250, "editW", 140, "startY", 116, "step", 26))
    _craftGroups.Push(Object("title", "Реагенты", "list", col2, "cardX", 438, "cardY", 76, "cardW", 390, "cardH", 806, "chkX", 454, "chkW", 212, "editX", 672, "editW", 140, "startY", 116, "step", 26))
    _craftGroups.Push(Object("title", "Дроп с монстров", "list", col3, "cardX", 860, "cardY", 76, "cardW", 390, "cardH", 806, "chkX", 876, "chkW", 212, "editX", 1094, "editW", 140, "startY", 116, "step", 26))
    _craftGroups.Push(Object("title", "Артефакты и материалы", "list", col4, "cardX", 1282, "cardY", 76, "cardW", 390, "cardH", 806, "chkX", 1298, "chkW", 212, "editX", 1516, "editW", 140, "startY", 116, "step", 26))

    SettingsWindowHeader(3, 1690, "Товар · Крафт")
    SettingsWindowGroups(3, _craftGroups, "Craft")
    SettingsWindowButtons(3, 1690, 954, "SaveCraft", "Позиции и цены сохраняются в настройки.")
    Gui, 3:Show, w1690 h954, HolyMacro
}

OpenSetingsWindowProtoartifacts() {
    global

    g1 := []
    g1.Push(Object("name", "Протоартефакт (Обычный)"))
    g1.Push(Object("name", "Протоартефакт (Необычный)"))
    g1.Push(Object("name", "Протоартефакт (Особый)"))
    g1.Push(Object("name", "Протоартефакт (Редкий)"))
    g1.Push(Object("name", "Протоартефакт (Исключительный)"))

    g2 := []
    g2.Push(Object("name", "Малый артефактный фрагмент"))
    g2.Push(Object("name", "Обычный артефактный фрагмент"))
    g2.Push(Object("name", "Крупный артефактный фрагмент"))
    g2.Push(Object("name", "Огромный артефактный фрагмент"))

    _protoGroups := []
    _protoGroups.Push(Object("title", "Протоартефакты", "list", g1, "cardX", 16, "cardY", 76, "cardW", 608, "cardH", 172, "chkX", 32, "chkW", 390, "editX", 440, "editW", 160, "startY", 116, "step", 25))
    _protoGroups.Push(Object("title", "Артефактные фрагменты", "list", g2, "cardX", 16, "cardY", 264, "cardW", 608, "cardH", 147, "chkX", 32, "chkW", 390, "editX", 440, "editW", 160, "startY", 304, "step", 25))

    SettingsWindowHeader(8, 640, "Товар · Протоартефакты")
    SettingsWindowGroups(8, _protoGroups, "Proto")
    SettingsWindowButtons(8, 640, 484, "SaveProtoartifacts", "Позиции и цены сохраняются в настройки.")
    Gui, 8:Show, w640 h484, HolyMacro
}

OpenSetingsWindowTools() {
    global

    g1 := []
    g1.Push(Object("name", "Продвинутые запчасти"))
    g1.Push(Object("name", "Стандартные запчасти"))
    g1.Push(Object("name", "Дешевые запчасти"))

    g2 := []
    g2.Push(Object("name", "Продвинутые инструменты"))
    g2.Push(Object("name", "Стандартные инструменты"))
    g2.Push(Object("name", "Дешевые инструменты"))

    g3 := []
    g3.Push(Object("name", "Набор компонентов оружия (Мастер)"))
    g3.Push(Object("name", "Набор компонентов оружия (Ветеран)"))
    g3.Push(Object("name", "Набор компонентов оружия (Новичок)"))

    g4 := []
    g4.Push(Object("name", "Набор компонентов брони (Мастер)"))
    g4.Push(Object("name", "Набор компонентов брони (Ветеран)"))
    g4.Push(Object("name", "Набор компонентов брони (Новичок)"))

    _toolsGroups := []
    _toolsGroups.Push(Object("title", "Запчасти", "list", g1, "cardX", 16, "cardY", 76, "cardW", 608, "cardH", 124, "chkX", 32, "chkW", 390, "editX", 440, "editW", 160, "startY", 116, "step", 26))
    _toolsGroups.Push(Object("title", "Инструменты", "list", g2, "cardX", 16, "cardY", 216, "cardW", 608, "cardH", 124, "chkX", 32, "chkW", 390, "editX", 440, "editW", 160, "startY", 256, "step", 26))
    _toolsGroups.Push(Object("title", "Компоненты оружия", "list", g3, "cardX", 16, "cardY", 356, "cardW", 608, "cardH", 124, "chkX", 32, "chkW", 390, "editX", 440, "editW", 160, "startY", 396, "step", 26))
    _toolsGroups.Push(Object("title", "Компоненты брони", "list", g4, "cardX", 16, "cardY", 496, "cardW", 608, "cardH", 124, "chkX", 32, "chkW", 390, "editX", 440, "editW", 160, "startY", 536, "step", 26))

    SettingsWindowHeader(4, 640, "Товар · Инструменты и запчасти")
    SettingsWindowGroups(4, _toolsGroups, "Tools")
    SettingsWindowButtons(4, 640, 692, "SaveTools", "Позиции и цены сохраняются в настройки.")
    Gui, 4:Show, w640 h692, HolyMacro
}

OpenSetingsWindowGrass() {
    global

    g1 := []
    g1.Push(Object("name", "Мякоть солевика"))
    g1.Push(Object("name", "Мякоть мятноплода"))
    g1.Push(Object("name", "Мякоть сластены"))
    g1.Push(Object("name", "Мякоть спиртня"))
    g1.Push(Object("name", "Мякоть куборбуза"))
    g1.Push(Object("name", "Мякоть лимонника"))

    g2 := []
    g2.Push(Object("name", "Тусклые минералы"))
    g2.Push(Object("name", "Изумрудные минералы"))
    g2.Push(Object("name", "Лазурные минералы"))
    g2.Push(Object("name", "Пурпурные минералы"))
    g2.Push(Object("name", "Алые минералы"))
    g2.Push(Object("name", "Золотые минералы"))

    g3 := []
    g3.Push(Object("name", "Бледнолист"))
    g3.Push(Object("name", "Кислотная крапива"))
    g3.Push(Object("name", "Водонос"))
    g3.Push(Object("name", "Гнозис"))
    g3.Push(Object("name", "Чертоцвет"))
    g3.Push(Object("name", "Янтарная полынь"))

    _grassGroups := []
    _grassGroups.Push(Object("title", "Мякоть", "list", g1, "cardX", 16, "cardY", 76, "cardW", 608, "cardH", 197, "chkX", 32, "chkW", 390, "editX", 440, "editW", 160, "startY", 116, "step", 25))
    _grassGroups.Push(Object("title", "Минералы", "list", g2, "cardX", 16, "cardY", 289, "cardW", 608, "cardH", 197, "chkX", 32, "chkW", 390, "editX", 440, "editW", 160, "startY", 329, "step", 25))
    _grassGroups.Push(Object("title", "Трава", "list", g3, "cardX", 16, "cardY", 502, "cardW", 608, "cardH", 197, "chkX", 32, "chkW", 390, "editX", 440, "editW", 160, "startY", 542, "step", 25))

    SettingsWindowHeader(5, 640, "Товар · Мякоть и трава")
    SettingsWindowGroups(5, _grassGroups, "Grass")
    SettingsWindowButtons(5, 640, 768, "SaveGrass", "Позиции и цены сохраняются в настройки.")
    Gui, 5:Show, w640 h768, HolyMacro
}

OpenSetingsWindowSeasonBox() {
    global

    items := []
    items.Push(Object("name", "Промерзший хабар"))
    items.Push(Object("name", "Загадочная добыча"))
    items.Push(Object("name", "Дар «Шепота»"))
    items.Push(Object("name", "Забытые припасы"))
    items.Push(Object("name", "Черный Презент"))
    items.Push(Object("name", "Тактический запас"))
    items.Push(Object("name", "Благодать Перуна"))

    ; список используется в SaveSeasonBox()
    _seasonItems := items
    _caseItems := []

    _seasonGroups := []
    _seasonGroups.Push(Object("title", "Сезонные ящики", "list", items, "cardX", 16, "cardY", 76, "cardW", 608, "cardH", 222, "chkX", 32, "chkW", 390, "editX", 440, "editW", 160, "startY", 116, "step", 25))

    SettingsWindowHeader(6, 640, "Товар · Сезонные ящики")
    SettingsWindowGroups(6, _seasonGroups, "Season")
    SettingsWindowButtons(6, 640, 370, "SaveSeasonBox", "Позиции и цены сохраняются в настройки.")
    Gui, 6:Show, w640 h370, HolyMacro
}

OpenSetingsWindowGifts() {
    global

    giftsList := []
    giftsList.Push(Object("name", "Подарок 1"))
    giftsList.Push(Object("name", "Подарок 2"))
    giftsList.Push(Object("name", "Подарок 3"))
    giftsList.Push(Object("name", "Кейс 1"))
    giftsList.Push(Object("name", "Кейс 2"))
    giftsList.Push(Object("name", "Кейс 3"))

    _giftsGroups := []
    _giftsGroups.Push(Object("title", "Подарки и кейсы", "list", giftsList, "cardX", 16, "cardY", 76, "cardW", 608, "cardH", 197, "chkX", 32, "chkW", 390, "editX", 440, "editW", 160, "startY", 116, "step", 25))

    SettingsWindowHeader(7, 640, "Товар · Подарки и кейсы")
    SettingsWindowGroups(7, _giftsGroups, "Gifts")
    SettingsWindowButtons(7, 640, 345, "SaveGifts", "Позиции и цены сохраняются в настройки.")
    Gui, 7:Show, w640 h345, HolyMacro
}


SaveGifts() {
    global
    Gui, 7:Submit, NoHide
    cfgDir := A_ScriptDir . "\config\"
    if !FileExist(cfgDir)
        FileCreateDir, %cfgDir%

    pricesFile := cfgDir . "Prices.ini"
    selectedFile := cfgDir . "SelectedItems.ini"
    idx := 0

    for g, grp in _giftsGroups {

        for i, it in grp.list {
            idx++
            v := GiftsPrice%idx%
            IniWrite, %v%, %pricesFile%, Prices, % it.name

            if (GiftsChk%idx%) {
                IniWrite, %v%, %selectedFile%, Selected, % it.name
            } else {
                IniDelete, %selectedFile%, Selected, % it.name
            }
        }
    }
}

SaveCraft() {
    global
    Gui, 3:Submit, NoHide

    cfgDir := A_ScriptDir . "\config\"
    if !FileExist(cfgDir)
        FileCreateDir, %cfgDir%
    pricesFile   := cfgDir . "Prices.ini"
    selectedFile := cfgDir . "SelectedItems.ini"

    idx := 0
    for g, grp in _craftGroups {
        for i, it in grp.list {
            idx++
            v := CraftPrice%idx%
            IniWrite, %v%, %pricesFile%, Prices, % it.name
            if (CraftChk%idx%)
                IniWrite, %v%, %selectedFile%, Selected, % it.name
            else
                IniDelete, %selectedFile%, Selected, % it.name
        }
    }
}

SaveProtoartifacts() {
    global
    Gui, 8:Submit, NoHide

    cfgDir := A_ScriptDir . "\config\"
    if !FileExist(cfgDir)
        FileCreateDir, %cfgDir%
    pricesFile   := cfgDir . "Prices.ini"
    selectedFile := cfgDir . "SelectedItems.ini"

    idx := 0
    for g, grp in _protoGroups {
        for i, it in grp.list {
            idx++
            v := ProtoPrice%idx%
            IniWrite, %v%, %pricesFile%, Prices, % it.name
            if (ProtoChk%idx%)
                IniWrite, %v%, %selectedFile%, Selected, % it.name
            else
                IniDelete, %selectedFile%, Selected, % it.name
        }
    }
}

SaveTools() {
    global
    Gui, 4:Submit, NoHide

    cfgDir := A_ScriptDir . "\config\"
    if !FileExist(cfgDir)
        FileCreateDir, %cfgDir%
    pricesFile   := cfgDir . "Prices.ini"
    selectedFile := cfgDir . "SelectedItems.ini"

    idx := 0
    for g, grp in _toolsGroups {
        for i, it in grp.list {
            idx++
            v := ToolsPrice%idx%
            IniWrite, %v%, %pricesFile%, Prices, % it.name
            if (ToolsChk%idx%)
                IniWrite, %v%, %selectedFile%, Selected, % it.name
            else
                IniDelete, %selectedFile%, Selected, % it.name
        }
    }
}

SaveGrass() {
    global
    Gui, 5:Submit, NoHide

    cfgDir := A_ScriptDir . "\config\"
    if !FileExist(cfgDir)
        FileCreateDir, %cfgDir%
    pricesFile   := cfgDir . "Prices.ini"
    selectedFile := cfgDir . "SelectedItems.ini"

    idx := 0
    for g, grp in _grassGroups {
        for i, it in grp.list {
            idx++
            v := GrassPrice%idx%
            IniWrite, %v%, %pricesFile%, Prices, % it.name
            if (GrassChk%idx%)
                IniWrite, %v%, %selectedFile%, Selected, % it.name
            else
                IniDelete, %selectedFile%, Selected, % it.name
        }
    }
}

SaveSeasonBox() {
    global
    Gui, 6:Submit, NoHide

    cfgDir := A_ScriptDir . "\config\"
    if !FileExist(cfgDir)
        FileCreateDir, %cfgDir%
    pricesFile   := cfgDir . "Prices.ini"
    selectedFile := cfgDir . "SelectedItems.ini"

    for i, it in _seasonItems {
        val := SeasonPrice%i%
        IniWrite, %val%, %pricesFile%, Prices, % it.name
    }
    for i, it in _caseItems {
        val := CasePrice%i%
        IniWrite, %val%, %pricesFile%, Prices, % it.name
    }
    for i, it in _seasonItems {
        if (SeasonChk%i%) {
            val := SeasonPrice%i%
            IniWrite, %val%, %selectedFile%, Selected, % it.name
        } else {
            IniDelete, %selectedFile%, Selected, % it.name
        }
    }
    for i, it in _caseItems {
        if (CaseChk%i%) {
            val := CasePrice%i%
            IniWrite, %val%, %selectedFile%, Selected, % it.name
        } else {
            IniDelete, %selectedFile%, Selected, % it.name
        }
    }
}

Gui, Tab, 3
Gui, Font, s9 bold c9CA3AF, Segoe UI
Gui, Add, Text, x34 y110 w560 h16 +BackgroundTrans, ТЕКСТ СООБЩЕНИЯ В ЧАТ (до 140 символов)
Gui, Font, s10 c1F2937, Segoe UI
Gui, Add, Edit, x34 y130 w560 h26 -E0x200 +Border vInputMsg, %SetingsMsg%
GuiControl, +Limit, InputMsg

; Gui, Font, s9 bold c9CA3AF, Segoe UI
; Gui, Add, Text, x34 y176 w560 h16 +BackgroundTrans, ЛИМИТ ДЕНЕГ НА СДЕЛКУ (0 — без ограничения)
; Gui, Font, s10 c1F2937, Segoe UI
; Gui, Add, Edit, x34 y196 w180 h26 -E0x200 +Border vInputCur, %SetingsCur%

Gui, Font, s9 bold c9CA3AF, Segoe UI
Gui, Add, Text, x34 y242 w560 h16 +BackgroundTrans, ОЖИДАНИЕ ПОСЛЕ ТРЕЙДА (0 — не ждать)
Gui, Font, s10 c9CA3AF, Segoe UI
Gui, Add, CheckBox, x36 y268 w200 h22 +BackgroundTrans vPostTradeWaitEnable, Ждать новое предложение
Gui, Font, s10 c1F2937, Segoe UI
Gui, Add, Edit, x246 y266 w70 h26 -E0x200 +Border vInputPostTradeWait, %PostTradeWaitSec%
Gui, Font, s9 c9CA3AF, Segoe UI
Gui, Add, Text, x326 y270 w60 h18 +BackgroundTrans, сек
Gui, Font, s8 normal c6B7280, Segoe UI

Gui, Font, s10 bold, Segoe UI
Gui, Add, Button, x34 y360 w150 h32 gSaveInput, Сохранить

Gui, Tab, 4
Gui, Font, s9 bold c9CA3AF, Segoe UI
Gui, Add, Text, x34 y110 w560 h16 +BackgroundTrans, ССЫЛКА НА DISCORD-ВЕБХУК
Gui, Font, s10 c1F2937, Segoe UI
Gui, Add, Edit, x34 y130 w560 h26 -E0x200 +Border vInputWebHook, %WebHookURL%

Gui, Font, s10 c9CA3AF, Segoe UI
Gui, Add, CheckBox, x36 y172 w420 h22 +BackgroundTrans vWebHookCheckBox, Включить вебхук
Gui, Add, CheckBox, x36 y200 w520 h22 +BackgroundTrans vWebHookCheckBoxScreenshotTrade, Автоматический скриншот трейда
; Gui, Add, CheckBox, x36 y228 w520 h22 +BackgroundTrans vWebHookCheckBoxAlarmEnd, Оповещение о конце работы макроса
; Gui, Add, CheckBox, x36 y256 w520 h22 +BackgroundTrans vWebHookCheckBoxMsgTradeStart, Сообщение о начале трейда
; Gui, Add, CheckBox, x36 y284 w520 h22 +BackgroundTrans vWebHookCheckBoxMsgTradeEnd, Сообщение о конце трейда

Gui, Font, s10 bold, Segoe UI
Gui, Add, Button, x34 y360 w150 h32 gSaveInput, Сохранить

pToken := Gdip_Startup()
if (!pToken) {
    MsgBox, Ошибка запуска GDI+! Проверьте Gdip_All.ahk.
    ExitApp
}
OnExit("ExitFunc")

LoadInput()
Gui, Show, w640 h440, HolyMacro
Return

CloseGui() {
    ExitApp
}

~F3::
if (isRunning) {
    if (isPaused)
        ResumeMacro()
    else
        PauseMacro()
}
return


WM_LBUTTONDOWN(wParam, lParam, msg, hwnd) {
    global TitleDragHeight, TitleDragRightMargin

    top := DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr")   
    if (!top)
        return

    VarSetCapacity(pt, 8, 0)
    DllCall("GetCursorPos", "Ptr", &pt)
    DllCall("ScreenToClient", "Ptr", top, "Ptr", &pt)
    cx := NumGet(pt, 0, "Int")
    cy := NumGet(pt, 4, "Int")

    MouseGetPos,,, mWin, hCtrl, 2

    VarSetCapacity(rc, 16, 0)
    DllCall("GetClientRect", "Ptr", top, "Ptr", &rc)
    winW := NumGet(rc, 8, "Int")

    inHeader := (cy < TitleDragHeight && cx < winW - TitleDragRightMargin)
    if (!inHeader && hCtrl)
        return

    PostMessage, 0xA1, 2,,, ahk_id %top%
}

MinimizeGui() {
    Gui, Minimize
    return
}

StartMacro() {
    global
    static overlayCreated := false
    if (isRunning) {          ; макрос уже запущен — кнопка работает как пауза/продолжение
        if (isPaused)
            ResumeMacro()
        else
            PauseMacro()
        return
    }
    if (isWorkerActive) {
        Loop, 50 {
            Sleep, 100
            if (!isWorkerActive)
                break
        }
        if (isWorkerActive) {
            MsgBox, 48, HolyMacro, Предыдущий цикл ещё завершается. Подождите и нажмите ЗАПУСТИТЬ снова.
            return
        }
    }
    if (!overlayCreated) {
        CreateLogOverlay()
        overlayCreated := true
    }
    isRunning := true
    LogTextData := ""
    GuiControl, Log:, %hLogBox%, 
    GuiControl, 1:, StartButton, ⏸ ПАУЗА
    GuiControl, 1:+BackgroundFF5555, StartButton
    Gui, 1:Hide
    Gui, Log:Show, NoActivate 

    MacroLoop()
}

PauseMacro() {
    global
    if (!isRunning || isPaused)
        return
    isPaused := true
    isChecking := false
    LogMessage("Пауза", false)
    Gui, Log:Hide
    GuiControl, 1:, StartButton, ▶ ПРОДОЛЖИТЬ
    GuiControl, 1:+Background4CAF50, StartButton
    Gui, 1:Show
}

ResumeMacro() {
    global
    if (!isRunning || !isPaused)
        return
    isPaused := false
    isChecking := true
    LogMessage("Продолжаю поиск трейда", false)
    Gui, 1:Hide
    GuiControl, 1:, StartButton, ⏸ ПАУЗА
    GuiControl, 1:+BackgroundFF5555, StartButton
    Gui, Log:Show, NoActivate
}

SaveInput() {
    Gui, Submit, NoHide
    global WebHookCheckBox
    global WebHookCheckBoxAlarmEnd
    global WebHookCheckBoxMsgTradeStart
    global WebHookCheckBoxMsgTradeEnd
    global WebHookCheckBoxScreenshotTrade
    global PostTradeWaitSec, PostTradeWaitEnable

    GuiControlGet, SetingsMsg,, InputMsg
    SetingsMsg := Trim(SetingsMsg)
    GuiControlGet, SetingsCur,, InputCur
    SetingsCur := Trim(SetingsCur)
    GuiControlGet, PostTradeWaitSec,, InputPostTradeWait
    PostTradeWaitSec := Trim(PostTradeWaitSec)
    GuiControlGet, PostTradeWaitEnable,, PostTradeWaitEnable
    PostTradeWaitEnable := PostTradeWaitEnable ? 1 : 0
    GuiControlGet, WebHookURL,, InputWebHook
    WebHookURL := Trim(WebHookURL)

    ConfigFolder := A_ScriptDir . "\config"
    ConfigFile := ConfigFolder . "\macro_settings.ini"

    if (!FileExist(ConfigFolder)) {
        FileCreateDir, %ConfigFolder%
    }

    if (!FileExist(ConfigFile)) {
        IniWrite, %A_Space%, %ConfigFile%, Settings, Message
        IniWrite, 0, %ConfigFile%, Settings, Canspend
        IniWrite, 30, %ConfigFile%, Settings, PostTradeWait
        IniWrite, 1, %ConfigFile%, Settings, PostTradeWaitEnable
        IniWrite, %A_Space%, %ConfigFile%, WebHook, DiscordWebHookURL
        IniWrite, False, %ConfigFile%, WebHook, WebHookEnable
        IniWrite, False, %ConfigFile%, WebHook, WebHookAlarmEnd
        IniWrite, False, %ConfigFile%, WebHook, WebHookMsgTradeStart
        IniWrite, False, %ConfigFile%, WebHook, WebHookMsgTradeEnd
        IniWrite, False, %ConfigFile%, WebHook, WebHookScreenshotTrade
    }
    if (WebHookCheckBox == 1){
        if (RegExMatch(WebHookURL, "^https://discord\.com/api/webhooks/")) {
            IniWrite, %WebHookURL%, %ConfigFile%, WebHook, DiscordWebHookURL
        } else {
            MsgBox, 16, Ошибка, Введен неверный Discord Webhook!
            return
        }
    }

    if (StrLen(SetingsMsg) > 140) {
        MsgBox, 16, Ошибка, Сообщение слишком длинное! Максимум 140 символов.
        return
    } else {
        IniWrite, %SetingsMsg%, %ConfigFile%, Settings, Message
    }

    if SetingsCur is not integer
    {
        MsgBox, 16, Ошибка, В поле "Кол-во денег которое можно потратить" должно быть число!
        return
    }
    if (SetingsCur + 0 < 0)
    {
        MsgBox, 16, Ошибка, Лимит не может быть отрицательным!
        return
    }
    IniWrite, %SetingsCur%, %ConfigFile%, Settings, Canspend

    if PostTradeWaitSec is not integer
    {
        MsgBox, 16, Ошибка, В поле "Ожидание после трейда" должно быть целое число секунд!
        return
    }
    if (PostTradeWaitSec + 0 < 0 || PostTradeWaitSec + 0 > 600)
    {
        MsgBox, 16, Ошибка, Ожидание после трейда: допустимо от 0 до 600 секунд!
        return
    }
    IniWrite, %PostTradeWaitSec%, %ConfigFile%, Settings, PostTradeWait
    IniWrite, %PostTradeWaitEnable%, %ConfigFile%, Settings, PostTradeWaitEnable

    IniWrite, %WebHookCheckBox%, %ConfigFile%, WebHook, WebHookEnable
    IniWrite, %WebHookCheckBoxAlarmEnd%, %ConfigFile%, WebHook, WebHookAlarmEnd
    IniWrite, %WebHookCheckBoxMsgTradeStart%, %ConfigFile%, WebHook, WebHookMsgTradeStart
    IniWrite, %WebHookCheckBoxMsgTradeEnd%, %ConfigFile%, WebHook, WebHookMsgTradeEnd
    IniWrite, %WebHookCheckBoxScreenshotTrade%, %ConfigFile%, WebHook, WebHookScreenshotTrade
    Return
}

LoadInput() {
    global SetingsMsg, SetingsCur, WebHookURL
    global WebHookCheckBox, WebHookCheckBoxAlarmEnd, WebHookCheckBoxMsgTradeStart, WebHookCheckBoxMsgTradeEnd, WebHookCheckBoxScreenshotTrade, DryRun, VerifyPriceField
    global PostTradeWaitSec, PostTradeWaitEnable

    ConfigFile := A_ScriptDir . "\config\macro_settings.ini"

    if (!FileExist(ConfigFile)) {
        return
    }

    IniRead, SetingsMsg, %ConfigFile%, Settings, Message, %A_Space%
    IniRead, SetingsCur, %ConfigFile%, Settings, Canspend, 0
    IniRead, PostTradeWaitSec, %ConfigFile%, Settings, PostTradeWait, 30
    IniRead, PostTradeWaitEnable, %ConfigFile%, Settings, PostTradeWaitEnable, 1
    IniRead, WebHookURL, %ConfigFile%, WebHook, DiscordWebHookURL, %A_Space%
    IniRead, WebHookCheckBox, %ConfigFile%, WebHook, WebHookEnable, 0
    IniRead, WebHookCheckBoxAlarmEnd, %ConfigFile%, WebHook, WebHookAlarmEnd, 0
    IniRead, WebHookCheckBoxMsgTradeStart, %ConfigFile%, WebHook, WebHookMsgTradeStart, 0
    IniRead, WebHookCheckBoxMsgTradeEnd, %ConfigFile%, WebHook, WebHookMsgTradeEnd, 0
    IniRead, WebHookCheckBoxScreenshotTrade, %ConfigFile%, WebHook, WebHookScreenshotTrade, 0
    IniRead, DryRun, %ConfigFile%, Settings, DryRun, 0
    IniRead, VerifyPriceField, %ConfigFile%, Settings, VerifyPriceField, 1

    GuiControl,, InputMsg, %SetingsMsg%
    GuiControl,, InputCur, %SetingsCur%
    GuiControl,, InputPostTradeWait, %PostTradeWaitSec%
    GuiControl,, PostTradeWaitEnable, %PostTradeWaitEnable%
    GuiControl,, InputWebHook, %WebHookURL%
    GuiControl,, WebHookCheckBox, %WebHookCheckBox%
    GuiControl,, WebHookCheckBoxAlarmEnd, %WebHookCheckBoxAlarmEnd%
    GuiControl,, WebHookCheckBoxMsgTradeStart, %WebHookCheckBoxMsgTradeStart%
    GuiControl,, WebHookCheckBoxMsgTradeEnd, %WebHookCheckBoxMsgTradeEnd%
    GuiControl,, WebHookCheckBoxScreenshotTrade, %WebHookCheckBoxScreenshotTrade%
    return
}


LogMessage(TextToLog, SendWebhook := true) {
    global LogTextData, MaxLogLines, hLogBox
    FormatTime, CurrentTime,, [HH:mm:ss]
    FullLine := CurrentTime " " TextToLog
    
    if (LogTextData = "") {
        LogTextData := FullLine
    } else {
        LogTextData := FullLine "`n" LogTextData
    }
    
    StringSplit, LinesArray, LogTextData, `n
    
    if (LinesArray0 > MaxLogLines) {
        NewText := ""
        Loop, %MaxLogLines% {
            NewText .= LinesArray%A_Index% "`n"
        }
        LogTextData := RTrim(NewText, "`n")
    }
    
    if (hLogBox)
        GuiControl, Log:, %hLogBox%, %LogTextData%

    ; служебные повторы (например «Поиск трейда...») в вебхук не отправляем
    if (SendWebhook)
        NotifyDiscord(TextToLog)

}

NotifyDiscord(Msg, Force := false) {
    global WebHookCheckBox, WebhookURL, NotifyLast, DryRun
    if (DryRun || WebHookCheckBox != 1 || WebhookURL = "" || Msg = "")
        return false
    if (!Force && A_TickCount - NotifyLast < 2000)
        return false
    NotifyLast := A_TickCount
    return Discord_Send(WebhookURL, Msg)
}

CreateLogOverlay() {
    global hLogBox
    Gui, Log:+AlwaysOnTop -Caption +ToolWindow +Disabled +E0x20 +LastFound
    Gui, Log:Color, 0F0F0F
    WinSet, Transparent, 215
    Gui, Log:Add, Progress, x0 y0 w484 h28 c0A0A0A, 100
    Gui, Log:Add, Progress, x0 y28 w484 h2 cC1121F, 100
    Gui, Log:Font, s9 bold cC1121F, Segoe UI
    Gui, Log:Add, Text, x12 y6 w440 h16 +BackgroundTrans, ЛОГ
    Gui, Log:Font, s8 normal cE5E7EB, Consolas
    Gui, Log:Add, Text, x12 y38 w456 h144 +BackgroundTrans hwndhLogBox
    Gui, Log:Show, x1400 y830 w484 h190 Hide, MacroOverlayLogs
}

Discord_SendScreen(WebhookURL, Message := "", Username := "SCMacro", AvatarURL := "") {
    global DryRun
    if (DryRun || WebhookURL = "" || !InStr(WebhookURL, "http"))
        return false
    hwndGame := GameWinHwnd()
    Target := hwndGame ? "hwnd:" . hwndGame : 1
    pBitmap := Gdip_BitmapFromScreen(Target)
    if (pBitmap < 1)
        return false
    
    TempFile := A_ScriptDir . "\lib\OCR\Discord_SendScreen.png"
    Gdip_SaveBitmapToFile(pBitmap, TempFile)
    Gdip_DisposeImage(pBitmap)
    
    Result := Discord_SendFile(WebhookURL, TempFile, Message, Username, AvatarURL)
    FileDelete, %TempFile%
    return Result
}


Discord_Send(WebhookURL, Message := "", ImagePath := "", Username := "SCMacro", AvatarURL := "") {
    if (ImagePath = "") {
        if (Message = "")
            return false
        return Discord_SendText(WebhookURL, Message, Username, AvatarURL)
    }

    if !InStr(ImagePath, ":")
        ImagePath := A_ScriptDir . "\" . LTrim(ImagePath, "\")

    if !FileExist(ImagePath) {
        return false
    }

    return Discord_SendFile(WebhookURL, ImagePath, Message, Username, AvatarURL)
}

Discord_SendText(WebhookURL, Message, Username := "", AvatarURL := "") {
    json := "{"
    json .= """content"": """ . Discord_EscapeJson(Message) . """"
    if (Username != "")
        json .= ", ""username"": """ . Discord_EscapeJson(Username) . """"
    if (AvatarURL != "")
        json .= ", ""avatar_url"": """ . Discord_EscapeJson(AvatarURL) . """"
    json .= "}"

    return Discord_HttpPostJson(WebhookURL, json)
}

Discord_SendFile(WebhookURL, FilePath, Message := "", Username := "", AvatarURL := "") {
    if (WebhookURL = "" || !InStr(WebhookURL, "http") || !FileExist(FilePath))
        return false
    SplitPath, FilePath, FileName
    Boundary := "----AHKDiscordBoundary" . A_TickCount

    Stream := ComObjCreate("ADODB.Stream")
    Stream.Type := 1
    Stream.Open()

    json := "{"
    json .= """content"": """ . Discord_EscapeJson(Message) . """"
    if (Username != "")
        json .= ", ""username"": """ . Discord_EscapeJson(Username) . """"
    if (AvatarURL != "")
        json .= ", ""avatar_url"": """ . Discord_EscapeJson(AvatarURL) . """"
    json .= "}"

    headerJson := "--" . Boundary . "`r`n"
    headerJson .= "Content-Disposition: form-data; name=""payload_json""`r`n"
    headerJson .= "Content-Type: application/json; charset=utf-8`r`n`r`n"
    headerJson .= json . "`r`n"
    Discord_WriteUtf8ToStream(Stream, headerJson)

    headerFile := "--" . Boundary . "`r`n"
    headerFile .= "Content-Disposition: form-data; name=""files[0]""; filename=""" . FileName . """`r`n"
    headerFile .= "Content-Type: application/octet-stream`r`n`r`n"
    Discord_WriteUtf8ToStream(Stream, headerFile)

    FileStream := ComObjCreate("ADODB.Stream")
    FileStream.Type := 1
    FileStream.Open()
    FileStream.LoadFromFile(FilePath)
    Stream.Write(FileStream.Read())
    FileStream.Close()

    footer := "`r`n--" . Boundary . "--`r`n"
    Discord_WriteUtf8ToStream(Stream, footer)

    Stream.Position := 0
    PostData := Stream.Read()
    Stream.Close()

    http := ComObjCreate("WinHttp.WinHttpRequest.5.1")
    http.SetTimeouts(5000, 5000, 5000, 5000)
    http.Open("POST", WebhookURL, false)
    http.SetRequestHeader("Content-Type", "multipart/form-data; boundary=" . Boundary)
    try {
        http.Send(PostData)
    } catch e {
        return false
    }

    return (http.Status >= 200 && http.Status < 300)
}

Discord_HttpPostJson(URL, JsonString) {
    if (URL = "" || !InStr(URL, "http"))
        return false
    try {
        Stream := ComObjCreate("ADODB.Stream")
        Stream.Type := 1
        Stream.Open()
        Discord_WriteUtf8ToStream(Stream, JsonString)
        Stream.Position := 0
        PostData := Stream.Read()
        Stream.Close()

        http := ComObjCreate("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(5000, 5000, 5000, 5000)
        http.Open("POST", URL, false)
        http.SetRequestHeader("Content-Type", "application/json; charset=utf-8")
        http.Send(PostData)

        return (http.Status >= 200 && http.Status < 300)
    } catch e {
        return false
    }
}

Discord_WriteUtf8ToStream(TargetStream, Text) {
    if (Text = "")
        return
    TempStream := ComObjCreate("ADODB.Stream")
    TempStream.Type := 2 
    TempStream.Charset := "utf-8"
    TempStream.Open()
    TempStream.WriteText(Text)
    
    TempStream.Position := 3
    TempStream.CopyTo(TargetStream)
    TempStream.Close()
}

Discord_EscapeJson(Str) {
    Str := StrReplace(Str, "\", "\\")
    Str := StrReplace(Str, """", "\""")
    Str := StrReplace(Str, "`r", "\r")
    Str := StrReplace(Str, "`n", "\n")
    Str := StrReplace(Str, "`t", "\t")
    return Str
}


; ---------- Маска зоны лота: черный текст по белому фону ----------
; Таблицы допусков каналов: бит i = «значение канала попадает в допуск цвета i».
; Пересечение трех таблиц (R & G & B) точно повторяет прежнюю проверку 7 цветов с Tolerance 60.
MaskBuildTables(ByRef T1, ByRef T2, ByRef T3, ByRef p1, ByRef p2, ByRef p3) {
    static Ranges := "133,253,107,227,25,145|127,247,12,132,21,141|111,231,28,148,88,208|48,168,44,164,115,235|118,238,118,238,118,238|26,146,105,225,26,146|88,208,88,208,88,208"

    VarSetCapacity(T1, 1024, 0), VarSetCapacity(T2, 1024, 0), VarSetCapacity(T3, 1024, 0)
    Loop, 256 {
        v := A_Index - 1
        m1 := 0, m2 := 0, m3 := 0, bit := 1
        for _, rng in StrSplit(Ranges, "|") {
            r := StrSplit(rng, ",")
            if (v >= r[1] && v <= r[2])
                m1 |= bit
            if (v >= r[3] && v <= r[4])
                m2 |= bit
            if (v >= r[5] && v <= r[6])
                m3 |= bit
            bit += bit
        }
        NumPut(m1, T1, v * 4, "UInt"), NumPut(m2, T2, v * 4, "UInt"), NumPut(m3, T3, v * 4, "UInt")
    }
    p1 := &T1, p2 := &T2, p3 := &T3
    return true
}

BytesPut32(ByRef B, off, val) {
    B[off + 1] := val & 0xFF
    B[off + 2] := (val >> 8) & 0xFF
    B[off + 3] := (val >> 16) & 0xFF
    B[off + 4] := (val >> 24) & 0xFF
}

BytesPutPtr(ByRef B, ptr) {
    Loop, 8
        B.Push((ptr >> (8 * (A_Index - 1))) & 0xFF)
}

; Машинный код маски (x64): Mask(scan0, stride, w, h). 15 инструкций на пиксель.
MaskBuildCode(w, pR, pG, pB) {
    static CodeBuf := 0

    if (A_PtrSize != 8 || w <= 0)
        return 0

    B := []
    B.Push(0x53, 0x56, 0x57, 0x55)                      ; push rbx, rsi, rdi, rbp
    B.Push(0x49, 0x89, 0xCA)                            ; mov r10, rcx        p = scan0
    B.Push(0x41, 0x89, 0xD3)                            ; mov r11d, edx       stride
    B.Push(0x45, 0x85, 0xC9)                            ; test r9d, r9d       h
    jlePos := B.Length()
    B.Push(0x0F, 0x8E, 0, 0, 0, 0)                      ; jle done
    rifR := B.Length()
    B.Push(0x48, 0x8B, 0x35, 0, 0, 0, 0)                ; mov rsi, [rip+disp] таблица R
    rifG := B.Length()
    B.Push(0x48, 0x8B, 0x3D, 0, 0, 0, 0)                ; mov rdi, [rip+disp] таблица G
    rifB := B.Length()
    B.Push(0x48, 0x8B, 0x1D, 0, 0, 0, 0)                ; mov rbx, [rip+disp] таблица B
    rowPos := B.Length()
    B.Push(0xBD, w & 0xFF, (w >> 8) & 0xFF, (w >> 16) & 0xFF, (w >> 24) & 0xFF)   ; mov ebp, w
    pixPos := B.Length()
    B.Push(0x41, 0x0F, 0xB6, 0x02)                      ; movzx eax, byte [r10]     b
    B.Push(0x41, 0x0F, 0xB6, 0x4A, 0x01)                ; movzx ecx, byte [r10+1]   g
    B.Push(0x41, 0x0F, 0xB6, 0x52, 0x02)                ; movzx edx, byte [r10+2]   r
    B.Push(0x8B, 0x04, 0x83)                            ; mov eax, [rbx+rax*4]
    B.Push(0x23, 0x04, 0x96)                            ; and eax, [rsi+rdx*4]
    B.Push(0x23, 0x04, 0x8F)                            ; and eax, [rdi+rcx*4]
    B.Push(0xF7, 0xD8, 0x19, 0xC0)                      ; neg eax / sbb eax, eax
    B.Push(0xF7, 0xD0)                                  ; not eax
    B.Push(0x0D, 0x00, 0x00, 0x00, 0xFF)                ; or eax, 0xFF000000
    B.Push(0x41, 0x89, 0x02)                            ; mov [r10], eax
    B.Push(0x49, 0x83, 0xC2, 0x04)                      ; add r10, 4
    B.Push(0x48, 0xFF, 0xCD)                            ; dec rbp
    jnzPos := B.Length()
    B.Push(0x75, 0)                                     ; jnz pixelLoop
    B.Push(0x4D, 0x01, 0xDA)                            ; add r10, r11
    dw := w * 4
    B.Push(0x49, 0x81, 0xEA, dw & 0xFF, (dw >> 8) & 0xFF, (dw >> 16) & 0xFF, (dw >> 24) & 0xFF)   ; sub r10, 4*w
    B.Push(0x41, 0xFF, 0xC9)                            ; dec r9d
    jnzRowPos := B.Length()
    B.Push(0x75, 0)                                     ; jnz rowLoop
    donePos := B.Length()
    B.Push(0x5D, 0x5F, 0x5E, 0x5B, 0xC3)                ; pop rbp, rdi, rsi, rbx / ret

    dataPos := B.Length()                               ; указатели на таблицы каналов
    BytesPutPtr(B, pR)
    BytesPutPtr(B, pG)
    BytesPutPtr(B, pB)

    BytesPut32(B, jlePos + 2, donePos - (jlePos + 6))
    BytesPut32(B, rifR + 3, dataPos - (rifR + 7))
    BytesPut32(B, rifG + 3, dataPos + 8 - (rifG + 7))
    BytesPut32(B, rifB + 3, dataPos + 16 - (rifB + 7))
    B[jnzPos + 2] := (pixPos - (jnzPos + 2)) & 0xFF
    B[jnzRowPos + 2] := (rowPos - (jnzRowPos + 2)) & 0xFF

    n := B.Length()
    VarSetCapacity(CodeBuf, n, 0)
    Loop, %n%
        NumPut(B[A_Index], CodeBuf, A_Index - 1, "UChar")
    DllCall("VirtualProtect", "Ptr", &CodeBuf, "Ptr", n, "UInt", 0x40, "UInt*", 0)
    return &CodeBuf
}

; Точный AHK-фолбэк (32-битный AHK или PrepUseNativeMask := false): исходная проверка 7 цветов.
MaskPixelsAHK(Scan0, Stride, w, h) {
    static Black := 0xFF000000, White := 0xFFFFFFFF

    Loop, %h% {
        row := Scan0 + (A_Index - 1) * Stride
        off := 0
        Loop, %w% {
            b := NumGet(row + off, "UChar")
            g := NumGet(row + off + 1, "UChar")
            r := NumGet(row + off + 2, "UChar")
            isText := 0
            if (r < 80 && g < 80 && b < 80)
                isText := 0
            else if (r >= 133 && r <= 253 && g >= 107 && g <= 227 && b >= 25 && b <= 145)
                isText := 1
            else if (r >= 127 && r <= 247 && g >= 12 && g <= 132 && b >= 21 && b <= 141)
                isText := 1
            else if (r >= 111 && r <= 231 && g >= 28 && g <= 148 && b >= 88 && b <= 208)
                isText := 1
            else if (r >= 48 && r <= 168 && g >= 44 && g <= 164 && b >= 115 && b <= 235)
                isText := 1
            else if (r >= 118 && r <= 238 && g >= 118 && g <= 238 && b >= 118 && b <= 238)
                isText := 1
            else if (r >= 26 && r <= 146 && g >= 105 && g <= 225 && b >= 26 && b <= 146)
                isText := 1
            else if (r >= 88 && r <= 208 && g >= 88 && g <= 208 && b >= 88 && b <= 208)
                isText := 1
            NumPut(isText ? Black : White, row + off, "UInt")
            off += 4
        }
    }
}

MaskPixelsToBinary(pBitmap, w, h) {
    global PrepUseNativeMask
    static Ready := false, T1 := 0, T2 := 0, T3 := 0, p1 := 0, p2 := 0, p3 := 0
    static Code := 0, CodeW := -1

    if (w <= 0 || h <= 0)
        return false

    if (Gdip_LockBits(pBitmap, 0, 0, w, h, Stride, Scan0, BitmapData))
        return false

    if (A_PtrSize = 8 && PrepUseNativeMask) {
        if (!Ready)
            Ready := MaskBuildTables(T1, T2, T3, p1, p2, p3)
        if (CodeW != w) {
            Code := MaskBuildCode(w, p1, p2, p3)
            CodeW := Code ? w : -1
        }
        if (Code)
            DllCall(Code, "Ptr", Scan0, "Int", Stride, "Int", w, "Int", h)
        else
            MaskPixelsAHK(Scan0, Stride, w, h)
    } else {
        MaskPixelsAHK(Scan0, Stride, w, h)
    }

    Gdip_UnlockBits(pBitmap, BitmapData)
    return true
}



; Порядок подготовки по умолчанию — как раньше (HighQualityBicubic-апскейл, затем маска):
; так пиксели совпадают с исходным кодом, меняется только скорость маски.
; PrepMaskNative := true — маска сначала в нативном разрешении (в 9 раз меньше пикселей),
; затем NearestNeighbor-апскейл: ещё быстрее, но пиксели бинарной маски чуть другие.
PrepareImageForOCR(pBitmap, Scale := 3) {
    global PrepMaskNative

    Gdip_GetImageDimensions(pBitmap, w, h)
    if (w <= 0 || h <= 0)
        return 0

    NewWidth := Round(w * Scale)
    NewHeight := Round(h * Scale)

    if (PrepMaskNative) {
        pMask := Gdip_CloneBitmapArea(pBitmap, 0, 0, w, h)
        if (pMask < 1)
            return 0
        MaskPixelsToBinary(pMask, w, h)

        pScaled := Gdip_CreateBitmap(NewWidth, NewHeight)
        if (pScaled < 1) {
            Gdip_DisposeImage(pMask)
            return 0
        }
        G := Gdip_GraphicsFromImage(pScaled)
        Gdip_SetInterpolationMode(G, 5) ; NearestNeighbor — бинарную маску не размывает
        Gdip_DrawImage(G, pMask, 0, 0, NewWidth, NewHeight, 0, 0, w, h)
        Gdip_DeleteGraphics(G)
        Gdip_DisposeImage(pMask)
        return pScaled
    }

    pScaled := Gdip_CreateBitmap(NewWidth, NewHeight)
    if (pScaled < 1)
        return 0
    G := Gdip_GraphicsFromImage(pScaled)
    Gdip_SetInterpolationMode(G, 7) ; HighQualityBicubic
    Gdip_DrawImage(G, pBitmap, 0, 0, NewWidth, NewHeight, 0, 0, w, h)
    Gdip_DeleteGraphics(G)

    MaskPixelsToBinary(pScaled, NewWidth, NewHeight)
    return pScaled
}



BinarizeBitmap(pBitmap, Threshold := 0.5, Invert := false) {
    Width := Gdip_GetImageWidth(pBitmap)
    Height := Gdip_GetImageHeight(pBitmap)
    
    pNewBitmap := Gdip_CreateBitmap(Width, Height)
    G := Gdip_GraphicsFromImage(pNewBitmap)
    
    Contrast := 50.0 
    

    R_w := 0.299 * Contrast
    G_w := 0.587 * Contrast
    B_w := 0.114 * Contrast
    
    if (Invert) {

        R_w := -R_w
        G_w := -G_w
        B_w := -B_w
        Offset := Threshold * Contrast + 0.5
    } else {
        Offset := -Threshold * Contrast + 0.5
    }
        VarSetCapacity(ColorMatrix, 100, 0)
    NumPut(R_w, ColorMatrix, 0, "Float"),  NumPut(R_w, ColorMatrix, 4, "Float"),  NumPut(R_w, ColorMatrix, 8, "Float")
    NumPut(G_w, ColorMatrix, 20, "Float"), NumPut(G_w, ColorMatrix, 24, "Float"), NumPut(G_w, ColorMatrix, 28, "Float")
    NumPut(B_w, ColorMatrix, 40, "Float"), NumPut(B_w, ColorMatrix, 44, "Float"), NumPut(B_w, ColorMatrix, 48, "Float")
    NumPut(1.0, ColorMatrix, 60, "Float") 
    NumPut(Offset, ColorMatrix, 80, "Float"), NumPut(Offset, ColorMatrix, 84, "Float"), NumPut(Offset, ColorMatrix, 88, "Float")
    NumPut(1.0, ColorMatrix, 96, "Float")
    
    DllCall("gdiplus\GdipCreateImageAttributes", "UPtr*", ImageAttr)
    DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "UPtr", ImageAttr, "Int", 1, "Int", 1, "UPtr", &ColorMatrix, "UPtr", 0, "Int", 0)
    DllCall("gdiplus\GdipDrawImageRectRect", "UPtr", G, "UPtr", pBitmap, "Float", 0, "Float", 0, "Float", Width, "Float", Height, "Float", 0, "Float", 0, "Float", Width, "Float", Height, "Int", 2, "UPtr", ImageAttr, "UPtr", 0, "UPtr", 0)
    
    DllCall("gdiplus\GdipDisposeImageAttributes", "UPtr", ImageAttr)
    Gdip_DeleteGraphics(G)
    
    return pNewBitmap
}

CleanOCRText(Text) {

    Text := RegExReplace(Text, "[\x{FEFF}\r]", "")
    Text := StrReplace(Text, "`t", "")
    Text := StrReplace(Text, ")", "")
    Text := StrReplace(Text, "-", "")
    Text := StrReplace(Text, "x", "х")
    Text := StrReplace(Text, "(", "")
   

    Text := RegExReplace(Text, "i)((?:^|\s)[xх]\s*\d*)[зЗ]", "${1}3")
    Text := RegExReplace(Text, "i)((?:^|\s)[xх]\s*\d*)[бБ]", "${1}6")
    Text := RegExReplace(Text, "i)((?:^|\s)[xх]\s*\d*)[оОoO]", "${1}0")
    Text := RegExReplace(Text, "i)((?:^|\s)[xх]\s*\d*)[чЧ]", "${1}4")
    Text := RegExReplace(Text, "i)((?:^|\s)[xх]\s*\d*)[вВ]", "${1}8")

    Text := RegExReplace(Text, "i)([xх\d]\s*)[аА]", "${1}2")
    Text := RegExReplace(Text, "[аА](\s*[\d\]])", "2$1")

    return Text
}

HBitmapFromScreen(X, Y, W, H) {
    hDC := DllCall("GetDC", "Ptr", 0, "Ptr")
    mDC := DllCall("CreateCompatibleDC", "Ptr", hDC, "Ptr")
    hBM := DllCall("CreateCompatibleBitmap", "Ptr", hDC, "Int", W, "Int", H, "Ptr")
    oBM := DllCall("SelectObject", "Ptr", mDC, "Ptr", hBM, "Ptr")
    
    DllCall("BitBlt", "Ptr", mDC, "Int", 0, "Int", 0, "Int", W, "Int", H, "Ptr", hDC, "Int", X, "Int", Y, "UInt", 0x00CC0020)
    
    DllCall("SelectObject", "Ptr", mDC, "Ptr", oBM)
    DllCall("DeleteDC", "Ptr", mDC)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hDC)
    return hBM
}


ExitFullScreen() {
    global isRunning
    if (!isRunning) {
        MsgBox, Ошибка: переменная isRunning равна false или не объявлена как global!
        return
    }

    target := GameWinTitle()

    if (target = "") {
        MsgBox, Ошибка: окно stalzone.exe или stalzonew.exe не найдено!
        return
    }

    WinActivate, %target%
    WinWaitActive, %target%, , 2 

    WinGet, Style, Style, %target%
    if !(Style & 0xC00000) {
        SendInput, {F11 down}
        Sleep, 50
        SendInput, {F11 up}
        Sleep, 200
    }
    WinRestore, %target%
}

NotificationCheck(X1, Y1, X2, Y2, Lang := "ru") {
    global isRunning
    if (!isRunning)
        return 2

    Width := X2 - X1
    Height := Y2 - Y1
    if (Width <= 0 || Height <= 0)
        return 2

    TempFile := A_ScriptDir . "\lib\OCR\NotificationLastScreen.png"
    pBitmap := Gdip_BitmapFromScreen(X1 . "|" . Y1 . "|" . Width . "|" . Height)
    if (pBitmap < 1)
        return 2
    Gdip_SaveBitmapToFile(pBitmap, TempFile)
    Gdip_DisposeImage(pBitmap)

    RecognizedText := ocr(TempFile, Lang)
    TrimRecognizedText := Trim(RecognizedText, " `t`r`n")
    FileDelete, %TempFile%

    if (InStr(TrimRecognizedText, "ПРИГЛАШЕНИЕ В МЕЖФРАКЦИОННЫЙ ОТРЯД") || InStr(TrimRecognizedText, "Отряд")) {
        LogMessage("Найдено предложение в отряд")
        ClickInGame(850, 565)
        Sleep, 200
        return 1
    } 
    else if (InStr(TrimRecognizedText, "Торговля")) {
        LogMessage("Найдено предложение обмена")
        ClickInGame(850, 565)
        return 0
    } 
    else if (InStr(TrimRecognizedText, "Приглашение в Убежище")) {
        LogMessage("Отклонено приглашение в убежище")
        ClickInGame(1065, 565)
        Sleep, 200
        return 1
    } 
    else if (InStr(TrimRecognizedText, "Поединок")) {
        LogMessage("Отклонено приглашение в поединок")
        ClickInGame(1065, 565)
        Sleep, 200
        return 1
    } 
    else if (InStr(TrimRecognizedText, "Друзья")) {
        LogMessage("Отклонено приглашение в друзья")
        ClickInGame(1065, 565)
        Sleep, 200
        return 1
    }

    return 2
}

; Один опрос окна со статусом сделки, без ожидания.
; Возвращает: 1 — «Успешно», 0 — «Отмена», 2 — сообщения нет, -1 — опрос невозможен.
TradeStatusPoll(Lang := "ru", Force := false) {
    global isRunning, isTradeRunning, DryRun
    global TradeStatusX1, TradeStatusY1, TradeStatusX2, TradeStatusY2
    global TradeStatusLast, TradeStatusCacheTick, TradeStatusCacheResult

    if (DryRun)
        return 2
    if (!isRunning || !isTradeRunning)
        return -1

    Width := TradeStatusX2 - TradeStatusX1
    Height := TradeStatusY2 - TradeStatusY1
    if (Width <= 0 || Height <= 0)
        return -1

    ; OCR стоит 150-400 мс, поэтому один и тот же кадр не читаем чаще 250 мс
    if (!Force && A_TickCount - TradeStatusCacheTick < 250)
        return TradeStatusCacheResult

    TempFile := A_ScriptDir . "\lib\OCR\TradeStatusLastScreen.png"
    pBitmap := Gdip_BitmapFromScreen(TradeStatusX1 . "|" . TradeStatusY1 . "|" . Width . "|" . Height)
    if (pBitmap < 1)
        return -1
    Gdip_SaveBitmapToFile(pBitmap, TempFile)
    Gdip_DisposeImage(pBitmap)

    RecognizedText := Trim(ocr(TempFile, Lang), " `t`r`n")
    ; FileDelete, %TempFile%

    TradeStatusCacheTick := A_TickCount
    if RegExMatch(RecognizedText, "i)успешн") {
        TradeStatusCacheResult := 1
        TradeStatusLast := 1
        LogMessage("Статус сделки: Успешно")
    } else if RegExMatch(RecognizedText, "i)отмен") {
        TradeStatusCacheResult := 0
        TradeStatusLast := 0
        LogMessage("Статус сделки: Отмена")
    } else {
        TradeStatusCacheResult := 2
    }
    return TradeStatusCacheResult
}

; Сброс состояния статуса перед новым трейдом.
TradeStatusReset() {
    global TradeStatusLast, TradeStatusCacheTick, TradeStatusCacheResult
    TradeStatusLast := -2
    TradeStatusCacheTick := 0
    TradeStatusCacheResult := 2
}

; Пойман ли уже финальный статус сделки.
TradeIsFinalStatus() {
    global TradeStatusLast
    return (TradeStatusLast = 1 || TradeStatusLast = 0) ? true : false
}

; Пауза, разбитая на куски: прерывается, как только появился статус сделки.
; 1/0 — статус найден, 2 — время истекло, -1 — трейд остановлен.
WaitWithStatus(Ms) {
    global isRunning, isTradeRunning

    StartTime := A_TickCount
    while (A_TickCount - StartTime < Ms) {
        if (!isRunning || !isTradeRunning)
            return -1
        st := TradeStatusPoll()
        if (st = 1 || st = 0)
            return st
        Sleep, 100
    }
    return 2
}

; Единственная точка обработки финала сделки: лог, вебхук, клик по OK, остановка трейда.
TradeStatusAccept(st, Sig := "", Price := 0) {
    global DryRun

    if (st = 1) {
        if (Sig != "") {
            LogMessage("Трейд завершён: " . Sig . " за " . Price)
            NotifyDiscord("Трейд прошёл: " . Sig . " = " . Price, true)
        } else {
            LogMessage("Трейд завершён")
            NotifyDiscord("Трейд прошёл", true)
        }
    } else {
        LogMessage("Отменяю трейд")
        NotifyDiscord("Отменяю трейд")
    }

    if (!DryRun) {
        ClickInGame(850, 565)
        Sleep, 200
    }

    TradeStatusReset()
    stopTrade()
}

TradeStatus(Lang := "ru", TimeoutMs := 30000) {
    global isRunning, isTradeRunning, DryRun

    if (!isRunning || !isTradeRunning)
        return -1
    if (DryRun) {
        Sleep, 300
        return 1
    }

    StartTime := A_TickCount
    while (A_TickCount - StartTime < TimeoutMs) {
        if (!isRunning || !isTradeRunning)
            return -1

        st := TradeStatusPoll(Lang)
        if (st = 1 || st = 0) {
            TradeStatusAccept(st)
            return st
        }

        Sleep, 250
    }

    return -1
}

TestTradeStatus(TimeoutMs := 15000, Quiet := false) {
    global pToken, TradeStatusX1, TradeStatusY1, TradeStatusX2, TradeStatusY2

    ReportFile := A_ScriptDir . "\lib\OCR\TradeStatus_report.txt"
    Text := ""

    if (!InStr(ocr("ShowAvailableLanguages"), "ru")) {
        Text := "Не установлен OCR-пакет для русского языка (Параметры -> Время и язык -> Язык)."
        FileDelete, %ReportFile%
        FileAppend, %Text%, %ReportFile%
        if (!Quiet)
            MsgBox, 16, TestTradeStatus, %Text%
        return false
    }

    Width := TradeStatusX2 - TradeStatusX1
    Height := TradeStatusY2 - TradeStatusY1
    if (Width <= 0 || Height <= 0) {
        Text := "Некорректная зона статуса: " . TradeStatusX1 . "|" . TradeStatusY1 . "|" . Width . "|" . Height
        FileDelete, %ReportFile%
        FileAppend, %Text%, %ReportFile%
        if (!Quiet)
            MsgBox, 16, TestTradeStatus, %Text%
        return false
    }

    if (TimeoutMs <= 0)
        TimeoutMs := 15000

    pToken := Gdip_Startup()
    if (!pToken)
        return false

    Text := "Зона: " . TradeStatusX1 . "|" . TradeStatusY1 . "|" . Width . "|" . Height
    Text .= "   длительность: " . TimeoutMs . " мс`n"

    StartTime := A_TickCount
    Frame := 0
    while (A_TickCount - StartTime < TimeoutMs) {
        Frame++
        pBitmap := Gdip_BitmapFromScreen(TradeStatusX1 . "|" . TradeStatusY1 . "|" . Width . "|" . Height)
        if (pBitmap < 1)
            break
        FrameFile := A_ScriptDir . "\lib\OCR\TradeStatus_diag" . Frame . ".png"
        Gdip_SaveBitmapToFile(pBitmap, FrameFile)
        Gdip_DisposeImage(pBitmap)

        Recognized := Trim(ocr(FrameFile, "ru"), " `t`r`n")
        Verdict := "нет сообщения (2)"
        if RegExMatch(Recognized, "i)успешн")
            Verdict := "УСПЕХ (1)"
        else if RegExMatch(Recognized, "i)отмен")
            Verdict := "ОТМЕНА (0)"

        Text .= "[" . Frame . "] " . Verdict . "   кадр: " . FrameFile . "`n"
        Text .= "---------- OCR ----------`n" . Recognized . "`n-------------------------`n"
        Sleep, 300
    }
    Gdip_Shutdown(pToken)

    FileDelete, %ReportFile%
    FileEncoding, UTF-8
    FileAppend, %Text%, %ReportFile%

    if (!Quiet)
        MsgBox, 64, TestTradeStatus, %Text%
    return true
}


SearchNotification() {
    global isRunning, isChecking, isPaused
    if (!isRunning || !isChecking || isPaused)
        return false

    ImagePath := A_ScriptDir . "\SearchImg\Trade.png"
    X1 := 745, Y1 := 420, X2 := 1165, Y2 := 470
    if !FileExist(ImagePath)
        return false

    ImageSearch, FoundX, FoundY, 0, 0, A_ScreenWidth, A_ScreenHeight, *30 %ImagePath%
    if (ErrorLevel = 0) {
        Sleep, 200
        LogMessage("Найдено уведомление")
        Sleep, 200
        resultCheck := NotificationCheck(X1, Y1, X2, Y2)

        if (resultCheck == 0) {
            startTrade()
            return true 
        } 
        else if (resultCheck == 1) {
            return true 
        } 
        else if (resultCheck == 2) {
            LogMessage("Неизвестное уведомление, продолжаем поиск...")
            return false
        }
    }
    return false
}

EnterInChat(TextToSend) {
    global isChecking, isRunning, isTradeRunning, isPaused, DryRun
    
    if (!isChecking || !isRunning || isPaused)
        return
    if (isTradeRunning)
        return
    if (!DryRun && !IsGameActive())
        return
    Sleep, 200
    SendEvent, {Enter Down}
    Sleep, 60
    SendEvent, {Enter Up}
    Sleep, 200
    SendEvent, {Text}%TextToSend%
    Sleep, 150
    SendEvent, {Enter Down}
    Sleep, 60
    SendEvent, {Enter Up}
    Sleep, 200

    if (IsFunc("LogMessage")) {
        LogMessage("Отправил сообщение в чат")
    }
}

SearchingTrade() {
    global isRunning, isChecking, isPaused, DryRun, SetingsMsg

    ChatTimerFunc := Func("EnterInChat").Bind(SetingsMsg)
    
    SetTimer, % ChatTimerFunc, 32000
    
    EnterInChat(SetingsMsg)

    while (isRunning) {
        if (!isChecking || isPaused) {
            Sleep, 200
            continue
        }
        Sleep, 1000
        if (!isRunning)
            break
        if (!DryRun && !IsGameActive()) {
            Sleep, 1000
            continue
        }
        LogMessage("Поиск трейда...", false)
        if (!DryRun)
            Send, {Y}
        SearchNotification()
    }
    SetTimer, % ChatTimerFunc, Delete
    return true
}


startSearching() {
    global isChecking, isPaused
    isChecking := !isPaused
    SearchingTrade()
}

stopSearching() {
    global isChecking
    isChecking := false
    LogMessage("Поиск на паузе")
}

leaveSquad() {
    global DryRun
    Sleep, 200
    if (DryRun || !ActivateGame())
        return
    SendInput, {Esc}
    Sleep, 200
    Click, 605, 245
    Sleep, 200
    Click, 850, 595
    Sleep, 200
    SendInput, {Esc}
    Sleep, 200
}

TestLotFromFile(Path, Region := "", Prepare := 1, Scale := 3, Quiet := false) {
    global pToken
    ReportFile := A_ScriptDir . "\lib\OCR\TestLot_report.txt"
    Text := ""

    if (Path = "" || !FileExist(Path)) {
        Text := "Файл не найден: " . Path
        FileDelete, %ReportFile%
        FileAppend, %Text%, %ReportFile%
        if (!Quiet)
            MsgBox, 16, TestLot, %Text%
        return false
    }

    if (!InStr(ocr("ShowAvailableLanguages"), "ru")) {
        Text := "Не установлен OCR-пакет для русского языка (Параметры -> Время и язык -> Язык)."
        FileDelete, %ReportFile%
        FileAppend, %Text%, %ReportFile%
        if (!Quiet)
            MsgBox, 16, TestLot, %Text%
        return false
    }

    pToken := Gdip_Startup()
    if (!pToken) {
        MsgBox, 16, TestLot, Не удалось запустить GDI+.
        return false
    }

    pFull := Gdip_CreateBitmapFromFile(Path)
    if (pFull < 1) {
        Text := "Не удалось открыть изображение: " . Path
        Gdip_Shutdown(pToken)
        FileDelete, %ReportFile%
        FileAppend, %Text%, %ReportFile%
        if (!Quiet)
            MsgBox, 16, TestLot, %Text%
        return false
    }

    FullW := Gdip_GetImageWidth(pFull)
    FullH := Gdip_GetImageHeight(pFull)
    if (Region = "")
        Region := "0|605|273|265"
    StringSplit, R, Region, |
    X := R1 + 0, Y := R2 + 0, W := R3 + 0, H := R4 + 0
    if (W <= 0 || H <= 0 || X + W > FullW || Y + H > FullH) {
        Text := "Зона " . Region . " выходит за границы картинки " . FullW . "x" . FullH
        Gdip_DisposeImage(pFull)
        Gdip_Shutdown(pToken)
        FileDelete, %ReportFile%
        FileAppend, %Text%, %ReportFile%
        if (!Quiet)
            MsgBox, 16, TestLot, %Text%
        return false
    }

    pZone := Gdip_CloneBitmapArea(pFull, X, Y, W, H)
    Gdip_DisposeImage(pFull)
    if (pZone < 1) {
        Gdip_Shutdown(pToken)
        return false
    }

    if (Prepare) {
        pOut := PrepareImageForOCR(pZone, Scale)
        Gdip_DisposeImage(pZone)
        if (pOut < 1) {
            Gdip_Shutdown(pToken)
            return false
        }
    } else {
        pOut := pZone
    }

    OutPng := A_ScriptDir . "\lib\OCR\TestLot_debug.png"
    Gdip_SaveBitmapToFile(pOut, OutPng)
    Gdip_DisposeImage(pOut)

    Raw := ocr(OutPng, "ru")
    Gdip_Shutdown(pToken)

    Text := "Файл: " . Path . "`nЗона: " . Region . "  (prepare=" . Prepare . ", scale=" . Scale . ")`n"
    Text .= "---------- OCR ----------`n" . Raw . "`n---------- Разбор ----------`n"

    Sum := 0
    OkCount := 0
    BadCount := 0
    Sig := ""
    TrimmedRaw := Trim(Raw, " `t`r`n")
    Loop, Parse, TrimmedRaw, `n, `r
    {
        Line := CleanOCRText(A_LoopField)
        if (Line = "")
            continue
        ItemSum := CalculatingSumItem(Line, ItemName, ItemQty, QtyGuessed)
        if (ItemSum = "") {
            BadCount++
            Text .= "ОШИБКА  [" . Line . "]  (имя не в справочнике / количество не разобрано)`n"
        } else {
            OkCount++
            Sig .= ItemName . " x " . ItemQty . ";"
            Sum += ItemSum
            Text .= "OK      [" . ItemName . " x " . ItemQty . "] = " . ItemSum . (QtyGuessed ? "   (кол-во не распознано -> x1)" : "") . "`n"
        }
    }

    Text .= "---------- Итог ----------`n"
    Text .= "Подпись лота: " . (Sig = "" ? "(пусто)" : Sig) . "`n"
    Text .= "Сумма: " . Round(Sum, 2) . "   строк OK: " . OkCount . ", ошибок: " . BadCount . "`n"
    if (Sig = "" || BadCount > 0)
        Text .= "ВЫВОД: в бою такой лот был бы ОТКЛОНЁН (защита от занижения/подмены).`n"
    else
        Text .= "ВЫВОД: в бою такой лот был бы принят по этой сумме.`n"
    Text .= "Отладочная картинка: " . OutPng

    FileDelete, %ReportFile%
    FileEncoding, UTF-8
    FileAppend, %Text%, %ReportFile%

    if (!Quiet)
        MsgBox, 64, TestLot, %Text%
    return (Sig != "" && BadCount = 0)
}

TestParseFromFile(Path, Quiet := false) {
    ReportFile := A_ScriptDir . "\lib\OCR\TestParse_report.txt"
    Text := ""

    if (Path = "" || !FileExist(Path)) {
        Text := "Файл не найден: " . Path
        FileDelete, %ReportFile%
        FileAppend, %Text%, %ReportFile%
        if (!Quiet)
            MsgBox, 16, TestParse, %Text%
        return false
    }

    FileEncoding, UTF-8
    FileRead, Raw, %Path%
    TrimmedRaw := Trim(Raw, " `t`r`n")
    if (TrimmedRaw = "") {
        Text := "Файл пуст: " . Path
        FileDelete, %ReportFile%
        FileAppend, %Text%, %ReportFile%
        if (!Quiet)
            MsgBox, 16, TestParse, %Text%
        return false
    }

    Text := "Файл: " . Path . "`n---------- Разбор ----------`n"
    Sum := 0
    OkCount := 0
    BadCount := 0
    Sig := ""
    Loop, Parse, TrimmedRaw, `n, `r
    {
        Orig := Trim(A_LoopField, " `t`r`n")
        if (Orig = "")
            continue
        Line := CleanOCRText(Orig)
        ItemSum := CalculatingSumItem(Line, ItemName, ItemQty, QtyGuessed)
        if (ItemSum = "") {
            BadCount++
            Text .= "ОШИБКА  [" . Orig . "]`n"
        } else {
            OkCount++
            Sig .= ItemName . " x " . ItemQty . ";"
            Sum += ItemSum
            Text .= "OK      [" . ItemName . " x " . ItemQty . "] = " . ItemSum . (QtyGuessed ? "   (кол-во не распознано -> x1)" : "") . "    <= " . Orig . "`n"
        }
    }

    Text .= "---------- Итог ----------`n"
    Text .= "Подпись лота: " . (Sig = "" ? "(пусто)" : Sig) . "`n"
    Text .= "Сумма: " . Round(Sum, 2) . "   строк OK: " . OkCount . ", ошибок: " . BadCount . "`n"
    if (Sig = "" || BadCount > 0)
        Text .= "ВЫВОД: в бою такой лот был бы ОТКЛОНЁН.`n"
    else
        Text .= "ВЫВОД: в бою такой лот был бы принят по этой сумме.`n"

    FileDelete, %ReportFile%
    FileEncoding, UTF-8
    FileAppend, %Text%, %ReportFile%

    if (!Quiet)
        MsgBox, 64, TestParse, %Text%
    return (Sig != "" && BadCount = 0)
}

TestPriceFromFile(Region := "", Quiet := false) {
    global pToken, PriceFieldX1, PriceFieldY1, PriceFieldX2, PriceFieldY2
    Out := A_ScriptDir . "\lib\OCR\TestPrice_report.txt"
    Text := ""

    if (Region = "")
        Region := PriceFieldX1 . "|" . PriceFieldY1 . "|" . (PriceFieldX2 - PriceFieldX1) . "|" . (PriceFieldY2 - PriceFieldY1)

    if (!InStr(ocr("ShowAvailableLanguages"), "ru")) {
        Text := "Не установлен OCR-пакет для русского языка."
        FileDelete, %Out%
        FileAppend, %Text%, %Out%
        if (!Quiet)
            MsgBox, 16, TestPrice, %Text%
        return false
    }

    pToken := Gdip_Startup()
    if (!pToken)
        return false

    pZone := Gdip_BitmapFromScreen(Region)
    if (pZone < 1) {
        Gdip_Shutdown(pToken)
        Text := "Не удалось снять зону экрана: " . Region
        FileDelete, %Out%
        FileAppend, %Text%, %Out%
        if (!Quiet)
            MsgBox, 16, TestPrice, %Text%
        return false
    }

    CropFile := A_ScriptDir . "\lib\OCR\TestPrice_crop.png"
    Gdip_SaveBitmapToFile(pZone, CropFile)
    Val := ReadPriceFromBitmap(pZone)
    Gdip_DisposeImage(pZone)
    Gdip_Shutdown(pToken)

    Text := "Зона экрана: " . Region . "`n"
    if (Val >= 0)
        Text .= "Распознано: " . Val . "`n"
    else
        Text .= "НЕ РАСПОЗНАНО (читаемых цифр в зоне нет)`n"
    Text .= "Кроп зоны: lib\OCR\TestPrice_crop.png`nВарианты OCR: lib\OCR\PriceField_read1..3.png"

    FileDelete, %Out%
    FileEncoding, UTF-8
    FileAppend, %Text%, %Out%

    if (!Quiet)
        MsgBox, 64, TestPrice, %Text%
    return (Val >= 0)
}

GrabScreen(Out := "", Quiet := false) {
    global pToken
    if (Out = "")
        Out := A_ScriptDir . "\lib\OCR\grab.png"
    pToken := Gdip_Startup()
    if (!pToken)
        return false
    pBitmap := Gdip_BitmapFromScreen(0)
    if (pBitmap < 1) {
        Gdip_Shutdown(pToken)
        return false
    }
    W := Gdip_GetImageWidth(pBitmap)
    H := Gdip_GetImageHeight(pBitmap)
    Gdip_SaveBitmapToFile(pBitmap, Out)
    Gdip_DisposeImage(pBitmap)
    Gdip_Shutdown(pToken)
    if (!Quiet)
        MsgBox, 64, Grab, Снимок сохранён:`n%Out%`n%W%x%H%
    return true
}

; Разбор текста OCR в сумму лота (для бенчмарка).
BenchParseSum(Text, ByRef Sig) {
    Sig := ""
    Total := 0
    Loop, Parse, Text, `n, `r
    {
        Line := CleanOCRText(A_LoopField)
        if (Line = "")
            continue
        ItemSum := CalculatingSumItem(Line, ItemName, ItemQty, QtyGuessed)
        if (ItemSum = "") {
            Sig .= "ERR(" . Line . ");"
            continue
        }
        Sig .= ItemName . " x " . ItemQty . ";"
        Total += ItemSum
    }
    return Round(Total, 2)
}

; Сверка двух масок: число черных пикселей и координата первого расхождения.
MaskCompare(pRef, pTest, w, h) {
    static Black := 0xFF000000

    E := Gdip_LockBits(pRef, 0, 0, w, h, SR, PR, DR)
    if (E)
        return "lock ref E=" . E
    E := Gdip_LockBits(pTest, 0, 0, w, h, ST, PT, DT)
    if (E) {
        Gdip_UnlockBits(pRef, DR)
        return "lock test E=" . E
    }

    cRef := 0, cTest := 0, Res := ""
    Loop, %h% {
        y := A_Index - 1
        off := 0
        Loop, %w% {
            a := NumGet(PR + y * SR + off, "UInt")
            b := NumGet(PT + y * ST + off, "UInt")
            if (a = Black)
                cRef++
            if (b = Black)
                cTest++
            if (a != b && Res = "")
                Res := "первое расхождение x=" . (off // 4) . " y=" . y . " ref=" . Format("{:08X}", a) . " test=" . Format("{:08X}", b)
            off += 4
        }
    }

    Gdip_UnlockBits(pRef, DR)
    Gdip_UnlockBits(pTest, DT)
    return (Res = "" ? "совпадает, черных " . cRef : Res . ", черных ref=" . cRef . " test=" . cTest)
}

; Сверка нативной маски с AHK-фолбэком: число черных пикселей и первое расхождение.
BenchMaskCheck(pSrc, w, h) {
    global PrepUseNativeMask

    pAHK := Gdip_CloneBitmapArea(pSrc, 0, 0, w, h)
    pNat := Gdip_CloneBitmapArea(pSrc, 0, 0, w, h)
    if (pAHK < 1 || pNat < 1)
        return "нет клона"

    PrepUseNativeMask := false
    MaskPixelsToBinary(pAHK, w, h)
    PrepUseNativeMask := true
    MaskPixelsToBinary(pNat, w, h)

    Res := MaskCompare(pAHK, pNat, w, h)
    Gdip_DisposeImage(pAHK)
    Gdip_DisposeImage(pNat)
    return Res
}

; Случайный шум для проверки нативной маски на широком диапазоне значений каналов.
BenchNoiseBitmap(w, h) {
    pBmp := Gdip_CreateBitmap(w, h)
    if (pBmp < 1)
        return 0
    if (Gdip_LockBits(pBmp, 0, 0, w, h, Stride, Scan0, BD)) {
        Gdip_DisposeImage(pBmp)
        return 0
    }
    s := 12345
    Loop, %h% {
        row := Scan0 + (A_Index - 1) * Stride
        off := 0
        Loop, %w% {
            s := Mod(s * 1103515245 + 12345, 2147483648)
            NumPut(0xFF000000 | (((s >> 16) & 0xFF) << 16) | (((s >> 8) & 0xFF) << 8) | (s & 0xFF), row + off, "UInt")
            off += 4
        }
    }
    Gdip_UnlockBits(pBmp, BD)
    return pBmp
}

BenchLot(SrcPath := "", Iters := 5, Quiet := false) {
    global pToken, PrepMaskNative, PrepUseNativeMask

    ReportFile := A_ScriptDir . "\lib\OCR\Bench_report.txt"
    LogFile := A_ScriptDir . "\lib\OCR\Bench_progress.txt"
    W := 273, H := 265
    if (Iters < 1)
        Iters := 5
    PrepIters := (Iters < 5 ? 5 : Iters)   ; A_TickCount квантуется ~16 мс, для быстрых путей нужно несколько прогонов

    FileDelete, %LogFile%
    FileEncoding, UTF-8
    FileAppend, старт`n, %LogFile%

    pToken := Gdip_Startup()
    if (!pToken) {
        MsgBox, 16, BenchLot, Не удалось запустить GDI+.
        return false
    }

    pFull := 0
    if (SrcPath != "") {
        pFull := Gdip_CreateBitmapFromFile(SrcPath)
        if (pFull < 1) {
            Gdip_Shutdown(pToken)
            Text := "Не удалось открыть изображение: " . SrcPath
            FileDelete, %ReportFile%
            FileEncoding, UTF-8
            FileAppend, %Text%, %ReportFile%
            if (!Quiet)
                MsgBox, 16, BenchLot, %Text%
            return false
        }
        FW := Gdip_GetImageWidth(pFull)
        FH := Gdip_GetImageHeight(pFull)
        if (FW < W)
            W := FW
        if (FH < H)
            H := FH
        CY := (FH >= H + 605) ? 605 : 0
        pSrc := Gdip_CloneBitmapArea(pFull, 0, CY, W, H)
        Gdip_DisposeImage(pFull)
        SrcLabel := SrcPath . "  зона 0|" . CY . "|" . W . "|" . H
    } else {
        pSrc := Gdip_CreateBitmap(W, H)
        if (pSrc >= 1) {
            G := Gdip_GraphicsFromImage(pSrc)
            Gdip_GraphicsClear(G, 0xFF1E1E1E)
            Colors := [0xC1A755, 0xBB4851, 0xAB5894, 0x6C68AF, 0xB2B2B2, 0x56A556, 0x949494]
            y := 8, i := 0
            while (y < H - 14) {
                i++
                Brush := Gdip_BrushCreateSolid(0xFF000000 + Colors[Mod(i - 1, 7) + 1])
                Gdip_FillRectangle(G, Brush, 6, y, W - 40 - Mod(i * 37, 120), 9)
                Gdip_DeleteBrush(Brush)
                y += 26
            }
            Gdip_DeleteGraphics(G)
        }
        SrcLabel := "синтетика " . W . "x" . H
    }

    if (pSrc < 1) {
        Gdip_Shutdown(pToken)
        return false
    }
    FileAppend, источник ok`n, %LogFile%

    Mode := PrepMaskNative, ModeNat := PrepUseNativeMask

    ; baseline: старый порядок (апскейл -> маска) + AHK-цикл маски
    PrepMaskNative := false
    PrepUseNativeMask := false
    pWarm := PrepareImageForOCR(pSrc, 3)
    if (pWarm >= 1)
        Gdip_DisposeImage(pWarm)
    Start := A_TickCount
    Loop, %PrepIters% {
        pOut := PrepareImageForOCR(pSrc, 3)
        if (pOut >= 1)
            Gdip_DisposeImage(pOut)
    }
    MsOld := Round((A_TickCount - Start) / PrepIters, 1)
    FileAppend, старый путь ok (%MsOld% мс)`n, %LogFile%

    ; тот же порядок, но маска нативная: пиксели идентичны оригиналу
    PrepMaskNative := false
    PrepUseNativeMask := true
    Start := A_TickCount
    Loop, %PrepIters% {
        pOut := PrepareImageForOCR(pSrc, 3)
        if (pOut >= 1)
            Gdip_DisposeImage(pOut)
    }
    MsExact := Round((A_TickCount - Start) / PrepIters, 1)
    FileAppend, точный путь ok (%MsExact% мс)`n, %LogFile%

    ; новый порядок: маска в нативном разрешении (нативный код) -> NearestNeighbor-апскейл
    PrepMaskNative := true
    PrepUseNativeMask := true
    Start := A_TickCount
    Loop, %PrepIters% {
        pOut := PrepareImageForOCR(pSrc, 3)
        if (pOut >= 1)
            Gdip_DisposeImage(pOut)
    }
    MsNew := Round((A_TickCount - Start) / PrepIters, 1)
    FileAppend, новый путь ok (%MsNew% мс)`n, %LogFile%

    ; маска отдельно: AHK-цикл против нативного
    pM := Gdip_CloneBitmapArea(pSrc, 0, 0, W, H)
    PrepUseNativeMask := false
    Start := A_TickCount
    MaskPixelsToBinary(pM, W, H)
    MsMaskAHK := A_TickCount - Start
    Gdip_DisposeImage(pM)

    Start := A_TickCount
    Loop, 10 {
        pM := Gdip_CloneBitmapArea(pSrc, 0, 0, W, H)
        PrepUseNativeMask := true
        MaskPixelsToBinary(pM, W, H)
        Gdip_DisposeImage(pM)
    }
    MsMaskNative := Round((A_TickCount - Start) / 10, 2)
    FileAppend, маска ok (AHK %MsMaskAHK% мс / нативная %MsMaskNative% мс)`n, %LogFile%

    CanOcr := InStr(ocr("ShowAvailableLanguages"), "ru")
    OldText := "", NewText := "", ExactText := ""
    OldSig := "", NewSig := "", ExactSig := ""
    OldSum := 0, NewSum := 0, ExactSum := 0
    OldPng := A_ScriptDir . "\lib\OCR\Bench_old.png"
    NewPng := A_ScriptDir . "\lib\OCR\Bench_new.png"
    ExactPng := A_ScriptDir . "\lib\OCR\Bench_exact.png"

    if (CanOcr) {
        PrepMaskNative := false
        PrepUseNativeMask := false
        pOut := PrepareImageForOCR(pSrc, 3)
        if (pOut >= 1) {
            Gdip_SaveBitmapToFile(pOut, OldPng)
            Gdip_DisposeImage(pOut)
            OldText := Trim(ocr(OldPng, "ru"), " `t`r`n")
            OldSum := BenchParseSum(OldText, OldSig)
        }

        PrepMaskNative := false
        PrepUseNativeMask := true
        pOut := PrepareImageForOCR(pSrc, 3)
        if (pOut >= 1) {
            Gdip_SaveBitmapToFile(pOut, ExactPng)
            Gdip_DisposeImage(pOut)
            ExactText := Trim(ocr(ExactPng, "ru"), " `t`r`n")
            ExactSum := BenchParseSum(ExactText, ExactSig)
        }

        PrepMaskNative := true
        PrepUseNativeMask := true
        pOut := PrepareImageForOCR(pSrc, 3)
        if (pOut >= 1) {
            Gdip_SaveBitmapToFile(pOut, NewPng)
            Gdip_DisposeImage(pOut)
            NewText := Trim(ocr(NewPng, "ru"), " `t`r`n")
            NewSum := BenchParseSum(NewText, NewSig)
        }
    }

    ; самопроверка нативной маски на кадре, на увеличенной копии (как в бою) и на шуме
    FileAppend, ocr ok`n, %LogFile%
    CheckText := "кадр: " . BenchMaskCheck(pSrc, W, H)
    FileAppend, проверка кадра ok`n, %LogFile%

    pBig := Gdip_CreateBitmap(W * 3, H * 3)
    if (pBig >= 1) {
        G := Gdip_GraphicsFromImage(pBig)
        Gdip_SetInterpolationMode(G, 7)
        Gdip_DrawImage(G, pSrc, 0, 0, W * 3, H * 3, 0, 0, W, H)
        Gdip_DeleteGraphics(G)
        CheckText .= "`nувеличено 3x: " . BenchMaskCheck(pBig, W * 3, H * 3)
        Gdip_DisposeImage(pBig)
    }
    FileAppend, проверка 3x ok`n, %LogFile%

    pNoise := BenchNoiseBitmap(W, H)
    if (pNoise >= 1) {
        CheckText .= "`nшум: " . BenchMaskCheck(pNoise, W, H)
        Gdip_DisposeImage(pNoise)
    }

    Gdip_DisposeImage(pSrc)
    PrepMaskNative := Mode
    PrepUseNativeMask := ModeNat
    Gdip_Shutdown(pToken)

    Text := "Зона: " . SrcLabel . "   итераций: " . PrepIters . "`n"
    Text .= "prepare оригинал (апскейл -> маска, AHK): " . MsOld . " мс`n"
    Text .= "prepare по умолчанию (апскейл -> нативная маска): " . MsExact . " мс`n"
    Text .= "prepare быстрый (нативная маска -> апскейл): " . MsNew . " мс`n"
    Text .= "ускорение: x" . Round(MsOld / (MsExact > 0 ? MsExact : 1), 2) . " (пиксели идентичны оригиналу)`n"
    Text .= "маска: AHK " . MsMaskAHK . " мс, нативная " . MsMaskNative . " мс`n"
    Text .= "проверка нативной маски: " . CheckText . "`n"
    if (CanOcr) {
        Text .= "`n---------- OCR оригинал ----------`n" . (OldText = "" ? "(пусто)" : OldText) . "`n"
        Text .= "---------- OCR по умолчанию ----------`n" . (ExactText = "" ? "(пусто)" : ExactText) . "`n"
        Text .= "---------- OCR быстрый ----------`n" . (NewText = "" ? "(пусто)" : NewText) . "`n"
        Text .= "Сумма оригинал: " . OldSum . "  [" . OldSig . "]`n"
        Text .= "Сумма по умолчанию: " . ExactSum . "  [" . ExactSig . "]`n"
        Text .= "Сумма быстрый: " . NewSum . "  [" . NewSig . "]`n"
        Text .= "Подписи оригинал/по умолчанию: " . (OldSig = ExactSig ? "да" : "НЕТ") . "`n"
        Text .= "Подписи оригинал/быстрый: " . (OldSig = NewSig ? "да" : "НЕТ") . "`n"
    } else {
        Text .= "`nOCR для ru недоступен — пропущен (Параметры -> Время и язык -> Язык).`n"
    }
    Text .= "Картинки: lib\OCR\Bench_old.png / Bench_exact.png / Bench_new.png"

    FileDelete, %ReportFile%
    FileEncoding, UTF-8
    FileAppend, %Text%, %ReportFile%
    FileDelete, %LogFile%

    if (!Quiet)
        MsgBox, 64, BenchLot, %Text%
    return true
}

; Игра может запускаться как stalzone.exe (Steam), так и stalzonew.exe (лаунчер).
; Все проверки окна игры идут через эти обёртки.
GameWinHwnd() {
    if (h := WinExist("ahk_exe stalzone.exe"))
        return h
    return WinExist("ahk_exe stalzonew.exe")
}

GameWinTitle() {
    h := GameWinHwnd()
    return h ? "ahk_id " . h : ""
}

IsGameActive() {
    return (WinActive("ahk_exe stalzone.exe") || WinActive("ahk_exe stalzonew.exe")) ? true : false
}

ActivateGame() {
    global DryRun
    if (DryRun)
        return true
    target := GameWinTitle()
    if (target = "")
        return false
    if !WinActive(target) {
        WinActivate, %target%
        WinWaitActive, %target%,, 1500
    }
    return WinActive(target) ? true : false
}

ClickInGame(X, Y) {
    global DryRun
    if (!ActivateGame())
        return false
    if (DryRun)
        return true
    Click, %X%, %Y%
    return true
}

ReadPriceField(Expected := 0) {
    global PriceFieldX1, PriceFieldY1, PriceFieldX2, PriceFieldY2
    W := PriceFieldX2 - PriceFieldX1
    H := PriceFieldY2 - PriceFieldY1
    if (W <= 0 || H <= 0)
        return -1

    pBitmap := Gdip_BitmapFromScreen(PriceFieldX1 . "|" . PriceFieldY1 . "|" . W . "|" . H)
    if (pBitmap < 1)
        return -1

    Gdip_SaveBitmapToFile(pBitmap, A_ScriptDir . "\lib\OCR\PriceField_raw.png")

    Val := ReadPriceFromBitmap(pBitmap, Expected)
    Gdip_DisposeImage(pBitmap)
    return Val
}

ReadPriceFromBitmap(pBitmap, Expected := 0) {
    Found := -1
    Loop, 3 {
        Mode := A_Index
        pOut := OcrPrepare(pBitmap, 3, Mode)
        if (pOut < 1)
            continue
        Val := OcrBitmapToNumber(pOut, Mode)
        Gdip_DisposeImage(pOut)
        if (Val < 0)
            continue
        if (Expected > 0 && Val = Expected)
            return Val
        if (Found < 0)
            Found := Val
    }
    return Found
}

OcrPrepare(pBitmap, Scale, Mode) {
    W := Gdip_GetImageWidth(pBitmap)
    H := Gdip_GetImageHeight(pBitmap)
    if (W <= 0 || H <= 0)
        return 0

    SW := W * Scale
    SH := H * Scale
    pOut := Gdip_CreateBitmap(SW, SH)
    if (pOut < 1)
        return 0
    G := Gdip_GraphicsFromImage(pOut)
    Gdip_SetInterpolationMode(G, 7)
    Gdip_DrawImage(G, pBitmap, 0, 0, SW, SH, 0, 0, W, H)
    Gdip_DeleteGraphics(G)

    Gdip_LockBits(pOut, 0, 0, SW, SH, Stride, Scan0, BitmapData)
    Loop, %SH% {
        y := A_Index - 1
        Loop, %SW% {
            x := A_Index - 1
            argb := Gdip_GetLockBitPixel(Scan0, x, y, Stride)
            L := 0.299 * ((argb >> 16) & 0xFF) + 0.587 * ((argb >> 8) & 0xFF) + 0.114 * (argb & 0xFF)
            if (Mode = 1) {
                Gdip_SetLockBitPixel(0xFF000000 | (argb & 0xFFFFFF), Scan0, x, y, Stride)
            } else {
                isDark := (L < 128)
                if (Mode = 2)
                    isDark := !isDark
                Gdip_SetLockBitPixel(isDark ? 0xFF000000 : 0xFFFFFFFF, Scan0, x, y, Stride)
            }
        }
    }
    Gdip_UnlockBits(pOut, BitmapData)
    return pOut
}

OcrBitmapToNumber(pBitmap, Variant) {
    File := A_ScriptDir . "\lib\OCR\PriceField_read" . Variant . ".png"
    Gdip_SaveBitmapToFile(pBitmap, File)
    return OcrTextToNumber(ocr(File, "ru"))
}

OcrTextToNumber(Str) {
    Str := RegExReplace(Str, "\s+", "")
    Str := RegExReplace(Str, "[oOоО]", "0")
    Str := RegExReplace(Str, "[lI|]", "1")
    Str := RegExReplace(Str, "[аА]", "2")
    Str := RegExReplace(Str, "[зЗ]", "3")
    Str := RegExReplace(Str, "[чЧ]", "4")
    Str := RegExReplace(Str, "[sS]", "5")
    Str := RegExReplace(Str, "[бБ]", "6")
    Str := RegExReplace(Str, "[вВB]", "8")
    Str := RegExReplace(Str, "[gqGQ]", "9")
    Str := RegExReplace(Str, "[^\d]", "")
    return (Str = "" ? -1 : Str + 0)
}

EnterPrice(Price) {
    global isRunning, isTradeRunning, SetingsCur, VerifyPriceField, DryRun, PriceFieldClickX, PriceFieldClickY
    if (!isRunning || !isTradeRunning)
        return false

    Price := Round(Price + 0)
    if (Price < 1 || Price > 1000000000)
        return false
    if (SetingsCur + 0 > 0 && Price > SetingsCur + 0)
        return false
    if (DryRun) {
        LogMessage("[DryRun] цена " . Price)
        return true
    }
    if (!ActivateGame())
        return false

    Loop, 2 {
        Click, %PriceFieldClickX%, %PriceFieldClickY%
        Sleep, 200
        SendInput, ^a
        Sleep, 200
        SendInput, %Price%
        Sleep, 200
        Click, %PriceFieldClickX%, %PriceFieldClickY%
        Sleep, 200

        if (VerifyPriceField = 0) {
            LogMessage("Цена введена: " . Price . " (без проверки поля)")
            return true
        }
        
    }
    return false
}

TradeVerification(TimeoutMs := 0, WatchStatus := true) {
    global isRunning, isTradeRunning, DryRun

    if (!isRunning || !isTradeRunning)
        return -1

    if (DryRun) {
        Sleep, 200
        return 1
    }

    if (WatchStatus) {
        st := TradeStatusPoll()
        if (st = 1)
            return 3
        if (st = 0)
            return 2
    }

    ImagePath := A_ScriptDir . "\SearchImg\gog.png"
    if !FileExist(ImagePath)
        return 0

    StartTime := A_TickCount
    Loop {
        if (!isRunning || !isTradeRunning)
            return -1

        if (WatchStatus) {
            st := TradeStatusPoll()
            if (st = 1)
                return 3
            if (st = 0)
                return 2
        }

        ImageSearch, FoundX, FoundY, 315, 535, 915, 850, *20 %ImagePath%
        if (ErrorLevel = 0) {
            Sleep, 150
            ImageSearch, FoundX, FoundY, 315, 535, 915, 850, *20 %ImagePath%
            if (ErrorLevel = 0) {
                LogMessage("Человек подтвердил")
                return 1
            }
        }

        if (TimeoutMs > 0 && A_TickCount - StartTime > TimeoutMs)
            return 0
        Sleep, 150
    }
}

GetItemPrice(itemName) {
    iniSelected := A_ScriptDir . "\config\SelectedItems.ini"
    iniPrices := A_ScriptDir . "\config\Prices.ini"
    val := ""
    if FileExist(iniSelected) {
        IniRead, val, %iniSelected%, Selected, %itemName%, ERROR
        if (val = "ERROR")
            val := ""
    }
    if (val = "") {
        if FileExist(iniPrices)
            IniRead, val, %iniPrices%, Prices, %itemName%, 0
    }
    if (val = "" || val = "ERROR")
        return 0
    StringReplace, val, val, `,, ., All
    if !RegExMatch(val, "^\d+(\.\d+)?$")
        return 0
    return val + 0
}

NormalizeQty(Str) {
    Str := RegExReplace(Str, "\s+", "")
    Str := RegExReplace(Str, "[oOоО]", "0")
    Str := RegExReplace(Str, "[lI|]", "1")
    Str := RegExReplace(Str, "[аА]", "2")
    Str := RegExReplace(Str, "[зЗ]", "3")
    Str := RegExReplace(Str, "[чЧ]", "4")
    Str := RegExReplace(Str, "[sS]", "5")
    Str := RegExReplace(Str, "[бБ]", "6")
    Str := RegExReplace(Str, "[вВB]", "8")
    Str := RegExReplace(Str, "[gqGQ]", "9")
    if !RegExMatch(Str, "^\d{1,4}$")
        return 0
    return Str + 0
}

CalculatingSumItem(itemStr, ByRef nameOut := "", ByRef qtyOut := 0, ByRef qtyGuessed := 0) {
    nameOut := ""
    qtyOut := 0
    qtyGuessed := 0
    itemStr := Trim(itemStr, " `t`r`n")
    if (itemStr = "")
        return ""

    itemName := ""
    qty := 0

    if RegExMatch(itemStr, "^(.*\S)\s+[xхX×*]\s*(.+)$", m) {
        itemName := Trim(m1)
        qty := NormalizeQty(m2)
    }
    if (qty = 0 && RegExMatch(itemStr, "^(.+?\S)\s+(\d[\d\s]{0,10})$", mm)) {
        itemName := Trim(mm1)
        qty := NormalizeQty(mm2)
    }
    if (qty = 0) {
        itemName := itemStr
        qty := 1
        qtyGuessed := 1
    }
    if (itemName = "" || qty < 1)
        return ""

    price := GetItemPrice(itemName)
    if (price <= 0)
        return ""

    nameOut := itemName
    qtyOut := qty
    return Round(price * qty, 2)
}

ReadOfferSnapshot(ByRef Sum, Lang := "ru") {
    global isRunning, isTradeRunning, DryRun
    Sum := 0
    if (!isRunning || !isTradeRunning)
        return ""
    if (DryRun) {
        Sum := 1000
        return "ТЕСТ x 1;"
    }

    X1 := 0, Y1 := 605, X2 := 273, Y2 := 870
    Scale := 3
    Width := X2 - X1
    Height := Y2 - Y1
    if (Width <= 0 || Height <= 0)
        return ""

    TempFile := A_ScriptDir . "\lib\OCR\CalculatingSumItemsLastScreen.png"
    pBitmap := Gdip_BitmapFromScreen(X1 . "|" . Y1 . "|" . Width . "|" . Height)
    if (pBitmap < 1)
        return ""
    pScaledBitmap := PrepareImageForOCR(pBitmap, Scale)
    Gdip_DisposeImage(pBitmap)
    if (pScaledBitmap < 1)
        return ""

    Gdip_SaveBitmapToFile(pScaledBitmap, TempFile)
    Gdip_DisposeImage(pScaledBitmap)

    RecognizedText := ocr(TempFile, Lang)
    FileDelete, %TempFile%
    TrimRecognizedText := Trim(RecognizedText, " `t`r`n")

    Sig := ""
    Total := 0
    Loop, Parse, TrimRecognizedText, `n, `r
    {
        Line := CleanOCRText(A_LoopField)
        if (Line = "")
            continue

        ItemSum := CalculatingSumItem(Line, ItemName, ItemQty, QtyGuessed)
        if (ItemSum = "") {
            LogMessage("Лот не распознан: " . Line)
            Discord_SendScreen(WebhookURL)
            Sum := 0
            return ""
        }
        if (QtyGuessed)
            LogMessage("Количество не распознано, считаю x1: " . ItemName)
            Discord_SendScreen(WebhookURL)
        Sig .= ItemName . " x " . ItemQty . ";"
        Total += ItemSum
    }

    if (Sig = "") {
        Sum := 0
        return ""
    }
    Sum := Round(Total, 2)
    LogMessage("Лот: " . Sig . " | сумма: " . Sum)
    return Sig
}

ReadStableSnapshot(ByRef Sum, Need := 2, MaxTries := 1, Gap := 250) {
    Sum := 0
    Loop, %MaxTries% {
        Prev := "", PrevSum := 0, ok := true
        Loop, %Need% {
            if (TradeIsFinalStatus()) {
                ok := false
                break
            }
            Sig := ReadOfferSnapshot(CurSum)
            if (Sig = "" || CurSum <= 0) {
                ok := false
                break
            }
            if (A_Index > 1 && (Sig != Prev || CurSum != PrevSum)) {
                ok := false
                break
            }
            Prev := Sig, PrevSum := CurSum
            if (A_Index < Need)
                WaitWithStatus(Gap)
        }
        if (ok) {
            Sum := PrevSum
            return Prev
        }
        if (TradeIsFinalStatus())
            return ""
    }
    return ""
}

CheckTradeTitle(Lang := "ru") {
    global isRunning, isTradeRunning, DryRun
    if (!isRunning || !isTradeRunning)
        return 0
    if (DryRun)
        return 1

    X1 := 325, Y1 := 85, X2 := 960, Y2 := 120
    Width := X2 - X1
    Height := Y2 - Y1
    if (Width <= 0 || Height <= 0)
        return 0

    TempFile := A_ScriptDir . "\lib\OCR\FindTradeWindowLastScreen.png"
    Scale := 3
    pBitmap := Gdip_BitmapFromScreen(X1 . "|" . Y1 . "|" . Width . "|" . Height)
    if (pBitmap < 1)
        return -1
    pBitmapScaled := Gdip_CreateBitmap(Width * Scale, Height * Scale)
    if (pBitmapScaled < 1) {
        Gdip_DisposeImage(pBitmap)
        return -1
    }
    G := Gdip_GraphicsFromImage(pBitmapScaled)
    Gdip_SetInterpolationMode(G, 7)
    Gdip_DrawImage(G, pBitmap, 0, 0, Width * Scale, Height * Scale, 0, 0, Width, Height)

    Gdip_SaveBitmapToFile(pBitmapScaled, TempFile)
    Gdip_DeleteGraphics(G)
    Gdip_DisposeImage(pBitmap)
    Gdip_DisposeImage(pBitmapScaled)

    RecognizedText := ocr(TempFile, Lang)
    FileDelete, %TempFile%
    return InStr(Trim(RecognizedText, " `t`r`n"), "Обмен между игроками") ? 1 : 0
}

FindTradeWindow(Lang := "ru", TimeoutMs := 15000) {
    global isRunning, isTradeRunning
    if (!isRunning || !isTradeRunning)
        return 0

    st := TradeStatusPoll(Lang, true)
    if (st = 1)
        return 3
    if (st = 0)
        return 2

    StartTime := A_TickCount
    Loop {
        if (!isRunning || !isTradeRunning)
            return 0
        if (CheckTradeTitle(Lang) = 1) {
            LogMessage("Трейд найден")
            return 1
        }
        if (A_TickCount - StartTime > TimeoutMs)
            return 0
        Sleep, 200
    }
    return 0
}

tradeBot() {
    global isRunning, isTradeRunning, WebHookCheckBoxScreenshotTrade, WebhookURL, SetingsCur, TradeTimeoutMs, MaxReprice, TradeStatusLast
    if (!isRunning || !isTradeRunning)
        return

    TradeStatusReset()
    fw := FindTradeWindow("ru", 15000)
    if (fw = 2) {
        TradeStatusAccept(0)
        return
    }
    if (fw = 3) {
        TradeStatusAccept(1)
        return
    }
    if (fw != 1) {
        AbortTrade("окно трейда не открылось")
        return
    }

    StartTime := A_TickCount
    MaxSpend := SetingsCur + 0
    Reprice := 0
    MissCount := 0
    CurrentSig := ""
    CurrentPrice := 0

    Loop {
        if (!isRunning || !isTradeRunning)
            return

        ; статус сделки проверяется на каждой фазе, а не только в конце
        if (TradeIsFinalStatus()) {
            TradeStatusAccept(TradeStatusLast, CurrentSig, CurrentPrice)
            return
        }

        if (A_TickCount - StartTime > TradeTimeoutMs) {
            AbortTrade("таймаут сделки (" . Round(TradeTimeoutMs / 1000) . " сек)")
            return
        }

        TitleState := CheckTradeTitle("ru")
        if (TitleState = 0) {
            MissCount++
            if (MissCount >= 3) {
                LogMessage("Окно трейда закрыто до завершения")
                NotifyDiscord("Трейд был отменен!", true)
                if (WebHookCheckBoxScreenshotTrade == 1)
                    Discord_SendScreen(WebhookURL, "Трейд был отменен!")
                stopTrade()
                return
            }
        } else if (TitleState = 1) {
            MissCount := 0
        }

        CurrentSig := ReadStableSnapshot(CurrentPrice)
        if (TradeIsFinalStatus()) {
            TradeStatusAccept(TradeStatusLast, CurrentSig, CurrentPrice)
            return
        }
        if (!isRunning || !isTradeRunning)
            return
        if (CurrentSig = "" || CurrentPrice <= 0) {
            AbortTrade("лот не распознан")
            return
        }
        if (MaxSpend > 0 && CurrentPrice > MaxSpend) {
            AbortTrade("сумма " . CurrentPrice . " превышает лимит " . MaxSpend)
            return
        }
        EnterPrice(CurrentPrice)

        vr := TradeVerification(120000)
        if (vr = 2) {
            TradeStatusAccept(0, CurrentSig, CurrentPrice)
            return
        }
        if (vr = 3) {
            TradeStatusAccept(1, CurrentSig, CurrentPrice)
            return
        }
        if (vr = -1)
            return
        if (vr != 1) {
            AbortTrade("контрагент не подтвердил")
            return
        }

        WaitWithStatus(300)

        if (WebHookCheckBoxScreenshotTrade == 1) {
            Discord_SendScreen(WebhookURL, "Подтверждаю: " . CurrentSig . " = " . CurrentPrice)
            WaitWithStatus(200)
        }

        Sig2 := ReadOfferSnapshot(Snap2)
        if (TradeIsFinalStatus()) {
            TradeStatusAccept(TradeStatusLast, CurrentSig, CurrentPrice)
            return
        }
        if (!isRunning || !isTradeRunning)
            return
        if (Sig2 = "" || Sig2 != CurrentSig || Snap2 != CurrentPrice) {
            Reprice++
            if (Reprice > MaxReprice) {
                AbortTrade("лот менялся более " . MaxReprice . " раз")
                return
            }
            LogMessage("Лот изменился перед подтверждением (" . CurrentPrice . " -> " . Snap2 . "), пересчёт")
            continue
        }

        if (!ClickInGame(600, 500)) {
            AbortTrade("окно игры не активно")
            return
        }
        WaitWithStatus(400)

        vr3 := TradeVerification(3000)
        if (vr3 = 2) {
            TradeStatusAccept(0, CurrentSig, CurrentPrice)
            return
        }
        if (vr3 = 3) {
            TradeStatusAccept(1, CurrentSig, CurrentPrice)
            return
        }
        if (vr3 = -1)
            return
        if (vr3 != 1) {
            Reprice++
            if (Reprice > MaxReprice) {
                AbortTrade("подтверждение снималось повторно")
                return
            }
            LogMessage("Игрок снял подтверждение, пересчёт")
            continue
        }

        Sig3 := ReadOfferSnapshot(Snap3)
        if (TradeIsFinalStatus()) {
            TradeStatusAccept(TradeStatusLast, CurrentSig, CurrentPrice)
            return
        }
        if (!isRunning || !isTradeRunning)
            return
        if (Sig3 = "" || Sig3 != CurrentSig || Snap3 != CurrentPrice) {
            Reprice++
            if (Reprice > MaxReprice) {
                AbortTrade("лот менялся более " . MaxReprice . " раз")
                return
            }
            LogMessage("Лот изменился (" . CurrentPrice . " -> " . Snap3 . "), пересчёт")
            continue
        }
        ClickInGame(600, 500)

        st := TradeStatus("ru", 30000)
        if (st = 1 || st = 0)
            return

        if (!isRunning || !isTradeRunning)
            return

        Reprice++
        if (Reprice > MaxReprice) {
            AbortTrade("статус сделки не получен")
            return
        }
        LogMessage("Сделка не подтверждена, повтор")
        WaitWithStatus(500)
    }
}

; Ожидание после завершения трейда: следим за иконкой нового предложения.
; true — предложение на экране (поиск возобновляем сразу), false — время вышло или ожидание прервано.
WaitNewOffer(Sec) {
    global isRunning, isPaused, DryRun

    if (Sec <= 0 || !isRunning || isPaused)
        return false

    ImagePath := A_ScriptDir . "\SearchImg\Trade.png"
    HasImage := FileExist(ImagePath) ? true : false

    StartTime := A_TickCount
    while (A_TickCount - StartTime < Sec * 1000) {
        if (!isRunning || isPaused)
            return false
        if (!DryRun && !IsGameActive()) {
            Sleep, 200
            continue
        }
        if (!DryRun)
            Send, {Y}
        if (HasImage) {
            ImageSearch, FoundX, FoundY, 0, 0, A_ScreenWidth, A_ScreenHeight, *30 %ImagePath%
            if (ErrorLevel = 0) {
                Sleep, 200
                return true
            }
        }
        ; спим не дольше оставшегося времени, чтобы не перебегать заданные секунды
        Remaining := Sec * 1000 - (A_TickCount - StartTime)
        if (Remaining <= 0)
            break
        Sleep, % (Remaining < 800 ? Remaining : 800)
    }
    return false
}

stopTrade() {
    global isRunning, isTradeRunning, isChecking, isPaused
    global PostTradeWaitEnable, PostTradeWaitSec
    if (!isTradeRunning)
        return
    isTradeRunning := false
    ; пауза поиска на время уборки: таймер чата не должен печатать, пока открыто окно обмена
    isChecking := false
    LogMessage("Заканчиваю трейд")

    leaveSquad()
    Sleep, 200

    if (isRunning && !isPaused) {
        ; после сделки (успех, отмена или ошибка) ждём новое предложение
        if (PostTradeWaitEnable && PostTradeWaitSec + 0 > 0) {
            LogMessage("Жду новое предложение (" . PostTradeWaitSec . " сек)")
            if (WaitNewOffer(PostTradeWaitSec + 0))
                LogMessage("Новое предложение на экране, обрабатываю")
        }
        if (isRunning && !isPaused) {
            isChecking := true
            LogMessage("Возобновляю поиск трейда")
        }
    }
}

AbortTrade(Reason) {
    global DryRun
    LogMessage("Отменяю трейд: " . Reason)
    NotifyDiscord("Отменяю трейд: " . Reason, true)
    Discord_SendScreen(WebhookURL)
    if (!DryRun && ActivateGame()) {
        Send, {Esc}
        Sleep, 200
        Send, {Esc}
        Sleep, 200
    }
    stopTrade()
}




WaitForTradeVerification(timeoutMs) {
    vr := TradeVerification(timeoutMs)
    return (vr = 1)
}

startTrade() {
    global isTradeRunning
    if (!isTradeRunning) {
        isTradeRunning := true
        LogMessage("Начинаю трейд")
        Sleep, 2000
        tradeBot()
    }
}



MacroLoop() {
    global isWorkerActive
    isWorkerActive := true

    if (isRunning) {
        LogMessage("Начало работы макроса")
        ; TestPriceFromFile("0|605|275|275")
        ; startTrade()

        ExitFullScreen()
        Sleep, 2000
        if (!isTradeRunning)
            startSearching()
    }

    isWorkerActive := false
    LogMessage("Конец работы макроса")
}

ExitFunc() {
    global pToken
    Gdip_Shutdown(pToken)
}

^!Esc::
ExitApp

GuiClose:
ExitApp
