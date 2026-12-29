--[[
	不要停止助手 2.0.0 · 在线版
	针对游戏：《不要停止。》（Do Not Stop.，作者 make sure to drive fast）
	PlaceId 116779912472448 / UniverseId 10772946647
	执行器：安卓 Delta（忍者）
	界面：WindUI v1.6.66  https://github.com/Footagesus/WindUI  （MIT，作者 Footagesus）

	这一版启动时要去网上拉 WindUI（约 1.3 MB），拉下来会缓存在执行器的 workspace 里，
	下次断网也能直接读缓存。v1.3 起只发在线版，不再发离线版。
]]

--------------------------------------------------------------------------------
-- 拉 WindUI
--------------------------------------------------------------------------------
-- 1.6.66 的 dist 在 Delta 这类执行器里会一口气对 raw.githubusercontent.com 发 6 个图标包请求，
-- 国内基本拉不动，而且那一步没有 pcall，失败就把整个 WindUI 带崩。
-- 其实 dist 里已经把 6 套图标表编进去了（a.b 到 a.g），把 IsExploit() 的返回值改成 false，
-- 它就会读内置的那份，一个网络请求都不会发。
local function dnsHttpGet(url)
	-- 兼容链：syn.request → http.request → http_request → request → game:HttpGet
	local req = (syn and syn.request) or (http and http.request) or http_request or request
	if type(req) == "function" then
		local ok, res = pcall(req, { Url = url, Method = "GET" })
		if ok and type(res) == "table" and type(res.Body) == "string" and #res.Body > 1000 then
			local code = tonumber(res.StatusCode) or 200
			if code >= 200 and code < 300 then
				return res.Body
			end
		end
	end
	local ok2, body = pcall(function()
		return game:HttpGet(url)
	end)
	if ok2 and type(body) == "string" and #body > 1000 then
		return body
	end
	return nil
end

local function dnsPatchWindUI(src)
	local out, n = string.gsub(src, "return request and true or false", "return false", 1)
	return out, n
end

local WINDUI_URLS = {
	"https://cdn.jsdelivr.net/gh/Footagesus/WindUI@main/dist/main.lua",
	"https://gcore.jsdelivr.net/gh/Footagesus/WindUI@main/dist/main.lua",
	"https://fastly.jsdelivr.net/gh/Footagesus/WindUI@main/dist/main.lua",
	"https://gh-proxy.com/https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
	"https://ghproxy.net/https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
	"https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
}

local DNS_CACHE = "Donotstop_WindUI_1666.lua"

local function buildWindUI(src)
	if type(src) ~= "string" or #src < 200000 then
		return nil, "没下载完整"
	end
	local patched = dnsPatchWindUI(src)
	local fn, err = loadstring(patched, "WindUI")
	if not fn then
		return nil, tostring(err)
	end
	local ok, res = pcall(fn)
	if ok and type(res) == "table" and type(res.CreateWindow) == "function" then
		return res
	end
	return nil, tostring(res)
end

local WindUI
local winduiFrom = ""

-- 0) 先读上次的缓存
if type(isfile) == "function" and type(readfile) == "function" and isfile(DNS_CACHE) then
	local ok, cached = pcall(readfile, DNS_CACHE)
	if ok then
		local res = buildWindUI(cached)
		if res then
			WindUI = res
			winduiFrom = "本地缓存"
		end
	end
end

-- 1) 按顺序试镜像
if not WindUI then
	local errors = {}
	for i = 1, #WINDUI_URLS do
		local url = WINDUI_URLS[i]
		local body = dnsHttpGet(url)
		if body then
			local res, err = buildWindUI(body)
			if res then
				WindUI = res
				winduiFrom = url
				if type(writefile) == "function" then
					pcall(writefile, DNS_CACHE, dnsPatchWindUI(body))
				end
				break
			else
				errors[#errors + 1] = url .. " → " .. tostring(err)
			end
		else
			errors[#errors + 1] = url .. " → 没响应"
		end
		task.wait(0.2)
	end
	if not WindUI then
		error("WindUI 没加载上。镜像和本地缓存都不行，多半是网断了或者全被墙了。\n" .. table.concat(errors, "\n"), 0)
	end
end

print("[不要停止助手] WindUI 已加载，来源：" .. winduiFrom)

--[[
	不要停止助手 1.9.6
	针对游戏：《不要停止。》（Do Not Stop.，作者 make sure to drive fast）
	PlaceId 116779912472448（官方页）/ 107530102033104（真机实测）/ UniverseId 10772946647
	执行器：安卓 Delta（忍者）
	界面：WindUI v1.6.66  https://github.com/Footagesus/WindUI  （MIT，作者 Footagesus）

	这个脚本做这些事，全在本机，你开了开关才动：
	  1. 读路线（RoadPath）和车辆控制器（CarController / CarInput），
	     自动开车沿路线走，过弯会收油，卡住了会想办法挪回路上；
	  2. 接管油门（自动油门），把车速压在上限以下，或者给引擎加力；
	  3. 只给会跟你互动的怪（Runner / Knocker / Intruder / Crawler / Listener / MusicBox）和路障贴标记：
	     描边（Highlight 轮廓）+ 半透明名字，一次最多贴 28 个；
	  4. 去雾 / 提亮，被游戏改回原值就再写回去；
	  5. 车穿墙：车壳子和车上零件关掉碰撞，能穿过其他东西；只在车沉到路面 1 格以下时每帧轻托一把，防掉穿；
	  6. 预装功能：先写进脚本，进游戏检测到能用才显示。自动指挥转弯、自动关窗板、
	     自动照后座怪、自动音乐盒、自动听令减速、自动开车门、自动重试、过弯手刹、怪近加力；
	  7. 诊断页把拿到的模块、字段、对象名、远程、预装功能检测结果都列出来，对不上时把报告发回来。
	  8. 边跑边转（视觉转圈，视角和车头朝向不跟着转）、飞天自动航行、卡住怪物、
	     不触发其他怪、一键撞碎、保存 / 读取配置、到终点自动停、终点高亮、
	     车前方黄线黄点、总览「一键开启自动航行」。
	  9. v1.3 真机修复：不再模拟任何键盘 / 鼠标按键（改用游戏自己的 TurnCall / Crank /
	      Glovebox 远程和按钮 click 信号），避免手机键鼠和触控来回切；删除「事件自动换模式」。
	  10. v1.4 真机第二轮：输入接管重新写走线（曲率预瞄、横向 + 航向误差、入弯降速、不硬写 CFrame），
	      新加「过弯漂移」（走 CarInput 手刹 + 方向 + 油门，用游戏自带 DriftAssist 参数）；
	      视觉转圈改 Motor6D.Transform / Weld C0，不再每帧写零件 CFrame；飞天改锚定底盘飞并写诊断；
	      全图超远扫描怪物 + HUD 方位；卡怪排除自己、不再乱改自己 Runs 属性；撞碎范围 300 格、重试机制；
	      车穿墙周期复核 + 离路托底；修诊断 UI 不刷新和预装检测全没检测到；PlaceId 白名单。
	      11. v1.9.0 合并三家公开脚本里更好的做法：
	          - 五维调校（动力 / 极速 / 抓地 / 刹车 / 转向 + 9 档预设，改 CarTune 的 Tune）：来自 GitHub myheisenberg/Do-Not-Stop 的 clean_main.luau；
	          - 自动冲线（终点前 N 米按路网高速滑行过线，不用 CFrame 瞬移）：同上，另对应 B 站「Route1610 v99 Toolkit」里的「自动冲线」「终点传送距离（米）」；
	          - 听令减速改成「屏幕真出现听令文字才刹」：来源同上 + GitCode donststopniggstupid.luau 的警告文字扫描；
	          - 预装功能加协议化分支：门怪 QTE（DoorHold / DoorKey）、拍窗怪（Knocker 属性 → Crank 状态）、后座怪（Intruder 属性 → Flashlight + FlashAim）、音乐盒（MusicBox 属性 → MusicWind 点按）；来自 clean_main.luau；
	          - 结算 / 奖励被动记录（Rewards、RunEvent、State 变化，只读）：来自 clean_main.luau；
	          - 换地图自动重读路网（地图指纹连续两拍一样才重读）：来自 donststopniggstupid.luau；
	          - 左下角进度 / 速度悬浮窗（“已停止 · 进度: 0.0% | 速度: 0”）：对应 B 站视频菜单里的「显示左下角悬浮窗」；
	          - 直道最高速度滑条上限 500 → 1000，新加「弯道最高速度」（默认 200）：对应 B 站视频的「极速调参」；
	          - 车头路线可画长度上限 400 → 1200 格。
	        三家脚本都没做、或本脚本已经更好的（夜视 / 清雾、自动驾驶走线、ESP 等）没有照搬。
	        12. v1.9.1：去掉兑换码整套（兑换码页、8 个码的列表、自动发送远程、复制按钮、诊断里的
	        兑换码行、关于页里的说明）。脚本里不再有任何兑换码相关的代码和文字。
	        13. v1.9.2：修「边跑边转」开着不转——老版把接在 Chassis 上的 Motor6D / Weld 全当危险跳过了，
	        真车上等于一条能用都没有；现在接底盘的关节照样转（Motor6D.Transform / Weld.C0），
	        多认 WeldConstraint（临时关掉它、建一条本地 Weld 来转，停下拆掉原样恢复），
	        一个关节都没有就退到直接写外观件 CFrame（RenderStep 最后改，盖住游戏摆的位置）；
	        Sp.tick 改到 DriveTick 每拍都调，不开自动开车、手动开也转。
	        到终点停下后调一次 CarController.reset() 把车放回路上（只一次）；到终点自动停每次启动默认开。
	        14. v1.9.3：删掉「等倒计时 GO 再起步」整套（开关、存档字段 waitCountdown、倒计时文字扫描、
	        待命等 GO 的那段逻辑）。自动开车 / 一键航行点了就立刻开；到终点停并 reset 之后，
	        下一局开始（车回到起点，或 runState 不再是终点）就自动再开。
	        15. v1.9.4：修「车穿墙」开着时车一抖一抖、加速很慢、手刹漂不了、转弯难：
	        老版每 0.2 秒就把车的竖直速度硬拧到「路面高度 + 3」，车一直在 5 Hz 上浮下沉，
	        还被顶得比游戏自己的悬挂高，车轮离地就没抓地。现在贴地改成每帧看一次，
	        只在车比路面低 1 格以上（真在往下掉）时才往上托一把，只托不压；车在路面上时
	        不碰速度，加速 / 转向 / 手刹都交回游戏自己的物理。诊断加「穿墙内部」一行。
	        16. v1.9.5：卡怪加「每帧按回原处」（RenderStep 锁 CFrame，不再放隐形笼子）；删掉「怪离得近
	        就弹提醒」和「右上角距离窗」两套（开关、配置字段、UI、诊断里的字一起删）；怪只认会跟玩家
	        互动 / 跳杀的 Runner / Knocker / Intruder / Crawler / Listener / MusicBox（Scarecrow、
	        Watcher、Hiker、RunnerVoice 不再标）；怪和路障加「描边」开关；名字字体调小、名字和名字
	        描边都半透明；路障也半透明，并且认 Roadblocks / Sawhorse / Planks / Jumps 这些文件夹，
	        路障标记变多；标记数封顶 28 个（Roblox 同时只画 31 个 Highlight）。
	        17. v1.9.6：「动态追踪（猜）」默认改成关。它不看名字、只看会不会动，跟「只贴会互动的怪」
	        冲突；要猜疑似怪还能在「怪和路障」页手动打开。
	        18. v1.9.7：卡住怪物停用（开关从界面拿掉，WishTick 不再调 stuckTick）。真机看下来：
	        模型确实被钉住了（怪扑过来时屏幕上没有模型），可照样判 Caught——抓人看的是车速和
	        服务器上的 Runs 状态（RunnerS / State），不是怪模型站在哪；本机 PivotTo 只改你自己
	        屏幕上的模型，服务器不认。能防被抓的只有别停（自动开车 / 自动油门）。代码留着不跑，
	        配置字段留兼容旧配置。
	        19. v2.0.0：自动开车整条重写（1.9 那套 nav / Dr / Round 全拆）。底子换成 ScriptBlox 上 KeDa8 的
	        「Open source auto drive」：看前视点夹角控方向、按曲率算这一弯允许多快、侧向避障射线、
	        翻了摆正、卡住推一把（推 5 次还不行 CarController.reset()）。输入接管 / 物理接管两种输出
	        共用一份速度规划；定时通关算速度的函数被 1.9.3 删掉过（开着就报错）已补回。

	它不改服务器上的东西：Credits（CR）、结算、抓没被抓，都是服务器的判断。
	官方简介里没有写反作弊的警告；Roblox 平台规则写明第三方外挂属于违规，
	可能被临时中止乃至永久封号，自己掂量着用。
]]

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- 可选服务：拿不到不算错
local function svc(name)
	local ok, s = pcall(game.GetService, game, name)
	if ok then
		return s
	end
	return nil
end

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	task.wait(0.2)
	LocalPlayer = Players.LocalPlayer
end

local ENV = (getgenv and getgenv()) or _G
if type(ENV.__DonotstopHelperCleanup) == "function" then
	pcall(ENV.__DonotstopHelperCleanup)
end

local VERSION = "2.0.0"
local PLACE_ID = 116779912472448
local UNIVERSE_ID = 10772946647
local TAG = "[不要停止助手]"
local STOPPED = false
local SIGNALS = {}
-- Roblox 标准换算：1 格 = 0.28 米
local STUD_M = 0.28

local function log(...)
	local parts = { TAG }
	for i = 1, select("#", ...) do
		parts[#parts + 1] = tostring(select(i, ...))
	end
	print(table.concat(parts, " "))
end

local function listen(signal, fn)
	if not signal then
		return nil
	end
	local ok, conn = pcall(function()
		return signal:Connect(fn)
	end)
	if ok and conn then
		SIGNALS[#SIGNALS + 1] = conn
		return conn
	end
	return nil
end

local function now()
	return os.clock()
end

local function lower(s)
	if type(s) ~= "string" then
		return ""
	end
	return string.lower(s)
end

local function trim(s)
	if type(s) ~= "string" then
		return ""
	end
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- 转大写、去掉所有空白，用来比对游戏里的提示文字
local function upperNoSpace(s)
	if type(s) ~= "string" then
		return ""
	end
	local u = string.upper(s)
	return (u:gsub("%s+", ""))
end

local function clamp(x, lo, hi)
	if x < lo then
		return lo
	end
	if x > hi then
		return hi
	end
	return x
end

local function round(x, n)
	local m = 10 ^ (n or 0)
	return math.floor(x * m + 0.5) / m
end

local function copyText(s)
	if type(setclipboard) == "function" then
		local ok = pcall(setclipboard, s)
		if ok then
			return true
		end
	end
	return false
end

local function executorName()
	local ok, name = pcall(function()
		if type(identifyexecutor) == "function" then
			return identifyexecutor()
		end
		return "未知"
	end)
	if ok and name ~= nil and name ~= "" then
		return tostring(name)
	end
	return "未知"
end

local function vlen(x, y)
	return math.sqrt(x * x + y * y)
end

local function fmtSpeed(v)
	return string.format("%.0f 格/秒", v or 0)
end

local function fmtDist(d)
	if d == nil then
		return "—"
	end
	if d >= 1000 then
		return string.format("%.2f 千格", d / 1000)
	end
	return string.format("%.0f 格", d)
end

-- 格 → 米（1 格 = 0.28 米）
local function fmtMeters(studs)
	if studs == nil then
		return "— 米"
	end
	local m = studs * STUD_M
	if m < 10 then
		return string.format("%.1f 米", m)
	end
	return string.format("%.0f 米", m)
end

local function fmtTime(t)
	local s = math.floor(t or 0)
	if s >= 3600 then
		return string.format("%d:%02d:%02d", math.floor(s / 3600), math.floor((s % 3600) / 60), s % 60)
	end
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- 深拷贝：表递归拷，Vector3 / CFrame 这类原样拿
local function deepCopy(v, seen)
	if type(v) ~= "table" then
		return v
	end
	seen = seen or {}
	if seen[v] then
		return seen[v]
	end
	local out = {}
	seen[v] = out
	for k, x in pairs(v) do
		out[deepCopy(k, seen)] = deepCopy(x, seen)
	end
	return out
end

local function keysOf(t)
	local out = {}
	if type(t) ~= "table" then
		return out
	end
	for k in pairs(t) do
		out[#out + 1] = k
	end
	table.sort(out, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return out
end

local function countKeys(t)
	local n = 0
	if type(t) ~= "table" then
		return 0
	end
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

--------------------------------------------------------------------------------
-- 设置（part2 / part3 / part3b / part4 共用）
--------------------------------------------------------------------------------
-- 自动开车的方式
local DRIVE_MODES = {
	physics = "物理接管（直接写车速和方向）",
	input = "输入接管（改 CarInput，让车自己跑）",
}
local DRIVE_MODE_BY_NAME = {}
for k, v in pairs(DRIVE_MODES) do
	DRIVE_MODE_BY_NAME[v] = k
end

-- 紧急停止键的候选
local PANIC_KEYS = { "RightShift", "End", "P", "F8" }
local KEYCODE_BY_NAME = {}
do
	local kc = (Enum and Enum.KeyCode) or {}
	for _, n in ipairs(PANIC_KEYS) do
		local ok, code = pcall(function()
			return kc[n]
		end)
		if ok and code then
			KEYCODE_BY_NAME[n] = code
		end
	end
end

local Cfg = {
	-- 自动开车
	autoDrive = false,
	driveMode = "input",
	maxSpeed = 260,
	cornerBrake = true,
	stuckFix = true,

	-- 车速
	autoGas = false,
	speedCap = 0,       -- 0 表示不限
	boost = false,
	boostMul = 1.5,

	-- v1.9：五维调校（照 GitHub clean_main.luau 的 CarTune.forCar 做法：动力 / 极速 / 抓地 / 刹车 / 转向）
	tuneOn = false,
	tunePower = 1.0,    -- Engine.Force 倍率 1–10
	tuneTop = 1.0,      -- Drag.Air 按 动力÷极速² 下调，1–5
	tuneGrip = 1.0,     -- Tyres 侧向 / 纵向抓地倍率 0.8–6
	tuneBrakes = 1.0,   -- Brakes.Force 倍率 1–10
	tuneSteer = 1.0,    -- Steering.Rate / ReturnRate 倍率 0.8–5

	-- v1.9：自动冲线（对应 B 站 Route1610 v99 Toolkit 的「自动冲线」「终点传送距离（米）」）
	autoFinish = false, -- 离终点 ≤ finishDistM 米时按路网高速滑行过线（不写 CFrame）
	finishDistM = 80,   -- 触发距离（米）10–500
	finishSpeed = 215,  -- 冲线速度（格/秒）100–260

	-- v1.9：弯道最高速度（对应 B 站「极速调参 · 弯道最大速度」；过弯收油开着才生效）
	cornerMax = 200,    -- 60–400 格/秒

	-- 怪和路障
	espMonster = true,
	espHazard = true,
	espOutline = true,  -- v1.9.5：给怪和路障描边（Highlight 的轮廓）
	fullScan = true,    -- 全图扫描（v1.4：不限距离，分帧扫）
	scanRange = 0,      -- 0 = 全图；>0 只算这个距离内的怪
	hudProg = false,    -- v1.9：左下角进度 / 速度悬浮窗（对应 B 站「显示左下角悬浮窗」）
	dynTrack = false,   -- v1.9.6：动态追踪（猜）默认关，只看名字；要猜疑似怪自己开

	-- 车穿墙
	carNoclip = false,

	-- 画面
	noFog = false,

	-- 自动指挥转弯（预装项用）
	turnAhead = 60,     -- 看前方多少格的路
	turnRepeat = 1.2,   -- 同一个弯重复喊的最小间隔（秒）

	-- v1.2 许愿功能
	spin = false,           -- 边跑边转（转圈，v1.4 改 Motor6D.Transform / Weld C0）
	spinSpeed = 360,        -- 转速，度/秒 90–1440
	drift = false,          -- 过弯漂移（v1.4，走 CarInput 手刹 + 方向 + 油门）
	flyAuto = false,        -- 飞天自动航行
	flyHeight = 80,         -- 飞行高度（格）20–600（v1.3 默认从 120 降到 80）
	flyLine = false,        -- v1.8：飞天直线飞向终点（false=沿路线飞）
	stuckMon = false,       -- 卡住怪物（v1.9.7 停用：钉模型挡不住服务器抓人；字段留着兼容旧配置）
	noTrigger = false,      -- 不触发其他怪（屏蔽本机触摸 / 交互）
	stealth = false,        -- 低调行驶（压限速，默认关）
	stealthSpeed = 120,     -- 低调行驶限速（格/秒）
	smashAuto = false,      -- 自动撞碎（路上遇到就撞，默认关）
	smashRange = 300,       -- 撞碎候选范围（格）60–600
	stopAtEnd = true,       -- 到终点自动停
	finishMark = true,      -- 终点高亮
	routeLine = true,       -- 车头路线（黄线黄点）
	routeLineDist = 200,    -- 往前画多远（格）60–400

	-- v1.8：定时通关（按目标时间到终点）
	timedRun = false,       -- 开关
	timedTarget = 180,      -- 目标通关时间（秒）10–1200
	timedMode = "uniform",  -- "uniform" 匀速（剩余距离÷剩余时间）/ "wait" 提前到终点前等
	timedHold = 12,         -- 终点前等待点离终点多少格 5–60

	panicKey = "RightShift",
}

-- 游戏对象引用（part2 里填）
local G = {
	bound = false,
	Shared = nil,
	Rules = nil,
	RoadPath = nil,
	WorldCfg = nil,
	World = nil,
	Client = nil,
	CarController = nil,
	CarInput = nil,
	RunClient = nil,
	road = nil,         -- RoadPath.build 返回的表
	roadLen = 0,
	roadRoute = nil,
	origRead = nil,     -- CarInput.Read 原函数
	readHooked = false,
	origTune = nil,     -- rig().Tune 原表
	boostTune = nil,    -- 我们拷出来改过的那份
	boostRig = nil,     -- 挂着 boostTune 的 rig
	missing = {},
	probedAt = 0,
	remotes = {},       -- name -> Instance
	remotesAt = 0,
	-- PlaceId 白名单：官方页 PlaceId + 真机实测 PlaceId（都认）
	placeIds = { [116779912472448] = true, [107530102033104] = true },
}

-- 路线上的位置（part2 里刷）
local Road = {
	ok = false,
	len = 0,
	s = 0,
	px = 0, py = 0, pz = 0,
	tx = 0, tz = 0,
	off = 0,          -- 车离路中心线多远
	progress = 0,     -- 0..1
	msg = "还没读到路线",
}

-- 车辆状态（part2 里刷）
local Car = {
	has = false,
	chassis = nil,
	name = "",
	speed = 0,
	vel = nil,
	pos = nil,
	inSeat = false,
	rigState = "",
	runState = "",
	tune = nil,
	attrs = "",
	msg = "没找到车",
}

-- 诊断（part2 里攒）
local Diag = {
	modules = {},     -- { {name=, ok=, path=, note=} }
	roadKeys = {},
	roadExtra = "",
	clientKeys = "",
	entityRows = {},
	remoteRows = {},
	chassisRows = {},
	tuneText = "",
	pathText = "",
	preRows = {},     -- 预装功能检测结果
	report = "",
	-- v1.5 E3：快照对比式诊断记录（不依赖内部计数器）
	events = {},      -- 环形最近 30 条 { t, time, kind, from, to, note }
	evSeq = 0,
	evince = {},      -- 关键功能「生效证据」{ kind = { at, time, from, to, note } }
	snapSet = false,  -- 上一拍快照是否已建立
	lastSnap = nil,
	lastErr = "",     -- 最近一次 pcall 失败（不静默）
	lastErrAt = 0,
	lastErrN = 0,
	-- v1.9：结算 / 奖励被动记录（只读监听 Rewards、RunEvent、Runs.State）
	reward = { list = {}, n = 0, hooked = false, stateHooked = false, msg = "还没开始记" },
}

-- 自动开车状态
local Drive = {
	running = false,
	steer = 0,
	side = 0,
	ang = 0,
	stuck = 0,
	nudges = 0,
	resets = 0,
	lastNudge = 0,
	ticks = 0,
	startedAt = 0,
	lastMsg = "",
	lastKick = 0,
	limit = 300,      -- 这个弯当前允许的最高速度
	endSeen = false,
	inputSteer = 0,   -- 输入接管模式下给 CarInput 用的转向
	gasReady = false,
	-- v1.2
	inputThrottle = 1, -- 输入接管：这帧油门 0..1
	inputBrake = 0,    -- 输入接管：这帧刹车 0..1
	inputStuck = 0,    -- 输入接管：连续低速计数
	inputSide = 0,     -- 输入接管：侧偏量
	inputAng = 0,
	endLatched = false, -- 到终点自动停已触发（只在回到起点重置）
	endResetDone = false, -- v1.9.2：这一趟到终点后已经 reset 过一次车的位置
	endResetAt = 0,
	endResetMsg = "",
	finishWhy = "",     -- 终点判定依据
	lastEndAt = 0,
	oneKeyMsg = "",     -- 一键开启自动航行结果
	-- v1.3
	armed = false,      -- 自动开车「待命」：到终点停了以后还留着，下一局开始自动再开；手动关开关才清
	endStopping = false,-- 终点缓停进行中
	endStopAt = 0,
	endCount = 0,
	lastSteerOut = 0,
	dt = 0.016,
	-- v1.4
	inputHandbrake = false, -- 输入接管：这帧要不要拉手刹（过弯漂移用）
	inputCurv = 0,          -- 输入接管：前方弯道曲率
	inputLook = 0,          -- 输入接管：前视距离
	inputErrors = 0,        -- 输入接管：这一帧报错次数
	stuckCalls = 0,         -- 输入接管：卡死时调用 CarController.reset() 次数
	-- v1.7：心跳统计（诊断报告「性能」段用）
	hbN = 0, hbSum = 0, hbMax = 0,
}

-- 怪和路障
local Esp = {
	monsters = {},    -- 上帧扫到的怪：{ model=, name=, kind=, pos=, dist=, dist3=, suspect= }
	hazards = {},     -- 上帧扫到的障碍
	marks = {},       -- [model] = { hl=, bg=, label=, adornee=, kind=, name= }
	lastScan = 0,
	lastAttach = 0,
	scanned = 0,
	monsterNames = "",
	hazardNames = "",
	everFound = 0,    -- 一共扫到过几次怪（预装检测用）
	suspects = {},    -- 动态追踪猜出来的疑似怪
	dynSeen = {},     -- 上一轮动态追踪记下的位置：[model] = { pos=, at=, carPos= }
	dynNames = "",    -- 疑似怪名字汇总
	lastDyn = 0,
	dynTracks = 0,    -- 动态追踪每轮看过多少个模型
}

-- v1.9：左下角进度 / 速度悬浮窗（对应 B 站视频里的「显示左下角悬浮窗」）
-- 用全局表：luac/Luau 主块 local 名额快满了
HudProg = {
	gui = nil,        -- ScreenGui
	label = nil,      -- 主文字：已停止 / 自动开车 / 冲线中
	sub = nil,        -- 小字：进度: 0.0% | 速度: 0
	on = false,
	lastMain = "",
	lastSub = "",
	updates = 0,
}

-- 车穿墙
local NoClip = {
	saved = {},       -- [BasePart] = 原来的 CanCollide
	reapply = 0,      -- 重贴次数
	resticks = 0,     -- 位置被拉回去过几次
	groundCount = 0,  -- 贴地生效次数（向上拉回）
	msg = "关着",
	lastAt = 0,
	parts = 0,        -- 现在关着碰撞的零件数
	lastGroundY = nil,
	groundBy = "",    -- 「路网」/「射线」/「没有」
	diff = nil,       -- v1.9.4：最近一次「路面目标高度 - 车壳子现在高度」，正数 = 车在路面下面
	lastWriteAt = 0,  -- v1.9.4：贴地写入记录节流（诊断写入日志 0.2 秒一条）
}

-- 画面（去雾提亮）状态
local Fog = {
	saved = nil,      -- Lighting 原值
	on = false,
	rewrites = 0,     -- 重写次数
	restores = 0,     -- 发现被改回原值的次数
	cc = nil,         -- ColorCorrectionEffect（DnsLightBoost）
	atmoSaved = nil,  -- Atmosphere 原值
	atmo = nil,       -- 跟到的 Atmosphere
	sigs = {},        -- 属性变化信号连接
	msg = "关着",
}

-- 预装功能（能力探测）
-- 每项：{ id, name, desc, method, source, defaultOn, detect = fn() -> ok, why, setOn = fn(bool), status = fn() -> text, sliders = {...} }
local Pre = {
	items = {},
	byId = {},
	version = 0,       -- 一有新项检测通过就 +1，part4 看到版本变了就去建界面
	lastProbe = 0,
	needScan = false,  -- 有依赖怪物扫描的项开着
	needHook = false,  -- 有需要 CarInput.Read 钩子的项开着
	wantBoost = false, -- 怪近了要加力
	override = { listen = false, handbrake = false }, -- part3 的钩子看这两个
	tab = nil,
	built = false,
	detected = 0,
	ui = {},           -- [id] = { toggle=, para=, sliders={} }
}

Pre.add = function(def)
	if type(def) ~= "table" or type(def.id) ~= "string" or Pre.byId[def.id] then
		return nil
	end
	def.detected = false
	def.why = ""
	def.on = false
	def.detectedAt = 0
	Pre.byId[def.id] = def
	Pre.items[#Pre.items + 1] = def
	return def
end

-- 留给后面几个 part 补的函数（part1 先声明，防止前面写的函数互相够不着）
local DriveStopAll      -- part3：全部停下并还原
local DriveTick         -- part3：自动开车每一帧
local DriveResetCar     -- part3：把车挪回路面
local DriveStart        -- part3：开始自动开车
local DriveStop         -- part3：停下自动开车（其余开关不动）
local InputHookApply    -- part3：装 / 卸 CarInput.Read 的钩子
local BoostApply        -- part3：引擎加力开关
local FogApply          -- part3：去雾开关
local FogTick           -- part3：去雾抗恢复（后台循环里调）
local CarNoClipApply    -- part3：车穿墙开 / 关（关的时候还原）
local CarNoClipTick     -- part3：车穿墙每 0.2 秒重贴 + 自动贴地
local PreProbe          -- part3b：跑一遍还没通过的预装检测
local PreTick           -- part3b：预装功能每 0.2 秒：提示文字、惊吓互动、转弯指挥、手刹、近怪
local PreStopAll        -- part3b：急停 / 清理时把所有预装项关掉、松开键盘鼠标
-- v1.9 起：HudProg / RewardLogInit 等新函数改为全局函数（见 part2），不再占主块 local 名额（Luau 每个函数最多 200 个 local）
local TickLoop          -- part3：0.2 秒一圈的后台循环
local TickScan          -- part2：扫一遍实体、远程和车
local BuildReport       -- part2：拼诊断报告
local SyncUI            -- part4：把所有开关按 Cfg 现在的值重新摆一遍（急停后调用）
local BuildPreUI        -- part4：按检测结果动态建「预装功能」页签

--------------------------------------------------------------------------------
-- v1.2：许愿功能共享状态（part3 / part3b / part3c / part3d / part4 共用一个表）
--------------------------------------------------------------------------------
-- Lib：各 do 块里的私有函数想给 part3c / part3d 用，就塞到这里
--   part2 填：Lib.roadPoint / Lib.roadProject / Lib.refreshCar / Lib.notify / Lib.shortNames
--   part3 填：Lib.raySide / Lib.RIDE_H / Lib.GRIP_ACCEL / Lib.DECEL / Lib.HORIZONS
--   part3b 填：Lib.guiScan / Lib.guiCache（文字扫描，输入诊断要用）
local Lib = {}

local Wish = {
	-- 转圈（v1.3 视觉转圈：只转外观件，Chassis 和座椅朝向不动）
	spin = {
		angle = 0, msg = "关着", turns = 0, saved = {}, savedN = 0, active = false, center = nil,
		mode = "", changed = 0, skipped = 0, autoOff = false, lastAt = 0, writes = 0, anomaly = 0,
		motorN = 0, weldN = 0, wcN = 0, cfN = 0, err = "",
	},
	-- 飞天
	fly = {
		lifted = false, msg = "关着", targetY = nil, drops = 0,
		pullbacks = 0,       -- 疑似被拉回次数（位置突变 / 速度归零）
		lastPull = "",       -- 最后一次被拉回时的记录
		lastPos = nil, lastSpeed = 0, diag = "",
		mode = "", savedAnchored = nil, anchorOK = nil, writeTries = 0, lastWrite = "",
		anchorRestored = 0, lastNow = nil,
		line = false,        -- v1.8：这一拍是不是直线飞向终点
	},
	-- 卡住怪物
	stuck = {
		saved = {},        -- [BasePart] = 原来的 Anchored
		cages = {},        -- [model] = 隐形笼子 Part
		folder = nil,      -- Workspace 里的笼子 Folder（射线排除用）
		pinned = 0,        -- 这轮钉住几只
		pinnedSuspect = 0, -- 其中疑似怪几只
		reapply = 0,       -- 重贴次数
		lastAt = 0,
		msg = "v1.9.7 停用（钉模型挡不住服务器抓人，抓人看车速 / Runs 状态）",
		runnerFound = 0,   -- 找到几个带 RunnerS 等属性的追逐者候选
		runnerNames = "",  -- 追逐者候选名字 / 属性
		runnerS = "",      -- 看到的 RunnerS 数值
		runnerTries = 0,   -- 试改 RunnerS 次数
		watched = {},      -- [inst] = { name, attr=, attrVal=, at= }
		selfSkipped = 0,   -- v1.4：被排除的自己的对象数
		runnerS = "",      -- v1.4：自己 Runs 上的 RunnerS（追击者进度，不是怪本体）
		runNote = "",      -- v1.4：Runs 文件夹说明
		attackNote = "",   -- v1.4：怪攻击机制观察
		lockCF = {},       -- v1.9.5：[inst] = 钉住时记下的 CFrame（每帧按回原处）
		lockOn = false,    -- v1.9.5：DnsStuckLock 这个 RenderStep 绑没绑
		cfLock = 0,        -- v1.9.5：这一帧锁着几只
		cfMoves = 0,       -- v1.9.5：累计被挪走又按回去的次数
	},
	-- 过弯漂移（v1.4）
	drift = {
		active = false, phase = "idle", startedAt = 0, holdUntil = 0, lastAt = 0,
		cooldownUntil = 0, count = 0, angle = 0, speed = 0, steer = 0,
		handbrake = false, msg = "关着", reason = "", exits = 0, lastTrigger = 0,
	},
	-- 全图扫描（v1.4）
	scan = {
		on = false, visited = 0, passed = 0, at = 0, ms = 0, full = false, partial = false,
		cycles = 0, msg = "还没扫", nearest = nil, nearestDist = nil, nearestBear = "",
		suspects = 0, scannedAt = 0,
	},
	-- 不触发其他怪（v1.4 起从界面移除，保留字段兼容旧配置）
	noTrig = {
		savedParts = {},   -- [BasePart] = 原来的 CanTouch
		savedPrompts = {}, -- [ProximityPrompt] = 原来的 Enabled
		countParts = 0,
		countPrompts = 0,
		near = 0,
		names = "",
		lastAt = 0,
		msg = "关着",
	},
	-- 一键撞碎（v1.3：不瞬移；只试方法 / 属性 / 近距离用速度推）
	smash = {
		running = false,
		found = 0,         -- 找到几个候选
		tried = 0,         -- 试了几个
		changed = 0,       -- 撞前撞后对比有变化几个
		unchanged = 0,     -- 没变化几个
		far = 0,           -- v1.7：太远没推（只记录不挪车）几个
		msg = "还没点过",
		lastAt = 0,
		targets = {},
		idx = 0,
		phase = "idle",
		phaseAt = 0,
		savedS = nil,
		detail = "",       -- 最近一次撞前 / 撞后对比文字
		range = 0,         -- v1.4：这次扫描范围
		methodsTried = "", -- v1.4：试过哪些方法（写进诊断）
		scanN = 0,         -- v1.4：全图扫过多少个障碍
	},
	-- 配置保存
	cfg = {
		file = "DnsHelper_config.json",
		hasFs = nil,
		savedAt = nil,
		loadedAt = nil,
		msg = "还没保存过",
	},
	-- 终点高亮（Cfg.finishMark 是用户开着，Wish.finishMark.on 是现在贴上没有）
	finishMark = { on = false, folder = nil, beam = nil, line = nil, gui = nil, label = nil, hl = nil, lastAt = 0, msg = "关着", dist = nil, len = nil },
	-- 车头路线（Cfg.routeLine 是用户开着，Wish.routeLine.on 是现在画着没有）
	routeLine = { on = false, folder = nil, segs = {}, dots = {}, segN = 0, dotN = 0, lastAt = 0, msg = "关着", pool = {}, len = nil },
	-- v1.8：定时通关状态（目标时间 / 已过 / 剩余 / 要求速度 / 阶段）
	timed = {
		on = false, target = 0, elapsed = 0, remT = 0, remD = 0, want = 0, phase = "", msg = "关着",
	},
	-- v1.9：自动冲线状态（终点前 N 米按路网高速滑行；来源 clean_main.luau 的 Auto Win 滑行）
	finish = {
		on = false, running = false, msg = "关着", phase = "",
		startAt = 0, speed = 0, rem = nil, cap = nil, listenCap = nil,
		seatFixes = 0, errs = 0, lastErr = "", ends = 0,
	},
	-- 开局初始化（反作弊相关，v1.3）
	anti = { ran = false, at = 0, hooks = 0, msg = "还没跑", notes = {}, scripts = "", lowProfile = "" },
	-- 输入接管的诊断数字（B3）
	input = { steer = 0, throttle = 1, brake = 0, vm = 0, stuck = 0, msg = "",
		mode = "", target = 0, lat = 0, heading = 0, drift = false, writes = 0, resets = 0 },
	-- v1.5 E2：反作弊响应观察装置（只读观察，不是绕过）
	ac = {
		events = {},      -- 最近 20 条触发事件
		n = 0,            -- 累计触发次数
		counts = {},      -- v1.7：按类型累计次数（诊断报告「类型分布」用）
		lastAt = 0, lastType = "", lastText = "", lastEvent = nil,
		lastTickAt = 0,
		snap = nil,       -- 上一拍 { t, pos, velVec, vel, anchored, s, run, feats }
		writeLog = {},    -- 最近脚本自己写过的量（3 秒窗口用）
		writes = 0,
		lastInWrite = 0,
		probes = 0, suspects = {}, suspectText = "还没探测", suspectsAt = 0,
		lastProbeAt = 0,  -- v1.6：探测节流（1 秒内多次触发只扫一次模块）
		baseline = nil, err = "",
		lastFlyPb = 0,
		msg = "还没触发",
	},
	-- v1.5：穿墙计数镜像（part3 写进来，诊断快照对比用）
	noclip = { reapply = 0, groundCount = 0, resticks = 0, parts = 0, groundBy = "" },
}

-- part3c：许愿功能（卡怪 / 不触发 / 撞碎 / 配置 / 开局初始化）
local WishTick          -- 0.2 秒一圈：卡怪、不触发、撞碎推进
local AntiInit          -- 脚本加载后立刻跑一次（反作弊相关初始化，找不到就写没找到）
local StuckMonApply     -- 卡怪开 / 关（关时按原值还原 Anchored、销毁笼子）
local NoTrigApply       -- 不触发开 / 关（关时还原 CanTouch / Enabled）
local SmashStart        -- 一键撞碎（返回 ok, msg）
local SmashTick         -- 撞碎流程推进
local ConfigSave        -- 保存配置 -> ok, msg
local ConfigLoad        -- 读取配置 -> ok, msg
local ConfigReset       -- 恢复默认 -> ok, msg
local ConfigApply       -- 把读到的表套到 Cfg / Pre / Wish 上
local ConfigMarkDirty   -- 界面改控件时调一下
-- part3d：绘制（终点高亮 / 车头路线）
local FinishMarkApply   -- 终点高亮开 / 关（关时销毁）
local FinishMarkTick    -- 每 0.5 秒更新距离文字 + 跨局自愈
local RouteLineApply    -- 车头路线开 / 关（关时隐藏 / 销毁）
local RouteLineTick     -- 每 0.15–0.2 秒刷新对象池 + 跨局自愈
-- part3：一键开启自动航行（总览第一个按钮）
local OneKeyDrive

--------------------------------------------------------------------------------
-- 最近一次提醒（给「总览」页看）
--------------------------------------------------------------------------------
local Note = {
	at = 0,
	title = "",
	body = "",
}

local function remember(title, body)
	Note.at = now()
	Note.title = tostring(title or "")
	Note.body = tostring(body or "")
end

--------------------------------------------------------------------------------
-- part2：认游戏
-- 模块从公开自动开车脚本里对过：ReplicatedStorage.Shared.Rules.RoadPath、
-- ReplicatedStorage.Shared.Config.World、PlayerScripts.Client.CarController / CarInput / RunClient
--------------------------------------------------------------------------------

local function findChild(parent, name)
	if not parent then
		return nil
	end
	local ok, c = pcall(function()
		return parent:FindFirstChild(name)
	end)
	if ok then
		return c
	end
	return nil
end

local function waitChild(parent, name, secs)
	local c = findChild(parent, name)
	if c then
		return c
	end
	if not parent then
		return nil
	end
	local ok, res = pcall(function()
		return parent:WaitForChild(name, secs or 3)
	end)
	if ok and res then
		return res
	end
	return nil
end

local function safeRequire(m)
	if not m then
		return nil, "没这个对象"
	end
	local ok, res = pcall(require, m)
	if ok then
		return res
	end
	return nil, tostring(res)
end

local function notify(title, content, icon, duration)
	pcall(function()
		WindUI:Notify({
			Title = title,
			Content = content,
			Icon = icon or "solar:bell-bold",
			Duration = duration or 4,
		})
	end)
end

local function fullName(inst)
	if not inst then
		return "?"
	end
	local ok, n = pcall(function()
		return inst:GetFullName()
	end)
	if ok and n then
		return n
	end
	return tostring(inst)
end

local function className(inst)
	if not inst then
		return "?"
	end
	local ok, n = pcall(function()
		return inst.ClassName
	end)
	if ok and n then
		return n
	end
	return "?"
end

local function isA(inst, cls)
	if not inst then
		return false
	end
	local ok, r = pcall(function()
		return inst:IsA(cls)
	end)
	return ok and r == true
end

local function attrsOf(inst, maxN)
	local out = {}
	if not inst then
		return out
	end
	local ok, a = pcall(function()
		return inst:GetAttributes()
	end)
	if ok and type(a) == "table" then
		for k, v in pairs(a) do
			out[#out + 1] = tostring(k) .. "=" .. tostring(v)
			if #out >= (maxN or 16) then
				break
			end
		end
	end
	return out
end

--------------------------------------------------------------------------------
-- 绑定：拿模块、修路网
--------------------------------------------------------------------------------
-- v1.9：地图指纹（照 GitCode donststopniggstupid.luau 的 computeMapSignature 思路）
-- PlaceId + Workspace.Map 的子项 + Workspace.RoadFloor 的零件数和第一个零件位置。
-- 换地图以后指纹会变；TickLoop 里连续两拍一样才重读路网，免得加载到一半误判。
function roadSignature()
	local parts = { tostring(game.PlaceId) }
	local okM, map = pcall(function()
		return Workspace:FindFirstChild("Map")
	end)
	if okM and map then
		local okC, kids = pcall(function()
			return map:GetChildren()
		end)
		local n = okC and #kids or 0
		parts[#parts + 1] = "map:" .. tostring(map.Name) .. "/" .. tostring(n)
		if okC then
			for i = 1, math.min(n, 3) do
				parts[#parts + 1] = tostring(kids[i].Name)
			end
		end
	end
	local okR, rf = pcall(function()
		return Workspace:FindFirstChild("RoadFloor")
	end)
	if okR and rf then
		local okC, kids = pcall(function()
			return rf:GetChildren()
		end)
		local n = okC and #kids or 0
		parts[#parts + 1] = "floor:" .. tostring(n)
		if okC and n > 0 then
			local okP, pos = pcall(function()
				return kids[1].Position
			end)
			if okP and pos then
				parts[#parts + 1] = string.format("%.0f,%.0f,%.0f", pos.X, pos.Y, pos.Z)
			end
		end
	end
	return table.concat(parts, "|")
end

local function bindGame(force)
	if G.bound and not force then
		return G.bound
	end
	G.missing = {}
	G.notes = {}
	local function miss(s)
		G.missing[#G.missing + 1] = s
	end

	local shared = findChild(ReplicatedStorage, "Shared") or waitChild(ReplicatedStorage, "Shared", 3)
	G.Shared = shared
	G.RoadPath = nil
	G.WorldCfg = nil
	G.road = nil
	G.roadLen = 0
	G.roadRoute = nil
	Road.ok = false

	if shared then
		G.Rules = findChild(shared, "Rules")
		local cfgF = findChild(shared, "Config")
		G.RoadPath, G.notes.RoadPath = safeRequire(findChild(G.Rules, "RoadPath"))
		G.WorldCfg, G.notes.World = safeRequire(findChild(cfgF, "World"))
	else
		miss("ReplicatedStorage.Shared")
	end
	G.World = G.WorldCfg

	if G.RoadPath and G.WorldCfg then
		local ok, rd = pcall(function()
			return G.RoadPath.build(G.WorldCfg)
		end)
		if ok and type(rd) == "table" then
			G.road = rd
			G.roadLen = tonumber(rd.length) or 0
			G.roadRoute = rd.route
			if G.roadLen > 0 then
				Road.ok = true
				Road.len = G.roadLen
				Road.msg = "读到了"
			else
				Road.msg = "路网表拿到了，但里面没有 length"
				miss("路网长度（rd.length）")
			end
		else
			Road.msg = "RoadPath.build 没跑通：" .. tostring(rd)
			miss("路网（RoadPath.build）")
		end
	else
		if not G.notes.RoadPath then
			miss("Shared.Rules.RoadPath")
		end
		if not G.notes.World then
			miss("Shared.Config.World")
		end
		Road.msg = "RoadPath 或 World 配置没拿到"
	end

	-- 客户端模块
	local ps = findChild(LocalPlayer, "PlayerScripts")
	G.Client = findChild(ps, "Client")
	G.CarController, G.notes.CarController = safeRequire(findChild(G.Client, "CarController"))
	G.CarInput, G.notes.CarInput = safeRequire(findChild(G.Client, "CarInput"))
	G.RunClient, G.notes.RunClient = safeRequire(findChild(G.Client, "RunClient"))
	if not G.Client then
		miss("PlayerScripts.Client")
	else
		if not G.CarController then
			miss("Client.CarController")
		end
		if not G.CarInput then
			miss("Client.CarInput")
		end
		if not G.RunClient then
			miss("Client.RunClient")
		end
	end

	-- CarInput.Read 的原函数记下来，钩子卸掉时还回去
	if G.CarInput and not G.origRead then
		local ok, fn = pcall(function()
			return G.CarInput.Read
		end)
		if ok and type(fn) == "function" then
			G.origRead = fn
		end
	end

	G.bound = true
	G.probedAt = now()
	-- v1.9：记下这次路网对应的地图指纹，TickLoop 靠它发现换图
	pcall(function()
		Road.sig = roadSignature()
		Road.sigAt = now()
		Road.sigPending = nil
		Road.sigPendingN = 0
	end)
	return true
end

--------------------------------------------------------------------------------
-- 路
--------------------------------------------------------------------------------
local function roadProject(x, z)
	if not (G.RoadPath and G.road) then
		return nil
	end
	local ok, s = pcall(G.RoadPath.project, G.road, x, z)
	if ok and type(s) == "number" and s == s then
		return s
	end
	return nil
end

-- 返回：x, y, z, 切线x, 切线z
local function roadPoint(s)
	if not (G.RoadPath and G.road) then
		return nil
	end
	local ok, x, y, z, dx, dz = pcall(G.RoadPath.pointAt, G.road, s)
	if ok and type(x) == "number" and type(z) == "number" then
		y = (type(y) == "number") and y or 0
		dx = (type(dx) == "number") and dx or 0
		dz = (type(dz) == "number") and dz or 0
		return x, y, z, dx, dz
	end
	return nil
end

-- 公开脚本每帧都会调一下，说是让路网记一下位置；失败不碍事
local function roadRide(x, z)
	if not (G.RoadPath and G.road) then
		return
	end
	pcall(G.RoadPath.ride, G.road, G.roadRoute, x, z)
end

--------------------------------------------------------------------------------
-- 车
--------------------------------------------------------------------------------
local function getHumanoid()
	local chr = LocalPlayer.Character
	if not chr then
		return nil
	end
	local ok, hm = pcall(function()
		return chr:FindFirstChildOfClass("Humanoid")
	end)
	if ok then
		return hm
	end
	return nil
end

local function isInst(x)
	if x == nil then
		return false
	end
	local ok, cn = pcall(function()
		return x.ClassName
	end)
	return ok and type(cn) == "string"
end

local function chassisOk(inst)
	if not isInst(inst) then
		return false
	end
	local ok, par = pcall(function()
		return inst.Parent
	end)
	return ok and par ~= nil
end

local function modelChassis(m)
	if not isInst(m) then
		return nil
	end
	local ok, ch = pcall(function()
		return m:FindFirstChild("Chassis", true)
	end)
	if ok and chassisOk(ch) then
		return ch
	end
	return nil
end

-- 车壳子：依次试 state.chassis / passengerChassis() / viewChassis() / riderSeat()、rideState() /
-- RunClient.car() / Humanoid.SeatPart 向上找；副驾也认车
local function getChassis()
	local cct = G.CarController
	local rc = G.RunClient

	if cct then
		local ok, st = pcall(function()
			return cct.state
		end)
		if ok and type(st) == "table" and chassisOk(st.chassis) then
			return st.chassis
		end
		if type(cct.passengerChassis) == "function" then
			local ok, ch = pcall(cct.passengerChassis)
			if ok and chassisOk(ch) then
				return ch
			end
		end
		if type(cct.viewChassis) == "function" then
			local ok, ch = pcall(cct.viewChassis)
			if ok and chassisOk(ch) then
				return ch
			end
		end
		if type(cct.riderSeat) == "function" then
			local ok, seat = pcall(cct.riderSeat)
			if ok and seat and seat.Parent then
				local ch = modelChassis(seat) or modelChassis(seat.Parent)
				if ch then
					return ch
				end
			end
		end
		if type(cct.rideState) == "function" then
			local ok, rs = pcall(cct.rideState)
			if ok and type(rs) == "table" and chassisOk(rs.chassis) then
				return rs.chassis
			end
		end
	end

	if rc and type(rc.car) == "function" then
		local ok, m = pcall(rc.car)
		if ok then
			local ch = modelChassis(m)
			if ch then
				return ch
			end
		end
	end

	local hm = getHumanoid()
	local sp = hm and hm.SeatPart
	if sp and sp.Parent then
		local ok, ch = pcall(function()
			return sp.Parent:FindFirstChild("Chassis")
		end)
		if ok and chassisOk(ch) then
			return ch
		end
		local node = sp
		for _ = 1, 4 do
			local okp, par = pcall(function()
				return node.Parent
			end)
			if not okp or not par then
				break
			end
			local okc, c = pcall(function()
				return par:FindFirstChild("Chassis", true)
			end)
			if okc and chassisOk(c) then
				return c
			end
			node = par
		end
	end
	return nil
end

local function refreshCar()
	local cct = G.CarController
	local ch = getChassis()
	Car.chassis = ch
	local chr = LocalPlayer.Character
	local hm = getHumanoid()
	Car.inSeat = (hm ~= nil and hm.SeatPart ~= nil)
	Car.seat = "未知"
	if ch then
		local okSeat = "未知"
		if cct then
			local ok, st = pcall(function()
				return cct.state
			end)
			local isDriver = ok and type(st) == "table" and chassisOk(st.chassis) and st.chassis == ch
			if not isDriver and type(cct.rideState) == "function" then
				local okR, rs = pcall(cct.rideState)
				isDriver = okR and type(rs) == "table" and rs.chassis == ch
			end
			if isDriver then
				okSeat = "主驾"
			else
				local okS, seat = pcall(function()
					return cct.riderSeat and cct.riderSeat()
				end)
				if okS and isInst(seat) and seat.Name then
					local sn = string.lower(seat.Name)
					if sn:find("passenger") or sn:find("right") or sn:find("co-") then
						okSeat = "副驾"
					end
				end
			end
		end
		if okSeat == "未知" then
			local sp = hm and hm.SeatPart
			if sp then
				local sn = string.lower(sp.Name)
				if sn:find("passenger") or sn:find("right") or sn:find("co-") then
					okSeat = "副驾"
				elseif sn:find("driver") or sn:find("left") or sn:find("seat") then
					okSeat = "主驾"
				end
			end
		end
		Car.seat = okSeat
	end
	if ch then
		Car.has = true
		Car.name = tostring(ch.Name)
		local okP, pos = pcall(function()
			return ch.Position
		end)
		Car.pos = okP and pos or nil
		local okV, vel = pcall(function()
			return ch.AssemblyLinearVelocity
		end)
		Car.vel = okV and vel or nil
		Car.speed = (okV and vel and vel.Magnitude) or 0
		Car.msg = "在车上"
		-- 车上的自定义属性（要是有 Fuel 之类会显示出来）
		local a = attrsOf(ch, 12)
		Car.attrs = table.concat(a, "  ")
	else
		Car.has = false
		Car.speed = 0
		Car.attrs = ""
		Car.msg = "现在没坐在驾驶座（或者车还没起步）"
	end

	-- rig 和 Tune（引擎参数表，加力就是改它的副本）
	Car.tune = nil
	if cct then
		local okR, rg = pcall(function()
			return cct.rig and cct.rig()
		end)
		if okR and type(rg) == "table" then
			Car.rig = rg
			if type(rg.Tune) == "table" then
				Car.tune = rg.Tune
			end
		end
	end

	-- 这一局的状态：RunClient.state() 会回 "Finished" 之类的字符串
	Car.runState = ""
	if G.RunClient then
		local okS, st = pcall(function()
			return G.RunClient.state and G.RunClient.state()
		end)
		if okS and st ~= nil then
			Car.runState = tostring(st)
		end
	end

	-- 路
	if ch and Road.ok and Car.pos then
		local s = roadProject(Car.pos.X, Car.pos.Z)
		if s then
			local sc = clamp(s, 0, math.max(0, Road.len - 1))
			Road.s = sc
			Road.off = nil
			local qx, qy, qz, dx, dz = roadPoint(sc)
			if qx then
				Road.px, Road.py, Road.pz = qx, qy, qz
				Road.tx, Road.tz = dx, dz
				local ox, oz = Car.pos.X - qx, Car.pos.Z - qz
				Road.off = math.sqrt(ox * ox + oz * oz)
			end
			Road.progress = (Road.len > 0) and clamp(sc / Road.len, 0, 1) or 0
		else
			Road.off = nil
		end
	end
end

--------------------------------------------------------------------------------
-- 远程事件
--------------------------------------------------------------------------------
local function collectRemotes()
	G.remotes = {}
	local rows = {}
	local ok, desc = pcall(function()
		return ReplicatedStorage:GetDescendants()
	end)
	if ok and type(desc) == "table" then
		local n = 0
		for i = 1, #desc do
			local d = desc[i]
			local cls = className(d)
			if cls == "RemoteEvent" or cls == "RemoteFunction" or cls == "UnreliableRemoteEvent" then
				G.remotes[tostring(d.Name)] = d
				n = n + 1
				rows[#rows + 1] = d.Name .. "（" .. cls .. "）"
				if n >= 150 then
					break
				end
			end
		end
	end
	G.remotesAt = now()
	Diag.remoteRows = rows
	return rows
end

--------------------------------------------------------------------------------
-- 认怪和路障
--------------------------------------------------------------------------------
-- v1.9.5：只认会跟玩家互动 / 跳杀的怪，正好跟预装功能一一对应：
--   Runner：一路追车（Runs.RunnerS）；Knocker：拍窗（Runs.Knocker*）；Intruder：后座（Runs.Intruder*）；
--   MusicBox：音乐盒；Crawler：门怪（DoorHold / DoorKey）；Listener：听令减速
-- 1.9.4 那些泛词（watcher / scarecrow / monster / entity / ghost / npc / 怪 …）全删了：
-- 真机诊断里 Scarecrow 18 只、Watcher 3 只、Hiker 10 只都是路边摆件，RunnerVoice 是音效 Part
local MONSTER_WORDS = { "runner", "knocker", "intruder", "crawler", "listener", "musicbox", "music_box", "music box", "steeple" }
-- 名字里带这些的不是怪（RunnerVoice 之类）；全局表，省一个主块 local 名额
NOT_MONSTER_WORDS = { "voice", "sound", "sfx", "audio" }
-- v1.9.5：整只文件夹当路障认的词（真机里是 Roadblocks / Sawhorse / Planks / Jumps）。
-- 不带 obstacle / hazard / thrown：像 Obstacles 这种大容器不算，不然会把它里面真正的路障全吞掉
HAZARD_FOLDER_WORDS = { "roadblock", "sawhorse", "plank", "jump", "barricade", "barrier", "spike", "trap", "rockfall", "路障" }
-- 障碍：Roadblock / Jump / Thrown Object 同样只见于脚本站文案，所以按关键词认
local HAZARD_WORDS = { "roadblock", "jump", "thrown", "obstacle", "hazard", "barricade", "barrier", "boulder", "rockfall", "spike", "trap", "sawblade", "brush", "fence", "plank", "sawhorse", "路障" }

-- 名字里带 scare / sound 的是惊吓音效，不算怪也不算路障
local function wordHit(l, words)
	if words == MONSTER_WORDS then
		for i = 1, #NOT_MONSTER_WORDS do
			if string.find(l, NOT_MONSTER_WORDS[i], 1, true) then
				return nil
			end
		end
	elseif string.find(l, "strap", 1, true) then
		return nil -- Hiker 的 Strap 别被当成 trap
	end
	for i = 1, #words do
		if string.find(l, words[i], 1, true) then
			if words == HAZARD_WORDS then
				if not string.find(l, "scare", 1, true) and not string.find(l, "sound", 1, true) then
					return words[i]
				end
			else
				return words[i]
			end
		end
	end
	return nil
end

local function classifyName(name)
	local l = lower(name)
	local w = wordHit(l, MONSTER_WORDS)
	if w then
		return "monster", w
	end
	w = wordHit(l, HAZARD_WORDS)
	if w then
		return "hazard", w
	end
	return nil, nil
end

-- 明显跟实体无关的容器：整棵跳过（声音、特效、粒子、天空、装饰等）
local SKIP_CONTAINERS = {
	sounds = true, sound = true, effects = true, effect = true, particles = true,
	vfx = true, ambience = true, music = true, lighting = true, sky = true,
	clouds = true, decor = true, scenery = true,
	-- 真机环境容器：树、路牌、灯、路网、场景摆件等，不能当成动态怪
	trees = true, roadside = true, posts = true, chevrons = true, signs = true,
	gates = true, powerline = true, lamps = true, map = true, places = true,
	gasstation = true, farm = true, halvard = true, broadcasttower = true,
	shelter = true, areas = true, wayside = true, brush = true, fences = true,
	memorials = true, boulders = true, roaddetail = true, surface = true,
	finishtunnel = true, chunks = true, chunk = true,
}
local MAX_SCAN_VISITED = 20000   -- 最多看多少个实例
local SCAN_BUDGET = 0.03         -- 扫描时间预算（秒）兜底
local MAX_SCAN_DIST = 3000       -- 离车超过这么多格的不要（非全图扫描时兜底）
local CollectionService = svc("CollectionService")

-- 属性关键词：把 GetAttributes 的键和值拼起来转小写找
local function attrHit(inst)
	local ok, a = pcall(function()
		return inst:GetAttributes()
	end)
	if not ok or type(a) ~= "table" then
		return nil, nil
	end
	local parts = {}
	for k, v in pairs(a) do
		parts[#parts + 1] = tostring(k)
		parts[#parts + 1] = tostring(v)
	end
	local l = lower(table.concat(parts, " "))
	local w = wordHit(l, MONSTER_WORDS)
	if w then
		return "monster", w
	end
	w = wordHit(l, HAZARD_WORDS)
	if w then
		return "hazard", w
	end
	return nil, nil
end

-- 标签关键词：CollectionService 标签名里找
local function tagHit(inst)
	if not CollectionService then
		return nil, nil
	end
	local ok, tags = pcall(function()
		return CollectionService:GetTags(inst)
	end)
	if not ok or type(tags) ~= "table" then
		return nil, nil
	end
	for i = 1, #tags do
		local l = lower(tostring(tags[i]))
		local w = wordHit(l, MONSTER_WORDS)
		if w then
			return "monster", w
		end
		w = wordHit(l, HAZARD_WORDS)
		if w then
			return "hazard", w
		end
	end
	return nil, nil
end

-- 非玩家 Model 上挂 Humanoid，按怪算
local function hasHumanoid(inst)
	if not isA(inst, "Model") then
		return false
	end
	local ok, hm = pcall(function()
		return inst:FindFirstChildOfClass("Humanoid")
	end)
	return ok and hm ~= nil
end

local function instPos(inst)
	if isA(inst, "Model") or isA(inst, "Folder") then
		local okP, p = pcall(function()
			return inst:GetPivot()
		end)
		if okP and p and p.Position then
			return p.Position
		end
		local okB, part = pcall(function()
			return inst:FindFirstChildWhichIsA("BasePart", true)
		end)
		if okB and part then
			local ok2, pos = pcall(function()
				return part.Position
			end)
			if ok2 then
				return pos
			end
		end
		return nil
	end
	local ok, pos = pcall(function()
		return inst.Position
	end)
	if ok then
		return pos
	end
	return nil
end

-- 全图分帧增量扫描：队列 / 进度 / 结果等状态全部挂在 Esp 表上（不新增顶层 local）
-- 返回：本轮完成时的结果表, done, partial, visited, ms；没扫完时 out=nil，调用方保留上一轮结果
local function scanEntities(force)
	local carPos = Car.pos
	local chr = LocalPlayer.Character
	local chassisParent = Car.chassis and Car.chassis.Parent
	local uidStr = tostring(LocalPlayer.UserId)
	local full = Cfg.fullScan == true
	local range = tonumber(Cfg.scanRange) or 0

	local function isOwnCar(inst)
		if not chassisParent then
			return false
		end
		if inst == chassisParent then
			return true
		end
		local ok, d = pcall(function()
			return inst:IsDescendantOf(chassisParent)
		end)
		return ok and d == true
	end

	local function isPlayerChar(inst)
		if not chr then
			return false
		end
		if inst == chr then
			return true
		end
		local ok, d = pcall(function()
			return inst:IsDescendantOf(chr)
		end)
		return ok and d == true
	end

	-- 向上找是不是 Workspace.Runs 下的东西
	local function inRuns(inst)
		local node = inst
		for _ = 1, 6 do
			if not isInst(node) then
				return false
			end
			local ok, par = pcall(function()
				return node.Parent
			end)
			if not ok or par == nil then
				return false
			end
			if tostring(par.Name) == "Runs" then
				return true
			end
			node = par
		end
		return false
	end

	-- 自己这一局的记录：名字 == UserId，或带 RunnerS / Intruder* / Knocker* 属性（不是怪模型）
	local function isSelfRunFolder(inst)
		if not isInst(inst) then
			return false
		end
		if uidStr ~= "nil" and tostring(inst.Name) == uidStr then
			return true
		end
		local ok, a = pcall(function()
			return inst:GetAttributes()
		end)
		if ok and type(a) == "table" then
			for k in pairs(a) do
				local kl = lower(k)
				if kl:find("runner", 1, true) or kl:find("intruder", 1, true) or kl:find("knocker", 1, true) then
					return true
				end
			end
		end
		return false
	end

	local function classify(inst)
		local kind, w = classifyName(inst.Name)
		if kind then
			return kind, "名字"
		end
		kind = attrHit(inst)
		if kind then
			return kind, "属性"
		end
		kind = tagHit(inst)
		if kind then
			return kind, "标签"
		end
		if hasHumanoid(inst) and not isPlayerChar(inst) then
			return "monster", "人形"
		end
		return nil
	end

	-- 新一轮：延迟 ~1.5 秒后或首次从 Workspace 顶层重新开始
	if Esp.scanQueue == nil or (Esp.scanDone == true and now() >= (Esp.scanNextAt or 0)) then
		local queue = {}
		local okW, kids = pcall(function()
			return Workspace:GetChildren()
		end)
		if okW and type(kids) == "table" then
			for i = 1, #kids do
				queue[#queue + 1] = { inst = kids[i], suppressed = false, depth = 1 }
			end
		end
		Esp.scanQueue = queue
		Esp.scanIdx = 1
		Esp.scanVisited = 0
		Esp.scanStarted = now()
		Esp.scanOut = {}
		Esp.scanDone = false
		Esp.scanPartial = true
		Esp.scanNextAt = 0
	end

	local budget = force and SCAN_BUDGET or 0.012 -- 全图单拍时间预算（秒）
	local perPass = force and MAX_SCAN_VISITED or 4000 -- 全图单拍实例上限，先到为准
	local t0 = now()
	local out = Esp.scanOut
	local queue = Esp.scanQueue
	local visited = Esp.scanVisited

	while Esp.scanIdx <= #queue do
		if visited >= perPass then
			break
		end
		if now() - t0 > budget then
			break
		end
		local entry = queue[Esp.scanIdx]
		Esp.scanIdx = Esp.scanIdx + 1
		local inst = entry.inst
		visited = visited + 1

		if not isInst(inst) then
			-- 跳过无效实例
		elseif inst == Workspace.CurrentCamera then
			-- 相机不展开
		elseif isPlayerChar(inst) or isOwnCar(inst) then
			-- 自己角色 / 本车，整棵跳过
		elseif isA(inst, "Terrain") then
			-- 地形跳过
		elseif SKIP_CONTAINERS[lower(tostring(inst.Name))] and (isA(inst, "Folder") or isA(inst, "Model")) then
			-- 环境容器整棵跳过
		elseif inRuns(inst) and isSelfRunFolder(inst) then
			-- 自己本局记录，整棵跳过
		else
			local accepted = false
			if not entry.suppressed then
				local kind, by = classify(inst)
				-- v1.9.5：路障认 Folder（Roadblocks / Sawhorse / Planks / Jumps 这些整只文件夹）
				local isEntity = isA(inst, "Model") or isA(inst, "BasePart")
				if not isEntity and kind == "hazard" and isA(inst, "Folder") then
					isEntity = wordHit(lower(tostring(inst.Name)), HAZARD_FOLDER_WORDS) ~= nil
				end
				if kind and isEntity then
					local pos = instPos(inst)
					if pos then
						local d = nil
						if carPos then
							local dx, dy, dz = pos.X - carPos.X, pos.Y - carPos.Y, pos.Z - carPos.Z
							d = math.sqrt(dx * dx + dy * dy + dz * dz)
						end
						local keep = true
						if carPos and d then
							if not full then
								if d > MAX_SCAN_DIST then
									keep = false
								end
							elseif range > 0 and d > range then
								keep = false
							end
						end
						if kind == "hazard" and d and d < 4 then
							keep = false -- 贴脸几格的东西多半是自己车上的零件，不当路障
						end
						if keep then
							out[#out + 1] = {
								model = inst,
								name = tostring(inst.Name),
								kind = kind,
								pos = pos,
								dist = d,
								suspect = false,
								by = by,
							}
							accepted = true
						end
					end
				end
			end

			local childSuppress = entry.suppressed or (accepted and (isA(inst, "Model") or isA(inst, "Folder")))
			local okC, kids = pcall(function()
				return inst:GetChildren()
			end)
			if okC and type(kids) == "table" then
				for i = 1, #kids do
					queue[#queue + 1] = { inst = kids[i], suppressed = childSuppress, depth = entry.depth + 1 }
				end
			end
		end
	end

	Esp.scanVisited = visited
	local done = Esp.scanIdx > #queue
	if done then
		table.sort(out, function(a, b)
			if a.dist and b.dist then
				return a.dist < b.dist
			end
			return a.dist ~= nil
		end)
		Esp.scanDone = true
		Esp.scanPartial = false
		Esp.scanCycles = (Esp.scanCycles or 0) + 1
		Esp.scanMs = now() - Esp.scanStarted
		Esp.scanAt = now()
		Esp.scanNextAt = now() + 1.5
		return out, true, false, visited, Esp.scanMs
	end
	return nil, false, true, visited, now() - Esp.scanStarted
end

local function shortNames(list, maxN)
	local seen, out = {}, {}
	for i = 1, #list do
		local n = list[i].name
		if not seen[n] then
			seen[n] = true
			out[#out + 1] = n .. "×" .. tostring(list[i].kind == "monster" and "怪" or "障")
			if #out >= (maxN or 6) then
				break
			end
		end
	end
	return table.concat(out, "、")
end

--------------------------------------------------------------------------------
-- 动态追踪：名字对不上、但会动、朝车靠近或在车后方附近的 Model，当疑似怪
--------------------------------------------------------------------------------
local DYN_INTERVAL = 0.3    -- 采样间隔（秒）
local DYN_MAX_DEPTH = 6      -- 往下看几层
local DYN_MAX_MODELS = 800   -- 一轮最多看多少个 Model
local DYN_MOVE = 1.5         -- 水平位移超过这么多格才算在动
local DYN_CLOSER = 0.3       -- 比上一轮靠近超过这么多格
local DYN_NEAR = 120         -- 离车这么多格以内，在车后方附近也算

local function carForward()
	local ch = Car.chassis
	if not ch then
		return nil
	end
	local ok, cf = pcall(function()
		return ch.CFrame
	end)
	if ok and cf and cf.LookVector then
		local lv = cf.LookVector
		return Vector3.new(lv.X, 0, lv.Z)
	end
	return nil
end

-- 怪相对车头的方位：前 / 后 / 左 / 右，可组合成前左、后右 等
Lib.bearingOf = function(pos)
	if not Car.chassis or not Car.pos or not pos then
		return ""
	end
	local cf = nil
	local ok, cfr = pcall(function()
		return Car.chassis.CFrame
	end)
	if ok and cfr then
		cf = cfr
	end
	if not cf then
		return ""
	end
	local lv = cf.LookVector
	local f = Vector3.new(lv.X, 0, lv.Z)
	local fl = f.Magnitude
	if fl < 0.01 then
		return ""
	end
	f = f / fl
	local right = Vector3.new(-f.Z, 0, f.X)
	local rel = pos - Car.pos
	local rl = math.sqrt(rel.X * rel.X + rel.Z * rel.Z)
	if rl < 0.01 then
		return "在身边"
	end
	local fx = (f.X * rel.X + f.Z * rel.Z) / rl
	local rx = (right.X * rel.X + right.Z * rel.Z) / rl
	local fb = fx > 0.3 and "前" or (fx < -0.3 and "后" or "")
	local lr = rx > 0.3 and "右" or (rx < -0.3 and "左" or "")
	local bear = fb .. lr
	if bear == "" then
		bear = fx > 0 and "前" or "后"
	end
	return bear
end

-- known: 名字/属性/标签/人形已经命中的 Model 集合，疑似怪不重复记
local function tickDyn(known)
	if not Cfg.dynTrack then
		Esp.dynSeen = {}
		Esp.suspects = {}
		Esp.dynNames = ""
		Esp.dynTracks = 0
		Esp.suspectTop = {}
		return
	end
	local t = now()
	if t - Esp.lastDyn < DYN_INTERVAL then
		return
	end
	Esp.lastDyn = t

	local carPos = Car.pos
	local chr = LocalPlayer.Character
	local chassisParent = Car.chassis and Car.chassis.Parent
	local forward = carForward()
	local uidStr = tostring(LocalPlayer.UserId)

	local seenNew = {}
	local suspects = {}
	local tracks = 0
	local marked = {}
	local topAll = {}

	local function isOwnCar(inst)
		if not chassisParent then
			return false
		end
		if inst == chassisParent then
			return true
		end
		local ok, d = pcall(function()
			return inst:IsDescendantOf(chassisParent)
		end)
		return ok and d == true
	end

	local function underRuns(inst)
		local node = inst
		for _ = 1, 6 do
			if not isInst(node) then
				return false
			end
			local ok, par = pcall(function()
				return node.Parent
			end)
			if not ok or par == nil then
				return false
			end
			if tostring(par.Name) == "Runs" then
				return true
			end
			node = par
		end
		return false
	end

	local function isSelfRunFolder(inst)
		if not isInst(inst) then
			return false
		end
		if uidStr ~= "nil" and tostring(inst.Name) == uidStr then
			return true
		end
		local ok, a = pcall(function()
			return inst:GetAttributes()
		end)
		if ok and type(a) == "table" then
			for k in pairs(a) do
				local kl = lower(k)
				if kl:find("runner", 1, true) or kl:find("intruder", 1, true) or kl:find("knocker", 1, true) then
					return true
				end
			end
		end
		return false
	end

	local function walk(inst, depth)
		if tracks >= DYN_MAX_MODELS or depth > DYN_MAX_DEPTH then
			return
		end
		if not isInst(inst) then
			return
		end
		if inst == Workspace.CurrentCamera then
			return
		end
		if chr and (inst == chr) then
			return
		end
		if chr then
			local ok, d = pcall(function()
				return inst:IsDescendantOf(chr)
			end)
			if ok and d then
				return
			end
		end
		if isOwnCar(inst) then
			return
		end
		if isA(inst, "Terrain") then
			return
		end
		local nm = lower(tostring(inst.Name))
		if SKIP_CONTAINERS[nm] and (isA(inst, "Folder") or isA(inst, "Model")) then
			return
		end
		if underRuns(inst) and isSelfRunFolder(inst) then
			return
		end

		if isA(inst, "Model") then
			local pos = instPos(inst)
			if pos then
				tracks = tracks + 1
				local prev = Esp.dynSeen[inst]
				local dNow = nil
				if carPos then
					local cx, cy, cz = pos.X - carPos.X, pos.Y - carPos.Y, pos.Z - carPos.Z
					dNow = math.sqrt(cx * cx + cy * cy + cz * cz)
				end
				local moving = false
				if prev and prev.pos then
					local dx = pos.X - prev.pos.X
					local dz = pos.Z - prev.pos.Z
					local horiz = math.sqrt(dx * dx + dz * dz)
					moving = horiz > DYN_MOVE
					local closer = (dNow and prev.dist and (prev.dist - dNow) > DYN_CLOSER) == true
					local behind = false
					if carPos and forward and dNow and dNow < DYN_NEAR then
						local vx, vz = pos.X - carPos.X, pos.Z - carPos.Z
						local vl = math.sqrt(vx * vx + vz * vz)
						if vl > 0.01 then
							behind = (forward.X * (vx / vl) + forward.Z * (vz / vl)) < -0.3
						end
					end
					if moving and (closer or behind) and not known[inst] and not marked[inst] then
						marked[inst] = true
						suspects[#suspects + 1] = {
							model = inst,
							name = "疑似" .. tostring(inst.Name),
							baseName = tostring(inst.Name),
							kind = "monster",
							pos = pos,
							dist = dNow,
							suspect = true,
							by = "动态",
						}
					end
				end
				seenNew[inst] = { pos = pos, at = now(), carPos = carPos, dist = dNow }
				topAll[#topAll + 1] = {
					name = tostring(inst.Name),
					cls = className(inst),
					dist = dNow,
					humanoid = hasHumanoid(inst),
					moving = moving,
					inRuns = underRuns(inst),
				}
			end
		end

		local okC, kids = pcall(function()
			return inst:GetChildren()
		end)
		if okC and type(kids) == "table" then
			for i = 1, #kids do
				walk(kids[i], depth + 1)
			end
		end
	end

	local okW, kids = pcall(function()
		return Workspace:GetChildren()
	end)
	if okW and type(kids) == "table" then
		for i = 1, #kids do
			walk(kids[i], 1)
		end
	end

	table.sort(topAll, function(a, b)
		if a.dist and b.dist then
			return a.dist < b.dist
		end
		return a.dist ~= nil
	end)
	Esp.suspectTop = {}
	for i = 1, math.min(#topAll, 12) do
		Esp.suspectTop[i] = topAll[i]
	end

	Esp.dynSeen = seenNew
	Esp.suspects = suspects
	Esp.dynTracks = tracks
	Esp.dynNames = shortNames(suspects, 4)
end

-- 找标记要挂的 BasePart：自己是零件就用自己；Model 先用 PrimaryPart，再找第一个 BasePart；找不到就不建标记
local function findAdornee(inst)
	if not inst then
		return nil
	end
	if isA(inst, "BasePart") then
		return inst
	end
	if isA(inst, "Model") or isA(inst, "Folder") then
		local okP, pp = pcall(function()
			return inst.PrimaryPart
		end)
		if okP and pp and isA(pp, "BasePart") then
			return pp
		end
		local okF, part = pcall(function()
			return inst:FindFirstChildWhichIsA("BasePart", true)
		end)
		if okF and part and isA(part, "BasePart") then
			return part
		end
	end
	return nil
end

-- v1.9.5：描边 + 半透明
--   Highlight：填充 0.8（更淡）、轮廓透明度看 Cfg.espOutline（0.2 / 关掉=1），整只怪（Model）都描一圈
--   名字：BillboardGui 从 190x30 缩到 128x18，文字透明度 0.3，文字描边（黑）透明度 0.55
local function makeMark(ent)
	local adornee = findAdornee(ent.model)
	if not adornee then
		return nil
	end
	local col = (ent.kind == "monster") and Color3.fromHex("#ff3b30") or Color3.fromHex("#ffb020")
	local mark = { kind = ent.kind, name = ent.name, adornee = adornee }
	local hlTarget = adornee
	if isA(ent.model, "Model") then
		hlTarget = ent.model
	end
	pcall(function()
		local hl = Instance.new("Highlight")
		hl.Name = "DnsHelperHL"
		hl.Adornee = hlTarget
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.FillColor = col
		hl.FillTransparency = 0.8
		hl.OutlineColor = col
		hl.OutlineSize = 2
		hl.OutlineTransparency = Cfg.espOutline and 0.2 or 1
		hl.Parent = adornee
		mark.hl = hl
	end)
	pcall(function()
		local bg = Instance.new("BillboardGui")
		bg.Name = "DnsHelperTag"
		bg.Adornee = adornee
		bg.AlwaysOnTop = true
		bg.MaxDistance = 0
		bg.StudsOffset = Vector3.new(0, 4, 0)
		bg.Size = UDim2.new(0, 128, 0, 18)
		bg.Parent = adornee
		local lb = Instance.new("TextLabel")
		lb.Name = "DnsHelperText"
		lb.BackgroundTransparency = 1
		lb.Size = UDim2.new(1, 0, 1, 0)
		lb.TextScaled = true
		lb.TextColor3 = col
		lb.TextTransparency = 0.3
		lb.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
		lb.TextStrokeTransparency = 0.55
		lb.Text = ent.name
		lb.Parent = bg
		mark.bg = bg
		mark.label = lb
	end)
	return mark
end

-- v1.9.5：描边开关一变，把已经贴上的标记一起改（全局函数，不占主块 local 名额）
EspRefreshOutline = function()
	local a = Cfg.espOutline and 0.2 or 1
	for _, m in pairs(Esp.marks) do
		if m.hl then
			pcall(function()
				m.hl.OutlineTransparency = a
			end)
		end
	end
end

local function killMark(m)
	if not m then
		return
	end
	if m.hl then
		pcall(function()
			m.hl:Destroy()
		end)
	end
	if m.bg then
		pcall(function()
			m.bg:Destroy()
		end)
	end
end

local function syncMarks(list)
	local alive = {}
	for i = 1, #list do
		local e = list[i]
		alive[e.model] = true
		local m = Esp.marks[e.model]
		if not m then
			m = makeMark(e)
			if m then
				Esp.marks[e.model] = m
			end
		end
		if m and m.label then
			local tag
			if e.kind == "monster" then
				tag = e.suspect and "怪（猜）" or "怪"
			else
				tag = "路障"
			end
			local txt = e.name .. " · " .. tag .. " · " .. fmtMeters(e.dist)
			pcall(function()
				m.label.Text = txt
			end)
		end
	end
	for model, m in pairs(Esp.marks) do
		if not alive[model] then
			killMark(m)
			Esp.marks[model] = nil
		end
	end
end

local function clearMarks()
	for _, m in pairs(Esp.marks) do
		killMark(m)
	end
	Esp.marks = {}
end

--------------------------------------------------------------------------------
-- v1.9：左下角进度 / 速度悬浮窗（照 B 站「Route1610 v99 Toolkit」菜单里的显示项）
-- 样子：上行状态（已停止 / 自动开车中 / 冲线中），下行「进度: 0.0% | 速度: 0」
--------------------------------------------------------------------------------
HudProgApply = function()
	if HudProg.gui then
		return true
	end
	local parent = nil
	if type(gethui) == "function" then
		local ok, g = pcall(gethui)
		if ok and g then
			parent = g
		end
	end
	if not parent then
		local ok, pg = pcall(function()
			return LocalPlayer:FindFirstChildOfClass("PlayerGui")
		end)
		if ok and pg then
			parent = pg
		end
	end
	if not parent then
		return false
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "DnsProgHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 999
	gui.IgnoreGuiInset = true

	local box = Instance.new("Frame")
	box.Name = "Box"
	box.AnchorPoint = Vector2.new(0, 1)
	box.Position = UDim2.new(0, 10, 1, -14)
	box.Size = UDim2.new(0, 190, 0, 46)
	box.BackgroundColor3 = Color3.fromRGB(8, 8, 10)
	box.BackgroundTransparency = 0.30
	box.BorderSizePixel = 0
	box.Parent = gui
	pcall(function()
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = box
	end)
	pcall(function()
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(200, 170, 60)
		stroke.Thickness = 1.2
		stroke.Parent = box
	end)

	local main = Instance.new("TextLabel")
	main.Name = "Main"
	main.Size = UDim2.new(1, 0, 0, 24)
	main.Position = UDim2.new(0, 0, 0, 2)
	main.TextScaled = true
	main.BackgroundTransparency = 1
	main.TextColor3 = Color3.fromRGB(255, 250, 235)
	main.Text = "已停止"
	main.Parent = box

	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.Size = UDim2.new(1, 0, 0, 16)
	sub.Position = UDim2.new(0, 0, 0, 26)
	sub.TextScaled = true
	sub.BackgroundTransparency = 1
	sub.TextColor3 = Color3.fromRGB(255, 214, 120)
	sub.Text = "进度: 0.0% | 速度: 0"
	sub.Parent = box

	gui.Parent = parent
	HudProg.gui = gui
	HudProg.label = main
	HudProg.sub = sub
	HudProg.on = true
	HudProg.lastMain = ""
	HudProg.lastSub = ""
	return true
end

HudProgUpdate = function()
	if Cfg.hudProg and not HudProg.gui and not STOPPED then
		pcall(HudProgApply)
	end
	local mainText, subText
	if Wish.finish.running then
		mainText = "冲线中 · 剩 " .. fmtMeters(Wish.finish.rem or 0)
	elseif Drive.running then
		mainText = "自动开车中"
	elseif Cfg.autoGas or Cfg.boost or Pre.wantBoost then
		mainText = "人工驾驶 · 辅助开着"
	else
		mainText = "已停止"
	end
	local pct = (Road.ok and tonumber(Road.progress) or 0) * 100
	local spd = Car.has and (Car.speed or 0) or 0
	subText = string.format("进度: %.1f%% | 速度: %.0f", pct, spd)
	local changedMain = mainText ~= HudProg.lastMain
	local changedSub = subText ~= HudProg.lastSub
	HudProg.lastMain = mainText
	HudProg.lastSub = subText
	if not HudProg.gui then
		return
	end
	if changedMain and HudProg.label then
		pcall(function()
			HudProg.label.Text = mainText
		end)
		HudProg.updates = HudProg.updates + 1
	end
	if changedSub and HudProg.sub then
		pcall(function()
			HudProg.sub.Text = subText
		end)
		HudProg.updates = HudProg.updates + 1
	end
end

HudProgDestroy = function()
	if HudProg.gui then
		pcall(function()
			HudProg.gui:Destroy()
		end)
	end
	HudProg.gui = nil
	HudProg.label = nil
	HudProg.sub = nil
	HudProg.on = false
	HudProg.lastMain = ""
	HudProg.lastSub = ""
end

--------------------------------------------------------------------------------
-- v1.9：结算 / 奖励被动记录（只读，不改任何东西；照 clean_main.luau 的 G.DNS_LOG）
-- 听 Rewards、RunEvent（kind 是 Finished / Board 才记）、自己那条 Runs 的 State 变化。
--------------------------------------------------------------------------------
function rewardBrief(v)
	local ok, s = pcall(function()
		if type(v) == "string" then
			return v
		end
		if type(v) == "number" or type(v) == "boolean" then
			return tostring(v)
		end
		if type(v) == "table" then
			local parts = {}
			for k, x in pairs(v) do
				parts[#parts + 1] = tostring(k) .. "=" .. (type(x) == "table" and "{...}" or tostring(x))
				if #parts >= 12 then
					break
				end
			end
			return table.concat(parts, ", ")
		end
		return tostring(v)
	end)
	if not ok then
		return tostring(v)
	end
	s = tostring(s)
	if #s > 180 then
		s = string.sub(s, 1, 177) .. "..."
	end
	return s
end

RewardLogInit = function()
	local rg = Diag.reward
	local function push(src, text)
		rg.n = rg.n + 1
		rg.list[#rg.list + 1] = { t = os.clock(), src = src, text = tostring(text or "") }
		if #rg.list > 60 then
			table.remove(rg.list, 1)
		end
	end
	if not rg.hooked then
		local RemotesMod = nil
		pcall(function()
			if G.Shared then
				RemotesMod = require(G.Shared.Remotes)
			end
		end)
		local function findEv(name)
			local r = nil
			if RemotesMod then
				pcall(function()
					r = RemotesMod.event(name)
				end)
			end
			if not r then
				r = G.remotes and G.remotes[name] or nil
			end
			return r
		end
		local hooked = 0
		local rew = findEv("Rewards")
		if rew then
			local ok = pcall(function()
				rew.OnClientEvent:Connect(function(a1)
					if not STOPPED then
						push("Rewards", rewardBrief(a1))
					end
				end)
			end)
			if ok then
				hooked = hooked + 1
			end
		end
		local rev = findEv("RunEvent")
		if rev then
			local ok = pcall(function()
				rev.OnClientEvent:Connect(function(a1)
					if STOPPED then
						return
					end
					local kind = type(a1) == "table" and tostring(a1.kind or "") or ""
					if kind == "Finished" or kind == "Board" then
						push("RunEvent:" .. kind, rewardBrief(a1))
					end
				end)
			end)
			if ok then
				hooked = hooked + 1
			end
		end
		rg.hooked = hooked > 0
		rg.msg = hooked > 0 and ("在听 " .. hooked .. " 个远程：Rewards / RunEvent") or "没找到 Rewards / RunEvent 远程"
		print("[不要停止助手] 奖励记录：" .. rg.msg)
	end
	if not rg.stateHooked then
		task.spawn(function()
			local runs = nil
			pcall(function()
				runs = Workspace:FindFirstChild("Runs")
			end)
			if not runs then
				pcall(function()
					runs = Workspace:WaitForChild("Runs", 60)
				end)
			end
			if not runs or STOPPED then
				return
			end
			local my = nil
			pcall(function()
				my = runs:WaitForChild(tostring(LocalPlayer.UserId), 30)
			end)
			if not my then
				return
			end
			rg.stateHooked = true
			pcall(function()
				my:GetAttributeChangedSignal("State"):Connect(function()
					if STOPPED then
						return
					end
					push("State", tostring(my:GetAttribute("State") or "") .. " · carS=" .. tostring(my:GetAttribute("CarS")))
				end)
			end)
		end)
	end
end

-- 扫一遍：ESP 标记、最近距离、名字汇总都在这里更新
TickScan = function(force)
	local t = now()
	if not force and (t - Esp.lastScan) < 0.4 then
		return
	end
	Esp.lastScan = t

	local want = Cfg.espMonster or Cfg.espHazard or Cfg.dynTrack or Pre.needScan
	if not want then
		if next(Esp.marks) then
			clearMarks()
		end
		Esp.monsters = {}
		Esp.hazards = {}
		Esp.suspects = {}
		Esp.suspectTop = {}
		Wish.scan.on = false
		Wish.scan.nearest = nil
		Wish.scan.nearestDist = nil
		Wish.scan.nearestBear = ""
		Wish.scan.msg = "没开扫描"
		return
	end

	local list, done, partial, visited, ms = scanEntities(force)

	local known = {}
	local monsters, hazards
	if done then
		monsters, hazards = {}, {}
		for i = 1, #list do
			local e = list[i]
			known[e.model] = true
			if e.kind == "monster" then
				monsters[#monsters + 1] = e
			else
				hazards[#hazards + 1] = e
			end
		end
	else
		-- 没扫完：保留上一轮结果不清空
		monsters = Esp.monsters or {}
		hazards = Esp.hazards or {}
		for i = 1, #monsters do
			known[monsters[i].model] = true
		end
		for i = 1, #hazards do
			known[hazards[i].model] = true
		end
	end

	tickDyn(known)

	-- 疑似怪合并进怪列表，一起排序、一起贴标记
	for i = 1, #Esp.suspects do
		local s = Esp.suspects[i]
		if not known[s.model] then
			monsters[#monsters + 1] = s
		end
	end

	table.sort(monsters, function(a, b)
		if a.dist and b.dist then
			return a.dist < b.dist
		end
		return a.dist ~= nil
	end)
	table.sort(hazards, function(a, b)
		if a.dist and b.dist then
			return a.dist < b.dist
		end
		return a.dist ~= nil
	end)
	Esp.monsters = monsters
	Esp.hazards = hazards
	Esp.scanned = visited
	Esp.monsterNames = shortNames(monsters, 5)
	Esp.hazardNames = shortNames(hazards, 5)

	-- v1.9.5：Roblox 同一时间只画 31 个 Highlight，多了的看不见（1.9.4 有 49 个，后一半根本没画出来）
	-- 这边怪最多 10 个、路障最多 18 个，都按距离近的优先
	local show = {}
	local monCap = math.min(#monsters, 10)
	local hazCap = math.min(#hazards, 18)
	if Cfg.espMonster then
		for i = 1, monCap do
			show[#show + 1] = monsters[i]
		end
	end
	if Cfg.espHazard then
		for i = 1, hazCap do
			show[#show + 1] = hazards[i]
		end
	end
	syncMarks(show)

	local near = monsters[1]
	if near then
		Wish.scan.nearest = near.name
		Wish.scan.nearestDist = near.dist
		Wish.scan.nearestBear = Lib.bearingOf(near.pos)
		Esp.everFound = Esp.everFound + 1
	else
		Wish.scan.nearest = nil
		Wish.scan.nearestDist = nil
		Wish.scan.nearestBear = ""
	end

	Wish.scan.on = true
	Wish.scan.visited = visited
	Wish.scan.passed = visited
	Wish.scan.at = now()
	Wish.scan.ms = ms or 0
	Wish.scan.full = Cfg.fullScan == true
	Wish.scan.partial = partial == true
	Wish.scan.cycles = Esp.scanCycles or 0
	Wish.scan.suspects = #Esp.suspects
	Wish.scan.scannedAt = Esp.scanAt or now()

	local bear = Wish.scan.nearestBear
	if near then
		Wish.scan.msg = string.format("全图扫描：看过 %d 个 · 一轮 %.0f 毫秒 · 完成 %d 次 · 怪 %d 个 · 最近 %s（%s）",
			visited, ms or 0, Wish.scan.cycles, #monsters, fmtDist(Wish.scan.nearestDist), bear ~= "" and bear or "—")
	else
		Wish.scan.msg = string.format("全图扫描：看过 %d 个 · 一轮 %.0f 毫秒 · 完成 %d 次 · 没扫到真怪（全图看了 %d 个）",
			visited, ms or 0, Wish.scan.cycles, visited)
	end
	if partial == true then
		Wish.scan.msg = Wish.scan.msg .. " · 本轮未扫完，沿用上次结果"
	end
end

--------------------------------------------------------------------------------
-- 诊断用的东西
--------------------------------------------------------------------------------
local function describeTable(t, maxN, depth, out, prefix)
	out = out or {}
	prefix = prefix or ""
	depth = depth or 0
	maxN = maxN or 30
	if type(t) ~= "table" then
		out[#out + 1] = prefix .. "不是表，是 " .. type(t) .. "：" .. tostring(t)
		return out
	end
	local keys = keysOf(t)
	local n = 0
	for i = 1, #keys do
		local k = keys[i]
		local v = t[k]
		n = n + 1
		if n > maxN then
			out[#out + 1] = prefix .. "…还有 " .. tostring(#keys - maxN) .. " 项"
			break
		end
		if type(v) == "table" and depth < 2 then
			out[#out + 1] = prefix .. tostring(k) .. " = {"
			describeTable(v, 12, depth + 1, out, prefix .. "  ")
			out[#out + 1] = prefix .. "}"
		else
			out[#out + 1] = prefix .. tostring(k) .. " = " .. tostring(v)
		end
	end
	if #keys == 0 then
		out[#out + 1] = prefix .. "（空表）"
	end
	return out
end

-- 模块表和字段名清单
local function probeModules()
	local rows = {}
	local function add(label, obj, note)
		rows[#rows + 1] = { label = label, ok = obj ~= nil, note = note or "" }
	end
	add("RoadPath", G.RoadPath, G.notes and G.notes.RoadPath or "")
	add("World", G.WorldCfg, G.notes and G.notes.World or "")
	add("CarController", G.CarController, G.notes and G.notes.CarController or "")
	add("CarInput", G.CarInput, G.notes and G.notes.CarInput or "")
	add("RunClient", G.RunClient, G.notes and G.notes.RunClient or "")
	Diag.modules = rows

	local parts = {}
	local function dumpMod(label, m)
		if type(m) ~= "table" then
			parts[#parts + 1] = label .. "：（没拿到）"
			return
		end
		local ks = keysOf(m)
		local items = {}
		for i = 1, #ks do
			local k = ks[i]
			local v = m[k]
			items[#items + 1] = tostring(k) .. ":" .. type(v)
			if #items >= 28 then
				items[#items + 1] = "…共 " .. #ks .. " 项"
				break
			end
		end
		parts[#parts + 1] = label .. "：" .. table.concat(items, "  ")
	end
	dumpMod("RoadPath", G.RoadPath)
	dumpMod("CarController", G.CarController)
	dumpMod("CarInput", G.CarInput)
	dumpMod("RunClient", G.RunClient)
	Diag.clientKeys = table.concat(parts, "\n")

	-- 路网表
	Diag.roadKeys = {}
	local extra = {}
	if type(G.road) == "table" then
		local ks = keysOf(G.road)
		for i = 1, #ks do
			local k = ks[i]
			local v = G.road[k]
			if type(v) == "table" then
				Diag.roadKeys[#Diag.roadKeys + 1] = tostring(k) .. "（表，"
					.. tostring(#v) .. " 项 / " .. tostring(countKeys(v)) .. " 个键）"
			else
				Diag.roadKeys[#Diag.roadKeys + 1] = tostring(k) .. " = " .. tostring(v)
			end
			if #Diag.roadKeys >= 24 then
				break
			end
		end
	else
		Diag.roadKeys[1] = "（没拿到路网表）"
	end
	Diag.roadExtra = table.concat(extra, "\n")
end

-- Workspace 的目录长什么样（顶层往下 2–3 层，每行标人形 / 属性 / 疑似名 / 标签，总行数封顶 90）
local function probeWorldTree()
	local lines = {}
	local MAX_LINES = 90
	local okW, kids = pcall(function()
		return Workspace:GetChildren()
	end)
	if not okW or type(kids) ~= "table" then
		return "（读不到 Workspace 的子级）"
	end

	local function tagsOf(inst)
		if not CollectionService then
			return {}
		end
		local ok, tags = pcall(function()
			return CollectionService:GetTags(inst)
		end)
		if ok and type(tags) == "table" then
			return tags
		end
		return {}
	end

	local function annotate(inst)
		local marks = {}
		if isA(inst, "Model") then
			local ok, hm = pcall(function()
				return inst:FindFirstChildOfClass("Humanoid")
			end)
			if ok and hm then
				marks[#marks + 1] = "[人形]"
			end
		end
		local a = attrsOf(inst, 2)
		if #a > 0 then
			marks[#marks + 1] = "[属性: " .. table.concat(a, ", ") .. "]"
		end
		local _, w = classifyName(inst.Name)
		if w then
			marks[#marks + 1] = "[疑似名: " .. tostring(w) .. "]"
		end
		local tags = tagsOf(inst)
		if #tags > 0 then
			local t = {}
			for i = 1, math.min(#tags, 2) do
				t[#t + 1] = tostring(tags[i])
			end
			marks[#marks + 1] = "[标签: " .. table.concat(t, ", ") .. "]"
		end
		return table.concat(marks, " ")
	end

	local function walk(inst, depth)
		if #lines >= MAX_LINES or depth > 3 then
			return
		end
		local note = annotate(inst)
		local line = tostring(inst.Name) .. ":" .. className(inst)
		if note ~= "" then
			line = line .. " " .. note
		end
		lines[#lines + 1] = line

		local okC, ck = pcall(function()
			return inst:GetChildren()
		end)
		if okC and type(ck) == "table" then
			local perLayer = (depth == 1) and 12 or 8
			local n = 0
			for i = 1, #ck do
				if n >= perLayer then
					break
				end
				walk(ck[i], depth + 1)
				n = n + 1
			end
		end
	end

	for i = 1, #kids do
		if #lines >= MAX_LINES then
			break
		end
		if kids[i] ~= Workspace.CurrentCamera then
			walk(kids[i], 1)
		end
	end
	if #lines == 0 then
		return "（Workspace 是空的）"
	end
	return table.concat(lines, "\n")
end

local function probeChassis()
	local lines = {}
	lines[#lines + 1] = "Car.has = " .. tostring(Car.has) .. " · " .. Car.msg
	if Car.chassis then
		lines[#lines + 1] = "chassis = " .. fullName(Car.chassis) .. "（" .. className(Car.chassis) .. "）"
		local a = attrsOf(Car.chassis, 20)
		lines[#lines + 1] = "属性 = " .. (#a > 0 and table.concat(a, "  ") or "（没有自定义属性）")
	end
	lines[#lines + 1] = "runState = " .. (Car.runState ~= "" and Car.runState or "（空）")
	if type(Car.tune) == "table" then
		lines[#lines + 1] = "rig.Tune = {"
		local t = describeTable(Car.tune, 14, 0, {}, "  ")
		for i = 1, #t do
			lines[#lines + 1] = t[i]
		end
		lines[#lines + 1] = "}"
	else
		lines[#lines + 1] = "rig.Tune：没拿到（没上车或者 CarController.rig() 不给）"
	end
	if G.CarController then
		local okS, st = pcall(function()
			return G.CarController.state
		end)
		if okS and type(st) == "table" then
			lines[#lines + 1] = "CarController.state 的键 = " .. table.concat(keysOf(st), ", ")
		end
	end
	Diag.chassisRows = lines
	return table.concat(lines, "\n")
end

local function probeAll(force)
	bindGame(force or true)
	collectRemotes()
	refreshCar()
	TickScan(true)
	if PreProbe then
		pcall(PreProbe, true)
	end
	probeModules()
	Diag.pathText = probeWorldTree()
	Diag.tuneText = probeChassis()

	local ent = {}
	ent[#ent + 1] = "怪：" .. (Esp.monsterNames ~= "" and Esp.monsterNames or "（没扫到）")
	ent[#ent + 1] = "路障：" .. (Esp.hazardNames ~= "" and Esp.hazardNames or "（没扫到）")
	ent[#ent + 1] = "疑似（动态追踪）：" .. (Esp.dynNames ~= "" and Esp.dynNames or "（没有）")
	Diag.entityRows = ent
	Diag.report = nil
	return true
end

BuildReport = function()
	local lines = {}
	lines[#lines + 1] = "=== 不要停止助手 v" .. VERSION .. " 诊断报告 ==="
	lines[#lines + 1] = "时间 " .. os.date("%Y-%m-%d %H:%M:%S") .. " · PlaceId " .. tostring(game.PlaceId) .. " · 执行器 " .. executorName()
	lines[#lines + 1] = string.format("统计：诊断事件 %d 条（环形存 %d）· 反作弊触发 %d 次（类型 %d 种）· 脚本写入 %d 次 · 错误 %d 次",
		tonumber(Diag.evSeq) or 0, #(Diag.events or {}), tonumber(Wish.ac.n) or 0, countKeys(Wish.ac.counts or {}),
		tonumber(Wish.ac.writes) or 0, tonumber(Diag.lastErrN) or 0)
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 模块 ——"
	for i = 1, #Diag.modules do
		local m = Diag.modules[i]
		lines[#lines + 1] = string.format("%s %s%s", m.ok and "有" or "缺", m.label, (m.note ~= "" and ("  ※ " .. m.note) or ""))
	end
	if #G.missing > 0 then
		lines[#lines + 1] = "缺的东西：" .. table.concat(G.missing, "；")
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 路网 ——"
	lines[#lines + 1] = Road.msg .. " · length=" .. tostring(Road.len)
	for i = 1, #Diag.roadKeys do
		lines[#lines + 1] = "  " .. Diag.roadKeys[i]
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 模块上的字段 ——"
	lines[#lines + 1] = Diag.clientKeys
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 车 ——"
	lines[#lines + 1] = Diag.tuneText
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 当前路面位置 ——"
	lines[#lines + 1] = string.format("s=%.1f / %.1f · 进度 %.1f%% · 离线 %.1f 格 · 切线 (%.2f, %.2f)", Road.s, Road.len, Road.progress * 100, Road.off or -1, Road.tx, Road.tz)
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— Workspace 目录 ——"
	lines[#lines + 1] = Diag.pathText
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 扫到的实体（按名字关键词 + 动态追踪）——"
	for i = 1, #Diag.entityRows do
		lines[#lines + 1] = Diag.entityRows[i]
	end
	-- 全图扫描状态 + 最近怪方位
	lines[#lines + 1] = Wish.scan.msg or "还没扫"
	if Wish.scan.nearest then
		local bear = Wish.scan.nearestBear ~= "" and Wish.scan.nearestBear or "—"
		lines[#lines + 1] = "最近怪：" .. tostring(Wish.scan.nearest) .. " · " .. fmtDist(Wish.scan.nearestDist) .. " · " .. bear
	end
	if Esp.suspectTop and #Esp.suspectTop > 0 then
		lines[#lines + 1] = "可疑模型 top N（名字 / 类 / 距离 / 人形 / 在动 / 在Runs）："
		for i = 1, #Esp.suspectTop do
			local s = Esp.suspectTop[i]
			lines[#lines + 1] = string.format("  · %s（%s）%s 人形=%s 在动=%s 在Runs=%s",
				tostring(s.name), tostring(s.cls),
				s.dist and string.format(" 距 %.0f 格", s.dist) or "",
				tostring(s.humanoid), tostring(s.moving), tostring(s.inRuns))
		end
	end
	local function dumpList(tag, list, maxN)
		for i = 1, math.min(#list, maxN or 12) do
			local e = list[i]
			lines[#lines + 1] = string.format("  %s %s（%s）%s", e.kind == "monster" and "怪" or "障", tostring(e.name), fullName(e.model), e.dist and string.format(" 距 %.0f", e.dist) or "")
		end
		if #list == 0 then
			lines[#lines + 1] = tag .. "（没扫到）"
		end
	end
	dumpList("怪：", Esp.monsters, 10)
	dumpList("路障：", Esp.hazards, 10)
	if #Esp.suspects > 0 then
		lines[#lines + 1] = "疑似怪（动态追踪）：" .. tostring(#Esp.suspects) .. " 个，这轮看了 " .. tostring(Esp.dynTracks) .. " 个模型"
		for i = 1, math.min(#Esp.suspects, 10) do
			local e = Esp.suspects[i]
			lines[#lines + 1] = string.format("  猜 %s（%s）%s", tostring(e.name), fullName(e.model), e.dist and string.format(" 距 %.0f", e.dist) or "")
		end
	else
		lines[#lines + 1] = "疑似怪（动态追踪）：没有；这轮看了 " .. tostring(Esp.dynTracks) .. " 个模型"
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— ReplicatedStorage 里的远程（" .. tostring(countKeys(G.remotes)) .. " 个）——"
	lines[#lines + 1] = #Diag.remoteRows > 0 and table.concat(Diag.remoteRows, "、") or "（没找到 RemoteEvent / RemoteFunction）"
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 预装功能检测 ——"
	if #Pre.items == 0 then
		lines[#lines + 1] = "（还没注册预装项）"
	else
		for i = 1, #Pre.items do
			local def = Pre.items[i]
			local defName = tostring(def.name or def.desc or def.id or "（未命名）")
			if def.detected then
				lines[#lines + 1] = string.format("[检测到] %s · 方法：%s · 依据：%s · 开关：%s · 状态：%s%s",
					defName, tostring(def.method or "（没写）"), tostring(def.why or "（没写）"),
					def.on and "开" or "关", tostring(def.ui or "—"),
					(def.remoteUsed and (" · 远程：" .. tostring(def.remoteUsed))) or "")
			else
				local why = def.lastWhy or def.why or "没检测到"
				lines[#lines + 1] = string.format("[没检测到] %s · 方法：%s · 现在：%s",
					defName, tostring(def.method or "（没写）"), tostring(why))
			end
		end
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 开关 ——"
	lines[#lines + 1] = string.format("自动开车=%s（%s） 上限=%d 过弯收油=%s 防卡=%s | 自动油门=%s 速度上限=%d 加力=%s×%.1f | 怪ESP=%s 路障ESP=%s 描边=%s 动态追踪=%s | 车穿墙=%s | 去雾=%s",
		tostring(Cfg.autoDrive), Cfg.driveMode, math.floor(Cfg.maxSpeed), tostring(Cfg.cornerBrake), tostring(Cfg.stuckFix),
		tostring(Cfg.autoGas), math.floor(Cfg.speedCap), tostring(Cfg.boost), Cfg.boostMul,
		tostring(Cfg.espMonster), tostring(Cfg.espHazard), tostring(Cfg.espOutline), tostring(Cfg.dynTrack),
		tostring(Cfg.carNoclip),
		tostring(Cfg.noFog))
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 怪物 / 追逐者候选 ——"
	local function instPos(inst)
		if not isInst(inst) then
			return nil
		end
		local ok, p = pcall(function()
			if inst:IsA("BasePart") then
				return inst.Position
			end
			local pp = inst.PrimaryPart
			if pp then
				return pp.Position
			end
			local ch = inst:FindFirstChild("Chassis", true)
			if ch then
				return ch.Position
			end
			local first = inst:FindFirstChildWhichIsA("BasePart", true)
			return first and first.Position or nil
		end)
		if ok and p then
			return p
		end
		return nil
	end
	local function distTo(inst)
		if not Car.pos then
			return nil
		end
		local p = instPos(inst)
		if not p then
			return nil
		end
		return (p - Car.pos).Magnitude
	end
	local uidStr = tostring(LocalPlayer.UserId)
	local function attrsOfTable(inst)
		local ok, a = pcall(function()
			return inst:GetAttributes()
		end)
		if ok and type(a) == "table" then
			return a
		end
		return nil
	end
	local function isSelfRun(inst)
		if not isInst(inst) then
			return false
		end
		if uidStr ~= "nil" and tostring(inst.Name) == uidStr then
			return true
		end
		local a = attrsOfTable(inst)
		if a then
			for k in pairs(a) do
				local kl = lower(k)
				if kl:find("runner", 1, true) or kl:find("intruder", 1, true) or kl:find("knocker", 1, true) then
					return true
				end
			end
		end
		return false
	end

	local seen = {}
	local nC = 0
	local selfN = 0
	local function addCandidate(inst, note)
		if nC >= 20 or not isInst(inst) or seen[inst] then
			return
		end
		seen[inst] = true
		nC = nC + 1
		local d = distTo(inst)
		local attrs = attrsOf(inst, 8)
		local line = "  · " .. tostring(inst.Name) .. "（" .. className(inst) .. "）"
		if note and note ~= "" then
			line = line .. " " .. note
		end
		if #attrs > 0 then
			line = line .. " 属性 " .. table.concat(attrs, " ")
		end
		if d then
			line = line .. string.format(" 距 %.0f 格", d)
		end
		lines[#lines + 1] = line
	end

	-- Runs 下：自己的本局记录（不是怪模型）单独标注；其余才算追逐者候选
	local runs = Workspace:FindFirstChild("Runs")
	if runs then
		for _, c in pairs(runs:GetChildren()) do
			if isSelfRun(c) then
				selfN = selfN + 1
				local a = attrsOfTable(c) or {}
				local function av(v)
					return v == nil and "" or tostring(v)
				end
				lines[#lines + 1] = "  · " .. tostring(c.Name) .. "（" .. className(c) .. "） 自己的本局记录（不是怪），RunnerS=" .. av(a.RunnerS) .. " IntruderSpot=" .. av(a.IntruderSpot) .. "（追击者进度/状态，含义未确认）"
			else
				addCandidate(c, "Runs 子对象")
			end
		end
	end

	-- 全图扫描出来的真怪 / 动态疑似怪
	local function addEntity(e)
		if not e or not e.model or seen[e.model] then
			return
		end
		seen[e.model] = true
		nC = nC + 1
		local hm = hasHumanoid(e.model)
		local line = string.format("  · %s（%s）%s 人形=%s %s",
			tostring(e.name), className(e.model),
			e.dist and string.format(" 距 %.0f 格", e.dist) or "",
			tostring(hm),
			e.suspect and "（动态疑似）" or "（扫描命中）")
		lines[#lines + 1] = line
	end
	for i = 1, #Esp.monsters do
		addEntity(Esp.monsters[i])
	end
	for i = 1, #Esp.suspects do
		addEntity(Esp.suspects[i])
	end
	for inst in pairs(Wish.stuck.watched) do
		addCandidate(inst)
	end

	if #Esp.monsters == 0 and #Esp.suspects == 0 then
		lines[#lines + 1] = "没扫到真怪（全图扫了 " .. tostring(Esp.scanned or 0) .. " 个）"
	elseif nC == 0 and selfN > 0 then
		lines[#lines + 1] = "只看到自己的 Runs 记录，没有其他追逐者候选"
	end

	if G.RunClient then
		local okC, crew = pcall(function()
			return G.RunClient.crew and G.RunClient.crew()
		end)
		lines[#lines + 1] = "crew：" .. (okC and tostring(crew) or "（拿不到）")
		local okR, riding = pcall(function()
			return G.RunClient.riding and G.RunClient.riding()
		end)
		lines[#lines + 1] = "riding：" .. (okR and tostring(riding) or "（拿不到）")
	end
	if G.CarController and type(G.CarController.rideState) == "function" then
		local okS, rs = pcall(G.CarController.rideState)
		lines[#lines + 1] = "rideState：" .. (okS and tostring(rs) or "（拿不到）")
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— v1.4 状态 ——"
	local function v14(tag, msg)
		lines[#lines + 1] = tag .. "：" .. tostring(msg or "—")
	end
	v14("转圈", Wish.spin.msg)
	v14("输入接管", Wish.input.msg)
	v14("定时通关", Wish.timed.msg)
	v14("漂移", Wish.drift.msg)
	v14("飞天", Wish.fly.msg)
	if Wish.fly.diag ~= "" then
		v14("飞天诊断", Wish.fly.diag)
	end
	v14("卡怪", Wish.stuck.msg)
	v14("撞碎", Wish.smash.msg)
	if Wish.smash.detail ~= "" then
		v14("撞碎详情", Wish.smash.detail)
	end
	v14("开局初始化", Wish.anti.msg)
	v14("全图扫描", Wish.scan.msg)
	if Wish.scan.nearest then
		local bear = Wish.scan.nearestBear ~= "" and Wish.scan.nearestBear or "—"
		v14("最近怪", tostring(Wish.scan.nearest) .. " · " .. fmtDist(Wish.scan.nearestDist) .. " · " .. bear)
	else
		v14("最近怪", "没扫到")
	end
	lines[#lines + 1] = "去雾：重写 " .. tostring(Fog.rewrites or 0) .. " 次 · 被改回 " .. tostring(Fog.restores or 0) .. " 次"
	lines[#lines + 1] = "座位：" .. tostring(Car.seat or "未知")
	v14("配置", Wish.cfg.msg)
	lines[#lines + 1] = ""
	-- v1.7：全能诊断新增「实时快照 / 配置 / 性能」三段（复制报告这一拍的真实状态）
	lines[#lines + 1] = "—— 实时快照（复制报告这一拍）——"
	do
		local st = (G.CarController and G.CarController.state) or {}
		if type(st) ~= "table" then
			st = {}
		end
		lines[#lines + 1] = string.format("CarController.state：speed=%.1f throttle=%.2f brake=%.2f steer=%.2f gear=%s rpm=%.0f drifting=%s driftShare=%.2f handbrake=%s grounded=%s surface=%s handling=%s gearMode=%s",
			tonumber(st.speed) or 0, tonumber(st.throttle) or 0, tonumber(st.brake) or 0, tonumber(st.steer) or 0,
			tostring(st.gear), tonumber(st.rpm) or 0, tostring(st.drifting), tonumber(st.driftShare) or 0,
			tostring(st.handbrake), tostring(st.grounded), tostring(st.surface), tostring(st.handling), tostring(st.gearMode))
		local ch = Car.chassis
		if ch then
			local okP, p = pcall(function()
				return ch.Position
			end)
			local okV, v = pcall(function()
				return ch.AssemblyLinearVelocity
			end)
			local okA, av = pcall(function()
				return ch.Anchored
			end)
			local vm = 0
			if okV and v then
				local okM, m = pcall(function()
					return v.Magnitude
				end)
				vm = okM and (tonumber(m) or 0) or 0
			end
			local py = 0
			if okP and p then
				py = tonumber(p.Y) or 0
			end
			lines[#lines + 1] = string.format("底盘：pos=%s · 速度=%.1f 格/秒 · Anchored=%s · Y=%.1f",
				okP and Diag.posText(p) or "—", vm, tostring(okA and av == true), py)
		end
		lines[#lines + 1] = string.format("Drive：running=%s armed=%s endStopping=%s endLatched=%s 模式=%s ticks=%d 卡死=%d 脱困=%d 提示=%s",
			tostring(Drive.running), tostring(Drive.armed), tostring(Drive.endStopping), tostring(Drive.endLatched),
			tostring(Cfg.driveMode), tonumber(Drive.ticks) or 0, tonumber(Drive.stuck) or 0, tonumber(Drive.nudges) or 0, tostring(Drive.lastMsg))
		lines[#lines + 1] = string.format("定时通关：on=%s 模式=%s 目标=%d 秒 · 已过 %.1f 秒 · 剩 %.1f 秒 / %.0f 格 · 要求 %.0f 格/秒 · 阶段=%s",
			tostring(Cfg.timedRun), tostring(Cfg.timedMode), math.floor(tonumber(Cfg.timedTarget) or 0),
			tonumber(Wish.timed.elapsed) or 0, tonumber(Wish.timed.remT) or 0, tonumber(Wish.timed.remD) or 0,
			tonumber(Wish.timed.want) or 0, tostring(Wish.timed.phase or "—"))
		lines[#lines + 1] = string.format("输入接管内部：mode=%s target=%.0f lat=%.2f heading=%.2f steer=%.2f throttle=%.2f brake=%.2f stuck=%.1f resets=%d errors=%d",
			tostring(Wish.input.mode), tonumber(Wish.input.target) or 0, tonumber(Wish.input.lat) or 0, tonumber(Wish.input.heading) or 0,
			tonumber(Wish.input.steer) or 0, tonumber(Wish.input.throttle) or 0, tonumber(Wish.input.brake) or 0,
			tonumber(Wish.input.stuck) or 0, tonumber(Wish.input.resets) or 0, tonumber(Drive.inputErrors) or 0)
		lines[#lines + 1] = string.format("转圈内部：mode=%s motor=%d weld=%d wc=%d cf=%d skipped=%d writes=%d turns=%.2f active=%s",
			tostring(Wish.spin.mode), tonumber(Wish.spin.motorN) or 0, tonumber(Wish.spin.weldN) or 0,
			tonumber(Wish.spin.wcN) or 0, tonumber(Wish.spin.cfN) or 0, tonumber(Wish.spin.skipped) or 0,
			tonumber(Wish.spin.writes) or 0, tonumber(Wish.spin.turns) or 0, tostring(Wish.spin.active))
		lines[#lines + 1] = string.format("穿墙内部：active=%s parts=%d reapply=%d ground=%d resticks=%d diff=%s by=%s",
			tostring(Cfg.carNoclip), tonumber(Wish.noclip.parts) or 0, tonumber(Wish.noclip.reapply) or 0,
			tonumber(Wish.noclip.groundCount) or 0, tonumber(Wish.noclip.resticks) or 0,
			NoClip.diff and string.format("%.2f", NoClip.diff) or "—", tostring(Wish.noclip.groundBy or ""))
		lines[#lines + 1] = string.format("漂移：active=%s phase=%s handbrake=%s count=%d exits=%d reason=%s",
			tostring(Wish.drift.active), tostring(Wish.drift.phase), tostring(Wish.drift.handbrake),
			tonumber(Wish.drift.count) or 0, tonumber(Wish.drift.exits) or 0, tostring(Wish.drift.reason))
		lines[#lines + 1] = string.format("飞天：mode=%s 直线=%s lifted=%s pullbacks=%d writeTries=%d anchorOK=%s anchorRestored=%d",
			tostring(Wish.fly.mode), tostring(Wish.fly.line == true), tostring(Wish.fly.lifted), tonumber(Wish.fly.pullbacks) or 0,
			tonumber(Wish.fly.writeTries) or 0, tostring(Wish.fly.anchorOK), tonumber(Wish.fly.anchorRestored) or 0)
		lines[#lines + 1] = string.format("卡怪：pinned=%d reapply=%d watched=%d runnerFound=%d selfSkipped=%d lockCF=%d cfLock=%d cfMoves=%d",
			tonumber(Wish.stuck.pinned) or 0, tonumber(Wish.stuck.reapply) or 0, countKeys(Wish.stuck.watched or {}),
			tonumber(Wish.stuck.runnerFound) or 0, tonumber(Wish.stuck.selfSkipped) or 0,
			countKeys(Wish.stuck.lockCF or {}), tonumber(Wish.stuck.cfLock) or 0, tonumber(Wish.stuck.cfMoves) or 0)
		lines[#lines + 1] = string.format("撞碎：running=%s phase=%s found=%d tried=%d changed=%d unchanged=%d far=%d range=%d scanN=%d",
			tostring(Wish.smash.running), tostring(Wish.smash.phase), tonumber(Wish.smash.found) or 0, tonumber(Wish.smash.tried) or 0,
			tonumber(Wish.smash.changed) or 0, tonumber(Wish.smash.unchanged) or 0, tonumber(Wish.smash.far) or 0,
			tonumber(Wish.smash.range) or 0, tonumber(Wish.smash.scanN) or 0)
		if Wish.smash.methodsTried and Wish.smash.methodsTried ~= "" then
			lines[#lines + 1] = "撞碎最近目标线索：" .. tostring(Wish.smash.methodsTried)
		end
		lines[#lines + 1] = string.format("全图扫描：on=%s cycles=%d scanned=%d ms=%.0f msg=%s",
			tostring(Wish.scan.on), tonumber(Wish.scan.cycles) or 0, tonumber(Wish.scan.visited) or 0,
			tonumber(Wish.scan.ms) or 0, tostring(Wish.scan.msg))
		lines[#lines + 1] = string.format("ESP：怪=%d 路障=%d 疑似=%d 扫过=%d 动态追踪看过=%d everFound=%d",
			#(Esp.monsters or {}), #(Esp.hazards or {}), #(Esp.suspects or {}), tonumber(Esp.scanned) or 0,
			tonumber(Esp.dynTracks) or 0, tonumber(Esp.everFound) or 0)
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 配置（Cfg 全量摘要）——"
	lines[#lines + 1] = string.format("自动开车=%s 模式=%s 上限=%d 过弯收油=%s 防卡=%s 到终点停=%s 终点高亮=%s 车头线=%s 线长=%d",
		tostring(Cfg.autoDrive), tostring(Cfg.driveMode), math.floor(Cfg.maxSpeed), tostring(Cfg.cornerBrake), tostring(Cfg.stuckFix),
		tostring(Cfg.stopAtEnd), tostring(Cfg.finishMark), tostring(Cfg.routeLine), math.floor(Cfg.routeLineDist))
	lines[#lines + 1] = string.format("自动油门=%s 限速=%d 加力=%s 倍率=%.1f 低调=%s 低调限速=%d",
		tostring(Cfg.autoGas), math.floor(Cfg.speedCap), tostring(Cfg.boost), Cfg.boostMul, tostring(Cfg.stealth), math.floor(Cfg.stealthSpeed))
	lines[#lines + 1] = string.format("怪ESP=%s 路障ESP=%s 描边=%s 动态追踪=%s 撞碎自动=%s 撞碎范围=%d",
		tostring(Cfg.espMonster), tostring(Cfg.espHazard), tostring(Cfg.espOutline), tostring(Cfg.dynTrack),
		tostring(Cfg.smashAuto), math.floor(Cfg.smashRange))
	lines[#lines + 1] = string.format("车穿墙=%s 去雾=%s 转圈=%s 转速=%d 漂移=%s 飞天=%s 飞天高度=%d 卡怪=%s 不触发=%s",
		tostring(Cfg.carNoclip), tostring(Cfg.noFog), tostring(Cfg.spin), math.floor(Cfg.spinSpeed),
		tostring(Cfg.drift), tostring(Cfg.flyAuto), math.floor(Cfg.flyHeight), tostring(Cfg.stuckMon), tostring(Cfg.noTrigger))
	lines[#lines + 1] = string.format("全图扫描=%s 扫描范围=%d 转弯前视=%d 重复喊间隔=%.1f 急停键=%s",
		tostring(Cfg.fullScan), math.floor(Cfg.scanRange), math.floor(Cfg.turnAhead), Cfg.turnRepeat, tostring(Cfg.panicKey))
	lines[#lines + 1] = string.format("飞天直线=%s 定时通关=%s 目标=%d秒 定时模式=%s 等待距离=%d格",
		tostring(Cfg.flyLine), tostring(Cfg.timedRun), math.floor(Cfg.timedTarget), tostring(Cfg.timedMode), math.floor(Cfg.timedHold))
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 性能 ——"
	local hbN = tonumber(Drive.hbN) or 0
	local hbAvg = hbN > 0 and ((tonumber(Drive.hbSum) or 0) / hbN) or 0
	local mem = 0
	pcall(function()
		mem = collectgarbage("count")
	end)
	lines[#lines + 1] = string.format("心跳：%d 拍 · 平均 %.1f ms · 最大 %.0f ms · Lua 内存 %.0f KB",
		hbN, hbAvg * 1000, (tonumber(Drive.hbMax) or 0) * 1000, mem)
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— v1.5 诊断记录（快照对比，最近 12 条）——"
	local evLines = Diag.eventsText and Diag.eventsText(12) or {}
	for i = 1, #evLines do
		lines[#lines + 1] = evLines[i]
	end
	local evinceLines = Diag.evinceText and Diag.evinceText() or {}
	for i = 1, #evinceLines do
		lines[#lines + 1] = "生效证据 · " .. evinceLines[i]
	end
	if Diag.lastErr and Diag.lastErr ~= "" then
		lines[#lines + 1] = "最近错误：" .. tostring(Diag.lastErr) .. "（共 " .. tostring(Diag.lastErrN or 0) .. " 次）"
	else
		lines[#lines + 1] = "最近错误：没有"
	end
	lines[#lines + 1] = ""
	if Wish.ac and Wish.ac.reportLines then
		local acLines = Wish.ac.reportLines()
		for i = 1, #acLines do
			lines[#lines + 1] = acLines[i]
		end
	end
	return table.concat(lines, "\n")
end

--------------------------------------------------------------------------------
-- Lib 导出：part3c / part3d 用 part2 这里的私有函数
--------------------------------------------------------------------------------
Lib.notify = notify
Lib.roadPoint = roadPoint
Lib.roadProject = roadProject
Lib.refreshCar = refreshCar
Lib.shortNames = shortNames
--------------------------------------------------------------------------------
-- v1.5 E2/E3：反作弊响应观察装置（Wish.ac）+ 快照对比式诊断记录（Diag）
-- 只读观察，不 hook 别人、不绕过；所有函数挂在已有表上，不新增顶层 local（slots 只有 2 个余量）
--------------------------------------------------------------------------------
Diag.clock = function(t)
	-- v1.6：t 是 now()（os.clock 单调秒），不能直接当 Unix 时间戳给 os.date；
	-- 用「距现在多少秒」换回墙上时钟（真机旧版把 29373 秒显示成 08:09:33，和报告时间 12:51 对不上）
	local nt = now()
	local tt = tonumber(t) or nt
	local delta = nt - tt
	if delta < 0 then
		delta = 0
	end
	local ok, s = pcall(os.date, "%H:%M:%S", os.time() - math.floor(delta))
	if ok and type(s) == "string" then
		return s
	end
	return string.format("%.1f", tt)
end

Diag.posText = function(p)
	if not p then
		return "—"
	end
	local ok, x, y, z = pcall(function()
		return p.X, p.Y, p.Z
	end)
	if ok and x ~= nil then
		return string.format("%.0f,%.0f,%.0f", x or 0, y or 0, z or 0)
	end
	return tostring(p)
end

Diag.rec = function(kind, from, to, note)
	local t = now()
	local ev = {
		t = t, time = Diag.clock(t), kind = tostring(kind or "?"),
		from = tostring(from), to = tostring(to), note = tostring(note or ""),
	}
	Diag.events = Diag.events or {}
	Diag.events[#Diag.events + 1] = ev
	while #Diag.events > 30 do
		table.remove(Diag.events, 1)
	end
	Diag.evSeq = (Diag.evSeq or 0) + 1
	Diag.evince = Diag.evince or {}
	Diag.evince[ev.kind] = ev
	-- 关键功能别名（生效证据按功能名查）
	if ev.kind == "漂移状态" and ev.to == "true" then
		Diag.evince["漂移"] = ev
	elseif ev.kind == "穿墙重贴" then
		Diag.evince["穿墙"] = ev
	elseif ev.kind == "撞碎" then
		Diag.evince["撞碎"] = ev
	elseif ev.kind == "输入接管" then
		Diag.evince["输入接管"] = ev
	end
	return ev
end

Diag.err = function(where, err)
	Diag.lastErr = tostring(where or "?") .. ": " .. tostring(err)
	Diag.lastErrAt = now()
	Diag.lastErrN = (Diag.lastErrN or 0) + 1
	Diag.rec("错误", tostring(where or "?"), tostring(err):sub(1, 80), "pcall 失败，不静默")
end

-- E3：每 0.1 秒抽一次可观测值，与上一拍对比，变了就记一条（不依赖内部计数器/回调）
Diag.tick = function()
	if STOPPED then
		return
	end
	local t = now()
	local cur = {}
	local ch = Car.chassis
	if ch then
		local okA, av = pcall(function()
			return ch.Anchored
		end)
		cur["锚定"] = okA and tostring(av == true) or "?"
	end
	local st = G.CarController and G.CarController.state
	if type(st) ~= "table" then
		st = {}
	end
	cur["漂移状态"] = tostring(st.drifting == true)
	local share = tonumber(st.driftShare) or 0
	cur["漂移滑移"] = share <= 0.05 and "无" or (share <= 0.2 and "小" or "大")
	cur["漂移手刹"] = tostring(st.handbrake == true)
	local spd = tonumber(st.speed) or tonumber(Car.speed) or 0
	cur["车速档"] = spd < 1 and "停" or (spd < 30 and "慢" or (spd < 120 and "中" or "快"))
	cur["开局状态"] = tostring(Car.runState or "")


	-- 开关状态
	cur["飞天开关"] = Cfg.flyAuto and "开" or "关"
	cur["穿墙开关"] = Cfg.carNoclip and "开" or "关"
	cur["转圈开关"] = Cfg.spin and "开" or "关"
	cur["自动开车"] = Cfg.autoDrive and "开" or "关"
	cur["输入接管"] = (Drive.running and Cfg.driveMode == "input") and "开" or "关"
	cur["漂移开关"] = Cfg.drift and "开" or "关"
	cur["卡怪开关"] = Cfg.stuckMon and "开" or "关"
	cur["自动油门"] = Cfg.autoGas and "开" or "关"
	cur["撞碎"] = (Wish.smash.running and "跑着" or "停")
		.. " " .. tostring(Wish.smash.changed or 0) .. "/" .. tostring(Wish.smash.found or 0)
	-- 穿墙 / 飞天 的计数变化（由 part3 镜像写入 Wish.noclip / Wish.fly.pullbacks）
	cur["穿墙重贴"] = tostring(Wish.noclip and Wish.noclip.reapply or 0)
	cur["飞天拉回"] = tostring(Wish.fly.pullbacks or 0)

	local keys = { "漂移状态", "漂移滑移", "漂移手刹", "车速档", "开局状态",
		"锚定", "飞天开关", "穿墙开关", "转圈开关", "自动开车", "输入接管", "漂移开关", "卡怪开关",
		"自动油门", "撞碎", "穿墙重贴", "飞天拉回" }
	if not Diag.snapSet or type(Diag.lastSnap) ~= "table" then
		Diag.lastSnap = cur
		Diag.snapSet = true
		if cur["漂移状态"] == "true" then
			Diag.evince = Diag.evince or {}
			Diag.evince["漂移"] = { t = t, time = Diag.clock(t), kind = "漂移状态", from = "true", to = "true", note = "首次采样已是 drifting=true" }
		end
		return
	end
	local prev = Diag.lastSnap
	for i = 1, #keys do
		local k = keys[i]
		local a = prev[k]
		local b = cur[k]
		if a ~= nil and b ~= nil and a ~= b then
			Diag.rec(k, a, b, "")
		end
	end
	Diag.lastSnap = cur
end

Diag.eventsText = function(maxN)
	local lines = {}
	local n = #(Diag.events or {})
	if n == 0 then
		return { "（还没有事件；可观测值和上一拍一样，或者还没开始采样）" }
	end
	local start = math.max(1, n - (maxN or 8) + 1)
	for i = start, n do
		local ev = Diag.events[i]
		local note = (ev.note ~= "" and ("  · " .. tostring(ev.note)) or "")
		lines[#lines + 1] = string.format("%s %s：%s → %s%s", ev.time, ev.kind, ev.from, ev.to, note)
	end
	return lines
end

Diag.evinceText = function()
	local e = Diag.evince or {}
	local out = {}
	local order = { { "漂移", "漂移" }, { "穿墙", "穿墙" }, { "撞碎", "撞碎" }, { "输入接管", "输入接管" } }
	for i = 1, #order do
		local ev = e[order[i][1]]
		if ev then
			out[#out + 1] = string.format("%s：最近 %s 生效（%s → %s）", order[i][2], tostring(ev.time), tostring(ev.from), tostring(ev.to))
		else
			out[#out + 1] = order[i][2] .. "：还没看到生效证据"
		end
	end
	return out
end

Wish.ac.write = function(what, pos, anchor)
	local a = Wish.ac
	a.writeLog = a.writeLog or {}
	a.writeLog[#a.writeLog + 1] = { t = now(), what = tostring(what or "?"), pos = pos, anchor = anchor }
	a.writes = (a.writes or 0) + 1
	while #a.writeLog > 24 do
		table.remove(a.writeLog, 1)
	end
end

Wish.ac.recent = function(secs)
	local a = Wish.ac
	local t = now()
	local out = {}
	local log = a.writeLog or {}
	for i = 1, #log do
		local w = log[i]
		if t - (w.t or 0) <= (secs or 3) then
			out[#out + 1] = w
		end
	end
	return out
end

-- v1.8：最近 secs 秒内有没有写过名字含 pat 的量（例如 "reset" 判断是不是自己刚调了 CarController.reset）
Wish.ac.hasRecent = function(pat, secs)
	local a = Wish.ac
	local log = a.writeLog or {}
	local t = now()
	for i = #log, 1, -1 do
		local w = log[i]
		if t - (w.t or 0) <= (secs or 1) and tostring(w.what or ""):find(pat, 1, true) then
			return true
		end
	end
	return false
end

Wish.ac.featsText = function(f)
	if type(f) ~= "table" then
		return "（没有功能状态）"
	end
	local names = {}
	if f.fly then names[#names + 1] = "飞天" end
	if f.noclip then names[#names + 1] = "穿墙" end
	if f.spin then names[#names + 1] = "视觉转圈" end
	if f.input then names[#names + 1] = "输入接管" end
	if f.drift then names[#names + 1] = "漂移" end
	if f.stuck then names[#names + 1] = "卡怪" end
	if f.smash then names[#names + 1] = "撞碎" end
	if f.autoDrive and not f.input then names[#names + 1] = "自动开车(物理)" end
	if f.autoGas then names[#names + 1] = "自动油门" end
	if #names == 0 then
		return "（都没开）"
	end
	return table.concat(names, "、")
end

Wish.ac.snapshot = function()
	local ch = Car.chassis
	local pos, velVec, vel, anchored = nil, nil, 0, false
	if ch then
		local okP, p = pcall(function()
			return ch.Position
		end)
		if okP and p then
			pos = p
		else
			local okC, cf = pcall(function()
				return ch.CFrame
			end)
			if okC and cf then
				pos = cf.Position
			end
		end
		local okV, v = pcall(function()
			return ch.AssemblyLinearVelocity
		end)
		if okV and v then
			velVec = v
			local okM, mg = pcall(function()
				return v.Magnitude
			end)
			vel = okM and (tonumber(mg) or 0) or 0
		end
		local okA, av = pcall(function()
			return ch.Anchored
		end)
		if okA then
			anchored = av == true
		end
	end
	if (not vel or vel == 0) and not velVec then
		vel = tonumber(Car.speed) or 0
	end
	local feats = {
		fly = Cfg.flyAuto == true,
		noclip = Cfg.carNoclip == true,
		spin = Cfg.spin == true,
		input = Drive.running == true and Cfg.driveMode == "input",
		drift = Cfg.drift == true,
		stuck = Cfg.stuckMon == true,
		smash = Wish.smash and Wish.smash.running == true,
		autoDrive = Drive.running == true,
		autoGas = Cfg.autoGas == true,
	}
	return {
		t = now(), pos = pos, velVec = velVec, vel = vel or 0, anchored = anchored,
		s = tonumber(Road.s) or 0, run = tostring(Car.runState or ""), feats = feats,
	}
end

Wish.ac.scanModules = function()
	local snap = { scripts = {}, gui = {}, remotes = {}, refs = {} }
	local function collectScripts(root, map)
		if not root then
			return
		end
		local ok, desc = pcall(function()
			return root:GetDescendants()
		end)
		if not ok or type(desc) ~= "table" then
			return
		end
		for i = 1, #desc do
			local d = desc[i]
			local okC, cls = pcall(className, d)
			if okC and (cls == "LocalScript" or cls == "Script" or cls == "ModuleScript") then
				local nm = tostring(d.Name)
				map[nm] = (map[nm] or 0) + 1
			end
		end
	end
	local okPS, ps = pcall(function()
		return LocalPlayer:FindFirstChild("PlayerScripts")
	end)
	if okPS then
		collectScripts(ps, snap.scripts)
	end
	local okPG, pg = pcall(function()
		return LocalPlayer:FindFirstChild("PlayerGui")
	end)
	if okPG then
		collectScripts(pg, snap.gui)
	end
	local okRS, desc = pcall(function()
		return ReplicatedStorage:GetDescendants()
	end)
	if okRS and type(desc) == "table" then
		for i = 1, #desc do
			local d = desc[i]
			local okC, cls = pcall(className, d)
			if okC and (cls == "RemoteEvent" or cls == "RemoteFunction") then
				snap.remotes[tostring(d.Name)] = true
			end
		end
	end
	snap.refs = {
		RunClient = G.RunClient, CarController = G.CarController, CarInput = G.CarInput,
		RoadPath = G.RoadPath, Client = G.Client, Rules = G.Rules, Shared = G.Shared,
	}
	return snap
end

Wish.ac.probe = function(reason)
	local a = Wish.ac
	a.probes = (a.probes or 0) + 1
	a.lastProbeAt = now()  -- v1.6：记录探测时间，fire 里 1 秒内只探一次
	if not a.baseline then
		local okB, b = pcall(a.scanModules)
		if okB and type(b) == "table" then
			a.baseline = b
		else
			Diag.err("反作弊探测:基线", b)
			return
		end
	end
	local ok, err = pcall(function()
		local cur = a.scanModules()
		local base = a.baseline
		local diffs = {}
		local function diffMap(tag, bm, cm)
			bm = bm or {}
			cm = cm or {}
			for nm, n in pairs(cm) do
				local bn = bm[nm]
				if bn == nil then
					diffs[#diffs + 1] = "新" .. tag .. "：" .. tostring(nm) .. ((n or 0) > 1 and ("×" .. tostring(n)) or "")
				elseif bn ~= n then
					diffs[#diffs + 1] = tag .. "数量变：" .. tostring(nm) .. " " .. tostring(bn) .. "→" .. tostring(n)
				end
			end
			for nm, bn in pairs(bm) do
				if cm[nm] == nil then
					diffs[#diffs + 1] = "少" .. tag .. "：" .. tostring(nm)
				end
			end
		end
		diffMap("脚本", base.scripts, cur.scripts)
		diffMap("GUI脚本", base.gui, cur.gui)
		base.remotes = base.remotes or {}
		for nm in pairs(cur.remotes or {}) do
			if not base.remotes[nm] then
				diffs[#diffs + 1] = "新远程：" .. tostring(nm)
			end
		end
		for nm in pairs(base.remotes) do
			if not (cur.remotes or {})[nm] then
				diffs[#diffs + 1] = "少远程：" .. tostring(nm)
			end
		end
		for k, v in pairs(base.refs or {}) do
			if (cur.refs or {})[k] ~= v then
				diffs[#diffs + 1] = "模块被换：" .. tostring(k)
			end
		end
		a.suspects = diffs
		a.suspectsAt = now()
		if #diffs > 0 then
			a.suspectText = table.concat(diffs, "；")
		else
			a.suspectText = "没发现新增/替换（脚本/远程/模块都没变）"
		end
		-- 以本次快照为下一拍基准（滚动 diff）：新增/消失只在发生的那一拍报，不会一直挂着
		a.baseline = cur
	end)
	if not ok then
		a.err = tostring(err)
		Diag.err("反作弊探测", err)
	end
end

Wish.ac.fire = function(kind, prev, cur, dpos, extra)
	local a = Wish.ac
	local t = cur.t or now()
	a.n = (a.n or 0) + 1
	-- v1.7：按类型累计，报告里出「类型分布」，一眼看出哪条规则在刷
	a.counts = a.counts or {}
	local kt = tostring(kind)
	a.counts[kt] = (a.counts[kt] or 0) + 1
	local recent = a.recent(3)
	local parts = {}
	local seen = {}
	for i = 1, #recent do
		local w = recent[i].what
		if not seen[w] then
			seen[w] = true
			parts[#parts + 1] = w
		end
	end
	local writesText = #parts > 0 and table.concat(parts, "、") or "（最近 3 秒没记录到脚本写入）"
	local featsText = a.featsText(cur.feats)
	local dvel = (cur.vel or 0) - (prev.vel or 0)
	local ds = (cur.s or 0) - (prev.s or 0)
	local ev = {
		t = t, time = Diag.clock(t), type = tostring(kind),
		before = { pos = prev.pos, vel = prev.vel, anchored = prev.anchored, s = prev.s },
		after = { pos = cur.pos, vel = cur.vel, anchored = cur.anchored, s = cur.s },
		dpos = dpos or 0, dvel = dvel, ds = ds,
		feats = featsText, writes = writesText, note = tostring(extra or ""),
	}
	a.events[#a.events + 1] = ev
	while #a.events > 20 do
		table.remove(a.events, 1)
	end
	a.lastEvent = ev
	a.lastAt = t
	a.lastType = tostring(kind)
	a.lastText = string.format("%s→%s（Δ%.0f 格）· 速度 %.0f→%.0f（Δ%.0f）· Anchored %s→%s · s %.0f→%.0f（Δ%.0f）",
		Diag.posText(prev.pos), Diag.posText(cur.pos), ev.dpos,
		prev.vel or 0, cur.vel or 0, dvel,
		tostring(prev.anchored == true), tostring(cur.anchored == true),
		prev.s or 0, cur.s or 0, ds)
	a.msg = string.format("触发 %d 次；最近 %s %s", a.n, ev.time, a.lastType)
	Diag.rec("反作弊信号", a.lastType, a.lastText, "只读观察，不是绕过")
	-- v1.6：高频触发时节流模块探测（1 秒最多扫一次；旧版每次触发都扫，真机刷到 1000 次）
	if t - (a.lastProbeAt or 0) >= 1 then
		a.probe(a.lastType)
	end
	return ev
end

Wish.ac.tick = function()
	if STOPPED then
		return
	end
	local a = Wish.ac
	local t = now()
	if t - (a.lastTickAt or 0) < 0.09 then
		return
	end
	a.lastTickAt = t
	local okD, errD = pcall(Diag.tick)
	if not okD then
		Diag.err("诊断快照", errD)
	end
	local prev = a.snap
	local cur = a.snapshot()
	a.snap = cur
	if not a.baseline then
		local okB, b = pcall(a.scanModules)
		if okB and type(b) == "table" then
			a.baseline = b
		else
			Diag.err("反作弊基线", b)
		end
		a.lastFlyPb = tonumber(Wish.fly.pullbacks) or 0
		return
	end
	-- 与飞天拉回计数打通：part3 每次判到拉回都会 ++，这里补一条 AC 事件
	local pb = tonumber(Wish.fly.pullbacks) or 0
	if pb > (a.lastFlyPb or 0) then
		a.lastFlyPb = pb
		a.fire("飞天拉回", prev or cur, cur, 0, tostring(Wish.fly.lastPull or ""))
	end
	if not prev then
		return
	end
	local dt = cur.t - (prev.t or 0)
	if dt <= 0 or dt > 0.6 then
		return
	end
	-- v1.8：自己刚调过 CarController.reset()（输入接管卡死 / 物理接管卡死）导致的瞬移不算反作弊信号
	if Wish.ac.hasRecent("调CarController.reset", 0.6) then
		return
	end
	local recent = a.recent(3)
	local function recentAnchor(val, secs)
		for i = #recent, 1, -1 do
			local w = recent[i]
			if w.anchor ~= nil and t - w.t <= secs and w.anchor == val then
				return w
			end
		end
		return nil
	end
	local dpos = 0
	local dp = nil
	if cur.pos and prev.pos then
		local okDp, d = pcall(function()
			return cur.pos - prev.pos
		end)
		if okDp and d then
			dp = d
			local okM, m = pcall(function()
				return d.Magnitude
			end)
			if okM then
				dpos = tonumber(m) or 0
			end
		end
	end
	local feats = cur.feats or {}
	local hard = feats.fly or feats.noclip or feats.spin or feats.drift
	local anyOn = hard or feats.input or feats.stuck or feats.smash
	local kind, extra = nil, ""

	-- 1) 位置瞬间反向跳（>15 格）/ 功能开着被大幅拉回（超过按速度算的期望位移）
	-- v1.6：真机 300 格/秒 时 0.1 秒正常前进约 30 格，旧版固定 >30 格把高速正常行驶误报成「位置被拉回」
	local expMove = math.max(prev.vel or 0, cur.vel or 0) * dt
	local pullLimit = math.max(30, expMove * 1.8 + 15)
	if dpos > 15 then
		local reversed = false
		if dp and prev.velVec and (prev.vel or 0) > 8 then
			local okDot, dot = pcall(function()
				return dp:Dot(prev.velVec)
			end)
			local okMV, mv = pcall(function()
				return prev.velVec.Magnitude
			end)
			if okDot and okMV and mv and mv > 0 and dot < -0.25 * dpos * mv then
				reversed = true
			end
		end
		if reversed then
			kind, extra = "位置反向跳", string.format("Δ%.0f 格，和上一拍速度方向相反", dpos)
		elseif anyOn and dpos > pullLimit then
			kind, extra = "位置被拉回", string.format("Δ%.0f 格（功能开着；按速度 %.0f 格/秒 × %.2f 秒期望 %.0f 格）",
				dpos, math.max(prev.vel or 0, cur.vel or 0), dt, expMove)
		end
	end
	-- 2) 速度突降为 0（飞天/穿墙/转圈/漂移开着，且不是自己在终点缓停）
	-- v1.7：飞天自己刚把 Anchored 写 true 导致速度归零，不算「被拉回」
	local wroteAnchor50 = recentAnchor(true, 0.5)
	if not kind and hard and (prev.vel or 0) > 25 and (cur.vel or 0) < 2 and not Drive.endStopping
		and not (feats.fly and wroteAnchor50) then
		kind, extra = "速度突降为0", string.format("%.0f→%.0f", prev.vel, cur.vel)
	end
	-- 3) Anchored 被改回 / 被改动（区分自己写的）
	-- v1.7：飞天关掉后还原 Anchored 是我们自己干的，只有飞天还开着才算「被改回」
	if not kind and cur.anchored ~= prev.anchored then
		local wroteTrue = recentAnchor(true, 1.5)
		if prev.anchored == true and cur.anchored == false and feats.fly then
			kind, extra = "Anchored 被改回", "true→false" .. (wroteTrue and "（刚写过 true）" or "")
		elseif prev.anchored == false and cur.anchored == true and not wroteTrue then
			kind, extra = "Anchored 被改动", "false→true"
		end
	end
	-- 4) s 倒退 > 10 格（同一局内；排除新一局回起点）
	if not kind and prev.run == cur.run and (prev.s or 0) - (cur.s or 0) > 10 then
		local lapReset = Road.len and Road.len > 0 and prev.s > Road.len * 0.8 and cur.s < 5
		if not lapReset then
			kind, extra = "s 倒退", string.format("%.0f→%.0f", prev.s, cur.s)
		end
	end
	-- 5) Y 突然掉 / 弹（飞行或锚定时 |ΔY|>12）
	-- v1.8：飞天自己刚写锚定抬升（0.5 秒内）的 Y 变化不算「Y 突然变化」
	if not kind and cur.pos and prev.pos and (feats.fly or prev.anchored or cur.anchored)
		and not (feats.fly and wroteAnchor50) then
		local dy = (cur.pos.Y or 0) - (prev.pos.Y or 0)
		if math.abs(dy) > 12 then
			kind, extra = "Y 突然变化", string.format("ΔY=%.0f", dy)
		end
	end
	-- 6) 刚写过的值下一拍变回 / 被挪走
	-- v1.7：只比「最近一次同类写入」——更早的写入是我们自己后来覆盖掉的，拿旧值比会误报
	if not kind then
		local seenAnchor, seenPos = false, false
		for i = #recent, 1, -1 do
			local w = recent[i]
			if w.anchor ~= nil and not seenAnchor then
				seenAnchor = true
				if feats.fly and t - w.t <= 1.2 and cur.anchored ~= w.anchor then
					kind, extra = "刚写的 Anchored 被改回", tostring(w.anchor) .. "→" .. tostring(cur.anchored) .. "（" .. tostring(w.what) .. "）"
					break
				end
			end
			if w.pos ~= nil and not seenPos then
				seenPos = true
				-- 写位置的功能（飞天 / 穿墙）已经关了就不算「被校正」（自己关掉后车继续开是正常移动）；
				-- 功能还开着时，也要扣掉「速度 × 写完过了多久」的正常行驶距离（真机 399 次误报根因）
				local wf = tostring(w.what or "")
				local featOn = (wf:find("飞天", 1, true) ~= nil and feats.fly)
					or (wf:find("穿墙", 1, true) ~= nil and feats.noclip)
				if featOn and t - w.t <= 0.6 and cur.pos then
					local okD2, d2 = pcall(function()
						return (cur.pos - w.pos).Magnitude
					end)
					local age = math.max(0, t - (w.t or t))
					local moveOK = math.max(prev.vel or 0, cur.vel or 0) * age
					if okD2 and d2 and d2 > 12 + moveOK then
						kind, extra = "刚写的位置被校正", string.format("Δ%.0f 格（%s；写过 %.1f 秒，按速度期望 %.0f 格）", d2, wf, age, moveOK)
						break
					end
				end
			end
		end
	end
	if kind then
		a.fire(kind, prev, cur, dpos, extra)
	end
end

Wish.ac.reportLines = function()
	local a = Wish.ac
	local lines = {}
	lines[#lines + 1] = "—— 反作弊检测（只读观察装置，不是绕过）——"
	lines[#lines + 1] = "触发 " .. tostring(a.n or 0) .. " 次 · " .. tostring(a.msg or "还没触发")
	-- v1.7：按类型计数（一眼看出哪条规则在刷）
	local counts = a.counts or {}
	local kinds = {}
	for k, v in pairs(counts) do
		kinds[#kinds + 1] = { k = tostring(k), v = tonumber(v) or 0 }
	end
	table.sort(kinds, function(x, y)
		if x.v ~= y.v then
			return x.v > y.v
		end
		return x.k < y.k
	end)
	if #kinds > 0 then
		local parts = {}
		for i = 1, math.min(#kinds, 8) do
			parts[#parts + 1] = kinds[i].k .. "×" .. tostring(kinds[i].v)
		end
		lines[#lines + 1] = "类型分布：" .. table.concat(parts, " · ")
	end
	if a.lastEvent then
		local ev = a.lastEvent
		lines[#lines + 1] = "最近一次：" .. tostring(ev.time) .. " · " .. tostring(ev.type)
		lines[#lines + 1] = "  前后值：" .. tostring(a.lastText)
		if ev.note and ev.note ~= "" then
			lines[#lines + 1] = "  说明：" .. tostring(ev.note)
		end
		lines[#lines + 1] = "  当时功能：" .. tostring(ev.feats)
		lines[#lines + 1] = "  最近3秒脚本写入：" .. tostring(ev.writes)
	end
	-- v1.7：最近 5 条事件（时间 · 类型 · Δpos · 速度 · 功能 · 说明）
	local evs = a.events or {}
	local n = #evs
	if n > 0 then
		lines[#lines + 1] = "最近事件（最多 5 条，环形共存 " .. tostring(n) .. " 条）："
		local start = math.max(1, n - 4)
		for i = n, start, -1 do
			local e = evs[i]
			local b = e.before or {}
			local af = e.after or {}
			lines[#lines + 1] = string.format("  %s %s · Δ%.0f 格 · 速度 %.0f→%.0f · %s%s",
				tostring(e.time), tostring(e.type), tonumber(e.dpos) or 0,
				tonumber(b.vel) or 0, tonumber(af.vel) or 0, tostring(e.feats),
				(e.note and e.note ~= "") and (" · " .. tostring(e.note)) or "")
		end
	end
	-- v1.7：最近写入日志（最近 5 条）
	local log = a.writeLog or {}
	if #log > 0 then
		local wl = {}
		for i = #log, math.max(1, #log - 4), -1 do
			local w = log[i]
			local age = now() - (w.t or now())
			local extra = ""
			if w.anchor ~= nil then
				extra = extra .. " anchor=" .. tostring(w.anchor)
			end
			if w.pos ~= nil then
				extra = extra .. " pos=" .. Diag.posText(w.pos)
			end
			wl[#wl + 1] = string.format("%.1f秒前 %s%s", age, tostring(w.what), extra)
		end
		lines[#lines + 1] = "最近写入（共 " .. tostring(a.writes or #log) .. " 次）：" .. table.concat(wl, "；")
	end
	lines[#lines + 1] = "模块探测 " .. tostring(a.probes or 0) .. " 次 · " .. tostring(a.suspectText or "还没探测")
	-- v1.7：模块基线摘要
	local base = a.baseline
	if type(base) == "table" then
		lines[#lines + 1] = string.format("模块基线：脚本名 %d 个 · GUI 脚本名 %d 个 · 远程 %d 个",
			countKeys(base.scripts or {}), countKeys(base.gui or {}), countKeys(base.remotes or {}))
	end
	if a.err and a.err ~= "" then
		lines[#lines + 1] = "探测出错：" .. tostring(a.err)
	end
	lines[#lines + 1] = "判定口径：位置拉回阈值 max(30, 速度×dt×1.8+15)；刚写位置被校正需对应功能还开着且 Δ>12+速度×经过秒数；反向跳需与上一拍速度方向相反"
	return lines
end

--------------------------------------------------------------------------------
-- part3：动起来（v1.4 真机第二轮）
-- 自动开车、油门、加力、去雾、车穿墙、视觉转圈（Motor6D/Weld）、锚定飞天、过弯漂移、
-- 终点缓停待命、自动再开、一键航行、急停
--------------------------------------------------------------------------------

-- 包在 do 块里：私有函数 / 变量按簇收进表，主 chunk 只占很少 local（Lua 5.3 主函数 200 上限）
do

-- 常数簇
local C = {
	accel = 380,                 -- 抓地加速度，估过弯能跑多快
	decel = 85,                  -- 刹车减速
	rideH = 3,                   -- 车壳子离路面高度
	horizons = { 16, 36, 66, 104, 152, 216, 300 },
	fogTarget = {
		FogEnd = 1000000,
		FogStart = 0,
		Brightness = 3,
		ClockTime = 14,
		Ambient = Color3.new(0.85, 0.85, 0.85),
		OutdoorAmbient = Color3.new(0.85, 0.85, 0.85),
		GlobalShadows = false,
	},
	fogProps = { "FogEnd", "FogStart", "Brightness", "ClockTime", "GlobalShadows", "Ambient", "OutdoorAmbient" },
	fogBind = "DnsFogKeep",
}

-- 射线簇
local R = {}
R.extras = function()
	local out = {}
	if Wish.routeLine and Wish.routeLine.folder then
		out[#out + 1] = Wish.routeLine.folder
	end
	if Wish.finishMark and Wish.finishMark.folder then
		out[#out + 1] = Wish.finishMark.folder
	end
	if Wish.stuck and Wish.stuck.folder then
		out[#out + 1] = Wish.stuck.folder
	end
	return out
end
R.params = nil
do
	local ok, rp = pcall(function()
		return RaycastParams.new()
	end)
	if ok and rp then
		pcall(function()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.RespectCanCollide = true
			rp.IgnoreWater = true
		end)
		R.params = rp
	end
end
R.noClip = nil
do
	local ok, rp = pcall(function()
		return RaycastParams.new()
	end)
	if ok and rp then
		pcall(function()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.RespectCanCollide = false
			rp.IgnoreWater = true
		end)
		R.noClip = rp
	end
end

Drive.angVel = 0
Drive.stuckS = 0
Drive.flips = 0
Drive.lastBoostCheck = 0

--------------------------------------------------------------------------------
-- 自动开车 v2 的公共表（2.0.0 重写；声明放最前，后面的块往里挂函数）
--------------------------------------------------------------------------------
AD = {}

--------------------------------------------------------------------------------
-- 接管 CarInput.Read（自动开车 input 模式 / 自动油门 / 预装功能共用）
-- 键名大小写按 KeDa8 单源大写回填；大小两套都写，第一次拿到表时把键名记到 Wish.input.keys
--------------------------------------------------------------------------------
local Hook = {}
Hook.read = nil

-- 一帧输入表怎么改：按优先级叠（终点缓停 > 自动开车 > 自动油门 > 听令 > 冲线 > 手刹）
AD.feedInput = function(t)
	local th = tonumber(t.Throttle) or tonumber(t.throttle) or 0
	local br = tonumber(t.Brake) or tonumber(t.brake) or 0
	local st = tonumber(t.Steer) or tonumber(t.steer) or 0
	local hb = (t.Handbrake == true) or (t.handbrake == true)
	if Drive.endStopping then
		th, br, st, hb = 0, 0.2, 0, false
	elseif Drive.running then
		if Cfg.driveMode == "input" then
			th = Drive.inputThrottle
			br = Drive.inputBrake
			st = Drive.inputSteer
			hb = Drive.inputHandbrake == true
		else
			th, br, st = 1, 0, Drive.steer
			hb = (Drive.inputHandbrake == true) or (Pre.override.handbrake == true)
		end
	end
	if Cfg.autoGas and not Pre.override.listen and not (Drive.running and Cfg.driveMode == "input") then
		local brV = tonumber(t.Brake) or tonumber(t.brake) or br
		if brV <= 0.05 then
			th = 1
		end
	end
	if Pre.override.listen then
		th = 0
		br = math.max(tonumber(br) or 0, 0.5)
	end
	if Wish.finish.running then
		-- 冲线滑行在写速度，输入表这边只留刹车，别再给油
		th, br, st, hb = 0, 1, 0, false
	end
	if Pre.override.handbrake then
		hb = true
	end
	t.Throttle = th; t.throttle = th
	t.Brake = br; t.brake = br
	t.Steer = st; t.steer = st
	t.Handbrake = hb; t.handbrake = hb
	return t
end

Hook.make = function()
	return function(...)
		local t = G.origRead(...)
		if type(t) ~= "table" or select(1, ...) == true then
			return t
		end
		if not Wish.input.keys then
			local k = {}
			for kk in pairs(t) do
				k[#k + 1] = tostring(kk)
			end
			Wish.input.keys = table.concat(k, ",")
		end
		AD.feedInput(t)
		if Drive.running and Cfg.driveMode == "input" and Wish.ac and Wish.ac.write then
			if now() - (Wish.ac.lastInWrite or 0) >= 0.5 then
				Wish.ac.lastInWrite = now()
				Wish.ac.write("输入接管:写CarInput")
			end
		end
		return t
	end
end

-- 该装就装，该卸就卸
InputHookApply = function()
	local cin = G.CarInput
	if not (cin and G.origRead) then
		return false, "CarInput.Read 没拿到，油门接管用不了"
	end
	local want = Cfg.autoDrive or Cfg.autoGas or Pre.needHook
	if want then
		if not G.readHooked then
			if not Hook.read then
				Hook.read = Hook.make()
			end
			local ok = pcall(function()
				cin.Read = Hook.read
			end)
			if not ok then
				return false, "CarInput.Read 写不进去"
			end
			G.readHooked = true
		end
		return true
	elseif G.readHooked then
		pcall(function()
			cin.Read = G.origRead
		end)
		G.readHooked = false
	end
	return true
end

--------------------------------------------------------------------------------
-- 引擎加力 + 五维调校（v1.9）
-- 把 rig().Tune 拷一份，按「五维调校」的五个倍数改：
--   Engine.Force × 动力          Drag.Air × 动力 ÷ 极速²
--   Tyres.LateralGrip / LongitudinalGrip × 抓地
--   Brakes.Force × 刹车          Steering.Rate / ReturnRate × 转向
-- 「引擎加力」开着就再把 Engine.Force 乘一次 boostMul。
-- 做法来自 GitHub myheisenberg/Do-Not-Stop 的 clean_main.luau（statsApply）。
-- 关掉（on=false）或急停会把游戏原本的 Tune 换回去。
--------------------------------------------------------------------------------
BoostApply = function(on)
	local cct = G.CarController
	if not cct then
		return false, "CarController 没拿到"
	end
	local okR, rg = pcall(function()
		return cct.rig and cct.rig()
	end)
	if not (okR and type(rg) == "table") then
		return false, "现在车上没 rig（车还没起步，或者没坐在车上）"
	end
	if not on then
		if G.origTune and G.boostRig == rg and rg.Tune == G.boostTune then
			pcall(function()
				rg.Tune = G.origTune
			end)
		end
		G.boostTune = nil
		G.boostRig = nil
		return true
	end
	if rg.Tune ~= G.boostTune or G.boostRig ~= rg then
		if type(rg.Tune) ~= "table" then
			return false, "rig.Tune 不是表"
		end
		G.origTune = rg.Tune
		G.boostRig = rg
		G.baseTune = deepCopy(rg.Tune)
	end
	if type(G.baseTune) ~= "table" then
		return false, "没有 Tune 的底子"
	end
	local copy = deepCopy(G.baseTune)
	-- 五维调校（没开就全是 1，等于不改）
	local pw, tp, gr, bk, sr = 1, 1, 1, 1, 1
	if Cfg.tuneOn then
		pw = clamp(tonumber(Cfg.tunePower) or 1, 1, 10)
		tp = clamp(tonumber(Cfg.tuneTop) or 1, 1, 5)
		gr = clamp(tonumber(Cfg.tuneGrip) or 1, 0.8, 6)
		bk = clamp(tonumber(Cfg.tuneBrakes) or 1, 1, 10)
		sr = clamp(tonumber(Cfg.tuneSteer) or 1, 0.8, 5)
	end
	local eg = copy.Engine
	if type(eg) == "table" then
		local base = tonumber(eg.Force) or 1
		eg.Force = base * pw * (Cfg.boost and (tonumber(Cfg.boostMul) or 1.5) or 1)
	end
	local dg = copy.Drag
	if type(dg) == "table" and type(dg.Air) == "number" then
		dg.Air = dg.Air * (pw / (tp * tp))
	end
	local ty = copy.Tyres
	if type(ty) == "table" then
		if type(ty.LateralGrip) == "number" then
			ty.LateralGrip = ty.LateralGrip * gr
		end
		if type(ty.LongitudinalGrip) == "number" then
			ty.LongitudinalGrip = ty.LongitudinalGrip * gr
		end
	end
	local br = copy.Brakes
	if type(br) == "table" and type(br.Force) == "number" then
		br.Force = br.Force * bk
	end
	local st = copy.Steering
	if type(st) == "table" then
		if type(st.Rate) == "number" then
			st.Rate = st.Rate * sr
		end
		if type(st.ReturnRate) == "number" then
			st.ReturnRate = st.ReturnRate * sr
		end
	end
	local ok = pcall(function()
		rg.Tune = copy
	end)
	if not ok then
		return false, "Tune 写不进去"
	end
	G.boostTune = copy
	return true
end

--------------------------------------------------------------------------------
-- 去雾 / 提亮（渲染步抢写 + 0.2 秒轮询双保险，关掉还原）
--------------------------------------------------------------------------------
local Fg = {}

Fg.same = function(prop, cur)
	local t = C.fogTarget[prop]
	if type(t) == "table" and cur ~= nil and type(cur) == "table" and cur.R ~= nil then
		return math.abs(cur.R - t.R) < 0.001 and math.abs(cur.G - t.G) < 0.001 and math.abs(cur.B - t.B) < 0.001
	end
	return cur == t
end

Fg.write = function()
	pcall(function()
		Lighting.FogEnd = C.fogTarget.FogEnd
		Lighting.FogStart = C.fogTarget.FogStart
		Lighting.Brightness = C.fogTarget.Brightness
		Lighting.ClockTime = C.fogTarget.ClockTime
		Lighting.Ambient = C.fogTarget.Ambient
		Lighting.OutdoorAmbient = C.fogTarget.OutdoorAmbient
		Lighting.GlobalShadows = C.fogTarget.GlobalShadows
	end)
end

Fg.renderStep = function()
	if STOPPED or not Cfg.noFog or not Fog.on then
		return
	end
	local mismatch = false
	for _, prop in ipairs(C.fogProps) do
		local okG, cur = pcall(function()
			return Lighting[prop]
		end)
		if not Fg.same(prop, okG and cur) then
			mismatch = true
			break
		end
	end
	if mismatch then
		Fg.write()
		Fog.renderRewrites = (Fog.renderRewrites or 0) + 1
	end
end

Fg.bound = false
Fg.bind = function()
	if Fg.bound then
		return
	end
	local prio = 300
	pcall(function()
		prio = Enum.RenderPriority.Camera.Value + 1
	end)
	local ok = pcall(function()
		RunService:BindToRenderStep(C.fogBind, prio, Fg.renderStep)
	end)
	if ok then
		Fg.bound = true
	end
end

Fg.unbind = function()
	if Fg.bound then
		pcall(function()
			RunService:UnbindFromRenderStep(C.fogBind)
		end)
	end
	Fg.bound = false
end

Fg.ccOk = function(cc)
	local okP, par = pcall(function()
		return cc.Parent
	end)
	return okP and par == Lighting
end

Fg.ensureCc = function()
	local cc = Fog.cc
	if cc and not Fg.ccOk(cc) then
		cc = nil
		Fog.cc = nil
	end
	if not cc then
		local okF, old = pcall(function()
			return Lighting:FindFirstChild("DnsLightBoost")
		end)
		if okF and old and isA(old, "ColorCorrectionEffect") then
			cc = old
		else
			local okN, inst = pcall(function()
				return Instance.new("ColorCorrectionEffect")
			end)
			if okN then
				cc = inst
			end
		end
	end
	if cc then
		pcall(function()
			cc.Name = "DnsLightBoost"
			cc.Brightness = 0.35
			cc.Contrast = 0.12
			cc.Saturation = 0.08
			cc.Enabled = true
			cc.Parent = Lighting
		end)
		Fog.cc = cc
	end
end

Fg.findAtmo = function()
	local ok, a = pcall(function()
		return Lighting:FindFirstChildOfClass("Atmosphere")
	end)
	if ok and a then
		return a
	end
	local ok2, a2 = pcall(function()
		return Lighting:FindFirstChild("Atmosphere")
	end)
	if ok2 then
		return a2
	end
	return nil
end

Fg.ensureExtras = function()
	Fg.ensureCc()
	local atmo = Fg.findAtmo()
	if atmo then
		if Fog.atmo and Fog.atmo ~= atmo then
			Fog.atmoSaved = nil
		end
		Fog.atmo = atmo
		if not Fog.atmoSaved then
			local okD, d = pcall(function() return atmo.Density end)
			local okH, h = pcall(function() return atmo.Haze end)
			local okG, g = pcall(function() return atmo.Glare end)
			Fog.atmoSaved = {
				Density = okD and d or 0.4,
				Haze = okH and h or 1.5,
				Glare = okG and g or 0.5,
			}
		end
		pcall(function()
			atmo.Density = 0
			atmo.Haze = 0
			atmo.Glare = 0
		end)
	end
end

Fg.disconnect = function()
	for _, c in ipairs(Fog.sigs or {}) do
		pcall(function()
			c:Disconnect()
		end)
	end
	Fog.sigs = {}
end

Fg.connect = function()
	Fg.disconnect()
	for _, prop in ipairs(C.fogProps) do
		local okS, sig = pcall(function()
			return Lighting:GetPropertyChangedSignal(prop)
		end)
		if okS and sig then
			local okC, conn = pcall(function()
				return sig:Connect(function()
					if STOPPED or not Cfg.noFog then
						return
					end
					local okG, cur = pcall(function()
						return Lighting[prop]
					end)
					if not Fg.same(prop, okG and cur) then
						Fog.restores = Fog.restores + 1
						Fg.write()
						Fog.rewrites = Fog.rewrites + 1
					end
				end)
			end)
			if okC and conn then
				Fog.sigs[#Fog.sigs + 1] = conn
			end
		end
	end
end

FogApply = function(on)
	if on then
		if not Fog.saved then
			local s = {}
			for _, prop in ipairs({ "FogEnd", "FogStart", "FogColor", "Brightness", "ClockTime", "Ambient", "OutdoorAmbient", "GlobalShadows" }) do
				local okV, v = pcall(function()
					return Lighting[prop]
				end)
				if okV then
					s[prop] = v
				end
			end
			Fog.saved = s
		end
		Fog.rewrites = 0
		Fog.restores = 0
		Fog.renderRewrites = 0
		Fg.write()
		Fg.ensureExtras()
		Fg.connect()
		Fg.bind()
		Fog.on = true
		Fog.msg = "开着，改完了"
		return true
	end

	Fg.disconnect()
	Fg.unbind()
	if Fog.saved then
		local s = Fog.saved
		pcall(function()
			Lighting.FogEnd = s.FogEnd
			Lighting.FogStart = s.FogStart
			Lighting.FogColor = s.FogColor
			Lighting.Brightness = s.Brightness
			Lighting.ClockTime = s.ClockTime
			Lighting.Ambient = s.Ambient
			Lighting.OutdoorAmbient = s.OutdoorAmbient
			Lighting.GlobalShadows = s.GlobalShadows
		end)
	end
	if Fog.cc then
		pcall(function()
			Fog.cc:Destroy()
		end)
		Fog.cc = nil
	end
	if Fog.atmoSaved and Fog.atmo then
		pcall(function()
			Fog.atmo.Density = Fog.atmoSaved.Density
			Fog.atmo.Haze = Fog.atmoSaved.Haze
			Fog.atmo.Glare = Fog.atmoSaved.Glare
		end)
	end
	Fog.on = false
	Fog.saved = nil
	Fog.cc = nil
	Fog.atmo = nil
	Fog.atmoSaved = nil
	Fog.msg = "关着"
	return true
end

FogTick = function()
	if STOPPED or not Cfg.noFog or not Fog.saved then
		return
	end

	local bad = false
	for _, prop in ipairs(C.fogProps) do
		local okG, cur = pcall(function()
			return Lighting[prop]
		end)
		if not Fg.same(prop, okG and cur) then
			bad = true
			break
		end
	end
	if bad then
		Fog.restores = Fog.restores + 1
		Fg.write()
		Fog.rewrites = Fog.rewrites + 1
	end

	if Fog.cc and not Fg.ccOk(Fog.cc) then
		Fog.cc = nil
	end
	if not Fog.cc then
		Fg.ensureCc()
		if Fog.cc then
			Fog.restores = Fog.restores + 1
			Fog.rewrites = Fog.rewrites + 1
		end
	end

	if Fog.atmoSaved then
		local atmo = Fog.atmo
		if not atmo then
			atmo = Fg.findAtmo()
			Fog.atmo = atmo
		end
		if atmo then
			local okP, par = pcall(function()
				return atmo.Parent
			end)
			if okP and par ~= Lighting then
				pcall(function()
					atmo.Parent = Lighting
				end)
				Fog.restores = Fog.restores + 1
				Fog.rewrites = Fog.rewrites + 1
			end
			local okD, d = pcall(function() return atmo.Density end)
			local okH, h = pcall(function() return atmo.Haze end)
			local okG, g = pcall(function() return atmo.Glare end)
			if (okD and d and d ~= 0) or (okH and h and h ~= 0) or (okG and g and g ~= 0) then
				pcall(function()
					atmo.Density = 0
					atmo.Haze = 0
					atmo.Glare = 0
				end)
				Fog.restores = Fog.restores + 1
				Fog.rewrites = Fog.rewrites + 1
			end
		end
	end

	Fog.msg = string.format("开着 · 渲染步重写 %d · 轮询重写 %d · 被改回 %d 次",
		Fog.renderRewrites or 0, Fog.rewrites, Fog.restores)
end

--------------------------------------------------------------------------------
-- 车穿墙：零件表缓存，CanCollide 被改回立刻重贴；贴地优先 heightAt / 路网 / 射线
--------------------------------------------------------------------------------
local Nc = {}
Nc.sigs = {}

Nc.parts = function(ch)
	local out = {}
	local seen = {}
	local add = function(p)
		if p and not seen[p] then
			seen[p] = true
			out[#out + 1] = p
		end
	end
	add(ch)
	local par = ch.Parent
	if par and isA(par, "Model") then
		local ok, kids = pcall(function()
			return par:GetDescendants()
		end)
		if ok and type(kids) == "table" then
			for i = 1, #kids do
				local p = kids[i]
				if isA(p, "BasePart") then
					add(p)
				end
			end
		end
	end
	return out
end

Nc.disconnectSigs = function()
	for _, c in ipairs(Nc.sigs) do
		pcall(function()
			c:Disconnect()
		end)
	end
	Nc.sigs = {}
end

CarNoClipApply = function(on)
	if on then
		Cfg.carNoclip = true
		NoClip.reapply = 0
		NoClip.resticks = 0
		NoClip.groundCount = 0
		NoClip.parts = 0
		NoClip.rescan = 0
		NoClip.list = {}
		NoClip.car = nil
		NoClip.lastScanAt = 0
		NoClip.lastGroundY = nil
		NoClip.groundBy = ""
		NoClip.msg = "开着，等下一轮贴上去"
		return true
	end

	Cfg.carNoclip = false
	local n = 0
	for p, v in pairs(NoClip.saved) do
		pcall(function()
			p.CanCollide = v
		end)
		n = n + 1
	end
	NoClip.saved = {}
	NoClip.list = {}
	NoClip.car = nil
	NoClip.parts = 0
	Nc.disconnectSigs()
	NoClip.msg = "关着（还原了 " .. n .. " 个零件的碰撞）"
	return true
end

-- 路网高度优先 heightAt，其次路网点高度，再向下射线（300 格）
Nc.groundY = function(pos, sc)
	local x, z = pos.X, pos.Z
	if G.RoadPath and type(G.RoadPath.heightAt) == "function" then
		local ok, h = pcall(G.RoadPath.heightAt, G.RoadPath, x, z)
		if ok and type(h) == "number" and h == h then
			return h + C.rideH, "heightAt"
		end
	end
	if Road.ok and sc ~= nil then
		local qx, qy = roadPoint(sc)
		if qx and qy ~= nil then
			return qy + C.rideH, "路网"
		end
	end
	if Workspace.Raycast and R.noClip then
		local okR, hit = pcall(function()
			local excl = { pos and pos.Parent or nil }
			for _, x2 in ipairs(R.extras()) do
				excl[#excl + 1] = x2
			end
			R.noClip.FilterDescendantsInstances = excl
			return Workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -(C.rideH + 300), 0), R.noClip)
		end)
		if okR and hit and hit.Position then
			return hit.Position.Y + C.rideH, "射线"
		end
	end
	return nil, "没有"
end

CarNoClipTick = function()
	if STOPPED or not Cfg.carNoclip then
		return
	end

	local ch = Car.chassis
	if not ch then
		local okC, gc = pcall(getChassis)
		if okC then
			ch = gc
		end
	end
	if not ch or not ch.Parent then
		NoClip.msg = "开着，但这会儿没找到车（上车后会自动贴）"
		return
	end

	-- 零件表缓存：换车 / 表空 / 子件数变化（每 0.5 秒复核一次）才重扫
	local needRescan = (not NoClip.car or NoClip.car ~= ch or #NoClip.list == 0)
	if not needRescan and now() - (NoClip.lastScanAt or 0) > 0.5 then
		local par = ch.Parent
		local okN, n = pcall(function()
			return par and #par:GetDescendants() or 0
		end)
		if okN and n ~= NoClip.childN then
			needRescan = true
		end
	end
	if needRescan then
		Nc.disconnectSigs()
		NoClip.list = Nc.parts(ch)
		NoClip.car = ch
		NoClip.rescan = (NoClip.rescan or 0) + 1
		NoClip.lastScanAt = now()
		local okN, n = pcall(function()
			return ch.Parent and #ch.Parent:GetDescendants() or 0
		end)
		NoClip.childN = okN and n or 0
		for i = 1, #NoClip.list do
			local p = NoClip.list[i]
			local okS, sig = pcall(function()
				return p:GetPropertyChangedSignal("CanCollide")
			end)
			if okS and sig then
				local okC, conn = pcall(function()
					return sig:Connect(function()
						if NoClip.saved[p] ~= nil then
							pcall(function()
								p.CanCollide = false
							end)
							NoClip.reapply = NoClip.reapply + 1
						end
					end)
				end)
				if okC and conn then
					Nc.sigs[#Nc.sigs + 1] = conn
				end
			end
		end
	end

	local changed = false
	NoClip.parts = #NoClip.list
	for i = 1, #NoClip.list do
		local p = NoClip.list[i]
		local okC, cc = pcall(function()
			return p.CanCollide
		end)
		if NoClip.saved[p] == nil then
			NoClip.saved[p] = okC and cc or true
		end
		if okC and cc then
			pcall(function()
				p.CanCollide = false
			end)
			changed = true
		end
	end
	if changed then
		NoClip.reapply = NoClip.reapply + 1
	end

	-- v1.9.4：自动贴地整段挪到 NoClipFrame（每帧看一次，只在车沉到路面 1 格以下才托一把）
	-- 镜像给诊断快照（穿墙重贴次数）
	if Wish.noclip then
		Wish.noclip.reapply = NoClip.reapply or 0
		Wish.noclip.groundCount = NoClip.groundCount or 0
		Wish.noclip.resticks = NoClip.resticks or 0
		Wish.noclip.parts = NoClip.parts or 0
		Wish.noclip.groundBy = tostring(NoClip.groundBy or "")
	end
	NoClip.msg = string.format("开着：关了 %d 个零件碰撞 · 重贴 %d 次 · 贴地 %d 次 · 重扫 %d 次（%s）",
		NoClip.parts, NoClip.reapply, NoClip.groundCount, NoClip.rescan or 0, tostring(NoClip.groundBy or "没有"))
end

--------------------------------------------------------------------------------
-- v1.9.4：车穿墙的「贴地」重写（每帧调一次，从 DriveTick 进来）
--   老版每 0.2 秒把车的竖直速度硬拧到「路面高度 + 3」（|差|>0.05 就写）：
--   车一直在一浮一沉地抖（5 Hz），还被顶得比游戏自己的悬挂高，轮子离地 → 加速很慢、
--   手刹漂不起来、转弯费劲。
--   现在只在「车比路面低 1 格以上」（真的在往下掉）时才托一把，每帧看一次：
--     · 只往上托，不往下压；车比路面高、或者正好在路面上，一律不碰速度；
--     · 水平速度不动，只改竖直分量；
--     · 掉太深（>12 格）才直接摆回路面高度。
--------------------------------------------------------------------------------
NoClipFrame = function(dt)
	if STOPPED or not Cfg.carNoclip then
		return
	end
	local ch = Car.chassis
	if not (ch and ch.Parent) then
		return
	end
	local okA, anch = pcall(function()
		return ch.Anchored
	end)
	if okA and anch then
		return
	end
	local okP, pos = pcall(function()
		return ch.Position
	end)
	if not okP or not pos then
		return
	end
	local sc = roadProject(pos.X, pos.Z)
	local targetY, by = Nc.groundY(pos, sc)
	if not targetY then
		return
	end
	local diff = targetY - pos.Y
	NoClip.diff = diff
	NoClip.groundBy = by
	if diff > 12 then
		local np = Vector3.new(pos.X, targetY, pos.Z)
		pcall(function()
			ch.Position = np
		end)
		NoClip.resticks = (NoClip.resticks or 0) + 1
		if Wish.ac and Wish.ac.write then
			Wish.ac.write("穿墙:托底Position", np, nil)
		end
	elseif diff > 1 then
		local okV, v = pcall(function()
			return ch.AssemblyLinearVelocity
		end)
		if okV and v then
			local want = clamp((diff - 0.5) * 6, 0, 30)
			local vy = v.Y + (want - v.Y) * 0.4
			pcall(function()
				ch.AssemblyLinearVelocity = Vector3.new(v.X, vy, v.Z)
			end)
			NoClip.groundCount = (NoClip.groundCount or 0) + 1
			if Wish.ac and Wish.ac.write and now() - (NoClip.lastWriteAt or 0) >= 0.2 then
				NoClip.lastWriteAt = now()
				Wish.ac.write("穿墙:贴地速度")
			end
		end
	end
	if Wish.noclip then
		Wish.noclip.groundCount = NoClip.groundCount or 0
		Wish.noclip.resticks = NoClip.resticks or 0
		Wish.noclip.groundBy = tostring(NoClip.groundBy or "")
	end
end

--------------------------------------------------------------------------------
-- 视觉转圈（v1.9.2）：只转外观件，Chassis、座椅和视角不动
--   v1.9.2 修「开着不转」：
--     1) 收集关节时不再跳过接在 Chassis 上的 Motor6D / Weld（老版把连底盘的都当危险跳了，
--        真车上等于一条能用的都没有）；
--     2) 多认 WeldConstraint：临时关掉它、自己建一条本地 Weld 来转（停的时候拆掉、原样恢复）；
--     3) 一条关节都找不到（外观件多半是 Anchored、由游戏每帧摆位置）就退到「直接写 CFrame」，
--        在 RenderStep 最后改，盖住游戏那帧摆的位置；
--     4) Sp.tick 由 DriveTick 每拍都调：不开自动开车、手动开也转。
--------------------------------------------------------------------------------
local Sp = {}

Sp.resetState = function()
	Sp.list = {}
	Sp.car = nil
	Sp.lastAt = 0
	Sp.built = false
	Sp.counts = nil
	Sp.renderBound = false
end
Sp.resetState()

-- 座椅 / 座椅文件夹里的件不算外观件
Sp.isSeatLike = function(p, model)
	local node = p
	for _ = 1, 8 do
		if not node or node == model then
			break
		end
		local okN, nm = pcall(function()
			return node.Name
		end)
		if okN and nm and string.find(lower(tostring(nm)), "seat", 1, true) then
			return true
		end
		node = node.Parent
	end
	return false
end

-- 收集条目。kind：
--   motor  Motor6D：Part0=底盘，Part1=外观件，改 Transform
--   weld0  Weld：Part0=底盘，改 C0（Part1 = Part0 * C0 * C1^-1）
--   weld1  Weld：Part1=底盘，改 C0（Part0 = Part1 * C1 * C0^-1）
--   wc     WeldConstraint：激活时换成一条本地 Weld（weld0 同款）
--   cf     直接写 CFrame 兜底
Sp.collect = function(ch)
	local model = ch.Parent
	local list = {}
	local c = { motor = 0, weld = 0, wc = 0, cf = 0, skipped = 0 }
	if not (model and isA(model, "Model")) then
		return list, c
	end
	local okKids, kids = pcall(function()
		return model:GetDescendants()
	end)
	if not okKids or type(kids) ~= "table" then
		return list, c
	end
	for i = 1, #kids do
		local p = kids[i]
		local okC, cn = pcall(className, p)
		if not okC then
			cn = ""
		end
		if cn == "Motor6D" or cn == "Weld" or cn == "WeldConstraint" then
			local okP, p0, p1 = pcall(function()
				return p.Part0, p.Part1
			end)
			if okP and p0 and p1 and (p0 == ch or p1 == ch) then
				local other = p0 == ch and p1 or p0
				if other ~= ch and not Sp.isSeatLike(other, model) then
					if cn == "Motor6D" then
						if p1 == ch then
							-- Part1 是底盘：Transform 只能带动 Part1，这条用不了
							c.skipped = c.skipped + 1
						else
							local okT, tr = pcall(function()
								return p.Transform
							end)
							local okC0, c0 = pcall(function()
								return p.C0
							end)
							if okT and tr then
								list[#list + 1] = { kind = "motor", inst = p, orig = tr, c0 = okC0 and c0 or nil }
								c.motor = c.motor + 1
							end
						end
					elseif cn == "Weld" then
						local okC0, c0 = pcall(function()
							return p.C0
						end)
						local okC1, c1 = pcall(function()
							return p.C1
						end)
						if okC0 and c0 then
							-- C1 没读出来就按默认单位阵算（正常 Roblox 里 C1 不会 nil）
							if not (okC1 and c1) then
								c1 = CFrame.new()
							end
							list[#list + 1] = { kind = (p0 == ch) and "weld0" or "weld1", inst = p, orig = c0, origC1 = c1 }
							c.weld = c.weld + 1
						end
					else
						list[#list + 1] = { kind = "wc", inst = p, part = other }
						c.wc = c.wc + 1
					end
				end
			end
		end
	end
	-- 一条关节都没有：外观件是游戏自己摆的 → 直接写 CFrame 兜底
	if #list == 0 then
		for i = 1, #kids do
			local p = kids[i]
			if p ~= ch and isA(p, "BasePart") and not Sp.isSeatLike(p, model) then
				list[#list + 1] = { kind = "cf", part = p, off = nil }
				c.cf = c.cf + 1
			end
		end
	end
	return list, c
end

-- 激活前准备：WeldConstraint 换成自己的 Weld；cf 记下相对底盘的偏移
Sp.prepare = function(ch, list)
	local model = ch.Parent
	for _, item in ipairs(list) do
		if item.kind == "wc" then
			local okE, en = pcall(function()
				return item.inst.Enabled
			end)
			item.origEnabled = (okE and en ~= false)
			local okW, w = pcall(function()
				local ww = Instance.new("Weld")
				ww.Name = "DnsSpinWeld"
				ww.Part0 = ch
				ww.Part1 = item.part
				ww.C0 = ch.CFrame:Inverse() * item.part.CFrame
				ww.C1 = CFrame.new()
				ww.Parent = model
				return ww
			end)
			if okW and w then
				pcall(function()
					item.inst.Enabled = false
				end)
				item.isNew = true
				item.wcInst = item.inst
				item.kind = "weld0"
				item.inst = w
				item.orig = w.C0
				item.origC1 = w.C1
			else
				item.dead = true
			end
		elseif item.kind == "cf" then
			local okO, off = pcall(function()
				return ch.CFrame:Inverse() * item.part.CFrame
			end)
			item.off = okO and off or nil
			if not item.off then
				item.dead = true
			end
		end
	end
end

Sp.restore = function()
	Sp.unbindRender()
	for _, item in ipairs(Sp.list) do
		pcall(function()
			if item.kind == "motor" then
				item.inst.Transform = item.orig
			elseif item.kind == "weld0" or item.kind == "weld1" then
				item.inst.C0 = item.orig
				item.inst.C1 = item.origC1
			elseif item.kind == "cf" and item.part and item.off then
				local ch = Sp.car
				if ch and ch.Parent then
					item.part.CFrame = ch.CFrame * item.off
				end
			end
			if item.isNew and item.wcInst then
				item.inst:Destroy()
				item.wcInst.Enabled = item.origEnabled ~= false
			end
		end)
	end
	Sp.resetState()
	Wish.spin.angle = 0
	Wish.spin.turns = 0
	Wish.spin.active = false
	Wish.spin.mode = ""
	Wish.spin.writes = 0
	Wish.spin.msg = "关着"
end

Sp.cfWrite = function()
	local ch = Sp.car
	if not (ch and ch.Parent) then
		return 0
	end
	local ang = Wish.spin.angle or 0
	local base = ch.CFrame * CFrame.Angles(0, ang, 0)
	local n = 0
	for _, item in ipairs(Sp.list) do
		if item.kind == "cf" and item.off and not item.dead then
			local ok = pcall(function()
				item.part.CFrame = base * item.off
			end)
			if ok then
				n = n + 1
			end
		end
	end
	return n
end

Sp.bindRender = function()
	if Sp.renderBound then
		return
	end
	Sp.renderBound = true
	pcall(function()
		RunService:BindToRenderStep("DnsSpinV2", 1000, function()
			if Cfg.spin and Sp.car and Sp.car.Parent then
				Sp.cfWrite()
			end
		end)
	end)
end

Sp.unbindRender = function()
	if not Sp.renderBound then
		return
	end
	Sp.renderBound = false
	pcall(function()
		RunService:UnbindFromRenderStep("DnsSpinV2")
	end)
end

Sp.tick = function(ch, dt)
	if not Cfg.spin then
		local keep = Wish.spin.autoOff and Wish.spin.err or ""
		if Wish.spin.active or Sp.built then
			Sp.restore()
		end
		if keep ~= "" then
			Wish.spin.msg = tostring(keep)
		else
			Wish.spin.msg = "关着"
		end
		return
	end
	Wish.spin.autoOff = false
	Wish.spin.err = ""
	if not (ch and ch.Parent) then
		if Wish.spin.active or Sp.built then
			Sp.restore()
		end
		Wish.spin.msg = "没在车上，等坐上车再转"
		return
	end
	if Sp.car ~= ch or not Sp.built then
		-- 换车 / 第一次：先还原旧的，再收集新的
		if Wish.spin.active or Sp.built then
			Sp.restore()
		end
		Sp.car = ch
		local list, c = Sp.collect(ch)
		Sp.prepare(ch, list)
		Sp.list = list
		Sp.counts = c
		Sp.built = true
		Wish.spin.angle = 0
		Wish.spin.motorN = c.motor
		Wish.spin.weldN = c.weld
		Wish.spin.wcN = c.wc
		Wish.spin.cfN = c.cf
		Wish.spin.skipped = c.skipped
		if c.cf > 0 then
			Sp.bindRender()
		end
	end

	-- 异常保护：位置跳 >80 格或速度 >700，自动关并还原
	local pos = Car.pos
	local v = Car.speed or 0
	local prevPos = Wish.spin.lastPos
	if prevPos and pos and (pos - prevPos).Magnitude > 80 then
		-- v1.8：自己刚调过 CarController.reset() 的瞬移不算异常（真机报告里 reset 把转圈误关了）
		if not (Wish.ac and Wish.ac.hasRecent and Wish.ac.hasRecent("调CarController.reset", 0.6)) then
			Wish.spin.anomaly = (Wish.spin.anomaly or 0) + 1
			Sp.restore()
			Cfg.spin = false
			Wish.spin.autoOff = true
			Wish.spin.err = "位置跳变 >80 格，已自动关并还原"
			Wish.spin.msg = "检测到异常已自动关并还原（位置跳变）"
			return
		end
	end
	if v > 700 then
		Wish.spin.anomaly = (Wish.spin.anomaly or 0) + 1
		Sp.restore()
		Cfg.spin = false
		Wish.spin.autoOff = true
		Wish.spin.err = "速度 >700，已自动关并还原"
		Wish.spin.msg = "检测到异常已自动关并还原（速度过高）"
		return
	end
	Wish.spin.lastPos = pos

	-- 限频 30Hz
	local nowAt = now()
	if nowAt - Sp.lastAt < 1 / 30 then
		return
	end
	Sp.lastAt = nowAt
	dt = tonumber(dt) or 0.016

	Wish.spin.active = true
	Wish.spin.angle = (Wish.spin.angle + math.rad(Cfg.spinSpeed) * dt) % (2 * math.pi)
	local ang = Wish.spin.angle
	local R = CFrame.Angles(0, ang, 0)
	local Rneg = CFrame.Angles(0, -ang, 0)
	local writes, motorN, weldN, cfN = 0, 0, 0, 0
	for _, item in ipairs(Sp.list) do
		if not item.dead then
			local okW = pcall(function()
				if item.kind == "motor" then
					if item.c0 then
						-- Part1 = Part0 * C0 * Transform * C1^-1；要整体绕 Part0 竖轴转 R：
						-- Part1' = Part0 * R * C0 * (原 Transform) * C1^-1 → Transform = C0^-1 * R * C0 * 原 Transform
						item.inst.Transform = item.c0:Inverse() * R * item.c0 * item.orig
					else
						item.inst.Transform = item.orig * CFrame.Angles(0, ang, 0)
					end
					motorN = motorN + 1
				elseif item.kind == "weld0" then
					item.inst.C0 = R * item.orig
					weldN = weldN + 1
				elseif item.kind == "weld1" then
					-- Part0 = Part1 * C1 * C0^-1；要绕 Part1 转 R：Part0' = Part1 * R * C1 * C0^-1
					-- → C0' = C0 * C1^-1 * R^-1 * C1
					item.inst.C0 = item.orig * item.origC1:Inverse() * Rneg * item.origC1
					weldN = weldN + 1
				elseif item.kind == "cf" then
					cfN = cfN + 1
				end
			end)
			if okW then
				writes = writes + 1
			end
		end
	end
	if cfN > 0 then
		writes = writes + Sp.cfWrite()
	end
	if writes > 0 and Wish.ac and Wish.ac.write then
		Wish.ac.write("转圈:写外观Transform/C0")
	end
	local modeName = ""
	if motorN > 0 then
		modeName = modeName .. "motor6d×" .. tostring(motorN)
	end
	if weldN > 0 then
		modeName = modeName .. (modeName ~= "" and " " or "") .. "weld×" .. tostring(weldN)
	end
	if cfN > 0 then
		modeName = modeName .. (modeName ~= "" and " " or "") .. "cframe×" .. tostring(cfN)
	end
	if modeName == "" then
		modeName = "没找到能转的件"
	end
	Wish.spin.mode = modeName
	Wish.spin.writes = writes
	Wish.spin.motorN = motorN
	Wish.spin.weldN = weldN
	Wish.spin.changed = writes
	Wish.spin.turns = ang / (2 * math.pi)
	Wish.spin.lastAt = nowAt
	Wish.spin.msg = string.format("转着，%d 度/秒（已转 %.1f 圈，%s）", Cfg.spinSpeed, Wish.spin.turns, modeName)
end

--------------------------------------------------------------------------------
-- 飞天（C5）：默认锚定飞行；写不进退回速度写法；高度先 20 平滑抬到目标；保留被拉回计数
--------------------------------------------------------------------------------
local Fly = {}
Fly.ch = nil
Fly.s = nil
Fly.liftY = nil
Fly.prevPos = nil

Fly.note = function(pos, v)
	Wish.fly.pullbacks = (Wish.fly.pullbacks or 0) + 1
	Wish.fly.lastPull = string.format("被拉回 #%d：高度 %.0f 格 · 速度 %.0f · s=%.0f",
		Wish.fly.pullbacks, pos and pos.Y or 0, v or 0, Road.s or 0)
	Wish.fly.diag = Wish.fly.lastPull
end

Fly.check = function(pos, v)
	if not Wish.fly.lifted then
		return
	end
	local regress = (Road.s or 0) < (Wish.fly.lastS or 0) - 30
	local moved = Wish.fly.lastPos and pos and (pos - Wish.fly.lastPos).Magnitude > 200
	local speedDrop = Wish.fly.lastSpeed > 80 and v < 5
		and Wish.fly.lastY ~= nil and pos and (Wish.fly.lastY - pos.Y) > 20
	if regress or moved or speedDrop then
		Fly.note(pos, v)
	end
	Wish.fly.lastPos = pos
	Wish.fly.lastSpeed = v or 0
	Wish.fly.lastY = pos and pos.Y
	Wish.fly.lastS = Road.s
end

Fly.restore = function()
	local ch = Fly.ch
	if ch and Wish.fly.savedAnchored ~= nil then
		pcall(function()
			ch.Anchored = Wish.fly.savedAnchored
		end)
		local ok, back = pcall(function() return ch.Anchored end)
		if ok and back == Wish.fly.savedAnchored then
			Wish.fly.anchorRestored = (Wish.fly.anchorRestored or 0) + 1
		end
	end
	Fly.ch = nil
	Fly.s = nil
	Fly.liftY = nil
	Fly.prevPos = nil
	Wish.fly.lifted = false
	Wish.fly.targetY = nil
	Wish.fly.mode = ""
	Wish.fly.line = false
	Wish.fly.msg = "关着"
end

Fly.tick = function(ch, cf, pos, sc, v, dt)
	if not Cfg.flyAuto then
		if Wish.fly.lifted then
			Fly.restore()
		end
		return
	end

	-- 换车：先还原上一辆
	if Fly.ch and Fly.ch ~= ch then
		Fly.restore()
	end
	Fly.ch = ch
	if Fly.s == nil then
		Fly.s = sc or Road.s or 0
	end

	-- 存一次 Anchored 原值
	if Wish.fly.savedAnchored == nil then
		local okA, a = pcall(function() return ch.Anchored end)
		Wish.fly.savedAnchored = okA and a or false
	end

	-- 尝试锚定
	local anchorOK = false
	pcall(function()
		ch.Anchored = true
	end)
	local okBack, back = pcall(function() return ch.Anchored end)
	anchorOK = okBack and back == true
	Wish.fly.anchorOK = anchorOK
	Wish.fly.writeTries = (Wish.fly.writeTries or 0) + 1
	Wish.fly.lastNow = now()

	local flySpeed = math.min(Cfg.maxSpeed, 200)
	-- v1.8：定时通关时飞天速度也按定时要求走（匀速 / 终点前等）
	if Cfg.timedRun and Wish.timed.apply then
		flySpeed = clamp(Wish.timed.apply(flySpeed, sc or Road.s or 0, Road.len, v), 0, 200)
	end
	-- v1.8：直线到终点——从车当前位置直接朝终点飞（直线最短），不沿路线拐
	local lineMode = Cfg.flyLine == true and Road.ok and (Road.len or 0) > 0
	local fx, fz = nil, nil
	if lineMode then
		local fx0, fy0, fz0 = roadPoint(Road.len)
		if fx0 then
			fx, fz = fx0, fz0
		else
			lineMode = false
		end
	end
	local qx, qy, qz, dx, dz = nil, nil, nil, nil, nil
	if lineMode then
		local sNow = clamp(Road.s or sc or 0, 0, math.max(0, Road.len - 1))
		Fly.s = sNow
		qx, qy, qz, dx, dz = roadPoint(sNow)
	else
		Fly.s = Fly.s + flySpeed * dt
		qx, qy, qz, dx, dz = roadPoint(Fly.s)
	end
	Wish.fly.line = lineMode
	local groundY = qy ~= nil and (qy + C.rideH) or pos.Y
	local targetY = groundY + Cfg.flyHeight
	Wish.fly.targetY = targetY

	-- 高度先从 +20 起步，每秒最多再抬 30，平滑到目标
	if Fly.liftY == nil then
		Fly.liftY = pos.Y + 20
	end
	Fly.liftY = math.min(Fly.liftY + 30 * dt, targetY)

	if anchorOK then
		-- 锚定模式：沿路推进 / 直线飞向终点，不写速度
		Wish.fly.mode = "锚定"
		local dirV, np, lineDist = nil, nil, nil
		if lineMode and fx then
			local lx, lz = fx - pos.X, fz - pos.Z
			lineDist = math.sqrt(lx * lx + lz * lz)
			if lineDist > 0.5 then
				lx, lz = lx / lineDist, lz / lineDist
				local step = math.min(flySpeed * dt, lineDist)
				dirV = Vector3.new(lx, 0, lz)
				np = Vector3.new(pos.X + lx * step, 0, pos.Z + lz * step)
			else
				dirV = Vector3.new(dx or 0, 0, dz or 0)
				if dirV.Magnitude < 0.01 then
					dirV = cf.LookVector
				end
				dirV = dirV.Unit
				np = Vector3.new(pos.X, 0, pos.Z)
			end
		elseif qx then
			dirV = Vector3.new(dx, 0, dz)
			if dirV.Magnitude < 0.01 then
				dirV = cf.LookVector
			end
			dirV = dirV.Unit
			np = Vector3.new(qx, 0, qz)
		end
		if np and dirV then
			local ny = pos.Y + (Fly.liftY - pos.Y) * 0.5
			np = Vector3.new(np.X, ny, np.Z)
			pcall(function()
				ch.CFrame = CFrame.lookAt(np, np + dirV)
			end)
			if Wish.ac and Wish.ac.write then
				Wish.ac.write("飞天:锚定推进", np, true)
			end
		end
		Wish.fly.lifted = true
		Wish.fly.diag = string.format("模式=锚定%s · Anchored 原值=%s · 写回生效=%s · 高度差 %.0f · 被拉回 %d 次",
			lineMode and "·直线" or "·路线",
			tostring(Wish.fly.savedAnchored), tostring(anchorOK),
			pos and targetY and (pos.Y - targetY) or 0, Wish.fly.pullbacks or 0)
		Wish.fly.msg = string.format("飞着（锚定%s）：高出路面 %.0f 格（目标 +%d）· 速度 %.0f%s · 被拉回 %d 次",
			lineMode and "·直线" or "", pos.Y - groundY, Cfg.flyHeight, flySpeed,
			lineDist and string.format(" · 距终点 %.0f 格", lineDist) or "", Wish.fly.pullbacks or 0)
	else
		-- 锚定写不进：退回速度写法
		Wish.fly.mode = "速度"
		Wish.fly.lifted = true
		local vy = clamp((Fly.liftY - pos.Y) * 3, -80, 80)
		local eff = Cfg.stealth and Cfg.stealthSpeed > 0 and math.min(Cfg.maxSpeed, Cfg.stealthSpeed) or Cfg.maxSpeed
		local fw = math.min(eff, math.max(v, 200))
		local dir = cf.LookVector
		if lineMode and fx then
			local lx, lz = fx - pos.X, fz - pos.Z
			local ld = math.sqrt(lx * lx + lz * lz)
			if ld > 0.5 then
				dir = Vector3.new(lx / ld, 0, lz / ld)
			end
		end
		pcall(function()
			ch.AssemblyLinearVelocity = dir * fw + Vector3.new(0, vy, 0)
		end)
		if Wish.ac and Wish.ac.write then
			Wish.ac.write("飞天:速度写法")
		end
		Wish.fly.diag = string.format("锚定失败：Anchored 写不进去，改回速度写法%s；被拉回 %d 次",
			lineMode and "（直线方向）" or "", Wish.fly.pullbacks or 0)
		Wish.fly.msg = "锚定写不进去，改速度写法（被拉回 " .. tostring(Wish.fly.pullbacks or 0) .. " 次）"
	end

	Fly.check(pos, v)
end

--------------------------------------------------------------------------------
-- 过弯漂移（C2）：方向 + 油门 + 手刹按住 ≥0.2s，不改 Tune / 速度 / 位置
--------------------------------------------------------------------------------
local Drift = {}
Drift.throttleFloor = 0

Drift.reset = function()
	Drive.inputHandbrake = false
	Wish.drift.active = false
	Wish.drift.phase = "idle"
	Wish.drift.handbrake = false
	Wish.drift.msg = "关着"
	Drift.throttleFloor = 0
end

Drift.tick = function(ch, v, steer, dt)
	local cct = G.CarController
	local tune = AD.tuneRig()
	local da = tune and tune.DriftAssist
	local df = tune and tune.DriftFeel
	local init = (da and da.Initiate) or {}
	local dSpeed = tonumber(init.Speed) or 28
	local dThrottle = tonumber(init.Throttle) or 0.5
	local hold = tonumber(da and da.HandbrakeHold) or 0.2
	local cooldown = tonumber(df and df.EnterCooldown) or 1.2

	local st = (cct and cct.state) or {}
	local driftOn = st.drifting == true
	local share = tonumber(st.driftShare) or 0
	local slide = tonumber(st.slide) or tonumber(st.bodySlip) or 0

	local sc = Road.s or 0
	local angAhead = AD.bendDeg(sc)
	local nowAt = now()

	-- 不满足条件：直路 / 关开关 / 非输入接管 / 没在跑 / 终局
	if not (Cfg.drift and Cfg.driveMode == "input" and Drive.running and not Drive.endStopping) then
		if Wish.drift.active then
			Drift.reset()
		end
		Drift.throttleFloor = 0
		return steer, 0
	end

	-- 冷却中
	if nowAt < (Wish.drift.cooldownUntil or 0) then
		Drift.throttleFloor = 0
		return steer, 0
	end

	local phase = Wish.drift.phase
	local ready = angAhead >= 12 and v >= dSpeed

	if phase == "idle" then
		if ready then
			Wish.drift.active = true
			Wish.drift.phase = "enter"
			Wish.drift.startedAt = nowAt
			Wish.drift.holdUntil = nowAt + hold
			Wish.drift.count = (Wish.drift.count or 0) + 1
			Wish.drift.lastTrigger = nowAt
			-- 入弯：方向跟弯 + 油门地板 + 手刹按住
			Drive.inputHandbrake = true
			Wish.drift.handbrake = true
			Drift.throttleFloor = dThrottle
			Wish.drift.reason = "入弯"
			if Wish.ac and Wish.ac.write then
				Wish.ac.write("漂移:手刹+方向+油门")
			end
		end
	elseif phase == "enter" then
		if nowAt >= Wish.drift.holdUntil then
			-- 弯还在且车在漂 → 保持；否则出弯
			if angAhead >= 8 and (driftOn or share > 0.05) then
				Wish.drift.phase = "hold"
				Drive.inputHandbrake = false
				Wish.drift.handbrake = false
				Drift.throttleFloor = dThrottle
			else
				Wish.drift.phase = "exit"
			end
		end
	elseif phase == "hold" then
		-- 横向滑移明显就允许一点反打（≤0.25）
		local counter = 0
		if slide > 0.15 then
			counter = clamp(-steer * 0.25, -0.25, 0.25)
		end
		steer = clamp(steer + counter, -1, 1)
		Wish.drift.exits = Wish.drift.exits or 0
		-- 出弯条件要持续 0.4s：弯度 <6° 持续 0.4s，或车不再漂（drifting 假且 driftShare≤0.05）持续 0.4s
		if angAhead < 6 then
			Wish.drift.outAt = Wish.drift.outAt or nowAt
		else
			Wish.drift.outAt = nil
		end
		if not driftOn and share <= 0.05 then
			Wish.drift.noDriftAt = Wish.drift.noDriftAt or nowAt
		else
			Wish.drift.noDriftAt = nil
		end
		local straightOut = Wish.drift.outAt and (nowAt - Wish.drift.outAt >= 0.4)
		local noDriftOut = Wish.drift.noDriftAt and (nowAt - Wish.drift.noDriftAt >= 0.4)
		if straightOut or noDriftOut then
			Wish.drift.phase = "exit"
		end
	elseif phase == "exit" then
		Drive.inputHandbrake = false
		Wish.drift.handbrake = false
		Wish.drift.cooldownUntil = nowAt + cooldown
		Wish.drift.phase = "idle"
		Wish.drift.active = false
		Drift.throttleFloor = 0
	end

	-- 速度掉到 20 以下不再压地板
	if v < 20 then
		Drift.throttleFloor = dThrottle
	end

	Wish.drift.angle = angAhead
	Wish.drift.speed = v
	Wish.drift.steer = steer
	Wish.drift.handbrake = Drive.inputHandbrake == true
	Wish.drift.lastAt = nowAt
	Wish.drift.msg = string.format("漂着（%s） 弯度 %.1f° 速度 %.0f 手刹 %s · 已漂 %d 次",
		Wish.drift.phase, angAhead, v, Drive.inputHandbrake and "开" or "关", Wish.drift.count or 0)
	Wish.input.drift = Wish.drift.active
	return steer, Drift.throttleFloor
end

--------------------------------------------------------------------------------
-- 驾驶流程簇 v2（2.0.0 全部重写）
-- 底子：ScriptBlox 上 KeDa8 的「Open source auto drive」（Dec 2026）
--   看前视点 → 夹角 → 方向盘；前视按曲率限速（sqrt(a*20/theta + 2*decel*d)）；
--   侧向避障射线；翻了 / 歪了 / 离线远 → 摆正；卡住 → 推一把，推 5 次不行 reset()。
-- 两种输出：
--   input   → 只写 Drive.inputSteer/Throttle/Brake，CarInput.Read 钩子里回填（不改位置）
--   physics → 每帧写 AssemblyLinearVelocity / AssemblyAngularVelocity（KeDa8 原版写法）
-- 共用的：速度规划 AD.speedPlan、前视 AD.lookDir、夹角 AD.angleTo
--------------------------------------------------------------------------------
AD.rideH = C.rideH

-- 一个弯允许多快（vt）：两种模式共用这一份（曲线限速 + 弯道最高速度 + 低调 + 到终点前减速 + 定时通关）
AD.speedPlan = function(sc, v)
	local rln = Road.len or 0
	local vm = tonumber(Cfg.maxSpeed) or 300
	if Cfg.stealth and (tonumber(Cfg.stealthSpeed) or 0) > 0 then
		vm = math.min(vm, Cfg.stealthSpeed)
	end
	local curved = false
	if Cfg.cornerBrake then
		for i = 1, #C.horizons do
			local d = C.horizons[i]
			local _, _, _, ax, az = roadPoint(sc + d)
			local _, _, _, bx, bz = roadPoint(sc + d + 20)
			if ax and bx then
				local th = math.acos(clamp(ax * bx + az * bz, -1, 1))
				if th > 0.02 then
					curved = true
					local va = math.sqrt(C.accel * 20 / th + 2 * C.decel * d)
					if va < vm then
						vm = va
					end
				end
			end
		end
		if curved then
			local cm = clamp(tonumber(Cfg.cornerMax) or 200, 60, 400)
			if cm < vm then
				vm = cm
			end
		end
	end
	local rem = rln - sc
	if Cfg.stopAtEnd and rem < 150 then
		vm = clamp(rem * 0.22, 20, vm)
	end
	if Cfg.timedRun and AD.timedApply then
		vm = AD.timedApply(vm, sc, rln, v)
	end
	Drive.limit = vm
	return vm, curved
end

-- 车头相对目标方向的夹角（弧度；左 = 正，跟 input 模式的方向盘符号一致）
AD.angleTo = function(cf, dx, dz)
	local dir = Vector3.new(dx, 0, dz)
	local lv = cf.LookVector
	local fl = Vector3.new(lv.X, 0, lv.Z)
	if fl.Magnitude > 0.01 then
		fl = fl.Unit
	else
		fl = dir
	end
	return math.atan2(fl:Cross(dir).Y, fl:Dot(dir))
end

-- 前视点方向：返回 dx, dz, 前视距离（KeDa8：clamp(v*0.4+14, 18, 95)，太近就退回切线）
AD.lookDir = function(pos, sc, v)
	local rln = Road.len or 0
	local la = clamp(v * 0.4 + 14, 18, 95)
	local target = sc + la
	local maxS = math.max(sc, rln - 0.5)
	if target > maxS then
		target = maxS
	end
	local tx, _, tz = roadPoint(target)
	local dx, dz
	if tx then
		dx, dz = tx - pos.X, tz - pos.Z
	else
		local _, _, _, fx, fz = roadPoint(sc)
		dx, dz = fx or 0, fz or 1
	end
	local dl = math.sqrt(dx * dx + dz * dz)
	if dl < 2 then
		local _, _, _, fx, fz = roadPoint(sc)
		dx, dz, dl = fx or 0, fz or 1, 1
	end
	return dx / dl, dz / dl, la
end

-- 侧向避障（KeDa8 原版）：正前 v*0.5+12 打一条射线，有东西就看左前 / 右前哪边空 → 返回 ±1
AD.sideProbe = function(pos, dir, rgt, v)
	if Cfg.carNoclip then
		return 0
	end
	if not (R.params and Workspace.Raycast) then
		return 0
	end
	local sd = 0
	pcall(function()
		R.params.FilterDescendantsInstances = R.extras()
		local org = pos + Vector3.new(0, 1.2, 0)
		local fd = v * 0.5 + 12
		if Workspace:Raycast(org, (dir + Vector3.new(0, 0.1, 0)).Unit * fd, R.params) then
			local a1 = Workspace:Raycast(org, (dir + rgt * 0.6).Unit * fd, R.params)
			local a2 = Workspace:Raycast(org, (dir - rgt * 0.6).Unit * fd, R.params)
			if a1 and (not a2 or a2.Distance > a1.Distance) then
				sd = -1
			elseif a2 then
				sd = 1
			end
		end
	end)
	return sd
end

-- 正前方有没有挡（input 模式轻刹用）
AD.frontHit = function(pos, dir, fd)
	if not (R.params and Workspace.Raycast) then
		return false, nil
	end
	local ok, hit = pcall(function()
		R.params.FilterDescendantsInstances = R.extras()
		return Workspace:Raycast(pos + Vector3.new(0, 1.2, 0), dir * fd, R.params)
	end)
	if ok and hit then
		return true, hit.Distance
	end
	return false, nil
end

-- rig().Tune（卡住判定阈值用）
AD.tuneRig = function()
	local cct = G.CarController
	if not cct then
		return nil
	end
	local ok, rg = pcall(function()
		return cct.rig and cct.rig()
	end)
	if ok and type(rg) == "table" and type(rg.Tune) == "table" then
		return rg.Tune
	end
	return nil
end

-- 前方弯度（度；漂移判定用）
AD.bendDeg = function(sc)
	local maxA = 0
	local prevDx, prevDz
	for _, d in ipairs({ 15, 25, 35, 50, 70 }) do
		local _, _, _, dx, dz = roadPoint(sc + d)
		if dx then
			if prevDx then
				local a = math.acos(clamp(prevDx * dx + prevDz * dz, -1, 1))
				if a > maxA then
					maxA = a
				end
			end
			prevDx, prevDz = dx, dz
		end
	end
	return math.deg(maxA)
end

-- 这一帧在哪：s、夹过的 sc、速度（RoadPath.project + ride 回贴，读不到 s 就报错返回 nil）
AD.locate = function(ch)
	local pos = ch.Position
	local s = roadProject(pos.X, pos.Z)
	if type(s) ~= "number" then
		Drive.lastMsg = "RoadPath.project 没给数"
		return nil
	end
	if s < 3 then
		Drive.endSeen = false
	end
	roadRide(pos.X, pos.Z)
	local rln = Road.len or 0
	local sc = clamp(s, 0, math.max(0, rln - 1))
	Road.s = sc
	return sc, rln, ch.AssemblyLinearVelocity.Magnitude
end

--------------------------------------------------------------------------------
-- input 模式：只写 Drive.inputSteer / inputThrottle / inputBrake / inputHandbrake
--------------------------------------------------------------------------------
AD.input = function(ch, dt)
	local cf = ch.CFrame
	local pos = cf.Position
	local sc, rln, v = AD.locate(ch)
	if not sc then
		return
	end

	-- 终局 / 缓停：不原地给油（1.9.7 Dr.inputSteer 原守卫）
	local stNow = lower(tostring(Car.runState or ""))
	if string.find(stNow, "finish") ~= nil or Drive.endLatched or Drive.endStopping then
		Drive.inputThrottle = 0
		Drive.inputBrake = 0.2
		Drive.inputSteer = 0
		Drive.inputHandbrake = false
		Wish.input.mode = "input"
		Wish.input.msg = "到终点，不加油"
		Drive.lastMsg = "到终点，不加油"
		return
	end

	local vt = AD.speedPlan(sc, v)

	local dx, dz, la = AD.lookDir(pos, sc, v)
	local dir = Vector3.new(dx, 0, dz)
	local rgt = Vector3.new(-dz, 0, dx)
	local qx, _, qz = roadPoint(sc)
	local ang = AD.angleTo(cf, dx, dz)
	local lat = 0
	if qx then
		lat = (pos.X - qx) * rgt.X + (pos.Z - qz) * rgt.Z
	end

	-- 走线：航向误差 + 中线回拉；方向盘每秒最多动 3.5，小死区回正
	local target = clamp(ang * 1.1 + clamp(lat * 0.04, -0.6, 0.6), -1, 1)
	local step = 3.5 * dt
	local st = Drive.inputSteer + clamp(target - Drive.inputSteer, -step, step)
	if math.abs(target - Drive.inputSteer) < 0.02 and math.abs(target) < 0.03 then
		st = 0
	end
	Drive.inputSteer = clamp(st, -1, 1)
	Drive.inputCurv = ang
	Drive.inputLook = la
	Drive.ang = ang

	-- 油门 / 刹车：按目标速度三档
	local th, br = 0.35, 0
	if vt <= 0.5 then
		th, br = 0, 1
	elseif v > vt * 1.08 then
		th, br = 0, 0.45
	elseif v < vt * 0.88 then
		th, br = 1, 0
	end
	local blocked, bd = AD.frontHit(pos, dir, v * 0.5 + 12)
	if blocked and (bd == nil or bd < 12) then
		th, br = 0, 0.2
	end

	-- 过弯漂移（只用输入接管）
	local stOut, floor = Drift.tick(ch, v, Drive.inputSteer, dt)
	Drive.inputSteer = stOut
	if floor and floor > 0 and th < floor then
		th = floor
	end

	Drive.inputThrottle, Drive.inputBrake = th, br

	-- 卡住：速度 < 12 够久 → CarController.reset()（2 秒最多一次）
	if Cfg.stuckFix then
		local stuckSec = 2.5
		local tune = AD.tuneRig()
		if tune and type(tune.Recover) == "table" and type(tune.Recover.StuckSeconds) == "number" then
			stuckSec = tune.Recover.StuckSeconds
		end
		if v < 12 then
			Drive.inputStuck = (Drive.inputStuck or 0) + dt
		else
			Drive.inputStuck = 0
		end
		if Drive.inputStuck > stuckSec and now() - (Drive.lastNudge or 0) >= 2 then
			Drive.lastNudge = now()
			Drive.stuckCalls = (Drive.stuckCalls or 0) + 1
			Drive.resets = Drive.stuckCalls
			Wish.input.resets = Drive.stuckCalls
			local ok = pcall(function()
				G.CarController.reset()
			end)
			if Wish.ac and Wish.ac.write then
				Wish.ac.write(ok and "输入接管:调CarController.reset" or "输入接管:reset失败")
			end
		end
	end

	Wish.input.mode = "input"
	Wish.input.target = vt
	Wish.input.lat = lat
	Wish.input.heading = ang
	Wish.input.steer = Drive.inputSteer
	Wish.input.throttle = th
	Wish.input.brake = br
	Wish.input.vm = vt
	Wish.input.stuck = Drive.inputStuck or 0
	Wish.input.msg = string.format("在开（输入接管） 速度 %.0f / 目标 %.0f · 方向盘 %.2f · 油门 %.2f 刹车 %.2f · 弯度 %.2f · 前视 %.0f",
		v, vt, Drive.inputSteer, th, br, ang, la)
	Drive.lastMsg = Wish.input.msg
end

--------------------------------------------------------------------------------
-- physics 模式：KeDa8 原版（每帧写 AssemblyLinearVelocity / AssemblyAngularVelocity）
--------------------------------------------------------------------------------
AD.physics = function(ch, dt)
	local cf = ch.CFrame
	local pos = cf.Position
	local sc, rln, v = AD.locate(ch)
	if not sc then
		return
	end
	if ch.Anchored then
		Drive.lastMsg = "车被锚定着，物理接管先不动"
		return
	end
	local cv = ch.AssemblyLinearVelocity
	local vt = AD.speedPlan(sc, v)

	local dx, dz, la = AD.lookDir(pos, sc, v)
	local dir = Vector3.new(dx, 0, dz)
	local rgt = Vector3.new(-dz, 0, dx)
	local qx, qy, qz = roadPoint(sc)
	local ang = AD.angleTo(cf, dx, dz)
	Drive.ang = ang
	Drive.steer = clamp(ang * 1.2, -1, 1)

	-- 角速度（KeDa8：clamp(ang*3.2, -4.5, 4.5) 按 0.35 平滑）
	Drive.angVel = Drive.angVel + (clamp(ang * 3.2, -4.5, 4.5) - Drive.angVel) * 0.35
	ch.AssemblyAngularVelocity = Vector3.new(0, Drive.angVel, 0)

	-- 侧向避障（KeDa8：sd*14 按 0.18 平滑）
	local sd = AD.sideProbe(pos, dir, rgt, v)
	Drive.side = Drive.side + (sd * 14 - Drive.side) * 0.18

	-- 速度：cv·dir 往 vt 追（KeDa8 的 *0.6）
	local fwd = cv:Dot(dir)
	local fw = clamp(fwd + (vt - fwd) * 0.6, -10, vt)
	local lt = clamp(cv:Dot(rgt) * 0.15 + Drive.side, -25, 25)
	local qy2 = qy or pos.Y
	local dy = qy2 + C.rideH - pos.Y
	local vy = cv.Y + (clamp(dy * 9, -70, 70) - cv.Y) * 0.6
	ch.AssemblyLinearVelocity = dir * fw + rgt * lt + Vector3.new(0, vy, 0)

	-- 翻了 / 歪得厉害 / 离线太远：摆正（KeDa8 原版判据）
	local lv = cf.LookVector
	local offD = qx and math.sqrt((qx - pos.X) ^ 2 + (qz - pos.Z) ^ 2) or 0
	if math.abs(cf.RightVector.Y) > 0.35 or math.abs(lv.Y) > 0.55 or math.abs(dy) > 45
		or math.abs(ang) > 2.4 or offD > 40 then
		local np = pos + dir * 4 + Vector3.new(0, dy, 0)
		pcall(function()
			ch.CFrame = CFrame.lookAt(np, np + dir)
		end)
		ch.AssemblyAngularVelocity = Vector3.zero
		Drive.angVel, Drive.side = 0, 0
		Drive.flips = (Drive.flips or 0) + 1
		if Wish.ac and Wish.ac.write then
			Wish.ac.write("物理接管:摆正")
		end
	end

	-- 卡住（KeDa8）：s 不走 + 速度 < 12 → 每 1.2 秒推一把；推 5 次还不行 → reset()
	if Cfg.stuckFix then
		if sc > (Drive.stuckS or 0) + 1 then
			Drive.stuckS = sc
			Drive.stuck = 0
			Drive.nudges = 0
		elseif v < 12 then
			Drive.stuck = (Drive.stuck or 0) + dt
			if Drive.stuck > 1.2 and now() - (Drive.lastNudge or 0) > 1.2 then
				Drive.lastNudge = now()
				Drive.nudges = (Drive.nudges or 0) + 1
				if Drive.nudges > 5 then
					Drive.nudges = 0
					Drive.resets = (Drive.resets or 0) + 1
					Wish.input.resets = Drive.resets
					local ok = pcall(function()
						G.CarController.reset()
					end)
					if Wish.ac and Wish.ac.write then
						Wish.ac.write(ok and "物理接管:调CarController.reset" or "物理接管:reset失败")
					end
				else
					pcall(function()
						local np = Vector3.new(qx or pos.X, qy2 + C.rideH + 1, qz or pos.Z) + dir * 12
						ch.CFrame = CFrame.lookAt(np, np + dir)
					end)
					ch.AssemblyLinearVelocity = dir * 25
					Drive.angVel, Drive.side = 0, 0
					if Wish.ac and Wish.ac.write then
						Wish.ac.write("物理接管:卡住推一把")
					end
				end
			end
		end
	end

	Wish.input.mode = "physics"
	Wish.input.target = vt
	Wish.input.lat = 0
	Wish.input.heading = ang
	Wish.input.steer = Drive.steer
	Wish.input.throttle = 1
	Wish.input.brake = 0
	Wish.input.vm = vt
	Wish.input.stuck = Drive.stuck or 0
	Wish.input.msg = string.format("在开（物理接管） 速度 %.0f / 目标 %.0f · 转角 %.2f · 角速度 %.2f · 偏侧 %.1f",
		v, vt, ang, Drive.angVel, Drive.side)
	Drive.lastMsg = Wish.input.msg
end

-- 每帧入口：飞天先判（两种模式共用），抬起来以后下面两种接管都不动
AD.step = function(dt)
	local ch = Car.chassis
	if not (ch and ch.Parent) then
		Drive.lastMsg = "现在找不到车壳子"
		return
	end
	if not (Road.ok and G.RoadPath and G.road) then
		Drive.lastMsg = "路网没读到，没法自动开"
		return
	end
	local cf = ch.CFrame
	local pos = ch.Position
	local sc0 = roadProject(pos.X, pos.Z)
	if type(sc0) ~= "number" then
		sc0 = Road.s or 0
	end
	local v0 = ch.AssemblyLinearVelocity.Magnitude
	Fly.tick(ch, cf, pos, clamp(sc0, 0, math.max(0, (Road.len or 0) - 1)), v0, dt)
	if Wish.fly.lifted then
		return
	end
	if Cfg.driveMode == "input" then
		AD.input(ch, dt)
	else
		AD.physics(ch, dt)
	end
end

--------------------------------------------------------------------------------
-- 定时通关：重写（1.9.3 删倒计时块时把算速度的函数一起删了，1.9.4 起开着就在 Dr.inputSteer 报错）
-- 返回这一帧允许的目标速度
--------------------------------------------------------------------------------
local Round = {}
Round.stateNow = function()
	if G.RunClient then
		local ok, st = pcall(function()
			return G.RunClient.state and G.RunClient.state()
		end)
		if ok and st ~= nil then
			return tostring(st)
		end
	end
	return tostring(Car.runState or "")
end
Round.elapsedNow = function()
	local rc = G.RunClient
	if rc and rc.elapsed then
		local ok, e = pcall(function()
			return rc.elapsed()
		end)
		if ok and e ~= nil then
			return tonumber(e)
		end
	end
	return nil
end

AD.timedApply = function(vt, sc, rln, v)
	local td = Wish.timed
	local base = tonumber(vt) or 0
	if not Cfg.timedRun then
		td.on = false
		td.phase = ""
		td.msg = "关着"
		td.want = base
		return base
	end
	td.on = true
	local target = clamp(tonumber(Cfg.timedTarget) or 180, 10, 1200)
	local elapsed = Round.elapsedNow()
	if elapsed == nil then
		elapsed = now() - (Drive.startedAt or now())
		if elapsed < 0 then
			elapsed = 0
		end
	end
	local remT = target - elapsed
	local remD = math.max(0, (tonumber(rln) or Road.len or 0) - (tonumber(sc) or Road.s or 0))
	td.target = target
	td.elapsed = elapsed
	td.remT = remT
	td.remD = remD
	if remT <= 0 then
		td.phase = "超时"
		td.want = base
		td.msg = string.format("已超时 %.1f 秒（目标 %d 秒）· 离终点 %.0f 格", -remT, target, remD)
		return base
	end
	if Cfg.timedMode == "wait" then
		-- 早点到终点：在终点前「终点前等待距离」处等，把剩余时间耗到 0 再冲（1.9.2 原算法）
		local hold = clamp(tonumber(Cfg.timedHold) or 12, 5, 60)
		if remD <= hold then
			local crossT = hold / math.max(20, math.min(Cfg.maxSpeed, 200)) + 0.3
			if remT > crossT then
				td.phase = "等时间"
				td.want = 0
				td.msg = string.format("等时间：剩 %.1f 秒（目标 %d 秒）· 离终点 %.0f 格（等 %.0f 格内）", remT, target, remD, hold)
				return 0
			end
			td.phase = "冲线"
			td.want = Cfg.maxSpeed
			td.msg = string.format("冲线：剩 %.1f 秒 · 离终点 %.0f 格", remT, remD)
			return math.min(base, tonumber(Cfg.maxSpeed) or base)
		end
		-- 离等待点越近限速越低（按 60 格/秒² 的保守减速度算刹车距离），否则全速冲过来停不住
		local allow = math.sqrt(2 * 60 * math.max(0, remD - hold))
		local want = math.min(Cfg.maxSpeed, allow)
		td.phase = "赶路"
		td.want = want
		td.msg = string.format("赶路：剩 %.1f 秒（目标 %d 秒）· 离终点 %.0f 格 · 限速 %.0f 格/秒", remT, target, remD, want)
		return math.min(base, want)
	end
	-- 匀速模式：剩余距离 / 剩余时间 = 要跑的平均速度，别超当前弯道允许的速度
	local hi = math.max(5, tonumber(Cfg.maxSpeed) or 260)
	local want = clamp(remD / math.max(remT, 0.1), 5, hi)
	td.phase = "匀速"
	td.want = want
	td.msg = string.format("匀速：目标 %d 秒 · 已过 %.1f 秒 · 剩 %.1f 秒 / %.0f 格 · 要求 %.0f 格/秒", target, elapsed, remT, remD, want)
	return math.min(base, want)
end
Wish.timed.apply = function(vt, sc, rln, v)
	return AD.timedApply(vt, sc, rln, v)
end

--------------------------------------------------------------------------------
-- 到终点：判终点 / 缓停 / 自动再开
--------------------------------------------------------------------------------
AD.checkEnd = function()
	if STOPPED then
		return
	end
	local state = lower(tostring(Car.runState or ""))
	local hitState = string.find(state, "finish") ~= nil
	-- 8400 格长路上 progress >= 0.995 等于离终点 42 格就触发，会把定时通关提前截停，所以按 s 判
	local hitRoad = Road.ok and (Road.s >= Road.len - 4 or ((Road.len or 0) <= 0 and (Road.progress or 0) >= 0.995))
	if hitState or hitRoad then
		Drive.endCount = (Drive.endCount or 0) + 1
	else
		Drive.endCount = 0
	end
	if Road.ok and Road.s < 3 then
		Drive.endLatched = false
	elseif state ~= "" and not hitState then
		Drive.endLatched = false
	end
	if Drive.endLatched or Drive.endStopping then
		return
	end
	if Drive.endCount < 2 then
		return
	end
	Drive.finishWhy = hitState and ("runState=" .. tostring(Car.runState))
		or ("s=" .. string.format("%.1f", Road.s) .. " len=" .. Road.len)
	if not Cfg.stopAtEnd then
		return
	end

	Drive.endStopping = true
	Drive.endStopAt = now()
	Cfg.flyAuto = false
	Fly.restore()
	Sp.restore()
	Cfg.spin = false
end

-- 到终点：收尾（停开关、车还你、提示记一条）
AD.lightStop = function()
	Drive.running = false
	Drive.endStopping = false
	Drive.armed = true
	Drive.endLatched = true
	Cfg.autoGas = false
	Cfg.boost = false
	Pre.wantBoost = false
	Cfg.flyAuto = false
	Fly.restore()
	Sp.restore()
	Drift.reset()
	Cfg.spin = false
	Cfg.drift = false
	pcall(InputHookApply)
	if SyncUI then
		pcall(SyncUI)
	end
	-- v1.9.2：停下以后调一次 CarController.reset()，把车放回路上（这一趟只调一次）
	local okR = EndResetCarOnce("到终点")
	notify("到终点了", okR and "停了，并 reset 了一次车的位置。下一局开始会自动再开。" or "停了；reset 车的位置没调通。下一局开始会自动再开。", "solar:stop-bold", 4)
	remember("到终点", "自动开车轻停（待命）：" .. tostring(Drive.finishWhy) .. (okR and "；reset 了一次车的位置" or "；reset 没调通"))
	Drive.lastMsg = okR and "到终点，停了，reset 了一次车的位置（待命中）" or "到终点，自动停（待命中）"
end

AutoResumeTick = function()
	if STOPPED then
		return
	end
	if not Cfg.autoDrive or not Drive.armed or Drive.running or Drive.endStopping then
		return
	end
	if Drive.endLatched then
		local st = Round.stateNow()
		local terminal = string.find(lower(st), "finish") ~= nil
		local fresh = (Road.ok and Road.s < 3) or (st ~= "" and not terminal)
		if not fresh then
			return
		end
		Drive.endLatched = false
	end
	local ok, msg = DriveStart()
	if not ok then
		Drive.lastMsg = "自动再开没起来：" .. tostring(msg)
	end
end


-- 听令 / 冲线 / 车头黄线 / 终点高亮 三个临时屏蔽的还原（0.2 秒一圈）
function listenerQuiet()
	local cap = math.huge
	pcall(function()
		if not G.Shared then
			return
		end
		local cf = findChild(G.Shared, "Config")
		local m = cf and findChild(cf, "Listener")
		if not m then
			return
		end
		local ok, LCfg = pcall(require, m)
		if not ok or type(LCfg) ~= "table" then
			return
		end
		if type(LCfg.Quiet) == "number" then
			cap = LCfg.Quiet - 2
		end
		if LCfg.Maps and G.World and G.World.Id ~= nil and LCfg.Maps[G.World.Id] then
			cap = math.min(cap, 44)
		end
	end)
	return cap
end

function finishSprintStop(why)
	local f = Wish.finish
	if f.running then
		f.ends = (f.ends or 0) + 1
	end
	f.running = false
	f.phase = why or ""
	if why == "到终点了" then
		f.msg = "到终点，冲线结束"
	else
		f.msg = "关着"
	end
end

function finishSprintStep(dt)
	local f = Wish.finish
	if STOPPED or not Cfg.autoFinish then
		if f.running then
			finishSprintStop("关着")
		else
			f.msg = "关着"
			f.phase = ""
		end
		return
	end
	f.on = true
	local ch = Car.chassis
	if not (Car.has and ch and ch.Parent and not ch.Anchored) then
		if f.running then
			finishSprintStop("没车了")
		end
		f.msg = "没在车上 / 没车，等车上路"
		f.phase = "等车"
		return
	end
	if not (Road.ok and G.RoadPath and G.road) then
		f.msg = "路网没读到，冲线用不了"
		f.phase = "等路网"
		return
	end
	local pos = ch.Position
	local s = roadProject(pos.X, pos.Z)
	if not s then
		f.msg = "RoadPath.project 没给出数"
		return
	end
	local rln = Road.len
	f.rem = math.max(0, rln - s)
	local state = lower(tostring(Car.runState or ""))
	if string.find(state, "finish") ~= nil or Drive.endLatched or Drive.endStopping or f.rem <= 2 then
		if f.running then
			finishSprintStop("到终点了")
		else
			f.msg = "已到终点"
			f.phase = "终点"
		end
		return
	end
	local triggerM = tonumber(Cfg.finishDistM) or 80
	if f.rem * STUD_M > triggerM then
		if f.running then
			finishSprintStop("超出距离")
		end
		f.phase = "等距离"
		f.msg = string.format("等离终点 ≤ %d 米（现在还有 %s）", math.floor(triggerM), fmtMeters(f.rem))
		return
	end

	-- 开始滑行
	if not f.running then
		f.running = true
		f.startAt = now()
		f.seatFixes = 0
		f.phase = "滑行"
	end

	-- 听令减速：Listener 地图 / 屏幕出现听令文字就压到 44 以下
	local cap = listenerQuiet()
	f.listenCap = cap
	local hiz = clamp(tonumber(Cfg.finishSpeed) or 215, 60, 260)
	if cap < hiz then
		hiz = cap
	end
	if Pre.listeningNow then
		hiz = math.min(hiz, math.min(cap, 44))
	end
	-- 前 5 秒软踩油（照 clean_main：0.75 → 1）
	local runT = now() - (f.startAt or now())
	if runT < 5 then
		hiz = hiz * (0.75 + 0.25 * (runT / 5))
	end
	f.speed = hiz

	-- 座位被弹出来（被抓）就坐回去，滑行不断
	local hm = getHumanoid()
	if hm then
		local chr = LocalPlayer.Character
		local seat = ch.Parent and ch.Parent:FindFirstChild("DriverSeat", true)
		if seat and hm.SeatPart ~= seat and chr and chr.PrimaryPart then
			f.seatFixes = (f.seatFixes or 0) + 1
			pcall(function()
				chr:PivotTo(seat.CFrame * CFrame.new(0, 1.5, 0))
				task.wait()
				seat:Sit(hm)
			end)
		end
	end

	local aheadS = math.min(s + math.max(30, hiz * 0.45), rln - 2)
	local x, y, z, dx, dz = roadPoint(aheadS)
	if not x then
		f.msg = "RoadPath.pointAt 没给出点"
		return
	end
	local dir = Vector3.new(x, 0, z) - Vector3.new(pos.X, 0, pos.Z)
	if dir.Magnitude < 1 then
		dir = Vector3.new(dx or 0, 0, (dz and dz ~= 0) and dz or 1)
	end
	if dir.Magnitude < 0.001 then
		dir = Vector3.new(0, 0, 1)
	end
	dir = Vector3.new(dir.X, 0, dir.Z).Unit

	-- 高度：往路面高度 +1.2 贴；太低就用向下射线兜底往上抬（照 clean_main）
	local dy = ((y or pos.Y) + 1.2 - pos.Y) * 5.5
	dy = clamp(dy, -90, 100)
	pcall(function()
		if R.params and Workspace.Raycast then
			R.params.FilterDescendantsInstances = { ch, LocalPlayer.Character }
			local hit = Workspace:Raycast(pos, Vector3.new(0, -60, 0), R.params)
			R.params.FilterDescendantsInstances = R.extras()
			if hit and hit.Distance < 2 then
				dy = math.max(dy, 45)
			end
		end
	end)

	ch.AssemblyLinearVelocity = Vector3.new(dir.X * hiz, dy, dir.Z * hiz)

	-- 车头顺着路：只写角速度，不写 CFrame
	local lv = ch.CFrame.LookVector
	local yawNow = math.atan2(-lv.X, -lv.Z)
	local yawWant = math.atan2(-dir.X, -dir.Z)
	local yawErr = (yawWant - yawNow + math.pi) % (2 * math.pi) - math.pi
	local yawRate = clamp(yawErr * 2.5, -3, 3)
	ch.AssemblyAngularVelocity = Vector3.new(0, yawRate, 0)

	f.phase = "滑行"
	f.msg = string.format("冲线中：离终点 %s · 按 %.0f 格/秒 · 已滑 %.1f 秒", fmtMeters(f.rem), hiz, runT)
end
Wish.finishStep = finishSprintStep

--------------------------------------------------------------------------------
-- DriveTick：Heartbeat 每帧（主循环里调）
--------------------------------------------------------------------------------
DriveTick = function(dt)
	if STOPPED then
		return
	end
	Drive.dt = tonumber(dt) or 0.016
	-- v1.7：心跳统计（诊断报告「性能」段用）
	Drive.hbN = (Drive.hbN or 0) + 1
	Drive.hbSum = (Drive.hbSum or 0) + Drive.dt
	if Drive.dt > (Drive.hbMax or 0) then
		Drive.hbMax = Drive.dt
	end
	-- v1.5 E2/E3：每拍（内部 0.1 秒节流）采样快照 + 反作弊响应观察
	if Wish.ac and Wish.ac.tick then
		local okAC, errAC = pcall(Wish.ac.tick)
		if not okAC and Diag and Diag.err then
			Diag.err("反作弊检测", errAC)
		end
	end

	-- v1.9：自动冲线先算；它只管速度，到终点会自己停
	local okFin, errFin = pcall(finishSprintStep, Drive.dt)
	if not okFin then
		Wish.finish.errs = (Wish.finish.errs or 0) + 1
		Wish.finish.lastErr = tostring(errFin)
	end

	-- v1.9.2：视觉转圈每拍都转（不再只在自动开车的分支里跑；手动开也转）
	local okSpin, errSpin = pcall(Sp.tick, Car.chassis, Drive.dt)
	if not okSpin and Diag and Diag.err then
		Diag.err("转圈", errSpin)
	end

	-- v1.9.4：车穿墙每帧贴地（只在车沉到路面 1 格以下才托一把；平时不碰速度）
	if Cfg.carNoclip then
		local okNc, errNc = pcall(NoClipFrame, Drive.dt)
		if not okNc and Diag and Diag.err then
			Diag.err("穿墙", errNc)
		end
	end

	if Drive.endStopping then
		local sp = Car.speed or 0
		if sp < 15 or now() - (Drive.endStopAt or 0) > 3 then
			AD.lightStop()
		end
		return
	end

	if Drive.running and not Wish.finish.running then
		local okD, errD = pcall(AD.step, Drive.dt)
		if not okD then
			Drive.inputErrors = (Drive.inputErrors or 0) + 1
			Drive.lastMsg = "这一帧报错：" .. tostring(errD)
		end
		Drive.ticks = (Drive.ticks or 0) + 1
	end

	local cap = Cfg.speedCap
	if Cfg.stealth and Cfg.stealthSpeed > 0 then
		if cap == 0 or Cfg.stealthSpeed < cap then
			cap = Cfg.stealthSpeed
		end
	end
	if Car.has and cap and cap > 0 then
		local ch = Car.chassis
		if ch and ch.Parent and not ch.Anchored then
			pcall(function()
				local v = ch.AssemblyLinearVelocity
				local sp = v.Magnitude
				if sp > cap and sp > 0 then
					local k = cap / sp
					ch.AssemblyLinearVelocity = Vector3.new(v.X * k, v.Y, v.Z * k)
				end
			end)
		end
	end

	AD.checkEnd()
end

DriveStart = function()
	if not G.bound then
		bindGame(false)
	end
	if not (Road.ok and G.RoadPath and G.road) then
		return false, "路网没读到（" .. Road.msg .. "），自动开车用不了。去「诊断」页看看。"
	end
	refreshCar()
	if not Car.has then
		return false, "现在没坐在驾驶座。先去车库提车、坐进去再开。"
	end
	Cfg.autoDrive = true
	Drive.running = true
	Drive.armed = true
	Drive.endStopping = false
	Drive.startedAt = now()
	Drive.ticks = 0
	Drive.stuck, Drive.nudges = 0, 0
	Drive.stuckS = Road.s
	Drive.steer, Drive.inputSteer, Drive.side, Drive.angVel = 0, 0, 0, 0
	Drive.inputThrottle = 1
	Drive.inputBrake = 0
	Drive.inputStuck = 0
	Drive.inputSide = 0
	Drive.inputHandbrake = false
	Drive.endCount = 0
	Drive.endLatched = false
	Drive.endResetDone = false
	Drive.endResetAt = 0
	Drive.endResetMsg = ""
	Drive.finishWhy = ""
	Drive.lastMsg = "开始了"
	Drive.flips, Drive.resets = 0, 0
	Drive.inputCurv, Drive.inputLook = 0, 0
	Drive.lastNudge = 0
	Drive.limit = 0
	Wish.input.mode = Cfg.driveMode
	Wish.input.target = 0
	Wish.input.lat = 0
	Wish.input.heading = 0
	Wish.input.steer = 0
	Wish.input.throttle = 0
	Wish.input.brake = 0
	Wish.input.stuck = 0
	local okH, msgH = InputHookApply()
	if not okH and Cfg.driveMode == "input" then
		Drive.running = false
		Cfg.autoDrive = false
		Drive.armed = false
		return false, tostring(msgH) .. "；输入接管用不了，可以换「物理接管」再试。"
	end
	return true, "自动开车开始了，方式：" .. (DRIVE_MODES[Cfg.driveMode] or Cfg.driveMode)
end

DriveStop = function()
	Drive.running = false
	Drive.endStopping = false
	Drive.armed = false
	Cfg.autoDrive = false
	Drive.steer, Drive.inputSteer, Drive.side, Drive.angVel = 0, 0, 0, 0
	Drive.inputThrottle = 1
	Drive.inputBrake = 0
	Drive.inputStuck = 0
	Drive.inputHandbrake = false
	Sp.restore()
	Fly.restore()
	Drift.reset()
	Wish.fly.lifted = false
	Wish.fly.msg = "关着"
	Wish.input.msg = "关着"  -- v1.7：急停后别停在「在开（输入接管）」，真机报告里容易误读
	Drive.lastMsg = "停了"
	InputHookApply()
	return true, "自动开车停了。油门和方向还给游戏。"
end

DriveResetCar = function()
	refreshCar()
	local ch = Car.chassis
	if not (ch and ch.Parent) then
		return false, "现在没车。"
	end
	if not (Road.ok and G.RoadPath) then
		return false, "路网没读到。"
	end
	local ok = pcall(function()
		G.CarController.reset()
	end)
	if Wish.ac and Wish.ac.write then
		Wish.ac.write(ok and "手动:调CarController.reset" or "手动:reset失败")
	end
	if ok then
		Drive.lastMsg = "调了一次 CarController.reset()"
		return true, "车已调 reset()。"
	end
	return false, "reset() 没调通"
end

-- v1.9.2：自动航行到终点停稳后，调一次 CarController.reset() 把车的位置重置一下（一趟只调一次）
function EndResetCarOnce(why)
	if Drive.endResetDone then
		return false, "这趟已经 reset 过"
	end
	local cct = G.CarController
	if not (cct and type(cct.reset) == "function") then
		return false, "CarController.reset 没拿到"
	end
	Drive.endResetDone = true
	Drive.endResetAt = now()
	local ok = pcall(function()
		cct.reset()
	end)
	if Wish.ac and Wish.ac.write then
		Wish.ac.write(ok and "终点:调CarController.reset" or "终点:reset失败")
	end
	if ok then
		Drive.endResetMsg = "到终点停下来后 reset 了一次车的位置" .. (why ~= nil and ("（" .. tostring(why) .. "）") or "")
		Drive.lastMsg = "到终点，停了，reset 了一次车的位置"
	else
		Drive.endResetMsg = "到终点想 reset 车的位置，没调通"
	end
	return ok, Drive.endResetMsg
end

DriveStopAll = function(reason)
	Drive.running = false
	Drive.endStopping = false
	Drive.armed = false
	Drive.steer, Drive.inputSteer, Drive.side, Drive.angVel = 0, 0, 0, 0
	Drive.inputThrottle = 1
	Drive.inputBrake = 0
	Drive.inputStuck = 0
	Drive.inputSide = 0
	Drive.inputHandbrake = false
	Cfg.autoDrive = false
	Cfg.autoGas = false
	Cfg.speedCap = 0
	Cfg.boost = false
	Cfg.tuneOn = false
	Cfg.autoFinish = false
	Cfg.hudProg = false
	Cfg.carNoclip = false
	Cfg.noFog = false
	Cfg.espMonster = false
	Cfg.espHazard = false
	Cfg.dynTrack = false
	Cfg.spin = false
	Cfg.flyAuto = false
	Cfg.stuckMon = false
	Cfg.noTrigger = false
	Cfg.stealth = false
	Cfg.smashAuto = false
	Cfg.stopAtEnd = false
	Cfg.finishMark = false
	Cfg.routeLine = false
	Cfg.drift = false

	Sp.restore()
	Fly.restore()
	Drift.reset()
	Wish.fly.lifted = false
	Wish.fly.msg = "关着"
	Wish.smash.running = false
	Wish.smash.phase = "idle"
	Wish.input.msg = "关着"  -- v1.7：急停后复位输入接管状态文本
	Drive.lastMsg = "全部停下"  -- v1.7：报告「Drive 提示」别停在上一次的「在开…」
	Wish.timed.msg = "关着"  -- v1.8：急停后复位定时通关文案
	Wish.timed.phase = ""
	-- v1.9：急停后复位自动冲线 / 左下角悬浮窗
	Wish.finish.running = false
	Wish.finish.on = false
	Wish.finish.phase = ""
	Wish.finish.msg = "关着"
	Wish.finish.speed = 0
	pcall(HudProgDestroy)

	if PreStopAll then
		pcall(PreStopAll)
	end
	pcall(InputHookApply)
	pcall(BoostApply, false)
	pcall(CarNoClipApply, false)
	if NoTrigApply then
		pcall(NoTrigApply, false)
	end
	pcall(FogApply, false)
	if FinishMarkApply then
		pcall(FinishMarkApply, false)
	end
	if RouteLineApply then
		pcall(RouteLineApply, false)
	end
	pcall(clearMarks)
	pcall(InputHookApply)

	local msg = reason or "全关了：自动开车、油门、加力、车穿墙、去雾、怪和路障标记、转圈、飞天、不触发、撞碎、路线线、终点高亮、预装功能。车还给你。"
	remember("全部停下", msg)
	return msg
end

--------------------------------------------------------------------------------
-- 一键开启自动航行
--------------------------------------------------------------------------------
OneKeyDrive = function()
	local ok, msg = DriveStart()
	if not ok then
		return false, msg
	end
	Cfg.autoGas = true
	Cfg.cornerBrake = true
	Cfg.stuckFix = true
	Cfg.routeLine = true
	Cfg.finishMark = true
	Cfg.stopAtEnd = true
	if RouteLineApply then
		pcall(RouteLineApply, true)
	end
	if FinishMarkApply then
		pcall(FinishMarkApply, true)
	end
	pcall(InputHookApply)
	if SyncUI then
		pcall(SyncUI)
	end
	Drive.oneKeyMsg = "自动航行开好了"
	remember("一键开启自动航行", "开了：自动开车、自动油门、过弯收油、卡住 reset、黄线黄点、终点高亮、到终点自动停。飞天、转圈、漂移没开，要自己点。")
	return true, "自动航行开好了：自动开车、自动油门、过弯收油、卡住 reset、车头黄线、终点高亮、到终点自动停。飞天、转圈、漂移没开。"
end

--------------------------------------------------------------------------------
-- 急停键
--------------------------------------------------------------------------------
AD.panic = function(input)
	if STOPPED then
		return
	end
	local code = input and input.KeyCode
	if not code then
		return
	end
	local want = KEYCODE_BY_NAME[Cfg.panicKey]
	if want and code == want then
		local msg = DriveStopAll("按了急停键（" .. Cfg.panicKey .. "）。")
		notify("全部停下", msg, "solar:stop-bold", 3)
		if SyncUI then
			pcall(SyncUI)
		end
	end
end

if UserInputService then
	listen(UserInputService.InputBegan, AD.panic)
end

--------------------------------------------------------------------------------
-- 0.2 秒一圈的后台循环
--------------------------------------------------------------------------------
TickLoop = function()
	while not STOPPED do
		task.wait(0.2)
		if not STOPPED then
			pcall(function()
				if not G.bound then
					bindGame(false)
				end
				refreshCar()
				TickScan(false)

				pcall(PreTick)
				if now() - Pre.lastProbe >= 1 then
					pcall(PreProbe, false)
				end

				if WishTick then
					pcall(WishTick)
				end
				if FinishMarkTick then
					pcall(FinishMarkTick)
				end
				if RouteLineTick then
					pcall(RouteLineTick)
				end

				pcall(FogTick)
				pcall(CarNoClipTick)
				pcall(AutoResumeTick)
				pcall(HudProgUpdate)

				-- v1.9：换地图检测（地图指纹连续两拍一样才重读路网，照 GitCode 脚本的思路）
				local tsig = now()
				if tsig - (Road.sigAt or 0) >= 1.5 then
					Road.sigAt = tsig
					local sig = roadSignature()
					if sig ~= Road.sig then
						if Road.sigPending == sig then
							Road.sigPendingN = (Road.sigPendingN or 0) + 1
						else
							Road.sigPending = sig
							Road.sigPendingN = 1
						end
						if Road.sigPendingN >= 2 then
							local oldLen = Road.len
							bindGame(true)
							if FinishMarkApply then
								pcall(FinishMarkApply, Cfg.finishMark)
							end
							pcall(notify, "地图换了", "路网重读了：长度 " .. tostring(oldLen) .. " → " .. tostring(Road.len) .. " 格", "solar:route-bold", 4)
							remember("地图换了", "路网重读：" .. tostring(Road.len) .. " 格")
						end
					else
						Road.sigPending = nil
						Road.sigPendingN = 0
					end
				end

				local t = now()
				if t - Drive.lastBoostCheck >= 0.3 then
					Drive.lastBoostCheck = t
					local want = Cfg.boost or Cfg.tuneOn or Pre.wantBoost
					if want then
						local okB, msgB = BoostApply(true)
						if not okB then
							Drive.lastMsg = tostring(msgB)
						end
					elseif G.boostTune then
						pcall(BoostApply, false)
					end
				end

				pcall(InputHookApply)
			end)
		end
	end
end

--------------------------------------------------------------------------------
-- 导出给 part3c / part3d 用的私有函数和常数
--------------------------------------------------------------------------------
Lib.RIDE_H = C.rideH
Lib.GRIP_ACCEL = C.accel
Lib.DECEL = C.decel
Lib.HORIZONS = C.horizons

end

--------------------------------------------------------------------------------
-- part3b：开局文字 / 按钮预装项（v1.4 真机第二轮）
-- 检测 PlayerGui 文字与按钮，挑出能本机处理的项；不靠键鼠模拟，全部走远程事件 / 按钮信号。
--
-- 9 项：turn 方向、shutter 窗板、back 后座、musicbox 音乐盒 / 手电、listen 听令减速、
--       door 开门、handbrake 手刹、retry 重试、boostNear 贴车找加速按钮。
-- 除路线 / 车辆接口外，远程名和参数格式未真机核实，按兜底顺序逐个试。
--------------------------------------------------------------------------------

do

--------------------------------------------------------------------------------
-- 词表
--------------------------------------------------------------------------------
local PRE_WORDS = {
	turn = { "弯", "弯道", "方向盘", "掉头", "拐", "岔" },
	shutter = { "窗板", "挡板", "窗户", "窗帘", "卷帘", "开窗", "窗" },
	back = { "后座", "后排", "后面", "回头看", "背后" },
	musicbox = { "音乐盒", "音乐", "八音盒", "听歌", "关灯", "手电筒", "flashlight", "shine" },
	listen = { "听令", "听着", "安静", "减速", "听我" },
	door = { "开门", "门", "door", "slam", "撞门" },
	handbrake = { "手刹", "手刹拉住", "手刹按", "hold" },
	retry = { "retry", "重来", "重新开始", "重新尝试", "再来一次", "重试" },
	boostNear = { "氮气", "加速", "冲刺", "boost", "短推" },
	-- v1.9：门怪（Crawler）QTE
	crawler = { "crawler", "qte", "门怪", "门把手", "门缝", "门板" },
}

--------------------------------------------------------------------------------
-- 屏幕扫描（0.15 秒缓存）
--------------------------------------------------------------------------------
local GuiCache = { at = 0, buttons = {}, tags = {} }
GuiCache.text = {}
GuiCache.texts = GuiCache.text -- 别名：text / texts 同一张表，读端用哪个都行

-- ImageButton 上没有 Text 属性，直接读会抛错；统一走 pcall，读不到就返回空串
local function textOf(inst)
	local ok, t = pcall(function()
		return inst.Text
	end)
	if ok and type(t) == "string" then
		return t
	end
	return ""
end

local function scanGui(force)
	if not force and now() - GuiCache.at < 0.15 then
		return GuiCache
	end
	GuiCache.at = now()
	GuiCache.text = {}
	GuiCache.texts = GuiCache.text
	GuiCache.buttons = {}
	GuiCache.tags = {}

	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then
		return GuiCache
	end
	local okD, desc = pcall(function()
		return pg:GetDescendants()
	end)
	if not okD or type(desc) ~= "table" then
		return GuiCache
	end
	for _, d in ipairs(desc) do
		pcall(function()
			local cls = className(d)
			if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
				local txt = trim(textOf(d))
				if txt ~= "" then
					GuiCache.text[#GuiCache.text + 1] = txt
					if cls == "TextButton" then
						GuiCache.buttons[#GuiCache.buttons + 1] = d
					end
				end
			elseif cls == "ImageButton" then
				GuiCache.buttons[#GuiCache.buttons + 1] = d
			elseif cls == "BillboardGui" then
				GuiCache.tags[#GuiCache.tags + 1] = d
			end
		end)
	end
	return GuiCache
end

local function hasAny(l, words)
	for i = 1, #words do
		if l:find(words[i], 1, true) then
			return true
		end
	end
	return false
end

local function turnAngle(def)
	local l = lower(def.bestText or "")
	if l:find("left") or l:find("左") then
		return -1, 1
	elseif l:find("right") or l:find("右") then
		return 1, 1
	end
	if l:find("sharp") or l:find("hard") or l:find("急") or l:find("死") then
		return def.lastSide or 1, 3
	elseif l:find("medium") or l:find("mid") or l:find("中") then
		return def.lastSide or 1, 2
	else
		return def.lastSide or 1, 1
	end
end

local function findRetryButton()
	local gui = scanGui()
	for _, b in ipairs(gui.buttons) do
		local l = lower(b.Name .. " " .. textOf(b))
		if l:find("retry") or l:find("restart") or l:find("again")
			or l:find("重来") or l:find("重新") or l:find("重试") then
			return b
		end
	end
	return nil
end

--------------------------------------------------------------------------------
-- 远程事件辅助（全部 pcall，找不到 / 报错都不炸）
--------------------------------------------------------------------------------
local function findRemote(name)
	local ok, f = pcall(function()
		return ReplicatedStorage:FindFirstChild(name)
	end)
	if ok and f then
		return f
	end
	local r = G.remotes[name]
	if r then
		return r
	end
	return nil
end

local function fireRemote(r, ...)
	if not r then
		return false
	end
	local args = { ... }
	local ok = pcall(function()
		r:FireServer(table.unpack(args))
	end)
	return ok
end

local function clickSignal(btn)
	if not btn then
		return false
	end
	pcall(function()
		if type(firesignal) == "function" then
			firesignal(btn.MouseButton1Click)
		end
	end)
	pcall(function()
		local act = btn:FindFirstChild("Activated")
		if act then
			act:Fire()
		end
	end)
	return true
end

-- 方向按钮：<<< 急左、<< 中左、< 轻左；>>> 急右、>> 中右、> 轻右
local DIR_MAP = {
	["<<<"] = { -1, 3 }, ["<<"] = { -1, 2 }, ["<"] = { -1, 1 },
	[">>>"] = { 1, 3 }, [">>"] = { 1, 2 }, [">"] = { 1, 1 },
}

local function findTurnButton(side, band)
	local gui = scanGui()
	for _, b in ipairs(gui.buttons) do
		local norm = upperNoSpace(textOf(b) .. b.Name or "")
		local m = DIR_MAP[norm]
		if m and m[1] == side and m[2] == band then
			return b
		end
		-- 可见 1–6 数字按钮：1 急左 2 中左 3 轻左 4 轻右 5 中右 6 急右
		local num = tonumber(norm)
		if num then
			local want = side < 0 and ({ [3] = 1, [2] = 2, [1] = 3 })[band]
				or ({ [1] = 4, [2] = 5, [3] = 6 })[band]
			if num == want then
				return b
			end
		end
	end
	return nil
end

-- TurnCall 参数格式：先试记住的，再依次试数字 / 单边 / 边+幅度 / 组合串（未真机核实）
local TURN_SIDE = { [-1] = "left", [1] = "right" }
local TURN_BAND = { [1] = "light", [2] = "mid", [3] = "hard" }
local TURN_NUM = { [-1] = { [3] = 1, [2] = 2, [1] = 3 }, [1] = { [1] = 4, [2] = 5, [3] = 6 } }
local turnFmt = nil

local function sendTurn(def)
	local side, band = turnAngle(def)
	def.lastSide = side
	local rs = TURN_SIDE[side]
	local num = TURN_NUM[side][band]
	local r = findRemote("TurnCall")
	if r then
		local fmts = {
			{ kind = "num", args = { num } },
			{ kind = "side", args = { rs } },
			{ kind = "sideBand", args = { rs, band } },
			{ kind = "str", args = { rs .. TURN_BAND[band] } },
		}
		for i = 1, #fmts do
			if turnFmt == nil or fmts[i].kind == turnFmt then
				if fireRemote(r, table.unpack(fmts[i].args)) then
					turnFmt = fmts[i].kind
					def.ui = "下一弯：" .. (side < 0 and "左" or "右") .. "弯 → TurnCall(" .. num .. ")"
					return true
				end
			end
		end
	end
	local btn = findTurnButton(side, band)
	if btn then
		clickSignal(btn)
		def.ui = "下一弯：" .. (side < 0 and "左" or "右") .. "弯 → 屏幕方向按钮"
		return true
	end
	def.ui = "TurnCall 远程和屏幕方向按钮都没找到"
	return false
end

-- 连发远程：0.15 秒一次（≈ 按住），文字消失自动停；先点屏幕按钮，远程按序试并记录用了哪个
local function repeatRemote(def, remoteNames, words, tryBool)
	local gui = scanGui()
	for _, b in ipairs(gui.buttons) do
		local l = lower(b.Name .. " " .. textOf(b))
		if hasAny(l, words) then
			clickSignal(b)
			def.ui = "在点对应屏幕按钮"
			def.remoteUsed = "button"
			return
		end
	end
	for _, name in ipairs(remoteNames) do
		local r = findRemote(name)
		if r then
			if now() - (def.lastFire or 0) >= 0.15 then
				if fireRemote(r) then
					def.lastFire = now()
					def.remoteUsed = name
					def.ui = "在发 " .. name .. " 远程"
					return
				end
				if tryBool and fireRemote(r, true) then
					def.lastFire = now()
					def.remoteUsed = name .. "(bool)"
					def.ui = "在发 " .. name .. " 远程(true)"
					return
				end
			else
				def.ui = "在发 " .. name .. " 远程"
				return
			end
		end
	end
	def.ui = "没找到对应远程或按钮"
	def.remoteUsed = nil
end

-- 开门：只找 DOOR / SLAM 按钮发信号；没有不用键盘的按法就停用，不报错
local function fireDoor(def)
	local gui = scanGui()
	for _, b in ipairs(gui.buttons) do
		local l = lower(b.Name .. " " .. textOf(b))
		if l:find("door") or l:find("slam") or l:find("门") then
			clickSignal(b)
			def.ui = "在点开门按钮"
			return true
		end
	end
	def.ui = "找不到不用键盘的按法，这一项先停用"
	return false
end

--------------------------------------------------------------------------------
-- Pre 表初始化
--------------------------------------------------------------------------------
Pre.items = Pre.items or {}
Pre.byId = Pre.byId or {}
Pre.version = 1.4
Pre.lastProbe = 0
Pre.needScan = false
Pre.wantBoost = false
Pre.override = Pre.override or { listen = nil, handbrake = nil }

local function addPre(id, name, desc, method, source, defaultOn)
	local def = {
		id = id, name = name, desc = desc, method = method, source = source,
		defaultOn = defaultOn == true,
		on = defaultOn == true, detected = false,
		why = "", bestText = "", lastFire = 0, lastSide = nil, ui = "未检测到",
		detectedAt = 0, remoteUsed = nil,
	}
	Pre.items[#Pre.items + 1] = def
	Pre.byId[id] = def
	return def
end

addPre("turn", "自动转弯", "下一弯自动打方向：优先 TurnCall 远程，没反应就试顺序远程，最后点屏幕方向按钮（参数格式未真机核实，猜的）",
	"TurnCall 远程 / 兜底屏幕方向按钮", "本轮文字 + 方向按钮 + TurnCall 远程", false)
addPre("shutter", "自动窗板", "自动关窗板：Runs 里有 KnockerPhase / KnockerCranker 就按属性只在你被拍窗时按住 Crank；没有属性再退回「每 0.15 秒 Crank 连发 / 窗板按钮信号」",
	"Knocker 属性 → Crank:FireServer(true/false) / 兜底 Crank 远程连发", "Runs 属性 + 窗板文字 / Crank 远程", false)
addPre("back", "后座提醒", "后座怪：Runs 有 IntruderPhase / IntruderWatcher 且它坐在你车上时，发 Flashlight(true) + FlashAim(朝车前 3.4 格)；没有属性再退回屏幕按钮 + Flashlight / Glovebox 连发",
	"Intruder 属性 → Flashlight + FlashAim / 兜底屏幕按钮 + Flashlight、Glovebox 连发", "Runs 属性 + 后座文字 / 远程", false)
addPre("musicbox", "音乐盒手电", "音乐盒：Runs 有 MusicBoxPhase / MusicBoxWound / MusicBoxTight 就走 MusicWind 远程——Play 时 Wound≤0.6 且 Tight<0.3 才点按（0.38–0.52 秒一下，间隔 0.5–1.2 秒），Open 时按住；没有属性再退回 Flashlight / Glovebox 连发",
	"MusicBox 属性 → MusicWind 点按 / 兜底屏幕按钮 + Flashlight、Glovebox 连发", "Runs 属性 + 音乐盒文字 / 远程", false)
addPre("listen", "听令减速", "听令减速：屏幕真出现听令 / LISTEN 警告文字时才接管 CarInput 刹车；没文字不接管（v1.9 修：旧版只要坐在车上就一直刹）",
	"CarInput.Read 钩子（仅警告文字在时）", "警告文字 + 座位", true)
addPre("door", "开门", "开门：只找 DOOR / SLAM 按钮发点击信号；找不到不用键盘的按法就停用",
	"DOOR / SLAM 按钮信号", "开门文字 + 开门按钮", false)
addPre("handbrake", "手刹", "拉手刹：CarInput override 接管，状态随文字消失恢复",
	"CarInput override", "手刹文字 + 座位", false)
addPre("retry", "自动重试", "自动重试：点重试按钮信号",
	"重试按钮信号", "重试文字 + 重试按钮", false)
addPre("boostNear", "近怪加速", "贴车找加速按钮（只在检测到后再扫，省性能）",
	"加速按钮信号", "加速文字 + 加速按钮", false)
addPre("crawler", "门怪答题", "门怪：Runs 有 CrawlerPhase / CrawlerHolder 时，轮到你就发 DoorHold(true) 按住，QTE 出了（CrawlerQteOn / CrawlerQte）就延迟 0.07–0.16 秒发 DoorKey(q, true)，0.42 秒还没过再补一次；不发键盘按键",
	"Crawler 属性 → DoorHold / DoorKey 远程", "Runs 属性 + DoorHold / DoorKey 远程", false)

--------------------------------------------------------------------------------
-- v1.9：Runs 属性驱动的协议化分支（来源：GitHub clean_main.luau 的 CanGuard / MonsterGuard）
-- 有属性就走属性协议（只在你被点名时动作，不瞎发远程）；没属性返回 false，走旧的连发逻辑。
--------------------------------------------------------------------------------
local function preOwnRun()
	local runs = nil
	pcall(function()
		runs = Workspace:FindFirstChild("Runs")
	end)
	if not runs then
		return nil
	end
	local my = nil
	pcall(function()
		my = runs:FindFirstChild(tostring(LocalPlayer.UserId))
	end)
	return my
end

local function preAttr(inst, name)
	if not inst then
		return nil
	end
	local ok, v = pcall(function()
		return inst:GetAttribute(name)
	end)
	if ok then
		return v
	end
	return nil
end

-- 听令警告文字：clean_main.luau 的 5 句 + GitCode 脚本的 HEAR/LISTEN + 常见中文
local LISTEN_PATTERNS = {
	"it heard you", "it can hear you", "it hears you", "it's listening", "its listening",
	"make a sound", "slow down", "hear you", "listening", "quiet",
	"听令", "安静", "别出声", "别发出", "不要出声", "它在听", "减速",
}

local function listenWarnText()
	local gui = scanGui()
	for _, t in ipairs(gui.text) do
		local l = lower(trim(t))
		if l ~= "" then
			for _, w in ipairs(LISTEN_PATTERNS) do
				if l:find(w, 1, true) then
					return t
				end
			end
		end
	end
	return nil
end

-- 拍窗怪（Knocker）：轮到你被拍窗（Warn / Bang 且在 Cranker 上是自己）就按住 Crank(true)
local function shutterProto(def)
	local my = preOwnRun()
	if not my then
		return false
	end
	local phase = preAttr(my, "KnockerPhase")
	if type(phase) ~= "string" or phase == "" then
		-- 旧版属性（数字）或没有属性：交回旧逻辑
		return false
	end
	local cranker = preAttr(my, "KnockerCranker")
	local want = (phase == "Warn" or phase == "Bang") and tostring(cranker) == tostring(LocalPlayer.UserId)
	local r = findRemote("Crank")
	if want ~= (def.crankOn == true) then
		if r and fireRemote(r, want) then
			def.crankOn = want
		end
	end
	if want then
		def.ui = "拍窗怪：Crank(true) 按住中"
	else
		def.ui = "拍窗怪：" .. tostring(phase) .. "（不用动）"
	end
	return true
end

-- 后座怪（Intruder）：它坐你车上时，朝车头前 3.4 格、高 0.3 的点发 Flashlight(true) + FlashAim(yaw, pitch, true)
local function backProto(def)
	local my = preOwnRun()
	if not my then
		return false
	end
	local phase = preAttr(my, "IntruderPhase")
	if type(phase) ~= "string" or phase == "" then
		-- 旧版属性（数字）或没有属性：交回旧逻辑
		return false
	end
	local watcher = preAttr(my, "IntruderWatcher")
	local fl = findRemote("Flashlight")
	local aim = findRemote("FlashAim")
	if phase == "Sit" and tostring(watcher) == tostring(LocalPlayer.UserId) then
		local ch = Car.chassis
		if ch then
			local okAim, yaw, pitch = pcall(function()
				local target = ch.CFrame:PointToWorldSpace(Vector3.new(0, 0.3, 3.4))
				local rel = ch.CFrame:PointToObjectSpace(target)
				local y = math.atan2(-rel.X, -rel.Z)
				local flat = math.sqrt(rel.X * rel.X + rel.Z * rel.Z)
				local p = math.atan2(rel.Y, flat)
				return y, p
			end)
			if okAim and aim then
				pcall(function()
					aim:FireServer(yaw, pitch, true)
				end)
			end
			pcall(function()
				if fl then
					fl:FireServer(true)
				end
			end)
			def.lit = true
			def.ui = ok and "后座怪坐着：Flashlight + FlashAim 照着" or "后座怪坐着：手电在照"
			return true
		end
		def.ui = "后座怪坐着，但没找到车"
		return true
	end
	if def.lit then
		pcall(function()
			if fl then
				fl:FireServer(false)
			end
		end)
		def.lit = false
	end
	def.ui = "后座怪：" .. tostring(phase) .. "（不用动）"
	return true
end

-- 音乐盒：Play 时 Wound≤0.6 且 Tight<0.3 才像人一样点按（0.38–0.52 秒一下，间隔 0.5–1.2 秒）；Open 按住
local function musicboxProto(def)
	local my = preOwnRun()
	if not my then
		return false
	end
	local phase = preAttr(my, "MusicBoxPhase")
	if type(phase) ~= "string" or phase == "" then
		-- 旧版属性（数字）或没有属性：交回旧逻辑
		return false
	end
	local wind = findRemote("MusicWind")
	if not wind then
		def.ui = "有音乐盒属性，但没找到 MusicWind 远程"
		return true
	end
	if phase == "Open" then
		if def.windOn ~= true then
			fireRemote(wind, true)
			def.windOn = true
		end
		def.ui = "音乐盒：Open，按住 MusicWind(true)"
		return true
	end
	if phase ~= "Play" then
		if def.windOn == true then
			fireRemote(wind, false)
			def.windOn = false
		end
		def.ui = "音乐盒：" .. tostring(phase) .. "（不用动）"
		return true
	end
	local wound = tonumber(preAttr(my, "MusicBoxWound")) or 1
	local tight = tonumber(preAttr(my, "MusicBoxTight")) or 0
	local t = now()
	if def.windOn == true then
		def.ui = "音乐盒：点按中"
		return true
	end
	if wound <= 0.6 and tight < 0.3 and t >= (def.nextWindAt or 0) then
		if fireRemote(wind, true) then
			def.windOn = true
			local hold = 0.38 + math.random() * 0.14
			def.lastHold = hold
			def.nextWindAt = t + hold + 0.5 + math.random() * 0.7
			task.delay(hold, function()
				if def.windOn == true then
					local my2 = preOwnRun()
					local ph2 = my2 and preAttr(my2, "MusicBoxPhase") or nil
					if ph2 == "Play" or ph2 == nil then
						fireRemote(wind, false)
						def.windOn = false
					end
				end
			end)
		end
	end
	def.ui = string.format("音乐盒：Play，Wound %.2f Tight %.2f", wound, tight)
	return true
end

-- 门怪（Crawler）：DoorHold 按住；QTE 出题就延迟发 DoorKey(q, true)，0.42 秒没过再补一发
local function crawlerTick(def)
	local my = preOwnRun()
	local hold = findRemote("DoorHold")
	local key = findRemote("DoorKey")
	if not my then
		if def.holdOn == true and hold then
			fireRemote(hold, false)
		end
		def.holdOn = false
		def.lastQte = nil
		def.ui = "没读到 Runs 记录"
		return
	end
	local phase = preAttr(my, "CrawlerPhase")
	local holder = preAttr(my, "CrawlerHolder")
	local qteOn = preAttr(my, "CrawlerQteOn") == true
	local uid = tostring(LocalPlayer.UserId)
	local mine = tostring(holder) == uid
	local activePhase = type(phase) == "string" and phase ~= "" and phase ~= "Kill"
	local wantHold = mine and activePhase and not qteOn
	if wantHold ~= (def.holdOn == true) then
		if hold and fireRemote(hold, wantHold) then
			def.holdOn = wantHold
		end
	end
	if qteOn and mine then
		local q = tonumber(preAttr(my, "CrawlerQte"))
		if q and q ~= 0 and def.lastQte ~= q then
			def.lastQte = q
			local function sendKey()
				if key then
					fireRemote(key, q, true)
				end
			end
			task.delay(0.07 + math.random() * 0.09, sendKey)
			task.delay(0.42, function()
				local my2 = preOwnRun()
				if my2 and preAttr(my2, "CrawlerQteOn") == true and tonumber(preAttr(my2, "CrawlerQte")) == q then
					sendKey()
				end
			end)
		end
		def.ui = "门怪 QTE：发了答题 " .. tostring(q)
	else
		if not qteOn then
			def.lastQte = nil
		end
		if mine and activePhase then
			def.ui = "门怪：按住 DoorHold，等 QTE"
		elseif activePhase then
			def.ui = "门怪：" .. tostring(phase) .. "（不是你）"
		else
			def.ui = "门怪：没在抓人"
		end
	end
end

-- 项被关 / 停用时把还按着的远程松掉
local function releasePre(d)
	if d.id == "shutter" and d.crankOn then
		pcall(function()
			fireRemote(findRemote("Crank"), false)
		end)
		d.crankOn = false
	elseif d.id == "back" and d.lit then
		pcall(function()
			fireRemote(findRemote("Flashlight"), false)
		end)
		d.lit = false
	elseif d.id == "musicbox" and d.windOn then
		pcall(function()
			fireRemote(findRemote("MusicWind"), false)
		end)
		d.windOn = false
	elseif d.id == "crawler" and d.holdOn then
		pcall(function()
			fireRemote(findRemote("DoorHold"), false)
		end)
		d.holdOn = false
	end
end

local function active(def)
	return def ~= nil and def.detected == true and def.on == true
end

--------------------------------------------------------------------------------
-- 探测：扫一轮文字 / 按钮，写 detected
--------------------------------------------------------------------------------
PreProbe = function()
	local gui = scanGui(true)
	Pre.lastProbe = now()

	local labels = {}
	for _, t in ipairs(gui.text) do
		labels[#labels + 1] = lower(t)
	end

	local found = {}
	for _, w in ipairs(PRE_WORDS.turn) do found[w] = true end
	for _, w in ipairs(PRE_WORDS.shutter) do found[w] = true end
	for _, w in ipairs(PRE_WORDS.back) do found[w] = true end
	for _, w in ipairs(PRE_WORDS.musicbox) do found[w] = true end
	for _, w in ipairs(PRE_WORDS.listen) do found[w] = true end
	for _, w in ipairs(PRE_WORDS.door) do found[w] = true end
	for _, w in ipairs(PRE_WORDS.handbrake) do found[w] = true end
	for _, w in ipairs(PRE_WORDS.retry) do found[w] = true end
	for _, w in ipairs(PRE_WORDS.boostNear) do found[w] = true end

	local scanned = 0
	for _, l in ipairs(labels) do
		for w in pairs(found) do
			if l:find(w, 1, true) then
				scanned = scanned + 1
				break
			end
		end
	end

	local buttons = {}
	for _, b in ipairs(gui.buttons) do
		local l = lower(b.Name .. " " .. textOf(b))
		buttons[#buttons + 1] = { inst = b, label = l }
	end

	local function matchWord(id, l)
		return hasAny(l, PRE_WORDS[id])
	end

	for _, d in ipairs(Pre.items) do
		pcall(function()
			local hit = false
			local why = "未检测到"
			for _, l in ipairs(labels) do
				if matchWord(d.id, l) then
					d.bestText = l
					hit = true
					why = "文字：" .. l
					break
				end
			end
			for _, b in ipairs(buttons) do
				if matchWord(d.id, b.label) then
					d.button = b.inst
					if not hit then
						d.bestText = b.label
						hit = true
						why = "按钮：" .. b.label
					end
					break
				end
			end
			-- v1.6：远程在也算检测到（真机报告里 Crank / Flashlight / Glovebox 都在，旧版只看文字 / 按钮，显示未检测到）
			if not hit then
				if d.id == "turn" and findRemote("TurnCall") then
					hit = true
					why = "TurnCall 远程在"
				elseif d.id == "shutter" and findRemote("Crank") then
					hit = true
					why = "Crank 远程在"
				elseif (d.id == "back" or d.id == "musicbox") and
					(findRemote("Flashlight") or findRemote("Glovebox")) then
					hit = true
					why = "Flashlight/Glovebox 远程在"
				end
			end
			if d.id == "listen" or d.id == "handbrake" then
				local hm = getHumanoid()
				local sp = hm and hm.SeatPart
				if sp then
					hit = true
					why = "坐在座位：" .. tostring(sp.Name)
				elseif Car.has then
					hit = true
					why = "已在车上"
				end
			end
			-- v1.9：新远程 / 属性也算检测到
			if not hit then
				if d.id == "crawler" and (findRemote("DoorKey") or findRemote("DoorHold")) then
					hit = true
					why = "DoorKey / DoorHold 远程在"
				elseif d.id == "back" and findRemote("FlashAim") then
					hit = true
					why = "FlashAim 远程在"
				elseif d.id == "musicbox" and findRemote("MusicWind") then
					hit = true
					why = "MusicWind 远程在"
				end
			end
			if not hit then
				local my = preOwnRun()
				if my then
					if d.id == "crawler" and preAttr(my, "CrawlerPhase") ~= nil then
						hit = true
						why = "Runs.CrawlerPhase 属性在"
					elseif d.id == "shutter" and preAttr(my, "KnockerPhase") ~= nil then
						hit = true
						why = "Runs.KnockerPhase 属性在"
					elseif d.id == "back" and preAttr(my, "IntruderPhase") ~= nil then
						hit = true
						why = "Runs.IntruderPhase 属性在"
					elseif d.id == "musicbox" and preAttr(my, "MusicBoxPhase") ~= nil then
						hit = true
						why = "Runs.MusicBoxPhase 属性在"
					end
				end
			end
			d.detected = hit
			d.why = why
			if hit then
				d.detectedAt = now()
				d.ui = "检测到"
				if d.wantOn == nil then
					d.on = d.defaultOn
				else
					d.on = d.wantOn
				end
			else
				d.on = false
				d.ui = "未检测到"
			end
		end)
	end
end

--------------------------------------------------------------------------------
-- 每 0.2 秒 tick：远程 / 信号动作 + 钩子 / override 状态
--------------------------------------------------------------------------------
PreTick = function()
	Pre.needHook = false
	Pre.needScan = false
	Pre.wantBoost = false
	Pre.listeningNow = false

	for _, d in ipairs(Pre.items) do
		if not active(d) then
			releasePre(d)
			if d.id == "listen" then
				Pre.override.listen = nil
			elseif d.id == "handbrake" then
				Pre.override.handbrake = nil
			end
			-- v1.7：检测到但开关关着的显示「待命（开关关）」，别再显示「未检测到」自相矛盾
			if d.on then
				d.ui = "关着"
			elseif d.detected then
				d.ui = "待命（开关关）"
			else
				d.ui = "未检测到"
			end
			d.lastFire = 0
		end
	end

	local turn = Pre.byId.turn
	local shutter = Pre.byId.shutter
	local back = Pre.byId.back
	local musicbox = Pre.byId.musicbox
	local listen = Pre.byId.listen
	local door = Pre.byId.door
	local handbrake = Pre.byId.handbrake
	local retry = Pre.byId.retry
	local boostNear = Pre.byId.boostNear
	local crawler = Pre.byId.crawler

	if active(turn) then
		pcall(sendTurn, turn)
	end

	if active(shutter) then
		pcall(function()
			if not shutterProto(shutter) then
				repeatRemote(shutter, { "Crank" }, PRE_WORDS.shutter, true)
			end
		end)
	end

	if active(back) then
		pcall(function()
			if not backProto(back) then
				repeatRemote(back, { "Flashlight", "Glovebox" }, PRE_WORDS.back)
			end
		end)
	end

	if active(musicbox) then
		pcall(function()
			if not musicboxProto(musicbox) then
				repeatRemote(musicbox, { "Flashlight", "Glovebox" }, PRE_WORDS.musicbox)
			end
		end)
	end

	if active(crawler) then
		pcall(crawlerTick, crawler)
	end

	if active(listen) then
		Pre.needHook = true
		local hot = listenWarnText()
		Pre.listeningNow = hot ~= nil
		if hot then
			Pre.override.listen = "减速听令"
			listen.ui = "听到警告文字，在刹车：" .. tostring(hot)
		else
			-- v1.9：屏幕上没有听令文字就不接管，别再一直把油门踩成 0
			Pre.override.listen = nil
			listen.ui = "屏幕上没有听令文字，不刹"
		end
	end

	if active(door) then
		pcall(fireDoor, door)
	end

	if active(handbrake) then
		Pre.needHook = true
		Pre.override.handbrake = "拉手刹"
		handbrake.ui = "CarInput override 接管中"
	else
		Pre.override.handbrake = nil
	end

	if active(retry) then
		local btn = findRetryButton()
		if btn then
			clickSignal(btn)
			retry.ui = "点了重试按钮"
		else
			retry.ui = "没找到重试按钮"
		end
	end

	if active(boostNear) then
		Pre.needScan = true
		Pre.wantBoost = true
	end
end

PreStopAll = function()
	Pre.override.listen = nil
	Pre.override.handbrake = nil
	Pre.needHook = false
	Pre.needScan = false
	Pre.wantBoost = false
	Pre.listeningNow = false
	for _, d in ipairs(Pre.items) do
		releasePre(d)
		d.on = false
		d.ui = "已停用"
		d.lastFire = 0
	end
end

--------------------------------------------------------------------------------
-- 对外导出
--------------------------------------------------------------------------------
Lib.preItems = Pre.items
Lib.preById = Pre.byId
Lib.preStopAll = PreStopAll
Lib.preProbe = PreProbe
Lib.preTick = PreTick
-- v1.9：属性协议分支（测试用；也给其它 part 备用）
Lib.preProto = {
	shutter = shutterProto,
	back = backProto,
	musicbox = musicboxProto,
	crawler = crawlerTick,
	listen = listenWarnText,
}
Lib.guiScan = function(force)
	scanGui(force)
	return GuiCache
end
Lib.guiCache = GuiCache

end

--------------------------------------------------------------------------------
-- part3c：许愿功能（v1.4 真机第二轮）
-- 3.3 卡住怪物：只钉 Esp 真怪 / 动态疑似；自己的 Runs 记录、角色、车不碰；RunnerS 只读不写
-- 3.4 不触发其他怪：v1.4 停用（没有证据说明客户端关 CanTouch/Prompt 能阻止怪），函数体保留兼容
-- 3.6 一键撞碎：全图扫障碍根，记录线索，试 CarController 碰撞接口（bump/shove/rock/stagger），80 格内才用车速/输入压过去
-- 3.7 配置保存：DnsHelper_config.json，HttpService JSON 优先，没有就手写 JSON 往返
-- 3.8 AntiInit：开局跑一次，只读观察记录，不 hook（实验性）
--
-- 除路线 / 车辆模块是已核实的，卡怪、撞碎这些都是本机尝试，服务器怎么算不一定，没在真机验证。
--------------------------------------------------------------------------------

do

--------------------------------------------------------------------------------
-- 本地关键词
--------------------------------------------------------------------------------
local SMASH_WORDS = { "breakable", "destructible", "break", "smash", "fragile", "crate",
	"fence", "fencepost", "barricade", "barrier", "barrel", "wood", "plank", "pot",
	"brush", "sawhorse", "roadblock", "boulder", "rockfall", "spike", "trap", "log",
	"cone", "sign", "gate", "jump", "thrown" }

-- 这些根文件夹里的 Model 不靠名字直接收
local SMASH_FOLDERS = { roadblock = true, sawhorse = true, plank = true, brush = true,
	fence = true, boulder = true, jump = true, thrown = true, barricade = true,
	barrier = true, rockfall = true, spike = true, trap = true, log = true, cone = true,
	sign = true, gate = true }

local PROBE_METHODS = { "Break", "Smash", "Shatter", "Hit", "TakeDamage",
	"Bump", "Shove", "Rock", "Explode", "Destroy", "Remove" }

-- 存档字段：Cfg 里存哪些偏好、什么类型；正在跑 / 有副作用的开关不存
local CFG_SAVE = {
	driveMode = "str", maxSpeed = "num", cornerBrake = "bool", stuckFix = "bool",
	speedCap = "num", boostMul = "num", espMonster = "bool", espHazard = "bool",
	espOutline = "bool", dynTrack = "bool",
	carNoclip = "bool", noFog = "bool",
	spinSpeed = "num", flyHeight = "num", stealth = "bool", stealthSpeed = "num",
	finishMark = "bool", routeLine = "bool",
	routeLineDist = "num", turnAhead = "num", turnRepeat = "num", panicKey = "str",
	drift = "bool", smashRange = "num", fullScan = "bool", scanRange = "num",
	flyLine = "bool", timedRun = "bool", timedTarget = "num", timedMode = "str", timedHold = "num",
	-- v1.9：五维调校 / 自动冲线 / 弯道最高速度 / 左下角悬浮窗
	tunePower = "num", tuneTop = "num", tuneGrip = "num", tuneBrakes = "num", tuneSteer = "num",
	autoFinish = "bool", finishDistM = "num", finishSpeed = "num",
	cornerMax = "num", hudProg = "bool",
}
-- 读回后强制 false：正在跑 / 有副作用的开关不自动开
local FORCE_FALSE = {
	autoDrive = true, autoGas = true, spin = true, flyAuto = true, boost = true,
	carNoclip = true, noFog = true, stuckMon = true, noTrigger = true, smashAuto = true,
	tuneOn = true, autoFinish = true,
}
local CFG_DEFAULTS = {
	autoDrive = false, driveMode = "input", maxSpeed = 260, cornerBrake = true, stuckFix = true,
	autoGas = false, speedCap = 0, boost = false, boostMul = 1.5,
	tuneOn = false, tunePower = 1.0, tuneTop = 1.0, tuneGrip = 1.0, tuneBrakes = 1.0, tuneSteer = 1.0,
	autoFinish = false, finishDistM = 80, finishSpeed = 215, cornerMax = 200, hudProg = false,
	espMonster = true, espHazard = true, espOutline = true, dynTrack = false,
	carNoclip = false, noFog = false, turnAhead = 60, turnRepeat = 1.2,
	spin = false, spinSpeed = 360, flyAuto = false, flyHeight = 80, stuckMon = false, noTrigger = false,
	stealth = false, stealthSpeed = 120, smashAuto = false,
	stopAtEnd = true, finishMark = true, routeLine = true, routeLineDist = 200, panicKey = "RightShift",
	drift = false, smashRange = 300, fullScan = true, scanRange = 0,
	flyLine = false, timedRun = false, timedTarget = 180, timedMode = "uniform", timedHold = 12,
}

--------------------------------------------------------------------------------
-- 小工具
--------------------------------------------------------------------------------
local function nameHit(inst, words)
	if not inst then
		return false
	end
	local nm = lower(inst.Name or "")
	for i = 1, #words do
		if nm:find(words[i], 1, true) then
			return true
		end
	end
	local a = attrsOf(inst, 12)
	local al = lower(table.concat(a, " "))
	for i = 1, #words do
		if al:find(words[i], 1, true) then
			return true
		end
	end
	if CollectionService then
		local ok, tags = pcall(function()
			return CollectionService:GetTags(inst)
		end)
		if ok and type(tags) == "table" then
			for i = 1, #tags do
				local tl = lower(tostring(tags[i]))
				for j = 1, #words do
					if tl:find(words[j], 1, true) then
						return true
					end
				end
			end
		end
	end
	return false
end

-- 离车 range 格内
local function inRange(pos, carPos, range)
	if not pos then
		return false
	end
	return carPos == nil or (pos - carPos).Magnitude <= range
end

--------------------------------------------------------------------------------
-- 3.8 AntiInit：开局跑一次，只记录观察，不做没把握的 hook（实验性）
--------------------------------------------------------------------------------
AntiInit = function()
	if Wish.anti.ran then
		return
	end
	Wish.anti.ran = true
	Wish.anti.at = now()
	local notes = Wish.anti.notes or {}
	local scripts = {}
	local hooks = 0

	-- PlayerScripts 前 20 个后代（名字 + 类名），只记录不 hook
	pcall(function()
		local ps = LocalPlayer:FindFirstChild("PlayerScripts")
		if ps then
			local n = 0
			for _, d in ipairs(ps:GetDescendants()) do
				n = n + 1
				if n <= 20 then
					scripts[#scripts + 1] = className(d) .. " " .. tostring(d.Name)
				end
			end
			notes[#notes + 1] = "PlayerScripts 里 " .. n .. " 个后代"
		end
	end)

	-- PlayerGui 里可疑名字数量
	pcall(function()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		if pg then
			local n = 0
			for _, d in ipairs(pg:GetDescendants()) do
				n = n + 1
			end
			notes[#notes + 1] = "PlayerGui 里 " .. n .. " 个后代"
		end
	end)

	if type(identifyexecutor) == "function" then
		pcall(function()
			notes[#notes + 1] = "执行器：" .. tostring(identifyexecutor())
		end)
	end

	-- 可疑远程名是否存在（只记录，不调用）
	local suspicious = { "Analytics", "EventSeen", "StreamLead", "AdminNotice", "SetPref" }
	local remoteNote = {}
	for _, name in ipairs(suspicious) do
		local r = nil
		pcall(function()
			r = ReplicatedStorage:FindFirstChild(name)
		end)
		if not r then
			r = G.remotes[name]
		end
		remoteNote[#remoteNote + 1] = name .. "=" .. (r and "在" or "无")
	end
	notes[#notes + 1] = "可疑远程：" .. table.concat(remoteNote, " ")

	Wish.anti.scripts = table.concat(scripts, "\n")
	Wish.anti.lowProfile = "默认输入接管（不改车速不改位置）、不瞬移、不每帧写 CFrame、不模拟键鼠；穿墙只写 CanCollide + 贴地竖速，飞天锚定模式除外"
	Wish.anti.hooks = hooks
	Wish.anti.notes = notes
	Wish.anti.msg = "没找到本游戏自研反作弊的公开资料；没做绕过 / hook；只读记录了 " .. #notes .. " 条线索。低调措施：默认输入接管、不瞬移、不模拟键鼠。"
end

--------------------------------------------------------------------------------
-- 3.3 卡住怪物（v1.4：只钉 Esp 真怪 / 动态疑似；自己的记录、角色、车不碰）
local stuckOwner = {}     -- [BasePart] = 所属实例
local stuckWalk = {}      -- [Humanoid] = 原 WalkSpeed

local function stuckFolder()
	local f = nil
	pcall(function()
		f = Workspace:FindFirstChild("DnsStuckCages")
	end)
	if not f then
		pcall(function()
			f = Instance.new("Folder")
			f.Name = "DnsStuckCages"
			f.Parent = Workspace
		end)
	end
	Wish.stuck.folder = f
	return f
end

local function stuckParts(inst)
	local parts = {}
	pcall(function()
		if isA(inst, "BasePart") then
			parts[#parts + 1] = inst
		end
		for _, p in ipairs(inst:GetDescendants()) do
			if isA(p, "BasePart") then
				parts[#parts + 1] = p
			end
		end
	end)
	return parts
end

-- 自己这局的 Runs 记录文件夹（名字 == 自己 UserId），不是怪模型
local function ownRunsFolder()
	local uid = tostring(LocalPlayer.UserId)
	local runs = nil
	pcall(function()
		runs = Workspace:FindFirstChild("Runs")
	end)
	if not runs then
		return nil
	end
	local own = nil
	pcall(function()
		own = runs:FindFirstChild(uid)
	end)
	return own
end

local function collectWatched()
	local w = Wish.stuck.watched
	for k in pairs(w) do
		w[k] = nil
	end
	local skipped = 0
	local char = LocalPlayer.Character
	local carChassis = Car.chassis
	local carModel = nil
	pcall(function()
		if carChassis and carChassis.Parent then
			carModel = carChassis.Parent
		end
	end)
	local own = ownRunsFolder()

	local function excluded(inst)
		if inst == nil then
			return true
		end
		if own and inst == own then
			return true
		end
		local inOwn = false
		pcall(function()
			inOwn = own ~= nil and inst:IsDescendantOf(own)
		end)
		if inOwn then
			return true
		end
		if char and inst == char then
			return true
		end
		local inChar = false
		pcall(function()
			inChar = char ~= nil and inst:IsDescendantOf(char)
		end)
		if inChar then
			return true
		end
		if carChassis and inst == carChassis then
			return true
		end
		local inCh = false
		pcall(function()
			inCh = carChassis ~= nil and inst:IsDescendantOf(carChassis)
		end)
		if inCh then
			return true
		end
		if carModel and inst == carModel then
			return true
		end
		local inModel = false
		pcall(function()
			inModel = carModel ~= nil and inst:IsDescendantOf(carModel)
		end)
		if inModel then
			return true
		end
		return false
	end

	local function add(inst, why)
		if inst == nil or w[inst] then
			return nil
		end
		if excluded(inst) then
			skipped = skipped + 1
			return nil
		end
		w[inst] = { name = tostring(inst.Name), why = why, at = now() }
		return w[inst]
	end

	for _, e in ipairs(Esp.monsters) do
		if e.model then
			local it = add(e.model, "Esp 怪")
			if it and e.suspect then
				it.suspect = true
			end
		end
	end
	for _, e in ipairs(Esp.suspects or {}) do
		if e.model then
			local it = add(e.model, "动态疑似")
			if it then
				it.suspect = true
			end
		end
	end

	-- 自己 Runs 文件夹：进度 / 客舱事件状态镜像，只读不写
	if own then
		pcall(function()
			local a = own:GetAttributes()
			if type(a) == "table" then
				if type(a.RunnerS) == "number" then
					Wish.stuck.runnerS = "RunnerS=" .. tostring(math.floor(a.RunnerS))
				end
				local keys = { "IntruderSpot", "IntruderWatcher", "IntruderPhase", "Pace",
					"KnockerOpen", "RearGlass", "Retries" }
				local parts = {}
				for _, k in ipairs(keys) do
					if a[k] ~= nil then
						parts[#parts + 1] = k .. "=" .. tostring(a[k])
					end
				end
				Wish.stuck.attackNote = table.concat(parts, " ") .. "（含义未确认）"
			end
		end)
	end
	Wish.stuck.runNote = "Runs/<自己id> 是本局记录；RunnerS 是追击者进度（不是怪本体），不再改它"
	Wish.stuck.selfSkipped = skipped
end

-- v1.9.5：每帧把钉住的怪按回原处。
-- 1.9.4 只写 Anchored + 清速度：怪要是脚本直接改 CFrame 走的，Anchored 挡不住（真机里 Runner 照样追）。
StuckLockStep = function()
	local n, moved = 0, 0
	for inst, cf in pairs(Wish.stuck.lockCF) do
		local alive = false
		pcall(function()
			alive = inst.Parent ~= nil and inst:IsDescendantOf(Workspace)
		end)
		if alive then
			local ok, cur = pcall(function()
				return inst:GetPivot()
			end)
			if ok and cur then
				local dx, dy, dz = cur.Position.X - cf.Position.X, cur.Position.Y - cf.Position.Y, cur.Position.Z - cf.Position.Z
				if dx * dx + dy * dy + dz * dz > 0.01 then
					pcall(function()
						inst:PivotTo(cf)
					end)
					moved = moved + 1
				end
			end
			n = n + 1
		end
	end
	if moved > 0 then
		Wish.stuck.cfMoves = (Wish.stuck.cfMoves or 0) + moved
	end
	Wish.stuck.cfLock = n
end

local function stuckReleaseAll()
	Wish.stuck.lockCF = {}
	Wish.stuck.cfLock = 0
	for part, orig in pairs(Wish.stuck.saved) do
		pcall(function()
			part.Anchored = orig
		end)
	end
	for hum, w in pairs(stuckWalk) do
		pcall(function()
			hum.WalkSpeed = w
		end)
	end
	for _, cage in pairs(Wish.stuck.cages) do
		pcall(function()
			cage.Parent = nil
		end)
	end
	Wish.stuck.saved = {}
	Wish.stuck.cages = {}
	Wish.stuck.watched = {}
	Wish.stuck.pinned = 0
	Wish.stuck.pinnedSuspect = 0
	Wish.stuck.reapply = 0
	Wish.stuck.runnerTries = 0
	Wish.stuck.runnerS = ""
	Wish.stuck.runnerNames = ""
	stuckOwner = {}
	stuckWalk = {}
end

local function stuckTick()
	Wish.stuck.lastAt = now()
	collectWatched()

	local targets = {}
	local suspect = {}
	for inst, info in pairs(Wish.stuck.watched) do
		targets[inst] = true
		if type(info) == "table" and info.suspect then
			suspect[inst] = true
		end
	end

	if next(targets) == nil then
		stuckReleaseAll()
		Wish.stuck.msg = string.format(
			"没扫到真怪（已跳过 %d 个自己的对象；Runs/<自己id> 只是本局记录）· 只改本机，服务器不一定认，没真机验证",
			Wish.stuck.selfSkipped or 0)
		return
	end

	local pinned, pinnedSuspect = 0, 0
	local names = {}

	for inst in pairs(targets) do
		local parts = stuckParts(inst)
		for _, p in ipairs(parts) do
			local curA, spd, angSpd = nil, 0, 0
			pcall(function()
				curA = p.Anchored
				local lv = p.AssemblyLinearVelocity
				if lv then
					spd = lv.Magnitude
				end
				local av = p.AssemblyAngularVelocity
				if av then
					angSpd = av.Magnitude
				end
			end)
			if Wish.stuck.saved[p] == nil then
				local okA, orig = pcall(function()
					return p.Anchored
				end)
				Wish.stuck.saved[p] = okA and orig or false
				stuckOwner[p] = inst
			elseif curA ~= true then
				-- v1.8：只有真被改回（Anchored 不是 true）才计重贴，不再每 0.2 秒无条件 +1
				Wish.stuck.reapply = Wish.stuck.reapply + 1
			end
			-- v1.8：已经锚住且没在动就不再每 0.2 秒重写一遍（真机报告 reapply 刷到 31 万次）
			if curA ~= true then
				pcall(function()
					p.Anchored = true
				end)
			end
			if spd > 0.1 then
				pcall(function()
					p.AssemblyLinearVelocity = Vector3.zero
				end)
			end
			if angSpd > 0.1 then
				pcall(function()
					p.AssemblyAngularVelocity = Vector3.zero
				end)
			end
		end

		local hum = nil
		pcall(function()
			if isA(inst, "Humanoid") then
				hum = inst
			else
				hum = inst:FindFirstChildOfClass("Humanoid")
			end
		end)
		if hum then
			if stuckWalk[hum] == nil then
				local okW, w = pcall(function()
					return hum.WalkSpeed
				end)
				stuckWalk[hum] = okW and w or 16
			end
			pcall(function()
				hum.WalkSpeed = 0
			end)
		end

		-- v1.9.5：不再放隐形笼子（10x10x10 的方块会挡到自己的车），改成记下它的 CFrame，每帧按回原处
		if Wish.stuck.lockCF[inst] == nil then
			local okP, cf0 = pcall(function()
				return inst:GetPivot()
			end)
			if okP and cf0 then
				Wish.stuck.lockCF[inst] = cf0
			end
		end

		pinned = pinned + 1
		names[#names + 1] = tostring(inst.Name)
		if suspect[inst] then
			pinnedSuspect = pinnedSuspect + 1
		end
	end

	-- 消失的实例：还原 Anchored、WalkSpeed、撤笼子
	for part, orig in pairs(Wish.stuck.saved) do
		local inst = stuckOwner[part]
		local gone = inst == nil
		if not gone then
			pcall(function()
				gone = inst.Parent == nil or not inst:IsDescendantOf(Workspace)
			end)
		end
		if gone then
			pcall(function()
				part.Anchored = orig
			end)
			Wish.stuck.saved[part] = nil
			stuckOwner[part] = nil
		end
	end
	for inst in pairs(Wish.stuck.lockCF) do
		local gone = true
		pcall(function()
			gone = inst.Parent == nil or not inst:IsDescendantOf(Workspace)
		end)
		if gone then
			Wish.stuck.lockCF[inst] = nil
		end
	end

	Wish.stuck.pinned = pinned
	Wish.stuck.pinnedSuspect = pinnedSuspect
	Wish.stuck.cfLock = countKeys(Wish.stuck.lockCF)
	Wish.stuck.runnerNames = table.concat(names, "、")
	Wish.stuck.msg = string.format(
		"钉住 %d 只（疑似 %d）· 每帧按回原位 %d 只（挪回去 %d 次）· 只改本机，抓人判定在服务器",
		pinned, pinnedSuspect, Wish.stuck.cfLock or 0, Wish.stuck.cfMoves or 0)
end

StuckMonApply = function(on)
	if on then
		Wish.stuck.msg = "开着"
		if not Wish.stuck.lockOn then
			Wish.stuck.lockOn = true
			pcall(function()
				RunService:BindToRenderStep("DnsStuckLock", 1000, StuckLockStep)
			end)
		end
		return
	end
	if Wish.stuck.lockOn then
		Wish.stuck.lockOn = false
		pcall(function()
			RunService:UnbindFromRenderStep("DnsStuckLock")
		end)
	end
	stuckReleaseAll()
	Wish.stuck.msg = "关着"
end

--------------------------------------------------------------------------------
-- 3.4 不触发其他怪（v1.4 停用：查不到客户端关 CanTouch / Prompt 能影响服务器判定的证据，
-- 函数体保留兼容旧配置；WishTick 不再调用 noTrigTick，NoTrigApply 只做还原）
--------------------------------------------------------------------------------
local function noTrigRestoreAll()
	for part, orig in pairs(Wish.noTrig.savedParts) do
		pcall(function()
			part.CanTouch = orig
		end)
	end
	for pr, orig in pairs(Wish.noTrig.savedPrompts) do
		pcall(function()
			pr.Enabled = orig
		end)
	end
	Wish.noTrig.savedParts = {}
	Wish.noTrig.savedPrompts = {}
	Wish.noTrig.countParts = 0
	Wish.noTrig.countPrompts = 0
	Wish.noTrig.near = 0
	Wish.noTrig.names = ""
end

-- v1.4 停用：不再扫描 / 屏蔽任何触摸与交互提示
local function noTrigTick()
	Wish.noTrig.msg = "v1.4 停用：没有证据说明客户端屏蔽能阻止怪"
end

NoTrigApply = function(on)
	if on then
		noTrigRestoreAll()
		Wish.noTrig.msg = "v1.4 停用：没有证据说明客户端屏蔽能阻止怪"
		return
	end
	noTrigRestoreAll()
	Wish.noTrig.msg = "关着"
end

--------------------------------------------------------------------------------
-- 3.6 一键撞碎（v1.4：全图扫障碍根 + 线索记录 + CarController 碰撞接口 + 近距离车速/输入压）
local function smashRange()
	return clamp(Cfg.smashRange or 300, 60, 600)
end

local function rootOf(inst)
	local ok, mdl = pcall(function()
		local x = inst
		while x and not isA(x, "Model") do
			x = x.Parent
		end
		return x
	end)
	return (ok and mdl) or inst
end

local function scanSmashTargets(autoOnly)
	local carPos = Car.pos
	local range = smashRange()
	if autoOnly and range > 120 then
		range = 120
	end
	local known = {}
	-- 怪和自己 / 车不撞；路障本来就是要撞的目标，不放进 known
	for _, e in ipairs(Esp.monsters or {}) do
		if e.model then
			known[e.model] = true
		end
	end
	if Car.chassis then
		known[Car.chassis] = true
		if Car.chassis.Parent then
			known[Car.chassis.Parent] = true
		end
	end
	if LocalPlayer.Character then
		known[LocalPlayer.Character] = true
	end

	local out = {}
	local seen = {}
	local scanN = 0
	local okD, desc = pcall(function()
		return Workspace:GetDescendants()
	end)
	if not okD or type(desc) ~= "table" then
		return out, 0
	end
	for _, inst in ipairs(desc) do
		local root = rootOf(inst)
		if not known[root] and not seen[root] and (isA(root, "Model") or isA(root, "BasePart")) then
			scanN = scanN + 1
			local hit = nameHit(root, SMASH_WORDS)
			local p = root.Parent
			if not hit and p then
				if SMASH_FOLDERS[lower(p.Name or "")] then
					hit = true
				end
			end
			if hit and inRange(instPos(root), carPos, range) then
				seen[root] = true
				out[#out + 1] = root
			end
		end
	end
	return out, scanN
end

local function smashSnapshot(model)
	local snap = { present = false, parent = false, childN = 0, health = nil, attrs = "" }
	pcall(function()
		snap.present = model ~= nil
		snap.parent = model.Parent ~= nil and model:IsDescendantOf(Workspace)
		snap.childN = #model:GetDescendants()
		local a = model:GetAttributes()
		if type(a) == "table" then
			local ks = {}
			for k, v in pairs(a) do
				ks[#ks + 1] = k .. "=" .. tostring(v)
			end
			table.sort(ks)
			snap.attrs = table.concat(ks, ",")
			if a.Health ~= nil then
				snap.health = a.Health
			elseif a.HP ~= nil then
				snap.health = a.HP
			end
		end
	end)
	return snap
end

local function collectClues(model)
	local clues = { cls = className(model), childN = 0, attrs = "", methods = {}, prompt = false, detector = false, remote = false }
	pcall(function()
		clues.childN = #model:GetDescendants()
		local a = model:GetAttributes()
		local ks = {}
		for k, v in pairs(a) do
			ks[#ks + 1] = k .. "=" .. tostring(v)
		end
		table.sort(ks)
		clues.attrs = table.concat(ks, ",")
	end)
	local seen = {}
	local function scan(inst)
		pcall(function()
			for _, m in ipairs(PROBE_METHODS) do
				local fn = inst[m]
				if type(fn) == "function" and not seen[m] then
					seen[m] = true
					clues.methods[#clues.methods + 1] = m
				end
			end
			if isA(inst, "ProximityPrompt") then clues.prompt = true end
			if isA(inst, "ClickDetector") then clues.detector = true end
			if isA(inst, "RemoteEvent") then clues.remote = true end
		end)
	end
	scan(model)
	pcall(function()
		for _, p in ipairs(model:GetDescendants()) do
			scan(p)
		end
	end)
	return clues
end

-- CarController 碰撞接口：参数无公开证据，依次 pcall 试参，成功的记下（不算万能）
local function tryController(target)
	local cct = G.CarController
	if not cct then
		return "无 CarController"
	end
	local tried = {}
	for _, fnName in ipairs({ "bump", "shove", "rock", "stagger" }) do
		local fn = cct[fnName]
		if type(fn) == "function" then
			local a = pcall(fn, cct, target)
			local b = pcall(fn, cct, Car.chassis, target)
			local c = pcall(fn, cct, target, Car.chassis)
			if a or b or c then
				tried[#tried + 1] = fnName
			end
		end
	end
	return #tried > 0 and table.concat(tried, ",") or "无可用碰撞接口"
end

local function smashProbe(model)
	-- v1.4：不再重复 v1.3 真机全 0 的旧路径（不调 Break/Smash/Hit/TakeDamage/Destroy，
	-- 也不把 Health/HP 属性改 0）；只保留 collectClues 的方法名线索和 tryController 的碰撞接口。
	return false
end

local function snapshotChanged(before, after)
	if after.parent == false then
		return true
	end
	if after.childN ~= before.childN then
		return true
	end
	if after.attrs ~= before.attrs then
		return true
	end
	if after.health ~= nil and before.health ~= nil and after.health ~= before.health then
		return true
	end
	return false
end

SmashStart = function()
	local s = Wish.smash
	if s.running then
		return false, "正在撞"
	end
	if not Car.has or not Car.chassis then
		return false, "现在没找到车"
	end
	local targets, scanN = scanSmashTargets(false)
	s.targets = targets
	s.found = #targets
	s.scanN = scanN
	s.range = smashRange()
	s.tried = 0
	s.changed = 0
	s.unchanged = 0
	s.far = 0  -- v1.7：太远没推的个数单列
	s.idx = 1
	s.phase = "probe"
	s.phaseAt = now()
	s.snap = nil
	s.clue = nil
	s.detail = ""
	s.methodsTried = ""
	s.running = true
	s.lastAt = now()
	s.msg = "开始撞：找到 " .. #targets .. " 个候选"
	return true, s.msg
end

SmashTick = function()
	local s = Wish.smash
	if STOPPED or not s.running then
		s.phase = "idle"
		s.targets = {}
		s.idx = 0
		return
	end

	if s.idx > #s.targets then
		s.running = false
		s.phase = "idle"
		s.targets = {}
		s.idx = 0
		s.msg = string.format(
			"找到 %d 个（扫了 %d 个，范围 %d 格），试了 %d 个：有变化 %d，没变化 %d（其中太远没推 %d）（本机尝试，服务器不一定认）",
			s.found, s.scanN, s.range, s.tried, s.changed, s.unchanged, tonumber(s.far) or 0)
		remember("一键撞碎", s.msg)
		return
	end

	local target = s.targets[s.idx]
	local still = true
	pcall(function()
		still = target.Parent ~= nil and target:IsDescendantOf(Workspace)
	end)
	if not still then
		s.idx = s.idx + 1
		return
	end

	local ch = Car.chassis

	if s.phase == "probe" then
		s.snap = smashSnapshot(target)
		s.clue = collectClues(target)
		local ctrl = tryController(target)
		s.methodsTried = target.Name .. " [" .. s.clue.cls .. "] 方法:"
			.. table.concat(s.clue.methods, ",") .. " 提示:" .. (s.clue.prompt and "有" or "无")
			.. " 探测:" .. ctrl
		smashProbe(target)
		s.phase = "probeWait"
		s.phaseAt = now()

	elseif s.phase == "probeWait" then
		if now() - s.phaseAt < 0.15 then
			return
		end
		local after = smashSnapshot(target)
		if snapshotChanged(s.snap, after) then
			s.changed = s.changed + 1
			s.tried = s.tried + 1
			s.detail = target.Name .. "：撞前 Health=" .. tostring(s.snap.health) .. " → 撞后 " .. tostring(after.health)
			s.idx = s.idx + 1
			s.phase = "probe"
		else
			local d = nil
			pcall(function()
				local p1 = instPos(target)
				local p2 = instPos(ch)
				if p1 and p2 then
					d = (p1 - p2).Magnitude
				end
			end)
			if d ~= nil and d > 80 then
				s.unchanged = s.unchanged + 1
				s.tried = s.tried + 1
				s.far = (tonumber(s.far) or 0) + 1
				s.detail = target.Name .. "：太远（" .. math.floor(d) .. " 格），只记录不挪车"
				s.idx = s.idx + 1
				s.phase = "probe"
			else
				s.phase = "push"
				s.phaseAt = now()
			end
		end

	elseif s.phase == "push" then
		local d = nil
		local dir = nil
		local steer = 0
		pcall(function()
			local p1 = instPos(target)
			local p2 = instPos(ch)
			if p1 and p2 then
				dir = p1 - p2
				dir = Vector3.new(dir.X, 0, dir.Z)
				if dir.Magnitude < 0.1 then
					dir = Vector3.new(0, 0, 1)
				else
					dir = dir.Unit
				end
				d = (p1 - p2).Magnitude
				local cf = ch.CFrame
				local right = cf.RightVector
				steer = clamp(dir:Dot(right) * 1.2, -1, 1)
			end
		end)
		if d ~= nil and d > 80 then
			s.unchanged = s.unchanged + 1
			s.tried = s.tried + 1
			s.far = (tonumber(s.far) or 0) + 1
			s.detail = target.Name .. "：太远，没推过去"
			s.idx = s.idx + 1
			s.phase = "probe"
			return
		end
		if Cfg.driveMode == "input" then
			pcall(function()
				Drive.inputThrottle = 1
				Drive.inputSteer = steer
			end)
			if Wish.ac and Wish.ac.write then
				Wish.ac.write("撞碎:输入油门方向推")
			end
		elseif dir then
			pcall(function()
				ch.AssemblyLinearVelocity = dir * math.max(240, Cfg.maxSpeed)
					+ Vector3.new(0, ch.AssemblyLinearVelocity.Y, 0)
			end)
			if Wish.ac and Wish.ac.write then
				Wish.ac.write("撞碎:速度推")
			end
		end
		s.phase = "pushWait"
		s.phaseAt = now()

	elseif s.phase == "pushWait" then
		if now() - s.phaseAt < 0.6 then
			return
		end
		local after = smashSnapshot(target)
		if snapshotChanged(s.snap, after) then
			s.changed = s.changed + 1
		else
			s.unchanged = s.unchanged + 1
		end
		s.tried = s.tried + 1
		s.detail = target.Name .. "：撞前 " .. tostring(s.snap.health) .. " → 撞后 " .. tostring(after.health)
		s.idx = s.idx + 1
		s.phase = "probe"
	end
end

--------------------------------------------------------------------------------
-- 3.7 配置保存 / 读取
--------------------------------------------------------------------------------
local http = svc("HttpService")

local function jsonEsc(s)
	s = tostring(s)
	s = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t")
	return s
end

local function jsonEncode(v)
	local t = type(v)
	if t == "nil" then
		return "null"
	elseif t == "boolean" then
		return v and "true" or "false"
	elseif t == "number" then
		return tostring(v)
	elseif t == "string" then
		return '"' .. jsonEsc(v) .. '"'
	elseif t == "table" then
		local parts = {}
		if #v > 0 then
			for i = 1, #v do
				parts[#parts + 1] = jsonEncode(v[i])
			end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		for k, x in pairs(v) do
			parts[#parts + 1] = '"' .. jsonEsc(k) .. '":' .. jsonEncode(x)
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "null"
end

local function jsonDecode(text)
	local pos = 1
	local n = #text
	local function skip()
		while pos <= n and text:sub(pos, pos):match("%s") do
			pos = pos + 1
		end
	end
	local parseValue
	local parseString = function()
		pos = pos + 1
		local out = {}
		while pos <= n do
			local c = text:sub(pos, pos)
			if c == '"' then
				pos = pos + 1
				return table.concat(out)
			elseif c == "\\" then
				local e = text:sub(pos + 1, pos + 1)
				if e == "n" then
					out[#out + 1] = "\n"
				elseif e == "t" then
					out[#out + 1] = "\t"
				elseif e == "r" then
					out[#out + 1] = "\r"
				else
					out[#out + 1] = e
				end
				pos = pos + 2
			else
				out[#out + 1] = c
				pos = pos + 1
			end
		end
		error("string 没闭合")
	end
	local parseNumber = function()
		local s = text:match("^-?%d+%.?%d*", pos)
		pos = pos + #s
		return tonumber(s)
	end
	local parseArray = function()
		pos = pos + 1
		skip()
		local arr = {}
		if text:sub(pos, pos) == "]" then
			pos = pos + 1
			return arr
		end
		while true do
			skip()
			arr[#arr + 1] = parseValue()
			skip()
			local c = text:sub(pos, pos)
			if c == "," then
				pos = pos + 1
			elseif c == "]" then
				pos = pos + 1
				break
			end
		end
		return arr
	end
	local parseObject = function()
		pos = pos + 1
		skip()
		local o = {}
		if text:sub(pos, pos) == "}" then
			pos = pos + 1
			return o
		end
		while true do
			skip()
			local k = parseString()
			skip()
			pos = pos + 1
			o[k] = parseValue()
			skip()
			local c = text:sub(pos, pos)
			if c == "," then
				pos = pos + 1
			elseif c == "}" then
				pos = pos + 1
				break
			end
		end
		return o
	end
	parseValue = function()
		skip()
		local c = text:sub(pos, pos)
		if c == "{" then
			return parseObject()
		elseif c == "[" then
			return parseArray()
		elseif c == '"' then
			return parseString()
		elseif c:match("%d") or c == "-" then
			return parseNumber()
		elseif text:sub(pos, pos + 3) == "true" then
			pos = pos + 4
			return true
		elseif text:sub(pos, pos + 4) == "false" then
			pos = pos + 5
			return false
		elseif text:sub(pos, pos + 3) == "null" then
			pos = pos + 4
			return nil
		end
		error("JSON 解析不了: " .. c)
	end
	return parseValue()
end

local function encodeJson(v)
	if http then
		local ok, r = pcall(function()
			return http:JSONEncode(v)
		end)
		if ok and type(r) == "string" then
			return r
		end
	end
	return jsonEncode(v)
end

local function decodeJson(s)
	if http then
		local ok, r = pcall(function()
			return http:JSONDecode(s)
		end)
		if ok and type(r) == "table" then
			return r
		end
	end
	return jsonDecode(s)
end

local function cfgHasFs()
	return type(writefile) == "function" and type(readfile) == "function"
end

ConfigApply = function(tbl)
	if type(tbl) ~= "table" then
		return
	end
	local c = tbl.cfg
	if type(c) == "table" then
		for key, typ in pairs(CFG_SAVE) do
			local v = c[key]
			if v ~= nil then
				if typ == "num" then
					local n = tonumber(v)
					if n then
						if key == "maxSpeed" then
							if n >= 1 and n <= 2000 then
								Cfg[key] = n
							end
						elseif key == "smashRange" then
							if n >= 60 and n <= 600 then
								Cfg[key] = n
							end
						elseif key == "scanRange" then
							if n >= 0 then
								Cfg[key] = n
							end
						else
							Cfg[key] = n
						end
					end
				elseif typ == "bool" then
					if type(v) == "boolean" then
						Cfg[key] = v
					end
				elseif typ == "str" then
					if type(v) == "string" then
						if key == "driveMode" then
							if v == "physics" or v == "input" then
								Cfg[key] = v
							end
						elseif key == "panicKey" then
							if v == "RightShift" or v == "End" or v == "P" or v == "F8" then
								Cfg[key] = v
							end
						else
							Cfg[key] = v
						end
					end
				end
			end
		end
		for k in pairs(FORCE_FALSE) do
			Cfg[k] = false
		end
	end
	local p = tbl.pre
	if type(p) == "table" then
		for id, v in pairs(p) do
			local def = Pre.byId[id]
			if def and type(v) == "table" then
				def.wantOn = v.on == true
				if def.detected then
					def.on = (v.on == true)
					def.userOff = (v.userOff == true) or nil
				end
			end
		end
	end
end

ConfigSave = function()
	local fs = cfgHasFs()
	Wish.cfg.hasFs = fs or nil
	if not fs then
		Wish.cfg.msg = "这家执行器不支持写文件"
		return false, Wish.cfg.msg
	end
	local pre = {}
	for i = 1, #Pre.items do
		local d = Pre.items[i]
		pre[d.id] = { on = d.on == true, userOff = d.userOff == true }
	end
	local payload = {
		cfg = Cfg,
		pre = pre,
		wish = { version = VERSION, savedAt = os.time() },
	}
	local ok, json = pcall(encodeJson, payload)
	if not ok then
		Wish.cfg.msg = "序列化失败"
		return false, Wish.cfg.msg
	end
	local okW, err = pcall(writefile, Wish.cfg.file, json)
	if okW then
		Wish.cfg.savedAt = os.date("%Y-%m-%d %H:%M:%S")
		Wish.cfg.msg = "上次保存：" .. Wish.cfg.savedAt
		return true, Wish.cfg.msg
	end
	Wish.cfg.msg = "保存失败：" .. tostring(err)
	return false, Wish.cfg.msg
end

ConfigLoad = function()
	local fs = cfgHasFs()
	Wish.cfg.hasFs = fs or nil
	if not fs then
		Wish.cfg.msg = "这家执行器不支持写文件"
		return false, Wish.cfg.msg
	end
	local okR, raw = pcall(readfile, Wish.cfg.file)
	if not okR or type(raw) ~= "string" or raw == "" then
		Wish.cfg.msg = "没读到配置文件"
		return false, Wish.cfg.msg
	end
	local okD, tbl = pcall(decodeJson, raw)
	if not okD or type(tbl) ~= "table" then
		Wish.cfg.msg = "配置文件解析不了"
		return false, Wish.cfg.msg
	end
	ConfigApply(tbl)
	Wish.cfg.loadedAt = os.date("%Y-%m-%d %H:%M:%S")
	Wish.cfg.msg = "上次读取：" .. Wish.cfg.loadedAt
	return true, Wish.cfg.msg
end

ConfigReset = function()
	for k, v in pairs(CFG_DEFAULTS) do
		Cfg[k] = v
	end
	for i = 1, #Pre.items do
		local d = Pre.items[i]
		d.on = d.defaultOn == true
		d.userOff = nil
		d.wantOn = nil
	end
	Wish.cfg.msg = "已恢复默认"
	return true, Wish.cfg.msg
end

ConfigMarkDirty = function()
	Wish.cfg.msg = "有改动没保存"
end

--------------------------------------------------------------------------------
-- 每 0.2 秒一圈：卡怪 / 不触发 / 撞碎推进 / 自动撞碎看一眼
--------------------------------------------------------------------------------
-- v1.9.7：卡住怪物停用（钉模型挡不住服务器抓人），WishTick 不再调 stuckTick
WishTick = function()
	if STOPPED then
		return
	end

	pcall(SmashTick)

	if Cfg.smashAuto and not Wish.smash.running and now() - Wish.smash.lastAt >= 2 then
		local t = scanSmashTargets(true)
		if #t > 0 then
			pcall(SmashStart)
		end
	end
end

end

--------------------------------------------------------------------------------
-- part3d：绘制（终点高亮、车头路线黄线黄点）
-- 整文件包在 do ... end 里，自己的 local 不外泄；跨文件只走 part1 共享表和前置函数
--------------------------------------------------------------------------------
do
	local neonMat = (Enum and Enum.Material) and Enum.Material.Neon or nil

	-- part2 私有函数优先走 Lib；Lib 没塞进去时退回同 chunk 的本地 upvalue
	local lpRoadPoint = (type(Lib) == "table" and Lib.roadPoint) or roadPoint

	--------------------------------------------------------------------------------
	-- 终点高亮
	--------------------------------------------------------------------------------
	local function finishMarkDestroy()
		pcall(function()
			if Wish.finishMark.folder then
				Wish.finishMark.folder:Destroy()
			end
		end)
		Wish.finishMark.folder = nil
		Wish.finishMark.beam = nil
		Wish.finishMark.line = nil
		Wish.finishMark.gui = nil
		Wish.finishMark.label = nil
		Wish.finishMark.hl = nil
		Wish.finishMark.on = false
		Wish.finishMark.dist = nil
	end

	FinishMarkApply = function(on)
		on = on == true
		if STOPPED then
			finishMarkDestroy()
			Wish.finishMark.msg = "关着"
			return
		end
		if not on then
			finishMarkDestroy()
			Wish.finishMark.msg = "关着"
			return
		end
		if not Road.ok or Road.len <= 1 or type(lpRoadPoint) ~= "function" then
			finishMarkDestroy()
			Wish.finishMark.msg = "路网没读到，等路网"
			return
		end

		local qx, qy, qz, dx, dz = lpRoadPoint(Road.len - 1)
		if type(qx) ~= "number" then
			finishMarkDestroy()
			Wish.finishMark.msg = "路网没读到，等路网"
			return
		end

		local folder = Wish.finishMark.folder
		if not folder or folder.Parent ~= Workspace then
			pcall(function()
				folder = Instance.new("Folder")
				folder.Name = "DnsFinishMark"
				folder.Parent = Workspace
			end)
			Wish.finishMark.folder = folder
			Wish.finishMark.beam = nil
			Wish.finishMark.line = nil
			Wish.finishMark.gui = nil
			Wish.finishMark.label = nil
			Wish.finishMark.hl = nil
		end
		if not folder then
			Wish.finishMark.msg = "建不了标记（Workspace 拿不到）"
			return
		end

		-- 柱子：Neon，高 80 宽 6
		local beam = Wish.finishMark.beam
		if not beam then
			pcall(function()
				beam = Instance.new("Part")
				beam.Name = "FinishBeam"
				beam.Anchored = true
				beam.CanCollide = false
				beam.CanQuery = false
				beam.CanTouch = false
				beam.CastShadow = false
				if neonMat then
					beam.Material = neonMat
				end
				beam.Color = Color3.fromRGB(255, 200, 60)
				beam.Transparency = 0.35
				beam.Size = Vector3.new(6, 80, 6)
				beam.Parent = folder
				Wish.finishMark.beam = beam
			end)
		end
		if beam then
			pcall(function()
				beam.Position = Vector3.new(qx, qy + 40, qz)
			end)
		end

		-- 横向终点线 40×2×2，长边沿路线右向量
		local line = Wish.finishMark.line
		local rgt = Vector3.new(-(dz or 0), 0, dx or 0)
		if rgt.Magnitude < 0.001 then
			rgt = Vector3.new(1, 0, 0)
		end
		if not line then
			pcall(function()
				line = Instance.new("Part")
				line.Name = "FinishLine"
				line.Anchored = true
				line.CanCollide = false
				line.CanQuery = false
				line.CanTouch = false
				line.CastShadow = false
				if neonMat then
					line.Material = neonMat
				end
				line.Color = Color3.fromRGB(255, 230, 60)
				line.Size = Vector3.new(40, 2, 2)
				line.Parent = folder
				Wish.finishMark.line = line
			end)
		end
		if line then
			pcall(function()
				local pos = Vector3.new(qx, qy + 0.6, qz)
				line.CFrame = CFrame.lookAt(pos, pos + rgt)
			end)
		end

		-- Highlight 挂柱子
		local hl = Wish.finishMark.hl
		if beam and not hl then
			pcall(function()
				hl = Instance.new("Highlight")
				hl.Name = "FinishHl"
				hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				hl.FillColor = Color3.fromRGB(255, 200, 60)
				hl.OutlineColor = Color3.fromRGB(255, 255, 255)
				hl.Adornee = beam
				hl.Parent = beam
				Wish.finishMark.hl = hl
			end)
		end

		-- BillboardGui 文字
		local gui = Wish.finishMark.gui
		local label = Wish.finishMark.label
		if beam and not gui then
			pcall(function()
				gui = Instance.new("BillboardGui")
				gui.Name = "FinishGui"
				gui.AlwaysOnTop = true
				gui.Size = UDim2.new(0, 260, 0, 44)
				gui.Adornee = beam
				gui.Parent = beam
				label = Instance.new("TextLabel")
				label.Name = "FinishLabel"
				label.Size = UDim2.new(1, 0, 1, 0)
				label.BackgroundTransparency = 1
				label.TextScaled = true
				label.TextColor3 = Color3.fromRGB(255, 255, 255)
				label.Parent = gui
				Wish.finishMark.gui = gui
				Wish.finishMark.label = label
			end)
		end

		Wish.finishMark.on = true
		Wish.finishMark.len = Road.len
		Wish.finishMark.lastAt = now()
		pcall(FinishMarkTick)
	end

	FinishMarkTick = function()
		if STOPPED then
			return
		end
		if not Cfg.finishMark then
			finishMarkDestroy()
			Wish.finishMark.msg = "关着"
			return
		end
		if not Road.ok or Road.len <= 1 or not Car.has then
			finishMarkDestroy()
			Wish.finishMark.msg = "等车 / 等路网"
			return
		end
		if Wish.finishMark.len ~= Road.len or not Wish.finishMark.folder or Wish.finishMark.folder.Parent ~= Workspace then
			pcall(FinishMarkApply, true)
			return
		end
		local remaining = math.max(0, Road.len - 1 - (tonumber(Road.s) or 0))
		Wish.finishMark.dist = remaining
		if Wish.finishMark.label then
			pcall(function()
				Wish.finishMark.label.Text = "终点 · 还有 " .. fmtMeters(remaining)
			end)
		end
		Wish.finishMark.msg = "标好了：离终点还有 " .. fmtMeters(remaining)
	end

	--------------------------------------------------------------------------------
	-- 车头路线（黄线黄点，对象池复用）
	--------------------------------------------------------------------------------
	local SEG_STEP = 6     -- 每 6 格一段
	local DOT_EVERY = 3    -- 每 3 段（18 格）一个黄点

	local function routeLineDestroy()
		pcall(function()
			if Wish.routeLine.folder then
				Wish.routeLine.folder:Destroy()
			end
		end)
		Wish.routeLine.folder = nil
		Wish.routeLine.segs = {}
		Wish.routeLine.dots = {}
		Wish.routeLine.segN = 0
		Wish.routeLine.dotN = 0
		Wish.routeLine.on = false
	end

	local function makeSeg()
		local p = Instance.new("Part")
		p.Name = "RouteSeg"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		if neonMat then
			p.Material = neonMat
		end
		p.Color = Color3.fromRGB(255, 210, 40)
		p.Transparency = 0.1
		p.Size = Vector3.new(0.25, 0.25, 1)
		return p
	end

	local function makeDot()
		local p = Instance.new("Part")
		p.Name = "RouteDot"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		if neonMat then
			p.Material = neonMat
		end
		p.Color = Color3.fromRGB(255, 240, 120)
		p.Size = Vector3.new(1.2, 1.2, 1.2)
		return p
	end

	RouteLineApply = function(on)
		on = on == true
		if STOPPED then
			routeLineDestroy()
			Wish.routeLine.msg = "关着"
			return
		end
		if not on then
			routeLineDestroy()
			Wish.routeLine.msg = "关着"
			return
		end
		if not Road.ok or not Car.has then
			routeLineDestroy()
			Wish.routeLine.msg = "等车 / 等路网"
			return
		end

		local folder = Wish.routeLine.folder
		if not folder or folder.Parent ~= Workspace then
			pcall(function()
				folder = Instance.new("Folder")
				folder.Name = "DnsRouteLine"
				folder.Parent = Workspace
			end)
			Wish.routeLine.folder = folder
		end
		if not folder then
			Wish.routeLine.msg = "建不了路线（Workspace 拿不到）"
			return
		end

		Wish.routeLine.on = true
		Wish.routeLine.len = Road.len
		Wish.routeLine.lastAt = now()
		pcall(RouteLineTick)
	end

	RouteLineTick = function()
		if STOPPED then
			return
		end
		if not Cfg.routeLine then
			routeLineDestroy()
			Wish.routeLine.msg = "关着"
			return
		end
		if not Road.ok or not Car.has then
			if Wish.routeLine.folder then
				routeLineDestroy()
			end
			Wish.routeLine.msg = "等车 / 等路网"
			return
		end
		if Wish.routeLine.len ~= Road.len or not Wish.routeLine.folder or Wish.routeLine.folder.Parent ~= Workspace then
			pcall(RouteLineApply, true)
			return
		end
		local folder = Wish.routeLine.folder
		if not folder then
			Wish.routeLine.msg = "没建路线"
			return
		end
		if type(lpRoadPoint) ~= "function" then
			Wish.routeLine.msg = "路网函数拿不到"
			return
		end

		local s0 = tonumber(Road.s) or 0
		local sEnd = math.min(s0 + (tonumber(Cfg.routeLineDist) or 200), Road.len - 1)
		local pts = {}
		local s = s0
		while s <= sEnd do
			local x, y, z = lpRoadPoint(s)
			if type(x) == "number" then
				pts[#pts + 1] = Vector3.new(x, (y or 0) + 0.6, z)
			end
			s = s + SEG_STEP
		end
		if sEnd > s0 then
			local x, y, z = lpRoadPoint(sEnd)
			if type(x) == "number" then
				pts[#pts + 1] = Vector3.new(x, (y or 0) + 0.6, z)
			end
		end

		local segs = Wish.routeLine.segs
		local dots = Wish.routeLine.dots
		local segIdx = 0
		local dotIdx = 0

		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local dist = (b - a).Magnitude
			if dist > 0.05 then
				segIdx = segIdx + 1
				local seg = segs[segIdx]
				if not seg then
					seg = makeSeg()
					segs[segIdx] = seg
				end
				pcall(function()
					seg.Parent = folder
					seg.CFrame = CFrame.lookAt(a, b)
					seg.Size = Vector3.new(0.25, 0.25, dist)
				end)
			end
		end

		for i = 1, #pts do
			if (i - 1) % DOT_EVERY == 0 then
				dotIdx = dotIdx + 1
				local dot = dots[dotIdx]
				if not dot then
					dot = makeDot()
					dots[dotIdx] = dot
				end
				pcall(function()
					dot.Parent = folder
					dot.Position = pts[i] + Vector3.new(0, 0.7, 0)
				end)
			end
		end

		for i = segIdx + 1, #segs do
			pcall(function()
				segs[i].Parent = nil
			end)
		end
		for i = dotIdx + 1, #dots do
			pcall(function()
				dots[i].Parent = nil
			end)
		end

		Wish.routeLine.segN = segIdx
		Wish.routeLine.dotN = dotIdx
		Wish.routeLine.msg = "画着 " .. segIdx .. " 段 / " .. dotIdx .. " 个黄点"
	end
end

--------------------------------------------------------------------------------
-- part4：界面和文字
--------------------------------------------------------------------------------
local UI = {}
UI.lastDiag = ""

local C_BLUE = Color3.fromHex("#4f8cff")
local C_GREEN = Color3.fromHex("#2f9e44")
local C_RED = Color3.fromHex("#c92a2a")
local C_GREY = Color3.fromHex("#7c8aa0")
local C_GOLD = Color3.fromHex("#d9a400")
local C_VIOLET = Color3.fromHex("#9b7bff")
local C_TEAL = Color3.fromHex("#1c9b8f")

-- 手机竖屏：通知往下挪一点
pcall(function()
	WindUI:SetNotificationLower(true)
end)

local Window = WindUI:CreateWindow({
	Title = "不要停止助手",
	Author = "适配《不要停止。》（Do Not Stop.）",
	Folder = "Donotstop",
	Icon = "car-front",
	Theme = "Dark",
	Size = UDim2.fromOffset(620, 520),
	MinSize = Vector2.new(340, 320),
	SideBarWidth = 150,
	HideSearchBar = true,
	NewElements = true,
	-- 顶栏用 WindUI 的 Default 样式：右上角是原版的最小化 / 全屏 / 关闭，
	-- 按钮比 Mac 那三个小圆点大一圈（52-16 = 36 像素），手机上好点
	Topbar = { Height = 52, ButtonsType = "Default" },
	TopBarButtonIconSize = 20,
	OpenButton = {
		Title = "不要停止助手",
		Icon = "car-front",
		CornerRadius = UDim.new(1, 0),
		StrokeThickness = 2,
		Enabled = true,
		Draggable = true,
		OnlyMobile = true,
		Scale = 0.6,
		Color = ColorSequence.new(Color3.fromHex("#d92b20"), Color3.fromHex("#ff9f1c")),
	},
})

Window:Tag({
	Title = "v" .. VERSION,
	Icon = "car-front",
	Color = Color3.fromHex("#8a1f1f"),
	Border = true,
})

--------------------------------------------------------------------------------
-- 拼给界面看的文字
--------------------------------------------------------------------------------
local function orDash(s)
	if s == nil or s == "" then
		return "—"
	end
	return tostring(s)
end

local function driveStateText()
	if Drive.running then
		return "在开（" .. (Cfg.driveMode == "input" and "输入接管" or "物理接管") .. "）"
	end
	return "没开"
end

local function buildHudText()
	local lines = {}
	local t = now()
	lines[#lines + 1] = "车：" .. (Car.has and ("在 " .. Car.name .. " 里") or Car.msg)
	if Car.has then
		lines[#lines + 1] = "速度：" .. fmtSpeed(Car.speed) .. ((Car.inSeat and " · 坐在座位上") or " · 人没坐在座位上")
	else
		lines[#lines + 1] = "速度：—"
	end
	if Road.ok then
		if Road.off then
			lines[#lines + 1] = string.format("路线：第 %.0f 格 / 共 %.0f 格 · 走了 %.0f%% · 离线 %.1f 格", Road.s, Road.len, Road.progress * 100, Road.off)
		else
			lines[#lines + 1] = "路线：读到了，但现在没车，不知道开到哪了"
		end
	else
		lines[#lines + 1] = "路线：" .. orDash(Road.msg)
	end
	lines[#lines + 1] = "自动开车：" .. driveStateText() .. " · 自动油门：" .. (Cfg.autoGas and "开" or "关") .. " · 加力：" .. (Cfg.boost and ("开（×" .. string.format("%.1f", Cfg.boostMul) .. "）") or "关")
	lines[#lines + 1] = "速度上限：" .. (Cfg.speedCap > 0 and (string.format("%.0f 格/秒", Cfg.speedCap)) or "不限")
	lines[#lines + 1] = "车穿墙：" .. (Cfg.carNoclip and "开" or "关") .. " · 描边：" .. (Cfg.espOutline and "开" or "关") .. " · 动态追踪：" .. (Cfg.dynTrack and "开" or "关")
	if Road.ok then
		local remain = math.max(0, Road.len - 1 - (tonumber(Road.s) or 0))
		lines[#lines + 1] = "终点：还有 " .. fmtMeters(remain)
	end
	if #G.missing > 0 then
		lines[#lines + 1] = "没拿到：" .. table.concat(G.missing, "；")
	end
	if Note.at > 0 then
		lines[#lines + 1] = string.format("上一次提醒（%s 前）：%s", fmtTime(t - Note.at), Note.title .. " · " .. Note.body)
	end
	return table.concat(lines, "\n")
end

local function buildDriveText()
	local lines = {}
	lines[#lines + 1] = "状态：" .. (Drive.running and ("在开，方式：" .. (DRIVE_MODES[Cfg.driveMode] or Cfg.driveMode)) or "停了")
	lines[#lines + 1] = "最高速度：设定 " .. string.format("%.0f", Cfg.maxSpeed) .. " 格/秒" .. (Drive.running and ("，眼前这个弯按 " .. string.format("%.0f", Drive.limit) .. " 格/秒跑") or "")
	if Drive.running then
		lines[#lines + 1] = string.format("已经开了 %s · 跑了 %d 帧 · 扶正 %d 次 · 卡住挪车 %d 次 · reset %d 次", fmtTime(now() - Drive.startedAt), Drive.ticks, Drive.flips, Drive.nudges, Drive.resets)
	end
	lines[#lines + 1] = "最近一句：" .. orDash(Drive.lastMsg)
	if Road.ok and Road.off then
		lines[#lines + 1] = string.format("路线：%.0f / %.0f 格（%.0f%%）· 离线 %.1f 格 · 车头偏 %.0f°", Road.s, Road.len, Road.progress * 100, Road.off, math.deg(Drive.ang or 0))
	end
	return table.concat(lines, "\n")
end

local function buildSpeedText()
	local lines = {}
	lines[#lines + 1] = "当前速度：" .. (Car.has and fmtSpeed(Car.speed) or "—")
	lines[#lines + 1] = "油门接管：" .. (G.readHooked and "已装上（CarInput.Read）" or "没装")
	lines[#lines + 1] = "自动油门：" .. (Cfg.autoGas and "开（没踩刹车时油门按到底，方向还是你的）" or "关")
	lines[#lines + 1] = "速度上限：" .. (Cfg.speedCap > 0 and string.format("压到 %.0f 格/秒以内", Cfg.speedCap) or "不限")
	local boosted = (G.boostRig ~= nil and G.boostTune ~= nil and G.boostRig.Tune == G.boostTune)
	lines[#lines + 1] = "引擎加力：" .. (Cfg.boost and (boosted and ("已套上 ×" .. string.format("%.1f", Cfg.boostMul)) or "想要，但车上还没套上") or "关")
	if type(Car.tune) == "table" and type(Car.tune.Engine) == "table" then
		lines[#lines + 1] = "现在 Tune.Engine.Force = " .. tostring(Car.tune.Engine.Force)
	end
	return table.concat(lines, "\n")
end

local function buildEspText()
	local lines = {}
	lines[#lines + 1] = "怪：" .. (Esp.monsterNames ~= "" and Esp.monsterNames or "没扫到")
	lines[#lines + 1] = "路障：" .. (Esp.hazardNames ~= "" and Esp.hazardNames or "没扫到")
	lines[#lines + 1] = "疑似（动态追踪）：" .. (Esp.dynNames ~= "" and Esp.dynNames or "没扫到")
	local nm = Esp.monsters and Esp.monsters[1]
	if nm then
		lines[#lines + 1] = "最近：" .. tostring(nm.name) .. " " .. fmtDist(nm.dist)
	else
		lines[#lines + 1] = "最近：没扫到怪"
	end
	lines[#lines + 1] = string.format("描边：%s · 身上贴着 %d 个标记（最多 28 个）", Cfg.espOutline and "开" or "关", countKeys(Esp.marks))
	return table.concat(lines, "\n")
end

local function buildCarClipText()
	local lines = {}
	lines[#lines + 1] = "车穿墙：" .. (Cfg.carNoclip and "开" or "关")
	lines[#lines + 1] = orDash(NoClip.msg)
	local by = NoClip.groundBy ~= "" and NoClip.groundBy or "没有"
	lines[#lines + 1] = "自动贴地：" .. by .. (NoClip.diff and string.format("（离路面目标 %.2f 格，低于 1 格才托）", NoClip.diff) or "")
	lines[#lines + 1] = "人不下车也能用，改的是车身上的零件。"
	return table.concat(lines, "\n")
end

local function buildWishDriveText()
	local lines = {}
	lines[#lines + 1] = "转圈：" .. orDash(Wish.spin.msg)
	lines[#lines + 1] = "漂移：" .. orDash(Wish.drift.msg)
	lines[#lines + 1] = "飞天：" .. orDash(Wish.fly.msg)
	if Wish.fly.diag ~= "" then
		lines[#lines + 1] = "飞天诊断：" .. orDash(Wish.fly.diag)
	end
	lines[#lines + 1] = "输入接管：" .. orDash(Wish.input.msg)
	lines[#lines + 1] = "定时通关：" .. orDash(Wish.timed.msg)
	lines[#lines + 1] = "自动冲线：" .. orDash(Wish.finish.msg)
	lines[#lines + 1] = "车头路线：" .. orDash(Wish.routeLine.msg)
	lines[#lines + 1] = "终点高亮：" .. orDash(Wish.finishMark.msg)
	return table.concat(lines, "\n")
end

local function buildWishText()
	local lines = {}
	lines[#lines + 1] = "卡怪：" .. orDash(Wish.stuck.msg)
	lines[#lines + 1] = "撞碎：" .. orDash(Wish.smash.msg)
	if Wish.smash.detail ~= "" then
		lines[#lines + 1] = "撞碎详情：" .. orDash(Wish.smash.detail)
	end
	return table.concat(lines, "\n")
end

local function buildWishCfgText()
	return "配置：" .. orDash(Wish.cfg.msg)
end

local function buildMiscText()
	local lines = {}
	lines[#lines + 1] = "去雾提亮：" .. (Cfg.noFog and "开" or "关") .. " · 重写 " .. tostring(Fog.rewrites or 0) .. " 次 · 被改回 " .. tostring(Fog.restores or 0) .. " 次"
	lines[#lines + 1] = orDash(Fog.msg)
	lines[#lines + 1] = "急停键：" .. Cfg.panicKey .. "（按一下，除了界面全部关掉）"
	return table.concat(lines, "\n")
end

local function preDetectedCount()
	local n = 0
	for i = 1, #Pre.items do
		if Pre.items[i].detected == true then
			n = n + 1
		end
	end
	return n
end

local function buildDiagText()
	local lines = {}
	lines[#lines + 1] = "—— 模块 ——"
	for i = 1, #Diag.modules do
		local m = Diag.modules[i]
		local note = (m.note ~= "" and ("  ※ " .. tostring(m.note):sub(1, 60)) or "")
		lines[#lines + 1] = (m.ok and "有 " or "缺 ") .. m.label .. note
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 路网 ——"
	lines[#lines + 1] = Road.msg .. " · length = " .. tostring(Road.len)
	local shown = 0
	for i = 1, #Diag.roadKeys do
		if shown >= 10 then
			lines[#lines + 1] = "…（完整清单点上面「复制完整诊断报告」）"
			break
		end
		lines[#lines + 1] = "  " .. Diag.roadKeys[i]
		shown = shown + 1
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 车 ——"
	lines[#lines + 1] = "Car.has = " .. tostring(Car.has) .. " · " .. Car.msg .. (Car.runState ~= "" and (" · runState = " .. Car.runState) or "")
	if Car.attrs ~= "" then
		lines[#lines + 1] = "车上的属性：" .. Car.attrs
	end
	if type(Car.tune) == "table" then
		lines[#lines + 1] = "Tune 的几块：" .. table.concat(keysOf(Car.tune), "、")
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 扫到的（全图扫描）——"
	lines[#lines + 1] = "怪：" .. (Esp.monsterNames ~= "" and Esp.monsterNames or "没扫到")
	lines[#lines + 1] = "路障：" .. (Esp.hazardNames ~= "" and Esp.hazardNames or "没扫到")
	lines[#lines + 1] = "疑似（动态追踪）：" .. (Esp.dynNames ~= "" and Esp.dynNames or "没扫到")
	if Wish.scan.nearest then
		local bear = Wish.scan.nearestBear ~= "" and ("（" .. tostring(Wish.scan.nearestBear) .. "）") or ""
		lines[#lines + 1] = "最近：" .. tostring(Wish.scan.nearest) .. " " .. fmtDist(Wish.scan.nearestDist) .. bear
	else
		lines[#lines + 1] = "最近：没扫到怪"
	end
	lines[#lines + 1] = "全图扫描：" .. orDash(Wish.scan.msg)
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 预装功能检测（已检测到 " .. preDetectedCount() .. " / 共 " .. #Pre.items .. " 项）——"
	for i = 1, #Pre.items do
		local def = Pre.items[i]
		local pname = tostring(def.name or def.desc or def.id or "预装项")
		local why = tostring(def.why or def.lastWhy or "")
		if def.detected == true then
			lines[#lines + 1] = "有 " .. pname .. " —— 依据：" .. why
		else
			lines[#lines + 1] = "无 " .. pname .. " —— 方法：" .. tostring(def.method or "没写") .. " · 现在：" .. (why ~= "" and why or "还没检测到")
		end
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— v1.4 状态 ——"
	lines[#lines + 1] = "输入接管：" .. orDash(Wish.input.msg)
	lines[#lines + 1] = "漂移：" .. orDash(Wish.drift.msg)
	lines[#lines + 1] = "转圈：" .. orDash(Wish.spin.msg)
	lines[#lines + 1] = "飞天：" .. orDash(Wish.fly.msg)
	if Wish.fly.diag ~= "" then
		lines[#lines + 1] = "飞天诊断：" .. orDash(Wish.fly.diag)
	end
	lines[#lines + 1] = "卡怪：" .. orDash(Wish.stuck.msg)
	lines[#lines + 1] = "撞碎：" .. orDash(Wish.smash.msg)
	if Wish.smash.detail ~= "" then
		lines[#lines + 1] = "撞碎详情：" .. orDash(Wish.smash.detail)
	end
	lines[#lines + 1] = "开局初始化：" .. orDash(Wish.anti.msg)
	lines[#lines + 1] = "终点高亮：" .. orDash(Wish.finishMark.msg)
	lines[#lines + 1] = "车头路线：" .. orDash(Wish.routeLine.msg)
	lines[#lines + 1] = "配置：" .. orDash(Wish.cfg.msg)
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— v1.5 诊断记录（快照对比，最近 12 条）——"
	local evLines = Diag.eventsText and Diag.eventsText(12) or { "（诊断事件模块没加载）" }
	for i = 1, #evLines do
		lines[#lines + 1] = evLines[i]
	end
	local evinceLines = Diag.evinceText and Diag.evinceText() or {}
	for i = 1, #evinceLines do
		lines[#lines + 1] = "生效证据 · " .. evinceLines[i]
	end
	if Diag.lastErr and Diag.lastErr ~= "" then
		lines[#lines + 1] = "最近错误：" .. tostring(Diag.clock and Diag.clock(Diag.lastErrAt) or "") .. " · " .. tostring(Diag.lastErr) .. "（共 " .. tostring(Diag.lastErrN or 0) .. " 次）"
	else
		lines[#lines + 1] = "最近错误：没有"
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— v1.5 反作弊检测（只读观察，不是绕过）——"
	if Wish.ac and Wish.ac.reportLines then
		local acLines = Wish.ac.reportLines()
		for i = 1, #acLines do
			if i == 1 then
				-- 段标题已写，跳过重复标题
			else
				lines[#lines + 1] = acLines[i]
			end
		end
	else
		lines[#lines + 1] = "（反作弊检测模块没加载）"
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— 远程（" .. tostring(countKeys(G.remotes)) .. " 个）——"
	if #Diag.remoteRows > 0 then
		local part = {}
		for i = 1, math.min(#Diag.remoteRows, 14) do
			part[i] = Diag.remoteRows[i]
		end
		lines[#lines + 1] = table.concat(part, "、") .. (#Diag.remoteRows > 14 and " …" or "")
	else
		lines[#lines + 1] = "没找到 RemoteEvent / RemoteFunction"
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "—— v1.9 结算 / 奖励记录（最近 8 条，共 " .. tostring(Diag.reward.n or 0) .. " 条）——"
	lines[#lines + 1] = orDash(Diag.reward.msg)
	local rlist = Diag.reward.list
	for i = math.max(1, #rlist - 7), #rlist do
		local e = rlist[i]
		lines[#lines + 1] = string.format("%.1fs %s：%s", e.t or 0, tostring(e.src or ""), tostring(e.text or ""))
	end
	lines[#lines + 1] = "自动冲线：" .. orDash(Wish.finish.msg)
	return table.concat(lines, "\n")
end

--------------------------------------------------------------------------------
-- 界面元素
--------------------------------------------------------------------------------
local function setToggle(el, v)
	if el then
		pcall(function()
			el:Set(v, false, true)
		end)
	end
end

--============================== 总览 ===============================
do
	local tab = Window:Tab({
		Title = "总览",
		Icon = "solar:home-2-bold",
		IconColor = C_BLUE,
		IconShape = "Square",
		Border = true,
	})

	local sec = tab:Section({
		Title = "现在什么情况",
		Desc = "半秒刷一次：车、速度、开到路线哪儿了、哪些开关开着。",
	})
	UI.hud = sec:Paragraph({
		Title = "状态",
		Desc = "正在读…",
	})

	tab:Space()

	local sec2 = tab:Section({
		Title = "马上能干的事",
		Desc = "「一键开启自动航行」会把自动开车、自动油门、过弯收油、卡住挪车、车头黄线、终点高亮、到终点自动停一起打开；转圈、飞天不在一键里。「全部停下」会关掉所有开关、把车还给你。键盘上按急停键也是这个效果。",
	})
	sec2:Button({
		Title = "一键开启自动航行",
		Icon = "solar:route-bold",
		Justify = "Center",
		Color = C_GREEN,
		Callback = function()
			local ran, a, b = pcall(OneKeyDrive)
			local ok, msg
			if not ran then
				ok, msg = false, a or "调用失败"
			else
				ok, msg = a, b or "开好了"
			end
			if ok then
				remember("一键开启自动航行", msg)
				SyncUI()
				notify("自动航行开好了", msg, "solar:route-bold", 3)
			else
				notify("开不了", msg, "solar:danger-triangle-bold", 4)
			end
		end,
	})
	sec2:Space()
	sec2:Button({
		Title = "停自动开车",
		Icon = "solar:stop-circle-bold",
		Justify = "Center",
		Callback = function()
			local _, msg = DriveStop()
			setToggle(UI.tgAuto, false)
			notify("停了", msg, "solar:stop-bold", 3)
		end,
	})
	sec2:Space()
	sec2:Button({
		Title = "全部停下（所有开关 + 还原）",
		Icon = "solar:siren-bold",
		Justify = "Center",
		Color = C_RED,
		Callback = function()
			local msg = DriveStopAll()
			SyncUI()
			notify("全部停下", msg, "solar:stop-bold", 4)
		end,
	})

	tab:Space()

	tab:Paragraph({
		Title = "几句实话",
		Desc = "抓没被抓、Credits（CR）怎么结、排名怎么算，都是服务器说了算，脚本改不了。脚本动的只有你这台设备上的东西：输入、车速、画面、剪贴板。\n官方简介里没有写反作弊警告；Roblox 平台的规则写明了第三方外挂算违规，可能被临时中止甚至永久封号。别拿大号试。",
	})
end

--============================== 自动开车 ===============================
do
	local tab = Window:Tab({
		Title = "自动开车",
		Icon = "solar:route-bold",
		IconColor = C_GREEN,
		IconShape = "Square",
		Border = true,
	})

	local sec = tab:Section({
		Title = "怎么开",
		Desc = "默认「输入接管」：不改车速和位置，只把 CarInput.Read 返回的输入表改成油门、方向、手刹，车怎么动还是游戏自己那套物理。物理接管留给需要的人，在下拉里换。",
	})
	UI.tgAuto = sec:Toggle({
		Title = "自动开车",
		Desc = "沿路线自己开。没坐在驾驶座的时候打不开",
		Value = false,
		Callback = function(v)
			if v == true then
				local ok, msg = DriveStart()
				if not ok then
					Cfg.autoDrive = false
					setToggle(UI.tgAuto, false)
					notify("开不了", msg, "solar:danger-triangle-bold", 4)
				else
					remember("自动开车", msg)
				end
			else
				DriveStop()
			end
		end,
	})
	sec:Space()
	local modeNames = { DRIVE_MODES.physics, DRIVE_MODES.input }
	sec:Dropdown({
		Title = "开车方式",
		Desc = "开着的时候换也可以，下一帧就按新的来",
		Values = modeNames,
		Value = DRIVE_MODES[Cfg.driveMode] or DRIVE_MODES.input,
		Callback = function(v)
			local name = type(v) == "table" and v.Title or v
			Cfg.driveMode = DRIVE_MODE_BY_NAME[name] or Cfg.driveMode
			Drive.lastMsg = "换了方式：" .. tostring(DRIVE_MODES[Cfg.driveMode])
		end,
	})
	sec:Space()
	sec:Slider({
		Title = "最高速度（格/秒）",
		Desc = "直道最高就跑这么快（80–1000，v1.9 上限从 500 提到 1000，对应 B 站视频的「直道最大速度」）；开了「过弯收油」的话，弯里会按弯道自己再往下降",
		Step = 5,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 80, Max = 1000, Default = 300 },
		Callback = function(v)
			Cfg.maxSpeed = tonumber(v) or 300
		end,
	})
	sec:Space()
	sec:Toggle({
		Title = "过弯收油",
		Desc = "看前方 16 / 36 / 66 / 104 / 152 / 216 / 300 格处路弯不弯，按曲率估一个这弯能过的速度（sqrt(a*20/弯角 + 2*减速*距离)）",
		Value = true,
		Callback = function(v)
			Cfg.cornerBrake = v == true
		end,
	})
	sec:Space()
	UI.slCornerMax = sec:Slider({
		Title = "弯道最高速度（格/秒）",
		Desc = "过弯收油开着、前方算到有弯时，弯里不管算出来多快都不超过这条线（对应 B 站视频的「弯道最大速度」）。60–400。",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 60, Max = 400, Default = 200 },
		Callback = function(v)
			Cfg.cornerMax = tonumber(v) or 200
		end,
	})
	sec:Space()
	sec:Toggle({
		Title = "卡住自己想办法",
		Desc = "速度低于 12 格/秒持续一阵子：输入接管 → 调一次 CarController.reset()（2 秒最多一次）；物理接管 → 摆正推一把，推 5 次还不行再 reset()",
		Value = true,
		Callback = function(v)
			Cfg.stuckFix = v == true
		end,
	})
	sec:Space()
	UI.tgDrift = sec:Toggle({
		Title = "过弯漂移（用游戏自带漂移）",
		Desc = "入弯拉手刹 + 方向 + 油门，靠游戏自己的 DriftAssist 漂移；只在输入接管生效。没真机验证。",
		Value = Cfg.drift,
		Callback = function(v)
			Cfg.drift = v == true
		end,
	})

	tab:Space()

	local sec2 = tab:Section({
		Title = "现在开到哪了",
	})
	UI.drive = sec2:Paragraph({
		Title = "进度",
		Desc = "还没开。",
	})
	sec2:Space()
	sec2:Button({
		Title = "把车挪回路面",
		Icon = "solar:compass-bold",
		Justify = "Center",
		Color = C_BLUE,
		Callback = function()
			local ok, msg = DriveResetCar()
			notify(ok and "挪好了" or "没挪成", msg, ok and "solar:compass-bold" or "solar:danger-triangle-bold", 3)
		end,
	})
	sec2:Space()
	sec2:Button({
		Title = "停下自动开车",
		Icon = "solar:stop-bold",
		Justify = "Center",
		Callback = function()
			local _, msg = DriveStop()
			setToggle(UI.tgAuto, false)
			notify("停了", msg, "solar:stop-bold", 3)
		end,
	})

	tab:Space()

	local sec3 = tab:Section({
		Title = "花活",
		Desc = "转圈、飞天、车头黄线、终点高亮，都是本脚本自己做的，只改本机。",
	})
	UI.tgSpin = sec3:Toggle({
		Title = "边跑边转",
		Desc = "只转车身外观，车头朝向和视角不跟着转。",
		Value = Cfg.spin,
		Callback = function(v)
			Cfg.spin = v == true
		end,
	})
	sec3:Space()
	UI.slSpinSpeed = sec3:Slider({
		Title = "转圈速度（度/秒）",
		Desc = "每秒转多少度，360 就是一圈。",
		Step = 30,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 90, Max = 1440, Default = 360 },
		Callback = function(v)
			Cfg.spinSpeed = tonumber(v) or 360
		end,
	})
	sec3:Space()
	UI.tgFlyAuto = sec3:Toggle({
		Title = "飞天自动航行",
		Desc = "抬到固定高度往前飞，落地再自己开；水平速度自己写，不靠轮子。",
		Value = Cfg.flyAuto,
		Callback = function(v)
			Cfg.flyAuto = v == true
		end,
	})
	sec3:Space()
	UI.tgFlyLine = sec3:Toggle({
		Title = "飞天直线飞向终点",
		Desc = "开：飞天时直接从车当前位置朝终点飞（直线最短），不沿路线拐；关：按路线飞。",
		Value = Cfg.flyLine,
		Callback = function(v)
			Cfg.flyLine = v == true
		end,
	})
	sec3:Space()
	UI.slFlyHeight = sec3:Slider({
		Title = "飞天高度（格）",
		Desc = "抬到离路面多少格高。",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 20, Max = 600, Default = 80 },
		Callback = function(v)
			Cfg.flyHeight = tonumber(v) or 80
		end,
	})
	sec3:Space()
	UI.tgRouteLine = sec3:Toggle({
		Title = "车头路线黄线",
		Desc = "沿路线往前画黄条和黄点，对象池复用，不每帧新建销毁。",
		Value = Cfg.routeLine,
		Callback = function(v)
			Cfg.routeLine = v == true
			pcall(RouteLineApply, Cfg.routeLine)
		end,
	})
	sec3:Space()
	UI.slRouteLineDist = sec3:Slider({
		Title = "路线长度（格）",
		Desc = "往前画多少格。60–1200（v1.9 上限从 400 提到 1200，短图能一路画到终点）。",
		Step = 20,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 60, Max = 1200, Default = 200 },
		Callback = function(v)
			Cfg.routeLineDist = tonumber(v) or 200
		end,
	})
	sec3:Space()
	UI.tgFinishMark = sec3:Toggle({
		Title = "终点高亮",
		Desc = "路线终点立一根柱子和一条横线，牌子上写还有多少米。",
		Value = Cfg.finishMark,
		Callback = function(v)
			Cfg.finishMark = v == true
			pcall(FinishMarkApply, Cfg.finishMark)
		end,
	})
	sec3:Space()
	UI.tgStopAtEnd = sec3:Toggle({
		Title = "到终点自动停",
		Desc = "跑到路线尽头自动停下，不再往前冲；停稳后会调一次 CarController.reset() 把车放回路上（一趟只调一次）。每次启动默认开。",
		Value = Cfg.stopAtEnd,
		Callback = function(v)
			Cfg.stopAtEnd = v == true
		end,
	})
	sec3:Space()
	UI.tgHudProg = sec3:Toggle({
		Title = "左下角进度悬浮窗",
		Desc = "左下角一个小框：上行是状态（已停止 / 自动开车中 / 冲线中），下行是「进度: 0.0% | 速度: 0」（对应 B 站视频里的「显示左下角悬浮窗」）。",
		Value = Cfg.hudProg,
		Callback = function(v)
			Cfg.hudProg = v == true
			if Cfg.hudProg then
				pcall(HudProgApply)
			else
				pcall(HudProgDestroy)
			end
		end,
	})

	tab:Space()

	sec3 = tab:Section({ Title = "终点冲线（最后一段）" })
	UI.tgAutoFinish = sec3:Toggle({
		Title = "自动冲线",
		Desc = "离终点 ≤ 下面这条线（米）时，按路网高速滑行过线：只写车速和角速度，不写 CFrame。学的是 GitHub clean_main.luau 的 Auto Win，也对应 B 站「Route1610 v99 Toolkit」里的「自动冲线」「终点传送距离（米）」。",
		Value = Cfg.autoFinish,
		Callback = function(v)
			Cfg.autoFinish = v == true
		end,
	})
	sec3:Space()
	UI.slFinishDist = sec3:Slider({
		Title = "冲线距离（米）",
		Desc = "离终点还剩多少米开始冲（对应 B 站视频的「终点传送距离（米）」）。10–500。",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 10, Max = 500, Default = 80 },
		Callback = function(v)
			Cfg.finishDistM = tonumber(v) or 80
		end,
	})
	sec3:Space()
	UI.slFinishSpeed = sec3:Slider({
		Title = "冲线速度（格/秒）",
		Desc = "冲线滑行按多少格/秒跑。100–260；路上遇到听令地图或听令文字会自动压到 44 以下。",
		Step = 5,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 100, Max = 260, Default = 215 },
		Callback = function(v)
			Cfg.finishSpeed = tonumber(v) or 215
		end,
	})

	tab:Space()

	sec3 = tab:Section({ Title = "定时通关（按目标时间到终点）" })
	UI.tgTimedRun = sec3:Toggle({
		Title = "定时通关",
		Desc = "按你填的目标时间到终点：匀速=剩余距离÷剩余时间；终点前等=提前到终点前停下，时间到了再冲线。",
		Value = Cfg.timedRun,
		Callback = function(v)
			Cfg.timedRun = v == true
		end,
	})
	sec3:Space()
	UI.slTimedTarget = sec3:Slider({
		Title = "目标通关时间（秒）",
		Desc = "想让游戏记录显示多少秒。30–900。",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 30, Max = 900, Default = 180 },
		Callback = function(v)
			Cfg.timedTarget = tonumber(v) or 180
		end,
	})
	sec3:Space()
	UI.tgTimedWait = sec3:Toggle({
		Title = "提前到终点前等",
		Desc = "开：全速跑到终点前（下面那个距离）停下，等时间快到了再冲线；关：全程匀速。",
		Value = Cfg.timedMode == "wait",
		Callback = function(v)
			Cfg.timedMode = v == true and "wait" or "uniform"
		end,
	})
	sec3:Space()
	UI.slTimedHold = sec3:Slider({
		Title = "终点前等待距离（格）",
		Desc = "终点前多少格停下等。5–60。",
		Step = 5,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 5, Max = 60, Default = 12 },
		Callback = function(v)
			Cfg.timedHold = tonumber(v) or 12
		end,
	})

	local sec4 = tab:Section({ Title = "花活状态" })
	UI.wishDrive = sec4:Paragraph({
		Title = "转圈 / 飞天 / 路线 / 终点",
		Desc = "还没读。",
	})

	tab:Space()

	tab:Paragraph({
		Title = "它是怎么开的",
		Desc = "v2.0.0 整条重写，底子是 ScriptBlox 上 KeDa8 公开的「Open source auto drive」。\n输入接管（默认）：不改车速、不改位置，只把 CarInput.Read 返回的输入表改成油门、方向、手刹；前视点（按速度放远 18–95 格）算夹角控方向，按曲率算这一弯允许多快，车怎么动还是游戏自己那套物理。\n物理接管（下拉里换）：不写位置，每帧写 AssemblyLinearVelocity / AssemblyAngularVelocity（KeDa8 原版写法）；翻了 / 歪了 / 离线 40 格以上自动摆正。\n两种模式共用：弯道限速、弯道最高速度、低调降速、到终点前减速、定时通关、飞天。",
	})
end

--============================== 车速 ===============================
do
	local tab = Window:Tab({
		Title = "车速",
		Icon = "solar:bolt-bold",
		IconColor = C_GOLD,
		IconShape = "Square",
		Border = true,
	})

	local sec = tab:Section({
		Title = "油门和上限",
		Desc = "这几样不用开自动开车也能用。",
	})
	UI.tgGas = sec:Toggle({
		Title = "自动油门",
		Desc = "没踩刹车的时候油门按到底（改的是 CarInput.Read 返回的表），方向还是你自己打",
		Value = false,
		Callback = function(v)
			Cfg.autoGas = v == true
			local ok, msg = InputHookApply()
			if not ok then
				Cfg.autoGas = false
				setToggle(UI.tgGas, false)
				notify("装不上", msg, "solar:danger-triangle-bold", 4)
			end
		end,
	})
	sec:Space()
	UI.slCap = sec:Slider({
		Title = "速度上限（格/秒）",
		Desc = "0 就是不限。开了以后每个物理帧都把车速按比例压在这条线以下",
		Step = 5,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 0, Max = 500, Default = 0 },
		Callback = function(v)
			Cfg.speedCap = tonumber(v) or 0
		end,
	})
	sec:Space()
	UI.tgBoost = sec:Toggle({
		Title = "引擎加力",
		Desc = "把 rig().Tune 拷一份，Engine.Force 乘以下面的倍数再套到车上；关掉或急停会换回游戏原本的 Tune",
		Value = false,
		Callback = function(v)
			Cfg.boost = v == true
			if Cfg.boost then
				local ok, msg = BoostApply(true)
				if not ok then
					Drive.lastMsg = tostring(msg)
					notify("没套上", msg, "solar:danger-triangle-bold", 4)
				end
			else
				BoostApply(false)
			end
		end,
	})
	sec:Space()
	sec:Slider({
		Title = "加力倍数",
		Desc = "Engine.Force 乘几倍。1.5 就是原本推力的 1.5 倍；改完开着的话会立刻重套",
		Step = 0.1,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 1.1, Max = 3, Default = 1.5 },
		Callback = function(v)
			Cfg.boostMul = tonumber(v) or 1.5
			if Cfg.boost or Cfg.tuneOn then
				BoostApply(true)
			end
		end,
	})

	tab:Space()

	local secT = tab:Section({
		Title = "五维调校（改 CarTune 的 Tune）",
		Desc = "照 GitHub clean_main.luau 的 statsApply：Engine.Force×动力，Drag.Air×动力÷极速²，Tyres 抓地×抓地，Brakes.Force×刹车，Steering.Rate / ReturnRate×转向。开自动开车、换区、重新上车都会自动重套。",
	})
	UI.tgTune = secT:Toggle({
		Title = "五维调校",
		Desc = "开了才按下面五个倍数改；关掉 / 急停换回游戏原本的 Tune。",
		Value = Cfg.tuneOn,
		Callback = function(v)
			Cfg.tuneOn = v == true
			if Cfg.tuneOn then
				local ok, msg = BoostApply(true)
				if not ok then
					notify("没套上", msg, "solar:danger-triangle-bold", 4)
				end
			else
				BoostApply(false)
			end
		end,
	})
	secT:Space()
	local tunePresets = {
		"原厂（都是 1）",
		"轻度 动力1.08 极速1.05 抓地1.1",
		"街车 动力1.15 极速1.12 抓地1.25 刹车1.15 转向1.1",
		"山路 动力1.25 极速1.2 抓地1.5 刹车1.25 转向1.2",
		"均衡 动力1.35 极速1.3 抓地1.8 刹车1.35 转向1.25",
		"狂野 动力1.6 极速1.5 抓地2.4 刹车1.6 转向1.4",
		"混乱 动力2.4 极速2 抓地3.2 刹车2.2 转向1.6",
		"火箭 动力5 极速3 抓地4.5 刹车4 转向2.2",
		"极限 动力10 极速5 抓地6 刹车10 转向5",
	}
	local tuneVals = {
		{ 1, 1, 1, 1, 1 },
		{ 1.08, 1.05, 1.1, 1, 1 },
		{ 1.15, 1.12, 1.25, 1.15, 1.1 },
		{ 1.25, 1.2, 1.5, 1.25, 1.2 },
		{ 1.35, 1.3, 1.8, 1.35, 1.25 },
		{ 1.6, 1.5, 2.4, 1.6, 1.4 },
		{ 2.4, 2, 3.2, 2.2, 1.6 },
		{ 5, 3, 4.5, 4, 2.2 },
		{ 10, 5, 6, 10, 5 },
	}
	local function tunePresetApply(idx)
		local v = tuneVals[idx]
		if not v then
			return
		end
		Cfg.tunePower, Cfg.tuneTop, Cfg.tuneGrip, Cfg.tuneBrakes, Cfg.tuneSteer = v[1], v[2], v[3], v[4], v[5]
		pcall(SyncUI)
		if Cfg.tuneOn then
			BoostApply(true)
		end
	end
	UI.ddTune = secT:Dropdown({
		Title = "预设",
		Desc = "选一个先把五个滑条填上；填完还能自己拖。",
		Values = tunePresets,
		Value = tunePresets[1],
		Callback = function(v)
			local name = type(v) == "table" and v.Title or v
			for i = 1, #tunePresets do
				if tunePresets[i] == name then
					tunePresetApply(i)
					break
				end
			end
		end,
	})
	secT:Space()
	local function tuneSlider(key, title, desc, minV, maxV, defV, stepV)
		UI["slTune" .. key] = secT:Slider({
			Title = title,
			Desc = desc,
			Step = stepV,
			IsTooltip = true,
			Width = 150,
			Value = { Min = minV, Max = maxV, Default = defV },
			Callback = function(v)
				Cfg["tune" .. key] = tonumber(v) or defV
				if Cfg.tuneOn then
					BoostApply(true)
				end
			end,
		})
		secT:Space()
	end
	tuneSlider("Power", "动力（Engine.Force 倍率）", "1–10", 1, 10, 1, 0.05)
	tuneSlider("Top", "极速（Drag.Air 除数）", "1–5；Drag.Air 按 动力÷极速² 变", 1, 5, 1, 0.05)
	tuneSlider("Grip", "抓地（Tyres 侧向 / 纵向倍率）", "0.8–6", 0.8, 6, 1, 0.05)
	tuneSlider("Brakes", "刹车（Brakes.Force 倍率）", "1–10", 1, 10, 1, 0.1)
	tuneSlider("Steer", "转向（Steering.Rate / ReturnRate 倍率）", "0.8–5", 0.8, 5, 1, 0.05)

	tab:Space()

	local sec2 = tab:Section({
		Title = "现在",
	})
	UI.speed = sec2:Paragraph({
		Title = "车速状态",
		Desc = "还没读。",
	})

	tab:Space()

	tab:Paragraph({
		Title = "补充两句",
		Desc = "加力改的是 Engine.Force，也就是推力；最后能跑多快还得看车自己的齿轮和转速上限，这些都在 Tune 里（Engine / Gears / Tyres / Steering / Brakes / DriftAssist / Bounce / Tumble）。v1.9 的五维调校会一起改 Engine.Force、Drag.Air、Tyres 抓地、Brakes.Force、Steering 转向（照公开脚本 clean_main.luau 的做法）。\n游戏 HUD 上的 MPH 是它自己换算的，这边的「格/秒」是 studs/s，两边数字对不上很正常。",
	})
end

--============================== 怪和路障 ===============================
do
	local tab = Window:Tab({
		Title = "怪和路障",
		Icon = "solar:ghost-bold",
		IconColor = C_RED,
		IconShape = "Square",
		Border = true,
	})

	local sec = tab:Section({
		Title = "看得见它们",
		Desc = "名字牌是 Highlight + BillboardGui，隔墙也看得到，模型没了就跟着清掉。怪只认会跟你互动的：追车的 Runner、拍窗的 Knocker、后座的 Intruder、门怪 Crawler、听令的 Listener、音乐盒 MusicBox；Scarecrow / Watcher / Hiker 这些路边摆件不再标。",
	})
	UI.tgEspM = sec:Toggle({
		Title = "给怪贴名字牌",
		Desc = "红框 + 半透明名字和距离。只认这些词：runner / knocker / intruder / crawler / listener / musicbox（含 steeple）；名字里带 voice / sound 的不算",
		Value = true,
		Callback = function(v)
			Cfg.espMonster = v == true
			TickScan(true)
		end,
	})
	sec:Space()
	UI.tgEspH = sec:Toggle({
		Title = "给路障贴标记",
		Desc = "黄框 + 半透明名字和距离。按名字认：roadblock / sawhorse / plank / jump / thrown / obstacle / barrier / spike / trap / rockfall / 路障；Roadblocks、Sawhorse、Planks、Jumps 这些文件夹整只标",
		Value = true,
		Callback = function(v)
			Cfg.espHazard = v == true
			TickScan(true)
		end,
	})
	sec:Space()
	UI.tgOutline = sec:Toggle({
		Title = "怪物描边",
		Desc = "开着：怪和路障外面描一圈同色轮廓（半透明）；关掉：只剩淡淡的填充和名字。",
		Value = Cfg.espOutline,
		Callback = function(v)
			Cfg.espOutline = v == true
			if EspRefreshOutline then
				pcall(EspRefreshOutline)
			end
		end,
	})
	sec:Space()
	UI.tgDyn = sec:Toggle({
		Title = "动态追踪（猜）",
		Desc = "默认关。名字对不上、但会动、朝车靠近或者在车后方的模型，当疑似怪，名字前面加「疑似」。这是猜的，可能认错，跟「只贴会互动的怪」冲突，一般不用开。",
		Value = Cfg.dynTrack,
		Callback = function(v)
			Cfg.dynTrack = v == true
			TickScan(true)
		end,
	})

	tab:Space()

	local sec2 = tab:Section({
		Title = "扫到什么了",
	})
	UI.esp = sec2:Paragraph({
		Title = "怪和路障",
		Desc = "还没扫。",
	})

	tab:Space()

	tab:Paragraph({
		Title = "认法是猜的",
		Desc = "v1.9.5 起只认会跟你互动的怪：Runner（追车）、Knocker（拍窗）、Intruder（后座）、Crawler（门怪）、Listener（听令）、MusicBox（音乐盒）；Scarecrow、Watcher、Hiker 是路边摆件，不再标。路障按名字认，Roadblocks / Sawhorse / Planks / Jumps 文件夹整只标，Jump1 / Jump2 这类模型也标。描边是 Highlight 的轮廓；同一时间最多画 28 个标记（Roblox 一次只画 31 个 Highlight）。\n实际名字不一样就扫不到，去「诊断」页看扫到的列表，把报告发回来照着加关键词。",
	})
end

--============================== 车穿墙 ===============================
do
	local tab = Window:Tab({
		Title = "车穿墙",
		Icon = "solar:shield-bold",
		IconColor = C_VIOLET,
		IconShape = "Square",
		Border = true,
	})

	local sec = tab:Section({
		Title = "车穿墙",
		Desc = "改的是本机碰撞，只作用在你这台设备上。",
	})
	UI.tgCarNoclip = sec:Toggle({
		Title = "车穿墙（车无碰撞）",
		Desc = "车壳子和车上零件的 CanCollide 全关，能穿过别的东西；车沉到路面 1 格以下才每帧轻托一下，不会掉穿，也不跟车自己的悬挂抢。",
		Value = false,
		Callback = function(v)
			Cfg.carNoclip = v == true
			pcall(CarNoClipApply, Cfg.carNoclip)
		end,
	})

	tab:Space()

	local sec2 = tab:Section({
		Title = "现在",
	})
	UI.carClip = sec2:Paragraph({
		Title = "车穿墙状态",
		Desc = "还没读。",
	})

	tab:Space()

	tab:Paragraph({
		Title = "说明",
		Desc = "开了以后，车身上所有零件的碰撞都关掉，每 0.2 秒重贴一次，新出现的零件也补上。\n不会掉下去：每帧看一眼车比路面低多少，低 1 格以上才往上托一把（只往上，不往下压）；车在路面上跑的时候不碰速度，加速、转向、手刹还是游戏自己那套。\n关掉开关或者按急停，按原来的值把碰撞写回去。\n开着的时候，自动开车不再拿射线往旁边躲东西。\n不保证服务器那边不判碰撞，也不保证不被检测。",
	})
end

--============================== 画面 ===============================
do
	local tab = Window:Tab({
		Title = "画面",
		Icon = "cloud-fog",
		IconColor = C_TEAL,
		IconShape = "Square",
		Border = true,
	})

	local sec = tab:Section({
		Title = "画面",
		Desc = "只改自己这台设备上的 Lighting，别人看不到。",
	})
	local tgFog = sec:Toggle({
		Title = "去雾 + 提亮",
		Desc = "每 0.2 秒查一遍，被改回原值就重写。另外加一个 ColorCorrectionEffect（DnsLightBoost）提亮，把 Atmosphere 的 Density / Haze / Glare 压成 0；效果丢了会补回来。关掉或者急停写回原值。\n这是尽力而为：游戏每帧强改不一定压得住，也不保证不被检测。",
		Value = false,
		Callback = function(v)
			Cfg.noFog = v == true
			local ok = FogApply(Cfg.noFog)
			if Cfg.noFog and not ok then
				Cfg.noFog = false
				setToggle(tgFog, false)
				notify("没改成", "Lighting 的属性写不进去。", "solar:danger-triangle-bold", 3)
			end
		end,
	})
	UI.tgFog = tgFog

	tab:Space()

	local sec3 = tab:Section({
		Title = "急停键",
		Desc = "按一下等于点「全部停下」：自动开车、油门、加力、车穿墙、动态追踪、去雾、怪和路障标记、预装功能全关，车还给你。",
	})
	sec3:Dropdown({
		Title = "急停键",
		Values = PANIC_KEYS,
		Value = Cfg.panicKey,
		Callback = function(v)
			local name = type(v) == "table" and v.Title or v
			if type(name) == "string" and KEYCODE_BY_NAME[name] then
				Cfg.panicKey = name
			end
		end,
	})

	tab:Space()

	local sec4 = tab:Section({
		Title = "现在",
	})
	UI.misc = sec4:Paragraph({
		Title = "画面状态",
		Desc = "还没读。",
	})
end

--============================== 许愿 ===============================
do
	local tab = Window:Tab({
		Title = "许愿",
		Icon = "solar:star-fall-bold",
		IconColor = C_VIOLET,
		IconShape = "Square",
		Border = true,
	})

	local sec = tab:Section({
		Title = "许愿功能",
		Desc = "撞碎是猜的做法，只改本机，服务器那边不一定认，没真机验证。撞碎全图扫候选，试游戏自带碰撞接口和正撞，不挪车、不瞬移。",
	})
	UI.tgStealth = sec:Toggle({
		Title = "低调行驶（压限速）",
		Desc = "按下面的速度跑，不猛加速。",
		Value = Cfg.stealth,
		Callback = function(v)
			Cfg.stealth = v == true
		end,
	})
	sec:Space()
	UI.slStealthSpeed = sec:Slider({
		Title = "低调速度（格/秒）",
		Desc = "低调模式下的车速上限。",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 60, Max = 300, Default = 120 },
		Callback = function(v)
			Cfg.stealthSpeed = tonumber(v) or 120
		end,
	})
	sec:Space()
	UI.tgSmashAuto = sec:Toggle({
		Title = "自动撞碎（路上遇到就撞）",
		Desc = "全图扫范围内的障碍，近处的试着撞；不挪车、不瞬移；成不成看游戏反馈。",
		Value = Cfg.smashAuto,
		Callback = function(v)
			Cfg.smashAuto = v == true
		end,
	})
	sec:Space()
	UI.slSmashRange = sec:Slider({
		Title = "撞碎范围（格）",
		Desc = "候选障碍离车多少格以内才试；全图扫，超过这个距离的只记线索不挪车。",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 60, Max = 600, Default = 300 },
		Callback = function(v)
			Cfg.smashRange = tonumber(v) or 300
		end,
	})
	sec:Space()
	sec:Button({
		Title = "一键撞碎近处障碍（范围按上面滑条，不挪车）",
		Icon = "solar:star-fall-bold",
		Justify = "Center",
		Color = C_VIOLET,
		Callback = function()
			task.spawn(function()
				local ran, a, b = pcall(SmashStart)
				local ok, msg = ran and a, b
				if not ran then
					ok, msg = false, a or "调用失败"
				end
				if ok then
					remember("一键撞碎", msg)
				end
				notify(ok and "开始撞" or "没开始", msg, ok and "solar:star-fall-bold" or "solar:danger-triangle-bold", 4)
			end)
		end,
	})

	tab:Space()

	local sec2 = tab:Section({ Title = "现在" })
	UI.wish = sec2:Paragraph({
		Title = "许愿状态",
		Desc = "还没读。",
	})

	tab:Space()

	local sec3 = tab:Section({
		Title = "配置",
		Desc = "把上面的开关和滑条存下来，下次进游戏直接读回。",
	})
	local function reapplies()
		pcall(FinishMarkApply, Cfg.finishMark)
		pcall(RouteLineApply, Cfg.routeLine)
	end
	local function run2(fn)
		local ran, a, b = pcall(fn)
		if not ran then
			return false, a or "调用失败"
		end
		return a, b
	end
	sec3:Button({
		Title = "保存配置",
		Icon = "solar:save-bold",
		Justify = "Center",
		Callback = function()
			local ok, msg = run2(ConfigSave)
			SyncUI()
			notify(ok and "保存好了" or "没保存成", msg, ok and "solar:save-bold" or "solar:danger-triangle-bold", 3)
		end,
	})
	sec3:Space()
	sec3:Button({
		Title = "读取配置",
		Icon = "solar:folder-open-bold",
		Justify = "Center",
		Callback = function()
			local ok, msg = run2(ConfigLoad)
			SyncUI()
			reapplies()
			notify(ok and "读回来了" or "没读成", msg, ok and "solar:folder-open-bold" or "solar:danger-triangle-bold", 3)
		end,
	})
	sec3:Space()
	sec3:Button({
		Title = "恢复默认",
		Icon = "solar:restart-bold",
		Justify = "Center",
		Callback = function()
			local ok, msg = run2(ConfigReset)
			SyncUI()
			reapplies()
			notify(ok and "已恢复默认" or "没恢复成", msg, ok and "solar:restart-bold" or "solar:danger-triangle-bold", 3)
		end,
	})

	tab:Space()

	local sec4 = tab:Section({ Title = "配置状态" })
	UI.wishCfg = sec4:Paragraph({
		Title = "配置读写",
		Desc = "还没读。",
	})
end

--============================== 诊断 ===============================
do
	local tab = Window:Tab({
		Title = "诊断",
		Icon = "solar:bug-bold",
		IconColor = C_RED,
		IconShape = "Square",
		Border = true,
	})

	local sec = tab:Section({
		Title = "游戏里有什么",
		Desc = "模块找没找到、路网表长什么样、车上有什么、扫到了哪些名字、动态追踪认出几个疑似怪、预装功能检测到哪些、远程有哪些。对不上时先来这儿看。",
	})
	UI.diag = sec:Paragraph({
		Title = "探测结果",
		Desc = "还没探测。",
	})
	sec:Space()
	sec:Button({
		Title = "重新探测",
		Icon = "solar:restart-bold",
		Justify = "Center",
		Callback = function()
			probeAll(true)
			pcall(BuildPreUI)
			UI.safeRefresh(UI.diag, "lastDiag", buildDiagText)
			local base = (#G.missing == 0) and "五个模块都拿到了，路网也读到了" or ("少了：" .. table.concat(G.missing, "；"))
			notify("探完了", base .. "。预装功能检测到 " .. preDetectedCount() .. " 项。", "solar:restart-bold", 4)
		end,
	})
	sec:Space()
	sec:Button({
		Title = "复制完整诊断报告到剪贴板",
		Icon = "solar:copy-bold",
		Justify = "Center",
		Color = C_BLUE,
		Callback = function()
			probeAll(false)
			local text = BuildReport()
			if copyText(text) then
				notify("复制好了", "整份报告进剪贴板了：模块、路网、Tune、Workspace 目录、扫到的实体、动态追踪、预装检测、远程、开关。", "solar:copy-bold", 4)
			else
				notify("复制失败", "这个执行器不让写剪贴板。", "solar:danger-triangle-bold", 3)
			end
		end,
	})

	tab:Space()

	tab:Paragraph({
		Title = "排查顺序",
		Desc = "1. 先看最上面「模块」那五行：缺哪个，是 ReplicatedStorage.Shared / Rules.RoadPath / Config.World 还是 PlayerScripts.Client 下的三个模块。\n2. 自动开车点开就弹「开不了」：多半是路网没读到，或者没坐在驾驶座。\n3. 车速栏「油门接管：没装」：CarInput.Read 没拿到或者写不进去；物理接管的自动开车不靠它，照样能开。\n4. 怪和路障扫不到：看「扫到的」那两行、Workspace 目录和动态追踪认出的疑似怪；实际名字关键词和这里不一样的话，把报告发回来照着加。\n5. 预装项没出现：看「预装功能检测」那一段，哪项没检测到、卡在什么原因。\n6. 加力没套上：看「车」那几行里有没有 rig.Tune；没上车的时候 Tune 是空的。",
	})
end

--============================== 关于 ===============================
do
	local tab = Window:Tab({
		Title = "关于",
		Icon = "solar:info-circle-bold",
		IconColor = C_GREY,
		IconShape = "Square",
		Border = true,
	})

	tab:Paragraph({
		Title = "不要停止助手 v" .. VERSION,
		Desc = "给 Roblox 上《不要停止。》（Do Not Stop.）做的客户端辅助工具。\n认的白名单 PlaceId：116779912472448 / 107530102033104 · UniverseId 10772946647 · 开发群组 make sure to drive fast。",
	})
	tab:Space()
	tab:Section({
		Title = "它做什么、不做什么",
		Desc = "做：默认输入接管（只改 CarInput，不改车速和位置）；过弯漂移（走游戏自带 DriftAssist）；自动油门、速度上限、引擎加力；全图扫描 + 最近怪方位，只给会互动的怪和路障贴标记（描边、半透明名字）；车穿墙（关碰撞 + 自动贴地托底）；去雾提亮加抗恢复；预装功能：自动指挥转弯、自动关窗板、自动照后座怪、自动音乐盒、自动听令减速、自动开车门、自动重试、过弯手刹、近怪加力；边跑边转（Motor6D/Weld 视觉件）、飞天锚定 + 诊断、车头黄线黄点、终点高亮、到终点自动停；卡住怪物、低调行驶、撞碎新机制；配置保存读取；一键开启自动航行；诊断报告。\n不做：不改 Credits（CR）、结算、被抓判定、排行榜、库存，这些都在服务器上。动过的地方只有：CarInput.Read 返回的那张表、车壳子的速度、车身上零件的碰撞、rig.Tune 的一份拷贝、Lighting。",
	})
	tab:Space()
	tab:Section({
		Title = "v1.9 从三家公开脚本里合来的",
		Desc = "GitHub myheisenberg/Do-Not-Stop（clean_main.luau）：五维调校（Engine.Force / Drag.Air / Tyres 抓地 / Brakes.Force / Steering 的倍数 + 9 档预设）、自动冲线（终点前 N 米按路网滑行，只写车速和角速度）、预装功能的属性协议分支（Knocker → Crank、Intruder → Flashlight + FlashAim、MusicBox → MusicWind 点按、Crawler → DoorHold / DoorKey）、听令警告文字 5 句、结算 / 奖励被动记录。\nGitCode love4yr6/stupidnigga（donststopniggstupid.luau）：换地图自动重读路网（地图指纹连续两拍一样才重读）。\nB 站 BV176yPzqEhi 的「Route1610 v99 Toolkit」：视频里只有菜单和画面，UP 没放源码；按画面里的菜单补了「自动冲线 / 冲线距离（米）」「直道最高速度上限 1000」「弯道最高速度」「左下角进度悬浮窗」；「夜视 / 清除大雾」原本就有去雾提亮。",
	})
	tab:Space()
	tab:Section({
		Title = "注意",
		Desc = "官方游戏页简介里没有写反作弊、检测、封号的声明（2026-12-27 核对多个语言版本的页面快照）。公开资料里没查到改灯光被改回、关碰撞被踢的记录，脚本站也列过去雾、关碰撞这类功能项。Roblox 平台的支持页写的是：使用修改版客户端或任何改变 Roblox 工作方式的软件违反规则，可能被临时中止账户，反复违规会永久封禁；作弊和利用漏洞违反使用条款，可导致账户被删除。\n也就是说用不用、值不值得，自己掂量；别拿大号试。",
	})
	tab:Space()
	tab:Section({
		Title = "哪些是查实的、哪些是猜的",
		Desc = "查实（有可读源码或官方资料）：RoadPath / World / CarController / CarInput / RunClient 五个模块的路径和用法，来自 ScriptBlox 上 KeDa8 公开的自动开车脚本；VIP pass 299 Robux，来自官方游戏页简介；Runner 这个怪名来自游戏内徽章和开发者活动文案。\n两站互证：游戏原提示：副驾转向键位 1–6（1 急左、2 中左、3 轻左、4 轻右、5 中右、6 急右；单人开车没有副驾台，风挡上方有方向图标）；窗板提示 HOLD F TO CRANK THE SHUTTER UP，按 F 顶住；结算屏按钮 RESTART / CHANGE MAP / BACK TO LOBBY，重试是 N FREE RETRIES LEFT (MILE n)。\n单源录屏转写，没在真机核实：游戏原提示：后座照脸按住鼠标左键；音乐盒是 Calliope Road 的遭遇卡，按住鼠标左键；IT'S LISTENING 听令减速；IT'S OPENING YOUR DOOR 开车门。另外 Roadblock、Jump、Thrown Object 这几个路障名，和 Workspace.ClientMonsters 里 Runner / Scarecrow / Watcher / Hiker 的挂法，是真机诊断里看到的；v1.9.5 起怪只认会互动的（Runner / Knocker / Intruder / Crawler / Listener / MusicBox），Scarecrow、Watcher、Hiker 当路边摆件不再标。\nv1.4 许愿：漂移、飞天、撞碎、穿墙、全图扫描都是本机尝试，服务器那边不一定认，没真机验证（卡住怪物 v1.9.7 停用：真机看模型钉在原地了，还是判 Caught——抓人看车速，不看模型站在哪）；转圈（Motor6D/Weld）、贴地、黄线黄点、终点高亮、配置存读是本脚本自己做的。漂移走 CarInput 手刹 + 方向 + 油门，靠游戏 DriftAssist；撞碎全图扫候选，试 CarController.bump/shove/rock/stagger 和正撞，不写目标位置、不瞬移；飞天默认锚定，写不进去才退回速度写法。\n本脚本自己做的：车穿墙和自动贴地、画面抗恢复、预装功能的检测机制。",
	})
	tab:Space()
	tab:Section({
		Title = "界面库",
		Desc = "WindUI v1.6.66 · MIT 协议 · https://github.com/Footagesus/WindUI。图标用内置的那份，不联网拉；顶栏是 Default 样式（右上角最小化 / 全屏 / 关闭）。",
	})
	tab:Space()
	tab:Section({
		Title = "当前会话",
		Desc = "PlaceId " .. tostring(game.PlaceId) .. "（白名单：116779912472448 / 107530102033104）· 执行器 " .. executorName() .. " · 匹配 " .. (G.placeIds[game.PlaceId] == true and "正常" or "对不上（这两个白名单 PlaceId 都认）"),
	})
end

--------------------------------------------------------------------------------
-- 预装功能页：检测到至少一项才建页签（运行时动态追加）
--------------------------------------------------------------------------------
BuildPreUI = function()
	local detected = {}
	for i = 1, #Pre.items do
		local def = Pre.items[i]
		if def.detected == true then
			detected[#detected + 1] = def
		end
	end
	if #detected == 0 then
		return false
	end
	if not Pre.tab then
		Pre.tab = Window:Tab({
			Title = "预装功能",
			Icon = "solar:star-bold",
			IconColor = C_GREEN,
			IconShape = "Square",
			Border = true,
		})
		Pre.tab:Paragraph({
			Title = "说明",
			Desc = "预装功能先写进脚本，进游戏检测到能用才显示。检测结果和方法去「诊断」页看。默认开的是不做会死的互动，默认关的是怕误触的。",
		})
	end
	for i = 1, #detected do
		local def = detected[i]
		if not Pre.ui[def.id] then
			local pname = tostring(def.name or def.id or "预装项")
			local descLines = { tostring(def.desc or "") }
			if def.method ~= nil then
				descLines[#descLines + 1] = "方法：" .. tostring(def.method)
			end
			if def.why ~= nil then
				descLines[#descLines + 1] = "依据：" .. tostring(def.why)
			end
			if def.ui ~= nil then
				descLines[#descLines + 1] = "界面：" .. tostring(def.ui)
			end
			descLines[#descLines + 1] = "来源：" .. tostring(def.source or "第三方资料，未在真机核实")
			local sec = Pre.tab:Section({
				Title = pname,
				Desc = table.concat(descLines, "\n"),
			})
			local refs = { sliders = {} }
			refs.toggle = sec:Toggle({
				Title = pname,
				Desc = "启用这个预装功能",
				Value = def.on == true,
				Callback = function(v)
					local on = v == true
					def.on = on
					if on then
						def.userOff = nil
					else
						def.userOff = true
					end
					pcall(def.setOn, on)
				end,
			})
			if type(def.sliders) == "table" then
				for j = 1, #def.sliders do
					local sl = def.sliders[j]
					refs.sliders[j] = sec:Slider({
						Title = sl.title,
						Desc = sl.desc,
						Step = sl.step,
						IsTooltip = true,
						Width = 150,
						Value = { Min = sl.min, Max = sl.max, Default = sl.default },
						Callback = function(v)
							local cb = sl.callback or sl.cb
							if type(cb) == "function" then
								cb(tonumber(v) or sl.default)
							end
						end,
					})
				end
			end
			refs.para = sec:Paragraph({
				Title = "现在",
				Desc = "刚检测到，等它跑起来。",
			})
			Pre.ui[def.id] = refs
		end
	end
	Pre.built = true
	return true
end

--------------------------------------------------------------------------------
-- 把开关按 Cfg 现在的值重新摆一遍（急停、或者点总览页按钮以后用）
--------------------------------------------------------------------------------
SyncUI = function()
	setToggle(UI.tgAuto, Cfg.autoDrive)
	setToggle(UI.tgGas, Cfg.autoGas)
	setToggle(UI.tgBoost, Cfg.boost)
	setToggle(UI.tgDyn, Cfg.dynTrack)
	setToggle(UI.tgCarNoclip, Cfg.carNoclip)
	setToggle(UI.tgFog, Cfg.noFog)
	setToggle(UI.tgEspM, Cfg.espMonster)
	setToggle(UI.tgEspH, Cfg.espHazard)
	setToggle(UI.tgOutline, Cfg.espOutline)
	setToggle(UI.tgSpin, Cfg.spin)
	setToggle(UI.tgFlyAuto, Cfg.flyAuto)
	setToggle(UI.tgRouteLine, Cfg.routeLine)
	setToggle(UI.tgFinishMark, Cfg.finishMark)
	setToggle(UI.tgStopAtEnd, Cfg.stopAtEnd)
	setToggle(UI.tgStealth, Cfg.stealth)
	setToggle(UI.tgDrift, Cfg.drift)
	setToggle(UI.tgSmashAuto, Cfg.smashAuto)
	setToggle(UI.tgFlyLine, Cfg.flyLine)
	setToggle(UI.tgTimedRun, Cfg.timedRun)
	setToggle(UI.tgTimedWait, Cfg.timedMode == "wait")
	setToggle(UI.tgHudProg, Cfg.hudProg)
	setToggle(UI.tgAutoFinish, Cfg.autoFinish)
	setToggle(UI.tgTune, Cfg.tuneOn)
	for id, refs in pairs(Pre.ui) do
		local def = Pre.byId[id]
		if def and refs.toggle then
			setToggle(refs.toggle, def.on == true)
		end
	end
	local function setSlider(el, v)
		if el then
			local ok = pcall(function()
				el:Set(v, false, true)
			end)
			if not ok then
				pcall(function()
					el:Set(v)
				end)
			end
		end
	end
	setSlider(UI.slCap, Cfg.speedCap)
	setSlider(UI.slSpinSpeed, Cfg.spinSpeed)
	setSlider(UI.slFlyHeight, Cfg.flyHeight)
	setSlider(UI.slRouteLineDist, Cfg.routeLineDist)
	setSlider(UI.slStealthSpeed, Cfg.stealthSpeed)
	setSlider(UI.slSmashRange, Cfg.smashRange)
	setSlider(UI.slTimedTarget, Cfg.timedTarget)
	setSlider(UI.slTimedHold, Cfg.timedHold)
	setSlider(UI.slCornerMax, Cfg.cornerMax)
	setSlider(UI.slFinishDist, Cfg.finishDistM)
	setSlider(UI.slFinishSpeed, Cfg.finishSpeed)
	setSlider(UI.slTunePower, Cfg.tunePower)
	setSlider(UI.slTuneTop, Cfg.tuneTop)
	setSlider(UI.slTuneGrip, Cfg.tuneGrip)
	setSlider(UI.slTuneBrakes, Cfg.tuneBrakes)
	setSlider(UI.slTuneSteer, Cfg.tuneSteer)
end

--------------------------------------------------------------------------------
-- 后台刷新界面
--------------------------------------------------------------------------------
local function refresh(el, key, text)
	if el and text ~= UI[key] then
		UI[key] = text
		pcall(function()
			el:SetDesc(text)
		end)
	end
end

UI.safeRefresh = function(el, key, builder)
	local ok, err = pcall(function()
		refresh(el, key, builder())
	end)
	if not ok and Diag and Diag.err then
		Diag.err("刷新界面:" .. tostring(key), err)
	end
end

local function uiLoop()
	while not STOPPED do
		task.wait(0.5)
		if not STOPPED then
			pcall(function()
				if Pre.version ~= UI.preVersion then
					UI.preVersion = Pre.version
					pcall(BuildPreUI)
				end
				UI.safeRefresh(UI.hud, "lastHud", buildHudText)
				UI.safeRefresh(UI.drive, "lastDrive", buildDriveText)
				UI.safeRefresh(UI.speed, "lastSpeed", buildSpeedText)
				UI.safeRefresh(UI.esp, "lastEsp", buildEspText)
				UI.safeRefresh(UI.carClip, "lastCarClip", buildCarClipText)
				UI.safeRefresh(UI.misc, "lastMisc", buildMiscText)
				UI.safeRefresh(UI.wishDrive, "lastWishDrive", buildWishDriveText)
				UI.safeRefresh(UI.wish, "lastWish", buildWishText)
				UI.safeRefresh(UI.wishCfg, "lastWishCfg", buildWishCfgText)
				UI.safeRefresh(UI.diag, "lastDiag", buildDiagText)
				for id, refs in pairs(Pre.ui) do
					local def = Pre.byId[id]
					if def and refs.para and type(def.status) == "function" then
						pcall(function()
							refs.para:SetDesc(def.status() or "")
						end)
					end
				end
			end)
		end
	end
end

--------------------------------------------------------------------------------
-- 收尾
--------------------------------------------------------------------------------
local function cleanup()
	if STOPPED then
		return
	end
	STOPPED = true
	pcall(DriveStopAll, "脚本关掉了，开关全关、该还原的都还原了。")
	for i = 1, #SIGNALS do
		pcall(function()
			SIGNALS[i]:Disconnect()
		end)
	end
	SIGNALS = {}
	if ENV.__DonotstopHelperCleanup == cleanup then
		ENV.__DonotstopHelperCleanup = nil
	end
end

ENV.__DonotstopHelperCleanup = cleanup

Window:OnDestroy(function()
	cleanup()
end)

--------------------------------------------------------------------------------
-- 启动
--------------------------------------------------------------------------------
bindGame(true)
pcall(AntiInit)
pcall(refreshCar)
pcall(probeAll, false)
pcall(BuildPreUI)
pcall(RewardLogInit)
pcall(function()
	local okCfg, cfgVal = pcall(ConfigLoad)
	if okCfg and cfgVal ~= false then
		pcall(SyncUI)
		pcall(FinishMarkApply, Cfg.finishMark)
		pcall(RouteLineApply, Cfg.routeLine)
	end
end)
if Cfg.hudProg then
	pcall(HudProgApply)
end

listen(RunService.Heartbeat, DriveTick)
task.spawn(TickLoop)
task.spawn(uiLoop)

pcall(function()
	Window:SelectTab(1)
end)

local preCount = preDetectedCount()
if G.placeIds[game.PlaceId] ~= true then
	notify("游戏好像不对", "这个脚本认的白名单 PlaceId 是 116779912472448 / 107530102033104，你现在在 " .. tostring(game.PlaceId) .. "。硬跑也行，就是大概率拿不到那几个模块。", "solar:danger-triangle-bold", 7)
elseif #G.missing > 0 then
	notify("不要停止助手 " .. VERSION, "有东西没拿到：" .. table.concat(G.missing, "；") .. "。去「诊断」页看看。", "solar:danger-triangle-bold", 6)
else
	notify("不要停止助手 " .. VERSION, "模块和路网都拿到了。怪和路障标记、车穿墙在对应页面；预装功能检测到 " .. preCount .. " 项。", "car-front", 5)
end

print("[不要停止助手] 已启动，版本 " .. VERSION .. "，PlaceId " .. tostring(game.PlaceId))
