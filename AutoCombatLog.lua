-- ============================================================
-- AutoCombatLog v1.2.0
-- 自动在英雄/史诗团本和史诗钥石地下城中开启战斗日志记录
-- 离开副本时自动关闭，节省磁盘空间
-- 作者：算神 | 游戏版本：12.0.7
-- ============================================================

local ADDON = "AutoCombatLog"
local VERSION = "1.2.0"

-- 创建事件框架
local f = CreateFrame("Frame")

-- 状态：是否在需要记录的副本中
local tracking = false

-- ============================================================
-- 工具函数
-- ============================================================

local function Print(msg)
    print("|cFFFFD700[ACL]|r " .. msg)
end

-- 检查当前是否处于需要自动记录的副本
-- 返回：isTarget, label
local function IsTargetInstance()
    local inInstance, instanceType = IsInInstance()
    if not inInstance then
        return false, nil
    end

    -- 优先检查 M+ (史诗钥石)
    -- C_ChallengeMode.IsChallengeModeActive() 在 M+ 进行中返回 true
    if C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive() then
        return true, "史诗钥石地下城"
    end

    -- 检查团本难度
    if instanceType == "raid" then
        -- GetInstanceInfo() 返回：name, instanceType, difficultyID, difficultyName, ...
        local _, _, difficultyID, difficultyName = GetInstanceInfo()
        if not difficultyID then return false, nil end

        -- WoW 12.0 团本难度 ID:
        -- 1 = 普通 (Normal) → 不记录
        -- 2 = 英雄 (Heroic) → 记录
        -- 3 = 史诗 (Mythic) → 记录
        -- 14 = 普通 (现代团本) → 不记录
        -- 15 = 英雄 (现代团本，Heroic) → 记录
        -- 16 = 史诗 (现代团本，Mythic) → 记录
        -- 17 = 查找组队 (LFR, 现代) → 不记录
        -- 24+ = 史诗弹性 (Mythic Flex, 12.0.7 孢陨幽境新增) → 记录

        -- 已知的难度 ID 精确匹配
        local isHeroic = difficultyID == 2 or difficultyID == 15
        local isMythic = difficultyID == 3 or difficultyID == 16

        -- ID 未命中时，用 difficultyName 字符串兜底
        -- 覆盖暴雪未来新增的难度类型（如 12.0.7 Mythic Flex）
        if not isHeroic and not isMythic then
            local nameLower = (difficultyName or ""):lower()
            -- 匹配中文和英文客户端
            if nameLower:find("史诗") or nameLower:find("mythic") then
                isMythic = true
            elseif nameLower:find("英雄") or nameLower:find("heroic") then
                isHeroic = true
            end
        end

        if isMythic then
            return true, "史诗团本"
        elseif isHeroic then
            return true, "英雄团本"
        end
    end

    return false, nil
end

-- 开启战斗日志
local function StartLogging(label)
    if LoggingCombat() then
        return -- 已经在记录，不重复开启
    end
    LoggingCombat(true)
    tracking = true
    Print("检测到" .. label .. "，已开启战斗日志记录")
end

-- 关闭战斗日志
local function StopLogging()
    if not LoggingCombat() then
        return -- 已经没在记录
    end
    LoggingCombat(false)
    tracking = false
    Print("已关闭战斗日志记录")
end

-- ============================================================
-- 核心检查逻辑
-- ============================================================

local function Check()
    local isTarget, label = IsTargetInstance()

    if isTarget and not tracking then
        StartLogging(label)
    elseif not isTarget and tracking then
        StopLogging()
    end
end

-- ============================================================
-- 斜杠命令 /acl
-- ============================================================

SLASH_AUTOCOMBATLOG1 = "/acl"
SLASH_AUTOCOMBATLOG2 = "/autocombatlog"

SlashCmdList["AUTOCOMBATLOG"] = function(msg)
    msg = (msg or ""):lower():trim()

    if msg == "on" or msg == "start" then
        LoggingCombat(true)
        tracking = false -- 标记为非自动追踪，出本不自动关
        Print("已手动开启战斗日志记录")
    elseif msg == "off" or msg == "stop" then
        LoggingCombat(false)
        tracking = false
        Print("已手动关闭战斗日志记录")
    elseif msg == "status" then
        local logging = LoggingCombat()
        if logging then
            Print("战斗日志：|cFF00FF00记录中|r" .. (tracking and " (自动)" or " (手动)"))
        else
            Print("战斗日志：|cFFFF0000未记录|r")
        end

        -- 显示副本难度信息
        local inInstance, instanceType = IsInInstance()
        if inInstance then
            local name, _, diffID, diffName = GetInstanceInfo()
            Print("当前副本：" .. (name or "未知"))
            Print("副本类型：" .. (instanceType or "未知"))
            if diffID then
                Print("难度：" .. diffID .. " - " .. (diffName or "未知"))
            end
        else
            Print("当前不在副本中")
        end
    else
        Print("v" .. VERSION .. " 命令帮助:")
        Print("  /acl on    - 手动开启日志")
        Print("  /acl off   - 手动关闭日志")
        Print("  /acl status - 查看状态（含难度信息）")
    end
end

-- ============================================================
-- 事件注册
-- ============================================================

f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
f:RegisterEvent("CHALLENGE_MODE_START")
f:RegisterEvent("CHALLENGE_MODE_COMPLETED")

f:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local loaded = ...
        if loaded == ADDON then
            Print("v" .. VERSION .. " 已加载 - /acl 查看帮助")
        end
        return
    end

    -- 所有区域/副本相关事件都触发检查
    Check()
end)
