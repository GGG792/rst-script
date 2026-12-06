--[[
    服务器信息检测 / 绑定脚本 (GUI 版)
    打开即显示当前服务器的各类信息，带「复制绑定代码」「复制全部报告」按钮。
    纯原生 GUI，不依赖任何外部库，无加载延迟。
]]

print("[ServerDetector] 脚本开始执行")

local Players         = game:GetService("Players")
local HttpService     = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local LocalPlayer     = Players.LocalPlayer

local function safe(fn, default)
    local ok, res = pcall(fn)
    if ok then return res end
    return default
end

-- ===================== 采集信息 =====================
local info = {}
info.PlaceId    = game.PlaceId
info.GameId     = game.GameId
info.JobId      = safe(function() return game.JobId end, "")
info.ServerType = (info.JobId == "" or info.JobId == nil)
    and "私人服务器 / 单人 (可能)" or "公共服务器实例"
info.Name       = LocalPlayer and LocalPlayer.Name or "(无)"
info.DisplayName= LocalPlayer and LocalPlayer.DisplayName or "(无)"
info.UserId     = LocalPlayer and LocalPlayer.UserId or 0
info.AccountAge = safe(function() return LocalPlayer.AccountAge end, -1)
info.PlayerCount= #Players:GetPlayers()
info.Timestamp  = os.date("%Y-%m-%d %H:%M:%S")
info.PlaceName  = safe(function()
    local p = game:GetService("MarketplaceService"):GetProductInfo(info.PlaceId)
    return p and p.Name or "(未知)"
end, "(获取失败)")

local playerList = {}
for _, p in ipairs(Players:GetPlayers()) do
    table.insert(playerList, p.Name .. "(" .. p.UserId .. ")")
end

info.MyInstance = safe(function()
    local a, b, c = TeleportService:GetPlayerPlaceInstanceAsync(info.UserId)
    if tonumber(b) then return { placeId = b, jobId = c } end
    if tonumber(a) then return { placeId = a, jobId = b } end
    return nil
end, nil)

-- ===================== 绑定代码片段 =====================
local jobLiteral = (info.JobId ~= "" and info.JobId ~= nil)
local binding = table.concat({
    "-- ===== 服务器绑定白名单（由检测脚本生成）=====",
    string.format("local ALLOWED_PLACE_IDS = { %d }", info.PlaceId),
    string.format("local ALLOWED_JOB_IDS   = { %s }",
        jobLiteral and ('"' .. info.JobId .. '"') or '"__NO_JOB_ID__"'),
    "",
    "local function isAllowedServer()",
    "    local pid = game.PlaceId",
    "    local jid = tostring(game.JobId or \"\")",
    "    local placeOK = table.find(ALLOWED_PLACE_IDS, pid) ~= nil",
    "    local jobOK   = ALLOWED_JOB_IDS[1] == \"__NO_JOB_ID__\"",
    "                    or table.find(ALLOWED_JOB_IDS, jid) ~= nil",
    "    return placeOK and jobOK",
    "end",
    "if not isAllowedServer() then return end",
}, "\n")

-- 报告全文
local report = table.concat({
    "PlaceId: " .. tostring(info.PlaceId),
    "GameId: " .. tostring(info.GameId),
    "JobId: " .. tostring(info.JobId),
    "服务器类型: " .. info.ServerType,
    "游戏名称: " .. tostring(info.PlaceName),
    "玩家数: " .. info.PlayerCount,
    "当前角色: " .. info.Name .. " (UserId " .. info.UserId .. ")",
    "账号天数: " .. tostring(info.AccountAge),
    "检测时间: " .. info.Timestamp,
    "玩家列表: " .. table.concat(playerList, ", "),
    "我的服务器实例: " .. (info.MyInstance
        and ("PlaceId=" .. tostring(info.MyInstance.placeId) .. " JobId=" .. tostring(info.MyInstance.jobId))
        or "(获取失败)"),
}, "\n")

-- ===================== GUI =====================
-- 父容器多重回退：gethui -> CoreGui -> PlayerGui
local function resolveParent()
    local attempts = {
        function()
            if typeof(gethui) == "function" then
                local g = gethui()
                if g then return g end
            end
        end,
        function()
            local c = game:GetService("CoreGui")
            -- 尝试保护，避免被反作弊清掉
            if typeof(syn) == "table" and typeof(syn.protect_gui) == "function" then
                pcall(syn.protect_gui, c)
            end
            return c
        end,
        function()
            return game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
        end,
    }
    for _, fn in ipairs(attempts) do
        local ok, g = pcall(fn)
        if ok and g then return g end
    end
    return game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
end

local hui = resolveParent()
print("[ServerDetector] GUI 父容器:", tostring(hui))

local screen = Instance.new("ScreenGui")
screen.Name = "ServerDetectorGUI_" .. tostring(math.random(1000, 9999))
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 2147483647
screen.Parent = hui
print("[ServerDetector] ScreenGui 已创建, parent =", tostring(screen.Parent))

local main = Instance.new("Frame", screen)
main.Size = UDim2.new(0, 500, 0, 580)
main.AnchorPoint = Vector2.new(0.5, 0.5)
main.Position = UDim2.new(0.5, 0, 0.5, 0)
main.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
main.BorderSizePixel = 0
local corner = Instance.new("UICorner", main); corner.CornerRadius = UDim.new(0, 12)
Instance.new("UIScale", main) -- 便于移动端缩放

-- 标题栏
local bar = Instance.new("Frame", main)
bar.Size = UDim2.new(1, 0, 0, 48)
bar.BackgroundColor3 = Color3.fromRGB(40, 40, 52)
bar.BorderSizePixel = 0
local barCorner = Instance.new("UICorner", bar); barCorner.CornerRadius = UDim.new(0, 12)
local barCover = Instance.new("Frame", bar)
barCover.Size = UDim2.new(1, 0, 0, 16); barCover.Position = UDim2.new(0, 0, 1, -16)
barCover.BackgroundColor3 = Color3.fromRGB(40, 40, 52); barCover.BorderSizePixel = 0

local title = Instance.new("TextLabel", bar)
title.Size = UDim2.new(1, -40, 1, 0); title.Position = UDim2.new(0, 16, 0, 0)
title.BackgroundTransparency = 1
title.Text = "服务器信息检测 / 绑定"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextSize = 18; title.Font = Enum.Font.GothamBold
title.TextXAlignment = Enum.TextXAlignment.Left

local close = Instance.new("TextButton", bar)
close.Size = UDim2.new(0, 32, 0, 32); close.Position = UDim2.new(1, -40, 0.5, -16)
close.AnchorPoint = Vector2.new(0, 0)
close.Text = "×"; close.TextColor3 = Color3.fromRGB(255, 255, 255)
close.TextSize = 22; close.Font = Enum.Font.GothamBold
close.BackgroundColor3 = Color3.fromRGB(220, 70, 70)
local cc = Instance.new("UICorner", close); cc.CornerRadius = UDim.new(0, 8)
close.MouseButton1Click:Connect(function() screen:Destroy() end)

-- 可拖动
local dragging, dragStart, startPos
bar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = main.Position
    end
end)
bar.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
                                  startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
game:GetService("UserInputService").InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

-- 信息滚动区
local scroll = Instance.new("ScrollingFrame", main)
scroll.Size = UDim2.new(1, -24, 1, -168)
scroll.Position = UDim2.new(0, 12, 0, 56)
scroll.BackgroundColor3 = Color3.fromRGB(34, 34, 44)
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 6
local scrollCorner = Instance.new("UICorner", scroll); scrollCorner.CornerRadius = UDim.new(0, 8)
local layout = Instance.new("UIListLayout", scroll)
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder

local function addRow(key, value, order)
    local row = Instance.new("Frame", scroll)
    row.Size = UDim2.new(1, -12, 0, 30)
    row.BackgroundColor3 = Color3.fromRGB(44, 44, 56)
    row.BorderSizePixel = 0
    row.LayoutOrder = order or 0
    local rc = Instance.new("UICorner", row); rc.CornerRadius = UDim.new(0, 6)
    local k = Instance.new("TextLabel", row)
    k.Size = UDim2.new(0.32, 0, 1, 0); k.Position = UDim2.new(0, 10, 0, 0)
    k.BackgroundTransparency = 1
    k.Text = key; k.TextColor3 = Color3.fromRGB(120, 190, 255)
    k.TextSize = 14; k.Font = Enum.Font.GothamBold
    k.TextXAlignment = Enum.TextXAlignment.Left
    local v = Instance.new("TextLabel", row)
    v.Size = UDim2.new(0.66, -20, 1, 0); v.Position = UDim2.new(0.32, 0, 0, 0)
    v.BackgroundTransparency = 1
    v.Text = tostring(value); v.TextColor3 = Color3.fromRGB(235, 235, 235)
    v.TextSize = 14; v.Font = Enum.Font.Gotham
    v.TextXAlignment = Enum.TextXAlignment.Left
    v.TextTruncate = Enum.TextTruncate.AtEnd
end

addRow("PlaceId", info.PlaceId, 1)
addRow("GameId", info.GameId, 2)
addRow("JobId", info.JobId, 3)
addRow("服务器类型", info.ServerType, 4)
addRow("游戏名称", info.PlaceName, 5)
addRow("玩家数", info.PlayerCount, 6)
addRow("当前角色", info.Name .. " (" .. info.UserId .. ")", 7)
addRow("账号天数", info.AccountAge, 8)
addRow("检测时间", info.Timestamp, 9)
addRow("玩家列表", table.concat(playerList, ", "), 10)
addRow("我的服务器实例", info.MyInstance
    and ("PlaceId=" .. tostring(info.MyInstance.placeId) .. "  JobId=" .. tostring(info.MyInstance.jobId))
    or "(获取失败)", 11)

layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    scroll.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 12)
end)

-- 底部按钮：x 为横向比例，y 为距底部的负偏移
local function makeButton(text, x, y, color, onClick)
    local b = Instance.new("TextButton", main)
    b.Size = UDim2.new(0.46, 0, 0, 40)
    b.Position = UDim2.new(x, 0, 1, y)
    b.BackgroundColor3 = color
    b.Text = text; b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.TextSize = 15; b.Font = Enum.Font.GothamBold
    local bc = Instance.new("UICorner", b); bc.CornerRadius = UDim.new(0, 8)
    b.MouseButton1Click:Connect(function()
        local orig = b.Text
        onClick()
        b.Text = "已复制 ✓"
        task.delay(1.2, function() b.Text = orig end)
    end)
    return b
end

makeButton("复制绑定代码", 0.02, -104, Color3.fromRGB(40, 130, 220), function()
    if typeof(setclipboard) == "function" then pcall(setclipboard, binding) end
end)
makeButton("复制全部报告", 0.52, -104, Color3.fromRGB(90, 90, 110), function()
    if typeof(setclipboard) == "function" then pcall(setclipboard, report) end
end)
makeButton("关闭 GUI", 0.02, -56, Color3.fromRGB(200, 70, 70), function()
    screen:Destroy()
end)
makeButton("刷新", 0.52, -56, Color3.fromRGB(70, 150, 90), function()
    screen:Destroy()
    loadstring(game:HttpGet("https://raw.githubusercontent.com/GGG792/rst-script/main/server_detector_gui.lua"))()
end)

print("[ServerDetector] GUI 构建完成，4 个按钮已就位")

return { info = info, binding = binding, report = report, gui = screen }
