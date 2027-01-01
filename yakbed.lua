-- อยากเบ็ด - เวอร์ชันภาษาไทย (7 แท็บ + Dropdown เลือกเกาะ + เรือหลบเกาะ + Save/Load Config)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

local CONFIG_FILE = "YakBed_Config.json"

-- ================= ดึง Remote ของเกม Andaman =================
local FishingAction, ShopAction, FishConfig
pcall(function()
    local oceanLife = ReplicatedStorage:WaitForChild("OceanLife", 5)
    if oceanLife then
        FishingAction = oceanLife:WaitForChild("Fishing", 5):WaitForChild("FishingAction", 5)
        ShopAction = oceanLife:WaitForChild("Shop", 5):WaitForChild("ShopAction", 5)
        FishConfig = require(oceanLife:WaitForChild("Config", 5):WaitForChild("FishConfig", 5))
    end
end)

-- ================= ลบ UI และหยุดลูปเก่าทันที (กันซ้อน 100%) =================
local currentRunId = tick()
getgenv().AndamanRunId = currentRunId

if getgenv().AndamanConfig then
    for k, v in pairs(getgenv().AndamanConfig) do
        if type(v) == "boolean" then getgenv().AndamanConfig[k] = false end
    end
end

local function cleanupOldUIs()
    local oldBlur = Lighting:FindFirstChild("AndamanHubFrost")
    if oldBlur then pcall(function() oldBlur:Destroy() end) end

    local containers = { playerGui }
    pcall(function() if gethui then table.insert(containers, gethui()) end end)
    pcall(function() table.insert(containers, game:GetService("CoreGui")) end)
    for _, container in ipairs(containers) do
        if container then
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("ScreenGui") then
                    local nameLower = child.Name:lower()
                    if child.Name == "AndamanHubUI" or nameLower:find("rayfield") or nameLower:find("prism") then
                        pcall(function() child:Destroy() end)
                    end
                end
            end
        end
    end
end
cleanupOldUIs()

-- ================= ค่าตั้งต้นระบบ =================
getgenv().AndamanConfig = {
    -- ตกปลา
    AutoMinigame = false,
    AutoCast = false,
    ReverseDir = false,
    CastDelay = 0.2,
    HookReaction = 0.05,
    KeepLegendary = true,

    -- สวนยาง
    AutoTapRubber = false,
    AutoTreeRound = false,

    -- สวนทุเรียน
    AutoHarvestDurian = false,
    AutoPickUp = false,
    SafeHarvest = false,
    AutoSellFruit = false,

    -- เดินทาง & เกาะ
    SailSpeed = 55,
    SailStopDist = 120,
    IsSailing = false,

    -- ของรางวัล
    AutoClaimQuests = false,
    AutoClaimDaily = false,
    AutoClaimMail = false,

    -- กัน AFK
    AntiAFK = true,

    -- ตั้งค่าหน้าต่าง UI
    ThemeName = "Ice",
    UIScale = 100,
    GlassTransparency = 8,
    Parallax = false,
    ToggleKey = Enum.KeyCode.K,
}

-- ================= ระบบบันทึก / โหลดการตั้งค่า (JSON) =================
local function saveConfig()
    if not writefile then return false end
    local cfg = getgenv().AndamanConfig
    local data = {
        ThemeName = cfg.ThemeName,
        UIScale = cfg.UIScale,
        GlassTransparency = cfg.GlassTransparency,
        Parallax = cfg.Parallax,
        ToggleKey = cfg.ToggleKey.Name,
        ReverseDir = cfg.ReverseDir,
        CastDelay = cfg.CastDelay,
        HookReaction = cfg.HookReaction,
        KeepLegendary = cfg.KeepLegendary,
        AntiAFK = cfg.AntiAFK,
        SailSpeed = cfg.SailSpeed,
        SailStopDist = cfg.SailStopDist,
    }
    local ok = pcall(function()
        writefile(CONFIG_FILE, HttpService:JSONEncode(data))
    end)
    return ok
end

local function loadConfig()
    if not (readfile and isfile and isfile(CONFIG_FILE)) then return false end
    local ok, raw = pcall(function() return readfile(CONFIG_FILE) end)
    if not ok or not raw then return false end
    local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not ok2 or type(data) ~= "table" then return false end

    local cfg = getgenv().AndamanConfig
    if type(data.ThemeName) == "string" then cfg.ThemeName = data.ThemeName end
    if type(data.UIScale) == "number" then cfg.UIScale = math.clamp(data.UIScale, 70, 130) end
    if type(data.GlassTransparency) == "number" then cfg.GlassTransparency = math.clamp(data.GlassTransparency, 0, 70) end
    if type(data.Parallax) == "boolean" then cfg.Parallax = data.Parallax end
    if type(data.ToggleKey) == "string" and Enum.KeyCode[data.ToggleKey] then
        cfg.ToggleKey = Enum.KeyCode[data.ToggleKey]
    end
    if type(data.ReverseDir) == "boolean" then cfg.ReverseDir = data.ReverseDir end
    if type(data.CastDelay) == "number" then cfg.CastDelay = data.CastDelay end
    if type(data.HookReaction) == "number" then cfg.HookReaction = data.HookReaction end
    if type(data.KeepLegendary) == "boolean" then cfg.KeepLegendary = data.KeepLegendary end
    if type(data.AntiAFK) == "boolean" then cfg.AntiAFK = data.AntiAFK end
    if type(data.SailSpeed) == "number" then cfg.SailSpeed = data.SailSpeed end
    if type(data.SailStopDist) == "number" then cfg.SailStopDist = data.SailStopDist end
    return true
end

-- โหลดการตั้งค่าที่เคยเซฟไว้อัตโนมัติตอนรันสคริปต์
loadConfig()

-- ================= ชุดสีธีม (THEMES) =================
local Themes = {
    Ice = {
        Canvas       = Color3.fromHex("#02070d"),
        Surface      = Color3.fromHex("#06121e"),
        SurfaceAlt   = Color3.fromHex("#0b2031"),
        Text         = Color3.fromHex("#f1fbff"),
        TextMuted    = Color3.fromHex("#b2cfdf"),
        Border       = Color3.fromHex("#154466"),
        BorderStrong = Color3.fromHex("#277aa4"),
        Accent       = Color3.fromHex("#28ddff"),
        AccentSubtle = Color3.fromHex("#073652"),
    },
    Ocean = {
        Canvas       = Color3.fromHex("#030a16"),
        Surface      = Color3.fromHex("#08162b"),
        SurfaceAlt   = Color3.fromHex("#102646"),
        Text         = Color3.fromHex("#edf5ff"),
        TextMuted    = Color3.fromHex("#9ab7dc"),
        Border       = Color3.fromHex("#1b3f73"),
        BorderStrong = Color3.fromHex("#3672c9"),
        Accent       = Color3.fromHex("#5ca8ff"),
        AccentSubtle = Color3.fromHex("#112e59"),
    },
    Sakura = {
        Canvas       = Color3.fromHex("#120912"),
        Surface      = Color3.fromHex("#1e101f"),
        SurfaceAlt   = Color3.fromHex("#2e1830"),
        Text         = Color3.fromHex("#fff2f8"),
        TextMuted    = Color3.fromHex("#dbb8cb"),
        Border       = Color3.fromHex("#5c2d4a"),
        BorderStrong = Color3.fromHex("#a64e83"),
        Accent       = Color3.fromHex("#ff8ac6"),
        AccentSubtle = Color3.fromHex("#471c36"),
    },
    Midnight = {
        Canvas       = Color3.fromHex("#0b0a12"),
        Surface      = Color3.fromHex("#141221"),
        SurfaceAlt   = Color3.fromHex("#211d36"),
        Text         = Color3.fromHex("#f4f2ff"),
        TextMuted    = Color3.fromHex("#b4aed4"),
        Border       = Color3.fromHex("#38315c"),
        BorderStrong = Color3.fromHex("#6f5ec2"),
        Accent       = Color3.fromHex("#a48bff"),
        AccentSubtle = Color3.fromHex("#2b234a"),
    }
}
local ThemeOrder = { "Ice", "Ocean", "Sakura", "Midnight" }
local Theme = Themes[getgenv().AndamanConfig.ThemeName] or Themes.Ice

local ThemeRefs = {
    Canvas = {}, Surface = {}, SurfaceAlt = {}, Text = {}, TextMuted = {},
    Border = {}, BorderStrong = {}, Accent = {}, AccentSubtle = {}, ToggleBtns = {}
}

local function applyTheme(themeName)
    local t = Themes[themeName] or Themes.Ice
    Theme = t
    getgenv().AndamanConfig.ThemeName = themeName
    for _, obj in ipairs(ThemeRefs.Canvas) do if obj.Parent then obj.BackgroundColor3 = t.Canvas end end
    for _, obj in ipairs(ThemeRefs.Surface) do if obj.Parent then obj.BackgroundColor3 = t.Surface end end
    for _, obj in ipairs(ThemeRefs.SurfaceAlt) do if obj.Parent then obj.BackgroundColor3 = t.SurfaceAlt end end
    for _, obj in ipairs(ThemeRefs.Text) do if obj.Parent then obj.TextColor3 = t.Text end end
    for _, obj in ipairs(ThemeRefs.TextMuted) do if obj.Parent then obj.TextColor3 = t.TextMuted end end
    for _, obj in ipairs(ThemeRefs.Border) do if obj.Parent then obj.Color = t.Border end end
    for _, obj in ipairs(ThemeRefs.BorderStrong) do if obj.Parent then obj.Color = t.BorderStrong end end
    for _, obj in ipairs(ThemeRefs.Accent) do
        if obj.Parent then
            if obj:IsA("TextLabel") or obj:IsA("TextButton") then
                obj.TextColor3 = t.Accent
            else
                obj.BackgroundColor3 = t.Accent
            end
        end
    end
    for _, obj in ipairs(ThemeRefs.AccentSubtle) do if obj.Parent then obj.BackgroundColor3 = t.AccentSubtle end end
    for _, tb in ipairs(ThemeRefs.ToggleBtns) do
        if tb.Btn.Parent then
            local on = getgenv().AndamanConfig[tb.Key] == true
            tb.Btn.BackgroundColor3 = on and t.Accent or t.SurfaceAlt
            tb.Dot.BackgroundColor3 = on and t.Canvas or t.Text
        end
    end
end

-- ================= สร้าง UI หลัก =================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AndamanHubUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() ScreenGui.Parent = (gethui and gethui()) or playerGui end)
if not ScreenGui.Parent then ScreenGui.Parent = playerGui end

local MainFrame = Instance.new("Frame", ScreenGui)
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 640, 0, 420)
MainFrame.Position = UDim2.new(0.5, -320, 0.5, -210)
MainFrame.BackgroundColor3 = Theme.Canvas
MainFrame.BackgroundTransparency = getgenv().AndamanConfig.GlassTransparency / 100
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
table.insert(ThemeRefs.Canvas, MainFrame)
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 14)

local uiScaleObj = Instance.new("UIScale", MainFrame)
uiScaleObj.Scale = getgenv().AndamanConfig.UIScale / 100

local MainStroke = Instance.new("UIStroke", MainFrame)
MainStroke.Color = Theme.BorderStrong
MainStroke.Thickness = 1.5
MainStroke.Transparency = 0.25
table.insert(ThemeRefs.BorderStrong, MainStroke)

-- แถบด้านบน
local TopBar = Instance.new("Frame", MainFrame)
TopBar.Size = UDim2.new(1, 0, 0, 48)
TopBar.BackgroundColor3 = Theme.Surface
TopBar.BorderSizePixel = 0
table.insert(ThemeRefs.Surface, TopBar)
Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 14)

local TitleLabel = Instance.new("TextLabel", TopBar)
TitleLabel.Size = UDim2.new(0, 320, 0, 22)
TitleLabel.Position = UDim2.new(0, 18, 0, 6)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "อยากเบ็ด"
TitleLabel.TextColor3 = Theme.Text
TitleLabel.TextSize = 16
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
table.insert(ThemeRefs.Text, TitleLabel)

local SubTitle = Instance.new("TextLabel", TopBar)
SubTitle.Size = UDim2.new(0, 360, 0, 16)
SubTitle.Position = UDim2.new(0, 18, 0, 26)
SubTitle.BackgroundTransparency = 1
SubTitle.Text = "ภาษาไทยทั้งหมด • กดปุ่ม " .. getgenv().AndamanConfig.ToggleKey.Name .. " เพื่อซ่อน/เปิดหน้าต่าง"
SubTitle.TextColor3 = Theme.TextMuted
SubTitle.TextSize = 11
SubTitle.Font = Enum.Font.Gotham
SubTitle.TextXAlignment = Enum.TextXAlignment.Left
table.insert(ThemeRefs.TextMuted, SubTitle)

-- ปุ่มเพิ่ม/ลดขนาด UI บนแถบด้านบน
local ScalePlusBtn = Instance.new("TextButton", TopBar)
ScalePlusBtn.Size = UDim2.new(0, 26, 0, 26)
ScalePlusBtn.Position = UDim2.new(1, -110, 0, 11)
ScalePlusBtn.BackgroundColor3 = Theme.SurfaceAlt
ScalePlusBtn.Text = "+"
ScalePlusBtn.TextColor3 = Theme.Accent
ScalePlusBtn.TextSize = 14
ScalePlusBtn.Font = Enum.Font.GothamBold
table.insert(ThemeRefs.SurfaceAlt, ScalePlusBtn)
table.insert(ThemeRefs.Accent, ScalePlusBtn)
Instance.new("UICorner", ScalePlusBtn).CornerRadius = UDim.new(0, 6)

local TopScaleLbl = Instance.new("TextLabel", TopBar)
TopScaleLbl.Size = UDim2.new(0, 44, 0, 26)
TopScaleLbl.Position = UDim2.new(1, -156, 0, 11)
TopScaleLbl.BackgroundTransparency = 1
TopScaleLbl.Text = tostring(getgenv().AndamanConfig.UIScale) .. "%"
TopScaleLbl.TextColor3 = Theme.TextMuted
TopScaleLbl.TextSize = 11
TopScaleLbl.Font = Enum.Font.GothamBold
table.insert(ThemeRefs.TextMuted, TopScaleLbl)

local ScaleMinusBtn = Instance.new("TextButton", TopBar)
ScaleMinusBtn.Size = UDim2.new(0, 26, 0, 26)
ScaleMinusBtn.Position = UDim2.new(1, -184, 0, 11)
ScaleMinusBtn.BackgroundColor3 = Theme.SurfaceAlt
ScaleMinusBtn.Text = "-"
ScaleMinusBtn.TextColor3 = Theme.Accent
ScaleMinusBtn.TextSize = 14
ScaleMinusBtn.Font = Enum.Font.GothamBold
table.insert(ThemeRefs.SurfaceAlt, ScaleMinusBtn)
table.insert(ThemeRefs.Accent, ScaleMinusBtn)
Instance.new("UICorner", ScaleMinusBtn).CornerRadius = UDim.new(0, 6)

local CloseBtn = Instance.new("TextButton", TopBar)
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -38, 0, 10)
CloseBtn.BackgroundColor3 = Theme.SurfaceAlt
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Theme.Text
CloseBtn.TextSize = 13
CloseBtn.Font = Enum.Font.GothamBold
table.insert(ThemeRefs.SurfaceAlt, CloseBtn)
table.insert(ThemeRefs.Text, CloseBtn)
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 6)

local MinBtn = Instance.new("TextButton", TopBar)
MinBtn.Size = UDim2.new(0, 28, 0, 28)
MinBtn.Position = UDim2.new(1, -72, 0, 10)
MinBtn.BackgroundColor3 = Theme.SurfaceAlt
MinBtn.Text = "_"
MinBtn.TextColor3 = Theme.Text
MinBtn.TextSize = 13
MinBtn.Font = Enum.Font.GothamBold
table.insert(ThemeRefs.SurfaceAlt, MinBtn)
table.insert(ThemeRefs.Text, MinBtn)
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 6)

-- แถบเมนูซ้าย
local Sidebar = Instance.new("ScrollingFrame", MainFrame)
Sidebar.Size = UDim2.new(0, 165, 1, -48)
Sidebar.Position = UDim2.new(0, 0, 0, 48)
Sidebar.BackgroundColor3 = Theme.Surface
Sidebar.BackgroundTransparency = 0.25
Sidebar.BorderSizePixel = 0
Sidebar.ScrollBarThickness = 2
Sidebar.CanvasSize = UDim2.new(0, 0, 0, 320)
table.insert(ThemeRefs.Surface, Sidebar)

local SideLayout = Instance.new("UIListLayout", Sidebar)
SideLayout.Padding = UDim.new(0, 5)
SideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
local SidePad = Instance.new("UIPadding", Sidebar)
SidePad.PaddingTop = UDim.new(0, 10)

local ContentArea = Instance.new("Frame", MainFrame)
ContentArea.Size = UDim2.new(1, -180, 1, -62)
ContentArea.Position = UDim2.new(0, 173, 0, 54)
ContentArea.BackgroundTransparency = 1

-- ================= ตัวช่วยสร้างปุ่ม/สวิตช์ =================
local Tabs, TabButtons = {}, {}
local function createTab(name)
    local btn = Instance.new("TextButton", Sidebar)
    btn.Size = UDim2.new(1, -14, 0, 34)
    btn.BackgroundColor3 = Theme.AccentSubtle
    btn.BackgroundTransparency = 1
    btn.Text = "   " .. name
    btn.TextColor3 = Theme.TextMuted
    btn.TextSize = 13
    btn.Font = Enum.Font.GothamSemibold
    btn.TextXAlignment = Enum.TextXAlignment.Left
    table.insert(ThemeRefs.AccentSubtle, btn)
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

    local page = Instance.new("ScrollingFrame", ContentArea)
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.ScrollBarThickness = 4
    page.ScrollBarImageColor3 = Theme.Accent
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.Visible = false

    local layout = Instance.new("UIListLayout", page)
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder

    btn.MouseButton1Click:Connect(function()
        for tName, tPage in pairs(Tabs) do tPage.Visible = (tName == name) end
        for tName, tBtn in pairs(TabButtons) do
            local on = (tName == name)
            tBtn.BackgroundTransparency = on and 0.15 or 1
            tBtn.TextColor3 = on and Theme.Text or Theme.TextMuted
        end
    end)

    Tabs[name] = page
    TabButtons[name] = btn
    return page, btn
end

local function addSection(page, title)
    local lbl = Instance.new("TextLabel", page)
    lbl.Size = UDim2.new(1, -10, 0, 22)
    lbl.BackgroundTransparency = 1
    lbl.Text = "  " .. title
    lbl.TextColor3 = Theme.Accent
    lbl.TextSize = 13
    lbl.Font = Enum.Font.GothamBold
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    table.insert(ThemeRefs.Accent, lbl)
end

local function addToggle(page, text, configKey, callback)
    local row = Instance.new("Frame", page)
    row.Size = UDim2.new(1, -10, 0, 34)
    row.BackgroundColor3 = Theme.Surface
    table.insert(ThemeRefs.Surface, row)
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
    local st = Instance.new("UIStroke", row)
    st.Color = Theme.Border
    st.Thickness = 1
    table.insert(ThemeRefs.Border, st)

    local label = Instance.new("TextLabel", row)
    label.Size = UDim2.new(1, -68, 1, 0)
    label.Position = UDim2.new(0, 12, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Theme.Text
    label.TextSize = 12
    label.Font = Enum.Font.Gotham
    label.TextXAlignment = Enum.TextXAlignment.Left
    table.insert(ThemeRefs.Text, label)

    local state = getgenv().AndamanConfig[configKey] == true
    local btn = Instance.new("TextButton", row)
    btn.Size = UDim2.new(0, 42, 0, 20)
    btn.Position = UDim2.new(1, -52, 0.5, -10)
    btn.BackgroundColor3 = state and Theme.Accent or Theme.SurfaceAlt
    btn.Text = ""
    Instance.new("UICorner", btn).CornerRadius = UDim.new(1, 0)

    local dot = Instance.new("Frame", btn)
    dot.Size = UDim2.new(0, 14, 0, 14)
    dot.Position = state and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)
    dot.BackgroundColor3 = state and Theme.Canvas or Theme.Text
    Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

    table.insert(ThemeRefs.ToggleBtns, { Btn = btn, Dot = dot, Key = configKey })

    btn.MouseButton1Click:Connect(function()
        state = not state
        getgenv().AndamanConfig[configKey] = state
        btn.BackgroundColor3 = state and Theme.Accent or Theme.SurfaceAlt
        dot.BackgroundColor3 = state and Theme.Canvas or Theme.Text
        dot:TweenPosition(state and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7), "Out", "Quad", 0.12, true)
        if callback then callback(state) end
    end)
end

local function addButton(page, text, callback)
    local btn = Instance.new("TextButton", page)
    btn.Size = UDim2.new(1, -10, 0, 34)
    btn.BackgroundColor3 = Theme.AccentSubtle
    btn.Text = text
    btn.TextColor3 = Theme.Text
    btn.TextSize = 12
    btn.Font = Enum.Font.GothamBold
    table.insert(ThemeRefs.AccentSubtle, btn)
    table.insert(ThemeRefs.Text, btn)
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
    local st = Instance.new("UIStroke", btn)
    st.Color = Theme.BorderStrong
    st.Thickness = 1
    table.insert(ThemeRefs.BorderStrong, st)
    btn.MouseButton1Click:Connect(function()
        if callback then callback() end
    end)
    return btn
end

local function addStepper(page, text, configKey, minVal, maxVal, step, suffix, onChange)
    local row = Instance.new("Frame", page)
    row.Size = UDim2.new(1, -10, 0, 34)
    row.BackgroundColor3 = Theme.Surface
    table.insert(ThemeRefs.Surface, row)
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
    local st = Instance.new("UIStroke", row)
    st.Color = Theme.Border
    st.Thickness = 1
    table.insert(ThemeRefs.Border, st)

    local label = Instance.new("TextLabel", row)
    label.Size = UDim2.new(0.58, 0, 1, 0)
    label.Position = UDim2.new(0, 12, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Theme.Text
    label.TextSize = 12
    label.Font = Enum.Font.Gotham
    label.TextXAlignment = Enum.TextXAlignment.Left
    table.insert(ThemeRefs.Text, label)

    local sfx = suffix or ""
    local valLbl = Instance.new("TextLabel", row)
    valLbl.Size = UDim2.new(0, 56, 1, 0)
    valLbl.Position = UDim2.new(1, -92, 0, 0)
    valLbl.BackgroundTransparency = 1
    valLbl.Text = tostring(getgenv().AndamanConfig[configKey]) .. sfx
    valLbl.TextColor3 = Theme.Accent
    valLbl.TextSize = 12
    valLbl.Font = Enum.Font.GothamBold
    table.insert(ThemeRefs.Accent, valLbl)

    local minus = Instance.new("TextButton", row)
    minus.Size = UDim2.new(0, 22, 0, 22)
    minus.Position = UDim2.new(1, -118, 0.5, -11)
    minus.BackgroundColor3 = Theme.SurfaceAlt
    minus.Text = "-"
    minus.TextColor3 = Theme.Text
    minus.Font = Enum.Font.GothamBold
    table.insert(ThemeRefs.SurfaceAlt, minus)
    table.insert(ThemeRefs.Text, minus)
    Instance.new("UICorner", minus).CornerRadius = UDim.new(0, 6)

    local plus = Instance.new("TextButton", row)
    plus.Size = UDim2.new(0, 22, 0, 22)
    plus.Position = UDim2.new(1, -34, 0.5, -11)
    plus.BackgroundColor3 = Theme.SurfaceAlt
    plus.Text = "+"
    plus.TextColor3 = Theme.Text
    plus.Font = Enum.Font.GothamBold
    table.insert(ThemeRefs.SurfaceAlt, plus)
    table.insert(ThemeRefs.Text, plus)
    Instance.new("UICorner", plus).CornerRadius = UDim.new(0, 6)

    local function update(delta)
        local nv = math.clamp(math.floor(((getgenv().AndamanConfig[configKey] + delta) * 100) + 0.5) / 100, minVal, maxVal)
        getgenv().AndamanConfig[configKey] = nv
        valLbl.Text = tostring(nv) .. sfx
        if onChange then onChange(nv) end
    end
    minus.MouseButton1Click:Connect(function() update(-step) end)
    plus.MouseButton1Click:Connect(function() update(step) end)
    return valLbl
end

-- ================= สร้าง 7 แท็บภาษาไทย =================
local FishTab, FishBtn = createTab("ตกปลา")
local RubberTab = createTab("สวนยาง")
local DurianTab = createTab("สวนทุเรียน")
local SailTab = createTab("เดินทาง & เกาะ")
local RewTab = createTab("ของรางวัล")
local AfkTab = createTab("กัน AFK")
local SetTab = createTab("ตั้งค่า")

FishTab.Visible = true
FishBtn.BackgroundTransparency = 0.15
FishBtn.TextColor3 = Theme.Text

-- 1. แท็บตกปลา
addSection(FishTab, "ระบบตกปลาอัตโนมัติ")
addToggle(FishTab, "เล่นมินิเกมอัตโนมัติ (คุมแถบตามปลา)", "AutoMinigame")
addToggle(FishTab, "เหวี่ยงเบ็ด + วัดเบ็ดอัตโนมัติ (ดัก '!')", "AutoCast")
addToggle(FishTab, "สลับทิศทางแถบ (กรณีแถบวิ่งสวนปลา)", "ReverseDir")
addStepper(FishTab, "หน่วงเวลาก่อนเหวี่ยงรอบใหม่ (วิ)", "CastDelay", 0.1, 10, 0.1)
addStepper(FishTab, "ความไวในการวัดเบ็ด (วิ)", "HookReaction", 0.01, 1.0, 0.05)

addSection(FishTab, "การขายปลา")
addToggle(FishTab, "เก็บปลาตำนาน (Legendary) ไม่ขาย", "KeepLegendary")
addButton(FishTab, "ขายปลาทั้งหมดทันที (ยกเว้นตัวติดดาว)", function()
    if ShopAction and FishConfig then
        local toSell = {}
        for _, container in ipairs({player:FindFirstChildOfClass("Backpack"), player.Character}) do
            if container then
                for _, item in ipairs(container:GetChildren()) do
                    local fName = item:GetAttribute("Fish")
                    local uid = item:GetAttribute("Uid")
                    local isStar = item:GetAttribute("Star") == true
                    if typeof(fName) == "string" and typeof(uid) == "number" and FishConfig.Fish[fName] and not isStar then
                        table.insert(toSell, uid)
                    end
                end
            end
        end
        if #toSell > 0 then pcall(function() ShopAction:InvokeServer("Sell", toSell) end) end
    end
end)

-- 2. แท็บสวนยาง
addSection(RubberTab, "งานสวนยาง")
addToggle(RubberTab, "กรีดยางอัตโนมัติ", "AutoTapRubber")
addToggle(RubberTab, "วนรอบต้นยางอัตโนมัติ", "AutoTreeRound")

-- 3. แท็บสวนทุเรียน
addSection(DurianTab, "งานสวนทุเรียน")
addToggle(DurianTab, "เก็บ/ขโมยทุเรียนอัตโนมัติ", "AutoHarvestDurian")
addToggle(DurianTab, "เก็บของที่ตกพื้นอัตโนมัติ", "AutoPickUp")
addToggle(DurianTab, "โหมดปลอดภัย (ระวังเจ้าของสวน/ตำรวจ)", "SafeHarvest")
addToggle(DurianTab, "ขายผลไม้อัตโนมัติเมื่ออยู่ใกล้ร้าน", "AutoSellFruit")

-- 4. แท็บเดินทาง & เกาะ (Dropdown + เรือหลบเกาะ Raycast)
addSection(SailTab, "ตั้งค่าการขับเรือ")
addStepper(SailTab, "ความเร็วขับเรืออัตโนมัติ", "SailSpeed", 20, 150, 10)
addStepper(SailTab, "ระยะจอดห่างเกาะ (studs)", "SailStopDist", 30, 300, 10)

local sailPlaces = {
    { Name = "ท่าเรือ", X = 0, Z = -186 },
    { Name = "แพรับซื้อของทะเล", X = 84, Z = -166 },
    { Name = "ศาลาหอยมุก", X = -76, Z = -138 },
    { Name = "ย่านร้านค้า / ร้านเบ็ด", X = -21, Z = -79 },
    { Name = "อู่เรือ", X = -426, Z = 190 },
    { Name = "ร้านรับซื้อยาง", X = -294, Z = 350 },
    { Name = "เกาะหิน", X = 1400, Z = 60 },
    { Name = "ท่าเรือเก่า", X = 252, Z = 510 },
    { Name = "ปากคลองป่าชายเลน", X = -872, Z = 1078 },
}
local selectedPlace = sailPlaces[1]

addSection(SailTab, "เลือกจุดหมายปลายทาง")

local dropOpen = false
local dropRow = Instance.new("Frame", SailTab)
dropRow.Size = UDim2.new(1, -10, 0, 36)
dropRow.BackgroundColor3 = Theme.Surface
table.insert(ThemeRefs.Surface, dropRow)
Instance.new("UICorner", dropRow).CornerRadius = UDim.new(0, 8)
local dropStroke = Instance.new("UIStroke", dropRow)
dropStroke.Color = Theme.BorderStrong
dropStroke.Thickness = 1
table.insert(ThemeRefs.BorderStrong, dropStroke)

local dropBtn = Instance.new("TextButton", dropRow)
dropBtn.Size = UDim2.new(1, 0, 1, 0)
dropBtn.BackgroundTransparency = 1
dropBtn.Text = "   📍  " .. selectedPlace.Name .. "      ▼"
dropBtn.TextColor3 = Theme.Text
dropBtn.TextSize = 13
dropBtn.Font = Enum.Font.GothamBold
dropBtn.TextXAlignment = Enum.TextXAlignment.Left
table.insert(ThemeRefs.Text, dropBtn)

local dropList = Instance.new("Frame", SailTab)
dropList.Size = UDim2.new(1, -10, 0, 0)
dropList.BackgroundColor3 = Theme.SurfaceAlt
dropList.ClipsDescendants = true
dropList.Visible = false
table.insert(ThemeRefs.SurfaceAlt, dropList)
Instance.new("UICorner", dropList).CornerRadius = UDim.new(0, 8)
local dlStroke = Instance.new("UIStroke", dropList)
dlStroke.Color = Theme.Border
dlStroke.Thickness = 1
table.insert(ThemeRefs.Border, dlStroke)

local dlLayout = Instance.new("UIListLayout", dropList)
dlLayout.Padding = UDim.new(0, 2)
local dlPad = Instance.new("UIPadding", dropList)
dlPad.PaddingTop = UDim.new(0, 4)
dlPad.PaddingBottom = UDim.new(0, 4)
dlPad.PaddingLeft = UDim.new(0, 6)
dlPad.PaddingRight = UDim.new(0, 6)

local function toggleDropdown(forceState)
    if forceState ~= nil then dropOpen = forceState else dropOpen = not dropOpen end
    dropList.Visible = dropOpen
    local targetH = dropOpen and (#sailPlaces * 30 + 10) or 0
    dropList.Size = UDim2.new(1, -10, 0, targetH)
    dropBtn.Text = "   📍  " .. selectedPlace.Name .. (dropOpen and "      ▲" or "      ▼")
end

dropBtn.MouseButton1Click:Connect(function() toggleDropdown() end)

for _, p in ipairs(sailPlaces) do
    local itemBtn = Instance.new("TextButton", dropList)
    itemBtn.Size = UDim2.new(1, 0, 0, 28)
    itemBtn.BackgroundColor3 = Theme.Surface
    itemBtn.BackgroundTransparency = 0.4
    itemBtn.Text = "   " .. p.Name
    itemBtn.TextColor3 = Theme.Text
    itemBtn.TextSize = 12
    itemBtn.Font = Enum.Font.Gotham
    itemBtn.TextXAlignment = Enum.TextXAlignment.Left
    table.insert(ThemeRefs.Surface, itemBtn)
    table.insert(ThemeRefs.Text, itemBtn)
    Instance.new("UICorner", itemBtn).CornerRadius = UDim.new(0, 6)

    itemBtn.MouseButton1Click:Connect(function()
        selectedPlace = p
        toggleDropdown(false)
    end)
end

local function getBoatModel()
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum and hum.SeatPart then
        local model = hum.SeatPart:FindFirstAncestorOfClass("Model")
        if model then return model, hum.SeatPart end
    end
    return nil, nil
end

local function sailToPlace(targetPlace)
    local boat, seat = getBoatModel()
    if not boat or not seat then
        warn("กรุณาขึ้นนั่งขับเรือก่อนกดขับเรือไปเกาะ!")
        return
    end

    getgenv().AndamanConfig.IsSailing = true
    task.spawn(function()
        local rootPart = boat.PrimaryPart or seat
        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Exclude
        rayParams.FilterDescendantsInstances = { boat, player.Character }

        local avoidDir = 0
        while getgenv().AndamanConfig.IsSailing and getgenv().AndamanRunId == currentRunId do
            local curPos = rootPart.Position
            local flatTarget = Vector3.new(targetPlace.X, curPos.Y, targetPlace.Z)
            local toTarget = flatTarget - curPos
            local dist = toTarget.Magnitude

            local stopDist = getgenv().AndamanConfig.SailStopDist or 120
            if dist <= stopDist then
                getgenv().AndamanConfig.IsSailing = false
                break
            end

            local desiredDir = toTarget.Unit
            local checkDist = 55
            local rayOrigin = curPos + Vector3.new(0, 2, 0)

            local hitFront = workspace:Raycast(rayOrigin, desiredDir * checkDist, rayParams)
            local moveDir = desiredDir

            if hitFront then
                local rightDir = CFrame.Angles(0, -math.rad(45), 0):VectorToWorldSpace(desiredDir)
                local leftDir  = CFrame.Angles(0, math.rad(45), 0):VectorToWorldSpace(desiredDir)
                local hitRight = workspace:Raycast(rayOrigin, rightDir * (checkDist + 15), rayParams)
                local hitLeft  = workspace:Raycast(rayOrigin, leftDir * (checkDist + 15), rayParams)

                if not hitRight and hitLeft then
                    avoidDir = 1
                elseif not hitLeft and hitRight then
                    avoidDir = -1
                elseif avoidDir == 0 then
                    avoidDir = 1
                end

                local turnAngle = (avoidDir == 1) and -math.rad(65) or math.rad(65)
                moveDir = CFrame.Angles(0, turnAngle, 0):VectorToWorldSpace(desiredDir)
            else
                avoidDir = 0
            end

            local speed = getgenv().AndamanConfig.SailSpeed or 55
            local dt = task.wait(0.03)
            local step = math.min(dist - stopDist, speed * dt)
            local nextPos = curPos + (moveDir * step)
            local lookCF = CFrame.lookAt(nextPos, nextPos + moveDir)

            boat:PivotTo(lookCF)
        end
    end)
end

local actRow = Instance.new("Frame", SailTab)
actRow.Size = UDim2.new(1, -10, 0, 36)
actRow.BackgroundTransparency = 1

local sailGoBtn = Instance.new("TextButton", actRow)
sailGoBtn.Size = UDim2.new(0.48, 0, 1, 0)
sailGoBtn.BackgroundColor3 = Theme.AccentSubtle
sailGoBtn.Text = "ขับเรือไปจุดที่เลือก"
sailGoBtn.TextColor3 = Theme.Text
sailGoBtn.TextSize = 12
sailGoBtn.Font = Enum.Font.GothamBold
table.insert(ThemeRefs.AccentSubtle, sailGoBtn)
table.insert(ThemeRefs.Text, sailGoBtn)
Instance.new("UICorner", sailGoBtn).CornerRadius = UDim.new(0, 8)
local sgStroke = Instance.new("UIStroke", sailGoBtn)
sgStroke.Color = Theme.BorderStrong
table.insert(ThemeRefs.BorderStrong, sgStroke)

sailGoBtn.MouseButton1Click:Connect(function()
    getgenv().AndamanConfig.IsSailing = false
    task.wait(0.1)
    sailToPlace(selectedPlace)
end)

local tpGoBtn = Instance.new("TextButton", actRow)
tpGoBtn.Size = UDim2.new(0.48, 0, 1, 0)
tpGoBtn.Position = UDim2.new(0.52, 0, 0, 0)
tpGoBtn.BackgroundColor3 = Theme.SurfaceAlt
tpGoBtn.Text = "วาร์ปไปจุดที่เลือก"
tpGoBtn.TextColor3 = Theme.Accent
tpGoBtn.TextSize = 12
tpGoBtn.Font = Enum.Font.GothamBold
table.insert(ThemeRefs.SurfaceAlt, tpGoBtn)
table.insert(ThemeRefs.Accent, tpGoBtn)
Instance.new("UICorner", tpGoBtn).CornerRadius = UDim.new(0, 8)
local tgStroke = Instance.new("UIStroke", tpGoBtn)
tgStroke.Color = Theme.Border
table.insert(ThemeRefs.Border, tgStroke)

tpGoBtn.MouseButton1Click:Connect(function()
    getgenv().AndamanConfig.IsSailing = false
    local char = player.Character
    if char and char:FindFirstChild("HumanoidRootPart") then
        char:PivotTo(CFrame.new(selectedPlace.X, 10, selectedPlace.Z))
    end
end)

addButton(SailTab, "หยุดขับเรือกลางทาง", function()
    getgenv().AndamanConfig.IsSailing = false
end)

-- 5. แท็บของรางวัล
addSection(RewTab, "รับของรางวัลอัตโนมัติ")
addButton(RewTab, "รับของรางวัลทั้งหมดทันที", function() end)
addToggle(RewTab, "รับเควสอัตโนมัติ", "AutoClaimQuests")
addToggle(RewTab, "รับของรายวันอัตโนมัติ", "AutoClaimDaily")
addToggle(RewTab, "รับจดหมายอัตโนมัติ", "AutoClaimMail")

-- 6. แท็บกัน AFK
addSection(AfkTab, "ระบบกัน AFK")
addToggle(AfkTab, "กัน AFK (ไม่โดนเตะเมื่อปล่อยจอ)", "AntiAFK")

-- 7. แท็บตั้งค่า (มีปุ่ม Save / Load Config)
addSection(SetTab, "การแสดงผลและหน้าต่าง (WINDOW)")

local themeIdx = 1
for i, n in ipairs(ThemeOrder) do
    if n == getgenv().AndamanConfig.ThemeName then themeIdx = i break end
end

local themeRow = Instance.new("Frame", SetTab)
themeRow.Size = UDim2.new(1, -10, 0, 34)
themeRow.BackgroundColor3 = Theme.Surface
table.insert(ThemeRefs.Surface, themeRow)
Instance.new("UICorner", themeRow).CornerRadius = UDim.new(0, 8)
local themeStroke = Instance.new("UIStroke", themeRow)
themeStroke.Color = Theme.Border
themeStroke.Thickness = 1
table.insert(ThemeRefs.Border, themeStroke)

local themeLbl = Instance.new("TextLabel", themeRow)
themeLbl.Size = UDim2.new(0.55, 0, 1, 0)
themeLbl.Position = UDim2.new(0, 12, 0, 0)
themeLbl.BackgroundTransparency = 1
themeLbl.Text = "ชุดสีธีม (THEME)"
themeLbl.TextColor3 = Theme.Text
themeLbl.TextSize = 12
themeLbl.Font = Enum.Font.Gotham
themeLbl.TextXAlignment = Enum.TextXAlignment.Left
table.insert(ThemeRefs.Text, themeLbl)

local themeBtn = Instance.new("TextButton", themeRow)
themeBtn.Size = UDim2.new(0, 110, 0, 22)
themeBtn.Position = UDim2.new(1, -120, 0.5, -11)
themeBtn.BackgroundColor3 = Theme.SurfaceAlt
themeBtn.Text = ThemeOrder[themeIdx] .. "  ▼"
themeBtn.TextColor3 = Theme.Accent
themeBtn.TextSize = 11
themeBtn.Font = Enum.Font.GothamBold
table.insert(ThemeRefs.SurfaceAlt, themeBtn)
table.insert(ThemeRefs.Accent, themeBtn)
Instance.new("UICorner", themeBtn).CornerRadius = UDim.new(0, 6)

themeBtn.MouseButton1Click:Connect(function()
    themeIdx = (themeIdx % #ThemeOrder) + 1
    local name = ThemeOrder[themeIdx]
    themeBtn.Text = name .. "  ▼"
    applyTheme(name)
end)

local setScaleLbl = addStepper(SetTab, "ขนาดหน้าต่าง UI (UI SCALE)", "UIScale", 70, 130, 5, "%", function(v)
    uiScaleObj.Scale = v / 100
    TopScaleLbl.Text = tostring(v) .. "%"
end)

local function adjustScaleFromTop(delta)
    local nv = math.clamp(getgenv().AndamanConfig.UIScale + delta, 70, 130)
    getgenv().AndamanConfig.UIScale = nv
    uiScaleObj.Scale = nv / 100
    TopScaleLbl.Text = tostring(nv) .. "%"
    if setScaleLbl then setScaleLbl.Text = tostring(nv) .. "%" end
end
ScaleMinusBtn.MouseButton1Click:Connect(function() adjustScaleFromTop(-5) end)
ScalePlusBtn.MouseButton1Click:Connect(function() adjustScaleFromTop(5) end)

addStepper(SetTab, "ความโปร่งใสกระจก (GLASS)", "GlassTransparency", 0, 70, 5, "%", function(v)
    MainFrame.BackgroundTransparency = v / 100
end)

addToggle(SetTab, "เอฟเฟกต์พาร์ลแลกซ์ 3 มิติ (PARALLAX)", "Parallax")

local isRebinding = false
local keyRow = Instance.new("Frame", SetTab)
keyRow.Size = UDim2.new(1, -10, 0, 34)
keyRow.BackgroundColor3 = Theme.Surface
table.insert(ThemeRefs.Surface, keyRow)
Instance.new("UICorner", keyRow).CornerRadius = UDim.new(0, 8)
local keyStroke = Instance.new("UIStroke", keyRow)
keyStroke.Color = Theme.Border
keyStroke.Thickness = 1
table.insert(ThemeRefs.Border, keyStroke)

local keyLbl = Instance.new("TextLabel", keyRow)
keyLbl.Size = UDim2.new(0.58, 0, 1, 0)
keyLbl.Position = UDim2.new(0, 12, 0, 0)
keyLbl.BackgroundTransparency = 1
keyLbl.Text = "ปุ่มเปิด/ปิดเมนู (TOGGLE KEY)"
keyLbl.TextColor3 = Theme.Text
keyLbl.TextSize = 12
keyLbl.Font = Enum.Font.Gotham
keyLbl.TextXAlignment = Enum.TextXAlignment.Left
table.insert(ThemeRefs.Text, keyLbl)

local keyBtn = Instance.new("TextButton", keyRow)
keyBtn.Size = UDim2.new(0, 110, 0, 22)
keyBtn.Position = UDim2.new(1, -120, 0.5, -11)
keyBtn.BackgroundColor3 = Theme.SurfaceAlt
keyBtn.Text = getgenv().AndamanConfig.ToggleKey.Name
keyBtn.TextColor3 = Theme.Accent
keyBtn.TextSize = 11
keyBtn.Font = Enum.Font.GothamBold
table.insert(ThemeRefs.SurfaceAlt, keyBtn)
table.insert(ThemeRefs.Accent, keyBtn)
Instance.new("UICorner", keyBtn).CornerRadius = UDim.new(0, 6)

keyBtn.MouseButton1Click:Connect(function()
    isRebinding = true
    keyBtn.Text = "กดปุ่มที่ต้องการ..."
end)

-- ส่วนบันทึก / โหลดการตั้งค่า (CONFIG)
addSection(SetTab, "บันทึกการตั้งค่า (CONFIG)")

local saveStatusLbl = Instance.new("TextLabel", SetTab)
saveStatusLbl.Size = UDim2.new(1, -10, 0, 18)
saveStatusLbl.BackgroundTransparency = 1
saveStatusLbl.Text = "  พร้อมใช้งาน • ไฟล์บันทึก: " .. CONFIG_FILE
saveStatusLbl.TextColor3 = Theme.TextMuted
saveStatusLbl.TextSize = 11
saveStatusLbl.Font = Enum.Font.Gotham
saveStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
table.insert(ThemeRefs.TextMuted, saveStatusLbl)

local cfgRow = Instance.new("Frame", SetTab)
cfgRow.Size = UDim2.new(1, -10, 0, 34)
cfgRow.BackgroundTransparency = 1

local saveBtn = Instance.new("TextButton", cfgRow)
saveBtn.Size = UDim2.new(0.48, 0, 1, 0)
saveBtn.BackgroundColor3 = Theme.AccentSubtle
saveBtn.Text = "บันทึกการตั้งค่า (SAVE)"
saveBtn.TextColor3 = Theme.Text
saveBtn.TextSize = 12
saveBtn.Font = Enum.Font.GothamBold
table.insert(ThemeRefs.AccentSubtle, saveBtn)
table.insert(ThemeRefs.Text, saveBtn)
Instance.new("UICorner", saveBtn).CornerRadius = UDim.new(0, 8)
local svStroke = Instance.new("UIStroke", saveBtn)
svStroke.Color = Theme.BorderStrong
table.insert(ThemeRefs.BorderStrong, svStroke)

local loadBtn = Instance.new("TextButton", cfgRow)
loadBtn.Size = UDim2.new(0.48, 0, 1, 0)
loadBtn.Position = UDim2.new(0.52, 0, 0, 0)
loadBtn.BackgroundColor3 = Theme.SurfaceAlt
loadBtn.Text = "โหลดที่เซฟไว้ (LOAD)"
loadBtn.TextColor3 = Theme.Accent
loadBtn.TextSize = 12
loadBtn.Font = Enum.Font.GothamBold
table.insert(ThemeRefs.SurfaceAlt, loadBtn)
table.insert(ThemeRefs.Accent, loadBtn)
Instance.new("UICorner", loadBtn).CornerRadius = UDim.new(0, 8)
local ldStroke = Instance.new("UIStroke", loadBtn)
ldStroke.Color = Theme.Border
table.insert(ThemeRefs.Border, ldStroke)

saveBtn.MouseButton1Click:Connect(function()
    if saveConfig() then
        saveStatusLbl.Text = "  ✓ บันทึกการตั้งค่าเรียบร้อยแล้ว (" .. CONFIG_FILE .. ")"
    else
        saveStatusLbl.Text = "  ✗ ตัวรันนี้ไม่รองรับการเขียนไฟล์ (writefile)"
    end
end)

loadBtn.MouseButton1Click:Connect(function()
    if loadConfig() then
        local cfg = getgenv().AndamanConfig
        applyTheme(cfg.ThemeName)
        uiScaleObj.Scale = cfg.UIScale / 100
        TopScaleLbl.Text = tostring(cfg.UIScale) .. "%"
        if setScaleLbl then setScaleLbl.Text = tostring(cfg.UIScale) .. "%" end
        MainFrame.BackgroundTransparency = cfg.GlassTransparency / 100
        keyBtn.Text = cfg.ToggleKey.Name
        SubTitle.Text = "ภาษาไทยทั้งหมด • กดปุ่ม " .. cfg.ToggleKey.Name .. " เพื่อซ่อน/เปิดหน้าต่าง"
        for i, n in ipairs(ThemeOrder) do
            if n == cfg.ThemeName then themeIdx = i break end
        end
        themeBtn.Text = ThemeOrder[themeIdx] .. "  ▼"
        saveStatusLbl.Text = "  ✓ โหลดการตั้งค่าเรียบร้อยแล้ว"
    else
        saveStatusLbl.Text = "  ✗ ยังไม่มีไฟล์ที่บันทึกไว้"
    end
end)

local function destroyHub()
    getgenv().AndamanRunId = nil
    getgenv().AndamanConfig.IsSailing = false
    ScreenGui:Destroy()
end

local destroyBtn = addButton(SetTab, "ทำลายสคริปต์ (DESTROY UI)", destroyHub)
destroyBtn.TextColor3 = Color3.fromHex("#ff889a")

local isMin = false
MinBtn.MouseButton1Click:Connect(function()
    isMin = not isMin
    Sidebar.Visible = not isMin
    ContentArea.Visible = not isMin
    MainFrame.Size = isMin and UDim2.new(0, 640, 0, 48) or UDim2.new(0, 640, 0, 420)
end)

CloseBtn.MouseButton1Click:Connect(destroyHub)

UserInputService.InputBegan:Connect(function(input, gp)
    if isRebinding and input.UserInputType == Enum.UserInputType.Keyboard then
        isRebinding = false
        getgenv().AndamanConfig.ToggleKey = input.KeyCode
        keyBtn.Text = input.KeyCode.Name
        SubTitle.Text = "ภาษาไทยทั้งหมด • กดปุ่ม " .. input.KeyCode.Name .. " เพื่อซ่อน/เปิดหน้าต่าง"
        return
    end
    if not gp and input.KeyCode == getgenv().AndamanConfig.ToggleKey then
        MainFrame.Visible = not MainFrame.Visible
    end
end)

RunService.RenderStepped:Connect(function()
    if getgenv().AndamanRunId ~= currentRunId or not ScreenGui.Parent then return end
    if getgenv().AndamanConfig.Parallax and MainFrame.Visible then
        local mouse = UserInputService:GetMouseLocation()
        local vp = camera.ViewportSize
        if vp.X > 0 and vp.Y > 0 then
            local dx = ((mouse.X / vp.X) - 0.5) * 14
            local dy = ((mouse.Y / vp.Y) - 0.5) * 10
            MainFrame.Rotation = (dx * 0.08)
            uiScaleObj.Scale = (getgenv().AndamanConfig.UIScale / 100) + ((math.abs(dx) + math.abs(dy)) * 0.0004)
        end
    else
        MainFrame.Rotation = 0
    end
end)

-- ================= ระบบตกปลา V10.3 (CastForward + VirtualInputManager) =================
local function getClickPos()
    local vp = camera.ViewportSize
    return vp.X * 0.75, vp.Y * 0.5
end

local isHolding = false
local function setHold(state)
    if state == isHolding then return end
    isHolding = state
    local x, y = getClickPos()
    VirtualInputManager:SendMouseButtonEvent(x, y, 0, state, game, 1)
end

local function clickOnce()
    local x, y = getClickPos()
    VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
    task.wait(0.05)
    VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
end

local function castForward()
    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root and FishingAction then
        local castPos = root.Position + (root.CFrame.LookVector * 30)
        pcall(function() FishingAction:FireServer("Cast", castPos) end)
    else
        clickOnce()
    end
end

local function getFightUI()
    local oceanFight = playerGui:FindFirstChild("OceanFight")
    local fight = oceanFight and oceanFight:FindFirstChild("Fight")
    if fight and fight.Visible then return fight end
    return nil
end

local lastHook, lastCastTime, isRecasting = 0, 0, false
local function hookOnAlert()
    if getgenv().AndamanRunId ~= currentRunId or not getgenv().AndamanConfig.AutoCast then return end
    if isRecasting or getFightUI() then return end
    if (tick() - lastCastTime) < 3.0 or (tick() - lastHook) < 1.5 then return end

    local oceanAlert = playerGui:FindFirstChild("OceanAlert")
    local fishAlert = oceanAlert and oceanAlert:FindFirstChild("FishAlert")
    if not fishAlert or #fishAlert:GetChildren() == 0 then return end

    lastHook = tick()
    task.wait(getgenv().AndamanConfig.HookReaction)
    clickOnce()
end

task.spawn(function()
    local oceanAlert = playerGui:WaitForChild("OceanAlert", 10)
    if oceanAlert then
        local fishAlert = oceanAlert:WaitForChild("FishAlert", 10)
        if fishAlert then
            fishAlert.ChildAdded:Connect(hookOnAlert)
            fishAlert.DescendantAdded:Connect(hookOnAlert)
        end
    end
end)

local hbConn
hbConn = RunService.Heartbeat:Connect(function()
    if getgenv().AndamanRunId ~= currentRunId or not ScreenGui.Parent then
        setHold(false)
        hbConn:Disconnect()
        return
    end
    if not getgenv().AndamanConfig.AutoMinigame then
        setHold(false)
        return
    end
    local fight = getFightUI()
    if not fight then setHold(false) return end
    local fish = fight:FindFirstChild("Fish", true)
    if not fish or not fish:IsA("GuiObject") then setHold(false) return end
    local track = fish.Parent
    if not track then setHold(false) return end

    local bar = nil
    for _, child in ipairs(track:GetChildren()) do
        if child:IsA("Frame") and child ~= fish and child.Visible then
            if child.AbsoluteSize.X > 15 and child.AbsoluteSize.X < (track.AbsoluteSize.X * 0.9) then
                if not bar or child.AbsoluteSize.Y > bar.AbsoluteSize.Y then bar = child end
            end
        end
    end

    if bar then
        local fishCenter = fish.AbsolutePosition.X + (fish.AbsoluteSize.X / 2)
        local barCenter = bar.AbsolutePosition.X + (bar.AbsoluteSize.X / 2)
        setHold(getgenv().AndamanConfig.ReverseDir and (fishCenter < barCenter) or (fishCenter > barCenter))
    else
        setHold(false)
    end
end)

-- ================= ระบบเหวี่ยงเบ็ดรอบใหม่ (ตกต่อไว + Timeout กันค้าง) =================
task.spawn(function()
    local wasFighting, isWaitingBite = false, false
    local maxWaitTime = 12

    while task.wait(0.05) do
        if getgenv().AndamanRunId ~= currentRunId or not ScreenGui.Parent then break end
        if not getgenv().AndamanConfig.AutoCast then
            wasFighting, isWaitingBite, isRecasting = false, false, false
            continue
        end

        local fight = getFightUI()
        if fight then
            wasFighting, isWaitingBite = true, false
            lastCastTime = tick()
            continue
        end

        if wasFighting then
            wasFighting, isRecasting = false, true
            setHold(false)
            task.wait(getgenv().AndamanConfig.CastDelay or 0.2)
            castForward()
            lastCastTime = tick()
            isRecasting, isWaitingBite = false, true
            continue
        end

        if not isWaitingBite or (tick() - lastCastTime) > maxWaitTime then
            setHold(false)
            castForward()
            lastCastTime = tick()
            isWaitingBite = true
        end
    end
end)

-- ================= ระบบกัน AFK (Anti-AFK) =================
local idleConn
idleConn = player.Idled:Connect(function()
    if getgenv().AndamanRunId ~= currentRunId or not ScreenGui.Parent then
        idleConn:Disconnect()
        return
    end
    if getgenv().AndamanConfig.AntiAFK then
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new(0, 0))
    end
end)

print("อยากเบ็ด (Full + Save/Load Config) Loaded Successfully!")
