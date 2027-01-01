-- อยากเบ็ด - Prism 3D Dark Edition (ตัวเต็มล่าสุด: Gradient Stroke + 9-Slice Glow + Dark Glassmorphism + VirtualInputManager ยิงคลิกหลบเมนูขอบขวา + แก้หน้าต่างเลื่อนหนี + เมกาโลดอน + Fast Cast 3 รอบ + โลโก้ลอย P)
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
local SHADOW_ASSET_ID = "rbxassetid://6015897843" -- เปลี่ยนเป็น Asset ID รูปเงา 9-Slice สีขาวของคุณได้
local startTime = tick()

-- ================= ตั้งค่าไอคอน 3D (ใส่ชื่อไฟล์ใน workspace/yakbed_icons/ หรือ rbxassetid:// ได้เลย) =================
local IconAssets = {
    overview   = { file = "studio-chart.png",   fallback = "📊" },
    fish       = { file = "fishing_pole.png",   fallback = "🎣" },
    minigame   = { file = "joystick.png",       fallback = "🕹️" },
    autocast   = { file = "robot.png",          fallback = "🤖" },
    reverse    = { file = "tropical_fish.png",  fallback = "🐠" },
    trophy     = { file = "studio-cup.png",     fallback = "🏆" },
    clock      = { file = "studio-clock.png",   fallback = "⏱️" },
    warning    = { file = "studio-warning.png", fallback = "⚠️" },
    sail       = { file = "anchor.png",         fallback = "⚓" },
    earth      = { file = "studio-earth.png",   fallback = "🌍" },
    rubber     = { file = "studio-tools.png",   fallback = "🛠️" },
    durian     = { file = "gem_stone.png",      fallback = "💎" },
    rewards    = { file = "studio-key.png",     fallback = "🔑" },
    afk        = { file = "studio-ai.png",      fallback = "🧠" },
    settings   = { file = "studio-gear.png",    fallback = "⚙️" },
    logs       = { file = "studio-logs.png",    fallback = "💻" },
}

local function makeIcon(parent, key, size, pos)
    local info = IconAssets[key] or { file = "", fallback = "•" }
    local assetId = nil

    if info.file and info.file ~= "" then
        if info.file:sub(1, 13) == "rbxassetid://" then
            assetId = info.file
        elseif getcustomasset and isfile and isfile("yakbed_icons/" .. info.file) then
            local ok, res = pcall(function() return getcustomasset("yakbed_icons/" .. info.file) end)
            if ok and res then assetId = res end
        end
    end

    if assetId then
        local img = Instance.new("ImageLabel", parent)
        img.Size = size
        img.Position = pos
        img.BackgroundTransparency = 1
        img.Image = assetId
        img.ScaleType = Enum.ScaleType.Fit
        img.ZIndex = parent.ZIndex + 1
        return img
    else
        local lbl = Instance.new("TextLabel", parent)
        lbl.Size = size
        lbl.Position = pos
        lbl.BackgroundTransparency = 1
        lbl.Text = info.fallback
        lbl.TextScaled = true
        lbl.Font = Enum.Font.GothamBold
        lbl.ZIndex = parent.ZIndex + 1
        return lbl
    end
end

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

-- ================= ลบ UI และหยุดลูปเก่าทันที =================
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
                if child:IsA("ScreenGui") and (child.Name == "AndamanHubUI" or child.Name:lower():find("prism")) then
                    pcall(function() child:Destroy() end)
                end
            end
        end
    end
end
cleanupOldUIs()

-- ================= ค่าตั้งต้นระบบ =================
getgenv().AndamanConfig = {
    AutoMinigame = false,
    AutoCast = false,
    ReverseDir = false,
    CastDelay = 0.15,
    HookReaction = 0.05,
    KeepLegendary = true,

    AutoTapRubber = false,
    AutoTreeRound = false,
    AutoHarvestDurian = false,
    AutoPickUp = false,
    SafeHarvest = false,
    AutoSellFruit = false,

    SailSpeed = 55,
    SailStopDist = 120,
    IsSailing = false,

    AutoClaimQuests = false,
    AutoClaimDaily = false,
    AutoClaimMail = false,

    AntiAFK = true,

    ThemeName = "Prism",
    UIScale = 100,
    GlassTransparency = 6,
    Parallax = false,
    ToggleKey = Enum.KeyCode.K,
}

-- ================= ระบบบันทึก / โหลดการตั้งค่า (JSON) =================
local function saveConfig()
    if not writefile then return false end
    local cfg = getgenv().AndamanConfig
    local data = {
        ThemeName = cfg.ThemeName, UIScale = cfg.UIScale,
        GlassTransparency = cfg.GlassTransparency, Parallax = cfg.Parallax,
        ToggleKey = cfg.ToggleKey.Name, ReverseDir = cfg.ReverseDir,
        CastDelay = cfg.CastDelay, HookReaction = cfg.HookReaction,
        KeepLegendary = cfg.KeepLegendary, AntiAFK = cfg.AntiAFK,
        SailSpeed = cfg.SailSpeed, SailStopDist = cfg.SailStopDist,
    }
    local ok = pcall(function() writefile(CONFIG_FILE, HttpService:JSONEncode(data)) end)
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
    if type(data.ToggleKey) == "string" and Enum.KeyCode[data.ToggleKey] then cfg.ToggleKey = Enum.KeyCode[data.ToggleKey] end
    if type(data.ReverseDir) == "boolean" then cfg.ReverseDir = data.ReverseDir end
    if type(data.CastDelay) == "number" then cfg.CastDelay = data.CastDelay end
    if type(data.HookReaction) == "number" then cfg.HookReaction = data.HookReaction end
    if type(data.KeepLegendary) == "boolean" then cfg.KeepLegendary = data.KeepLegendary end
    if type(data.AntiAFK) == "boolean" then cfg.AntiAFK = data.AntiAFK end
    if type(data.SailSpeed) == "number" then cfg.SailSpeed = data.SailSpeed end
    if type(data.SailStopDist) == "number" then cfg.SailStopDist = data.SailStopDist end
    return true
end
loadConfig()

-- ================= ชุดสีธีม (Prism 3D Dark เป็นค่าเริ่มต้น) =================
local Themes = {
    Prism = {
        Canvas       = Color3.fromHex("#090b16"),
        Surface      = Color3.fromHex("#111528"),
        SurfaceAlt   = Color3.fromHex("#19203d"),
        Card         = Color3.fromHex("#141931"),
        Text         = Color3.fromHex("#f5f7ff"),
        TextMuted    = Color3.fromHex("#96a2c7"),
        Border       = Color3.fromHex("#252f59"),
        BorderStrong = Color3.fromHex("#4c5fd5"),
        Accent       = Color3.fromHex("#38b6ff"),
        AccentPink   = Color3.fromHex("#ff5db1"),
        AccentSubtle = Color3.fromHex("#1d2b64"),
        Danger       = Color3.fromHex("#f04766"),
        Success      = Color3.fromHex("#2ee59d"),
    },
    Ice = {
        Canvas       = Color3.fromHex("#02070d"),
        Surface      = Color3.fromHex("#06121e"),
        SurfaceAlt   = Color3.fromHex("#0b2031"),
        Card         = Color3.fromHex("#081726"),
        Text         = Color3.fromHex("#f1fbff"),
        TextMuted    = Color3.fromHex("#b2cfdf"),
        Border       = Color3.fromHex("#154466"),
        BorderStrong = Color3.fromHex("#277aa4"),
        Accent       = Color3.fromHex("#28ddff"),
        AccentPink   = Color3.fromHex("#64b5f6"),
        AccentSubtle = Color3.fromHex("#073652"),
        Danger       = Color3.fromHex("#ff5c77"),
        Success      = Color3.fromHex("#2ee59d"),
    },
    Sakura = {
        Canvas       = Color3.fromHex("#120912"),
        Surface      = Color3.fromHex("#1e101f"),
        SurfaceAlt   = Color3.fromHex("#2e1830"),
        Card         = Color3.fromHex("#241326"),
        Text         = Color3.fromHex("#fff2f8"),
        TextMuted    = Color3.fromHex("#dbb8cb"),
        Border       = Color3.fromHex("#5c2d4a"),
        BorderStrong = Color3.fromHex("#a64e83"),
        Accent       = Color3.fromHex("#ff8ac6"),
        AccentPink   = Color3.fromHex("#ffb3d9"),
        AccentSubtle = Color3.fromHex("#471c36"),
        Danger       = Color3.fromHex("#ff4d6d"),
        Success      = Color3.fromHex("#52e5b4"),
    }
}
local ThemeOrder = { "Prism", "Ice", "Sakura" }
local Theme = Themes[getgenv().AndamanConfig.ThemeName] or Themes.Prism

-- ================= Helper: เงา 9-Slice และขอบเรืองแสง UIGradient =================
local function addShadowGlow(parent, color, transparency, expandPx)
    if SHADOW_ASSET_ID == "" then return nil end
    expandPx = expandPx or 24
    local shadow = Instance.new("ImageLabel")
    shadow.Name = "PrismShadow"
    shadow.Image = SHADOW_ASSET_ID
    shadow.ImageColor3 = color or Color3.fromRGB(0, 0, 0)
    shadow.ImageTransparency = transparency or 0.65
    shadow.BackgroundTransparency = 1
    shadow.ScaleType = Enum.ScaleType.Slice
    shadow.SliceCenter = Rect.new(49, 49, 450, 450)
    shadow.AnchorPoint = Vector2.new(0.5, 0.5)
    shadow.Position = UDim2.fromScale(0.5, 0.5)
    shadow.Size = UDim2.new(1, expandPx, 1, expandPx)
    shadow.ZIndex = math.max(0, parent.ZIndex - 1)
    shadow.Active = false
    shadow.Parent = parent
    return shadow
end

local function applyGradientStroke(guiObj, topColor, midColor, bottomColor, thickness, rot)
    local st = Instance.new("UIStroke")
    st.Thickness = thickness or 1.2
    st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    st.Color = Color3.new(1, 1, 1)
    st.Parent = guiObj

    local grad = Instance.new("UIGradient")
    grad.Rotation = rot or 135
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, topColor),
        ColorSequenceKeypoint.new(0.5, midColor or Theme.Border),
        ColorSequenceKeypoint.new(1, bottomColor or Theme.Border),
    })
    grad.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.15),
        NumberSequenceKeypoint.new(0.5, 0.65),
        NumberSequenceKeypoint.new(1, 0.85),
    })
    grad.Parent = st
    return st, grad
end

-- ================= สร้างหน้าต่างหลัก (ปิด Draggable ทั้งกรอบ กันคลิกพลาดแล้วหน้าต่างเลื่อนหนี) =================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AndamanHubUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() ScreenGui.Parent = (gethui and gethui()) or playerGui end)
if not ScreenGui.Parent then ScreenGui.Parent = playerGui end

local MainFrame = Instance.new("Frame", ScreenGui)
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 780, 0, 480)
MainFrame.Position = UDim2.new(0.5, -390, 0.5, -240)
MainFrame.BackgroundColor3 = Theme.Canvas
MainFrame.BackgroundTransparency = getgenv().AndamanConfig.GlassTransparency / 100
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = false
MainFrame.ZIndex = 2
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 16)

local uiScaleObj = Instance.new("UIScale", MainFrame)
uiScaleObj.Scale = getgenv().AndamanConfig.UIScale / 100

local MainStroke = Instance.new("UIStroke", MainFrame)
MainStroke.Color = Color3.fromRGB(255, 255, 255)
MainStroke.Thickness = 1.6
local MainGrad = Instance.new("UIGradient", MainStroke)
MainGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Theme.Accent),
    ColorSequenceKeypoint.new(0.5, Color3.fromHex("#7c4dff")),
    ColorSequenceKeypoint.new(1, Theme.AccentPink),
})

addShadowGlow(MainFrame, Theme.Accent, 0.72, 42)

-- แถบด้านซ้าย (Sidebar)
local Sidebar = Instance.new("Frame", MainFrame)
Sidebar.Size = UDim2.new(0, 195, 1, 0)
Sidebar.BackgroundColor3 = Theme.Surface
Sidebar.BackgroundTransparency = 0.1
Sidebar.BorderSizePixel = 0
Sidebar.ZIndex = 2
Instance.new("UICorner", Sidebar).CornerRadius = UDim.new(0, 16)

local BrandFrame = Instance.new("Frame", Sidebar)
BrandFrame.Size = UDim2.new(1, -24, 0, 52)
BrandFrame.Position = UDim2.new(0, 12, 0, 12)
BrandFrame.BackgroundTransparency = 1
BrandFrame.ZIndex = 3

local BrandIconBg = Instance.new("Frame", BrandFrame)
BrandIconBg.Size = UDim2.new(0, 38, 0, 38)
BrandIconBg.Position = UDim2.new(0, 0, 0.5, -19)
BrandIconBg.BackgroundColor3 = Theme.AccentSubtle
BrandIconBg.ZIndex = 3
Instance.new("UICorner", BrandIconBg).CornerRadius = UDim.new(0, 10)
applyGradientStroke(BrandIconBg, Theme.Accent, Theme.BorderStrong, Theme.AccentPink, 1.2, 135)
makeIcon(BrandIconBg, "fish", UDim2.new(0, 24, 0, 24), UDim2.new(0.5, -12, 0.5, -12))

local BrandTitle = Instance.new("TextLabel", BrandFrame)
BrandTitle.Size = UDim2.new(1, -48, 0, 20)
BrandTitle.Position = UDim2.new(0, 48, 0, 6)
BrandTitle.BackgroundTransparency = 1
BrandTitle.Text = "อยากเบ็ด"
BrandTitle.TextColor3 = Theme.Text
BrandTitle.TextSize = 16
BrandTitle.Font = Enum.Font.GothamBlack
BrandTitle.TextXAlignment = Enum.TextXAlignment.Left
BrandTitle.ZIndex = 3

local BrandSub = Instance.new("TextLabel", BrandFrame)
BrandSub.Size = UDim2.new(1, -48, 0, 14)
BrandSub.Position = UDim2.new(0, 48, 0, 27)
BrandSub.BackgroundTransparency = 1
BrandSub.Text = "PRISM 3D"
BrandSub.TextColor3 = Theme.Accent
BrandSub.TextSize = 10
BrandSub.Font = Enum.Font.GothamBold
BrandSub.TextXAlignment = Enum.TextXAlignment.Left
BrandSub.ZIndex = 3

local TabList = Instance.new("ScrollingFrame", Sidebar)
TabList.Size = UDim2.new(1, -16, 1, -165)
TabList.Position = UDim2.new(0, 8, 0, 72)
TabList.BackgroundTransparency = 1
TabList.ScrollBarThickness = 2
TabList.AutomaticCanvasSize = Enum.AutomaticSize.Y
TabList.ZIndex = 3
local tlLayout = Instance.new("UIListLayout", TabList)
tlLayout.Padding = UDim.new(0, 4)

local ProfileBox = Instance.new("Frame", Sidebar)
ProfileBox.Size = UDim2.new(1, -20, 0, 48)
ProfileBox.Position = UDim2.new(0, 10, 1, -58)
ProfileBox.BackgroundColor3 = Theme.Card
ProfileBox.BackgroundTransparency = 0.18
ProfileBox.ZIndex = 3
Instance.new("UICorner", ProfileBox).CornerRadius = UDim.new(0, 10)
applyGradientStroke(ProfileBox, Theme.Accent, Theme.Border, Theme.Border, 1, 135)

local AvatarDot = Instance.new("TextLabel", ProfileBox)
AvatarDot.Size = UDim2.new(0, 30, 0, 30)
AvatarDot.Position = UDim2.new(0, 9, 0.5, -15)
AvatarDot.BackgroundColor3 = Theme.AccentSubtle
AvatarDot.Text = string.upper(string.sub(player.Name, 1, 1))
AvatarDot.TextColor3 = Theme.Text
AvatarDot.TextSize = 14
AvatarDot.Font = Enum.Font.GothamBold
AvatarDot.ZIndex = 4
Instance.new("UICorner", AvatarDot).CornerRadius = UDim.new(0, 8)

local UserNameLbl = Instance.new("TextLabel", ProfileBox)
UserNameLbl.Size = UDim2.new(1, -48, 0, 16)
UserNameLbl.Position = UDim2.new(0, 46, 0, 9)
UserNameLbl.BackgroundTransparency = 1
UserNameLbl.Text = player.Name
UserNameLbl.TextColor3 = Theme.Text
UserNameLbl.TextSize = 11
UserNameLbl.Font = Enum.Font.GothamBold
UserNameLbl.TextXAlignment = Enum.TextXAlignment.Left
UserNameLbl.ZIndex = 4

local UserSubLbl = Instance.new("TextLabel", ProfileBox)
UserSubLbl.Size = UDim2.new(1, -48, 0, 14)
UserSubLbl.Position = UDim2.new(0, 46, 0, 25)
UserSubLbl.BackgroundTransparency = 1
UserSubLbl.Text = "Prism 3D Dark"
UserSubLbl.TextColor3 = Theme.TextMuted
UserSubLbl.TextSize = 10
UserSubLbl.Font = Enum.Font.Gotham
UserSubLbl.TextXAlignment = Enum.TextXAlignment.Left
UserSubLbl.ZIndex = 4

-- แถบด้านบนของ Content (ใช้เป็นแถบจับลากหน้าต่างเท่านั้น)
local TopHeader = Instance.new("Frame", MainFrame)
TopHeader.Size = UDim2.new(1, -210, 0, 58)
TopHeader.Position = UDim2.new(0, 202, 0, 6)
TopHeader.BackgroundTransparency = 1
TopHeader.Active = true
TopHeader.ZIndex = 3

local dragging, dragInput, dragStart, startPos
TopHeader.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = MainFrame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

TopHeader.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        local delta = input.Position - dragStart
        local vp = camera.ViewportSize
        local newX = math.clamp(startPos.X.Offset + delta.X, -(vp.X / 2) + 60, (vp.X / 2) - 60)
        local newY = math.clamp(startPos.Y.Offset + delta.Y, -(vp.Y / 2) + 20, (vp.Y / 2) - 60)
        MainFrame.Position = UDim2.new(startPos.X.Scale, newX, startPos.Y.Scale, newY)
    end
end)

local HeaderTitle = Instance.new("TextLabel", TopHeader)
HeaderTitle.Size = UDim2.new(0, 320, 0, 24)
HeaderTitle.Position = UDim2.new(0, 8, 0, 8)
HeaderTitle.BackgroundTransparency = 1
HeaderTitle.Text = "ภาพรวม Overview"
HeaderTitle.TextColor3 = Theme.Text
HeaderTitle.TextSize = 18
HeaderTitle.Font = Enum.Font.GothamBold
HeaderTitle.TextXAlignment = Enum.TextXAlignment.Left
HeaderTitle.ZIndex = 3

local HeaderSub = Instance.new("TextLabel", TopHeader)
HeaderSub.Size = UDim2.new(0, 360, 0, 16)
HeaderSub.Position = UDim2.new(0, 8, 0, 34)
HeaderSub.BackgroundTransparency = 1
HeaderSub.Text = "อยากเบ็ด Prism 3D • ลากแถบบนเพื่อย้าย • กด " .. getgenv().AndamanConfig.ToggleKey.Name .. " เพื่อพับ"
HeaderSub.TextColor3 = Theme.TextMuted
HeaderSub.TextSize = 10
HeaderSub.Font = Enum.Font.Gotham
HeaderSub.TextXAlignment = Enum.TextXAlignment.Left
HeaderSub.ZIndex = 3

local StatusPill = Instance.new("Frame", TopHeader)
StatusPill.Size = UDim2.new(0, 118, 0, 28)
StatusPill.Position = UDim2.new(1, -192, 0.5, -14)
StatusPill.BackgroundColor3 = Theme.Card
StatusPill.BackgroundTransparency = 0.18
StatusPill.ZIndex = 3
Instance.new("UICorner", StatusPill).CornerRadius = UDim.new(1, 0)
local spStroke = Instance.new("UIStroke", StatusPill)
spStroke.Color = Theme.Success
spStroke.Transparency = 0.4

local StatusDot = Instance.new("Frame", StatusPill)
StatusDot.Size = UDim2.new(0, 8, 0, 8)
StatusDot.Position = UDim2.new(0, 12, 0.5, -4)
StatusDot.BackgroundColor3 = Theme.Success
StatusDot.ZIndex = 4
Instance.new("UICorner", StatusDot).CornerRadius = UDim.new(1, 0)

local StatusPillText = Instance.new("TextLabel", StatusPill)
StatusPillText.Size = UDim2.new(1, -28, 1, 0)
StatusPillText.Position = UDim2.new(0, 26, 0, 0)
StatusPillText.BackgroundTransparency = 1
StatusPillText.Text = "พร้อมใช้งาน"
StatusPillText.TextColor3 = Theme.Text
StatusPillText.TextSize = 11
StatusPillText.Font = Enum.Font.GothamBold
StatusPillText.TextXAlignment = Enum.TextXAlignment.Left
StatusPillText.ZIndex = 4

local MinBtn = Instance.new("TextButton", TopHeader)
MinBtn.Size = UDim2.new(0, 28, 0, 28)
MinBtn.Position = UDim2.new(1, -66, 0.5, -14)
MinBtn.BackgroundColor3 = Theme.Card
MinBtn.BackgroundTransparency = 0.18
MinBtn.Text = "−"
MinBtn.TextColor3 = Theme.Text
MinBtn.TextSize = 16
MinBtn.Font = Enum.Font.GothamBold
MinBtn.ZIndex = 3
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(1, 0)
local minSt = Instance.new("UIStroke", MinBtn)
minSt.Color = Theme.Border

local CloseBtn = Instance.new("TextButton", TopHeader)
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -32, 0.5, -14)
CloseBtn.BackgroundColor3 = Theme.Card
CloseBtn.BackgroundTransparency = 0.18
CloseBtn.Text = "×"
CloseBtn.TextColor3 = Theme.Text
CloseBtn.TextSize = 16
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.ZIndex = 3
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(1, 0)
local clSt = Instance.new("UIStroke", CloseBtn)
clSt.Color = Theme.Border

local ContentArea = Instance.new("Frame", MainFrame)
ContentArea.Size = UDim2.new(1, -218, 1, -76)
ContentArea.Position = UDim2.new(0, 208, 0, 66)
ContentArea.BackgroundTransparency = 1
ContentArea.ZIndex = 2

-- ================= ระบบสร้างแท็บ / การ์ด / สวิตช์ =================
local Tabs, TabButtons = {}, {}
local function createTab(name, subName, iconKey)
    local btn = Instance.new("TextButton", TabList)
    btn.Size = UDim2.new(1, 0, 0, 38)
    btn.BackgroundColor3 = Theme.AccentSubtle
    btn.BackgroundTransparency = 1
    btn.Text = ""
    btn.ZIndex = 3
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

    makeIcon(btn, iconKey, UDim2.new(0, 20, 0, 20), UDim2.new(0, 10, 0.5, -10))

    local lbl = Instance.new("TextLabel", btn)
    lbl.Size = UDim2.new(1, -40, 1, 0)
    lbl.Position = UDim2.new(0, 38, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = name
    lbl.TextColor3 = Theme.TextMuted
    lbl.TextSize = 12
    lbl.Font = Enum.Font.GothamBold
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 4

    local page = Instance.new("ScrollingFrame", ContentArea)
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.ScrollBarThickness = 3
    page.ScrollBarImageColor3 = Theme.Accent
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.Visible = false
    page.ZIndex = 2

    local layout = Instance.new("UIListLayout", page)
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder

    btn.MouseButton1Click:Connect(function()
        HeaderTitle.Text = name .. " " .. (subName or "")
        for tName, tPage in pairs(Tabs) do tPage.Visible = (tName == name) end
        for tName, tData in pairs(TabButtons) do
            local on = (tName == name)
            tData.Btn.BackgroundTransparency = on and 0.1 or 1
            tData.Lbl.TextColor3 = on and Theme.Text or Theme.TextMuted
        end
    end)

    Tabs[name] = page
    TabButtons[name] = { Btn = btn, Lbl = lbl }
    return page, btn, lbl
end

local function addCard(parent, height, accentColor)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, -6, 0, height)
    card.BackgroundColor3 = Theme.Card
    card.BackgroundTransparency = 0.18
    card.BorderSizePixel = 0
    card.ZIndex = 2
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 12)

    applyGradientStroke(
        card,
        accentColor or Theme.Accent,
        Theme.Border,
        Color3.fromHex("#1b2242"),
        1.1,
        135
    )
    addShadowGlow(card, accentColor or Color3.new(0, 0, 0), 0.82, 16)
    return card
end

local function addToggle(page, title, desc, iconKey, configKey, callback)
    local row = addCard(page, 50)
    makeIcon(row, iconKey, UDim2.new(0, 26, 0, 26), UDim2.new(0, 12, 0.5, -13))

    local tLbl = Instance.new("TextLabel", row)
    tLbl.Size = UDim2.new(1, -110, 0, 18)
    tLbl.Position = UDim2.new(0, 48, 0, 8)
    tLbl.BackgroundTransparency = 1
    tLbl.Text = title
    tLbl.TextColor3 = Theme.Text
    tLbl.TextSize = 13
    tLbl.Font = Enum.Font.GothamBold
    tLbl.TextXAlignment = Enum.TextXAlignment.Left
    tLbl.ZIndex = 3

    local dLbl = Instance.new("TextLabel", row)
    dLbl.Size = UDim2.new(1, -110, 0, 14)
    dLbl.Position = UDim2.new(0, 48, 0, 27)
    dLbl.BackgroundTransparency = 1
    dLbl.Text = desc
    dLbl.TextColor3 = Theme.TextMuted
    dLbl.TextSize = 10
    dLbl.Font = Enum.Font.Gotham
    dLbl.TextXAlignment = Enum.TextXAlignment.Left
    dLbl.ZIndex = 3

    local state = getgenv().AndamanConfig[configKey] == true
    local btn = Instance.new("TextButton", row)
    btn.Size = UDim2.new(0, 44, 0, 22)
    btn.Position = UDim2.new(1, -56, 0.5, -11)
    btn.BackgroundColor3 = state and Theme.Accent or Theme.SurfaceAlt
    btn.Text = ""
    btn.ZIndex = 3
    Instance.new("UICorner", btn).CornerRadius = UDim.new(1, 0)

    local dot = Instance.new("Frame", btn)
    dot.Size = UDim2.new(0, 16, 0, 16)
    dot.Position = state and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
    dot.BackgroundColor3 = Theme.Text
    dot.ZIndex = 4
    Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

    btn.MouseButton1Click:Connect(function()
        state = not state
        getgenv().AndamanConfig[configKey] = state
        btn.BackgroundColor3 = state and Theme.Accent or Theme.SurfaceAlt
        dot:TweenPosition(state and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8), "Out", "Quad", 0.12, true)
        if callback then callback(state) end
    end)
    return btn, dot
end

local function addButton(page, text, color, callback)
    local btn = Instance.new("TextButton", page)
    btn.Size = UDim2.new(1, -6, 0, 36)
    btn.BackgroundColor3 = color or Theme.AccentSubtle
    btn.BackgroundTransparency = 0.1
    btn.Text = text
    btn.TextColor3 = Theme.Text
    btn.TextSize = 12
    btn.Font = Enum.Font.GothamBold
    btn.AutoButtonColor = true
    btn.ZIndex = 2
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

    local bgGrad = Instance.new("UIGradient", btn)
    bgGrad.Rotation = 90
    bgGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(185, 195, 220)),
    })

    applyGradientStroke(btn, Theme.Accent, Theme.BorderStrong, Theme.Border, 1.1, 120)

    btn.MouseButton1Click:Connect(function() if callback then callback() end end)
    return btn
end

local function addStepper(page, text, configKey, minVal, maxVal, step, suffix, onChange)
    local row = addCard(page, 38)
    local lbl = Instance.new("TextLabel", row)
    lbl.Size = UDim2.new(0.55, 0, 1, 0)
    lbl.Position = UDim2.new(0, 14, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Theme.Text
    lbl.TextSize = 12
    lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 3

    local sfx = suffix or ""
    local valLbl = Instance.new("TextLabel", row)
    valLbl.Size = UDim2.new(0, 56, 1, 0)
    valLbl.Position = UDim2.new(1, -94, 0, 0)
    valLbl.BackgroundTransparency = 1
    valLbl.Text = tostring(getgenv().AndamanConfig[configKey]) .. sfx
    valLbl.TextColor3 = Theme.Accent
    valLbl.TextSize = 12
    valLbl.Font = Enum.Font.GothamBold
    valLbl.ZIndex = 3

    local minus = Instance.new("TextButton", row)
    minus.Size = UDim2.new(0, 24, 0, 24)
    minus.Position = UDim2.new(1, -122, 0.5, -12)
    minus.BackgroundColor3 = Theme.SurfaceAlt
    minus.Text = "-"
    minus.TextColor3 = Theme.Text
    minus.Font = Enum.Font.GothamBold
    minus.ZIndex = 3
    Instance.new("UICorner", minus).CornerRadius = UDim.new(0, 6)

    local plus = Instance.new("TextButton", row)
    plus.Size = UDim2.new(0, 24, 0, 24)
    plus.Position = UDim2.new(1, -34, 0.5, -12)
    plus.BackgroundColor3 = Theme.SurfaceAlt
    plus.Text = "+"
    plus.TextColor3 = Theme.Text
    plus.Font = Enum.Font.GothamBold
    plus.ZIndex = 3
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

-- ================= สร้างทุกแท็บ =================
local DashTab, DashBtn, DashLbl = createTab("ภาพรวม", "Overview", "overview")
local FishTab = createTab("การตกปลา", "Auto Fish", "fish")
local SailTab = createTab("เดินทาง & เกาะ", "Navigation", "sail")
local RubberTab = createTab("สวนยาง", "Rubber", "rubber")
local DurianTab = createTab("สวนทุเรียน", "Durian", "durian")
local RewTab = createTab("ของรางวัล", "Rewards", "rewards")
local AfkTab = createTab("กัน AFK", "Anti-AFK", "afk")
local SetTab = createTab("ตั้งค่า", "Settings", "settings")

DashTab.Visible = true
DashBtn.BackgroundTransparency = 0.1
DashLbl.TextColor3 = Theme.Text

-- ================= 1. หน้าภาพรวม (DASHBOARD) =================
local StatRow = Instance.new("Frame", DashTab)
StatRow.Size = UDim2.new(1, -6, 0, 92)
StatRow.BackgroundTransparency = 1
StatRow.ZIndex = 2

local function createStatCard(posScale, title, initVal, unit, iconKey)
    local c = Instance.new("Frame", StatRow)
    c.Size = UDim2.new(0.32, 0, 1, 0)
    c.Position = UDim2.new(posScale, 0, 0, 0)
    c.BackgroundColor3 = Theme.Card
    c.BackgroundTransparency = 0.18
    c.BorderSizePixel = 0
    c.ZIndex = 2
    Instance.new("UICorner", c).CornerRadius = UDim.new(0, 12)

    applyGradientStroke(c, Theme.Accent, Theme.Border, Theme.Border, 1.15, 135)
    addShadowGlow(c, Theme.Accent, 0.85, 18)

    local tl = Instance.new("TextLabel", c)
    tl.Size = UDim2.new(1, -56, 0, 16)
    tl.Position = UDim2.new(0, 14, 0, 12)
    tl.BackgroundTransparency = 1
    tl.Text = title
    tl.TextColor3 = Theme.TextMuted
    tl.TextSize = 11
    tl.Font = Enum.Font.GothamBold
    tl.TextXAlignment = Enum.TextXAlignment.Left
    tl.ZIndex = 3

    local vl = Instance.new("TextLabel", c)
    vl.Size = UDim2.new(1, -56, 0, 32)
    vl.Position = UDim2.new(0, 14, 0, 34)
    vl.BackgroundTransparency = 1
    vl.Text = initVal
    vl.TextColor3 = Theme.Text
    vl.TextSize = 24
    vl.Font = Enum.Font.GothamBlack
    vl.TextXAlignment = Enum.TextXAlignment.Left
    vl.ZIndex = 3

    local ul = Instance.new("TextLabel", c)
    ul.Size = UDim2.new(1, -24, 0, 14)
    ul.Position = UDim2.new(0, 14, 0, 68)
    ul.BackgroundTransparency = 1
    ul.Text = unit
    ul.TextColor3 = Theme.Accent
    ul.TextSize = 10
    ul.Font = Enum.Font.Gotham
    ul.TextXAlignment = Enum.TextXAlignment.Left
    ul.ZIndex = 3

    makeIcon(c, iconKey, UDim2.new(0, 34, 0, 34), UDim2.new(1, -46, 0.5, -17))
    return vl
end

local CatchCount = 0
local CatchValLbl = createStatCard(0.0,  "ตกปลาได้แล้ว", "0", "รอบในเซสชันนี้", "trophy")
local LiveStateLbl = createStatCard(0.34, "สถานะการทำงาน", "Idle", "คลิกหลบขอบขวา", "autocast")
local TimerValLbl = createStatCard(0.68, "เวลาเปิดสคริปต์", "00:00", "นาที:วินาที", "clock")

local QuickCard = addCard(DashTab, 72, Theme.Danger)
makeIcon(QuickCard, "warning", UDim2.new(0, 30, 0, 30), UDim2.new(0, 14, 0.5, -15))
local qTitle = Instance.new("TextLabel", QuickCard)
qTitle.Size = UDim2.new(0.55, 0, 0, 20)
qTitle.Position = UDim2.new(0, 54, 0, 16)
qTitle.BackgroundTransparency = 1
qTitle.Text = "ควบคุมด่วน (Quick Control)"
qTitle.TextColor3 = Theme.Text
qTitle.TextSize = 13
qTitle.Font = Enum.Font.GothamBold
qTitle.TextXAlignment = Enum.TextXAlignment.Left
qTitle.ZIndex = 3

local qSub = Instance.new("TextLabel", QuickCard)
qSub.Size = UDim2.new(0.55, 0, 0, 16)
qSub.Position = UDim2.new(0, 54, 0, 36)
qSub.BackgroundTransparency = 1
qSub.Text = "หยุดระบบอัตโนมัติทั้งหมดทันทีทุกเมื่อ"
qSub.TextColor3 = Theme.TextMuted
qSub.TextSize = 10
qSub.Font = Enum.Font.Gotham
qSub.TextXAlignment = Enum.TextXAlignment.Left
qSub.ZIndex = 3

local StopAllBtn = Instance.new("TextButton", QuickCard)
StopAllBtn.Size = UDim2.new(0, 150, 0, 36)
StopAllBtn.Position = UDim2.new(1, -166, 0.5, -18)
StopAllBtn.BackgroundColor3 = Theme.Danger
StopAllBtn.Text = "■ หยุดฉุกเฉิน"
StopAllBtn.TextColor3 = Theme.Text
StopAllBtn.TextSize = 12
StopAllBtn.Font = Enum.Font.GothamBold
StopAllBtn.ZIndex = 3
Instance.new("UICorner", StopAllBtn).CornerRadius = UDim.new(0, 10)
StopAllBtn.MouseButton1Click:Connect(function()
    getgenv().AndamanConfig.AutoMinigame = false
    getgenv().AndamanConfig.AutoCast = false
    getgenv().AndamanConfig.IsSailing = false
    LiveStateLbl.Text = "Stopped"
    StatusPillText.Text = "หยุดชั่วคราว"
    StatusDot.BackgroundColor3 = Theme.Danger
end)

-- ================= 2. แท็บการตกปลา =================
addToggle(FishTab, "Auto Minigame", "เล่นมินิเกมตกปลาอัตโนมัติ (ยิงคลิกขอบขวาสุด)", "minigame", "AutoMinigame")
addToggle(FishTab, "Auto Cast & Hook", "เหวี่ยงเบ็ด + ดักวัดเบ็ดเมื่อขึ้น '!' + ยิงซ้ำ 3 รอบ", "autocast", "AutoCast")
addToggle(FishTab, "สลับทิศทางแถบ", "เปิดไว้กรณีแถบวิ่งสวนปลา (Reverse Direction)", "reverse", "ReverseDir")
addStepper(FishTab, "หน่วงเวลาก่อนเหวี่ยงรอบใหม่ (วิ)", "CastDelay", 0.05, 10, 0.05)
addStepper(FishTab, "ความไวในการวัดเบ็ด (วิ)", "HookReaction", 0.01, 1.0, 0.05)
addToggle(FishTab, "เก็บปลาตำนาน (Legendary)", "ไม่ขายปลาหายาก/ติดดาว", "trophy", "KeepLegendary")
addButton(FishTab, "ขายปลาทั้งหมดทันที (ยกเว้นตัวติดดาว)", Theme.AccentSubtle, function()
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

-- ================= 3. แท็บเดินทาง & เกาะ + เมกาโลดอน =================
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
local dropOpen = false
local dropCard = addCard(SailTab, 38)
local dropBtn = Instance.new("TextButton", dropCard)
dropBtn.Size = UDim2.new(1, 0, 1, 0)
dropBtn.BackgroundTransparency = 1
dropBtn.Text = "   📍  " .. selectedPlace.Name .. "      ▼"
dropBtn.TextColor3 = Theme.Text
dropBtn.TextSize = 13
dropBtn.Font = Enum.Font.GothamBold
dropBtn.TextXAlignment = Enum.TextXAlignment.Left
dropBtn.ZIndex = 3

local dropList = Instance.new("Frame", SailTab)
dropList.Size = UDim2.new(1, -6, 0, 0)
dropList.BackgroundColor3 = Theme.SurfaceAlt
dropList.ClipsDescendants = true
dropList.Visible = false
dropList.ZIndex = 4
Instance.new("UICorner", dropList).CornerRadius = UDim.new(0, 10)
Instance.new("UIListLayout", dropList).Padding = UDim.new(0, 2)

local function toggleDropdown(force)
    dropOpen = (force ~= nil) and force or (not dropOpen)
    dropList.Visible = dropOpen
    dropList.Size = UDim2.new(1, -6, 0, dropOpen and (#sailPlaces * 30) or 0)
    dropBtn.Text = "   📍  " .. selectedPlace.Name .. (dropOpen and "      ▲" or "      ▼")
end
dropBtn.MouseButton1Click:Connect(function() toggleDropdown() end)

for _, p in ipairs(sailPlaces) do
    local ib = Instance.new("TextButton", dropList)
    ib.Size = UDim2.new(1, 0, 0, 28)
    ib.BackgroundColor3 = Theme.Card
    ib.Text = "   " .. p.Name
    ib.TextColor3 = Theme.Text
    ib.TextSize = 12
    ib.Font = Enum.Font.Gotham
    ib.TextXAlignment = Enum.TextXAlignment.Left
    ib.ZIndex = 5
    ib.MouseButton1Click:Connect(function() selectedPlace = p toggleDropdown(false) end)
end

local function sailToPlace(targetPlace)
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (hum and hum.SeatPart) then warn("กรุณาขึ้นนั่งขับเรือก่อน!") return end
    local boat = hum.SeatPart:FindFirstAncestorOfClass("Model")
    if not boat then return end
    getgenv().AndamanConfig.IsSailing = true
    task.spawn(function()
        local rootPart = boat.PrimaryPart or hum.SeatPart
        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Exclude
        rayParams.FilterDescendantsInstances = { boat, char }
        local avoidDir = 0
        while getgenv().AndamanConfig.IsSailing and getgenv().AndamanRunId == currentRunId do
            local curPos = rootPart.Position
            local toTarget = Vector3.new(targetPlace.X, curPos.Y, targetPlace.Z) - curPos
            local dist = toTarget.Magnitude
            if dist <= (getgenv().AndamanConfig.SailStopDist or 120) then
                getgenv().AndamanConfig.IsSailing = false
                break
            end
            local desiredDir = toTarget.Unit
            local hitFront = workspace:Raycast(curPos + Vector3.new(0, 2, 0), desiredDir * 55, rayParams)
            local moveDir = desiredDir
            if hitFront then
                local rDir = CFrame.Angles(0, -math.rad(45), 0):VectorToWorldSpace(desiredDir)
                local lDir = CFrame.Angles(0, math.rad(45), 0):VectorToWorldSpace(desiredDir)
                local hR = workspace:Raycast(curPos + Vector3.new(0, 2, 0), rDir * 70, rayParams)
                local hL = workspace:Raycast(curPos + Vector3.new(0, 2, 0), lDir * 70, rayParams)
                if not hR and hL then avoidDir = 1 elseif not hL and hR then avoidDir = -1 elseif avoidDir == 0 then avoidDir = 1 end
                moveDir = CFrame.Angles(0, (avoidDir == 1) and -math.rad(65) or math.rad(65), 0):VectorToWorldSpace(desiredDir)
            else
                avoidDir = 0
            end
            local dt = task.wait(0.03)
            local nextPos = curPos + (moveDir * math.min(dist - (getgenv().AndamanConfig.SailStopDist or 120), (getgenv().AndamanConfig.SailSpeed or 55) * dt))
            boat:PivotTo(CFrame.lookAt(nextPos, nextPos + moveDir))
        end
    end)
end

addButton(SailTab, "ขับเรือไปจุดที่เลือก (หลบเกาะอัตโนมัติ)", Theme.AccentSubtle, function()
    getgenv().AndamanConfig.IsSailing = false
    task.wait(0.1)
    sailToPlace(selectedPlace)
end)
addButton(SailTab, "วาร์ปไปจุดที่เลือก", Theme.SurfaceAlt, function()
    getgenv().AndamanConfig.IsSailing = false
    if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
        player.Character:PivotTo(CFrame.new(selectedPlace.X, 10, selectedPlace.Z))
    end
end)
addButton(SailTab, "หยุดขับเรือกลางทาง", Theme.Danger, function() getgenv().AndamanConfig.IsSailing = false end)

-- ส่วนตรวจจับบอสเมกาโลดอน (Workspace.OceanBoss.Megalodon)
local function getMegalodonPos()
    local bossFolder = workspace:FindFirstChild("OceanBoss")
    local meg = bossFolder and bossFolder:FindFirstChild("Megalodon")
    if meg and meg:IsA("Model") then
        return meg:GetPivot().Position, meg
    end
    return nil, nil
end

local megCard = addCard(SailTab, 40)
local megStatusLbl = Instance.new("TextLabel", megCard)
megStatusLbl.Size = UDim2.new(1, -20, 1, 0)
megStatusLbl.Position = UDim2.new(0, 12, 0, 0)
megStatusLbl.BackgroundTransparency = 1
megStatusLbl.Text = "🦈 เมกาโลดอน: กำลังสแกน..."
megStatusLbl.TextColor3 = Theme.TextMuted
megStatusLbl.TextSize = 12
megStatusLbl.Font = Enum.Font.GothamBold
megStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
megStatusLbl.ZIndex = 3

addButton(SailTab, "ขับเรือไปหาเมกาโลดอน (อัตโนมัติ)", Theme.AccentSubtle, function()
    local pos = getMegalodonPos()
    if not pos then
        warn("🦈 ยังไม่พบเมกาโลดอนในเซิร์ฟเวอร์ตอนนี้")
        return
    end
    getgenv().AndamanConfig.IsSailing = false
    task.wait(0.1)
    sailToPlace({ Name = "Megalodon", X = pos.X, Z = pos.Z })
end)

addButton(SailTab, "วาร์ปไปเหนือจุดเมกาโลดอน", Theme.SurfaceAlt, function()
    local pos = getMegalodonPos()
    if not pos then
        warn("🦈 ยังไม่พบเมกาโลดอนในเซิร์ฟเวอร์ตอนนี้")
        return
    end
    getgenv().AndamanConfig.IsSailing = false
    if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
        player.Character:PivotTo(CFrame.new(pos.X, 15, pos.Z))
    end
end)

task.spawn(function()
    local wasSpawned = false
    while task.wait(1) do
        if getgenv().AndamanRunId ~= currentRunId or not ScreenGui.Parent then break end
        local pos = getMegalodonPos()
        if pos then
            local char = player.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local dist = root and math.floor((Vector3.new(pos.X, root.Position.Y, pos.Z) - root.Position).Magnitude) or 0
            megStatusLbl.Text = string.format("🦈 พบเมกาโลดอนแล้ว! ห่าง %d studs", dist)
            megStatusLbl.TextColor3 = Theme.Success
            if not wasSpawned then
                wasSpawned = true
                warn(string.format("🦈 เมกาโลดอนเกิดแล้ว! พิกัด: %.0f, %.0f, %.0f", pos.X, pos.Y, pos.Z))
            end
        else
            wasSpawned = false
            megStatusLbl.Text = "🦈 เมกาโลดอน: ยังไม่เกิด"
            megStatusLbl.TextColor3 = Theme.TextMuted
        end
    end
end)

-- ================= 4-6. แท็บอื่นๆ =================
addToggle(RubberTab, "กรีดยางอัตโนมัติ", "Auto Tap Rubber", "rubber", "AutoTapRubber")
addToggle(RubberTab, "วนรอบต้นยางอัตโนมัติ", "Auto Tree Round", "rubber", "AutoTreeRound")

addToggle(DurianTab, "เก็บ/ขโมยทุเรียนอัตโนมัติ", "Auto Harvest Durian", "durian", "AutoHarvestDurian")
addToggle(DurianTab, "เก็บของที่ตกพื้นอัตโนมัติ", "Auto Pick Up", "durian", "AutoPickUp")
addToggle(DurianTab, "โหมดปลอดภัย", "ระวังเจ้าของสวน/ตำรวจ", "warning", "SafeHarvest")
addToggle(DurianTab, "ขายผลไม้อัตโนมัติ", "ขายเมื่ออยู่ใกล้ร้าน", "trophy", "AutoSellFruit")

addToggle(RewTab, "รับเควสอัตโนมัติ", "Auto Claim Quests", "rewards", "AutoClaimQuests")
addToggle(RewTab, "รับของรายวันอัตโนมัติ", "Auto Claim Daily", "rewards", "AutoClaimDaily")
addToggle(RewTab, "รับจดหมายอัตโนมัติ", "Auto Claim Mail", "rewards", "AutoClaimMail")

addToggle(AfkTab, "กัน AFK", "ไม่โดนเตะเมื่อปล่อยจอ", "afk", "AntiAFK")

-- ================= 7. แท็บตั้งค่า (Save / Load Config) =================
addStepper(SetTab, "ขนาดหน้าต่าง UI (UI Scale)", "UIScale", 70, 130, 5, "%", function(v)
    uiScaleObj.Scale = v / 100
end)
addStepper(SetTab, "ความโปร่งใสพื้นหลัง (Glass)", "GlassTransparency", 0, 70, 5, "%", function(v)
    MainFrame.BackgroundTransparency = v / 100
end)
addToggle(SetTab, "เอฟเฟกต์พาร์ลแลกซ์ 3 มิติ", "ขยับตามเมาส์เบาๆ", "logs", "Parallax")

local saveStatus = Instance.new("TextLabel", SetTab)
saveStatus.Size = UDim2.new(1, -6, 0, 18)
saveStatus.BackgroundTransparency = 1
saveStatus.Text = "  ไฟล์บันทึก: " .. CONFIG_FILE
saveStatus.TextColor3 = Theme.TextMuted
saveStatus.TextSize = 11
saveStatus.Font = Enum.Font.Gotham
saveStatus.TextXAlignment = Enum.TextXAlignment.Left

addButton(SetTab, "บันทึกการตั้งค่า (SAVE CONFIG)", Theme.AccentSubtle, function()
    saveStatus.Text = saveConfig() and "  ✓ บันทึกสำเร็จแล้ว (" .. CONFIG_FILE .. ")" or "  ✗ ไม่รองรับการเขียนไฟล์"
end)
addButton(SetTab, "รีเซ็ตตำแหน่งหน้าต่างกลับกลางจอ", Theme.SurfaceAlt, function()
    MainFrame.Position = UDim2.new(0.5, -390, 0.5, -240)
end)
addButton(SetTab, "ทำลายสคริปต์ (DESTROY UI)", Theme.Danger, function()
    getgenv().AndamanRunId = nil
    getgenv().AndamanConfig.IsSailing = false
    ScreenGui:Destroy()
end)

-- ================= ปุ่มโลโก้ลอยตัว "P" (Prism Neon Ring) =================
local FloatBtn = Instance.new("TextButton", ScreenGui)
FloatBtn.Size = UDim2.new(0, 58, 0, 58)
FloatBtn.Position = UDim2.new(0, 24, 0.5, -29)
FloatBtn.BackgroundColor3 = Color3.fromHex("#090b16")
FloatBtn.Text = ""
FloatBtn.Active = true
FloatBtn.Draggable = true
FloatBtn.Visible = false
FloatBtn.ZIndex = 3
Instance.new("UICorner", FloatBtn).CornerRadius = UDim.new(1, 0)
addShadowGlow(FloatBtn, Theme.Accent, 0.65, 22)

local FloatStroke = Instance.new("UIStroke", FloatBtn)
FloatStroke.Thickness = 2.4
FloatStroke.Color = Color3.fromRGB(255, 255, 255)
local FloatGrad = Instance.new("UIGradient", FloatStroke)
FloatGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Theme.Accent),
    ColorSequenceKeypoint.new(0.5, Theme.AccentPink),
    ColorSequenceKeypoint.new(1, Theme.Accent),
})

local OrbitHolder = Instance.new("Frame", FloatBtn)
OrbitHolder.Size = UDim2.new(1, 0, 1, 0)
OrbitHolder.BackgroundTransparency = 1
OrbitHolder.ZIndex = 4
local GlowDot = Instance.new("Frame", OrbitHolder)
GlowDot.Size = UDim2.new(0, 7, 0, 7)
GlowDot.Position = UDim2.new(0.5, -3.5, 0, -3.5)
GlowDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
GlowDot.ZIndex = 4
Instance.new("UICorner", GlowDot).CornerRadius = UDim.new(1, 0)

local LogoText = Instance.new("TextLabel", FloatBtn)
LogoText.Size = UDim2.new(1, 0, 1, 0)
LogoText.BackgroundTransparency = 1
LogoText.Text = "P"
LogoText.TextColor3 = Theme.Text
LogoText.TextSize = 26
LogoText.Font = Enum.Font.GothamBlack
LogoText.ZIndex = 4

local function setMenuVisible(show)
    MainFrame.Visible = show
    FloatBtn.Visible = not show
end
FloatBtn.MouseButton1Click:Connect(function() setMenuVisible(true) end)
MinBtn.MouseButton1Click:Connect(function() setMenuVisible(false) end)
CloseBtn.MouseButton1Click:Connect(function()
    getgenv().AndamanRunId = nil
    getgenv().AndamanConfig.IsSailing = false
    ScreenGui:Destroy()
end)

UserInputService.InputBegan:Connect(function(input, gp)
    if not gp and input.KeyCode == getgenv().AndamanConfig.ToggleKey then
        setMenuVisible(not MainFrame.Visible)
    end
end)

RunService.RenderStepped:Connect(function(dt)
    if getgenv().AndamanRunId ~= currentRunId or not ScreenGui.Parent then return end
    local elapsed = math.floor(tick() - startTime)
    TimerValLbl.Text = string.format("%02d:%02d", math.floor(elapsed / 60), elapsed % 60)
    if FloatBtn.Visible then
        OrbitHolder.Rotation = (OrbitHolder.Rotation + (dt * 80)) % 360
        FloatGrad.Rotation = (FloatGrad.Rotation + (dt * 60)) % 360
    end
end)

-- ================= ระบบตกปลา (VirtualInputManager ยิงคลิกหลบเมนูไปขอบขวาสุด + Fast Cast 3 รอบ) =================
local function getClickPos()
    local vp = camera.ViewportSize
    return vp.X - 10, vp.Y * 0.5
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
        pcall(function() FishingAction:FireServer("Cast", root.Position + (root.CFrame.LookVector * 30)) end)
    else
        clickOnce()
    end
end

local function getFightUI()
    local of = playerGui:FindFirstChild("OceanFight")
    local f = of and of:FindFirstChild("Fight")
    return (f and f.Visible) and f or nil
end

local lastHook, lastCastTime, isRecasting = 0, 0, false
local function hookOnAlert()
    if getgenv().AndamanRunId ~= currentRunId or not getgenv().AndamanConfig.AutoCast or isRecasting or getFightUI() then return end
    if (tick() - lastCastTime) < 3.0 or (tick() - lastHook) < 1.5 then return end
    local oa = playerGui:FindFirstChild("OceanAlert")
    local fa = oa and oa:FindFirstChild("FishAlert")
    if not fa or #fa:GetChildren() == 0 then return end
    lastHook = tick()
    task.wait(getgenv().AndamanConfig.HookReaction)
    clickOnce()
end

task.spawn(function()
    local oa = playerGui:WaitForChild("OceanAlert", 10)
    if oa then
        local fa = oa:WaitForChild("FishAlert", 10)
        if fa then fa.ChildAdded:Connect(hookOnAlert) fa.DescendantAdded:Connect(hookOnAlert) end
    end
end)

local hbConn
hbConn = RunService.Heartbeat:Connect(function()
    if getgenv().AndamanRunId ~= currentRunId or not ScreenGui.Parent then setHold(false) hbConn:Disconnect() return end
    if not getgenv().AndamanConfig.AutoMinigame then setHold(false) return end
    local fight = getFightUI()
    if not fight then setHold(false) return end
    LiveStateLbl.Text = "Fighting"
    StatusPillText.Text = "กำลังดึงปลา"
    StatusDot.BackgroundColor3 = Theme.Accent

    local fish = fight:FindFirstChild("Fish", true)
    if not fish or not fish:IsA("GuiObject") then setHold(false) return end
    local track = fish.Parent
    local bar = nil
    for _, child in ipairs(track:GetChildren()) do
        if child:IsA("Frame") and child ~= fish and child.Visible and child.AbsoluteSize.X > 15 and child.AbsoluteSize.X < (track.AbsoluteSize.X * 0.9) then
            if not bar or child.AbsoluteSize.Y > bar.AbsoluteSize.Y then bar = child end
        end
    end
    if bar then
        local fC = fish.AbsolutePosition.X + (fish.AbsoluteSize.X / 2)
        local bC = bar.AbsolutePosition.X + (bar.AbsoluteSize.X / 2)
        setHold(getgenv().AndamanConfig.ReverseDir and (fC < bC) or (fC > bC))
    else
        setHold(false)
    end
end)

task.spawn(function()
    local wasFighting, isWaitingBite = false, false
    local maxWaitTime = 4.0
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
            CatchCount = CatchCount + 1
            CatchValLbl.Text = tostring(CatchCount)
            LiveStateLbl.Text = "Recasting"
            setHold(false)
            task.wait(getgenv().AndamanConfig.CastDelay or 0.15)
            for _ = 1, 3 do
                if getFightUI() or not getgenv().AndamanConfig.AutoCast then break end
                castForward()
                task.wait(0.25)
            end
            lastCastTime = tick()
            isRecasting, isWaitingBite = false, true
            continue
        end
        if not isWaitingBite or (tick() - lastCastTime) > maxWaitTime then
            LiveStateLbl.Text = "Waiting"
            StatusPillText.Text = "กำลังทำงาน"
            StatusDot.BackgroundColor3 = Theme.Success
            setHold(false)
            castForward()
            lastCastTime = tick()
            isWaitingBite = true
        end
    end
end)

local idleConn
idleConn = player.Idled:Connect(function()
    if getgenv().AndamanRunId ~= currentRunId or not ScreenGui.Parent then idleConn:Disconnect() return end
    if getgenv().AndamanConfig.AntiAFK then
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new(0, 0))
    end
end)

print("อยากเบ็ด Prism 3D Dark (Final + Gradient Stroke + 9-Slice Glow + Right-Edge Click + No Drift + Megalodon) Loaded Successfully!")
