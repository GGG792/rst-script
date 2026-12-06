--[[
    ============================================================
    服务器信息检测 / 绑定脚本  (Roblox Luau)
    ------------------------------------------------------------
    用途：
      1. 采集当前服务器的各类信息（PlaceId / GameId / JobId 等）
      2. 生成可直接粘贴到脚本里的「服务器绑定」代码片段
      3. 结果打印到控制台，并在支持时复制到剪贴板 / 写入文件

    用法：直接在执行器里运行本脚本，看控制台输出。
    绑定优先级：JobId（精确到某个服务器实例）> PlaceId（精确到某个游戏）
    ============================================================
]]

local Players           = game:GetService("Players")
local HttpService       = game:GetService("HttpService")
local TeleportService   = game:GetService("TeleportService")
local LocalPlayer       = Players.LocalPlayer

-- 安全调用（任何 Roblox API 缺失都不至于让脚本崩掉）
local function safe(fn, default)
    local ok, res = pcall(fn)
    if ok then return res end
    return default
end

local function fmt(k, v)
    return string.format("  %-18s %s", k .. ":", tostring(v))
end

-- ===================== 采集信息 =====================
local info = {}
info.PlaceId   = game.PlaceId
info.GameId    = game.GameId
info.JobId     = safe(function() return game.JobId end, "")
info.ServerType = (info.JobId == "" or info.JobId == nil)
    and "私人服务器 / 单人 (可能)"
    or  "公共服务器实例"

info.Name        = LocalPlayer and LocalPlayer.Name or "(无)"
info.DisplayName = LocalPlayer and LocalPlayer.DisplayName or "(无)"
info.UserId      = LocalPlayer and LocalPlayer.UserId or 0
info.AccountAge  = safe(function() return LocalPlayer.AccountAge end, -1)
info.PlayerCount = #Players:GetPlayers()
info.Timestamp   = os.date("%Y-%m-%d %H:%M:%S")
info.UnixTime    = os.time()

-- 尝试取游戏名称（同步请求，失败不影响主流程）
info.PlaceName = safe(function()
    local MarketplaceService = game:GetService("MarketplaceService")
    local product = MarketplaceService:GetProductInfo(info.PlaceId)
    return product and product.Name or "(未知)"
end, "(获取失败)")

-- 玩家列表
info.PlayerList = {}
for _, p in ipairs(Players:GetPlayers()) do
    table.insert(info.PlayerList, string.format("%s(%d)", p.Name, p.UserId))
end

-- 当前玩家所在服务器实例（可用于「绑定某玩家所在的服务器」）
info.MyInstance = safe(function()
    local a, b, c = TeleportService:GetPlayerPlaceInstanceAsync(info.UserId)
    -- 不同版本返回不同：可能是 (playerId, placeId, jobId) 或 (placeId, jobId, err)
    if tonumber(b) then return { placeId = b, jobId = c } end
    if tonumber(a) then return { placeId = a, jobId = b } end
    return nil
end, nil)

-- 可选：检测出口地区（默认关闭，避免网络延迟）
local DETECT_REGION = false
if DETECT_REGION and typeof(request) == "function" then
    info.Region = safe(function()
        local res = request({ Url = "https://ipapi.co/json/", Method = "GET" })
        if res and res.Body then
            local data = HttpService:JSONDecode(res.Body)
            return tostring(data.country_name) .. " / " .. tostring(data.city)
        end
        return "(未知)"
    end, "(请求失败)")
else
    info.Region = "(未开启)"
end

-- ===================== 生成绑定代码片段 =====================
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
    "-- 不在绑定的服务器里就直接返回，不加载任何功能模块：",
    "if not isAllowedServer() then return end",
}, "\n")

-- ===================== 输出报告 =====================
local report = table.concat({
    "========== 服务器信息检测 ==========",
    fmt("PlaceId",   info.PlaceId),
    fmt("GameId",    info.GameId),
    fmt("JobId",     info.JobId),
    fmt("服务器类型", info.ServerType),
    fmt("游戏名称",   info.PlaceName),
    fmt("玩家数",     info.PlayerCount),
    fmt("出口地区",   info.Region),
    fmt("当前角色",   info.Name),
    fmt("显示名",     info.DisplayName),
    fmt("UserId",     info.UserId),
    fmt("账号天数",   info.AccountAge),
    fmt("检测时间",   info.Timestamp),
    "-----------------------------------",
    "玩家列表: " .. table.concat(info.PlayerList, ", "),
    "-----------------------------------",
    "我的服务器实例: " .. (info.MyInstance
        and ("PlaceId=" .. tostring(info.MyInstance.placeId) .. " JobId=" .. tostring(info.MyInstance.jobId))
        or "(获取失败)"),
    "========== 绑定代码片段 ==========",
    binding,
    "==================================",
}, "\n")

print(report)

-- ===================== 复制到剪贴板 / 写入文件 =====================
if typeof(setclipboard) == "function" then
    pcall(setclipboard, binding)  -- 优先复制「绑定片段」，可直接粘贴
    print("[提示] 绑定代码片段已复制到剪贴板")
end

if typeof(writefile) == "function" then
    pcall(writefile, "ServerDetector_report.txt", report)
    pcall(writefile, "ServerDetector_binding.lua", binding)
    print("[提示] 报告和绑定片段已写入文件")
end

return info
