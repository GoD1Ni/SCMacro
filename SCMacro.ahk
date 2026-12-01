#NoEnv
#SingleInstance Force
#MaxThreadsPerHotkey 1
SetWorkingDir %A_ScriptDir%
CoordMode, Pixel, Screen
CoordMode, Mouse, Screen

#Include %A_ScriptDir%\lib\Gdip_All.ahk
#Include %A_ScriptDir%\lib\OCR\OCR.ahk

global isRunning := false
global isTradeRunning := false
global isChecking := false
global isPaused := false

global SetingsMsg := ""
global SetingsCur := 0
global PostTradeWaitEnable := 1
global PostTradeWaitSec := 30

global WebhookURL := ""
global WebHookCheckBox := 0
global WebHookCheckBoxScreenshotTrade := 0

global MaxLogLines := 10  
global hLogBox := 0       
global LogTextData := ""  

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

global WaitStartSearchSec := 10
global DryRun := 0
global VerifyPriceField := 0
global PrepMaskNative := false
global PrepUseNativeMask := true
global isWorkerActive := false
global NotifyLast := 0
global TitleDragHeight := 56
global TitleDragRightMargin := 96

SysGet, screenWidth, 0
SysGet, screenHeight, 1
if (screenWidth != 1920 || screenHeight != 1080) {
    LogMessage("Screen Resolution: " screenWidth "x" screenHeight " (Required: 1920x1080)")
}

OnMessage(0x0201, "WM_LBUTTONDOWN")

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

Gui, Tab, 2
Gui, Add, Progress, x34 y106 w280 h52 c1E1E1E, 100
Gui, Add, Progress, x324 y106 w280 h52 c1E1E1E, 100
Gui, Add, Progress, x34 y192 w280 h52 c1E1E1E, 100
Gui, Add, Progress, x324 y192 w280 h52 c1E1E1E, 100

Gui, Font, s10 bold cE5E7EB, Segoe UI
Gui, Add, Text, x48 y114 w250 h18 +BackgroundTrans, Крафт
Gui, Add, Text, x338 y114 w250 h18 +BackgroundTrans, Мякоть и трава
Gui, Add, Text, x48 y200 w250 h18 +BackgroundTrans, Инструменты и запчасти
Gui, Add, Text, x338 y200 w250 h18 +BackgroundTrans, Подарки и кейсы

Gui, Font, s8 normal c6B7280, Segoe UI
Gui, Add, Text, x48 y133 w250 h16 +BackgroundTrans, еда · реагенты · дроп
Gui, Add, Text, x338 y133 w250 h16 +BackgroundTrans, мякоть · минералы · трава
Gui, Add, Text, x48 y219 w250 h16 +BackgroundTrans, запчасти · компоненты
Gui, Add, Text, x338 y219 w250 h16 +BackgroundTrans, подарки · кейсы

Gui, Font, s9, Segoe UI
Gui, Add, Button, x34 y162 w120 h26 gOpenSetingsWindowCraft, Настроить
Gui, Add, Button, x324 y162 w120 h26 gOpenSetingsWindowGrass, Настроить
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

OpenSetingsWindowGifts() {
    global

    giftsList := []
    giftsList.Push(Object("name", "Огромный подарок"))
    giftsList.Push(Object("name", "Большой подарок"))
    giftsList.Push(Object("name", "Обычный подарок"))
    giftsList.Push(Object("name", "Маленький подарок"))
    giftsList.Push(Object("name", "Скромный подарок"))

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

Gui, Tab, 3
Gui, Font, s9 bold c9CA3AF, Segoe UI
Gui, Add, Text, x34 y110 w560 h16 +BackgroundTrans, ТЕКСТ СООБЩЕНИЯ В ЧАТ (до 140 символов)
Gui, Font, s10 c1F2937, Segoe UI
Gui, Add, Edit, x34 y130 w560 h26 -E0x200 +Border vInputMsg, %SetingsMsg%
GuiControl, +Limit, InputMsg

Gui, Font, s9 bold c9CA3AF, Segoe UI
Gui, Add, Text, x34 y180 w560 h16 +BackgroundTrans, ОЖИДАНИЕ ПОСЛЕ НАЧАЛА ТРЕЙДА
Gui, Font, s10 c1F2937, Segoe UI
Gui, Add, Edit, x260 y175 w70 h26 -E0x200 +Border vInputWaitStartSearch, %WaitStartSearchSec%
Gui, Font, s9 c9CA3AF, Segoe UI
Gui, Add, Text, x335 y178 w60 h18 +BackgroundTrans, сек
Gui, Font, s8 normal c6B7280, Segoe UI

Gui, Font, s9 bold c9CA3AF, Segoe UI
Gui, Add, Text, x34 y215 w560 h16 +BackgroundTrans, ОЖИДАНИЕ ПОСЛЕ ТРЕЙДА (0 — не ждать)
Gui, Font, s10 c9CA3AF, Segoe UI
Gui, Add, CheckBox, x36 y241 w200 h22 +BackgroundTrans vPostTradeWaitEnable, Ждать новое предложение
Gui, Font, s10 c1F2937, Segoe UI
Gui, Add, Edit, x246 y239 w70 h26 -E0x200 +Border vInputPostTradeWait, %PostTradeWaitSec%
Gui, Font, s9 c9CA3AF, Segoe UI
Gui, Add, Text, x326 y243 w60 h18 +BackgroundTrans, сек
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

StartMacro() {
    global
    static overlayCreated := false
    if (isRunning) {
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
    ActivateGame()
    Gui, Log:Show, NoActivate
}

SaveInput() {
    Gui, Submit, NoHide
    global WebHookCheckBox
    global WebHookCheckBoxScreenshotTrade
    global PostTradeWaitSec, PostTradeWaitEnable
    global WaitStartSearchSec
    GuiControlGet, SetingsMsg,, InputMsg
    SetingsMsg := Trim(SetingsMsg)
    GuiControlGet, PostTradeWaitSec,, InputPostTradeWait
    PostTradeWaitSec := Trim(PostTradeWaitSec)
    GuiControlGet, PostTradeWaitEnable,, PostTradeWaitEnable
    PostTradeWaitEnable := PostTradeWaitEnable ? 1 : 0
    GuiControlGet, WebHookURL,, InputWebHook
    WebHookURL := Trim(WebHookURL)
    GuiControlGet, WaitStartSearchSec,, InputWaitStartSearch
    WaitStartSearchSec := Trim(WaitStartSearchSec)
    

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
        IniWrite, 30, %ConfigFile%, Settings, WaitStartSearch
        IniWrite, %A_Space%, %ConfigFile%, WebHook, DiscordWebHookURL
        IniWrite, False, %ConfigFile%, WebHook, WebHookEnable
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
    if WaitStartSearchSec is not integer
    {
        MsgBox, 16, Ошибка, В поле "Ожидание после начала трейда" должно быть целое число секунд!
        return
    }
    if (WaitStartSearchSec + 0 < 0 || WaitStartSearchSec + 0 > 600)
    {
        MsgBox, 16, Ошибка, Ожидание после трейда: допустимо от 0 до 600 секунд!
        return
    }
    IniWrite, %PostTradeWaitSec%, %ConfigFile%, Settings, PostTradeWait
    IniWrite, %PostTradeWaitEnable%, %ConfigFile%, Settings, PostTradeWaitEnable

    IniWrite, %WaitStartSearchSec%, %ConfigFile%, Settings, WaitStartSearch

    IniWrite, %WebHookCheckBox%, %ConfigFile%, WebHook, WebHookEnable
    IniWrite, %WebHookCheckBoxScreenshotTrade%, %ConfigFile%, WebHook, WebHookScreenshotTrade
    Return
}

LoadInput() {
    global SetingsMsg, SetingsCur, WebHookURL
    global WebHookCheckBox, WebHookCheckBoxScreenshotTrade, DryRun, VerifyPriceField
    global PostTradeWaitSec, PostTradeWaitEnable
    global WaitStartSearchSec
    ConfigFile := A_ScriptDir . "\config\macro_settings.ini"

    if (!FileExist(ConfigFile)) {
        return
    }

    IniRead, SetingsMsg, %ConfigFile%, Settings, Message, %A_Space%
    IniRead, SetingsCur, %ConfigFile%, Settings, Canspend, 0
    IniRead, PostTradeWaitSec, %ConfigFile%, Settings, PostTradeWait, 30
    IniRead, WaitStartSearchSec, %ConfigFile%, Settings, WaitStartSearch, 10
    IniRead, PostTradeWaitEnable, %ConfigFile%, Settings, PostTradeWaitEnable, 1
    IniRead, WebHookURL, %ConfigFile%, WebHook, DiscordWebHookURL, %A_Space%
    IniRead, WebHookCheckBox, %ConfigFile%, WebHook, WebHookEnable, 0
    IniRead, WebHookCheckBoxScreenshotTrade, %ConfigFile%, WebHook, WebHookScreenshotTrade, 0
    IniRead, DryRun, %ConfigFile%, Settings, DryRun, 0
    IniRead, VerifyPriceField, %ConfigFile%, Settings, VerifyPriceField, 1

    GuiControl,, InputMsg, %SetingsMsg%
    GuiControl,, InputPostTradeWait, %PostTradeWaitSec%
    GuiControl,, InputWaitStartSearch, %WaitStartSearchSec%
    GuiControl,, PostTradeWaitEnable, %PostTradeWaitEnable%
    GuiControl,, InputWebHook, %WebHookURL%
    GuiControl,, WebHookCheckBox, %WebHookCheckBox%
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

MaskBuildCode(w, pR, pG, pB) {
    static CodeBuf := 0

    if (A_PtrSize != 8 || w <= 0)
        return 0

    B := []
    B.Push(0x53, 0x56, 0x57, 0x55)
    B.Push(0x49, 0x89, 0xCA)
    B.Push(0x41, 0x89, 0xD3)
    B.Push(0x45, 0x85, 0xC9)
    jlePos := B.Length()
    B.Push(0x0F, 0x8E, 0, 0, 0, 0)
    rifR := B.Length()
    B.Push(0x48, 0x8B, 0x35, 0, 0, 0, 0)
    rifG := B.Length()
    B.Push(0x48, 0x8B, 0x3D, 0, 0, 0, 0)
    rifB := B.Length()
    B.Push(0x48, 0x8B, 0x1D, 0, 0, 0, 0)
    rowPos := B.Length()
    B.Push(0xBD, w & 0xFF, (w >> 8) & 0xFF, (w >> 16) & 0xFF, (w >> 24) & 0xFF)
    pixPos := B.Length()
    B.Push(0x41, 0x0F, 0xB6, 0x02)
    B.Push(0x41, 0x0F, 0xB6, 0x4A, 0x01)
    B.Push(0x41, 0x0F, 0xB6, 0x52, 0x02)
    B.Push(0x8B, 0x04, 0x83)
    B.Push(0x23, 0x04, 0x96)
    B.Push(0x23, 0x04, 0x8F)
    B.Push(0xF7, 0xD8, 0x19, 0xC0)
    B.Push(0xF7, 0xD0)
    B.Push(0x0D, 0x00, 0x00, 0x00, 0xFF)
    B.Push(0x41, 0x89, 0x02)
    B.Push(0x49, 0x83, 0xC2, 0x04)
    B.Push(0x48, 0xFF, 0xCD)
    jnzPos := B.Length()
    B.Push(0x75, 0)
    B.Push(0x4D, 0x01, 0xDA)
    dw := w * 4
    B.Push(0x49, 0x81, 0xEA, dw & 0xFF, (dw >> 8) & 0xFF, (dw >> 16) & 0xFF, (dw >> 24) & 0xFF)
    B.Push(0x41, 0xFF, 0xC9)
    jnzRowPos := B.Length()
    B.Push(0x75, 0)
    donePos := B.Length()
    B.Push(0x5D, 0x5F, 0x5E, 0x5B, 0xC3)

    dataPos := B.Length()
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
        Gdip_SetInterpolationMode(G, 5)
        Gdip_DrawImage(G, pMask, 0, 0, NewWidth, NewHeight, 0, 0, w, h)
        Gdip_DeleteGraphics(G)
        Gdip_DisposeImage(pMask)
        return pScaled
    }

    pScaled := Gdip_CreateBitmap(NewWidth, NewHeight)
    if (pScaled < 1)
        return 0
    G := Gdip_GraphicsFromImage(pScaled)
    Gdip_SetInterpolationMode(G, 7)
    Gdip_DrawImage(G, pBitmap, 0, 0, NewWidth, NewHeight, 0, 0, w, h)
    Gdip_DeleteGraphics(G)

    MaskPixelsToBinary(pScaled, NewWidth, NewHeight)
    return pScaled
}

; OCR подготовленного (масштабированного, ч/б) GDI+ битмапа.
; Изображение сохраняется в PNG и отдаётся в файловый ocr(), поэтому нет
; зависимости от ocrFromBitmap() из lib\OCR\OCR.ahk: в старых/сторонних копиях
; библиотеки такой функции может не быть, и макрос падал с
; "Call to nonexistent function". Результат распознавания идентичен.
OCRTextFromBitmap(pBitmap, Lang := "ru") {
    static TempFile := ""

    if (pBitmap < 1)
        return ""

    if (TempFile = "")
        TempFile := A_ScriptDir . "\lib\OCR\OfferLastScreen.png"
    if (Gdip_SaveBitmapToFile(pBitmap, TempFile) < 0)
        return ""

    RecognizedText := ocr(TempFile, Lang)
    FileDelete, %TempFile%
    return RecognizedText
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

    if (!Force && A_TickCount - TradeStatusCacheTick < 250)
        return TradeStatusCacheResult

    TempFile := A_ScriptDir . "\lib\OCR\TradeStatusLastScreen.png"
    pBitmap := Gdip_BitmapFromScreen(TradeStatusX1 . "|" . TradeStatusY1 . "|" . Width . "|" . Height)
    if (pBitmap < 1)
        return -1
    Gdip_SaveBitmapToFile(pBitmap, TempFile)
    Gdip_DisposeImage(pBitmap)

    RecognizedText := Trim(ocr(TempFile, Lang), " `t`r`n")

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

TradeStatusReset() {
    global TradeStatusLast, TradeStatusCacheTick, TradeStatusCacheResult
    TradeStatusLast := -2
    TradeStatusCacheTick := 0
    TradeStatusCacheResult := 2
}

TradeIsFinalStatus() {
    global TradeStatusLast
    return (TradeStatusLast = 1 || TradeStatusLast = 0) ? true : false
}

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
        if (!DryRun && !ActivateGame()) {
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

leaveSquad() {
    global DryRun
    Sleep, 200
    if (DryRun || !ActivateGame())
        return
    SendInput, {Esc}
    Sleep, 500
    Click, 605, 245
    Sleep, 500
    Click, 850, 595
    Sleep, 500
    SendInput, {Esc}
    Sleep, 500
}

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
    val := ""
    if FileExist(iniSelected) {
        IniRead, val, %iniSelected%, Selected, %itemName%, ERROR
        if (val = "ERROR")
            val := ""
    }
    if (val = "")
        return 1
    StringReplace, val, val, `,, ., All
    if !RegExMatch(val, "^\d+(\.\d+)?$")
        return 1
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
    global isRunning, isTradeRunning, DryRun, WebhookURL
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

    pBitmap := Gdip_BitmapFromScreen(X1 . "|" . Y1 . "|" . Width . "|" . Height)
    if (pBitmap < 1)
        return ""
    pScaledBitmap := PrepareImageForOCR(pBitmap, Scale)
    Gdip_DisposeImage(pBitmap)
    if (pScaledBitmap < 1)
        return ""

    RecognizedText := OCRTextFromBitmap(pScaledBitmap, Lang)
    Gdip_DisposeImage(pScaledBitmap)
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
        if (QtyGuessed) {
            LogMessage("Количество не распознано, считаю x1: " . ItemName)
            Discord_SendScreen(WebhookURL)
        }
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
    isChecking := false
    LogMessage("Заканчиваю трейд")

    if (isRunning && !isPaused) {
        if (PostTradeWaitEnable && PostTradeWaitSec + 0 > 0) {
            LogMessage("Жду новое предложение (" . PostTradeWaitSec . " сек)")
            if (WaitNewOffer(PostTradeWaitSec + 0))
                LogMessage("Новое предложение на экране, обрабатываю")
        }
    }

    leaveSquad()
    Sleep, 200

    if (isRunning && !isPaused) {
        isChecking := true
        LogMessage("Возобновляю поиск трейда")
    }
}

AbortTrade(Reason) {
    global DryRun, WebhookURL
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

startTrade() {
    global isTradeRunning
    if (!isTradeRunning) {
        isTradeRunning := true
        LogMessage("Начинаю трейд")

        Sleep, WaitStartSearch * 1000

        tradeBot()
    }
}

MacroLoop() {
    global isWorkerActive
    isWorkerActive := true

    if (isRunning) {
        LogMessage("Начало работы макроса")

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
