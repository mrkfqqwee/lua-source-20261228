--[[
	不要停止助手 3.8.29 · 在线版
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
	        20. v2.0.1：自动开车默认方式从「输入接管」改成「物理接管」，相关文案 / 诊断 / 低调说明
	        和「过弯漂移」一起改成物理接管也能用（漂移时转角放大、横向抓地放松，车尾横着走）；
	        去雾抗恢复加固：渲染步抢写从 Camera+1（200）提到 Last+1（2001），加 PreRender
	        （真机有的场合）/ 心跳兜底、信号后 task.defer 再补写一次、Atmosphere 和提亮每帧盯、
	        每条属性单独 pcall（一条写不进不连坐别的）。
	        21. v2.0.2：界面精简。9 个静态页签并成 5 个：总览 / 开车 / 花活 / 画面防护 / 诊断
	        （+ 预装功能动态页）。车速并进「开车」，怪和路障 + 车穿墙 + 去雾 + 急停键并成「画面防护」，
	        低调并进「开车」，撞碎并进「花活」，配置挪到「总览」，关于挪到「诊断」；删掉重复的停自动开车
	        按钮、删掉大段说明文字（每个开关一句短说明），去掉多余的 Space 空隙。
	        22. v2.1.0：照两段 Aero 演示视频补功能 + 重写「边跑边转」：
	        - 边跑边转整个重写：不再去改部件关节 / CFrame（那样车轮车门会和车壳打架，掉件又卡成 3 帧），
	          改成物理接管时每帧把车壳朝向摆成「路的方向 + 转圈角」，整辆车（车轮、车门等）跟着车壳
	          一起刚性转，一帧只写一次 CFrame；转速还是「转圈速度」滑条（默认 360 度/秒）。
	          要「自动开车 + 物理接管」才转，别的模式界面里会写一行提示。老的电机 / 焊接 / 外观件
	          那套全删掉（Sp 里只剩算角度和提示）。
	        - 新加「车头朝后」开关：车头朝车尾方向，整辆车转 180 度开（同样物理接管下生效）。
	        - 新加「第三人称」三件套：启用第三人称 / 相机距离（方格，5–120，默认 30）/ 相机穿墙。
	          每帧在渲染步里把相机放到车后「相机距离」格、抬高看向车；方向取车速方向，停着用路的方向。
	          相机穿墙关：从车打一条射线，撞墙就把相机拉回墙前；相机穿墙开：不打射线，相机能穿墙。
	        23. v2.2.0：照视频 B「Aero暴力版」补「路底行驶」：
	        - 重看视频 B 才发现：它不是在路上跑，是车一翻转（滚转 180°）就钻进路面底下，
	          在路网正下方「路底深度」格那一层沿路开完 20 英里（1:35.0，黄金）。
	        - 新加「路底行驶」开关 + 「路底深度」滑条（6–60 格，默认 12），放在「开车」页。
	          物理接管每帧把车壳放到（路面高度 − 路底深度）、滚转 180°（车顶朝下、车轮朝上），
	          走线还是原来的速度矢量；只在「自动开车 + 物理接管」生效，其他模式只写提示。
	        - 配套：路底行驶时自动把车身碰撞关掉（不用手动开「车穿墙」，关掉会自动还原）、
	          自动贴地不再把车往上托、侧向避障不扫了、摆正 / 卡住推一把不捣乱；
	          关自动开车 / 全部停下 / 到终点停会先把车抬回路面；第三人称跟着翻（世界上下颠倒）。
	          存档记 路底深度（路底行驶开关跟转圈一样每次启动自己开）；诊断加了路底行驶 / 路底内部 / 配置摘要。
	        25. v2.2.2：修「手动开车加油门没反应」：
	        - 根子：「听令减速」这个预装项以前默认是开的（v1.9 起就一直这样）。只要坐进车里它就算
	          「检测到」，CarInput.Read 钩子就被一直挂着；它扫到 PlayerGui 里任何一段带
	          quiet / slow down / listening / 安静 / 减速 这类普通词的字，就把油门改成 0、刹车压到 0.5，
	          而且这个开关在「预装功能」页关掉后 1 秒内会被自动探测重新打开（开关没记住你关过）。
	          现在：听令减速默认改关（要用去「预装功能」页自己开）；屏幕文字只认看得见的（隐藏模板、
	          透明字不算）、排除脚本自己的界面；词表去掉 quiet / slow down / 安静 / 减速 这些太泛的词。
	        - 预装开关记住你的选择（关掉不会再被自动打开）；「全部停下」把预装项也真关掉。
	        - CarInput.Read 返回的输入表要是被游戏锁了（写不进去），以前会直接报错把游戏读输入也带崩；
	          现在捕获并自动卸钩子，手动开车不受影响；「车速状态」会写清楚原因。
	        - 「到终点自动停」以前不管是不是自动开车、手动路过终点也会被当成到终点刹死油门；
	          现在只认自动开车（跑着 / 到终点待命）。
	        - 「速度上限 / 低调行驶」只拦自动开车和自动油门，不再压手动开的速度。
	        24. v2.2.1：第三人称解锁视角 + 页签归位：
	        - 第三人称不再锁视角：开着的时候手指在屏幕上划（PC 是按住右键拖）就能绕着车转视角，
	          上下也能抬 / 压；不划的时候还是自动跟在车后面（方向取车速 → 路 → 车头）。
	          转过的角度一直保留（相对自动方向），关掉第三人称就回正；滑条里的距离 / 穿墙照旧。
	        - 「路底行驶」开关 + 「路底深度」滑条从「开车」页搬到「花活」页（车身和飞天段，车头朝后下面）。
	        - 「启用第三人称 / 相机距离 / 相机穿墙」从「花活」页搬到「画面防护」页，单独一段「第三人称相机」。
	        - 「车头路线黄线 + 路线长度」「终点高亮」「左下角进度悬浮窗」从「花活」页搬到「画面防护」页「路线和显示」段。
	        - 「到终点自动停」从「花活」页搬到「开车」页（自动开车段，低调速度下面）。
	        - 「车穿墙（车无碰撞）+ 车穿墙状态」从「画面防护」页搬到「开车」页，单独一段「车穿墙」。
	        26. v2.2.3：修「一拉手刹（游戏里『手』键）车就再也不动」：
	        - 根子：接管 CarInput.Read 时，输入表的大小写两套键（Handbrake / handbrake）都写。
	          游戏自己每帧只清它那套（Handbrake=false），另一套（handbrake=true）是我们写的、没人清；
	          下一帧我们又拿「Handbrake==true 或 handbrake==true」去读，读到自己留下的 true → 又把
	          Handbrake 写成 true → 手刹被脚本自己锁死在开的位置。只要 CarInput.Read 钩子挂着
	          （「听令减速」开着就挂；老存档读回来它是开的）就可能中招：油门 0、档位 1、车速 0、
	          CarController.state.handbrake=true 一直不消，reset 车也没用（reset 不清输入）。
	          以前 mock 测不出来，是因为 mock 的输入表每次都是新表，影子键留不下来。
	        - 现在：第一次拿到输入表就记下游戏自己用的是哪套键名（大写 / 小写），以后只读写这一套，
	          不再写第二套影子键；这一帧没有要改的东西（没开自动 / 自动油门 / 听令文字 / 冲线 / 手刹）、
	          算出来跟游戏给的一模一样 → 原样放走，一个字段都不写。手刹、油门、刹车、方向都不会再被卡住。
	        - 老存档迁移：2.2.2 之前「听令减速」默认是开的，老存档里的 listen=开 读回来一律按关算
	          （要用去「预装功能」页自己开）；2.2.2 及以后存的按你选的原样读。
	        - 「车速状态」的「油门接管」那行会写输入表用的是大写键还是小写键。
	        27. v2.2.4：修「全部停下之后车还会自己一抽一抽往前拱」这个误会 + 全停补漏：
	        - 根子不在脚本：把 2.2.3 里能动车的代码全查了一遍，全部停下之后脚本不再往车上写任何东西
	          （输入钩子已卸、油门/车速/转向/穿墙/去雾/标记全被开关挡着、0.2 秒一圈的循环只读）。
	          视频里两回「没人动它自己蹿出去」都是游戏自带的「气体 双击以自动」：上车那一刻
	          「气体」按钮变金、冒出一行「气体 0.99」，车就自己往前拱（不开脚本那段也一样）。
	          脚本碰不到那个按钮（源码里没有「气体」两个字），只能在「全部停下」时看屏幕提醒你：
	          屏幕上还亮着「气体 … 0.99」→ 提示里多一句「双击气体按钮关掉自动油门」。
	        - 新函数 Lib.gameGasAutoOn()：扫屏（复用 0.15 秒缓存的 scanGui）看到「气体」相关文字
	          同时看到 0.99 → 算自动油门开着；「诊断」页多一行「游戏气体自动：开着 / 没看到」。
	        - 全停补漏：「全部停下」原来漏了 Cfg.timedRun（定时通关开关没关，只关了文案）；
	          现在一起关。读档强制关的名单 FORCE_FALSE 补上 spinBack / stealth / drift / timedRun
	          （这四个原来漏在名单外，存档里存成开的话读回来会跟着亮）。
	        - 「全部停下」提示文案里补上「车头朝后、定时通关」。
	        28. v2.3.0：性能优化专项（功能、界面一个没动）：
	        - 界面刷新分档：原来每 0.5 秒把 10 个页的文字全拼一遍（诊断页那份最长）；现在
	          「总览 / 车速」0.5 秒一次，「开车 / 标记 / 穿墙 / 花活 / 花活设置 / 预装」1 秒一次，
	          「诊断」和预装状态 2 秒一次 —— 平时 70% 的界面拼字省掉。
	        - 0.2 秒一圈的循环错拍：PreProbe（1 秒一次）和换地图指纹（1.6 秒一次）不再挤在同一拍；
	          氮气/调校检查改成每两拍看一眼（0.4 秒）；这一圈自己记耗时（最近/最大，毫秒）。
	        - 路线黄线：车没挪出 0.8 格以内、离上次重画不到 1.5 秒就不重摆（原来 0.2 秒写 50 个部件）。
	        - 终点高亮 / 路线黄线关着的时候不再每 0.2 秒走一遍销毁流程（原来每拍重建两张空表）。
	        - 「车辆属性」那串文字改成 1 秒拼一次（原来 0.2 秒建表 + 拼接一次）。
	        - 「总览」页多一行：帧率 / 最大帧时 / 循环最慢多少毫秒 / Lua 内存；「诊断 → 性能」那行补上帧率。
	        29. v2.4.0：第二轮优化（继续抠性能 + 把主循环的错记下来）：
	        - 「诊断」的自动采样原来跟着反作弊快照每 0.09 秒采一次（每秒 11 次，每次建一张 18 项
	          的字符串表）→ 改成 0.25 秒一次（每秒 4 次），反作弊快照本身节奏不变。
	        - 左下角进度悬浮窗没开的时候直接跳过（原来照样每 0.2 秒拼 4 个字符串 + 格式化），
	          省掉空转。
	        - 读屏幕文字（scanGui）每次刷新都新建 3 张表 → 改成原地清空复用，少造垃圾。
	        - 预装探测（PreProbe）每秒重建一张 ~40 项的词表 → 改成开机建一次的常量表。
	        - ESP 扫描自动降档：平均帧时超过 36 毫秒（约 28 帧/秒 以下）时，扫描间隔从 0.4 秒
	          放宽到 0.8 秒；帧率回来了自动恢复 0.4 秒。
	        - 主循环 / 界面刷新的 pcall 原来出错就悄悄吞了 → 现在写进「最近错误」，能查到。
	        30. v2.5.0：第三轮优化 —— 热点扫描去闭包（这一轮改的是真花钱的地方）：
	        - 扫描怪 / 路障（scanEntities）、猜怪（tickDyn）、读车（refreshCar / getChassis）里
	          原来到处是 pcall(function() … end)：扫一个实例要现建 6～10 个闭包，一轮 4000 个就是
	          两三万个垃圾。现在全部换成固定小函数 pcall(Lib.x…, 参数)，一个闭包都不用建
	          （14 个 x 函数挂在 Lib 表上，不占主块 local 名额）。
	        - isA / isInst / className / fullName / attrsOf / 属性标签检测 / 人形检测 / 读位置 /
	          读车属性 这些底层小函数一起换掉；车壳查找、第三人称取相机朝向也一起换。
	        - 行为一个字没改：只是把 pcall(function() … end) 改成 pcall(同内容的固定函数, …)。
	        - 每帧都在拼的提示字加节流：物理接管状态那句话（AD.physics）改成 0.25 秒拼一次；
	          第三人称状态那句话（Cam.step）改成 0.25 秒拼一次；路底行驶那句按「深度变没变」才重拼。
	          数值字段（目标速度 / 转角 / 角速度…）照旧每帧更新，省掉的是每秒 60 次的 string.format。
	        31. v2.6.0：第四轮优化 —— 扫屏 / 反作弊快照也去闭包 + 扫描队列不再一实例一张表：
	        - 扫屏幕文字（scanGui → textOf / guiShown / guiOwn）原来每个文字元素、每一层父级都在建闭包
	          （一个文字走 5～10 层父级就是十来个闭包，屏幕上百个文字一秒就是上千个）→ 全换固定函数
	          Lib.xText / xTextTrans / xVisible / xIsDesc；className 本来就带 pcall，不再外面再套一层。
	        - 反作弊快照（Wish.ac.snapshot，每 0.09 秒一次）和位移判定里的 7 个闭包换成
	          Lib.xPos / xCFrame / xCarVel / xMag / xDot / xSub。
	        - 全图扫描队列原来每个实例一张 { inst, suppressed, depth } 小表（一轮几千张，几秒就重建一次）
	          → 改成两根平行数组（实例数组 + 跳过标记数组），depth 这个从没用过的字段一起删掉。
	        - 新增 7 个固定小函数：xVisible / xText / xTextTrans / xDescendants / xMag / xDot / xSub。
	        32. v2.7.0：第五轮优化 —— 穿墙 / 黄线 / 终点高亮 / 标记文字的逐件 pcall 去闭包：
	        - 车穿墙（CarNoClipTick / NoClipFrame）开着时每 0.2 秒把全车零件过一遍、每帧读一次车壳，
	          原来每个零件、每一帧都在现建 pcall 闭包 → 换成 Lib.xCanCollide / xSetCanCollide /
	          xAnchored / xPos / xSetPos / xCarVel / xSetVel / xDescCount / xPCCSignal。
	        - 路线黄线（RouteLineTick）每段 / 每个黄点 / 每次隐藏的 pcall 换成 Lib.xSetSeg / xSetDot / xSetParent；
	          终点高亮标签和怪头上的标记文字换成 Lib.xSetText。
	        - 新增 10 个固定小函数：xSetPos / xSetVel / xCanCollide / xSetCanCollide / xPCCSignal /
	          xSetText / xSetParent / xDescCount / xSetSeg / xSetDot。
	        33. v2.8.0：第六轮优化 —— 第三人称相机每帧的闭包和射线参数对象：
	        - 第三人称（Cam.step → Cam.dirOf）每帧读车速 / 读 CFrame 的两个闭包换成 Lib.xCarVel / xCFrame。
	        - 相机穿墙关着时每帧要打一条射线：原来每帧新建一个 RaycastParams 实例 + 一张过滤表（一秒 60 个对象）
	          → 改成 Cam.raycast 复用同一个射线参数对象和同一张过滤表（每帧只改过滤表的条目再赋回去）。
	          （相机穿墙开着时不打射线，这条路本来就不走。）
	        34. v2.9.0：第七轮优化 —— 物理接管「每帧都在跑」那条路剩下的闭包 / 每帧拼字：
	        - 侧向避障 AD.sideProbe（物理接管每帧打 1~3 条射线）：整段 pcall(function() …) → 固定函数 Lib.xSideProbe。
	        - 正前挡探 AD.frontHit（输入接管用）：闭包 → Lib.xFrontHit。
	        - 转圈 / 车头朝后 / 路底行驶每帧写车壳 CFrame：闭包 → Lib.xSpinCFrame。
	        - 速度上限开着时每帧压速度：闭包 → Lib.xCarVel / Lib.xSetVel。
	        - 飞天每帧 4 个闭包 → Lib.xAnchored / xSetAnchored / xLookCFrame / xSetVel；
	          飞天两句提示 / 诊断字原来每帧拼 2~4 次 string.format → 0.25 秒拼一次。
	        - 定时通关 AD.timedApply 每帧 1 次 string.format → 0.25 秒一次（phase / want / remT / remD 字段照旧每帧更新）。
	        - Round.stateNow / elapsedNow 的闭包 → Lib.xRunState / Lib.xRunElapsed。
	        35. v2.10.0：第八轮优化 —— 漂移每帧空转的大头：
	        - 漂移 Drift.tick 在物理接管下每帧都调，原来不管漂移开关开没开，先把 AD.tuneRig()（闭包）和
	          AD.bendDeg()（新建一张表 + 5 次 roadPoint → pcall）算完才判开关。改成先判开关，关着直接回去。
	        - AD.tuneRig 的闭包 → Lib.xRig；AD.bendDeg 的 { 15, 25, 35, 50, 70 } 表提到 AD.BEND_DS 只建一次。
	        - AD.checkEnd / AD.input / finishSprintStep 每帧各做一次 lower(runState) → refreshCar 里 0.2 秒算一次
	          存 Car.runStateLower，三处直接用（没有缓存时还退回原来写法）。
	        36. v2.11.0：第九轮优化 —— 每帧重复算的一遍路网投影：
	        - AD.step 开头为了喂飞天先调一次 roadProject，接着 AD.physics / AD.input → AD.locate 又调一次
	          （同一位置、同一帧算两遍，每次都是一次 pcall 进游戏 RoadPath.project）→ 把算好的值一路传下去
	          （没算到就传 nil，locate 照旧自己重算，行为和原来一样）。
	        - TickScan 没开扫描时每 0.4 秒新建 4 张空表（monsters / hazards / suspects / suspectTop）
	          → 已经是空表就接着用。
	        37. v2.12.0：第十轮优化 —— 默认开着的扫描（ESP 默认是开的）里两处每个实例都要付的代价：
	        - attrHit：绝大多数零件一个属性都没有，原来照样建 parts 表、拼接、转小写、过两遍词表
	          → 属性表是空表（next(a) == nil）直接回头。
	        - scanEntities 的 inRuns：原来每个实例最多往上爬 6 层、每层一次 pcall 找名叫 Runs 的祖辈
	          → Workspace 下直接有 Runs 文件夹时，用 IsDescendantOf 一次判掉（没有 Runs 才退回原来往上爬）。
	        38. v2.13.0：第十一轮复查 —— 通读了一遍热路径，挑出 4 处小优化（不改功能，行为和上一版一致）：
	        - Wish.ac.tick 里的 recentAnchor 闭包每 0.09 秒新建一次 → 提成固定函数 Wish.ac.findAnchorWrite；
	        - 同函数「刚写的位置被校正」那处 pcall 闭包 → 换 pcall(Lib.xSub) + pcall(Lib.xMag) 两个固定函数；
	        - Cam.step 每帧都写一次 CameraType = Scriptable → 先读一下，已经是 Scriptable 就不再写；
	        - AD.speedPlan 弯道检测里「16 + 20」和下一项「36」是同一个路点，每帧多打 1 次 roadPoint
	          → 相邻视距共用刚算的点（每帧 14 次 → 13 次）。
	        39. v2.14.0：第十二轮优化 —— 开着「去雾提亮」时每帧都在建的 pcall 闭包（最费的一处）：
	        - 去雾的保活原来每条属性读 / 写都 pcall(function() … end)：盯一口气每帧调 fix（7 个属性）、
	          心跳再调一次 fix、每 6 帧 fixAtmo + fixCc，一秒建近千个闭包 → 新增固定函数
	        Lib.xIndex / Lib.xSetIndex 按名字读 / 写属性，去雾模块（fix / set / fixAtmo / fixCc / saveAtmo /
	        ensureCc / findAtmo / ensureExtras / 关掉时还原）里的闭包全换成固定函数或固定表函数。
	        - 左下角进度悬浮窗 HudProgUpdate 每 0.2 秒更新文字时原来也新建闭包 → 换 pcall(Lib.xSetText, …)。
	        40. v2.15.0：第十三轮优化 —— 剩下几处「每帧 / 每半秒白算」的字与小闭包：
	        - 输入接管（AD.input）的状态文案原来每帧 string.format 一次（一秒 60 次）→ 改成和物理接管一样
	          0.25 秒一次，数值字段照样每帧更新；
	        - 边跑边转 / 车头朝后（Sp.tick）开着时那句「转着，N 度/秒（已转 N 圈）」原来每帧 format 一次
	          → 0.25 秒一次（Sp.restore 里清掉计时，下次进来立刻刷新）；
	        - listenerQuiet（冲线滑行时每帧调）整段包在 pcall(function() … end) 里 → 提到固定函数 Lib.xListenerQuietBody；
	        - BoostApply（加力 / 调校开着时每 0.4 秒调）3 处 pcall 闭包 → Lib.xRig / Lib.xSetIndex 固定函数；
	        - Diag.tick（每 0.25 秒）每次都新建一张 18 项的键名表 → 提到常量 Diag.SNAP_KEYS。
	        41. v2.16.0：第十四轮复查 —— 自动开车 / 自动冲线每帧重复的一遍路网投影 + 冲线滑行每帧的字和闭包：
	        - DriveTick 里这一帧车在哪（roadProject）只算一遍：自动冲线（finishSprintStep）和自动开车（AD.step）
	          原来各调一次 → 算好后传给两边（没传或不是数就照旧各算各的）；
	        - finishSprintStep 两句提示字（「等离终点 ≤ N 米」「冲线中：…」）原来每帧 string.format 一次
	          → 0.25 秒一次（f.rem / f.speed 等字段照旧每帧更新；开始滑行 / 停下会清计时，马上刷新）；
	        - finishSprintStep 每帧那条贴地向下射线：pcall 闭包 + 每帧新建的过滤表
	          → 固定函数 Lib.xSprintFloorHit + 复用过滤表 R.sprintFilter；
	        - 射线过滤表 R.extras()（物理接管侧向避障 / 输入接管正前探测每帧都调）原来每次新建一张表
	          → 改成复用同一张表 R.extrasBuf，填完把多的尾巴清掉；
	        - findChild（冲线听令减速那条路每帧调）pcall 闭包 → pcall(Lib.xFindChild, …)；
	        - 扫描 / 判怪按距离排序的 4 处 table.sort 比较器闭包 → 共用固定函数 Lib.byDist；
	        - 界面刷新 UI.safeRefresh / refresh 每次新建 1~2 个 pcall 闭包 → pcall(builder) + pcall(Lib.xSetDesc, …)；
	        - buildHudText 的 collectgarbage pcall 闭包 → pcall(collectgarbage, "count")；
	          FinishMarkTick 每拍调两次 fmtMeters → 调一次两处用。
	        42. v2.17.0：第十五轮复查 —— 后台循环 / 界面循环 / 预装循环里每拍新建的闭包，加自动开车摆正 / 卡住那几处：
	        - TickLoop 每 0.2 秒把整个循环体包在 pcall(function() … end) 里（每拍新建 1 个闭包）
	          → 提到固定函数 Lib.xTickBody(tickN)；
	        - uiLoop 每 0.5 秒同样包一层 → 提到固定函数 UI.step(n)；预装状态字每 2 秒那处
	          pcall(function() refs.para:SetDesc(def.status() or "") end) → pcall(def.status) + pcall(Lib.xSetDesc, …)；
	        - PreTick 窗板 / 后座 / 音乐盒三处 pcall(function() … end) → 固定函数 Pre.stepShutter / Pre.stepBack / Pre.stepMusicbox；
	        - AD.physics 摆正、卡住推一把两处 CFrame 闭包 → 现成的 Lib.xSpinCFrame；
	          AD.input / AD.physics 调 CarController.reset() 两处闭包 → Lib.xCctReset；
	          冲线滑行「坐回驾驶座」闭包 → Lib.xSeatFix；
	        - tickDyn 关着时每 0.4 秒新建的 dynSeen / suspects / suspectTop 三张空表 → 已经是空表就接着用（照 2.11.0 怪 / 路障那套）；
	        - Under.tick 没在路底下时每帧拼一遍 whyKey 字符串 → 改成比两个字段，变了才拼。
	        43. v2.18.0：第十六轮复查 —— 扫描 / 标记这一路每 0.4 秒重复算的字（全图扫描 + 动态追踪 + 标记文字 + 终点标签）：
	        - classifyName 每个实例都要 lower 一次 + 过两遍词表（30 来个 string.find），同名实例成千上万
	          → 新增 Lib.xNameMemo：名字 → 小写 + 认怪 / 认路障结果按名字记下来（最多 4096 个，满了整张清掉）；
	          scanEntities 的「跳过容器」判定、tickDyn 的跳过判定都用备忘里的小写名，不再每实例 lower 一次；
	        - tickDyn 里 Model 的 underRuns(inst) 每轮爬两遍 6 层父级（上面判跳过一遍、topAll 里又一遍）
	          → 算一次存下来两处用；
	        - syncMarks 每 0.4 秒把最多 28 个怪 / 路障标签的 TextLabel.Text 重写一遍（文字没变也写）
	          → 挂在标记上的 m.txt 一样就跳过；
	        - FinishMarkTick「终点 · 还有 N 米」每 0.2 秒重拼、重写标签 → 米数没变（停着 / 没开）就不动。
	        44. v2.19.0：第十七轮复查 —— 自动开车每帧重读的车壳属性 / 第三人称停车时每帧重算的路向 / 反作弊快照每 0.09 秒新建的表 / 左下角悬浮窗空转：
	        - AD.step 每帧读的 CFrame / Position / 速度，AD.physics / AD.input / AD.locate 又各读一遍
	          （一帧读 2 次 CFrame、2 次 Position、3 次 AssemblyLinearVelocity）→ 往下传 cf / pos / v0，
	          AD.locate 接 posIn / vIn，一帧只读 1 次 CFrame + 1 次 Position + 2 次速度（AD.step 的 pos 也改 cf.Position）；
	        - Cam.dirOf（第三人称，每帧渲染）车速 <5 时每帧 roadPoint(Road.s) → 按 Road.s 备忘方向，同一个 s 直接拿；
	        - Wish.ac.snapshot 每 0.09 秒新建一张快照表 + 一张 feats 表（一秒 22 张）→ 两张表轮换复用
	          （Wish.ac.snapshot() 不传参照旧给新表，测试 / 别处调用不受影响）；
	        - HudProgUpdate 每 0.2 秒都 string.format 拼「进度: x% | 速度: y」→ 主状态 / 进度 / 速度都没变就直接返回。
	        45. v2.20.0：第十八轮复查 —— 读车每 0.2 秒重复调的一遍 state / 换图后第三人称路向备忘的失效 / 撞碎空表的复用 / 诊断快照表：
	        - refreshCar 每 0.2 秒调 cct.state() 两遍（getChassis 里一遍判车壳、refreshCar 再一遍判主驾 / 副驾）
	          → getChassis 顺手把那份 state 当第二个返回值带回来，refreshCar 直接用（少调一遍 CarController.state）；
	        - Cam.dirOf 的「路的方向」备忘（v2.19.0）换图后没失效：同 s 的话会用旧图的方向
	          → bindGame 开头把 Road.ok 置 false 时一起清 Cam.roadDir / Cam.roadDirS（这是修一个真的隐患）；
	        - SmashTick 没在撞的时候每 0.2 秒 s.targets = {} 新建一张空表 → 已经是空表就接着用；
	        - Diag.tick 每 0.25 秒新建一张 19 项的快照表 → 两张表轮换复用（没车时把「锚定」那项显式清 nil，免得留旧值）。

			        46. v2.21.0：第十九轮复查 —— 卡住判定每帧多调一次的 tuneRig / 车穿墙每 0.2 秒重拼的提示串 / 剩下 4 处 pcall 闭包：
		        - AD.input 的卡住判定每帧都调一次 AD.tuneRig()（一下 pcall(CarController.rig) + 取出来的表），
		          refreshCar 每 0.2 秒早把 Tune 记在 Car.tune 里 → 直接用 Car.tune；还没记过（Car.rig == nil）才回落 tuneRig；
		        - CarNoClipTick 每 0.2 秒都 string.format 一次「关了 N 个零件碰撞 · 重贴 N 次 …」→ 5 个数字都没变就不重新拼；
		        - Under.liftBack 里「读位置 / 摆回路面清速度」两处 pcall 闭包 → 用现成的 Lib.xPos + 新加固定函数 Lib.xLiftBack；
		        - DriveResetCar / EndResetCarOnce 里两处 pcall(function() reset() end) 闭包 → 用现成的固定函数 Lib.xCctReset
		          （pcall(function 计数 171 → 167）。

		        47. v2.22.0：第二十轮复查 —— 两处真修复 + 漂移 / 去雾提示串的缓存：
		        - （修）refreshCar 里没拿到 rig（没 CarController / rig() 失败）时只清了 Car.tune，Car.rig 还留着上一次的旧表
		          → 和 Car.tune 一起清掉（2.21.0 的回落判断要靠它，留着旧值会误判「已经读过 rig 了」）；
		        - （修）2.21.0 车穿墙提示串缓存漏：提示串被别处改过（关掉 / 这会儿没找到车）后，回来数字碰巧没变就不重拼，
		          界面一直停在那句 → 别处写提示串的地方把缓存作废（NoClip.msgOk = false），主循环见 msgOk ~= true 就重拼；
		        - 漂移 Drift.tick 的 Wish.drift.msg 每帧都 string.format 一次（漂移开着时一秒 60 次）→ 0.25 秒一次；
		        - 去雾 FogTick 的 Fog.msg 每 0.2 秒 string.format 一次 → 5 个计数都没变就不重拼
		          （同样带 msgOk：FogApply 改过提示串后一定会重拼）。

		        48. v2.23.0：第二十一轮复查 —— 一处真修复 + 三处复用 / 去闭包：
		        - （修）Under.tick 的「没在车上」那条分支直接盖掉了 Wish.under.msg，却没清文案缓存（msgDepth / msgWhy / msgMode / msgRun）
		          → 车回来以后数字碰巧没变就不重拼，界面一直停在「没在车上，等坐上车再翻到路底」；这条分支现在把 4 个缓存一起清；
		        - 反作弊观察 Wish.ac.recent 每 0.09 秒新建一张表 → 复用 a.recentBuf（主循环 / fire 都是用完就丢，不留着）；
		        - BoostApply（加力 / 调校开着时每 0.4 秒调一次）每次都 deepCopy 一遍整张 Tune → 倍率 / 加力都没变就复用上次那份副本
		          （rg.Tune 被游戏换掉 / 换车时会重抄底子并作废副本）；关掉时副本也清掉；
		        - roadSignature 的 5 处 pcall 闭包 → 用现成的 Lib.xFindChild / xChildren / xPos；Cam.step 第一次读原 CameraType 的
		          pcall 闭包 → 新加固定函数 Lib.xCamType（pcall(function 计数 167 → 161）。

		        49. v2.24.0：第二十二轮复查 —— 一处真修复 + 飞天还原去闭包 + 诊断「撞碎」串 / 标记清理表的复用：
		        - （修）关掉 / 复位后，文案的 0.25 秒节流计时（msgAt）没清：飞天还原、漂移复位、定时通关关掉、停止自动开车、全部停下
		          之后再马上打开，头 0.25 秒界面还停在「关着」→ 这些地方把计时一起清掉（Fly.msgAt / Wish.drift.msgAt / Wish.timed.msgAt / Wish.input.msgAt / Wish.finish.msgAt）；
		        - Fly.restore 里两处 pcall 闭包（还原 Anchored / 读回 Anchored）→ 用现成的固定函数 Lib.xSetAnchored / Lib.xAnchored
		          （pcall(function 计数 161 → 159）；
		        - Diag.tick 每 0.25 秒把「撞碎」那格的 3 个值拼成字符串 → 值没变就复用上次拼好的串（Diag.smashTxt）；
		        - syncMarks 每 0.4 秒扫描新建一张 alive 表 → 复用 Esp.alive（进循环前清空）；
		        - Fly / Drift 两张内部表从 local 改成全局（跟 Sp / Cam / Under 一样），syncMarks 挂到 Esp 上（Esp.syncMarks）——只为 mock 测试能直接查状态，功能不变。

		        50. v2.25.0：第二十三轮复查 —— 漂移每帧多调的一遍 rig / 冲线每帧查两遍的 Listener 模块 / 预装检测每秒 10 个 pcall 闭包 / 撞碎「目标还在不在」的闭包：
		        - 漂移 Drift.tick 每帧都调 AD.tuneRig()（一次 pcall(CarController.rig)）→ refreshCar 每 0.2 秒早把 Tune 记在 Car.tune 里
		          → 先用 Car.tune，还没读过（Car.rig == nil）才回落（跟 v2.21.0 AD.input 卡住判定同一套写法）；
		        - 冲线滑行时 finishSprintStep 每帧调 listenerQuiet() → 每帧 2 次 FindFirstChild + 1 次 pcall(require)
		          → 找到的 Listener 模块和 require 结果记在 Lib.lqMod / Lib.lqCfg / Lib.lqShared（G.Shared 没换、模块还在就直接用），Quiet / Maps 照旧每次现读；
		        - PreProbe 每 1 秒给每个预装项（10 个）各现建一个 pcall 闭包 + 一个 matchWord 闭包
		          → 提成固定函数 Pre.probeOne(d, labels, buttons)，改成 pcall(Pre.probeOne, d, labels, buttons)；
		        - 一键撞碎 SmashTick 每拍「目标还在不在」的 pcall 闭包 → 新固定函数 Lib.xAliveIn(inst, anc)
		          （用 Lib.xIsDesc 判断挂着的祖先，pcall(function 计数 159 → 157）。

		        51. v2.26.0：第二十四轮复查 —— 一处真 bug（后座怪那行判断永远走兜底串）+ 用 luac 字节码把全文件的全局变量读写扫了一遍 / 去 2 处现建的 pcall 闭包 / 诊断每拍 6 次 tostring：
		        - 后座怪 backProto 里 def.ui = ok and … 的 ok 是个不存在的全局变量（字节码里读 _ENV "ok" 但全文件没有一处给它赋值）
		          → 永远显示兜底那句「手电在照」；改成 okAim and aim，FlashAim 真发出去时界面才显示「Flashlight + FlashAim 照着」；
		        - 撞碎扫描 nameHit 里 CollectionService:GetTags 的 pcall 闭包（每个候选实例都建一个）→ 直接用现成的固定函数 pcall(Lib.xTags, inst)；
		        - 第三人称解绑 Cam.unbindInput 里每个连接一个 pcall 闭包 → 新增固定函数 Lib.xConnClose(c)（新式 Disconnect / 旧式 disconnect 都认），改成 pcall(Lib.xConnClose, c)；
		        - 诊断 Diag.tick 每 0.25 秒：「锚定 / 漂移状态 / 漂移手刹」3 个布尔 tostring → 直接用 "true"/"false" 常量串；
		          「开局状态」本来就是字符串（全文件只赋 tostring 过的值）不再 tostring；「穿墙重贴 / 飞天拉回」两个计数没变就复用上次的串（跟「撞碎」一个做法）；
		        - ESP 扫描 scanEntities、动态追踪 tickDyn.walk 每看一个实例读一次 Workspace.CurrentCamera 属性 → 提到循环外面用局部变量比（pcall(function 计数 157 → 155）。

		        52. v2.27.0：第二十五轮复查 —— 预装功能那一块（part3b）里每次调用都现建的 pcall 闭包全清掉：
		        - 预装功能每 0.2 秒（PreTick）只要开着就会调：findRemote / fireRemote / preOwnRun / preAttr /
		          releasePre / clickSignal，再加上后座怪 / 音乐盒 / 门怪 的回调，每处都是 pcall(function … end) 现建闭包：
		        - 新增固定函数 Lib.xGetAttr / Lib.xFireServer / Lib.xFire / Lib.xFiresignal / Lib.xBackAim，
		          照原样用 pcall(Lib.x…, …) 调（出错照样被 pcall 接住，判断逻辑 / 文案一字没改）；
		        - findRemote → pcall(Lib.xFindChild, ReplicatedStorage, name)；preOwnRun → 两次 pcall(Lib.xFindChild, …)；
		          preAttr → pcall(Lib.xGetAttr, inst, name)；fireRemote 不再建 { … } + table.unpack，直接 pcall(Lib.xFireServer, r, …)；
		        - clickSignal 的两个闭包 → pcall(Lib.xFiresignal, btn) + pcall(Lib.xFindChild, btn, "Activated") + pcall(Lib.xFire, act)；
		        - 后座怪 backProto 的算角度 / 发 FlashAim / 发 Flashlight(true)(false) 3 个闭包 → Lib.xBackAim / Lib.xFireServer；
		        - releasePre 的 4 个闭包 → 一个 preFireOff(name) 固定函数 + pcall(preFireOff, "Crank" / "Flashlight" / "MusicWind" / "DoorHold")；
		        - 音乐盒 / 门怪 task.delay 里的闭包 → 固定函数 musicboxRelease / crawlerSendKey / crawlerRecheck，用 task.delay(t, fn, 参数…) 传参；
		        - 测试用：Lib.xClickSignal / Lib.xMusicboxRelease / Lib.xCrawlerSendKey / Lib.xCrawlerRecheck 挂一下，功能不变（pcall(function 计数 155 → 140）。


		        53. v2.28.0：第二十六轮复查 —— 把剩下「每拍 / 每次触发还现建 pcall 闭包」的 7 处清掉（撞碎每拍 4 个、油门钩子 3 个、描边刷新、清标记、穿墙断信号、贴地射线、收尾断信号）：
		        - 一键撞碎 SmashTick（撞的时候每 0.2 秒一拍）里 probeWait 量距离 / push 算方向和转向 / 写输入油门方向 / 写速度推 4 个闭包
		          → 固定函数 Lib.xSmashDist / Lib.xSmashAim / Lib.xSmashVel + Lib.xSetIndex（算式和原来一模一样）；
		        - InputHookApply（每 0.2 秒被调一次）里装 / 卸 CarInput.Read 钩子的 3 个闭包 → pcall(Lib.xSetIndex, cin, "Read", …)；
		        - EspRefreshOutline 每个标记一个闭包 → pcall(Lib.xSetIndex, m.hl, "OutlineTransparency", a)；
		        - killMark 销毁 Highlight / BillboardGui 的 2 个闭包 → 新固定函数 Lib.xDestroy(inst)；
		        - Nc.disconnectSigs 每个连接一个闭包 → pcall(Lib.xDisconnect, c)；
		        - Nc.groundY 兜底射线闭包 → Nc.noClipRay(pos) 固定函数；
		        - cleanup 收尾断 SIGNALS 的闭包 → pcall(Lib.xDisconnect, SIGNALS[i])（pcall(function 计数 140 → 127）。


		        54. v2.29.0：第二十七轮复查 —— 把「后台循环里出错被悄悄吞掉、诊断页却看不到」的漏洞补上：
		        - 后台 0.2 秒循环 Lib.xTickBody 里 10 个步骤原来是光秃秃的 pcall(PreTick) / pcall(WishTick) / …
		          （返回值没接）：哪一步真出错，pcall 直接把错吞了，「最近错误 / 诊断」里一条都没有，
		          只有整段循环崩掉才记成「后台循环」。现在每步都接返回值，出错走 Diag.err 记下来：
		          预装循环 / 预装探测 / 撞碎与卡怪循环 / 终点高亮 / 路线黄线 / 去雾保活 / 车穿墙 /
		          自动再开 / 进度悬浮窗 / 油门钩子（新增固定函数 Lib.xStepErr(name, ok, err)）；
		        - DriveTick 里唯一没包 pcall 的 AD.checkEnd()（到终点判定）是裸调的：它一报错，
		          整个 Heartbeat 回调就当帧报错刷屏，也记不进「最近错误」→ 改成 pcall(AD.checkEnd) 记「终点判定」；
		          到终点那下 AD.lightStop() 同样包上 pcall 记「到终点收尾」；
		        - 界面循环 UI.step 里 pcall(BuildPreUI) 的返回值也没接（预装界面重建失败看不到）→ 记「预装界面」。
		        - 行为一个字没改：这些地方成功时走的路径和上一版完全一样，只是失败时不再静默。


		        55. v2.30.0：第二十八轮复查 —— 修一个存档漏项 + 扫屏（scanGui）一趟合并、父级只读一次：
		        - （修）CFG_SAVE 里漏了 stopAtEnd（「到终点自动停」这个开关）：界面上有开关、存的时候也写进了
		          存档 JSON（cfg 整张表都存），但读档只认 CFG_SAVE 里的键 → 你关掉「到终点自动停」、保存、
		          下次重开又变回默认的「开」。现在 CFG_SAVE 补上 stopAtEnd = "bool"（它不在强制关名单里，
		          存什么读什么；autoDrive / finishMark 等照旧）；
		        - 扫屏 guiShown（看不看得见）+ guiOwn（是不是自己的界面）原来各往上爬一遍父级：每层各 1 次
		          Visible + 1 次 ClassName 的 pcall，一个文字元素一趟 ~20 次 pcall；几百个文字共享同一串父级，
		          同一层的 ClassName / Visible 被重复读几百遍 → 合成一趟 guiFlags：一趟走完，两层判定一起出；
		          父级的 ClassName / Visible 记在两张「这一趟扫屏」的备忘表（GuiCache.clsMemo / visMemo，同一个
		          父级只读一次，扫完清空不留实例引用，下次扫屏重新用）；
		        - scanGuiOne 改成 pcall(scanGuiOne, d, clsMemo, visMemo)（参数传进去，不多建闭包）；
		          判定结果跟原来逐条一样（隐藏 / 全透明 / WindUI 自己的界面照样不算，BillboardGui 照旧收）。

		        56. v2.31.0：第二十九轮复查 —— 悬浮窗被清掉后自愈 + 最后 4 处 :Destroy() 闭包清掉 + DriveStopAll 去掉一次重复调用 + 扫屏再省两次 pcall：
		        - （修）左下角进度悬浮窗（hudProg）：HudProgUpdate 只看「HudProg.gui 在不在」，不看它还挂在不在树上 ——
		          要是游戏把 PlayerGui 清了 / 把这个 ScreenGui 删了，HudProg.gui 还留着旧引用，就再也不会重建，
		          还每 0.2 秒往一个死 label 里写；现在开头先看 HudProg.gui and not HudProg.gui.Parent → 清掉重来
		          （跟着 Cfg.hudProg 下一拍自动重建）；
		        - 最后 4 处「全都是 :Destroy()」的 pcall 闭包（HudProgDestroy / 关去雾时的 Fog.cc / 终点高亮 finishMarkDestroy /
		          路线黄线 routeLineDestroy）→ 用 2.28.0 就有的固定函数 pcall(Lib.xDestroy, 实例)（判空写法照旧；
		          pcall(function 计数 127 → 123）；
		        - DriveStopAll 里 pcall(InputHookApply) 写了两遍（PreStopAll 前后各一次）—— 前一次必然被
		          后一次（PreStopAll 之后 Pre.needHook=false）覆盖 → 删掉前一次，只留最后那一次；
		        - 扫屏 scanGuiOne：className(d)（自己里面还套一层 pcall）和 textOf(d) 直接换成读 d.ClassName /
		          d.Text —— 走到这里的一定是 Instance，两个属性一定在（TextBox / TextLabel / TextButton 都有 Text），
		          guiClsMemo 里的 className(x) 也换成 x.ClassName；每个后代省 1 次 pcall、每个文字元素再省 1 次。

		        57. v2.32.0：第三十轮复查 —— 扫屏先按 ClassName 滤一遍（不是文字 / 按钮 / 广告牌的直接不进 pcall）+ PreProbe 删掉一段每秒白跑的死循环：
		        - 扫屏 scanGui：原来对 PlayerGui 的每个后代（Frame / Folder / ImageLabel / ScrollingFrame… 全都算）
		          都套一层 pcall(scanGuiOne, d, ...) —— 一层几百个实例几百次 pcall，其实只有 5 种类型有活干。
		          现在改用固定函数 Lib.xScanGuiList：先读 d.ClassName（2.31.0 起已经直读），不是
		          TextLabel / TextButton / TextBox / ImageButton / BillboardGui 的直接跳过，是才调 scanGuiOne；
		          整趟外面包一层 pcall 兜底（真出意外只丢这一趟，不炸调用方）；判定结果跟原来逐条一样；
		        - （优化）PreProbe 里那段死代码删掉：每秒都把屏幕上的每串文字 × 40 来个关键词跑一遍 string.find，
		          只为算一个 local scanned，算完没人用（真正判断「这页面有没有这些词」是下面 Pre.probeOne 按项
		          自己去对的，不靠它）；只给这段死循环用的词表 PRE_FOUND_SET 一起删掉。

		        58. v2.33.0：第三十一轮复查 —— 修「座位名带字母 c 就判成副驾」的模式匹配 bug + 其余字面查找全改成普通查找：
		        - （修）refreshCar 里判副驾写的是 sn:find("co-") —— 没写 plain 参数，Lua 把 "co-" 当模式
		          （= 字母 c 后面跟 0 个或多个 o）→ 座位名里只要有字母 c（比如 CarSeat / CockpitSeat）就命中，
		          被当成「副驾」；真副驾名 Co-DriverSeat 碰巧也中所以一直没人发现。现在改成 sn:find("co-", 1, true)
		          （按普通子串找），passenger / right / driver / left / seat 几条也一起加 plain；
		          只影响「诊断 → 座位」那一行显示，不影响开车；
		        - （优化）剩下几处不带 plain 的字面 find（转弯提示 left/right/sharp/hard/medium/mid、
		          重试按钮 retry/restart/again、开门按钮 door/slam、终点判定 finish）全部改成普通查找
		          （字面串本身不含模式特殊字符，结果一样；普通查找不走模式匹配，略快一点）。

		        59. v2.34.0：第三十二轮复查 —— 全图扫描循环把热变量提到 local + 时间预算每 8 个实例看一次钟：
		        - 全图扫描 scanEntities 每看一个实例要读 4 次 Esp.scanIdx、1 次 #queue、写 1 次 Esp.scanIdx
		          （一轮最多 4000 / 全图 20000 个实例）；现在 index 和队列长度 qLen 放 local，队列追加子级时
		          同步改 qLen，扫完一次写回 Esp.scanIdx（循环外判定 done 也用 qLen）；
		        - 时间预算原来是每个实例调一次 now()（os.clock）—— 一轮 4000 次；现在每 8 个实例看一次钟，
		          最坏多跑 7 个实例（不到 1 毫秒）就停，结果不变。

		        60. v2.35.0：第三十三轮复查 —— 去雾保活每帧的逐属性读取合成一次（7 + 4 + 3 次 pcall → 3 次）：
		        - 去雾开着时去雾保活每帧跑好几趟（渲染步 + PreRender + 心跳兜底）：Fg.fix 原来是每个属性一次
		          pcall(Lib.xIndex, Lighting, 属性)（7 次）、Fg.fixAtmo 4 次、Fg.fixCc 3 次 → 一趟 14 次 pcall；
		        - 现在新增固定函数 Lib.xFogRead / Lib.xAtmoRead / Lib.xCcState：一次把 7 / 4 / 3 个属性读回来
		          （外层还是包一层 pcall），Fg.fix 7 次 pcall 变 1 次、fixAtmo 4 → 1、fixCc 3 → 1；
		          哪里读不到（pcall 失败）照旧退回原来一条一条读的写法，行为跟原来一样。
		        61. v2.36.0：第三十四轮复查 —— 扫描时「是不是 Runs 里的」不再每个实例 pcall 一次：
		        - scanEntities 每看一个实例都要 pcall(Lib.xIsDesc, inst, runsFolder) 判「在不在 Workspace.Runs 里」
		          （一轮最多几千个实例 = 几千次 pcall）；现在队列加第三根平行数组 Esp.scanInRuns，
		          「在不在 Runs 里」入队时跟着父级带下来（碰到 Runs 文件夹本身 → 它的孩子起都是 true），循环里直接读标记；
		          Workspace 下没有 Runs 文件夹时照旧走原来爬父级那套 inRuns。
		        62. v2.37.0：第三十五轮复查 —— 扫描 / 猜怪每轮现建的 8 个闭包 → 固定函数：
		        - scanEntities 每次调用都现建 5 个闭包（isOwnCar / isPlayerChar / inRuns / isSelfRunFolder / classify），
		          tickDyn 每次调用又现建 3 个（isOwnCar / underRuns / isSelfRunFolder）——每 0.4 秒一轮就是 8 个；
		        - 现在全挂成固定函数：Lib.xScanOwnCar / xScanChar / xScanUnderRuns / xScanInRuns / xScanSelfRun / xScanClassify
		          （上下文 chassisParent / chr / uidStr / runsFolder 当参数传），两个函数里照旧调，行为一个字没改。
		        63. v2.38.0：第三十六轮复查 —— 扫描 / 猜怪的类型判断按类名查表 + 删掉没用上的死代码：
		        - 扫描 / 猜怪每看一个实例都要判 isInst / isA（Terrain、Folder、Model、BasePart…），每次一个 pcall(Lib.xIsA)，
		          一个实例 5～8 次；现在每个实例只 pcall(Lib.xClassName) 读一次类名（顺手当「是不是有效实例」用），
		          类型判断走 isAMemo：类继承是固定的，同一个类名问同一个父类只 pcall 一次记在 CLASS_ISA 里，之后查表；
		          hasHumanoid / instPos / Lib.xScanClassify 多接一个可选 cls（不传退回原来的 isA 写法）；
		          tickDyn 里「是不是自己角色」那两段判断合并成 Lib.xScanChar 一次；topAll 的 cls 直接用读到的类名。
		        - 删掉没用上的死代码：round / vlen / stuckFolder 三个没被调用的 local 函数、C_GREY / C_GOLD 两个没用上的颜色、
		          PLACE_ID / UNIVERSE_ID 两个没用上的 local、UI 里没用上的 secLine 变量、roadPoint 返回值里没用上的 fy0（改 _）、
		          Lib 上 5 个没人引用的导出（preItems / preById / preStopAll / preProbe / preTick）。
		        64. v2.39.0：第三十七轮复查 —— 清掉一批只写不读的字段 / 没用上的导出和死函数：
		        - 全文件按「只赋值、从来没人读」（代码 + mock 测试都算）扫了一遍，删掉这些没人读的写入：
		          Diag.roadExtra / Diag.chassisRows / Diag.report（roadExtra 那个 extra 表本来就是空的）、Pre.built、
		          Pre.add（从没被调用的注册函数，Pre 项是 addPre 直接塞进 Pre.items 的）、def.detectedAt、
		          NoClip.lastGroundY、Drive.endSeen / Drive.oneKeyMsg / Drive.inputLook / Drive.inputSide、
		          Wish.finish 的 on / listenCap / errs / lastErr / ends（冲线里出错照旧被 pcall 吞掉，不再记没人看的计数）、
		          Road.px / Road.py / Road.pz / Road.sigAt / Car.vel、Lib.notify / Lib.roadProject / Lib.shortNames、
		          Lib.RIDE_H / Lib.GRIP_ACCEL / Lib.DECEL / Lib.HORIZONS、Wish.scan.passed / full / partial / suspects / scannedAt、
		          Esp.scanPartial、Wish.routeLine.segN / dotN、Wish.under.depth、Wish.anti.hooks / lowProfile、
		          Wish.noTrig.countParts / countPrompts / near / names、Wish.input.vm、G.probedAt / G.remotesAt、
		          d.button、snap.present、a.suspectsAt、Wish.cfg.hasFs、def.lastHold、Wish.fly.lastNow、Wish.drift.lastTrigger；
		          这些字段在各自初始表里的默认值（Car.vel / inputSide、Drive.inputLook、under.depth、fly.lastNow、
		          drift.lastTrigger、scan.passed / full / partial / suspects / scannedAt、noTrig 四个、cfg.hasFs、
		          a.suspectsAt、G.probedAt / remotesAt、routeLine.segN / dotN、input.vm、Diag.report、Road.px / py / pz）
		          也一并删了。界面刷新缓存 UI.lastDiag 原来预置的空串没用了（第一次刷新就会按 key 写进去），去掉。
		        - 行为一个字没改：删的全是没人读的赋值；roadPoint(Road.len) 用不到的返回值照旧用 _ 接。
		        65. v2.40.0：第三十八轮复查 —— 把停用功能的旧代码和初始表里没人读的字段清到底：
		        - 删掉停用功能的旧 tick：卡怪的 stuckTick，以及只被它用的 stuckParts / ownRunsFolder / collectWatched；
		          不触发的 noTrigTick（WishTick 从 v1.9.7 / v1.4 起本来就没调它们）。StuckMonApply / StuckLockStep / NoTrigApply
		          留着，兼容旧配置和急停还原；卡怪状态表删掉 saved / cages / folder / pinnedSuspect / lastAt / runnerNames /
		          runnerS / runnerTries / runNote / attackNote，stuckReleaseAll 只清 lockCF / watched / pinned / reapply；
		          射线排除那段永远为空的 Wish.stuck.folder 也删了（pcall(function 计数 121 → 96）。
		        - 清掉各状态表初始化里从来没人读的字段：Car.rigState、Diag.preRows、Drive.lastKick / gasReady / inputAng /
		          lastEndAt / lastSteerOut / inputCurv、Esp.lastAttach / scanAt、Wish.spin 的 saved / savedN / center / changed /
		          skipped / autoOff / lastAt / anomaly / motorN / weldN / wcN / cfN / err、Wish.cam.bound / err、Wish.fly.drops /
		          lastWrite、Wish.smash.savedS、Wish.routeLine.pool、Wish.timed.target（连带 td.target = target 的写入）、
		          Wish.finish.cap、Wish.noTrig.lastAt、Wish.input.writes / writeErr（连带写入）、Wish.ac.lastAt / suspects（连带写入）、
		          Sp.car。
		        - collectClues 只留有人读的 cls / methods / prompt，删掉没人读的 childN / attrs / detector / remote
		          （顺带省掉每次探测里那次 GetDescendants 和 GetAttributes 统计）；UI 里没人引用的 UI.ddTune 赋值去掉
		          （Dropdown 照旧建出来）；GuiCache.texts 是测试在用的别名，保留。
		        66. v2.41.0：第三十九轮复查 —— 把不触发功能的最后一点残留和最后几个没人用的东西清掉：
		        - 删掉不触发功能的残尾：Wish.noTrig 表、noTrigRestoreAll、NoTrigApply，以及 DriveStopAll 里调 NoTrigApply 的那 3 行
		          （v1.4 停用、上一轮删掉旧 tick 后 savedParts / savedPrompts 再也没人写，每次急停都是空转；msg 也没人读）；
		          Cfg.noTrigger 配置字段照旧保留，兼容旧配置。
		        - 删掉没人用的 ConfigMarkDirty（只声明 + 赋值，从没被调用）。
		        - 删掉最后 2 个没人读的初始字段：NoClip.lastAt、Pre.detected。
		        - WishTick 上方注释同步成「撞碎推进 / 自动撞碎看一眼」；pcall(function 计数 96 → 94。
		        67. v2.42.0：第四十轮复查 —— 把停用卡怪功能最后留着的兼容代码也删干净：
		        - 删掉 v1.9.7 停用后只剩空壳的 StuckLockStep（DnsStuckLock 这个 RenderStep 的回调）、StuckMonApply（开关函数）和只被它调用的 stuckReleaseAll；
		          生产代码没人调它们，留着只会多 4 个 pcall 闭包和一张永远空的锁表，急停也不会再碰；
		        - 删掉只给 StuckMonApply 用的 Wish.stuck.lockOn 字段；
		        - Wish.stuck 状态表照旧保留（诊断面板和旧测试还在读），只是不再有东西改它。
		        68. v2.43.0：第四十一轮复查 —— 把最后两个只写不读的字段和几处过时注释清掉：
		        - 删掉只写不读的 HudProg.on（进度窗看的是 HudProg.gui 在不在）和 Sp.lastAt（转圈状态里只赋值没人读）；
		        - 顺手改掉几处过时注释：3.3 / 3.4 卡怪 / 不触发旧标题行、part3c 的「卡怪 / 不触发」、WishTick 上方注释、预装项数 9 → 10（v1.9 加了 crawler）；
		        - Lib.guiScan / Lib.xScanInRuns 现在只有测试在调，留着当测试入口，不动。
		        69. v2.44.0：第四十二轮复查 —— 清掉最后一处多余导出和一处旧注释：
		        - 删掉 Lib.refreshCar 导出（生产代码直接调本地 refreshCar，测试走 TX.refreshCar，没人通过 Lib.refreshCar 调；Lib 头部注释同步）；
		        - 删掉 WishTick 上方遗留的 v1.9.7 卡怪停用注释行（2.42 已经把卡怪空壳删了）。
		        70. v2.45.0：第四十三轮复查 —— 把各状态表里只写不读的字段清一批，少做无用赋值：
		        - 删掉只写不读的字段：Wish.scan.at、Wish.cam.lastAt / lastPos、Wish.drift.startedAt / angle / speed / steer / lastAt、Wish.input.drift、Wish.finish.seatFixes、Wish.anti.at / scripts、Wish.finishMark.dist / lastAt、Wish.routeLine.lastAt；
		        - AntiInit 原来还把 PlayerScripts 前 20 个后代名字拼成字符串塞进 Wish.anti.scripts（没人读），连 scripts 数组和拼接一起删了，只保留个数统计；
		        - 删掉 AD.rideH = C.rideH（生产代码读的是 C.rideH，AD.rideH 没人读）；
		        - Wish.finish.speed 有 2.16.0 测试在读，保留。
		        71. v2.46.0：第四十四轮复查 —— 把最后 3 个只写不读的字段清掉：
		        - 删掉 Wish.fly.targetY（飞天里写进状态表但没人读，局部 targetY 照旧算高度用）、Fly.prevPos（只置 nil 没人读）、Drive.endResetAt（只在下终点 reset 时写时间，没人读）；
		        - 旧测试里只是保存 / 恢复这几个字段的值，删掉后读出来是 nil，断言照旧能过。
		        72. v2.47.0：第四十五轮复查 —— 清掉 probeAll 那个白传的参数：
		        - probeAll(force) 第一行 bindGame(force or true) 不管传什么都等于 true，force 参数白传；简化成 probeAll() + bindGame(true)，三个调用点去掉多传的实参，行为不变（探测前照旧强制重绑一次）。
		        73. v2.48.0：第四十六轮复查 —— 清掉一个空转的死函数和 5 个白传的参数：
		        - 删掉 smashProbe（v1.4 起只剩 return false，调用处也没用返回值）；
		        - 删掉没用到的参数并同步调用点：Wish.ac.probe(reason) → probe()、NoClipFrame(dt) → NoClipFrame()、Under.tick(ch, dt) → Under.tick(ch)、Drift.tick(ch, v, steer, dt) → Drift.tick(v, steer)、AD.timedApply / Wish.timed.apply 去掉最后的 v；
		        - 测试里多传的实参 Lua 会自动忽略，旧测试照旧能跑。
		        74. v2.49.0：第四十七轮复查 —— 再清掉 2 个白传的参数：
		        - finishSprintStep(dt, sPre) 的 dt 没人用 → finishSprintStep(sPre)，DriveTick 里 pcall 少传 Drive.dt；
		        - AD.speedPlan(sc, v) 的 v 没人用 → AD.speedPlan(sc)，两处调用和测试同步少传；
		        - mock 里对应的 finishSprintStep / AD.speedPlan 调用点一起改成新签名。
		        75. v2.50.0：第四十八轮复查 —— 清掉一处重复代码：
		        - 车头路线黄线的 makeSeg 和 makeDot 有 10 行一模一样的部件初始化（Part 新建、Anchored / CanCollide / CanQuery / CanTouch / CastShadow、Neon 材质）→ 合成 newRoutePart(name, color, size, alpha)，两边只传名字 / 颜色 / 尺寸 / 透明度；
		        - 属性顺序、颜色、尺寸、透明度都不变（黄点照旧不设 Transparency）。
		        76. v2.51.0：第四十九轮复查 —— 删掉一个彻底没用的死配置字段 Cfg.noTrigger：
		        - 它不在存档列表 CFG_SAVE 里（旧版也没存过），生产代码里没任何地方读它做判断，只是默认表写 false、重置时写 false、FORCE_FALSE 写 true、诊断摘要打一行；全删，配置摘要不再打印「不触发=」，其它字段不变。
		        77. v2.52.0：第五十轮复查 —— 删掉两个只存不用的死配置字段 Cfg.turnAhead / Cfg.turnRepeat：
		        - 这两个只出现在默认表、CFG_SAVE、CFG_DEFAULTS 和诊断摘要里，代码里没有任何地方读它们来转弯或限制重复喊，界面上也没有滑条；全删，旧存档里带这两个键读回时直接忽略，诊断摘要不再打印「转弯前视= / 重复喊间隔=」。
		        78. v2.53.0：第五十一轮复查 —— 清掉卡怪停用后残留的「功能快照」死字段 feats.stuck：
		        - Wish.ac.snapshot 里 feats.stuck = Cfg.stuckMon == true 永远不可能被用户打开（界面没开关、也不存 CFG_SAVE），却会让快照 / 自动诊断把卡怪算成「开着的功能」→ 删掉这一项；
		        - featsText 里对应的「卡怪」文案分支、ac 诊断 anyOn 里的 or feats.stuck 一起删；Cfg.stuckMon 字段本身照旧留（老测试读默认值）。
		        79. v2.54.0：第五十二轮复查 —— 清掉自动诊断里恒为「关」的卡怪残留显示：
		        - 诊断面板开关状态表的 cur["卡怪开关"]（读的 Cfg.stuckMon 用户永远开不了，永远打「关」）删掉；
		        - 配置摘要那一行去掉「卡怪=%s」和对应的 tostring(Cfg.stuckMon)；Cfg.stuckMon 默认字段照旧留（老测试读默认 false），诊断里不再有这一项。
		        80. v2.55.0：第五十三轮复查 —— 彻底删掉死字段 Cfg.stuckMon：
		        - 上一轮之后它已经没有任何代码读取，只剩默认表、重置时写 false、FORCE_FALSE、CFG_DEFAULTS 四处赋值 → 全删；
		        - 旧存档里就算带 stuckMon=true，ConfigApply 也不认（不在 CFG_SAVE），不会建出这个字段，更不会钉怪；v1.9.7 旧测试改成断言字段已删、设 true 照旧不锁怪。
		        81. v2.56.0：第五十四轮优化 —— PreTick 每帧少调 10 次空转的 releasePre：
		        - 预装项循环里，没开着的项原来每帧都调一次 releasePre(d)，函数里按 id 最多比 4 次字符串、实际只有快门 / 后座怪 / 音乐盒 / 门怪真的挂着远程；改成只有 d.crankOn / d.lit / d.windOn / d.holdOn 任一为真才去松，行为不变、每帧省掉最多 10 次函数调用和 40 次字符串比较。
		        82. v2.57.0：第五十五轮优化 —— Sp.tick / Under.tick 关着时不再每帧重复写状态表：
		        - DriveTick 每拍都 pcall(Sp.tick) 和 pcall(Under.tick)；转圈 / 车头朝后关着时 Sp.tick 原来每帧都写 Sp.angle = 0 和 Wish.spin.msg = "关着"，现在已经是这个值就跳过写；
		        - 路底行驶关着时 Under.tick 原来每帧都写 Wish.under.msg / msgDepth / msgWhy 三个字段，现在只在不等于目标值时才写；真挂着状态（active / angle / writes）时照旧先 restore 再清，行为不变。
		        83. v2.58.0：第五十六轮优化 —— DriveTick 关着时不再每帧 pcall 三个 tick：
		        - 转圈 / 车头朝后关着且 Sp.angle == 0、没 active 时，不再每帧 pcall(Sp.tick)；开着或还挂着状态（active / angle≠0）才调，关掉那一帧照旧由残留状态触发最后一次收尾；
		        - 路底行驶关着且没 active / writes 时，不再每帧 pcall(Under.tick)；第三人称关着且 Cam.bound 为假时，不再每帧 pcall(Cam.tick)；
		        - 三个功能默认都关着，等于每帧省 3 次 pcall + 3 次函数调用；逻辑和收尾行为不变。
		        84. v2.59.0：第五十七轮优化 —— DriveTick 自动冲线关着时不再每帧 pcall(finishSprintStep)：
		        - 原来每帧无条件 pcall(finishSprintStep, sFrame)，函数第一行判 Cfg.autoFinish 关着就 return（顺带写 msg="关着"、phase=""）；
		        - 改成只有 Cfg.autoFinish == true、Wish.finish.running、或 msg/phase 还没清成关着 / 空 才调；默认关着时每帧省 1 次 pcall + 1 次函数调用，关掉那一帧照旧进去把状态清掉。
		        85. v2.60.0：第五十八轮优化 —— DriveTick 停着时不再每帧 pcall(AD.checkEnd)：
		        - AD.checkEnd 第一段就是 if not (Drive.running or Drive.armed) then return end；DriveTick 里先加同样的守卫，停着时每帧省 1 次 pcall + 1 次函数调用；
		        - 开车中（running）或到终点待命（armed）时照旧调用并包 pcall 记「终点判定」错误，行为不变。
		        86. v2.61.0：第五十九轮优化 —— DriveTick 里反作弊检测没到节流时间不再 pcall：
		        - Wish.ac.tick 每拍被 pcall 调一次，但它开头就是 t - lastTickAt < 0.09 直接 return；DriveTick 里先用同样条件挡掉，没到点的帧（一秒约 49 帧）省掉 pcall + 函数调用；
		        - 到点（或第一次 lastTickAt 为空）照旧调用并记「反作弊检测」错误，节流间隔 0.09 秒不变。
		        234. v3.8.29：第二百零七轮 —— 新功能：终点隧道 / 白屏提示（Config.Tunnel + Run.FinishShort）：
		        - 新功能：bindGame 可选读取 Config.Tunnel（G.TunnelCfg），照抄抓包里的 Before=50 / Near=600 / WhiteOut=0.35 / Coast=1.4，读不到不影响旧功能；
		        - 新功能：新增 AD.tunnelLineText(s)，用 FinishS - FinishShort（没有 FinishShort 时退回 Tunnel.Before + 6，再没有按 0）算真正终点线，离终点线 ≤ Tunnel.Near（默认 600）格时显示「终点隧道：还差 X 格到终点线 · 过线白屏 0.35 秒 · 过线后自动滑行」，过线后显示「终点隧道：已过终点线 · …」，超过终点线 600 格后隐藏；总览页 / 自动开车页 / 诊断报告（「终点隧道」字段）共用。
		        233. v3.8.28：第二百零六轮 —— 自主优化：诊断报告也只查一次 Runs + 险情预告去掉每次刷新的临时表：
		        - 优化：BuildReport 原来分别调 runnerLineText / runnerSoonLineText / threatLineText / retryLineText，每次内部都查一遍 Runs；现在和总览 / 自动开车页一样只调一次 AD.ownRunLookup()，把同一个节点或 false 传给这几个函数；
		        - 优化：AD.hazardForecastLineText 每次 0.5 秒刷新都新建 rows / parts 两张临时表并总是调用 currentMapId()；现在拆出固定函数 AD.hazardCfgText(label, cfg, first, s, finishS) 逐项生成，不再建 rows / parts，只有 IntruderCfg.Off 是表时才去读 currentMapId()，文案完全不变。
		        232. v3.8.27：第二百零五轮 —— 性能优化：总览 / 自动开车页每拍只查一次 Runs + 故事日期缓存：
		        - 优化：AD.runnerInfo / threatLineText / retryLineText / runnerSoonLineText 加可选参数 my（不传时保持原来自己查）；buildHudText 和 buildDriveText 开头统一调一次 preOwnRun()，再把同一个结果传给这 4 个函数（用 false 表示这拍已经查过、没有 Runs，不再重复查）；
		        - 原来每 0.5 秒刷新总览页要查 3~4 次 Runs 节点（每次 2 个 pcall + 2 次 FindFirstChild），现在只查 1 次；自动开车页同样；显示文案和行为完全不变；
		        - 优化：AD.storyClockText 按 G.RunCfg 表身份 + mapId 缓存算好的日期字符串，同一张图 0.5 秒刷新时不再每次遍历 ClockGaps 和跑日期进位；换配置 / 换图自动重算。
		        231. v3.8.26：第二百零四轮 —— 新功能：终点冲刺广播提示（Finale.Radio.Enter / Countdown）+ 故事日期负数保护：
		        - 新功能：新增 AD.finaleRadioLineText(s)，读 G.FinaleCfg.Radio 的 Enter / Countdown（{距离, 文字, 音效}）；进冲刺段后先显示 Enter（%s 换成玩家名），离终点剩 ≤1000 / ≤500 格时依次换成 IT IS GAINING. / DON'T LOOK BACK, 玩家名.，显示「终点广播：还差 X 格 · …」，总览页 / 自动开车页 / 诊断报告（「终点广播」字段）共用；
		        - 修复：AD.storyClockText 里 ClockGaps 的 days 为负数时会把日期减到 0 号 / 负数还照样显示，现在 days < 0 直接返回空；
		        - 老配置没 Radio 或没 Countdown 时自动退回 Enter / 隐藏，不影响原来的冲刺行和其他文案。
		        230. v3.8.25：第二百零三轮 —— 自主优化：修空路牌留下「前方：」空行 + 小提示池缓存 + 本区路面材质：
		        - 修复：World.Signs 下一块路牌文字为空时，AD.roadExtraInfo 仍把 sign 当有效数据，AD.roadExtraText 拼出只有前缀的「前方：」空行；现在空文字路牌直接跳过，roadExtraText 在 parts 为空时也返回空串；
		        - 优化：AD.tipLineText 原来每 0.5 秒刷新都把 Touch + Everyone 重建成两张临时表；现在按 G.TipsCfg 表身份缓存在 AD._tipPool / _tipPoolCfg，同一份配置只建一次；
		        - 优化：World.Jumps.Count 明确是 0 时跳过 AD.nextJumpInfo 的 Workspace 查找；新功能：AD.roadAreaText 区域括号补 Zone.road 路面材质「（Forest · Frost · Gravel）」；retryLineText 小于 1 的重试数不再显示「重试 0 次」。
		        229. v3.8.24：第二百零二轮 —— 新功能：官方小提示轮换（读 Shared.Config.Tips 的 Touch + Everyone）：
		        - 新功能：bindGame 读 Config.Tips；AD.tipLineText(ts) 把 Touch（手机触屏提示）和 Everyone 合并成提示池，按 Change 秒（默认 9）轮换，显示「小提示：DOUBLE TAP GAS: IT STAYS ON」；
		        - 有 Short 用 Short，没 Short 用 Text；总览页 / 自动开车页 / 诊断报告（提示字段）共用；没 Tips 配置自动隐藏，当前秒数可作为参数传进 tipLineText 方便测试；
		        - 手机触屏提示排在前面，和游戏里移动端提示一致。
		        228. v3.8.23：第二百零一轮 —— 新功能：本区天气路面（Zone.surface）+ 优化冲刺冷却格式化：
		        - 新功能：AD.roadAreaInfo 读 Zone.surface（Frost 这种雪面 / 冰面），路况行区域括号里拼「（Forest · Frost）」，没 surface 还是「（Forest）」；
		        - 优化：AD.finaleLineText 里每次调用都新建的局部 span 闭包提成固定函数 AD.finaleSpanText(v)，冲刺冷却文案不变，每 0.5 秒刷新少建 2 个函数；
		        - 老测试数据没 surface 时路况行和 3.8.22 一模一样，冲刺提示逻辑不变。
		        227. v3.8.22：第二百轮 —— 新功能：本区看守种类 + 本区广播文字（读 Zone.watcher / Zone.radio）：
		        - 新功能：AD.roadAreaInfo 读 Zone.watcher（Angler / Hiker / Evacuee 这种），路况行写「本区看守 22（Angler）」；只有种类没数量写「本区看守：Angler」；
		        - 新功能：新增 AD.zoneRadioLineText，按当前区域进度在 Zone.radio 两条广播里轮换，总览页 / 自动开车页 / 诊断报告（广播字段）多一行「广播：THE BURN WAS CONTAINED IN 1974...」；
		        - 广播只在有 radio 数据的区域显示，大厅没车 / 出区域 / 没数据自动隐藏；老区域没 watcher 时路况行不变。
		        226. v3.8.21：第一百九十九轮 —— 新功能：本区类型 / 看守数 + 终点冲刺段提示：
		        - 新功能：AD.roadAreaInfo 读 Zone.kind 和 World.WatchersPerZone[idx]，路况行写「路段：1/3 The Burn（Burn） · 本区看守 22」，老数据没这两个字段时不拼；
		        - 新功能：bindGame 读 Config.Finale；新增 AD.finaleLineText，车过 FinishS * Finale.From（默认 80%）后多一行「终点冲刺：最后 20% · 追兵拍打 5–8 秒一次 · 扔东西 4–7 秒一次」，没到冲刺段 / 没配置 / 大厅隐藏；
		        - 总览页 / 自动开车页 / 诊断报告（冲刺字段）共用，有真实险情、追兵雷达、重试等原来的行都不动。
		        225. v3.8.20：第一百九十八轮 —— 新功能：下一块路牌文字（读 World.Signs）：
		        - 新功能：AD.roadExtraInfo 读 World.Signs（{位置, 侧, 文字, 类型}），找车前面最近一块路牌；AD.roadExtraText 的「前方：」行末尾补「下一路牌 剩 X 格（Painted）：HE KNOWS / YOU'RE / AWAKE」；
		        - 路牌文字里的换行统一换成「 / 」，有类型就带类型；路牌文字为空不拼；大厅没车（Road.off 为空）或地图没 Signs 时自动不显示；
		        - 总览页 / 自动开车页 / 诊断报告（前方字段）共用，老测试没 Signs 时文案不变。
		        224. v3.8.19：第一百九十七轮 —— 新功能：险情预告（读 Config.Knocker / Config.Intruder 的本图出怪次数和最早里程）：
		        - 新功能：bindGame 读游戏 Shared.Config.Knocker / Intruder；新增 AD.hazardForecastLineText，没正在发生险情时，险情行改成预告「险情预告：拍窗怪 2–3 次（最早 1000 格，还差 600 格） · 后座怪 1–2 次（最早 1700 格，还差 1300 格）」；
		        - 过最早里程写「已过 X 格，随时可能来」；进最后 EndClear 格（拍窗怪 400 / 后座怪 500）写「最后 X 格不再来」；Intruder.Off 标了 Route1610，那张图不预告后座怪；有真实险情时照旧显示险情摘要；
		        - 总览页 / 自动开车页 / 诊断报告三处共用，数据缺了大厅没车时自动隐藏。
		        223. v3.8.18：第一百九十六轮 —— 新功能：继续接抓包内容（特殊路段 / 残骸挡板 + 追兵释放预告）：
		        - 新功能：AD.roadExtraInfo / roadExtraText 读 World.Pads / Wrecks / Barricades，总览页 / 自动开车页 / 诊断报告多一行「前方：下一特殊路段 Ring 还 100 格 · 下一残骸 剩 300 格」（在特殊路段里写「当前特殊路段：Ring」，挡板写「下一挡板」）；
		        - 新功能：AD.runnerSoonLineText 读 Runs 的 RunnerActive=false、CarS 和 Shared.Config.Chase.ReleaseAtS（默认 300），追兵还没放出来时写「追兵：还没放出来 · 到 300 格放（还差 200 格）」，替代空白追兵行；
		        - 优化：runnerSoonLineText 的 ReleaseAtS 拿不到时用 300 兜底，CarS 拿不到退 Road.s，属性不全时返回空串不显示。
		        222. v3.8.17：第一百九十五轮 —— 新功能：继续接抓包游戏内容（岔路 + 跳台动态位置 + 故事日期 + 重试不能上榜提醒）：
		        - 新功能：AD.roadAreaInfo / roadAreaText 加游戏 World.Forks 岔路：在岔路里显示「当前岔路：名字」，前面有岔路显示「下一岔路 名字 还 X 格」；
		        - 新功能：AD.nextJumpInfo 读 Workspace.Map.Jumps 下跳台模型的 RoadS 属性（游戏按 JumpSeed 每局重摆），路况行补「下一跳台 剩 X 格」；
		        - 新功能：bindGame 读游戏 Shared.Config.Run 的 ClockDate / ClockStart / ClockGaps，按累计天数算本图故事日期，新增 AD.storyClockText / storyLineText，总览页 / 自动开车页 / 诊断报告显示「本图：Map11 · 故事时间 1996-12-25 23:40」（Map10 带 CHRISTMAS EVE）；
		        - 新功能：AD.retryLineText 读 Runs 的 State=Driving 和 Retries，重试过就提示「重试：本趟已重试 N 次（还能拿勋章，但上不了榜）」，总览页 / 自动开车页 / 诊断报告同步显示。
		        221. v3.8.16：第一百九十四轮 —— 新功能：抓包地图 / 属性数据全面接入（路段里程牌路障 + 追兵雷达 + 险情摘要）：
		        - 新功能：读游戏 Shared.Config.World 的 Zones / Checkpoints / Roadblocks，新增 AD.roadAreaInfo / roadAreaText，总览页和自动开车页多一行「路段：5/8 The Paint Shop · 下一段 … 还 … 格 · 下一里程牌 剩 … 格（第 … 个） · 下一路障 剩 … 格（Sawhorse）」；
		        - 新功能：读 Runs 的 RunnerActive / CarS / RunnerS / RunnerSpeed / RunnerLateral 和 Shared.Config.Chase 的 CatchDistance / CloseGap / SprintGap，新增 AD.runnerInfo / runnerLineText，追兵出现时显示「追兵：冲刺距离内/贴近/贴身了！车后 … 格 · 追兵 124 / 本车 100 格/秒 · 按这个速度差约 0:08 后贴上 / 正在拉开」；
		        - 新功能：读 Runs 的 KnockerPhase / KnockerLeft / KnockerHits / KnockerOpen、IntruderPhase / IntruderWatcher、MusicBoxPhase / Wound / Tight、CrawlerPhase / QteOn / Qte，新增 AD.threatLineText，总览 / 自动开车页 / 诊断报告多一行「险情：拍窗怪 Bang，还剩 … 秒… · 后座怪 Sit（盯着你） · 音乐盒 … · 门怪 …」；
		        - 诊断报告补「路况 / 追兵 / 险情」三行；bindGame 顺便读 Shared.Config.Chase（缺了用 9/70/240 默认值兜底），Map/World 拿不到时这几行自动隐藏。
		        220. v3.8.15：第一百九十三轮 —— 新功能：按游戏真实勋章标准显示本图目标 / 上一趟勋章 / 跑动中预计勋章：
		        - 新功能：bindGame 读游戏 Shared.Config.Medals 和 Shared.Config.Map；新增 AD.currentMapId / medalTimes / medalForTime / medalRunText / medalTimesText / lastRunMedalText / medalLineText / finishMedalText（按 Medals 的金/银/铜阈值和游戏同款十分位取整判断）；
		        - 新功能：总览页和自动开车页各多一行「本图勋章：金 分:秒 / 银 / 铜 · 上一趟 分:秒 金牌/银牌/铜牌/没奖（差多少秒拿下一档）」；不在有勋章标准的地图（大厅 / Endless）不显示；
		        - 新功能：到终点通知行尾补本趟勋章（AD.finishBriefFull 接 AD.finishMedalText），跑动中总览「预计总用时」和自动开车页粗估行尾补「按这速度预计能拿金/银/铜牌（差多少秒）」（AD.etaMedalTag）；诊断报告补「本图勋章 / 上一趟勋章」；
		        - 修复：recordRunTime 记下本趟所在图 Drive.lastMap（清空纪录一起清），回大厅后上一趟勋章仍按跑那趟的地图算；老存档没有 lastMap 时退回当前地图。
		        219. v3.8.14：第一百九十二轮 —— 新功能：总览页和诊断报告补上一趟跟最慢用时的对比：
		        - 新功能：总览页「通关最快」行尾接上 AD.lastVsWorstText()，和复制通关纪录 / 自动开车页一样显示「这趟刷新最慢 / 比最慢快 分:秒 / 平最慢」（最慢统计覆盖全部计时趟且至少 2 趟才显示）；
		        - 新功能：诊断报告的通关纪录行补「上一趟最慢对比=…」，没得比写「—」，排查最慢统计时不用自己心算；
		        - 优化：诊断报告取最慢对比只调一次 AD.lastVsWorstText()（去掉前缀再拼），不在行里重复算。
		        218. v3.8.13：第一百九十一轮 —— 新功能：总览页也常驻存档提醒 + 修复读配置失败原因不准 / 报错带 Lua 位置前缀：
		        - 新功能：总览页（buildHudText）在自动保存失败没补存 / 清空纪录没写回存档时，自动开车行下面也显示一行「存档：…」常驻提醒，和自动开车页共用 AD.saveWarnText()；没警告时不多占一行；
		        - 修复：ConfigLoad 碰到不能读文件时原来错写成「这家执行器不支持写文件」，现在改成「这家执行器不支持读文件」；readfile 抛错时原来一律糊成「没读到配置文件」，现在写明「读取失败：原因」，权限 / 路径问题能一眼看出；
		        - 优化：ConfigSave / ConfigLoad / DriveClearRecords 的报错清理统一走新增的 cleanErrText()（去掉 Lua 的 [string "chunk"]:行号: 前缀，空值兜底原因不明），删掉两处各写一遍的 gsub。
		        217. v3.8.12：第一百九十轮 —— 新功能：自动开车页常驻存档提醒 + 清空纪录没写回存档记入诊断报告：
		        - 新功能：新增 AD.saveWarnText()，自动保存失败未补存、或清空通关纪录没写回存档时，在自动开车页末尾多一行「存档：…」常驻提醒（带原因；能写文件时提示点「保存配置」补存，不能写文件时直说）；补存成功 / 再次成功清空 / 读档成功后提醒自动消失；
		        - 新功能：Drive 新增 clearSaveWhy，清空通关纪录写盘失败时记下原因；诊断报告新增「清空存档：没写回（原因）」一行；下一次 ConfigSave 成功（手动保存 / 自动保存）或 ConfigLoad 成功后清掉，提醒不会一直挂着；
		        - 优化：清空失败原因、自动保存失败原因在开车页提示里共用 AD.autoSaveReason() / cfgHasFs() 判断，不重复拼文案。
		        216. v3.8.11：第一百八十九轮 —— 新功能：清空通关纪录写盘失败会明确提醒（UI 单独弹「清了，但存档没写回」）+ 修复 writefile 返回 false 被当成保存成功：
		        - 新功能：DriveClearRecords 记下写回存档的结果，ConfigSave 没成功（抛错 / 返回 false / 执行器写不了文件）时返回第三条结果 false，文案改成「通关纪录清空了，但存档没写回去（原因）；退出前记得手动点「保存配置」，不然重进可能又冒出来」；UI 清空按钮单独显示「清了，但存档没写回」；
		        - 修复：ConfigSave 原来只看 pcall(writefile) 有没有抛错，某些执行器写失败是返回 false 不抛错，会被当成保存成功；现在返回 false 也按失败处理（带第二个返回值的原因），自动保存 / 手动保存 / 清空纪录都不会再假报成功；
		        - 优化：清空通关纪录的写盘判断合并成一条分叉（先看能不能写、再看文件在不在、最后收 ConfigSave 返回值），不再静默吞掉 pcall(ConfigSave) 的结果。
		        215. v3.8.10：第一百八十八轮 —— 新功能：自动保存失败后停稳前再补存一次 + 手动点保存配置成功标成已手动补存；修复清空 / 读档后旧自动保存状态还挂着：
		        - 新功能：判终点时自动保存失败过的，到终点停稳收尾（lightStop）再补存一次，临时写盘失败能救回来；补存成功通知照常说「成绩已自动保存。」；
		        - 新功能：「保存配置」按钮统一走 AD.manualSaveConfig()，自动保存失败过且手动保存成功时记 autoSaveManual=true，诊断报告写「已手动补存（自动保存失败：原因）」，通知写「成绩已手动保存。」；没试过自动保存时不乱标；
		        - 修复：清空通关纪录（原本有纪录时）和读取配置成功后，把上一趟的自动保存状态（autoSaved / autoSaveTried / autoSaveWhy / autoSaveManual）一起清掉，免得诊断报告还挂着旧的已保存或失败原因；
		        - 优化：自动保存状态重置统一走 AD.autoSaveReset()，失败原因取字统一走 AD.autoSaveReason()，DriveStart / DriveClearRecords / ConfigLoad / 通知和诊断报告不再各写一套。
		        214. v3.8.9：第一百八十七轮 —— 新功能：自动保存失败明确提示 + 修复没 isfile 时清空纪录存不回去：
		        - 新功能：自动保存记下试没试过 / 失败原因（Drive.autoSaveTried / autoSaveWhy），到终点通知成功说「成绩已自动保存。」，失败说「成绩没自动存上（原因），退出前记得手动点「保存配置」」；诊断报告加「自动保存：已保存 / 失败：… / 本次还没试过」一行；
		        - 修复：DriveClearRecords 清空存档原来要求 isfile（有 isfile 还要看文件在不在），没有 isfile 的执行器清完只清内存、旧存档原样留着，重进纪录又冒出来；现在没有 isfile 时也直接写一次清空后的存档；
		        - 优化：AD.autoSaveRecords / ConfigSave / ConfigLoad / DriveClearRecords 的「能不能写文件」判断统一用提前定义的 cfgHasFs()（writefile + readfile），删掉原来分散重复的判断，避免以后再对不上。
		        213. v3.8.8：第一百八十六轮 —— 新功能：到终点通知 / 上一趟补最慢对比 + 修复自动保存文件能力判断：
		        - 新功能：新增 AD.lastVsWorstText()，上一趟比最慢快多少 / 平最慢 / 这趟刷新最慢（只在最慢统计覆盖全部计时趟且至少 2 趟时显示）；到终点通知、复制通关纪录的「上一趟」行、自动开车页的「上一趟到终点」行都补上；
		        - 修复：AD.autoSaveRecords 原来要求 isfile + writefile，而 ConfigSave 只要求 writefile + readfile；某些执行器没有 isfile 时自动保存会白跳过，现在判断跟 ConfigSave 对齐（writefile + readfile）；
		        - 优化：recordRunTime 同步维护 Drive.worstNew（这趟是不是刷新最慢），DriveStart / DriveStop / DriveStopAll / DriveClearRecords 一起归零；旧存档最慢统计没覆盖全部计时趟时不拼最慢对比，避免把「新计时最慢」说成历史最慢。
		        212. v3.8.7：第一百八十五轮 —— 新功能：跑动中预计到终点总用时 + 对比最快纪录：
		        - 新功能：按本趟已跑距离 / 已开时间 / 剩余格数，除了「粗估还要」再算「预计总用时」，并跟最快纪录比出「比最快快 / 慢 / 平最快」；总览「本趟」行和自动开车页都会带；
		        - 优化：总览和自动开车页原来两处各写一遍均速 / 剩余用时公式，抽成 AD.runEtaInfo() 共用，新增 AD.etaVsBestTag() / AD.runEtaText() 统一对比和文案；
		        - 同步把 DriveStart / DriveStop / DriveStopAll 里漏掉的 Drive.ang 清零补上，第二趟开局和停车后不再带上一趟最后那句车头偏角（第一帧就会重算，属于收尾清理）。
		        211. v3.8.6：第一百八十四轮 —— 新功能：最慢用时纪录 + 优化累计行重复拼装：
		        - 新功能：recordRunTime 记下最慢一趟用时 / 时间 / 统计趟数（Drive.worstTime / worstWhen / worstRuns）；复制通关纪录、总览、自动开车页加「最慢用时：分:秒 · 时间」行，诊断报告带最慢用时 / 最慢时间 / 最慢统计趟数；
		        - 老存档没有最慢字段时不瞎编，新跑一趟起单独计数，显示「（新计时 N 趟）」直到跟总计时趟数一致；ConfigSave / ConfigApply 存读三个字段（坏值不覆盖），DriveClearRecords 一起清；
		        - 优化：累计行在复制纪录 / 总览 / 开车页原来各拼一遍，抽成 AD.avgRunText() 共用；新增 AD.worstRunText() 统一最慢用时行文案。
		        210. v3.8.5：第一百八十三轮 —— 新功能：到终点自动保存通关纪录 + 优化自动保存失败提示：
		        - 新功能：以前通关纪录只在手动点「保存配置」时才写进存档，跑完忘了点、重进游戏纪录就白跑了；现在 checkEnd 判到终点记完成绩、或 lightStop 收尾补记时自动调一次 ConfigSave，到终点通知 / 记录里写明「成绩已自动保存」（不支持写文件的执行器静默跳过，不影响跑图）；
		        - 存档仍然只写当前这一套 ConfigSave（含 records）；Drive.autoSaved 每趟起步清 false，手动保存按钮照旧可用。
		        209. v3.8.4：第一百八十二轮 —— 新功能：累计总用时 / 平均每趟用时 + 修复第二趟 reset 次数接着上一趟涨：
		        - 新功能：recordRunTime 累计每一趟有效用时（Drive.totalTime / Drive.timedRuns），存档 records.totalTime / timedRuns 跟着存 / 读、清空纪录一起清；复制通关纪录 / 总览 / 自动开车页加「累计：总用时 x · 平均每趟 y（N 趟计时）」，诊断报告行尾加累计用时 / 平均每趟 / 计时趟数；旧存档没这两个字段时只从新版跑的趟开始计，不拿旧趟数硬除；
		        - 修复：DriveStart 原来只清 Drive.resets、忘了清 Drive.stuckCalls 和 Wish.input.resets；输入接管第一趟卡死 reset 过 3 次后，第二趟再卡死会从 3 往上加，本趟 reset 次数虚高；DriveStart 现在把两个计数一起清 0。
		        208. v3.8.3：第一百八十一轮 —— 按真机抓包源码修自动转弯 TurnCall + 修 reset 3 秒冷却误判：
		        - 抓包源码 Shared.Rules.TurnCalls 确认 TurnCall 只收整数 1..6（1 急左 2 左 3 轻左 4 轻右 5 右 6 急右），游戏提示框 Call 上有 Call 属性；旧版猜参数格式、没提示也每 0.2 秒默认发 4、SHARP LEFT 还会被当轻左；改成读 Call 属性精确发整数，同一弯只发一次、提示消失才重新发，没提示绝不盲发，文字兜底先判急/轻再判左右；
		        - 抓包源码 Shared.Config.Car.ResetCooldown = 3 确认 CarController.reset() 3 秒内再调会被静默忽略；新增 Lib.xCctResetCooled 统一记 Drive.lastResetAt，输入/物理卡住、手动重置、到终点重置都走它；到终点撞冷却时挂起 endResetPending，主循环冷却完自动补一次，不再谎报已重置。
		        207. v3.8.2：第一百八十轮 —— 修复旧存档最高连破丢失 + 优化诊断报告重复计算：
		        - 3.8.1 之前的旧存档只有连续破纪录 bestStreak、没有 bestStreakBest，读档后最高连破是 0，一断就连以前最高几趟都看不出来；ConfigApply 读档时把 bestStreakBest 至少补到 bestStreak；
		        - BuildReport 里上一趟最高差距 / 上一趟均速差原来各在行内调两遍（判断非空一遍、拼接一遍），改成各算一次存局部变量再拼。
		        206. v3.8.1：第一百七十九轮 —— 新功能：历史最高连续破最快用时纪录（最高连破）：
		        - Drive.bestStreakBest 只涨不降，连续破最快用时趟数刷新时更新，清空纪录才清；存档 records.bestStreakBest 跟着存 / 读，driveHasRecords 算上；
		        - 复制通关纪录 / 总览页 / 自动开车页在 bestStreakBest > 1 时各加一行「最高连破：连续破最快用时 N 趟」（跟「最高连刷」配套）；诊断报告行尾加「 最高连续破纪录=」。
		        205. v3.8.0：第一百七十八轮 —— 优化：时间缓存两槽改四槽 + 新功能：开车页上一趟均速带差距：
		        - fmtWhen 原来只有两槽，总览同时取最快时间 / 最快均速时间 / 历史极速时间 3 个不同时间戳，加上第 4 个就循环顶掉、每次刷新 3 次全落空；改成四槽数组缓存（ts/ss），3~4 个时间来回取都命中，不再重复调 os.date；
		        - buildDriveText「上一趟到终点」的均速后面，没刷新纪录时补 avgGapNote（比最快均速慢/快 x 格/秒 / 平最快均速），刷新纪录仍显示「（最快均速）」；
		        - 复制通关纪录里上一趟最高速度改用 fmtSpeed，去掉重复的 string.format + 单位拼接。
		        204. v3.7.9：第一百七十七轮 —— 新功能：诊断报告带「上一趟均速差」+ 修复总览速度缓存互相顶掉：
		        - 3.7.8 让总览 4 个纪录速度值都走 fmtSpeed 四槽，加上当前车速一共 5 个值，每次刷新从头拿一遍会连锁顶掉全落空；改成在 uiScratch 按值各存一份（hsAvg/hsTop/hsLastAvg/hsLastTop 的 V/S），值没变不再调 fmtSpeed，当前车速继续用 fmtSpeed；
		        - BuildReport 通关纪录行尾加「 上一趟均速差=」：有最快均速时写 avgGapNote 的括注文字，没得比写「—」。
		        203. v3.7.8：第一百七十六轮 —— 新功能：诊断报告带「上一趟最高差距」+ 优化：总览拼速度改用 fmtSpeed 缓存：
		        - BuildReport 通关纪录行尾加「 上一趟最高差距=」：低于 / 平历史极速写括注文字，没得比写「—」；
		        - buildHudText 的通关最快行（最快均速 / 历史极速 / 上一趟均速 / 上一趟最高）和自动开车页的上一趟最高改用 fmtSpeed（四槽缓存），文字输出不变，值没变时少调 string.format。
		        202. v3.7.7：第一百七十五轮 —— 新功能：总览和自动开车页的上一趟最高也标跟历史极速差多少 + 清理：
		        - 3.7.6 复制通关纪录里那段「低于历史极速 / 平历史极速」提成共用 AD.lastTopTag()（lastTop <= 0 或没 bestTop 返回空串）；
		        - 总览「通关最快」行尾、自动开车页「上一趟到终点」行尾的「 · 上一趟最高 N 格/秒」后面也接 AD.lastTopTag：低于历史极速标「（比历史极速低 N 格/秒）」，持平标「（平历史极速）」，复制通关纪录文字照旧。
		        201. v3.7.6：第一百七十四轮 —— 新功能：上一趟最高速度正好平历史极速时标「（平历史极速）」：
		        - 复制通关纪录「上一趟最高速度」后面：低于历史极速照旧括注「（比历史极速低 N 格/秒）」，正好相等时改标「（平历史极速）」；
		        - 总览「通关最快」行尾和自动开车页「上一趟到终点」行尾的「 · 上一趟最高 N 格/秒」后面，lastTop 等于 bestTop 时也带「（平历史极速）」。
		        200. v3.7.5：第一百七十三轮 —— 新功能：总览「最近 N 趟平均用时」行尾也带上一趟跟最近平均的对比 + 清理：
		        - 把 3.7.0 复制通关纪录里那段「上一趟比最近平均慢 / 快 / 持平」判断提成共用 AD.lastVsAvgText()（最近几趟为空或读不出平均返回空串）；
		        - 总览页「最近 N 趟平均用时」行尾接上 AD.lastVsAvgText()；复制通关纪录改用同一个函数，文字照旧。
		        199. v3.7.4：第一百七十二轮 —— 新功能：速度页加「本趟最高 / 历史极速」行 + 清理：
		        - buildSpeedText 在 topSpeed > 0 或 bestTop 有值时加一行「本趟最高：N 格/秒 · 历史极速：M 格/秒」，本趟刷新极速再带「（新极速）」；
		        - fmtSpeed 改四槽缓存（最近四个速度值）；速度没变时不重调 string.format；
		        - 总览 / 自动开车页 / 速度页三处「本趟 > 开车前历史极速」判断合成 AD.isNewTop()，不再各写一遍。
		        198. v3.7.3：第一百七十一轮 —— 新功能：自动开车页「本趟最高速度」行也标「（新极速）」：
		        - buildDriveText 的「本趟最高速度：… · 历史极速：…」行尾，topSpeed > 0 且 topSpeed > startBestTop 时追加「（新极速）」，否则不拼。
		        197. v3.7.2：第一百七十轮 —— 新功能：本趟刷新历史极速时总览「本趟」行尾标「 · 新极速」：
		        - Drive.startBestTop：DriveStart 时记下开车前那一刻的 Drive.bestTop（清空通关纪录一起清成 nil）；
		        - buildHudText 的「本趟：…」整行最尾：topSpeed > 0 且 topSpeed > startBestTop（没历史极速按 0 算）时追加「 · 新极速」，否则不拼。
		        196. v3.7.1：第一百六十九轮 —— 新功能：总览页「通关最快」行尾也带上一趟最高车速：
		        - buildHudText 的「通关最快：…」整行最尾，lastTop > 0 时拼「 · 上一趟最高 N 格/秒」；lastTop 为 0 时不拼；原来行里文字只追加不改。
		        195. v3.7.0：第一百六十八轮 —— 新功能：复制通关纪录「上一趟」行尾标出比最近平均快 / 慢多少：
		        - 最近几趟不为空时用 recentStats 求平均用时，跟上一趟比：慢 1 秒以上写「 · 上一趟比最近平均慢 分:秒」，快 1 秒以上写「 · 上一趟比最近平均快 分:秒」，差在 1 秒内写「 · 上一趟跟最近平均持平」；
		        - 最近几趟为空时不拼这段；原来「上一趟」整行内容不变，只在行尾追加。
		        194. v3.6.9：第一百六十七轮 —— 新功能：上一趟最高车速加上跟历史极速的差距，自动开车页也显示：
		        - 复制通关纪录「上一趟」行尾的「 · 上一趟最高速度 N 格/秒」后面，有历史极速且更高时括注「（比历史极速低 N 格/秒）」，持平 / 更高 / 没历史极速时不括注；
		        - buildDriveText「上一趟到终点」行尾有 lastTop 时拼「 · 上一趟最高 N 格/秒」。
		        193. v3.6.8：第一百六十六轮 —— 新功能：记住上一趟最高车速（lastTop）：
		        - 到终点记一趟时把本趟 topSpeed 抄进 Drive.lastTop；清空通关纪录一起清，算有纪录的判断也算上；
		        - 复制通关纪录「上一趟」行尾有值时拼「 · 上一趟最高速度 N 格/秒」；诊断报告通关纪录行尾加「 上一趟最高速度=」（没值写「—」）；
		        - 存档 records 存 / 读 lastTop（0 合法，坏值或旧存档没字段不动）。
		        192. v3.6.7：第一百六十五轮 —— 新功能：最高连刷显示到总览页和自动开车页：
		        - buildHudText / buildDriveText 在 avgStreakBest > 1 时各加一行「最高连刷：连续刷新最快均速 N 趟」；
		        - avgStreakBest <= 1（没有或只有 1 趟）时两页都不显示这一行；原来「最近几趟」「上一趟到终点」等行不变。
		        191. v3.6.6：第一百六十四轮 —— 新功能：历史最高连续刷新最快均速趟数（avgStreakBest）+ 修复 fmtWhen 缓存抖动：
		        - fmtWhen 改成两槽缓存（最近两个时间），总览同时取最快均速时间、历史极速时间来回调时不再每次重算；
		        - Drive.avgStreakBest：avgStreak 涨到多少就顺手记历史最高，只涨不降；清空通关纪录一起清；
		        - 复制通关纪录：最高连刷 2 趟以上时多一行「最高连刷：连续刷新最快均速 N 趟」；诊断报告通关纪录行尾加「 最高连续刷新最快均速=」；
		        - 存档 records 存 / 读 avgStreakBest（0 合法，坏值或旧存档没字段不动）。
		        190. v3.6.5：第一百六十三轮 —— 新功能：刷新最快均速的连刷提醒铺到到终点通知和开车页：
		        - AD.finishBrief：avgNew 且 avgStreak > 1 时通知最尾带「 · 连续刷新最快均速 N 趟」（破最快用时、只刷新均速两种情况都带）；
		        - buildDriveText「上一趟到终点」行尾同样在 avgNew 且 avgStreak > 1 时带；
		        - 没刷新均速（avgNew=false）或只连刷 1 趟时不带。
		        189. v3.6.4：第一百六十二轮 —— 新功能：连续刷新最快均速趟数（avgStreak）：
		        - 到终点算均速时：刷新最快均速 avgStreak +1，均速没刷新（含持平）或没算出均速都清零；
		        - 连续刷新 2 趟以上：复制通关纪录「最快均速」行尾标「 · 连续刷新最快均速 N 趟」；诊断报告通关纪录行尾加「 连续刷新最快均速=N」；
		        - 存档 records 一起存 / 读 avgStreak（0 合法，坏值或旧存档没字段不动）；清空通关纪录一起清，算有纪录的判断也算上。
		        188. v3.6.3：第一百六十一轮 —— 新功能：总览「通关最快」行尾也标出最快均速 / 历史极速的纪录时间 + 小优化：
		        - buildHudText：在记录于 / 连续破纪录后面，按顺序带「 · 均速于 月-日 时:分」「 · 极速于 月-日 时:分」（对应值不为空且时间可格式化才拼）；
		        - 优化：BuildReport 里均速 / 极速纪录时间各只调一次 fmtWhen，拼「—」时不再重复调用。
		        187. v3.6.2：第一百六十轮 —— 新功能：历史极速创造时间（bestTopWhen）+ 缓存空表不新建：
		        - 刷新历史极速时 Drive.bestTopWhen = os.time()；清空通关纪录一起清，算有纪录的判断也算上；
		        - 复制通关纪录「历史极速：…」行尾带「 · 月-日 时:分」；诊断报告通关纪录行尾加「 历史极速时间=…」（没有就「—」）；
		        - 存档 records 一起存 / 读 bestTopWhen（校验 0 < 时间戳 < 4000000000）；
		        - 优化：recentStats 遇到空表 / 非表时原地清空 items，不再每次新建一张空表。
		        186. v3.6.1：第一百五十九轮 —— 新功能：没破最快用时但刷新最快均速时到终点通知标「（新最快均速）」+ 去重：
		        - AD.finishBrief：没破最快用时、只刷新最快均速（avgNew）时，在跟最快差距后面补「（新最快均速）」（破最快用时照旧只写「（新纪录）」）；
		        - 清理：复制通关纪录和总览页的最近几趟尾巴（平均均速 / 时间差 / 最快最慢 / 最近均速差）重复两遍 → 抽成 recentTailNote(recAvg, recSpd, recMin, recMax, Drive.bestTime, Drive.bestAvg) 共用，输出不变。
		        185. v3.6.0：第一百五十八轮 —— 新功能：最快均速创造时间（bestAvgWhen）：
		        - 到终点记成绩时，刷新最快均速顺手 Drive.bestAvgWhen = os.time()；清空通关纪录一起清，算有纪录的判断也算上；
		        - 复制通关纪录「最快均速：…」行尾带「 · 月-日 时:分」；诊断报告通关纪录行尾加「 最快均速时间=…」（没有就「—」）；
		        - 存档 records 一起存 / 读 bestAvgWhen（校验 0 < 时间戳 < 4000000000，坏值或旧存档没字段不动）。
		        184. v3.5.9：第一百五十七轮 —— 补全：连续破纪录趟数进到终点通知和开车页 + 合并界面缓冲表：
		        - 到终点通知 AD.finishBrief 破纪录且连续破 2 趟以上时，在「（新纪录）」后面带「 · 连续破纪录 N 趟」；
		        - 开车页「上一趟到终点」行尾同样（只在这次破纪录且连续破 2 趟以上时带）；
		        - 清理：uiLinesBuf 和 hudPreNames 两张顶层缓冲表合并成一张 uiScratch = { lines = {}, preNames = {} }，再省 1 个顶层 local 名额。
		        183. v3.5.8：第一百五十六轮 —— 新功能：连续破纪录趟数（bestStreak）：
		        - 到终点记成绩时：破最快用时 Drive.bestStreak +1，没破（含平最快）清零；清空通关纪录一起清；
		        - 连续破纪录 2 趟以上：复制通关纪录最快用时行尾、总览页通关最快行尾标「 · 连续破纪录 N 趟」；诊断报告通关纪录行尾加「 连续破纪录=N」；
		        - 存档 records 一起存 / 读 bestStreak（0 合法，坏值或旧存档没字段不动）；
		        - 清空通关纪录按钮的判断也算上 bestStreak > 0。
		        182. v3.5.7：第一百五十五轮 —— 新功能：最近平均均速标出跟最快均速差多少 + 合并速度格式化缓存：
		        - 新功能：复制通关纪录和总览页的最近平均用时行尾再带「 · 最近均速（比最快均速慢/快 x 格/秒）/（平最快均速）」（用 avgGapNote，没最快均速就不拼）；
		        - 清理：fmtSpeed 的两个缓存 local（fmtSpeedLastV / fmtSpeedLastS）并成一张 fmtSpeedCache 表，再省 1 个顶层 local 名额。
		        181. v3.5.6：第一百五十四轮 —— 补全：最近最快 / 最慢用时也进开车页和诊断报告 + 清掉顶层 local 超限隐患 + 去重：
		        - 补全：开车页「最近几趟」行尾也带「 · 最快 … / 最慢 …」；诊断报告通关纪录行尾加「 最近最快=… 最近最慢=…」（没有就「—」）；
		        - 修复：顶层 local 已经顶到 200 个上限（再加一个新函数 luac 直接报 too many local variables），把 recentStats 的 7 个缓存局部变量合并成一张 _recCache 表、fmtWhen 的 2 个合并成 _whenCache 表，腾出 7 个名额；
		        - 优化：recentStats 遇到空表 / 非表时把缓存里对旧 recent 表和旧字符串的引用一起放掉，清空纪录后不再一直拉着旧表；
		        - 清理：复制通关纪录和总览页里重复的最快 / 最慢拼接抽成 recentRangeNote(minSec, maxSec) 共用。
		        180. v3.5.5：第一百五十三轮 —— 新功能：最近几趟最快 / 最慢用时 + 优化总览预装名单缓冲 + 修复读档清掉确认计时：
		        - 新功能：复制通关纪录和总览页的「最近平均用时」行尾多带「 · 最快 1:40 / 最慢 2:00」（至少两条且用时不同才拼）；recentStats 顺手在同一次循环里算最快 / 最慢并一起缓存，不多扫一遍；
		        - 优化：buildHudText 列已开预装项名字的临时表改成复用缓冲表（原来每 0.5 秒新建一张）；
		        - 修复：ConfigApply 读档恢复 records 后重置 Drive.clearArmAt，免得读档前刚点过一次「清空通关纪录」、读档后 6 秒内再点一下直接把刚读出来的纪录清掉。
		        179. v3.5.4：第一百五十二轮 —— 优化：最近几趟平均统计去掉重复扫描 + 新功能「最近平均用时比最快差多少」+ 清理旧封装：
		        - 新增：复制通关纪录和总览页的「最近平均用时」行尾标出跟最快纪录的差距（比最快慢/快 分:秒 / 平最快，用 driveGapNote，没最快纪录就不拼）；
		        - 优化：BuildReport / 复制通关纪录 / 总览页的最近平均用时和平均均速改成一次 recentStats 同时拿（原来分两次调，第二次还要再逐条比对缓存）；
		        - 清理：合并调用后没人用的 recentAvgSecs / recentAvgSpeed 薄封装删除；DriveClearRecords 清完顺手重置 Drive.clearArmAt。
		        178. v3.5.3：第一百五十一轮 —— 优化：「清空通关纪录」没纪录时不用点两次：
		        - 抽出 driveHasRecords() 共用判断补上 lastAvg / bestWhen；DriveClearRecordsAsk 发现本来就没纪录就直接返回「本来就没有通关纪录」（不再先提示再点一次）；
		        - 按钮回调这时弹「没纪录可清」，不再误弹「清好了」。
		        177. v3.5.2：第一百五十轮 —— 优化：最近平均用时 / 平均均速合并成 recentStats 并加缓存：
		        - 总览每 0.5 秒刷一次原来都要对最多 5 条字符串重跑 match，现在 recent 表 / 条数 / 每条内容都没变就直接用上次结果；变了（含同表里改了一条）立刻重算。
		        176. v3.5.1：第一百四十九轮 —— 完整诊断报告的通关纪录一段补上「最近平均均速=」：
		        - 用 recentAvgSpeed 读最近几趟均速求平均，行尾拼「 最近平均均速=59」；读不出就「—」。
		        175. v3.5.0：第一百四十八轮 —— 最近平均用时那一行再拼平均均速：
		        - 新增 recentAvgSpeed(recent) 从每条「均速 60」读出来求平均；复制通关纪录的「最近平均用时：2:07 · 均速 59 格/秒」和总览「最近 2 趟平均用时：2:07 · 均速 59 格/秒」都带上。
		        174. v3.4.9：第一百四十七轮 —— 完整诊断报告的通关纪录一段补上「上一趟均速=」：
		        - 行尾拼「 上一趟均速=50」（整数，没有就「—」）。
		        173. v3.4.8：第一百四十六轮 —— 「复制通关纪录」的上一趟行也括注跟最快均速的差距：
		        - 差距判断抽成 avgGapNote(lastAvg, bestAvg)，总览和复制通关纪录共用；复制文本上一趟均速后面多「（比最快均速慢 x 格/秒）/（平最快均速）」。
		        172. v3.4.7：第一百四十五轮 —— 总览页「上一趟均速」后面括注跟最快均速的差距：
		        - 均速越高越好：上一趟低于最快均速 0.5 以上拼「（比最快均速慢 x 格/秒）」，高于 0.5 以上拼「（比最快均速快 x 格/秒）」，差不多拼「（平最快均速）」；没有最快均速就不拼。
		        171. v3.4.6：第一百四十四轮 —— 新功能「清空通关纪录要点两次确认」：
		        - 新增 DriveClearRecordsAsk()：第一次点只记下时间（Drive.clearArmAt）并提示「6 秒内再点一次就清掉」，6 秒内再点才真调 DriveClearRecords；超时重新点。
		        - 开车页清空按钮回调改用 DriveClearRecordsAsk()，第一次点弹「再点一次确认清空」。
		        170. v3.4.5：第一百四十三轮 —— 完整诊断报告的通关纪录一段补上「最近平均=」：
		        - 用 recentAvgSecs 算最近几趟平均用时，拼「 最近平均=2:07」；读不出就「—」。
		        169. v3.4.4：第一百四十二轮 —— 总览页「本趟」行尾补上粗估还要多久到终点：
		        - 按「已开秒数 × 剩余格数 ÷ 已跑格数」算，拼「 · 粗估还要 分:秒」；已跑 / 剩余不超过 1 格或 Road.len 无效就不拼。
		        168. v3.4.3：第一百四十一轮 —— 完整诊断报告的通关纪录一段也带最快纪录时间：
		        - BuildReport 的「通关纪录：…」行尾拼「 纪录时间=月-日 时:分」（用 fmtWhen，没时间就不拼）。
		        167. v3.4.2：第一百四十轮 —— 总览页「通关最快」行尾也带最快纪录时间：
		        - 新增 fmtWhen(ts)（同一时间戳缓存，不重复调 os.date）；总览拼「 · 记录于 月-日 时:分」，复制通关纪录改用同一个 fmtWhen。
		        166. v3.4.1：第一百三十九轮 —— 新功能「通关纪录记下最快是什么时候跑的」：
		        - 破纪录时 Drive.bestWhen = os.time()，清空纪录一起清，存档 records.bestWhen 跟着存 / 读；
		        - DriveRecordsText 的最快用时行尾拼「 · 月-日 时:分」。
		        165. v3.4.0：第一百三十八轮 —— 总览页也显示最近几趟平均用时：
		        - buildHudText 在「通关最快」下面加一行「最近 2 趟平均用时：2:07」；recent 读完算不出就不加。
		        164. v3.3.9：第一百三十七轮 —— 开车页「最近几趟」行尾也带平均用时：
		        - buildDriveText 的「最近几趟：…」后面拼「 · 平均用时 2:07」；计算抽成 recentAvgSecs(recent)，复制通关纪录和开车页共用。
		        163. v3.3.8：第一百三十六轮 —— 新功能「复制通关纪录」里显示最近几趟平均用时：
		        - DriveRecordsText 在「最近几趟」下面加一行「最近平均用时：分:秒」，从 recent 每条开头的时间（分:秒 或 时:分:秒）读出来求平均；读不出就跳过。
		        162. v3.3.7：第一百三十五轮 —— 「复制通关纪录」的上一趟行也带均速：
		        - DriveRecordsText 上一趟行变成「上一趟：4:00（比最快慢 1:54） · 均速 50 格/秒」；没有上一趟均速就不拼。
		        161. v3.3.6：第一百三十四轮 —— 总览页「通关最快」那行的上一趟后面补上均速：
		        - 有上一趟且有上一趟均速时，行尾拼「 · 上一趟均速 x 格/秒」。
		        160. v3.3.5：第一百三十三轮 —— 总览页「本趟」那行的已跑距离后面括注全程进度：
		        - 拼成「本趟已跑 50 格（全程 4%）」，按已跑 ÷ Road.len 算、封顶 100%；Road.len 无效就不拼括号。
		        159. v3.3.4：第一百三十二轮 —— 上一趟用时 / 均速跟着存档走：
		        - ConfigSave 的 records 多存 lastTime / lastAvg；ConfigApply 读档时校验（用时 0~86400、均速 0~100000）后恢复，重新注入后总览和复制通关纪录里的「上一趟」还在。
		        158. v3.3.3：第一百三十一轮 —— 总览页「本趟」那行补上本趟已跑距离：
		        - 均速后面拼「 · 本趟已跑 x 格」（跟均速同一个 runDist，Road 或起点没拿到就不拼）。
		        157. v3.3.2：第一百三十轮 —— 优化：三处「跟最快差多少」的判断合并成一个 driveGapNote：
		        - 总览「通关最快」、复制通关纪录、到终点通知原来各写一遍同样的慢 / 快 / 平判断，现在都调 driveGapNote(lastT, bestT)，输出文字不变。
		        156. v3.3.1：第一百二十九轮 —— 总览页「本趟」那行补上本趟均速：
		        - 跑着时按「(Road.s - Drive.startS) ÷ 已开秒数」算出本趟均速，行尾拼「 · 本趟均速 x 格/秒」；路网或起点没拿到就不拼。
		        155. v3.3.0：第一百二十八轮 —— 到终点通知里也带跟最快的差距：
		        - finishBrief 没破纪录时括注「（比最快慢 分:秒）/（平最快）」；破纪录照旧「（新纪录）」。
		        154. v3.2.9：第一百二十七轮 —— 「复制通关纪录」文本也带上一趟和差距：
		        - DriveRecordsText 在「已到终点」后加一行「上一趟：分:秒（比最快慢 / 比最快快 / 平最快）」；没有上一趟就不加。
		        153. v3.2.8：第一百二十六轮 —— 总览页「本趟」那行补上当前车速：
		        - 行尾多「 · 当前车速 x 格/秒」（Car.speed 是数字才拼，车速每秒在变）。
		        152. v3.2.7：第一百二十五轮 —— 总览页上一趟后面括注跟最快的差距：
		        - 上一趟比最快慢 1 秒以上拼「（比最快慢 分:秒）」，快 1 秒以上拼「（比最快快 分:秒）」，差不多就拼「（平最快）」。
		        151. v3.2.6：第一百二十四轮 —— 总览页「通关最快」那行补上「 · 上一趟 分:秒」：
		        - 有通关最快且有上一趟用时（Drive.lastTime）时拼在「已到终点 N 趟」后面；没上一趟就不拼。
		        150. v3.2.5：第一百二十三轮 —— 新功能「完整诊断报告带通关纪录」：
		        - BuildReport 在 Drive 行下面加「通关纪录：最快=… 最快均速=… 极速=… 趟数=… 上一趟=… 最近=…」，复制完整诊断报告发回来能一起看。
		        149. v3.2.4：第一百二十二轮 —— 总览页「本趟」那行补上当前弯道限速：
		        - 自动开车跑着且 Drive.limit > 0 时，行尾多「 · 当前弯限速 x 格/秒」；没限速值就不拼。
		        148. v3.2.3：第一百二十一轮 —— 总览页预装功能那行列出开着的项名：
		        - 在「预装功能：已开 N 项 / 检测到 M 项」后面接「 · 已开：名字1、名字2」；没开的不列。
		        147. v3.2.2：第一百二十轮 —— 新功能「总览页显示预装功能开了几项」：
		        - buildHudText 在「车穿墙…」下面加一行「预装功能：已开 N 项 / 检测到 M 项」（只数已检测到的项里开着几个）。
		        146. v3.2.1：第一百一十九轮 —— 新功能「预装功能全部关闭」按钮：
		        - 预装功能页说明下面加「全部关闭预装功能」按钮；PreAllOff 先数几项开着，再走 PreStopAll 关掉并摆回界面开关；
		        - 提示「已关闭 N 项预装功能」或「预装功能本来就全是关的」。
		        145. v3.2.0：第一百一十八轮 —— 新功能「总览页本趟实时用时 / 当前最高速度」：
		        - 自动开车跑着时，buildHudText 在「自动开车…」下面多一行「本趟：已开 分:秒 · 当前最高 x 格/秒」；没跑着不占行。
		        144. v3.1.9：第一百一十七轮 —— （修）「清空通关纪录」判定补全：
		        - 只有历史极速 / 最近几趟 / 本趟最高速度时原来不算「有纪录」，按钮会提示「本来就没有通关纪录」也不清存档；现在一起算进去；
		        - 按钮说明同步改成「清掉最快用时 / 最快均速 / 历史极速 / 到终点趟数 / 最近几趟」。
		        143. v3.1.8：第一百一十六轮 —— 总览页「通关最快」那一行补上历史极速：
		        - 有历史极速时拼成「通关最快：2:05 · 均速 67 格/秒 · 历史极速 140 格/秒 · 已到终点 3 趟」；没历史极速就不拼这一段。
		        142. v3.1.7：第一百一十五轮 —— 新功能「复制通关纪录」：
		        - 新增 DriveRecordsText() 拼出最快用时 / 最快均速 / 历史极速 / 趟数 / 最近几趟（没纪录就「还没有通关纪录」）；
		        - 「开车」页加「复制通关纪录」按钮，点一下进剪贴板（setclipboard 不可用就提示复制失败）。
		        141. v3.1.6：第一百一十四轮 —— 新功能「本趟最高速度 / 历史极速」：
		        - 自动开车跑着时每帧顺手比一次 Car.speed（AD.noteTopSpeed），记本趟最高车速和本次注入历史极速；
		        - 「开车」页多一行显示；历史极速跟着配置存档保存 / 读取；「清空通关纪录」一起清掉。
		        140. v3.1.5：第一百一十三轮 —— 总览页显示通关最快纪录 + 只有 1 趟也显示「最近几趟」：
		        - buildHudText 在终点距离下加一行「通关最快：分:秒 · 均速 x 格/秒 · 已到终点 N 趟」（有最快用时才显示）；
		        - 开车页「最近几趟」不再要求至少 2 趟，1 趟也显示。
		        139. v3.1.4：第一百一十二轮 —— 新功能「到终点通知带成绩」：
		        - 到终点自动停稳的通知文案前加上本趟用时、均速、破纪录标「（新纪录）」（AD.finishBrief）；
		        - 没记到用时（比如不是正常到终点）就保持原本文案。
		        138. v3.1.3：第一百一十一轮优化 —— 诊断页「Tune 的几块」按表缓存 + 反作弊报告排序去闭包：
		        - Car.tune 还是同一张表就复用上次排好的键表，不再每 0.5 秒 pairs + table.sort 一遍；换了 Tune 表才重排；
		        - Wish.ac.reportLines 按类型计数的排序比较函数提成固定 acKindLess（Wish.ac.reportCmp），0 / 1 条不排。
		        137. v3.1.2：第一百一十轮 —— 「最近 5 趟成绩」也跟着存档走：保存配置时一起存进 records.recent，下次读档恢复（只收字符串、最多留最后 5 条，旧存档没这个字段就不动）。
		        136. v3.1.1：第一百零九轮 —— 新功能「最近 5 趟成绩」+ 清空纪录同步清存档：
		        - 每次到终点记一条「分:秒（均速 x）」，最多留最近 5 趟，「开车」页多一行「最近几趟：…」；
		        - 「清空通关纪录」按钮除了清内存，还会把存档里的 records 一起清掉（存档文件存在才顺手保存），下次读档不再冒出来。
		        135. v3.1.0：第一百零八轮 —— 新功能「剩余时间粗估」：
		        - 自动开车跑着时，按这一趟平均速度（已走路程 ÷ 已用时间）粗估到终点还要多久，显示在「开车」页；
		        - 只在刷新「开车」页文字时算，平时零开销；还没走够或已到终点就不显示。
		        134. v3.0.9：第一百零七轮 —— 新功能「清空通关纪录」：
		        - 「开车」页加按钮，一键清掉最快用时 / 最快均速 / 到终点趟数 / 上一趟用时均速显示（DriveClearRecords）；
		        - 只清内存里的纪录，不动存档文件（存档里旧的 records 要等下次点保存配置才会被覆盖）。
		        133. v3.0.8：第一百零六轮 —— 通关最快纪录跟着存档走：保存配置时把最快用时 / 最快均速 / 到终点趟数一起写进 records；下次注入自动读档恢复（旧存档没 records 就保持现状）。
		        132. v3.0.7：第一百零五轮 —— 通关计时扩展（均速 / 趟数）+ 关「到终点自动停」也记录：
		        - DriveStart 记 startS；到终点时算这一趟均速（路网距离 ÷ 用时）和本次注入最快均速，显示到「开车」页；
		        - 关着「到终点自动停」时到达终点也先记下用时 / 均速（同一趟只记一次）；记「已到终点 N 趟」。
		        131. v3.0.6：第一百零四轮 —— 新功能「通关计时 / 最快纪录」：
		        - 到终点自动停稳（AD.lightStop）时记下这一趟用时（上一趟用时 + 本次注入里的最快纪录，破纪录标「新纪录」）；
		        - 「开车」页多一行显示；同一趟只记一次，重新开车会清掉本趟标记；只放内存，不写存档。
		        130. v3.0.5：第一百零三轮优化 —— PreProbe 一轮里 preOwnRun（找 Workspace.Runs\<UserId>，2 个 pcall）只找一次：
		        - 10 个预装项探测原来各自找一次（未命中项最多 10 次 × 2 个 pcall / 秒），现在一轮共用一个结果，新一轮开头重置。
		        129. v3.0.4：第一百零二轮优化 —— orDash 收到字符串直接返回，不再白调 tostring：
		        - 全脚本 32 处调用（诊断 / 总览等每 0.5 秒多次拼），空值照旧「—」，非字符串照旧 tostring。
		        128. v3.0.3：第一百零一轮优化 —— buildDiagText 里模块备注 / 预装项名字·依据·方法本身就是字符串就直接用，不再每次 tostring：
		        - 每 0.5 秒拼诊断少调十来次 tostring；非字符串照旧 tostring 兜底。
		        127. v3.0.2：第一百轮优化 —— keysOf 排序比较函数提出来只建一次，可传入复用表原地清空：
		        - buildDiagText 每 0.5 秒拼「Tune 的几块」用 Car.tuneKeysBuf 复用，不再每次新建表 + 新建排序闭包。
		        126. v3.0.1：第九十九轮优化 —— fmtSpeed 速度没变时不再重复 string.format：
		        - 缓存上次的速度值和格式化好的「xx 格/秒」串，速度一样直接返回（总览 / 车速两块每 0.5 秒都会调）。
		        125. v3.0.0：第九十八轮优化 —— 地图指纹 roadSignature 的 parts 表复用、PlaceId 字符串缓存：
		        - Road.sigParts 原地清空复用（原来每 1.6 秒新建一张表）；PlaceId 没变时不再 tostring 一次。
		        124. v2.99.0：第九十七轮优化 —— 反作弊快照不再对本来是的数字的值白调 tonumber：
		        - vel（xSnapCar 回来的 Magnitude）、Car.speed、Road.s 是数字就直接用，字符串 / 其它才 tonumber 兜底。
		        123. v2.98.0：第九十六轮优化 —— refreshCar 不再重复读角色 / SeatPart：
		        - getHumanoid(chrIn) 可传入 refreshCar 已读好的 Character；hm.SeatPart 每拍只读一次，inSeat 和座位兜底共用。
		        122. v2.97.0：第九十五轮优化 —— 座位名兜底判断按「座位 + 名字」缓存，结果没变就不再 lower/find：
		        - refreshCar 里 SeatPart 兜底段缓存 Car.seatHint；同一张座位、名字没变直接用上次结果，换座位或改名才重算。
		        121. v2.96.0：第九十四轮优化 —— refreshCar 判主驾不再重复调一遍 chassisOk：
		        - ch 是 getChassis 刚验过的有效车壳；直接比 st.chassis == ch，相等就是主驾，省掉重复的 isInst / Parent 两次 pcall。
		        120. v2.95.0：第九十三轮优化 —— 路障文件夹名判断走名字备忘，不再每次 lower(tostring(inst.Name))：
		        - 新增 Lib.xHazardFolderHit(inst)，用 Lib.xNameMemo(inst.Name).l 判 HAZARD_FOLDER_WORDS；扫图里那处直接调它。
		        119. v2.94.0：第九十二轮优化 —— 认怪读属性 / 标签时不再每次白调 tostring：
		        - attrHit 属性名是字符串直接用、布尔值直接 "true"/"false"、其它照旧 tostring；tagHit 标签名字符串直接 lower。
		        118. v2.93.0：第九十一轮优化 —— 扫图判别时名字字符串不再每次白调 tostring：
		        - Lib.xScanSelfRun 判「是不是自己这一局的记录」、Lib.xScanUnderRuns 判「父级叫不叫 Runs」：名字本来就是字符串就直接比，不是才 tostring 兜底。
		        117. v2.92.0：第九十轮优化 —— 反作弊信号触发时 recent / Diag.rec 沿用同一个 t：
		        - Wish.ac.fire 里 a.recent(3, t)、Diag.rec(..., t)；t 还是 cur.t or now()，没 cur.t 时照旧回退 now()。
		        116. v2.91.0：第八十九轮优化 —— gameGasAutoOn 扫屏文字不再每条白调 tostring / lower：
		        - 字符串直接用，只在没看到中文「气体」时才转小写找 gas；气体和 0.99 都看到了就提前 break。
		        115. v2.90.0：第八十八轮优化 —— 诊断事件沿用算好的时间，不再每次再调 now()：
		        - Diag.rec(kind, from, to, note, tIn) 加可选时间；Diag.tick 记变化事件传这一拍的 t，Diag.err 记「错误」事件传 lastErrAt 同一个 tErr。
		        114. v2.89.0：第八十七轮优化 —— 反作弊写入记录满 24 条后不再每次新建表：
		        - Wish.ac.write 把要被挤掉的最旧条目表拿出来复用（改 t / what / pos / anchor 再挂回末尾）；顺序和 24 条上限不变。
		        113. v2.88.0：第八十六轮优化 —— refreshCar 每 0.2 秒不再白调两次 tostring / 一次 lower：
		        - 车名 / 开局状态本来就是字符串时直接用；开局状态没变时不再重算 runStateLower。
		        112. v2.87.0：第八十五轮优化 —— refreshCar 每秒的属性串不再新建表、不再调两遍 now()：
		        - attrsOf 加可选 out 参数原地清空复用；refreshCar 先算一次 tAttr，到点直接记它，属性表用 Car.attrsBuf 轮换复用。
		        111. v2.86.0：第八十四轮优化 —— hasRecent / recent 不再各自调一遍 now()：
		        - Wish.ac.tick 调 hasRecent("调CarController.reset", 0.6, t) / recent(3, t) 把同一个 t 传进去；两个函数签名加 tIn，用 tIn or now()，不传参照旧自己取。
		        110. v2.85.0：第八十三轮优化 —— 反作弊快照 buf.t 不再调第二遍 now()：
		        - Wish.ac.tick 调 a.snapshot(a.snapA/B, t) 把算好的时间传进去；snapshot(into, tIn) 用 tIn or now()，不传参照旧自己取。
		        109. v2.84.0：第八十二轮优化 —— 诊断快照到点时不再调第二遍 now()：
		        - Wish.ac.tick 调的 pcall(Diag.tick, t) 把自己刚算好的时间传进去；Diag.tick(tIn) 用 tIn or now()，不传参照旧自己取。
		        108. v2.83.0：第八十一轮优化 —— 反作弊快照到点时不再调两遍 now()：
		        - DriveTick 到点后把算好的时间传给 Wish.ac.tick(tIn)，ac.tick 用 tIn or now()；不传参的测试 / 别处照旧自己取。
		        107. v2.82.0：第八十轮优化 —— 扫描全关着且已清干净时 TickScan 直接返回：
		        - 不再每 0.2 秒调一次 now()、重算 0.4/0.8 秒间隔、重复写「没开扫描」等字段；有残留（marks / 列表非空 / 状态字不对）照旧进去清一遍。
		        106. v2.81.0：第七十九轮优化 —— 氮气 / 调校检查全关着时不再每两拍白调一次 now()：
		        - xTickBody 里 if tickN % 2 == 0 加上条件 and (Cfg.boost or Cfg.tuneOn or Pre.wantBoost or G.boostTune)；全关着直接不进去，有开的或要还原调校照旧每 0.3 秒检查一次。
		        105. v2.80.0：第七十八轮优化 —— 进度悬浮窗关着且没建过时不再每拍白 pcall HudProgUpdate：
		        - xTickBody 用 if Cfg.hudProg or HudProg.gui then 守卫；开着或有窗口（窗口被删要自愈清理）照旧进。
		        104. v2.79.0：第七十七轮优化 —— scanGui 刷新一次不再调两次 now()：
		        - 先取 tNow = now()，缓存判断和 GuiCache.at 记录都用它，逻辑和 0.15 秒缓存不变。
		        103. v2.78.0：第七十六轮优化 —— 没有写入日志时 hasRecent / recent 不再每 0.09 秒白调 now()：
		        - Wish.ac.hasRecent：writeLog 为空直接 false；
		        - Wish.ac.recent：复用缓冲表清空后直接返回，不扫空日志；有日志时逻辑不变。
		        102. v2.77.0：第七十五轮优化 —— 反作弊快照每 0.09 秒的 4 次 pcall 合成 1 次：
		        - 新增固定函数 Lib.xSnapCar(ch)：一次读出 Position / AssemblyLinearVelocity / Magnitude / Anchored；
		        - Wish.ac.snapshot 正常走 pcall(Lib.xSnapCar, ch)，只有它抛错才退回原来逐项 pcall 的慢路径（结果和旧版一致）。
		        101. v2.76.0：第七十四轮优化 —— 快照 / 总览里顺手省掉两次没必要的调用：
		        - Wish.ac.snapshot 的 buf.run：Car.runState 本来就是字符串，不再每 0.09 秒 tostring 一次；
		        - buildHudText：now() 挪进「有上一次提醒」分支里，没提醒时不再每 0.5 秒白调一次。
		        100. v2.75.0：第七十三轮优化 —— 9 个界面文本构建函数不再每拍新建 lines 表：
		        - buildHudText / buildDriveText / buildSpeedText / buildEspText / buildCarClipText / buildWishDriveText / buildWishText / buildMiscText / buildDiagText 这 9 个共用 uiLinesBuf，每次开头原地清空复用（buildWishCfgText 本来就直接拼串，没有 lines 表）。
		        99. v2.74.0：第七十二轮优化 —— 预装探测 PreProbe 每秒不再新建 labels / buttons 两张表和全部按钮条目表：
		        - labels / buttons 存到 Pre._labels / Pre._buttons 原地清空复用；按钮条目表按下标复用，数量变少时把多余的清掉。
		        98. v2.73.0：第七十一轮优化 —— DriveTick 开头不再每帧 tonumber 一次、也不再每帧读 4 次 Wish.ac：
		        - dt 本来就是数字时直接用，字符串 / 其它照旧 tonumber(dt) or 0.016；
		        - 反作弊那段的 Wish.ac 收进本地变量 ac 再判断 / 调用。
		        97. v2.72.0：第七十轮优化 —— 预装状态字内容没变就不再重写：
		        - UI.step 每 2 秒对每个预装项调 status() 并 pcall(Lib.xSetDesc, ...)；现在把上次写的内容记在 refs.lastStat，一样就跳过 xSetDesc，变了或第一次照旧写。
		        96. v2.71.0：第六十九轮优化 —— 自动开车正常跑着时后台不再每拍白调 AutoResumeTick：
		        - xTickBody 的守卫加上 not Drive.running and not Drive.endStopping（AutoResumeTick 开头本来就对这两种情况直接 return）；
		        - 跑着 / 到终点收尾时直接跳过，没在跑（armed）或 endLatched 照旧进去看要不要再开。
		        95. v2.70.0：第六十八轮优化 —— PreTick 不再每拍调 20 次小函数 active()：
		        - 原来循环里 10 个预装项各调一次 active(d)，下面 10 个分支再各调一次 active(x)；
		        - 现在直接判断 detected == true and on == true（判定规则完全一样，保留 == true 严格比较），删掉没人用的 active 函数。
		        94. v2.69.0：第六十七轮优化 —— 后台循环里撞碎循环和车穿墙关着时也不再每拍白 pcall：
		        - WishTick：Cfg.smashAuto 为真或撞碎有状态（running / 脏 phase / targets 为空或非空 / 非零 idx）才调；
		        - CarNoClipTick：Cfg.carNoclip / 路由底行驶且自动开车 / NoClip.auto 任一为真才调（NoClip.auto 残留照旧进去还原）。
		        93. v2.68.0：第六十六轮优化 —— 后台 0.2 秒循环里几步关着的功能不再每拍白 pcall：
		        - 终点高亮 / 路线黄线：关着且没残留（on / folder / 脏 msg）才跳过，有残留照旧进去收尾；
		        - 去雾保活：Cfg.noFog 为假直接不调；自动再开：Cfg.autoDrive 且 Drive.armed 才调；油门钩子：autoDrive / autoGas / Pre.needHook / G.readHooked 任一为真才调（readHooked 为真照旧卸钩）。
		        92. v2.67.0：第六十五轮优化 —— 终点高亮停着时不再每拍调 fmtMeters、关着时不再重复写「关着」：
		        - FinishMarkTick 缓存上次剩余格数 rem，剩余没变连 fmtMeters（string.format）都不调，标签销毁时清掉 rem 照旧重建；
		        - FinishMarkTick / RouteLineTick 关着分支的 msg 已经是「关着」就不重复写。
		        91. v2.66.0：第六十四轮优化 —— 反作弊快照里不再每 0.09 秒白调一次 Diag.tick：
		        - Diag.tick 本来 0.25 秒才采一次，但 Wish.ac.tick 每 0.09 秒都 pcall 它；现在先用 t - Diag.lastTickAt >= 0.25 挡掉，到点或第一次才调，出错记「诊断快照」照旧。
		        90. v2.65.0：第六十三轮优化 —— DriveTick 的速度上限计算不再每帧白算：
		        - 原来每帧都读 Cfg.speedCap、比 Cfg.stealth / stealthSpeed，最后才判断「在开车或开了自动油门」；现在先判断这两个前提和 Car.has，真要用时再算 cap。
		        89. v2.64.0：第六十二轮优化 —— PreTick 里听令 / 手刹的 override 和说明文案值没变就不重复写：
		        - 听令开着：有警告文字时 override 已经是「减速听令」就不重复赋值，说明文字一样才跳过；没警告文字清 override / 写「不刹」同样先比再写；
		        - 手刹开着：override「拉手刹」、说明「CarInput override 接管中」一样才跳过；手刹没开且 override 已经是 nil 就不重复清；没开项循环里的 listen / handbrake override 清理也先判非空。
		        88. v2.63.0：第六十一轮优化 —— 撞碎空闲时不再每拍白调 SmashTick、也不再空写状态：
		        - WishTick 每拍先看 Wish.smash：running / phase 不是 idle / targets 非空 / idx 不是 0 才 pcall(SmashTick)，否则直接跳过；
		        - SmashTick 没在跑的分支里 phase 不等于 idle 才写、idx 不是 0 才清，空表复用照旧。
		        87. v2.62.0：第六十轮优化 —— PreTick 未打开的预装项不再每拍重复写 ui / lastFire：
		        - 后台 0.2 秒循环每拍都会跑 PreTick，对 10 个没开的项原来无条件写 d.ui 和 d.lastFire = 0；改成算出目标 ui 后不一样才写、lastFire 不是 0 才清，值没变就跳过；三档文案和清理行为照旧。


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

local VERSION = "3.8.29"
local TAG = "[不要停止助手]"
local STOPPED = false
local SIGNALS = {}

-- v3.8.9：执行器能不能读写存档统一看这一处（原来 AD.autoSaveRecords / DriveClearRecords / ConfigSave 各写一套）
local function cfgHasFs()
	return type(writefile) == "function" and type(readfile) == "function"
end

-- v3.8.13：报错文字统一清理（去掉 Lua 的 [string "chunk"]:行号: 前缀，空值兜底原因不明）
local function cleanErrText(v)
	local s = tostring(v or "")
	s = string.gsub(s, '^%[string "[^"]*"%]:%d+: ', '')
	if s == "" then
		return "原因不明"
	end
	return s
end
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

-- v3.0.1：速度没变就复用上次格式化好的串（总览 / 车速两块每 0.5 秒各调一次）
-- v3.5.7：两个缓存 local 并成一张表，再省 1 个顶层 local 名额
-- v3.7.4：改四槽缓存（最近四个速度值），速度页同时显示当前速度 / 本趟最高 / 历史极速时来回取不再互相顶掉缓存
local fmtSpeedCache = { v1 = nil, s1 = nil, v2 = nil, s2 = nil, v3 = nil, s3 = nil, v4 = nil, s4 = nil }
local function fmtSpeed(v)
	v = v or 0
	if fmtSpeedCache.v1 == v and fmtSpeedCache.s1 then
		return fmtSpeedCache.s1
	end
	if fmtSpeedCache.v2 == v and fmtSpeedCache.s2 then
		return fmtSpeedCache.s2
	end
	if fmtSpeedCache.v3 == v and fmtSpeedCache.s3 then
		return fmtSpeedCache.s3
	end
	if fmtSpeedCache.v4 == v and fmtSpeedCache.s4 then
		return fmtSpeedCache.s4
	end
	local s = string.format("%.0f 格/秒", v)
	fmtSpeedCache.v4, fmtSpeedCache.s4 = fmtSpeedCache.v3, fmtSpeedCache.s3
	fmtSpeedCache.v3, fmtSpeedCache.s3 = fmtSpeedCache.v2, fmtSpeedCache.s2
	fmtSpeedCache.v2, fmtSpeedCache.s2 = fmtSpeedCache.v1, fmtSpeedCache.s1
	fmtSpeedCache.v1, fmtSpeedCache.s1 = v, s
	return s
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

-- v3.3.2：同一套「上一趟跟最快差多少」的判断，原来三处各写一遍，合并到这里
local function driveGapNote(lastT, bestT)
	if lastT == nil or bestT == nil then
		return ""
	end
	local d = lastT - bestT
	if d > 1 then
		return "（比最快慢 " .. fmtTime(d) .. "）"
	elseif d < -1 then
		return "（比最快快 " .. fmtTime(-d) .. "）"
	end
	return "（平最快）"
end

-- v3.4.8：上一趟均速跟最快均速差多少（均速越高越好），总览和复制通关纪录共用
local function avgGapNote(lastAvg, bestAvg)
	if lastAvg == nil or bestAvg == nil then
		return ""
	end
	local d = bestAvg - lastAvg
	if d > 0.5 then
		return "（比最快均速慢 " .. string.format("%.0f", d) .. " 格/秒）"
	elseif d < -0.5 then
		return "（比最快均速快 " .. string.format("%.0f", -d) .. " 格/秒）"
	end
	return "（平最快均速）"
end

-- v3.3.8：把「最近几趟」里的一条（形如 "2:05（均速 60）" 或 "1:02:03（…）"）开头的时间读成秒数，读不出返回 nil
local function runEntrySecs(entry)
	if type(entry) ~= "string" then
		return nil
	end
	local h, m, sec = entry:match("^(%d+):(%d+):(%d+)")
	if h then
		return tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(sec)
	end
	local m2, s2 = entry:match("^(%d+):(%d+)")
	if m2 then
		return tonumber(m2) * 60 + tonumber(s2)
	end
	return nil
end

-- v3.5.2：最近几趟的平均用时（秒）和平均均速一起算，带缓存：recent 没变就不重复 match / 解析
-- v3.5.6：7 个缓存 local 合并成一张 _recCache 表（顶层 local 快到 Lua / Luau 的 200 个上限了，省出 6 个名额）
local _recCache = { tbl = nil, n = 0, secs = nil, speed = nil, minS = nil, maxS = nil, items = {} }
local function recentStats(recent)
	-- 没有条目时把缓存里对旧表的引用一起放掉（清空纪录后不再拉着旧 recent 和字符串不放）
	if type(recent) ~= "table" or #recent == 0 then
		-- v3.6.2：原地清空 items，不再每次没纪录时新建一张空表
		local c0 = _recCache
		c0.tbl, c0.n = nil, 0
		local items0 = c0.items
		for i = #items0, 1, -1 do
			items0[i] = nil
		end
		return nil, nil, nil, nil
	end
	local n = #recent
	local c = _recCache
	if recent == c.tbl and n == c.n then
		local same = true
		local items = c.items
		for i = 1, n do
			if recent[i] ~= items[i] then
				same = false
				break
			end
		end
		if same then
			return c.secs, c.speed, c.minS, c.maxS
		end
	end
	local sumSec, nSec, sumSpd, nSpd = 0, 0, 0, 0
	local minSec, maxSec = nil, nil
	for i = 1, n do
		local entry = recent[i]
		local secs = runEntrySecs(entry)
		if secs then
			sumSec = sumSec + secs
			nSec = nSec + 1
			-- v3.5.5：同一趟循环里顺手记最近最快 / 最慢用时，不多扫一遍
			if minSec == nil or secs < minSec then
				minSec = secs
			end
			if maxSec == nil or secs > maxSec then
				maxSec = secs
			end
		end
		if type(entry) == "string" then
			local spd = tonumber(entry:match("均速%s+(%d+)"))
			if spd then
				sumSpd = sumSpd + spd
				nSpd = nSpd + 1
			end
		end
	end
	local avgSec = nSec > 0 and (sumSec / nSec) or nil
	local avgSpd = nSpd > 0 and (sumSpd / nSpd) or nil
	c.tbl, c.n = recent, n
	local items = c.items
	for i = 1, n do
		items[i] = recent[i]
	end
	for i = n + 1, #items do
		items[i] = nil
	end
	c.secs, c.speed, c.minS, c.maxS = avgSec, avgSpd, minSec, maxSec
	return avgSec, avgSpd, minSec, maxSec
end

-- v3.5.6：最近几趟最快 / 最慢用时的提示文本，复制通关纪录、总览页、开车页共用（至少两条且用时不同才拼）
local function recentRangeNote(minSec, maxSec)
	if minSec ~= nil and maxSec ~= nil and maxSec > minSec then
		return " · 最快 " .. fmtTime(minSec) .. " / 最慢 " .. fmtTime(maxSec)
	end
	return ""
end

-- v3.6.1：最近几趟平均用时整段尾巴（平均均速 + 跟最快差多少 + 最快 / 最慢 + 最近均速差距），复制通关纪录和总览页共用
local function recentTailNote(recAvg, recSpd, recMin, recMax, bestTime, bestAvg)
	local spdGapTxt = recSpd and avgGapNote(recSpd, bestAvg) or ""
	return (recSpd and (" · 均速 " .. string.format("%.0f", recSpd) .. " 格/秒") or "") .. driveGapNote(recAvg, bestTime) .. recentRangeNote(recMin, recMax) .. (spdGapTxt ~= "" and (" · 最近均速" .. spdGapTxt) or "")
end


-- v3.4.2：最快纪录时间的「月-日 时:分」文本，同一个时间戳只调一次 os.date，换了才重算
-- v3.5.6：两个缓存 local 并成一张 _whenCache 表，再省 1 个顶层 local 名额
-- v3.6.6：改成多槽缓存（记最近几个时间），总览里最快均速时间和历史极速时间来回取时不再每次都重算
-- v3.8.0：两槽不够用——总览同时要最快时间 / 最快均速时间 / 历史极速时间 3 个不同时间戳，加上别处再取一个就互相顶掉每刷新全落空；改成四槽数组缓存
local _whenCache = { ts = {}, ss = {} }
local function fmtWhen(ts)
	if type(ts) ~= "number" or ts <= 0 then
		return ""
	end
	local c = _whenCache
	local cts, css = c.ts, c.ss
	for i = 1, 4 do
		if cts[i] == ts and css[i] ~= nil then
			return css[i]
		end
	end
	local ok, dStr = pcall(os.date, "%m-%d %H:%M", ts)
	local txt = (ok and type(dStr) == "string") and dStr or ""
	for i = 4, 2, -1 do
		cts[i], css[i] = cts[i - 1], css[i - 1]
	end
	cts[1], css[1] = ts, txt
	return txt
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

-- v3.0.2：排序比较函数提出来只建一次；out 可传入复用表（原地清空），不再每次新建
local function keyLess(a, b)
	return tostring(a) < tostring(b)
end
local function keysOf(t, out)
	out = out or {}
	for i = #out, 1, -1 do
		out[i] = nil
	end
	if type(t) ~= "table" then
		return out
	end
	for k in pairs(t) do
		out[#out + 1] = k
	end
	table.sort(out, keyLess)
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
	driveMode = "physics",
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

	-- v1.2 许愿功能
	spin = false,           -- 边跑边转（v2.1.0 起整辆车刚性转，物理接管时生效）
	spinSpeed = 360,        -- 转速，度/秒 90–1440
	spinBack = false,       -- v2.1.0：车头朝后（整辆车转 180 度，物理接管时生效）
	camThird = false,       -- v2.1.0：启用第三人称（相机放到车后）
	camDist = 30,           -- v2.1.0：相机距离（格）5–120
	camClip = false,        -- v2.1.0：相机穿墙（开=相机不打射线、能穿墙；关=撞墙拉回）
	underRoad = false,      -- v2.2.0：路底行驶（车翻 180° 钻到路面底下沿路开，物理接管时生效）
	underDepth = 12,        -- v2.2.0：路底深度（格）6–60
	drift = false,          -- 过弯漂移（v1.4，走 CarInput 手刹 + 方向 + 油门）
	flyAuto = false,        -- 飞天自动航行
	flyHeight = 80,         -- 飞行高度（格）20–600（v1.3 默认从 120 降到 80）
	flyLine = false,        -- v1.8：飞天直线飞向终点（false=沿路线飞）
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
	remotes = {},       -- name -> Instance
	-- PlaceId 白名单：官方页 PlaceId + 真机实测 PlaceId（都认）
	placeIds = { [116779912472448] = true, [107530102033104] = true },
}

-- 路线上的位置（part2 里刷）
local Road = {
	ok = false,
	len = 0,
	s = 0,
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
	pos = nil,
	inSeat = false,
	runState = "",
	tune = nil,
	attrs = "",
	msg = "没找到车",
}

-- 诊断（part2 里攒）
local Diag = {
	modules = {},     -- { {name=, ok=, path=, note=} }
	roadKeys = {},
	clientKeys = "",
	entityRows = {},
	remoteRows = {},
	tuneText = "",
	pathText = "",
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
	lastResetAt = 0,  -- v3.8.3：上次真正调 CarController.reset() 的时间（游戏 3 秒冷却）
	ticks = 0,
	startedAt = 0,
	lastMsg = "",
	limit = 300,      -- 这个弯当前允许的最高速度
	inputSteer = 0,   -- 输入接管模式下给 CarInput 用的转向
	-- v1.2
	inputThrottle = 1, -- 输入接管：这帧油门 0..1
	inputBrake = 0,    -- 输入接管：这帧刹车 0..1
	inputStuck = 0,    -- 输入接管：连续低速计数
	endLatched = false, -- 到终点自动停已触发（只在回到起点重置）
	endResetDone = false, -- v1.9.2：这一趟到终点后已经 reset 过一次车的位置
	autoSaved = false, -- v3.8.5：这一趟到终点的成绩已经自动存盘
	autoSaveTried = false, -- v3.8.9：这一趟到终点试过自动保存没（区分「没试过」和「试了失败」）
	autoSaveWhy = "",      -- v3.8.9：自动保存失败原因（成功或没试过为空）
	autoSaveManual = false, -- v3.8.10：自动保存失败后手动点保存配置成功补存过
	clearSaveWhy = "", -- v3.8.12：清空通关纪录后写回存档失败的原因（成功保存 / 读档后清空）
	endResetPending = false, -- v3.8.3：到终点 reset 撞上 3 秒冷却，等冷却完自动补
	endResetRetryAt = 0, -- v3.8.3：补 reset 的最早时间
	endResetMsg = "",
	-- v3.0.6 新功能：到终点停稳时记下这一趟用时和最快纪录（只在本次注入里记）
	lastTime = nil,      -- 上一趟到终点用时（秒）
	lastMap = nil,       -- v3.8.15：上一趟在哪个地图跑的（Shared.Config.Map.Id，算勋章用）
	bestTime = nil,      -- 目前最快一趟用时（秒）
	bestNew = false,     -- 上一趟是不是刷新了最快纪录
	bestStreak = 0,      -- v3.5.8：连续破最快纪录的趟数（跑一趟更慢的清零）
	bestStreakBest = 0,  -- v3.8.1：历史最高连续破最快纪录趟数（只涨不降，清空纪录才清）
	bestAvgWhen = nil,   -- v3.6.0：最快均速是什么时候跑出来的（os.time 时间戳）
	avgStreak = 0,       -- v3.6.4：连续刷新最快均速的趟数（均速没刷新或没算出均速的清零）
	avgStreakBest = 0,   -- v3.6.6：历史最高连续刷新最快均速趟数（只涨不降，清空纪录才清）
	timeRecorded = false,-- 这一趟已经记过用时（防重复记）
	-- v3.0.7 计时扩展：起跑路网位置 / 上一趟均速 / 最快均速 / 到终点趟数
	startS = nil,
	lastAvg = nil,
	bestAvg = nil,
	avgNew = false,
	runCount = 0,
	totalTime = 0,     -- v3.8.4 新功能：所有计时趟的累计用时（秒）
	timedRuns = 0,     -- v3.8.4 新功能：计入 totalTime 的趟数（旧存档没累计字段时从新版跑的趟开始记）
	worstTime = nil,   -- v3.8.6 新功能：最慢一趟用时（秒，只统计 3.8.6 起有记录的计时趟）
	worstWhen = nil,   -- v3.8.6 新功能：最慢用时是什么时候跑出来的（os.time 时间戳）
	worstRuns = 0,     -- v3.8.6 新功能：最慢用时统计覆盖的计时趟数（老存档没这个字段时从新版跑的趟开始记）
	worstNew = false,  -- v3.8.8：上一趟是不是刷新了最慢用时（通知 / 纪录用来标「这趟刷新最慢」）
	recent = {},       -- v3.1.1 新功能：最近 5 趟成绩（{txt="分:秒（均速 x）"}），只在本次注入内存里
	topSpeed = 0,      -- v3.1.6 新功能：本趟最高车速（格/秒）
	lastTop = 0,       -- v3.6.8：上一趟最高车速（到终点记一趟时从 topSpeed 抄过来，清空纪录清零）
	startBestTop = nil, -- v3.7.2：开车前那一刻的历史极速，用来在总览「本趟」行判断本趟是不是刷新了极速
	bestTop = nil,     -- v3.1.6 新功能：本次注入（跟存档）历史极速（格/秒）
	bestTopWhen = nil, -- v3.6.2：历史极速是什么时候跑出来的（os.time 时间戳）
	finishWhy = "",     -- 终点判定依据
	-- v1.3
	armed = false,      -- 自动开车「待命」：到终点停了以后还留着，下一局开始自动再开；手动关开关才清
	endStopping = false,-- 终点缓停进行中
	endStopAt = 0,
	endCount = 0,
	dt = 0.016,
	-- v1.4
	inputHandbrake = false, -- 输入接管：这帧要不要拉手刹（过弯漂移用）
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
	parts = 0,        -- 现在关着碰撞的零件数
	groundBy = "",    -- 「路网」/「射线」/「没有」
	diff = nil,       -- v1.9.4：最近一次「路面目标高度 - 车壳子现在高度」，正数 = 车在路面下面
	lastWriteAt = 0,  -- v1.9.4：贴地写入记录节流（诊断写入日志 0.2 秒一条）
}

-- 画面（去雾提亮）状态
local Fog = {
	saved = nil,      -- Lighting 原值
	on = false,
	rewrites = 0,     -- 重写次数（信号 / 0.2 秒轮询 / 心跳都算）
	restores = 0,     -- 发现被改回原值的次数
	renderRewrites = 0, -- 渲染步（Last+1，抢在画面前最后一刻）重写次数
	hbRewrites = 0,   -- 心跳兜底重写次数
	deferRewrites = 0, -- 信号之后推迟一拍补写次数
	cc = nil,         -- ColorCorrectionEffect（DnsLightBoost）
	atmoSaved = nil,  -- Atmosphere 原值
	atmo = nil,       -- 跟到的 Atmosphere
	sigs = {},        -- Lighting 属性变化信号连接
	atmoSigs = {},    -- Atmosphere 属性变化信号连接
	hbConn = nil,     -- Heartbeat 兜底连接
	prConn = nil,     -- PreRender（有就接）兜底连接
	boundPrio = nil,  -- 渲染步绑的优先级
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
	ui = {},           -- [id] = { toggle=, para=, sliders={} }
}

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
local Sp                -- part3：转圈 / 车头朝后（v2.1.0；界面、诊断、测试都要看到它）
local Cam               -- part3：第三人称相机（v2.1.0；界面里点开关要调 Cam.apply）
local Under             -- part3：路底行驶（v2.2.0；停下 / 全部停下要调 Under.liftBack 把车抬回路面）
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
--   part2 填：Lib.roadPoint / Lib.bearingOf
--   part3 / part3c / part3d 填：各自在 do 块末尾赋到 Lib 上的 x* 函数（Lib.xxx = 赋值处为准）
--   part3b 填：Lib.guiScan / Lib.guiCache（文字扫描，输入诊断要用）
local Lib = {}

-- v2.5.0：这几个固定小函数挂在 Lib 上（不占主块 local 名额），专门给 pcall(fn, ...) 用。
-- 热点扫描一秒要对几千个实例调 pcall —— pcall(function() ... end) 每次都得新建一个闭包，
-- 改成 pcall(Lib.x..., 参数) 就一个都不用建。
function Lib.xIsA(inst, cls) return inst:IsA(cls) end
function Lib.xClassName(inst) return inst.ClassName end
function Lib.xFullName(inst) return inst:GetFullName() end
function Lib.xParent(inst) return inst.Parent end
function Lib.xChildren(inst) return inst:GetChildren() end
function Lib.xAttrs(inst) return inst:GetAttributes() end
function Lib.xIsDesc(inst, anc) return inst:IsDescendantOf(anc) end
function Lib.xAliveIn(inst, anc) return inst.Parent ~= nil and inst:IsDescendantOf(anc) == true end
function Lib.xChildOfClass(inst, cls) return inst:FindFirstChildOfClass(cls) end
function Lib.xChildWhichIsA(inst, cls, rec) return inst:FindFirstChildWhichIsA(cls, rec) end
function Lib.xPivot(inst) return inst:GetPivot() end
function Lib.xCFrame(inst) return inst.CFrame end
function Lib.xPos(inst) return inst.Position end
function Lib.xAnchored(inst) return inst.Anchored end
function Lib.xPrimaryPart(inst) return inst.PrimaryPart end
function Lib.xFindChild(inst, name) return inst:FindFirstChild(name) end
function Lib.xFindChildRec(inst, name) return inst:FindFirstChild(name, true) end
-- v2.14.0：按名字读 / 写属性（固定函数，pcall 用：pcall(Lib.xIndex, Lighting, prop)）
function Lib.xIndex(o, k) return o[k] end
function Lib.xSetIndex(o, k, v) o[k] = v end
function Lib.xDisconnect(c) c:Disconnect() end
-- v2.26.0：断开连接（新式 :Disconnect() / 旧式 :disconnect() 都认）——给 Cam.unbindInput 固定函数 pcall 用
function Lib.xConnClose(c)
	if c.Disconnect then
		return c.Disconnect(c)
	elseif c.disconnect then
		return c:disconnect()
	end
end
-- v2.27.0：预装功能里每次现建 pcall 闭包的地方 → 固定函数（读属性 / 发远程 / 点信号 / 后座怪朝向角）
function Lib.xGetAttr(inst, name) return inst:GetAttribute(name) end
function Lib.xFireServer(r, ...) r:FireServer(...) end
function Lib.xFire(sig) sig:Fire() end
-- v2.28.0：销毁实例（killMark 里原来每个标记一个 pcall 闭包）
function Lib.xDestroy(inst) inst:Destroy() end
function Lib.xFiresignal(btn)
	if type(firesignal) == "function" then
		firesignal(btn.MouseButton1Click)
	end
end
function Lib.xBackAim(ch)
	local target = ch.CFrame:PointToWorldSpace(Vector3.new(0, 0.3, 3.4))
	local rel = ch.CFrame:PointToObjectSpace(target)
	local y = math.atan2(-rel.X, -rel.Z)
	local flat = math.sqrt(rel.X * rel.X + rel.Z * rel.Z)
	local p = math.atan2(rel.Y, flat)
	return y, p
end
function Lib.xCarVel(inst) return inst.AssemblyLinearVelocity end
function Lib.xState(cct) return cct.state end
function Lib.xRiderSeat(cct) return cct.riderSeat and cct.riderSeat() end
function Lib.xRig(cct) return cct.rig and cct.rig() end
function Lib.xRunState(rc) return rc.state and rc.state() end
function Lib.xRunElapsed(rc) return rc.elapsed and rc.elapsed() end
function Lib.xSetCamType(cam, v) cam.CameraType = v end
-- v2.23.0：读 Camera.CameraType（Cam.step 第一次进来读原值用；原来是个 pcall 闭包）
function Lib.xCamType(cam) return cam.CameraType end
function Lib.xSetCamCFrame(cam, want, target, under)
	if under then
		cam.CFrame = CFrame.lookAt(want, target, Vector3.new(0, -1, 0))
	else
		cam.CFrame = CFrame.lookAt(want, target)
	end
end
function Lib.xVisible(inst) return inst.Visible end
function Lib.xText(inst) return inst.Text end
function Lib.xTextTrans(inst) return inst.TextTransparency end
function Lib.xDescendants(inst) return inst:GetDescendants() end
function Lib.xMag(v) return v.Magnitude end
-- v2.77.0：反作弊快照每 0.09 秒读位置 / 速度 / 锚定原来是 4 次 pcall → 合成一次 pcall 的固定函数
function Lib.xSnapCar(inst)
	local v = inst.AssemblyLinearVelocity
	return inst.Position, v, v and v.Magnitude or 0, inst.Anchored == true
end
function Lib.xDot(a, b) return a:Dot(b) end
function Lib.xSub(a, b) return a - b end
function Lib.xSetPos(inst, v) inst.Position = v end
function Lib.xSetVel(inst, v) inst.AssemblyLinearVelocity = v end
function Lib.xCanCollide(p) return p.CanCollide end
function Lib.xSetCanCollide(p, v) p.CanCollide = v end
function Lib.xPCCSignal(p) return p:GetPropertyChangedSignal("CanCollide") end
function Lib.xSetText(lbl, t) lbl.Text = t end
function Lib.xSetParent(inst, par) inst.Parent = par end
function Lib.xDescCount(inst) return #inst:GetDescendants() end
function Lib.xSetSeg(seg, folder, a, b, dist)
	seg.Parent = folder
	seg.CFrame = CFrame.lookAt(a, b)
	seg.Size = Vector3.new(0.25, 0.25, dist)
end
function Lib.xSetDot(dot, folder, p)
	dot.Parent = folder
	dot.Position = p + Vector3.new(0, 0.7, 0)
end
-- v2.9.0：带物理接管的每帧循环路上最后一批闭包，也换成固定函数
function Lib.xSetAnchored(inst, v) inst.Anchored = v end
function Lib.xLookCFrame(inst, pos, dir)
	inst.CFrame = CFrame.lookAt(pos, pos + dir)
end
function Lib.xSpinCFrame(inst, pW, dir, spinYaw, doUnder)
	local c = CFrame.lookAt(pW, pW + dir) * CFrame.Angles(0, spinYaw, 0)
	if doUnder then
		c = c * CFrame.Angles(0, 0, math.pi)
	end
	inst.CFrame = c
end
-- v2.16.0：按距离从近到远排序的比较器（扫描 / 判怪 3 处 table.sort 原来每轮各建一个闭包 → 共用这一个）
function Lib.byDist(a, b)
	if a.dist and b.dist then
		return a.dist < b.dist
	end
	return a.dist ~= nil
end
-- v2.16.0：界面刷新写说明文字（refresh 原来每次新建 pcall 闭包）
function Lib.xSetDesc(el, s)
	el:SetDesc(s)
end
-- v2.29.0：后台循环每一步的 pcall 返回值接到这里 —— 失败不再静默，记进「最近错误」（Diag.err）
function Lib.xStepErr(name, ok, err)
	if not ok and type(Diag) == "table" and Diag.err then
		Diag.err(name, err)
	end
end
-- v2.17.0：卡住时调 CarController.reset()（原来 AD.input / AD.physics 各包一个 pcall 闭包）
function Lib.xCctReset(cct)
	cct.reset()
end
-- v3.8.3：抓包源码 Shared.Config.Car.ResetCooldown = 3 —— CarController.reset() 3 秒内再调会被静默忽略。
-- 统一计冷却：距上次真正调用不足 RESET_COOLDOWN（3.05 秒，留一点余量）先不调，返回 cool + 还要等几秒。
Lib.RESET_COOLDOWN = 3.05
function Lib.xCctResetCooled(cct, minGap)
	if not (cct and type(cct.reset) == "function") then
		return false, "noreset", 0
	end
	local gap = minGap or Lib.RESET_COOLDOWN
	local t = now()
	local last = Drive.lastResetAt or 0
	if last > 0 and t - last < gap then
		return false, "cool", gap - (t - last)
	end
	local ok = pcall(Lib.xCctReset, cct)
	if ok then
		Drive.lastResetAt = t
	end
	return ok, ok and "ok" or "fail", 0
end
-- v2.17.0：冲线滑行「座位被弹出来就坐回去」（原来 finishSprintStep 里的 pcall 闭包）
-- v2.21.0：路底抬回路面时「摆正 + 清速度」（原来 Under.liftBack 里是一个 pcall 闭包）
function Lib.xLiftBack(ch, p, dx, dz)
	ch.CFrame = CFrame.lookAt(p, p + Vector3.new(dx, 0, dz))
	ch.AssemblyLinearVelocity = Vector3.zero
	ch.AssemblyAngularVelocity = Vector3.zero
end
function Lib.xSeatFix(chr, seat, hm)
	chr:PivotTo(seat.CFrame * CFrame.new(0, 1.5, 0))
	task.wait()
	seat:Sit(hm)
end
-- v2.35.0：去雾保活每帧都在跑 —— Fg.fix / fixAtmo / fixCc 原来一个属性一次 pcall(Lib.xIndex, 实例, "属性名")
-- （一趟 7 + 4 + 3 = 14 次）→ 各合成一次读完；读不到（pcall 失败）调用方退回原来逐个读
function Lib.xFogRead(L)
	-- 顺序跟 C.fogProps 一样：FogEnd / FogStart / Brightness / ClockTime / GlobalShadows / Ambient / OutdoorAmbient
	return L.FogEnd, L.FogStart, L.Brightness, L.ClockTime, L.GlobalShadows, L.Ambient, L.OutdoorAmbient
end
function Lib.xCcState(cc)
	return cc.Parent, cc.Enabled, cc.Brightness
end
function Lib.xAtmoRead(atmo)
	return atmo.Parent, atmo.Density, atmo.Haze, atmo.Glare
end

local Wish = {
	-- 转圈（v2.1.0：整辆车刚性转，物理接管时每帧写一次车壳朝向）
	spin = {
		angle = 0, msg = "关着", turns = 0, active = false, mode = "", writes = 0,
	},
	-- 第三人称相机（v2.1.0）
	cam = {
		active = false, msg = "关着", writes = 0,
	},
	-- 路底行驶（v2.2.0：照视频 B「Aero暴力版」，车翻 180° 钻到路面底下沿路开）
	under = {
		active = false, msg = "关着", writes = 0, lifts = 0,
	},
	-- 飞天
	fly = {
		lifted = false, msg = "关着",
		pullbacks = 0,       -- 疑似被拉回次数（位置突变 / 速度归零）
		lastPull = "",       -- 最后一次被拉回时的记录
		lastPos = nil, lastSpeed = 0, diag = "",
		mode = "", savedAnchored = nil, anchorOK = nil, writeTries = 0,
		anchorRestored = 0,
		line = false,        -- v1.8：这一拍是不是直线飞向终点
	},
	-- 卡住怪物
	stuck = {
		pinned = 0,        -- 这轮钉住几只
		reapply = 0,       -- 重贴次数
		msg = "v1.9.7 停用（钉模型挡不住服务器抓人，抓人看车速 / Runs 状态）",
		runnerFound = 0,   -- 找到几个带 RunnerS 等属性的追逐者候选
		watched = {},      -- [inst] = { name, attr=, attrVal=, at= }
		selfSkipped = 0,   -- v1.4：被排除的自己的对象数
		lockCF = {},       -- v1.9.5：[inst] = 钉住时记下的 CFrame（每帧按回原处）
		cfLock = 0,        -- v1.9.5：这一帧锁着几只
		cfMoves = 0,       -- v1.9.5：累计被挪走又按回去的次数
	},
	-- 过弯漂移（v1.4）
	drift = {
		active = false, phase = "idle", holdUntil = 0,
		cooldownUntil = 0, count = 0,
		handbrake = false, msg = "关着", reason = "", exits = 0,
	},
	-- 全图扫描（v1.4）
	scan = {
		on = false, visited = 0, ms = 0,
		cycles = 0, msg = "还没扫", nearest = nil, nearestDist = nil, nearestBear = "",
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
		detail = "",       -- 最近一次撞前 / 撞后对比文字
		range = 0,         -- v1.4：这次扫描范围
		methodsTried = "", -- v1.4：试过哪些方法（写进诊断）
		scanN = 0,         -- v1.4：全图扫过多少个障碍
	},
	-- 配置保存
	cfg = {
		file = "DnsHelper_config.json",
		savedAt = nil,
		loadedAt = nil,
		msg = "还没保存过",
	},
	-- 终点高亮（Cfg.finishMark 是用户开着，Wish.finishMark.on 是现在贴上没有）
	finishMark = { on = false, folder = nil, beam = nil, line = nil, gui = nil, label = nil, hl = nil, msg = "关着", len = nil },
	-- 车头路线（Cfg.routeLine 是用户开着，Wish.routeLine.on 是现在画着没有）
	routeLine = { on = false, folder = nil, segs = {}, dots = {}, msg = "关着", len = nil },
	-- v1.8：定时通关状态（目标时间 / 已过 / 剩余 / 要求速度 / 阶段）
	timed = {
		on = false, elapsed = 0, remT = 0, remD = 0, want = 0, phase = "", msg = "关着",
	},
	-- v1.9：自动冲线状态（终点前 N 米按路网高速滑行；来源 clean_main.luau 的 Auto Win 滑行）
	finish = {
		running = false, msg = "关着", phase = "",
		startAt = 0, speed = 0, rem = nil,
	},
	-- 开局初始化（反作弊相关，v1.3）
	anti = { ran = false, msg = "还没跑", notes = {} },
	-- 输入接管的诊断数字（B3）
	input = { steer = 0, throttle = 1, brake = 0, stuck = 0, msg = "",
		mode = "", target = 0, lat = 0, heading = 0, resets = 0,
		writeBlocked = false, canon = "" },  -- v2.2.2：CarInput.Read 的表写不进去（被游戏锁了）；v2.2.3：canon = 游戏输入表用的大写/小写键名
	-- v1.5 E2：反作弊响应观察装置（只读观察，不是绕过）
	ac = {
		events = {},      -- 最近 20 条触发事件
		n = 0,            -- 累计触发次数
		counts = {},      -- v1.7：按类型累计次数（诊断报告「类型分布」用）
		lastType = "", lastText = "", lastEvent = nil,
		lastTickAt = 0,
		snap = nil,       -- 上一拍 { t, pos, velVec, vel, anchored, s, run, feats }
		writeLog = {},    -- 最近脚本自己写过的量（3 秒窗口用）
		writes = 0,
		lastInWrite = 0,
		probes = 0, suspectText = "还没探测",
		lastProbeAt = 0,  -- v1.6：探测节流（1 秒内多次触发只扫一次模块）
		baseline = nil, err = "",
		lastFlyPb = 0,
		msg = "还没触发",
	},
	-- v1.5：穿墙计数镜像（part3 写进来，诊断快照对比用）
	noclip = { reapply = 0, groundCount = 0, resticks = 0, parts = 0, groundBy = "" },
}

-- part3c：许愿功能（撞碎 / 配置 / 开局初始化）
local WishTick          -- 0.2 秒一圈：撞碎推进 / 自动撞碎
local AntiInit          -- 脚本加载后立刻跑一次（反作弊相关初始化，找不到就写没找到）
local SmashStart        -- 一键撞碎（返回 ok, msg）
local SmashTick         -- 撞碎流程推进
local ConfigSave        -- 保存配置 -> ok, msg
local ConfigLoad        -- 读取配置 -> ok, msg
local ConfigReset       -- 恢复默认 -> ok, msg
local ConfigApply       -- 把读到的表套到 Cfg / Pre / Wish 上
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
	-- v2.16.0：固定函数 pcall，不再每次建闭包（冲线听令减速那条路每帧都调）
	local ok, c = pcall(Lib.xFindChild, parent, name)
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
	local ok, n = pcall(Lib.xFullName, inst)
	if ok and n then
		return n
	end
	return tostring(inst)
end

local function className(inst)
	if not inst then
		return "?"
	end
	local ok, n = pcall(Lib.xClassName, inst)
	if ok and n then
		return n
	end
	return "?"
end

local function isA(inst, cls)
	if not inst then
		return false
	end
	local ok, r = pcall(Lib.xIsA, inst, cls)
	return ok and r == true
end

local function attrsOf(inst, maxN, out)
	-- v2.87.0：可传一张旧表进来原地复用（refreshCar 每秒一次不再新建）
	out = out or {}
	for i = #out, 1, -1 do
		out[i] = nil
	end
	if not inst then
		return out
	end
	local ok, a = pcall(Lib.xAttrs, inst)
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
	-- v3.0.0：指纹用的 parts 表复用（Road.sigParts），PlaceId 转出来的字符串没变也不再 tostring
	local parts = Road.sigParts or {}
	Road.sigParts = parts
	for i = #parts, 1, -1 do
		parts[i] = nil
	end
	local pid = game.PlaceId
	local pidStr = Road.sigPlaceVal == pid and Road.sigPlaceStr or tostring(pid)
	Road.sigPlaceVal, Road.sigPlaceStr = pid, pidStr
	parts[1] = pidStr
	local okM, map = pcall(Lib.xFindChild, Workspace, "Map")
	if okM and map then
		local okC, kids = pcall(Lib.xChildren, map)
		local n = okC and #kids or 0
		parts[#parts + 1] = "map:" .. tostring(map.Name) .. "/" .. tostring(n)
		if okC then
			for i = 1, math.min(n, 3) do
				parts[#parts + 1] = tostring(kids[i].Name)
			end
		end
	end
	local okR, rf = pcall(Lib.xFindChild, Workspace, "RoadFloor")
	if okR and rf then
		local okC, kids = pcall(Lib.xChildren, rf)
		local n = okC and #kids or 0
		parts[#parts + 1] = "floor:" .. tostring(n)
		if okC and n > 0 then
			local okP, pos = pcall(Lib.xPos, kids[1])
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
	G.MapCfg = nil
	G.MedalCfg = nil
	G.ChaseCfg = nil
	G.RunCfg = nil
	G.KnockerCfg = nil
	G.IntruderCfg = nil
	G.FinaleCfg = nil
	G.TipsCfg = nil
	G.TunnelCfg = nil
	G.road = nil
	G.roadLen = 0
	G.roadRoute = nil
	Road.ok = false
	-- v2.20.0（修）：重新读路网时把第三人称「路的方向」备忘也清掉，不然换图后同一个 s 可能还用着旧图的方向
	if Cam then
		Cam.roadDir = nil
		Cam.roadDirS = nil
	end

	if shared then
		G.Rules = findChild(shared, "Rules")
		local cfgF = findChild(shared, "Config")
		G.RoadPath, G.notes.RoadPath = safeRequire(findChild(G.Rules, "RoadPath"))
		G.WorldCfg, G.notes.World = safeRequire(findChild(cfgF, "World"))
		-- v3.8.15：地图 Id 和勋章标准（可选，缺了就不显示勋章，不影响开车）
		G.MapCfg, G.notes.Map = safeRequire(findChild(cfgF, "Map"))
		G.MedalCfg, G.notes.Medals = safeRequire(findChild(cfgF, "Medals"))
		-- v3.8.16：追兵阈值（CatchDistance / CloseGap / SprintGap）
		G.ChaseCfg, G.notes.Chase = safeRequire(findChild(cfgF, "Chase"))
		-- v3.8.17：故事日期 / 时钟（ClockDate / ClockStart / ClockGaps）
		G.RunCfg, G.notes.Run = safeRequire(findChild(cfgF, "Run"))
		-- v3.8.19：险情预告（出怪次数 / 最早里程 / 最后清场格）
		G.KnockerCfg, G.notes.Knocker = safeRequire(findChild(cfgF, "Knocker"))
		G.IntruderCfg, G.notes.Intruder = safeRequire(findChild(cfgF, "Intruder"))
		-- v3.8.21：终点冲刺段（From / SwipeCooldown / ThrowCooldown）
		G.FinaleCfg, G.notes.Finale = safeRequire(findChild(cfgF, "Finale"))
		-- v3.8.24：官方小提示（Touch + Everyone，按 Change 秒轮换）
		G.TipsCfg, G.notes.Tips = safeRequire(findChild(cfgF, "Tips"))
		-- v3.8.29：终点隧道 / 白屏（Before / Near / WhiteOut / Coast，可选）
		G.TunnelCfg, G.notes.Tunnel = safeRequire(findChild(cfgF, "Tunnel"))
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
	-- v1.9：记下这次路网对应的地图指纹，TickLoop 靠它发现换图
	pcall(function()
		Road.sig = roadSignature()		Road.sigPending = nil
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
local function getHumanoid(chrIn)
	-- v2.98.0：refreshCar 已经读过 Character 就直接传进来，不再读第二遍
	local chr = chrIn or LocalPlayer.Character
	if not chr then
		return nil
	end
	local ok, hm = pcall(Lib.xChildOfClass, chr, "Humanoid")
	if ok then
		return hm
	end
	return nil
end

local function isInst(x)
	if x == nil then
		return false
	end
	local ok, cn = pcall(Lib.xClassName, x)
	return ok and type(cn) == "string"
end

local function chassisOk(inst)
	if not isInst(inst) then
		return false
	end
	local ok, par = pcall(Lib.xParent, inst)
	return ok and par ~= nil
end

local function modelChassis(m)
	if not isInst(m) then
		return nil
	end
	local ok, ch = pcall(Lib.xFindChildRec, m, "Chassis")
	if ok and chassisOk(ch) then
		return ch
	end
	return nil
end

-- 车壳子：依次试 state.chassis / passengerChassis() / viewChassis() / riderSeat()、rideState() /
-- RunClient.car() / Humanoid.SeatPart 向上找；副驾也认车
-- v2.20.0：走 state.chassis 这档时顺手把那份 state 当第二个返回值带回去（refreshCar 判主驾 / 副驾直接用，
-- 不再自己再调一遍 CarController.state()）
local function getChassis()
	local cct = G.CarController
	local rc = G.RunClient

	if cct then
		local ok, st = pcall(Lib.xState, cct)
		if ok and type(st) == "table" and chassisOk(st.chassis) then
			return st.chassis, st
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
		local ok, ch = pcall(Lib.xFindChild, sp.Parent, "Chassis")
		if ok and chassisOk(ch) then
			return ch
		end
		local node = sp
		for _ = 1, 4 do
			local okp, par = pcall(Lib.xParent, node)
			if not okp or not par then
				break
			end
			local okc, c = pcall(Lib.xFindChildRec, par, "Chassis")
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
	local ch, stCct = getChassis()
	Car.chassis = ch
	local chr = LocalPlayer.Character
	local hm = getHumanoid(chr)
	-- v2.98.0：SeatPart 每 0.2 秒读一次就够（原来 inSeat 读一次、下面座位兜底又读一次）
	local seatPart = hm and hm.SeatPart
	Car.inSeat = (seatPart ~= nil)
	Car.seat = "未知"
	if ch then
		local okSeat = "未知"
		if cct then
			-- v2.20.0：getChassis 已经调过 CarController.state 的话那份表在 stCct 里，直接用（原来这儿再调一遍）
			local st = stCct
			-- v2.96.0：ch 是 getChassis 刚验过的有效车壳 → 先比 st.chassis == ch，相等就不用再调一遍 chassisOk（省两次 pcall）
			local isDriver = type(st) == "table" and st.chassis == ch
			if not isDriver and type(cct.rideState) == "function" then
				local okR, rs = pcall(cct.rideState)
				isDriver = okR and type(rs) == "table" and rs.chassis == ch
			end
			if isDriver then
				okSeat = "主驾"
			else
				local okS, seat = pcall(Lib.xRiderSeat, cct)
				if okS and isInst(seat) and seat.Name then
					local sn = string.lower(seat.Name)
					-- v2.33.0：sn:find("co-") 原来没写 plain —— "co-" 被当模式（c 后面 0 个以上 o），带 c 的名字全中；
					-- 现在全部按普通子串找
					if sn:find("passenger", 1, true) or sn:find("right", 1, true) or sn:find("co-", 1, true) then
						okSeat = "副驾"
					end
				end
			end
		end
		if okSeat == "未知" then
			local sp = seatPart
			if sp then
				-- v2.97.0：同一个座位 + 名字没变 → 直接用上次算好的结果，不再每 0.2 秒 white lower + 6 次 find
				local spName = sp.Name
				local hint = Car.seatHint
				if hint and hint.part == sp and hint.name == spName then
					okSeat = hint.seat
				else
					local nmSp = type(spName) == "string" and spName or tostring(spName)
					local sn = string.lower(nmSp)
					local seatNow = "未知"
					if sn:find("passenger", 1, true) or sn:find("right", 1, true) or sn:find("co-", 1, true) then
						seatNow = "副驾"
					elseif sn:find("driver", 1, true) or sn:find("left", 1, true) or sn:find("seat", 1, true) then
						seatNow = "主驾"
					end
					okSeat = seatNow
					Car.seatHint = { part = sp, name = spName, seat = seatNow }
				end
			end
		end
		Car.seat = okSeat
	end
	if ch then
		Car.has = true
		-- v2.88.0：名字本来就是字符串时不再白调 tostring
		local nmCar = ch.Name
		Car.name = type(nmCar) == "string" and nmCar or tostring(nmCar)
		local okP, pos = pcall(Lib.xPos, ch)
		Car.pos = okP and pos or nil
		local okV, vel = pcall(Lib.xCarVel, ch)
		Car.speed = (okV and vel and vel.Magnitude) or 0
		Car.msg = "在车上"
		-- 车上的自定义属性（要是有 Fuel 之类会显示出来）
		-- v2.3.0：这串字只给界面 / 诊断看，1 秒拼一次就够（原来 0.2 秒建表 + 拼接一次）
		-- v2.87.0：到点时 now() 只调一次；属性串缓冲表复用，不再每秒新建一张表
		local tAttr = now()
		if not Car.attrsAt or tAttr - Car.attrsAt >= 1 then
			Car.attrsAt = tAttr
			Car.attrsBuf = Car.attrsBuf or {}
			local a = attrsOf(ch, 12, Car.attrsBuf)
			Car.attrs = table.concat(a, "  ")
		end
	else
		Car.has = false
		Car.speed = 0
		Car.attrs = ""
		Car.msg = "现在没坐在驾驶座（或者车还没起步）"
	end

	-- rig 和 Tune（引擎参数表，加力就是改它的副本）
	Car.tune = nil
	Car.rig = nil   -- v2.22.0：没拿到 rig 时把上一次的旧表也清掉（原来只清 tune，Car.rig 留着旧值）
	if cct then
		local okR, rg = pcall(Lib.xRig, cct)
		if okR and type(rg) == "table" then
			Car.rig = rg
			if type(rg.Tune) == "table" then
				Car.tune = rg.Tune
			end
		end
	end

	-- 这一局的状态：RunClient.state() 会回 "Finished" 之类的字符串
	-- v2.88.0：本来就是字符串时不再白调 tostring；状态没变时不再白调 lower 重算小写版
	local stNow = ""
	if G.RunClient then
		local okS, st = pcall(Lib.xRunState, G.RunClient)
		if okS and st ~= nil then
			stNow = type(st) == "string" and st or tostring(st)
		end
	end
	if Car.runState ~= stNow then
		Car.runState = stNow
		-- v2.10.0：小写版在这算好（0.2 秒一次），AD.checkEnd / AD.input / finishSprintStep 每帧直接拿来用
		Car.runStateLower = lower(stNow)
	end

	-- 路
	if ch and Road.ok and Car.pos then
		local s = roadProject(Car.pos.X, Car.pos.Z)
		if s then
			local sc = clamp(s, 0, math.max(0, Road.len - 1))
			Road.s = sc
			Road.off = nil
			local qx, _, qz, dx, dz = roadPoint(sc)
			if qx then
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

-- v2.18.0：名字 → 小写 + 认怪 / 认路障的结果，按名字记在备忘表里
-- （全图扫描 / 动态追踪每个实例都要 lower 一次 + 过两遍词表；同名实例成千上万，Part / Model / Tree …）
NAME_MEMO = {}
NAME_MEMO_N = 0
function Lib.xNameMemo(name)
	local m = NAME_MEMO[name]
	if m ~= nil then
		return m
	end
	local s = name
	if type(s) ~= "string" then
		s = tostring(s)
	end
	local l = string.lower(s)
	local kind, w = nil, nil
	local hit = wordHit(l, MONSTER_WORDS)
	if hit then
		kind, w = "monster", hit
	else
		hit = wordHit(l, HAZARD_WORDS)
		if hit then
			kind, w = "hazard", hit
		end
	end
	-- 最多记 4096 个名字，满了整张清掉重来（免得一直长）
	if NAME_MEMO_N >= 4096 then
		NAME_MEMO = {}
		NAME_MEMO_N = 0
	end
	m = { l = l, kind = kind or false, w = w }
	NAME_MEMO[name] = m
	NAME_MEMO_N = NAME_MEMO_N + 1
	return m
end

local function classifyName(name)
	local m = Lib.xNameMemo(name)
	if m.kind then
		return m.kind, m.w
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
function Lib.xTags(inst) return CollectionService:GetTags(inst) end

-- 属性关键词：把 GetAttributes 的键和值拼起来转小写找
local function attrHit(inst)
	local ok, a = pcall(Lib.xAttrs, inst)
	if not ok or type(a) ~= "table" then
		return nil, nil
	end
	-- v2.12.0：绝大多数零件一个属性都没有 → 空表直接回头，别建表、别拼串、别过词表
	if next(a) == nil then
		return nil, nil
	end
	local parts = {}
	-- v2.94.0：属性名 / 属性值本来就是字符串、布尔时不再白调 tostring，其它类型照旧兜底
	for k, v in pairs(a) do
		parts[#parts + 1] = type(k) == "string" and k or tostring(k)
		if v == true then
			parts[#parts + 1] = "true"
		elseif v == false then
			parts[#parts + 1] = "false"
		else
			parts[#parts + 1] = type(v) == "string" and v or tostring(v)
		end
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
	local ok, tags = pcall(Lib.xTags, inst)
	if not ok or type(tags) ~= "table" then
		return nil, nil
	end
	for i = 1, #tags do
		-- v2.94.0：标签名本来就是字符串时直接 lower，不再白调 tostring
		local rawTag = tags[i]
		local l = lower(type(rawTag) == "string" and rawTag or tostring(rawTag))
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

-- v2.38.0：类继承是固定的 —— 同一个类名问同一个父类只 pcall(IsA) 一次，之后就查表
--   （扫描 / 猜怪每看一个实例要问 5～8 次 isA；原来每次都是一次 pcall(Lib.xIsA, …)）
local CLASS_ISA = {}
local function isAMemo(inst, cn, cls)
	if cn == cls then
		return true
	end
	local row = CLASS_ISA[cn]
	if not row then
		row = {}
		CLASS_ISA[cn] = row
	end
	local v = row[cls]
	if v == nil then
		local ok, r = pcall(Lib.xIsA, inst, cls)
		v = ok and r == true
		row[cls] = v
	end
	return v
end

-- 非玩家 Model 上挂 Humanoid，按怪算（cls 传了就直接用类名判定，不传退回 isA）
local function hasHumanoid(inst, cls)
	if cls ~= nil then
		if not isAMemo(inst, cls, "Model") then
			return false
		end
	elseif not isA(inst, "Model") then
		return false
	end
	local ok, hm = pcall(Lib.xChildOfClass, inst, "Humanoid")
	return ok and hm ~= nil
end

local function instPos(inst, cls)
	local modelLike
	if cls ~= nil then
		modelLike = isAMemo(inst, cls, "Model") or isAMemo(inst, cls, "Folder")
	else
		modelLike = isA(inst, "Model") or isA(inst, "Folder")
	end
	if modelLike then
		local okP, p = pcall(Lib.xPivot, inst)
		if okP and p and p.Position then
			return p.Position
		end
		local okB, part = pcall(Lib.xChildWhichIsA, inst, "BasePart", true)
		if okB and part then
			local ok2, pos = pcall(Lib.xPos, part)
			if ok2 then
				return pos
			end
		end
		return nil
	end
	local ok, pos = pcall(Lib.xPos, inst)
	if ok then
		return pos
	end
	return nil
end

-- v2.28.0：一键撞碎里每拍现建的 pcall 闭包 → 固定函数（要用 instPos / clamp，所以放这里）
Lib.xSmashDist = function(target, ch)
	local p1 = instPos(target)
	local p2 = instPos(ch)
	if p1 and p2 then
		return (p1 - p2).Magnitude
	end
	return nil
end

Lib.xSmashAim = function(target, ch)
	local p1 = instPos(target)
	local p2 = instPos(ch)
	if not (p1 and p2) then
		return nil, nil, nil
	end
	local dir = p1 - p2
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.1 then
		dir = Vector3.new(0, 0, 1)
	else
		dir = dir.Unit
	end
	local d = (p1 - p2).Magnitude
	local cf = ch.CFrame
	local right = cf.RightVector
	local steer = clamp(dir:Dot(right) * 1.2, -1, 1)
	return dir, steer, d
end

Lib.xSmashVel = function(ch, dir, spd)
	ch.AssemblyLinearVelocity = dir * spd + Vector3.new(0, ch.AssemblyLinearVelocity.Y, 0)
end

-- v2.37.0：scanEntities / tickDyn 每次调用现建的闭包 → 固定函数（上下文当参数传）
--   （每 0.4 秒一轮：scanEntities 5 个 + tickDyn 3 个 = 每轮 8 个闭包）
function Lib.xScanOwnCar(inst, chassisParent)
	if not chassisParent then
		return false
	end
	if inst == chassisParent then
		return true
	end
	local ok, d = pcall(Lib.xIsDesc, inst, chassisParent)
	return ok and d == true
end

function Lib.xScanChar(inst, chr)
	if not chr then
		return false
	end
	if inst == chr then
		return true
	end
	local ok, d = pcall(Lib.xIsDesc, inst, chr)
	return ok and d == true
end

-- 向上找是不是 Workspace.Runs 下的东西（没拿到 Runs 文件夹时的老办法：最多往上爬 6 层）
function Lib.xScanUnderRuns(inst)
	local node = inst
	for _ = 1, 6 do
		if not isInst(node) then
			return false
		end
		local ok, par = pcall(Lib.xParent, node)
		if not ok or par == nil then
			return false
		end
		-- v2.93.0：父级名字本来就是字符串时直接比，不再每次白调 tostring
		local pn = par.Name
		if (type(pn) == "string" and pn or tostring(pn)) == "Runs" then
			return true
		end
		node = par
	end
	return false
end

-- 拿到 Runs 文件夹时用 IsDescendantOf 一次判掉；没拿到再爬父级
function Lib.xScanInRuns(inst, runsFolder)
	if runsFolder then
		local okD, d = pcall(Lib.xIsDesc, inst, runsFolder)
		return okD and d == true
	end
	return Lib.xScanUnderRuns(inst)
end

-- 自己这一局的记录：名字 == UserId，或带 RunnerS / Intruder* / Knocker* 属性（不是怪模型）
function Lib.xScanSelfRun(inst, uidStr)
	if not isInst(inst) then
		return false
	end
	-- v2.93.0：实例名字本来就是字符串时直接比，扫图时每个候选实例少调一次 tostring
	local nmSelf = inst.Name
	if uidStr ~= "nil" and (type(nmSelf) == "string" and nmSelf or tostring(nmSelf)) == uidStr then
		return true
	end
	local ok, a = pcall(Lib.xAttrs, inst)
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

-- 认怪 / 认路障：名字 → 属性 → 标签 → 人形（不是玩家角色）；cls = 这个实例的 ClassName（可不传）
function Lib.xScanClassify(inst, chr, cls)
	local kind = classifyName(inst.Name)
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
	if hasHumanoid(inst, cls) and not Lib.xScanChar(inst, chr) then
		return "monster", "人形"
	end
	return nil
end

-- v2.95.0：路障文件夹名判断走名字备忘（小写版缓存），不再每次 lower(tostring(inst.Name))
function Lib.xHazardFolderHit(inst)
	if not inst then
		return false
	end
	return wordHit(Lib.xNameMemo(inst.Name).l, HAZARD_FOLDER_WORDS) ~= nil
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

	-- 向上找是不是 Workspace.Runs 下的东西
	-- v2.12.0：Workspace 下直接有 Runs 文件夹时用 IsDescendantOf 一次判掉
	-- （原来每个实例最多往上爬 6 层、每层一次 pcall + 一次读 .Name）
	-- v2.37.0：isOwnCar / isPlayerChar / inRuns / isSelfRunFolder / classify 这 5 个每次调用现建的闭包
	-- → 固定函数 Lib.xScanOwnCar / xScanChar / xScanInRuns / xScanSelfRun / xScanClassify（上下文当参数传）
	local runsFolder = nil
	do
		local okR, rf = pcall(Lib.xFindChild, Workspace, "Runs")
		if okR and rf then
			runsFolder = rf
		end
	end

	-- 新一轮：延迟 ~1.5 秒后或首次从 Workspace 顶层重新开始
	if Esp.scanQueue == nil or (Esp.scanDone == true and now() >= (Esp.scanNextAt or 0)) then
		-- v2.6.0：队列改成两根平行数组（实例 / 跳过标记），不再每个实例建一张 { inst, suppressed, depth } 表
		local queue = {}
		local sup = {}
		-- v2.36.0：第三根平行数组（这个实例是不是 Workspace.Runs 里的）—— 原来每看一个实例都
		-- pcall(Lib.xIsDesc, inst, runsFolder) 判一次；现在入队时跟着父级带下来，循环里直接读标记
		local inr = {}
		local okW, kids = pcall(Lib.xChildren, Workspace)
		if okW and type(kids) == "table" then
			for i = 1, #kids do
				queue[i] = kids[i]
				sup[i] = false
				inr[i] = false
			end
		end
		Esp.scanQueue = queue
		Esp.scanSup = sup
		Esp.scanInRuns = inr
		Esp.scanIdx = 1
		Esp.scanVisited = 0
		Esp.scanStarted = now()
		Esp.scanOut = {}
		Esp.scanDone = false
		Esp.scanNextAt = 0
	end

	local budget = force and SCAN_BUDGET or 0.012 -- 全图单拍时间预算（秒）
	local perPass = force and MAX_SCAN_VISITED or 4000 -- 全图单拍实例上限，先到为准
	local t0 = now()
	local out = Esp.scanOut
	local queue = Esp.scanQueue
	local sup = Esp.scanSup or {}
	local inr = Esp.scanInRuns or {}
	local visited = Esp.scanVisited
	-- v2.26.0：相机属性每看一个实例读一次 → 这拍开头取一次
	local curCam = Workspace.CurrentCamera

	-- v2.34.0：循环变量提到 local —— 原来每个实例要读 4 次 Esp.scanIdx + 1 次 #queue + 写 1 次 Esp.scanIdx；
	-- qLen 跟着追加子级同步更新，扫完写回 Esp.scanIdx；时间预算每 8 个实例看一次钟（原来每个实例一次 os.clock）
	local idx = Esp.scanIdx or 1
	local qLen = #queue
	local chk = 8
	while idx <= qLen do
		if visited >= perPass then
			break
		end
		if chk >= 8 then
			chk = 0
			if now() - t0 > budget then
				break
			end
		end
		chk = chk + 1
		local inst = queue[idx]
		-- v2.38.0：每看一个实例读一次 ClassName —— 原来 isInst / isA 每判一次都要 pcall 一次
		-- （Terrain、Folder、Model、BasePart… 一个实例 5～8 次）；现在类型判断全用这份类名 + isAMemo 查表
		local okCls, cls = pcall(Lib.xClassName, inst)
		if not okCls then
			cls = nil
		end
		local entrySuppressed = sup[idx] == true
		local entryInRuns = inr[idx] == true
		idx = idx + 1
		visited = visited + 1

		if type(cls) ~= "string" then
			-- 跳过无效实例
		elseif inst == curCam then
			-- 相机不展开
		elseif Lib.xScanChar(inst, chr) or Lib.xScanOwnCar(inst, chassisParent) then
			-- 自己角色 / 本车，整棵跳过
		elseif isAMemo(inst, cls, "Terrain") then
			-- 地形跳过
		elseif SKIP_CONTAINERS[Lib.xNameMemo(inst.Name).l] and (isAMemo(inst, cls, "Folder") or isAMemo(inst, cls, "Model")) then
			-- 环境容器整棵跳过（v2.18.0：小写名走 Lib.xNameMemo 备忘，不再每实例 lower 一次）
		elseif ((runsFolder ~= nil and entryInRuns) or (runsFolder == nil and Lib.xScanUnderRuns(inst))) and Lib.xScanSelfRun(inst, uidStr) then
			-- 自己本局记录，整棵跳过
		else
			local accepted = false
			if not entrySuppressed then
				local kind, by = Lib.xScanClassify(inst, chr, cls)
				-- v1.9.5：路障认 Folder（Roadblocks / Sawhorse / Planks / Jumps 这些整只文件夹）
				local isEntity = isAMemo(inst, cls, "Model") or isAMemo(inst, cls, "BasePart")
				if not isEntity and kind == "hazard" and isAMemo(inst, cls, "Folder") then
					isEntity = Lib.xHazardFolderHit(inst)   -- v2.95.0：走名字备忘，不再 lower(tostring(...))
				end
				if kind and isEntity then
					local pos = instPos(inst, cls)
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

			local childSuppress = entrySuppressed or (accepted and (isAMemo(inst, cls, "Model") or isAMemo(inst, cls, "Folder")))
			local childInRuns = entryInRuns or (runsFolder ~= nil and inst == runsFolder)
			local okC, kids = pcall(Lib.xChildren, inst)
			if okC and type(kids) == "table" then
				local n = qLen
				for i = 1, #kids do
					n = n + 1
					queue[n] = kids[i]
					sup[n] = childSuppress
					inr[n] = childInRuns
				end
				qLen = n
			end
		end
	end

	Esp.scanIdx = idx
	Esp.scanVisited = visited
	local done = idx > qLen
	if done then
		table.sort(out, Lib.byDist)
		Esp.scanDone = true
		Esp.scanCycles = (Esp.scanCycles or 0) + 1
		Esp.scanMs = now() - Esp.scanStarted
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
	local ok, cf = pcall(Lib.xCFrame, ch)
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
	local ok, cfr = pcall(Lib.xCFrame, Car.chassis)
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
		-- v2.17.0：关着时原来每 0.4 秒新建 3 张空表 → 已经是空表就接着用（照 2.11.0 怪 / 路障那套）
		if not (Esp.dynSeen and next(Esp.dynSeen) == nil) then Esp.dynSeen = {} end
		if not (Esp.suspects and #Esp.suspects == 0) then Esp.suspects = {} end
		Esp.dynNames = ""
		Esp.dynTracks = 0
		if not (Esp.suspectTop and #Esp.suspectTop == 0) then Esp.suspectTop = {} end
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
	local curCam = Workspace.CurrentCamera

	local seenNew = {}
	local suspects = {}
	local tracks = 0
	local marked = {}
	local topAll = {}

	-- v2.37.0：isOwnCar / underRuns / isSelfRunFolder 三个闭包 → 固定函数 Lib.xScanOwnCar / xScanUnderRuns / xScanSelfRun
	local function walk(inst, depth)
		if tracks >= DYN_MAX_MODELS or depth > DYN_MAX_DEPTH then
			return
		end
		-- v2.38.0：类名读一次，类型判断走 isAMemo（原来 isInst / isA 每个实例 4～5 次 pcall）
		local okCls, cls = pcall(Lib.xClassName, inst)
		if not okCls or type(cls) ~= "string" then
			return
		end
		if inst == curCam then
			return
		end
		if Lib.xScanChar(inst, chr) then
			return
		end
		if Lib.xScanOwnCar(inst, chassisParent) then
			return
		end
		if isAMemo(inst, cls, "Terrain") then
			return
		end
		-- v2.18.0：跳过容器的小写名走备忘；underRuns 算一次后面 topAll 也用它（原来每轮爬两遍父级）
		if SKIP_CONTAINERS[Lib.xNameMemo(inst.Name).l] and (isAMemo(inst, cls, "Folder") or isAMemo(inst, cls, "Model")) then
			return
		end
		local inRunsV = Lib.xScanUnderRuns(inst)
		if inRunsV and Lib.xScanSelfRun(inst, uidStr) then
			return
		end

		if isAMemo(inst, cls, "Model") then
			local pos = instPos(inst, cls)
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
					cls = cls,
					dist = dNow,
					humanoid = hasHumanoid(inst, cls),
					moving = moving,
					inRuns = inRunsV,
				}
			end
		end

		local okC, kids = pcall(Lib.xChildren, inst)
		if okC and type(kids) == "table" then
			for i = 1, #kids do
				walk(kids[i], depth + 1)
			end
		end
	end

	local okW, kids = pcall(Lib.xChildren, Workspace)
	if okW and type(kids) == "table" then
		for i = 1, #kids do
			walk(kids[i], 1)
		end
	end

	table.sort(topAll, Lib.byDist)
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
		local okP, pp = pcall(Lib.xPrimaryPart, inst)
		if okP and pp and isA(pp, "BasePart") then
			return pp
		end
		local okF, part = pcall(Lib.xChildWhichIsA, inst, "BasePart", true)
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
			-- v2.28.0：pcall 闭包 → 固定函数 Lib.xSetIndex
			pcall(Lib.xSetIndex, m.hl, "OutlineTransparency", a)
		end
	end
end

local function killMark(m)
	if not m then
		return
	end
	-- v2.28.0：pcall 闭包 → 固定函数 Lib.xDestroy
	if m.hl then
		pcall(Lib.xDestroy, m.hl)
	end
	if m.bg then
		pcall(Lib.xDestroy, m.bg)
	end
end

local function syncMarks(list)
	-- v2.24.0：alive 表复用（原来每 0.4 秒扫描新建一张）
	local alive = Esp.alive
	if not alive then
		alive = {}
		Esp.alive = alive
	end
	for k in pairs(alive) do
		alive[k] = nil
	end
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
			-- v2.18.0：贴上的字没变就别每 0.4 秒重写一遍 TextLabel（最多 28 个）
			if m.txt ~= txt then
				m.txt = txt
				pcall(Lib.xSetText, m.label, txt)
			end
		end
	end
	for model, m in pairs(Esp.marks) do
		if not alive[model] then
			killMark(m)
			Esp.marks[model] = nil
		end
	end
end
Esp.syncMarks = syncMarks  -- v2.24.0：挂到 Esp 上（跟 Esp.marks 一样），mock 测试能直接调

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
	HudProg.lastMain = ""
	HudProg.lastSub = ""
	HudProg.lastPct = nil
	HudProg.lastSpd = nil
	return true
end

HudProgUpdate = function()
	-- v2.31.0：悬浮窗被游戏清掉（Parent 没了）自己察觉不到 → 清掉重来，跟着 Cfg.hudProg 下一拍自动重建
	if HudProg.gui and not HudProg.gui.Parent then
		HudProgDestroy()
	end
	if Cfg.hudProg and not HudProg.gui and not STOPPED then
		pcall(HudProgApply)
	end
	-- v2.4.0：悬浮窗没开就直接走（原来照样每 0.2 秒拼 4 个字符串 + 格式化一次，空转）
	if not HudProg.gui then
		return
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
	-- v2.19.0：主状态 / 进度 / 速度都没变（停着的时候每 0.2 秒都是这样）→ 直接走，不拼格式串、不比文案
	if mainText == HudProg.lastMain and pct == HudProg.lastPct and spd == HudProg.lastSpd then
		return
	end
	HudProg.lastPct = pct
	HudProg.lastSpd = spd
	subText = string.format("进度: %.1f%% | 速度: %.0f", pct, spd)
	local changedMain = mainText ~= HudProg.lastMain
	local changedSub = subText ~= HudProg.lastSub
	HudProg.lastMain = mainText
	HudProg.lastSub = subText
	if changedMain and HudProg.label then
		-- v2.14.0：固定函数 pcall，不再每次更新建闭包
		pcall(Lib.xSetText, HudProg.label, mainText)
		HudProg.updates = HudProg.updates + 1
	end
	if changedSub and HudProg.sub then
		pcall(Lib.xSetText, HudProg.sub, subText)
		HudProg.updates = HudProg.updates + 1
	end
end

HudProgDestroy = function()
	if HudProg.gui then
		-- v2.31.0：pcall 闭包 → 现成的固定函数 Lib.xDestroy
		pcall(Lib.xDestroy, HudProg.gui)
	end
	HudProg.gui = nil
	HudProg.label = nil
	HudProg.sub = nil
	HudProg.lastMain = ""
	HudProg.lastSub = ""
	HudProg.lastPct = nil
	HudProg.lastSpd = nil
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
	-- v2.82.0：扫描全关着且上一轮已经清干净 → 直接走，不再每 0.2 秒调 now() 和重写一遍状态字
	local want0 = Cfg.espMonster or Cfg.espHazard or Cfg.dynTrack or Pre.needScan
	if not force and not want0 then
		local top0 = Esp.suspectTop
		if (not Esp.marks or not next(Esp.marks))
			and Esp.monsters and #Esp.monsters == 0
			and Esp.hazards and #Esp.hazards == 0
			and Esp.suspects and #Esp.suspects == 0
			and (not top0 or #top0 == 0)
			and not Wish.scan.on
			and Wish.scan.nearest == nil
			and Wish.scan.nearestDist == nil
			and (Wish.scan.nearestBear or "") == ""
			and Wish.scan.msg == "没开扫描" then
			return
		end
	end
	local t = now()
	-- v2.4.0：帧率太低时（平均帧时 > 36 毫秒，约 28 帧/秒 以下）把扫描间隔从 0.4 秒放宽到
	-- 0.8 秒，别在手机本来就卡的时候雪上加霜；帧率回来了自动恢复 0.4 秒
	local every = 0.4
	local hbN = tonumber(Drive.hbN) or 0
	if hbN > 30 and ((tonumber(Drive.hbSum) or 0) / hbN) > 0.036 then
		every = 0.8
	end
	if not force and (t - Esp.lastScan) < every then
		return
	end
	Esp.lastScan = t

	local want = Cfg.espMonster or Cfg.espHazard or Cfg.dynTrack or Pre.needScan
	if not want then
		if next(Esp.marks) then
			clearMarks()
		end
		-- v2.11.0：没开扫描时原来每 0.4 秒新建 4 张空表 → 已经是空表就接着用
		if not (Esp.monsters and #Esp.monsters == 0) then Esp.monsters = {} end
		if not (Esp.hazards and #Esp.hazards == 0) then Esp.hazards = {} end
		if not (Esp.suspects and #Esp.suspects == 0) then Esp.suspects = {} end
		if not (Esp.suspectTop and #Esp.suspectTop == 0) then Esp.suspectTop = {} end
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

	-- v2.16.0：比较器原来是每次排序新建的闭包 → 共用固定函数 Lib.byDist
	table.sort(monsters, Lib.byDist)
	table.sort(hazards, Lib.byDist)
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
	Wish.scan.ms = ms or 0
	Wish.scan.cycles = Esp.scanCycles or 0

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
end

-- Workspace 的目录长什么样（顶层往下 2–3 层，每行标人形 / 属性 / 疑似名 / 标签，总行数封顶 90）
local function probeWorldTree()
	local lines = {}
	local MAX_LINES = 90
	local okW, kids = pcall(Lib.xChildren, Workspace)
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
	return table.concat(lines, "\n")
end

local function probeAll()
	bindGame(true)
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
		local ok, a = pcall(Lib.xAttrs, inst)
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
	v14("车头朝后", Cfg.spinBack and "开" or "关")
	v14("路底行驶", Wish.under.msg)
	v14("第三人称", Wish.cam.msg)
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
	lines[#lines + 1] = "去雾：重写 " .. tostring(Fog.rewrites or 0) .. " 次 · 被改回 " .. tostring(Fog.restores or 0)
		.. " 次 · 渲染步 " .. tostring(Fog.renderRewrites or 0) .. " · 心跳 " .. tostring(Fog.hbRewrites or 0)
		.. " · 推迟 " .. tostring(Fog.deferRewrites or 0) .. " · 优先级 " .. tostring(Fog.boundPrio or "?")
	lines[#lines + 1] = "座位：" .. tostring(Car.seat or "未知")
	v14("配置", Wish.cfg.msg)
	v14("自动保存", AD.autoSaveStateText())
	if Drive.clearSaveWhy and Drive.clearSaveWhy ~= "" then
		v14("清空存档", "没写回（" .. Drive.clearSaveWhy .. "）")
	end
	-- v3.8.15：本图勋章标准 / 上一趟勋章（按游戏 Shared.Config.Medals）
	local medalStd = AD.medalTimesText()
	if medalStd ~= "" then
		v14("本图勋章", medalStd)
	end
	local medalLast = AD.lastRunMedalText()
	if medalLast ~= "" then
		v14("上一趟勋章", medalLast)
	end
	-- v3.8.16：诊断报告补路段 / 追兵 / 险情摘要（去掉共用函数的前缀，免得出现「追兵：追兵：」）
	local areaTxt = (string.gsub(AD.roadAreaText(), "^路段：", ""))
	if areaTxt ~= "" then
		v14("路况", areaTxt)
	end
	local extraTxt = (string.gsub(AD.roadExtraText(), "^前方：", ""))
	if extraTxt ~= "" then
		v14("前方", extraTxt)
	end
	local finaleTxt = AD.finaleLineText()
	if finaleTxt ~= "" then
		v14("冲刺", finaleTxt)
	end
	local finaleRadioTxt = (string.gsub(AD.finaleRadioLineText(), "^终点广播：", ""))
	if finaleRadioTxt ~= "" then
		v14("终点广播", finaleRadioTxt)
	end
	local tunnelTxt = (string.gsub(AD.tunnelLineText(), "^终点隧道：", ""))
	if tunnelTxt ~= "" then
		v14("终点隧道", tunnelTxt)
	end
	local storyTxt = (string.gsub(AD.storyLineText(), "^本图：", ""))
	if storyTxt ~= "" then
		v14("本图", storyTxt)
	end
	local radioTxt = (string.gsub(AD.zoneRadioLineText(), "^广播：", ""))
	if radioTxt ~= "" then
		v14("广播", radioTxt)
	end
	local tipTxt = (string.gsub(AD.tipLineText(), "^小提示：", ""))
	if tipTxt ~= "" then
		v14("提示", tipTxt)
	end
	-- v3.8.28 优化：诊断报告也只查一次 Runs，追兵 / 险情 / 重试共用同一个节点（false=查过没有）
	local ownRunDiag = (AD.ownRunLookup and AD.ownRunLookup()) or false
	local runnerDiagInfo = ownRunDiag and AD.runnerInfo(ownRunDiag) or false
	local runnerTxt = (string.gsub(AD.runnerLineText(runnerDiagInfo), "^追兵：", ""))
	if runnerTxt == "" then
		runnerTxt = (string.gsub(AD.runnerSoonLineText(ownRunDiag), "^追兵：", ""))
	end
	if runnerTxt ~= "" then
		v14("追兵", runnerTxt)
	end
	local threatTxt = (string.gsub(AD.threatLineText(ownRunDiag), "^险情：", ""))
	if threatTxt == "" then
		threatTxt = (string.gsub(AD.hazardForecastLineText(), "^险情预告：", ""))
	end
	if threatTxt ~= "" then
		v14("险情", threatTxt)
	end
	local retryTxt = (string.gsub(AD.retryLineText(ownRunDiag), "^重试：", ""))
	if retryTxt ~= "" then
		v14("重试", retryTxt)
	end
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
			local okA, av = pcall(Lib.xAnchored, ch)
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
		-- v3.2.5 新功能：完整诊断报告里也带一段通关纪录，发回来能一起看
		local recBest = Drive.bestTime ~= nil and fmtTime(Drive.bestTime) or "—"
		local recAvg = Drive.bestAvg ~= nil and string.format("%.1f", Drive.bestAvg) or "—"
		local recTop = Drive.bestTop ~= nil and string.format("%.0f", Drive.bestTop) or "—"
		local recLast = Drive.lastTime ~= nil and fmtTime(Drive.lastTime) or "—"
		local recRecent = (Drive.recent ~= nil and #Drive.recent > 0) and table.concat(Drive.recent, " / ") or "—"
		-- v3.4.3：通关纪录一段末尾再带最快纪录时间（有才拼）
		local recWhen = fmtWhen(Drive.bestWhen)
		-- v3.6.3：均速 / 极速的纪录时间各只格式化一次，后面拼「—」时不再调第二遍
		local recAvgWhenStr = fmtWhen(Drive.bestAvgWhen)
		local recTopWhenStr = fmtWhen(Drive.bestTopWhen)
		-- v3.4.5：再带上最近几趟平均用时（读不出就「—」）
		-- v3.5.4：平均用时和平均均速一次算完（原来分两次调，第二次还要再扫一遍缓存）
		local recAvgRun, recAvgSpd, recMinRun, recMaxRun = recentStats(Drive.recent)
		-- v3.4.9：末尾再带上上一趟均速（没有就「—」）
		local recLastAvg = Drive.lastAvg ~= nil and string.format("%.0f", Drive.lastAvg) or "—"
		-- v3.8.2：差距括注各算一次（原来最高差距 / 均速差都在行内算了两遍）
		local recTopGap = AD.lastTopTag()
		local recAvgGap = avgGapNote(Drive.lastAvg, Drive.bestAvg)
		-- v3.8.4：累计总用时 / 平均每趟 / 计时趟数
		local recAllTotal, recAllAvg, recAllN = AD.avgRunStat()
		local recWorstWhenStr = fmtWhen(Drive.worstWhen)
		-- v3.8.14：补上一趟跟最慢用时的对比（去掉 lastVsWorstText 的「 · 」前缀；没得比写 —）
		local recVsWorst = string.gsub(AD.lastVsWorstText(), "^ · ", "")
		lines[#lines + 1] = "通关纪录：最快=" .. recBest .. " 最快均速=" .. recAvg .. " 极速=" .. recTop .. " 趟数=" .. tostring(Drive.runCount or 0) .. " 上一趟=" .. recLast .. " 最近=" .. recRecent .. " 最近平均=" .. (recAvgRun and fmtTime(recAvgRun) or "—") .. (recWhen ~= "" and (" 纪录时间=" .. recWhen) or "") .. " 上一趟均速=" .. recLastAvg .. " 最近平均均速=" .. (recAvgSpd and string.format("%.0f", recAvgSpd) or "—") .. " 最近最快=" .. (recMinRun and fmtTime(recMinRun) or "—") .. " 最近最慢=" .. (recMaxRun and fmtTime(recMaxRun) or "—") .. " 连续破纪录=" .. tostring(Drive.bestStreak or 0) .. " 最快均速时间=" .. (recAvgWhenStr ~= "" and recAvgWhenStr or "—") .. " 历史极速时间=" .. (recTopWhenStr ~= "" and recTopWhenStr or "—") .. " 连续刷新最快均速=" .. tostring(Drive.avgStreak or 0) .. " 最高连续刷新最快均速=" .. tostring(Drive.avgStreakBest or 0) .. " 上一趟最高速度=" .. ((Drive.lastTop or 0) > 0 and string.format("%.0f", Drive.lastTop) or "—") .. " 上一趟最高差距=" .. (recTopGap ~= "" and recTopGap or "—") .. " 上一趟均速差=" .. (recAvgGap ~= "" and recAvgGap or "—") .. " 最高连续破纪录=" .. tostring(Drive.bestStreakBest or 0) .. " 累计用时=" .. (recAllTotal and fmtTime(recAllTotal) or "—") .. " 平均每趟=" .. (recAllAvg and fmtTime(recAllAvg) or "—") .. " 计时趟数=" .. tostring(recAllN or 0) .. " 最慢用时=" .. (Drive.worstTime ~= nil and fmtTime(Drive.worstTime) or "—") .. " 最慢时间=" .. (recWorstWhenStr ~= "" and recWorstWhenStr or "—") .. " 最慢统计趟数=" .. tostring(Drive.worstRuns or 0) .. " 上一趟最慢对比=" .. (recVsWorst ~= "" and recVsWorst or "—")
		lines[#lines + 1] = string.format("定时通关：on=%s 模式=%s 目标=%d 秒 · 已过 %.1f 秒 · 剩 %.1f 秒 / %.0f 格 · 要求 %.0f 格/秒 · 阶段=%s",
			tostring(Cfg.timedRun), tostring(Cfg.timedMode), math.floor(tonumber(Cfg.timedTarget) or 0),
			tonumber(Wish.timed.elapsed) or 0, tonumber(Wish.timed.remT) or 0, tonumber(Wish.timed.remD) or 0,
			tonumber(Wish.timed.want) or 0, tostring(Wish.timed.phase or "—"))
		lines[#lines + 1] = string.format("输入接管内部：mode=%s target=%.0f lat=%.2f heading=%.2f steer=%.2f throttle=%.2f brake=%.2f stuck=%.1f resets=%d errors=%d",
			tostring(Wish.input.mode), tonumber(Wish.input.target) or 0, tonumber(Wish.input.lat) or 0, tonumber(Wish.input.heading) or 0,
			tonumber(Wish.input.steer) or 0, tonumber(Wish.input.throttle) or 0, tonumber(Wish.input.brake) or 0,
			tonumber(Wish.input.stuck) or 0, tonumber(Wish.input.resets) or 0, tonumber(Drive.inputErrors) or 0)
		lines[#lines + 1] = string.format("转圈内部：mode=%s writes=%d turns=%.2f angle=%.0f active=%s 车头朝后=%s",
			tostring(Wish.spin.mode), tonumber(Wish.spin.writes) or 0, tonumber(Wish.spin.turns) or 0,
			math.floor(math.deg(tonumber(Wish.spin.angle) or 0)), tostring(Wish.spin.active), tostring(Cfg.spinBack))
		lines[#lines + 1] = string.format("相机：第三人称=%s 距离=%d 穿墙=%s active=%s writes=%d msg=%s",
			tostring(Cfg.camThird), math.floor(tonumber(Cfg.camDist) or 0), tostring(Cfg.camClip),
			tostring(Wish.cam.active), tonumber(Wish.cam.writes) or 0, tostring(Wish.cam.msg))
		lines[#lines + 1] = string.format("路底内部：开关=%s active=%s writes=%d 深度=%d lifts=%d msg=%s",
			tostring(Cfg.underRoad), tostring(Wish.under.active), tonumber(Wish.under.writes) or 0,
			math.floor(tonumber(Cfg.underDepth) or 0), tonumber(Wish.under.lifts) or 0, tostring(Wish.under.msg))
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
	lines[#lines + 1] = string.format("车穿墙=%s 去雾=%s 转圈=%s 转速=%d 漂移=%s 飞天=%s 飞天高度=%d",
		tostring(Cfg.carNoclip), tostring(Cfg.noFog), tostring(Cfg.spin), math.floor(Cfg.spinSpeed),
		tostring(Cfg.drift), tostring(Cfg.flyAuto), math.floor(Cfg.flyHeight))
	lines[#lines + 1] = string.format("全图扫描=%s 扫描范围=%d 急停键=%s",
		tostring(Cfg.fullScan), math.floor(Cfg.scanRange), tostring(Cfg.panicKey))
	lines[#lines + 1] = string.format("飞天直线=%s 定时通关=%s 目标=%d秒 定时模式=%s 等待距离=%d格",
		tostring(Cfg.flyLine), tostring(Cfg.timedRun), math.floor(Cfg.timedTarget), tostring(Cfg.timedMode), math.floor(Cfg.timedHold))
	lines[#lines + 1] = string.format("车头朝后=%s 第三人称=%s 相机距离=%d 相机穿墙=%s",
		tostring(Cfg.spinBack), tostring(Cfg.camThird), math.floor(tonumber(Cfg.camDist) or 0), tostring(Cfg.camClip))
	lines[#lines + 1] = string.format("路底行驶=%s 路底深度=%d",
		tostring(Cfg.underRoad), math.floor(tonumber(Cfg.underDepth) or 0))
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
	lines[#lines + 1] = string.format("帧率：约 %.0f 帧/秒 · 脚本一圈（TickLoop）最近 %.1f ms / 最慢 %.1f ms（v2.3.0）",
		hbAvg > 0 and (1 / hbAvg) or 0, tonumber(Drive.tickLastMs) or 0, tonumber(Drive.tickMaxMs) or 0)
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
Lib.roadPoint = roadPoint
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

Diag.rec = function(kind, from, to, note, tIn)
	-- v2.90.0：调用方已有时间就传进来，省掉一次 now()；不传参照旧自己取
	local t = tIn or now()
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
	elseif ev.kind == "物理接管" then
		Diag.evince["物理接管"] = ev
	end
	return ev
end

Diag.err = function(where, err)
	Diag.lastErr = tostring(where or "?") .. ": " .. tostring(err)
	-- v2.90.0：这次算好的时间直接传给 Diag.rec，不再让它再调一遍 now()
	local tErr = now()
	Diag.lastErrAt = tErr
	Diag.lastErrN = (Diag.lastErrN or 0) + 1
	Diag.rec("错误", tostring(where or "?"), tostring(err):sub(1, 80), "pcall 失败，不静默", tErr)
end

-- E3：每 0.1 秒抽一次可观测值，与上一拍对比，变了就记一条（不依赖内部计数器/回调）
-- v2.15.0：键名表原来是每次 tick（0.25 秒）都新建一张 → 提成常量
Diag.SNAP_KEYS = { "漂移状态", "漂移滑移", "漂移手刹", "车速档", "开局状态",
	"锚定", "飞天开关", "穿墙开关", "转圈开关", "自动开车", "输入接管", "物理接管", "漂移开关",
	"自动油门", "撞碎", "穿墙重贴", "飞天拉回" }
Diag.tick = function(tIn)
	if STOPPED then
		return
	end
	-- v2.84.0：反作弊快照调用时把算好的时间传进来，省掉一次 now()；不传参照旧自己取
	local t = tIn or now()
	-- v2.4.0：0.25 秒采一次就够（原来跟着 0.09 秒的反作弊快照每拍都建表、拼字符串，每秒 11 次）
	if Diag.lastTickAt and t - Diag.lastTickAt < 0.25 then
		return
	end
	Diag.lastTickAt = t
	-- v2.20.0：两张表轮换复用（原来每 0.25 秒新建一张 19 项的表）；prev 那张留着不动
	Diag.snapA = Diag.snapA or {}
	Diag.snapB = Diag.snapB or {}
	local cur
	if Diag.lastSnap == Diag.snapA then
		cur = Diag.snapB
	else
		cur = Diag.snapA
	end
	local ch = Car.chassis
	if ch then
		local okA, av = pcall(Lib.xAnchored, ch)
		-- v2.26.0：布尔串直接用常量串，不再 tostring
		cur["锚定"] = okA and (av == true and "true" or "false") or "?"
	else
		cur["锚定"] = nil   -- 复用旧表：没车时把上次的「锚定」显式清掉（新建表时这键本来就没有）
	end
	local st = G.CarController and G.CarController.state
	if type(st) ~= "table" then
		st = Diag.emptySt or {}
		Diag.emptySt = st
	end
	cur["漂移状态"] = st.drifting == true and "true" or "false"
	local share = tonumber(st.driftShare) or 0
	cur["漂移滑移"] = share <= 0.05 and "无" or (share <= 0.2 and "小" or "大")
	cur["漂移手刹"] = st.handbrake == true and "true" or "false"
	local spd = tonumber(st.speed) or tonumber(Car.speed) or 0
	cur["车速档"] = spd < 1 and "停" or (spd < 30 and "慢" or (spd < 120 and "中" or "快"))
	cur["开局状态"] = Car.runState or ""   -- v2.26.0：本来就是字符串，不再 tostring


	-- 开关状态
	cur["飞天开关"] = Cfg.flyAuto and "开" or "关"
	cur["穿墙开关"] = Cfg.carNoclip and "开" or "关"
	cur["转圈开关"] = Cfg.spin and "开" or "关"
	cur["自动开车"] = Cfg.autoDrive and "开" or "关"
	cur["输入接管"] = (Drive.running and Cfg.driveMode == "input") and "开" or "关"
	cur["物理接管"] = (Drive.running and Cfg.driveMode ~= "input") and "开" or "关"
	cur["漂移开关"] = Cfg.drift and "开" or "关"
	cur["自动油门"] = Cfg.autoGas and "开" or "关"
	-- v2.24.0：这三个值都没变就复用上次拼好的串（原来每 0.25 秒拼 3 次）
	local smRun = Wish.smash.running and "跑着" or "停"
	local smCh = Wish.smash.changed or 0
	local smFd = Wish.smash.found or 0
	if Diag.smashRun ~= smRun or Diag.smashCh ~= smCh or Diag.smashFd ~= smFd then
		Diag.smashRun, Diag.smashCh, Diag.smashFd = smRun, smCh, smFd
		Diag.smashTxt = smRun .. " " .. tostring(smCh) .. "/" .. tostring(smFd)
	end
	cur["撞碎"] = Diag.smashTxt
	-- 穿墙 / 飞天 的计数变化（由 part3 镜像写入 Wish.noclip / Wish.fly.pullbacks）
	-- v2.26.0：这两个计数没变就复用上次转好的串（跟「撞碎」一个做法）
	local ncRe = Wish.noclip and Wish.noclip.reapply or 0
	if Diag.ncRe ~= ncRe then
		Diag.ncRe = ncRe
		Diag.ncTxt = tostring(ncRe)
	end
	cur["穿墙重贴"] = Diag.ncTxt
	local flPb = Wish.fly.pullbacks or 0
	if Diag.flPb ~= flPb then
		Diag.flPb = flPb
		Diag.flTxt = tostring(flPb)
	end
	cur["飞天拉回"] = Diag.flTxt

	local keys = Diag.SNAP_KEYS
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
			Diag.rec(k, a, b, "", t)   -- v2.90.0：沿用这一拍的时间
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
	local order = { { "漂移", "漂移" }, { "穿墙", "穿墙" }, { "撞碎", "撞碎" }, { "输入接管", "输入接管" }, { "物理接管", "物理接管" } }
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
	local log = a.writeLog
	if not log then
		log = {}
		a.writeLog = log
	end
	-- v2.89.0：日志满 24 条后不再每次新建表 —— 把最旧那条表拿出来改内容当新条目，顺序 / 上限和原来一样
	local w = nil
	while #log >= 24 do
		w = table.remove(log, 1)
	end
	w = w or {}
	w.t = now()
	w.what = tostring(what or "?")
	w.pos = pos
	w.anchor = anchor
	log[#log + 1] = w
	a.writes = (a.writes or 0) + 1
end

Wish.ac.recent = function(secs, tIn)
	local a = Wish.ac
	-- v2.23.0：复用一张缓冲表（原来每 0.09 秒新建一张；调用方都是看完就丢，不留着）
	local out = a.recentBuf
	if not out then
		out = {}
		a.recentBuf = out
	else
		for i = #out, 1, -1 do
			out[i] = nil
		end
	end
	-- v2.78.0：没有写入日志时清空后就返回，不再白调 now() / 扫空表
	local log = a.writeLog
	if not log or #log == 0 then
		return out
	end
	-- v2.86.0：反作弊快照调用时把刚算好的时间传进来，省掉一次 now()；不传参照旧自己取
	local t = tIn or now()
	for i = 1, #log do
		local w = log[i]
		if t - (w.t or 0) <= (secs or 3) then
			out[#out + 1] = w
		end
	end
	return out
end

-- v2.13.0：原来在 Wish.ac.tick 里每 0.09 秒新建一个 recentAnchor 闭包 → 提成固定函数
-- 在 recent 里倒着找（最新优先）最近 secs 秒内「写过 anchor == val」的那一条
Wish.ac.findAnchorWrite = function(recent, t, val, secs)
	for i = #recent, 1, -1 do
		local w = recent[i]
		if w.anchor ~= nil and t - w.t <= secs and w.anchor == val then
			return w
		end
	end
	return nil
end

-- v1.8：最近 secs 秒内有没有写过名字含 pat 的量（例如 "reset" 判断是不是自己刚调了 CarController.reset）
Wish.ac.hasRecent = function(pat, secs, tIn)
	local a = Wish.ac
	local log = a.writeLog
	-- v2.78.0：没有写入日志时直接返回 false，不再每 0.09 秒白调一次 now()
	if not log or #log == 0 then
		return false
	end
	-- v2.86.0：反作弊快照调用时把刚算好的时间传进来，省掉一次 now()；不传参照旧自己取
	local t = tIn or now()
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
	if f.spin then names[#names + 1] = "转圈" end
	if f.input then names[#names + 1] = "输入接管" end
	if f.physics then names[#names + 1] = "物理接管" end
	if f.drift then names[#names + 1] = "漂移" end
	if f.smash then names[#names + 1] = "撞碎" end
	if f.autoDrive and not f.input and not f.physics then names[#names + 1] = "自动开车(物理)" end
	if f.autoGas then names[#names + 1] = "自动油门" end
	if #names == 0 then
		return "（都没开）"
	end
	return table.concat(names, "、")
end

-- v2.19.0：into 传一张表进来就往里填（Wish.ac.tick 两张表轮换复用，不再每 0.09 秒新建快照表 + feats 表）；
-- 不传照旧新建一张返回（测试 / 别处直接调 Wish.ac.snapshot() 不受影响）
Wish.ac.snapshot = function(into, tIn)
	local ch = Car.chassis
	local pos, velVec, vel, anchored = nil, nil, 0, false
	if ch then
		-- v2.77.0：正常一次 pcall(Lib.xSnapCar) 全读完；只有这次抛错才退回原来逐项 pcall 的慢路径
		local okS, pS, vS, mS, aS = pcall(Lib.xSnapCar, ch)
		if okS then
			pos = pS
			if pos == nil then
				local okC, cf = pcall(Lib.xCFrame, ch)
				if okC and cf then
					pos = cf.Position
				end
			end
			velVec = vS
			vel = type(mS) == "number" and mS or (tonumber(mS) or 0)   -- v2.99.0：本来就是数字就不再白调 tonumber
			anchored = aS == true
		else
			local okP, p = pcall(Lib.xPos, ch)
			if okP and p then
				pos = p
			else
				local okC, cf = pcall(Lib.xCFrame, ch)
				if okC and cf then
					pos = cf.Position
				end
			end
			local okV, v = pcall(Lib.xCarVel, ch)
			if okV and v then
				velVec = v
				local okM, mg = pcall(Lib.xMag, v)
				vel = okM and (tonumber(mg) or 0) or 0
			end
			local okA, av = pcall(Lib.xAnchored, ch)
			if okA then
				anchored = av == true
			end
		end
	end
	if (not vel or vel == 0) and not velVec then
		-- v2.99.0：Car.speed 本来就是数字时直接用
		local cs = Car.speed
		vel = type(cs) == "number" and cs or (tonumber(cs) or 0)
	end
	local buf = into or {}
	local feats = buf.feats
	if type(feats) ~= "table" then
		feats = {}
		buf.feats = feats
	end
	feats.fly = Cfg.flyAuto == true
	feats.noclip = Cfg.carNoclip == true
	feats.spin = Cfg.spin == true
	feats.input = Drive.running == true and Cfg.driveMode == "input"
	feats.physics = Drive.running == true and Cfg.driveMode ~= "input"
	feats.drift = Cfg.drift == true
	feats.smash = Wish.smash and Wish.smash.running == true
	feats.autoDrive = Drive.running == true
	feats.autoGas = Cfg.autoGas == true
	-- v2.85.0：反作弊快照调用时把刚算好的时间传进来，省掉一次 now()；测试 / 别处直接调不传参照旧自己取
	buf.t = tIn or now()
	buf.pos = pos
	buf.velVec = velVec
	buf.vel = vel or 0
	buf.anchored = anchored
	-- v2.99.0：Road.s 本来就是数字时直接用；字符串才 tonumber 兜底
	local rs = Road.s
	buf.s = type(rs) == "number" and rs or (tonumber(rs) or 0)
	-- v2.76.0：Car.runState 赋值时本来就是字符串（refreshCar 里 tostring 过），快照里不再每次 tostring 一次
	buf.run = Car.runState or ""
	return buf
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

Wish.ac.probe = function()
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
	local recent = a.recent(3, t)   -- v2.92.0：沿用刚算好的 t，recent 不再调第二遍 now()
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
	a.lastType = tostring(kind)
	a.lastText = string.format("%s→%s（Δ%.0f 格）· 速度 %.0f→%.0f（Δ%.0f）· Anchored %s→%s · s %.0f→%.0f（Δ%.0f）",
		Diag.posText(prev.pos), Diag.posText(cur.pos), ev.dpos,
		prev.vel or 0, cur.vel or 0, dvel,
		tostring(prev.anchored == true), tostring(cur.anchored == true),
		prev.s or 0, cur.s or 0, ds)
	a.msg = string.format("触发 %d 次；最近 %s %s", a.n, ev.time, a.lastType)
	Diag.rec("反作弊信号", a.lastType, a.lastText, "只读观察，不是绕过", t)   -- v2.92.0：同样沿用这个 t
	-- v1.6：高频触发时节流模块探测（1 秒最多扫一次；旧版每次触发都扫，真机刷到 1000 次）
	if t - (a.lastProbeAt or 0) >= 1 then
		a.probe()
	end
	return ev
end

Wish.ac.tick = function(tIn)
	if STOPPED then
		return
	end
	local a = Wish.ac
	-- v2.83.0：DriveTick 到点调用时把算好的时间传进来，省掉一次 now()；测试 / 别处直接调不传参照旧自己取
	local t = tIn or now()
	if t - (a.lastTickAt or 0) < 0.09 then
		return
	end
	a.lastTickAt = t
	-- v2.66.0：Diag.tick 自己 0.25 秒才采一次；这里先用同一个节流条件挡住，0.09 秒那几拍不再白 pcall
	if not Diag.lastTickAt or t - Diag.lastTickAt >= 0.25 then
		local okD, errD = pcall(Diag.tick, t)   -- v2.84.0：反作弊这边刚算好的 t 直接传过去，诊断快照不再调第二遍 now()
		if not okD then
			Diag.err("诊断快照", errD)
		end
	end
	-- v2.19.0：两张表轮换（prev 那张留着不动，往另一张里填）→ 不再每拍新建快照表 + feats 表
	a.snapA = a.snapA or {}
	a.snapB = a.snapB or {}
	local prev = a.snap
	local cur
	if prev == a.snapA then
		cur = a.snapshot(a.snapB, t)
	else
		cur = a.snapshot(a.snapA, t)
	end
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
	if Wish.ac.hasRecent("调CarController.reset", 0.6, t) then
		return
	end
	local recent = a.recent(3, t)
	local dpos = 0
	local dp = nil
	if cur.pos and prev.pos then
		local okDp, d = pcall(Lib.xSub, cur.pos, prev.pos)
		if okDp and d then
			dp = d
			local okM, m = pcall(Lib.xMag, d)
			if okM then
				dpos = tonumber(m) or 0
			end
		end
	end
	local feats = cur.feats or {}
	local hard = feats.fly or feats.noclip or feats.spin or feats.drift
	local anyOn = hard or feats.input or feats.physics or feats.smash
	local kind, extra = nil, ""

	-- 1) 位置瞬间反向跳（>15 格）/ 功能开着被大幅拉回（超过按速度算的期望位移）
	-- v1.6：真机 300 格/秒 时 0.1 秒正常前进约 30 格，旧版固定 >30 格把高速正常行驶误报成「位置被拉回」
	local expMove = math.max(prev.vel or 0, cur.vel or 0) * dt
	local pullLimit = math.max(30, expMove * 1.8 + 15)
	if dpos > 15 then
		local reversed = false
		if dp and prev.velVec and (prev.vel or 0) > 8 then
			local okDot, dot = pcall(Lib.xDot, dp, prev.velVec)
			local okMV, mv = pcall(Lib.xMag, prev.velVec)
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
	local wroteAnchor50 = a.findAnchorWrite(recent, t, true, 0.5)
	if not kind and hard and (prev.vel or 0) > 25 and (cur.vel or 0) < 2 and not Drive.endStopping
		and not (feats.fly and wroteAnchor50) then
		kind, extra = "速度突降为0", string.format("%.0f→%.0f", prev.vel, cur.vel)
	end
	-- 3) Anchored 被改回 / 被改动（区分自己写的）
	-- v1.7：飞天关掉后还原 Anchored 是我们自己干的，只有飞天还开着才算「被改回」
	if not kind and cur.anchored ~= prev.anchored then
		local wroteTrue = a.findAnchorWrite(recent, t, true, 1.5)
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
					-- v2.13.0：原来这里每拍建一个 pcall 闭包 → 换固定函数 Lib.xSub / Lib.xMag
					local okD2, dv = pcall(Lib.xSub, cur.pos, w.pos)
					local d2 = nil
					if okD2 and dv then
						local okM2, m2 = pcall(Lib.xMag, dv)
						if okM2 then
							d2 = tonumber(m2)
						end
					end
					local age = math.max(0, t - (w.t or t))
					local moveOK = math.max(prev.vel or 0, cur.vel or 0) * age
					if d2 and d2 > 12 + moveOK then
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

-- v3.1.3：反作弊报告按次数排序的比较函数提出来只建一次（原来每次调 reportLines 都新建一个闭包）
local function acKindLess(x, y)
	if x.v ~= y.v then
		return x.v > y.v
	end
	return x.k < y.k
end
Wish.ac.reportCmp = acKindLess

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
	-- v3.1.3：0 / 1 条不用排；多条用固定的 acKindLess，不再每次新建闭包
	if #kinds > 1 then
		table.sort(kinds, acKindLess)
	end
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
-- v2.16.0：侧向避障 / 正前探测每帧都要这张过滤表 → 复用同一张（填完把没用到的尾巴清掉），不再每帧新建一张
R.extrasBuf = {}
R.extras = function()
	local out = R.extrasBuf
	local n = 0
	if Wish.routeLine and Wish.routeLine.folder then
		n = n + 1
		out[n] = Wish.routeLine.folder
	end
	if Wish.finishMark and Wish.finishMark.folder then
		n = n + 1
		out[n] = Wish.finishMark.folder
	end
	for i = n + 1, 3 do
		out[i] = nil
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

-- v3.7.4：本趟是不是刷新了历史极速（总览、自动开车页、速度页共用一份判断）
-- topSpeed > 0 且 topSpeed > 开车前那一刻的历史极速（以前没历史极速 startBestTop 是 nil，按 0 算）
AD.isNewTop = function()
	return (Drive.topSpeed or 0) > 0 and (Drive.topSpeed or 0) > (Drive.startBestTop or 0)
end

-- v3.7.5：上一趟跟最近平均用时比快 / 慢多少（复制通关纪录和总览页共用；最近几趟为空或读不出平均时不拼）
AD.lastVsAvgText = function()
	if Drive.lastTime == nil or not Drive.recent or #Drive.recent == 0 then
		return ""
	end
	local recAvg0 = recentStats(Drive.recent)
	if not recAvg0 then
		return ""
	end
	local dAvg0 = Drive.lastTime - recAvg0
	if dAvg0 > 1 then
		return " · 上一趟比最近平均慢 " .. fmtTime(dAvg0)
	elseif dAvg0 < -1 then
		return " · 上一趟比最近平均快 " .. fmtTime(-dAvg0)
	end
	return " · 上一趟跟最近平均持平"
end

-- v3.7.7：上一趟最高速度跟历史极速比，返回括注文字（低于 / 平 / 没得比返回空串）；复制通关纪录、总览、自动开车页共用
AD.lastTopTag = function()
	if (Drive.lastTop or 0) <= 0 or Drive.bestTop == nil then
		return ""
	end
	if Drive.bestTop > Drive.lastTop then
		return "（比历史极速低 " .. string.format("%.0f", Drive.bestTop - Drive.lastTop) .. " 格/秒）"
	elseif Drive.bestTop == Drive.lastTop then
		return "（平历史极速）"
	end
	return ""
end

-- v3.8.15 新功能：按游戏 Shared.Config.Medals 的真实金 / 银 / 铜标准算本图勋章
AD.currentMapId = function()
	local m = G.MapCfg
	if type(m) == "table" and type(m.Id) == "string" and m.Id ~= "" then
		return m.Id
	end
	local w = G.World
	if type(w) == "table" and type(w.Id) == "string" and w.Id ~= "" then
		return w.Id
	end
	return nil
end

AD.medalTimes = function(mapId)
	local mc = G.MedalCfg
	local times = type(mc) == "table" and mc.Times or nil
	if type(times) ~= "table" then
		return nil
	end
	if mapId == nil then
		mapId = AD.currentMapId()
	end
	if type(mapId) ~= "string" then
		return nil
	end
	local t = times[mapId]
	if type(t) ~= "table" then
		return nil
	end
	local g, s, b = tonumber(t.Gold), tonumber(t.Silver), tonumber(t.Bronze)
	if not (g and s and b) then
		return nil
	end
	return { Gold = g, Silver = s, Bronze = b, Map = mapId }
end

-- 和游戏 Rules.Medals.award 一样按十分位取整：floor(用时*10) <= round(门槛*10)
AD.medalLimit = function(x)
	return math.floor(x * 10 + 0.5)
end

AD.medalForTime = function(sec, mapId)
	if type(sec) ~= "number" or sec < 0 then
		return nil
	end
	local t = AD.medalTimes(mapId)
	if not t then
		return nil
	end
	local u = math.floor(sec * 10)
	if u <= AD.medalLimit(t.Gold) then
		return "Gold"
	end
	if u <= AD.medalLimit(t.Silver) then
		return "Silver"
	end
	if u <= AD.medalLimit(t.Bronze) then
		return "Bronze"
	end
	return nil
end

AD.medalLabel = function(tier)
	if tier == "Gold" then
		return "金牌"
	elseif tier == "Silver" then
		return "银牌"
	elseif tier == "Bronze" then
		return "铜牌"
	end
	return ""
end

AD.medalGapText = function(units)
	if units <= 0 then
		return "0 秒"
	end
	if units % 10 == 0 then
		return tostring(math.floor(units / 10)) .. " 秒"
	end
	return string.format("%.1f 秒", units / 10)
end

AD.medalRunText = function(sec, mapId)
	if type(sec) ~= "number" or sec < 0 then
		return ""
	end
	local t = AD.medalTimes(mapId)
	if not t then
		return ""
	end
	local u = math.floor(sec * 10)
	local g, s, b = AD.medalLimit(t.Gold), AD.medalLimit(t.Silver), AD.medalLimit(t.Bronze)
	if u <= g then
		return "金牌"
	elseif u <= s then
		return "银牌（差 " .. AD.medalGapText(u - g) .. "拿金牌）"
	elseif u <= b then
		return "铜牌（差 " .. AD.medalGapText(u - s) .. "拿银牌）"
	end
	return "没奖（差 " .. AD.medalGapText(u - b) .. "拿铜牌）"
end

AD.medalTimesText = function(mapId)
	local t = AD.medalTimes(mapId)
	if not t then
		return ""
	end
	return "金 " .. fmtTime(t.Gold) .. " / 银 " .. fmtTime(t.Silver) .. " / 铜 " .. fmtTime(t.Bronze)
end

AD.lastRunMedalText = function()
	if Drive.lastTime == nil then
		return ""
	end
	local txt = AD.medalRunText(Drive.lastTime, Drive.lastMap or AD.currentMapId())
	if txt == "" then
		return ""
	end
	return fmtTime(Drive.lastTime) .. " " .. txt
end

AD.medalLineText = function()
	local std = AD.medalTimesText()
	if std == "" then
		return ""
	end
	local last = AD.lastRunMedalText()
	if last ~= "" then
		return "本图勋章：" .. std .. " · 上一趟 " .. last
	end
	return "本图勋章：" .. std
end

AD.finishMedalText = function()
	if Drive.lastTime == nil then
		return ""
	end
	return AD.medalRunText(Drive.lastTime, Drive.lastMap or AD.currentMapId())
end

AD.etaMedalTag = function(total)
	if type(total) ~= "number" then
		return ""
	end
	local txt = AD.medalRunText(total)
	if txt == "" then
		return ""
	end
	-- 没奖时不拼「能拿没奖」，改说「预计没奖」
	if AD.medalForTime(total) == nil then
		return " · 按这速度预计" .. txt
	end
	return " · 按这速度预计能拿" .. txt
end

-- v3.8.17 新功能：跳台动态位置（Workspace.Map.Jumps 下每个跳台模型的 RoadS 属性，游戏按 JumpSeed 每局重摆）
AD.nextJumpInfo = function(s)
	if s == nil then
		s = tonumber(Road.s)
	end
	if type(s) ~= "number" then
		return nil
	end
	local okM, map = pcall(Lib.xFindChild, Workspace, "Map")
	if not okM or not map then
		return nil
	end
	local okJ, jf = pcall(Lib.xFindChild, map, "Jumps")
	if not okJ or not jf then
		return nil
	end
	local okC, kids = pcall(Lib.xChildren, jf)
	if not okC or type(kids) ~= "table" then
		return nil
	end
	local best, bestName = nil, nil
	for i = 1, #kids do
		local k = kids[i]
		local okA, rs = pcall(Lib.xGetAttr, k, "RoadS")
		rs = okA and tonumber(rs) or nil
		if rs and rs > s + 1 and (not best or rs < best) then
			best, bestName = rs, tostring(k.Name or "Jump")
		end
	end
	if not best then
		return nil
	end
	return { s = best, name = bestName }
end

-- v3.8.17 新功能：故事日期时间（游戏 Shared.Config.Run 的 ClockDate / ClockStart / ClockGaps，MapDate 同款算法）
AD.storyClockText = function(mapId)
	local rc = G.RunCfg
	if type(rc) ~= "table" then
		return ""
	end
	local date0, clock0, gaps = rc.ClockDate, rc.ClockStart, rc.ClockGaps
	if type(date0) ~= "table" or type(clock0) ~= "table" or type(gaps) ~= "table" then
		return ""
	end
	if mapId == nil then
		mapId = AD.currentMapId()
	end
	if type(mapId) ~= "string" or mapId == "" then
		return ""
	end
	if AD._storyCacheCfg == rc and AD._storyCacheId == mapId and type(AD._storyCacheText) == "string" then
		return AD._storyCacheText
	end
	local days, holiday, found = 0, nil, false
	for i = 1, #gaps do
		local g = gaps[i]
		if type(g) == "table" then
			days = days + (tonumber(g.days) or 0)
			if g.map == mapId then
				found, holiday = true, g.holiday
				break
			end
		end
	end
	if not found or days < 0 then
		return ""
	end
	local y, m, d = tonumber(date0.year), tonumber(date0.month), tonumber(date0.day)
	if not (y and m and d) or m < 1 or m > 12 or d < 1 then
		return ""
	end
	d = d + days
	while true do
		local dim = 31
		if m == 2 then
			dim = (y % 4 == 0 and (y % 100 ~= 0 or y % 400 == 0)) and 29 or 28
		elseif m == 4 or m == 6 or m == 9 or m == 11 then
			dim = 30
		end
		if d <= dim then
			break
		end
		d = d - dim
		m = m + 1
		if m > 12 then
			m, y = 1, y + 1
		end
	end
	local h, mi = tonumber(clock0.hour) or 0, tonumber(clock0.minute) or 0
	local txt = string.format("%d-%02d-%02d %02d:%02d", y, m, d, h, mi)
	if type(holiday) == "string" and holiday ~= "" then
		txt = txt .. " · " .. holiday
	end
	AD._storyCacheCfg, AD._storyCacheId, AD._storyCacheText = rc, mapId, txt
	return txt
end

AD.storyLineText = function()
	local id = AD.currentMapId()
	local whenTxt = AD.storyClockText(id)
	if whenTxt == "" then
		return ""
	end
	if type(id) == "string" and id ~= "" then
		return "本图：" .. id .. " · 故事时间 " .. whenTxt
	end
	return "本图：故事时间 " .. whenTxt
end

-- v3.8.16 新功能：读游戏 Shared.Config.World 的 Zones / Checkpoints / Roadblocks，算当前路段和前面路况
AD.roadAreaInfo = function(s)
	local w = G.World
	if type(w) ~= "table" then
		return nil
	end
	if s == nil then
		s = tonumber(Road.s)
	end
	if type(s) ~= "number" then
		return nil
	end
	local out = { s = s }
	local zones = w.Zones
	if type(zones) == "table" then
		local total = #zones
		local cur, nextZone = nil, nil
		local watchersPer = w.WatchersPerZone
		for i = 1, total do
			local z = zones[i]
			if type(z) == "table" then
				local fromS, toS = tonumber(z.fromS), tonumber(z.toS)
				if fromS and toS then
					if s >= fromS and s <= toS then
						local wz = type(watchersPer) == "table" and tonumber(watchersPer[i]) or nil
						cur = { name = z.name or z.Name or "?", fromS = fromS, toS = toS, idx = i, total = total, kind = z.kind, watchers = wz, watcher = z.watcher, surface = z.surface, road = z.road }
					end
					if fromS > s and (not nextZone or fromS < nextZone.fromS) then
						nextZone = { name = z.name or z.Name or "?", fromS = fromS }
					end
				end
			end
		end
		out.zone, out.nextZone = cur, nextZone
	end
	local cps = w.Checkpoints
	if type(cps) == "table" then
		local nextCp, idx, total = nil, nil, 0
		for i = 1, #cps do
			local x = tonumber(cps[i])
			if x then
				total = total + 1
				if x > s + 1 and (not nextCp or x < nextCp) then
					nextCp, idx = x, total
				end
			end
		end
		out.checkpoint, out.checkpointIdx, out.checkpointTotal = nextCp, idx, total
	end
	local rbs = w.Roadblocks
	if type(rbs) == "table" then
		local nextRb, style = nil, nil
		for i = 1, #rbs do
			local row = rbs[i]
			if type(row) == "table" then
				local x = tonumber(row[1])
				if x and x > s + 1 and (not nextRb or x < nextRb) then
					nextRb, style = x, row[2]
				end
			end
		end
		out.roadblock, out.roadblockStyle = nextRb, style
	end
	local forks = w.Forks
	if type(forks) == "table" then
		local curFork, nextFork = nil, nil
		for i = 1, #forks do
			local f = forks[i]
			if type(f) == "table" then
				local fromS, toS = tonumber(f.fromS), tonumber(f.toS)
				if fromS and toS then
					local name = f.name or f.Name or "?"
					if s >= fromS and s <= toS then
						curFork = { name = name, fromS = fromS, toS = toS }
					elseif fromS > s + 1 and (not nextFork or fromS < nextFork.fromS) then
						nextFork = { name = name, fromS = fromS }
					end
				end
			end
		end
		out.fork, out.nextFork = curFork, nextFork
	end
	local jcfg = w.Jumps
	local skipJump = type(jcfg) == "table" and jcfg.Count ~= nil and (tonumber(jcfg.Count) or 0) <= 0
	if not skipJump then
		local jump = AD.nextJumpInfo(s)
		if jump then
			out.jump, out.jumpName = jump.s, jump.name
		end
	end
	if not out.zone and not out.checkpoint and not out.roadblock and not out.fork and not out.nextFork and not out.jump then
		return nil
	end
	return out
end

AD.roadAreaText = function(s)
	-- 跟总览「路线」行同条件：路网读到且有车在跑（Road.off 是数字）才显示，大厅没车不显示
	if not Road.ok or Road.off == nil then
		return ""
	end
	local info = AD.roadAreaInfo(s)
	if not info then
		return ""
	end
	local pos = info.s
	local parts = {}
	if info.zone then
		local ztxt = "路段：" .. tostring(info.zone.idx) .. "/" .. tostring(info.zone.total) .. " " .. tostring(info.zone.name)
		local ztags = {}
		local zkind = type(info.zone.kind) == "string" and info.zone.kind ~= "" and info.zone.kind or nil
		if zkind == info.zone.name then
			zkind = nil
		end
		if zkind then
			ztags[#ztags + 1] = zkind
		end
		local zsurf = type(info.zone.surface) == "string" and info.zone.surface ~= "" and info.zone.surface or nil
		if zsurf and zsurf ~= zkind then
			ztags[#ztags + 1] = zsurf
		end
		local zroad = type(info.zone.road) == "string" and info.zone.road ~= "" and info.zone.road or nil
		if zroad and zroad ~= zkind and zroad ~= zsurf then
			ztags[#ztags + 1] = zroad
		end
		if #ztags > 0 then
			ztxt = ztxt .. "（" .. table.concat(ztags, " · ") .. "）"
		end
		parts[#parts + 1] = ztxt
		if info.zone.watchers then
			local wtxt = "本区看守 " .. tostring(math.floor(info.zone.watchers))
			if type(info.zone.watcher) == "string" and info.zone.watcher ~= "" then
				wtxt = wtxt .. "（" .. info.zone.watcher .. "）"
			end
			parts[#parts + 1] = wtxt
		elseif type(info.zone.watcher) == "string" and info.zone.watcher ~= "" then
			parts[#parts + 1] = "本区看守：" .. info.zone.watcher
		end
		if info.nextZone then
			parts[#parts + 1] = "下一段 " .. tostring(info.nextZone.name) .. " 还 " .. string.format("%.0f 格", math.max(0, info.nextZone.fromS - pos))
		else
			parts[#parts + 1] = "最后一段"
		end
	elseif info.nextZone then
		parts[#parts + 1] = "下一段 " .. tostring(info.nextZone.name) .. " 还 " .. string.format("%.0f 格", math.max(0, info.nextZone.fromS - pos))
	end
	if info.fork then
		parts[#parts + 1] = "当前岔路：" .. tostring(info.fork.name)
	elseif info.nextFork then
		parts[#parts + 1] = "下一岔路 " .. tostring(info.nextFork.name) .. " 还 " .. string.format("%.0f 格", math.max(0, info.nextFork.fromS - pos))
	end
	if info.checkpoint then
		parts[#parts + 1] = "下一里程牌 剩 " .. string.format("%.0f 格", math.max(0, info.checkpoint - pos)) .. "（第 " .. tostring(info.checkpointIdx or "?") .. "/" .. tostring(info.checkpointTotal or "?") .. " 个）"
	end
	if info.roadblock then
		local st = info.roadblockStyle
		parts[#parts + 1] = "下一路障 剩 " .. string.format("%.0f 格", math.max(0, info.roadblock - pos)) .. (type(st) == "string" and st ~= "" and ("（" .. st .. "）") or "")
	end
	if info.jump then
		parts[#parts + 1] = "下一跳台 剩 " .. string.format("%.0f 格", math.max(0, info.jump - pos))
	end
	return table.concat(parts, " · ")
end

-- v3.8.18 新功能：读游戏 World.Pads / Wrecks / Barricades，算当前或下一特殊路段、下一残骸 / 挡板
AD.roadExtraInfo = function(s)
	local w = G.World
	if type(w) ~= "table" then
		return nil
	end
	if s == nil then
		s = tonumber(Road.s)
	end
	if type(s) ~= "number" then
		return nil
	end
	local out = { s = s }
	local pads = w.Pads
	if type(pads) == "table" then
		local curPad, nextPad = nil, nil
		for i = 1, #pads do
			local p = pads[i]
			if type(p) == "table" then
				local fromS, toS = tonumber(p.fromS), tonumber(p.toS)
				if fromS and toS then
					local name = p.name or p.Name or "?"
					if s >= fromS and s <= toS then
						curPad = { name = name, fromS = fromS, toS = toS }
					elseif fromS > s + 1 and (not nextPad or fromS < nextPad.fromS) then
						nextPad = { name = name, fromS = fromS, toS = toS }
					end
				end
			end
		end
		out.pad, out.nextPad = curPad, nextPad
	end
	local obs, obsKind = nil, nil
	local wrecks = w.Wrecks
	if type(wrecks) == "table" then
		for i = 1, #wrecks do
			local row = wrecks[i]
			if type(row) == "table" then
				local x = tonumber(row[1]) or tonumber(row.s)
				if x and x > s + 1 and (not obs or x < obs) then
					obs, obsKind = x, "残骸"
				end
			end
		end
	end
	local barricades = w.Barricades
	if type(barricades) == "table" then
		for i = 1, #barricades do
			local row = barricades[i]
			if type(row) == "table" then
				local x = tonumber(row[1]) or tonumber(row.s)
				if x and x > s + 1 and (not obs or x < obs) then
					obs, obsKind = x, "挡板"
				end
			end
		end
	end
	out.obstacle, out.obstacleKind = obs, obsKind
	local signs = w.Signs
	if type(signs) == "table" then
		local nextSign = nil
		for i = 1, #signs do
			local row = signs[i]
			if type(row) == "table" then
				local x = tonumber(row[1]) or tonumber(row.s)
				local stext = tostring(row[3] or "")
				if stext ~= "" and string.match(stext, "%S") and x and x > s + 1 and (not nextSign or x < nextSign.s) then
					nextSign = {
						s = x,
						side = tonumber(row[2]),
						text = stext,
						kind = tostring(row[4] or ""),
					}
				end
			end
		end
		out.sign = nextSign
	end
	if not out.pad and not out.nextPad and not out.obstacle and not out.sign then
		return nil
	end
	return out
end

AD.roadExtraText = function(s)
	if not Road.ok or Road.off == nil then
		return ""
	end
	local info = AD.roadExtraInfo(s)
	if not info then
		return ""
	end
	local pos = info.s
	local parts = {}
	if info.pad then
		parts[#parts + 1] = "当前特殊路段：" .. tostring(info.pad.name)
	elseif info.nextPad then
		parts[#parts + 1] = "下一特殊路段 " .. tostring(info.nextPad.name) .. " 还 " .. string.format("%.0f 格", math.max(0, info.nextPad.fromS - pos))
	end
	if info.obstacle then
		parts[#parts + 1] = "下一" .. tostring(info.obstacleKind or "障碍") .. " 剩 " .. string.format("%.0f 格", math.max(0, info.obstacle - pos))
	end
	if info.sign then
		local st = tostring(info.sign.text or "")
		if st ~= "" then
			st = string.gsub(st, "\r", "")
			st = string.gsub(st, "\n", " / ")
			local kind = tostring(info.sign.kind or "")
			parts[#parts + 1] = "下一路牌 剩 " .. string.format("%.0f 格", math.max(0, info.sign.s - pos))
				.. (kind ~= "" and ("（" .. kind .. "）") or "") .. "：" .. st
		end
	end
	if #parts == 0 then
		return ""
	end
	return "前方：" .. table.concat(parts, " · ")
end

-- v3.8.23 优化：冲刺冷却秒数格式化提成固定函数，不在 finaleLineText 里每次新建闭包
AD.finaleSpanText = function(v)
	if type(v) ~= "table" then
		return nil
	end
	local a, b = tonumber(v[1]), tonumber(v[2])
	if not a then
		return nil
	end
	b = b or a
	if a == b then
		return string.format("%.0f 秒一次", a)
	end
	return string.format("%.0f–%.0f 秒一次", a, b)
end

-- v3.8.21 新功能：终点冲刺段提示（游戏 Config.Finale 的 From / SwipeCooldown / ThrowCooldown）
AD.finaleLineText = function(s)
	if not Road.ok or Road.off == nil then
		return ""
	end
	local fc = G.FinaleCfg
	if type(fc) ~= "table" then
		return ""
	end
	if s == nil then
		s = tonumber(Road.s)
	end
	if not s then
		return ""
	end
	local w = G.World
	local finishS = type(w) == "table" and tonumber(w.FinishS) or tonumber(Road.len)
	if not finishS or finishS <= 0 then
		return ""
	end
	local from = tonumber(fc.From) or 0.8
	if from < 0 or from > 1 then
		from = 0.8
	end
	if s < finishS * from then
		return ""
	end
	local txt = "终点冲刺：最后 " .. string.format("%.0f%%", (1 - from) * 100)
	local sw = AD.finaleSpanText(fc.SwipeCooldown)
	if sw then
		txt = txt .. " · 追兵拍打 " .. sw
	end
	local th = AD.finaleSpanText(fc.ThrowCooldown)
	if th then
		txt = txt .. " · 扔东西 " .. th
	end
	return txt
end

-- v3.8.26 新功能：终点冲刺广播（游戏 Config.Finale.Radio 的 Enter / Countdown，%s 换成玩家名）
AD.finaleRadioLineText = function(s)
	if not Road.ok or Road.off == nil then
		return ""
	end
	local fc = G.FinaleCfg
	if type(fc) ~= "table" then
		return ""
	end
	local radio = fc.Radio
	if type(radio) ~= "table" then
		return ""
	end
	if s == nil then
		s = tonumber(Road.s)
	end
	if not s then
		return ""
	end
	local w = G.World
	local finishS = type(w) == "table" and tonumber(w.FinishS) or tonumber(Road.len)
	if not finishS or finishS <= 0 then
		return ""
	end
	local from = tonumber(fc.From) or 0.8
	if from < 0 or from > 1 then
		from = 0.8
	end
	if s < finishS * from then
		return ""
	end
	local remain = finishS - s
	if remain < 0 then
		remain = 0
	end
	local msg, bestAt = nil, nil
	local countdown = radio.Countdown
	if type(countdown) == "table" then
		for i = 1, #countdown do
			local row = countdown[i]
			if type(row) == "table" then
				local at = tonumber(row[1])
				local text = tostring(row[2] or "")
				if at and text ~= "" and remain <= at and (not bestAt or at < bestAt) then
					bestAt, msg = at, text
				end
			end
		end
	end
	if not msg then
		local enter = radio.Enter
		if type(enter) == "string" and enter ~= "" then
			msg = enter
		end
	end
	if not msg then
		return ""
	end
	local pname = "你"
	if LocalPlayer then
		local dn = LocalPlayer.DisplayName
		if type(dn) == "string" and dn ~= "" then
			pname = dn
		else
			local nm = LocalPlayer.Name
			if type(nm) == "string" and nm ~= "" then
				pname = nm
			end
		end
	end
	if string.find(msg, "%s", 1, true) then
		local pnameEsc = string.gsub(pname, "%%", "%%%%")
		msg = string.gsub(msg, "%%s", pnameEsc)
	end
	return "终点广播：还差 " .. string.format("%.0f 格", remain) .. " · " .. msg
end

-- v3.8.29 新功能：终点隧道 / 白屏提示（游戏 Config.Tunnel 的 Near / Before / WhiteOut / Coast + Config.Run.FinishShort）
AD.tunnelLineText = function(s)
	if not Road.ok or Road.off == nil then
		return ""
	end
	local tc = G.TunnelCfg
	if type(tc) ~= "table" then
		return ""
	end
	if s == nil then
		s = tonumber(Road.s)
	end
	if not s then
		return ""
	end
	local w = G.World
	local finishS = type(w) == "table" and tonumber(w.FinishS) or tonumber(Road.len)
	if not finishS or finishS <= 0 then
		return ""
	end
	local rc = G.RunCfg
	local short = type(rc) == "table" and tonumber(rc.FinishShort) or nil
	if not short then
		local before = tonumber(tc.Before)
		short = before and before + 6 or 0
	end
	if short < 0 then
		short = 0
	end
	local lineS = finishS - short
	local remain = lineS - s
	local near = tonumber(tc.Near) or 600
	if near <= 0 then
		near = 600
	end
	if remain > near then
		return ""
	end
	local txt
	if remain > 0 then
		txt = "终点隧道：还差 " .. string.format("%.0f", remain) .. " 格到终点线"
	elseif remain >= -near then
		txt = "终点隧道：已过终点线"
	else
		return ""
	end
	local parts = { txt }
	local white = tonumber(tc.WhiteOut)
	if white and white > 0 then
		parts[#parts + 1] = "过线白屏 " .. string.format("%.2f", white) .. " 秒"
	end
	local coast = tonumber(tc.Coast)
	if coast and coast > 0 then
		parts[#parts + 1] = "过线后自动滑行"
	end
	return table.concat(parts, " · ")
end

-- v3.8.22 新功能：本区广播文字（游戏 World.Zones[].radio，按区域进度轮换）
AD.zoneRadioLineText = function(s)
	if not Road.ok or Road.off == nil then
		return ""
	end
	local w = G.World
	local zones = type(w) == "table" and w.Zones or nil
	if type(zones) ~= "table" then
		return ""
	end
	if s == nil then
		s = tonumber(Road.s)
	end
	if not s then
		return ""
	end
	for i = 1, #zones do
		local z = zones[i]
		if type(z) == "table" then
			local fromS, toS = tonumber(z.fromS), tonumber(z.toS)
			if fromS and toS and s >= fromS and s <= toS then
				local r = z.radio
				local text = nil
				if type(r) == "table" and #r > 0 then
					local span = toS - fromS
					local idx = 1
					if span > 0 then
						idx = math.floor((s - fromS) / span * #r) + 1
					end
					if idx < 1 then
						idx = 1
					elseif idx > #r then
						idx = #r
					end
					if type(r[idx]) == "string" and r[idx] ~= "" then
						text = r[idx]
					end
				elseif type(r) == "string" and r ~= "" then
					text = r
				end
				if text then
					return "广播：" .. text
				end
			end
		end
	end
	return ""
end

-- v3.8.24 新功能：官方小提示轮换（游戏 Config.Tips 的 Touch + Everyone，按 Change 秒换一条）
AD.tipLineText = function(ts)
	local tc = G.TipsCfg
	if type(tc) ~= "table" then
		AD._tipPoolCfg, AD._tipPool = nil, nil
		return ""
	end
	-- v3.8.25 优化：同一份 Tips 配置只建一次提示池，不再每 0.5 秒刷新重建两张表
	local pool = AD._tipPool
	if AD._tipPoolCfg ~= tc or type(pool) ~= "table" then
		pool = {}
		local touch = tc.Touch
		if type(touch) == "table" then
			for i = 1, #touch do
				if type(touch[i]) == "table" then
					pool[#pool + 1] = touch[i]
				end
			end
		end
		local every = tc.Everyone
		if type(every) == "table" then
			for i = 1, #every do
				if type(every[i]) == "table" then
					pool[#pool + 1] = every[i]
				end
			end
		end
		AD._tipPoolCfg, AD._tipPool = tc, pool
	end
	if #pool == 0 then
		return ""
	end
	local change = tonumber(tc.Change) or 9
	if change <= 0 then
		change = 9
	end
	if type(ts) ~= "number" then
		ts = now()
	end
	local idx = math.floor(ts / change) % #pool + 1
	local one = pool[idx]
	local txt = one.Short
	if type(txt) ~= "string" or txt == "" then
		txt = one.Text
	end
	if type(txt) ~= "string" or txt == "" then
		return ""
	end
	return "小提示：" .. txt
end

-- v3.8.7 新功能：跑着时按本趟均速预估剩余时间 / 到终点总用时（总览和自动开车页共用一份算法）
AD.runEtaInfo = function()
	if not Road.ok or Drive.startS == nil or Road.s == nil or not Drive.startedAt then
		return nil
	end
	local len = tonumber(Road.len)
	if not len or len <= 0 then
		return nil
	end
	local elapsed = now() - Drive.startedAt
	local dist = (tonumber(Road.s) or 0) - (tonumber(Drive.startS) or 0)
	local remain = len - (tonumber(Road.s) or 0)
	if elapsed <= 0 or dist <= 1 or remain <= 1 then
		return nil
	end
	local eta = elapsed * remain / dist
	local total = elapsed + eta
	local avg = dist / elapsed
	return eta, total, avg, remain, elapsed, dist
end

-- v3.8.7 新功能：预估到终点总用时跟最快纪录差多少（没有最快纪录返回空串）
AD.etaVsBestTag = function(total)
	if total == nil or Drive.bestTime == nil then
		return ""
	end
	local d = total - Drive.bestTime
	if d > 1 then
		return "（比最快慢 " .. fmtTime(d) .. "）"
	elseif d < -1 then
		return "（比最快快 " .. fmtTime(-d) .. "）"
	end
	return "（平最快）"
end

-- v3.8.7 新功能：自动开车页的粗估行（含预计总用时和跟最快纪录的差距；没数据返回 nil）
AD.runEtaText = function()
	local eta, total, avg, remain = AD.runEtaInfo()
	if not eta then
		return nil
	end
	-- v3.8.15：行尾再接按当前速度预计能拿什么勋章
	return string.format("粗估还要 %s 到终点（按这一趟平均速度 %.0f 格/秒，剩 %.0f 格）· 预计总用时 %s", fmtTime(eta), avg, remain, fmtTime(total)) .. AD.etaVsBestTag(total) .. AD.etaMedalTag(total)
end

--------------------------------------------------------------------------------
-- 接管 CarInput.Read（自动开车 input 模式 / 自动油门 / 预装功能共用）
-- 键名大小写按 KeDa8 单源大写回填
-- v2.2.3：只读写「游戏自己那一套」键名（第一次拿到表时认，存在 Wish.input.canon）。
--   以前大小两套都写：游戏每帧只清它自己那套，另一套（我们写的影子键）没人清，
--   下一帧又拿「Handbrake==true 或 handbrake==true」去读 → 读到自己留下的 true →
--   手刹被自己锁死在开的位置（一拉「手」车就再也不动）。现在不写影子键了；
--   这一帧没要改的东西就原样放走，一个字段都不写。
--------------------------------------------------------------------------------
local Hook = {}
Hook.read = nil

-- 按认好的那套键名读游戏这一帧的输入
local function readInput(t)
	if Wish.input.canon == "lower" then
		return tonumber(t.throttle) or 0, tonumber(t.brake) or 0, tonumber(t.steer) or 0, t.handbrake == true
	end
	return tonumber(t.Throttle) or 0, tonumber(t.Brake) or 0, tonumber(t.Steer) or 0, t.Handbrake == true
end

-- 一帧输入表怎么改：按优先级叠（终点缓停 > 自动开车 > 自动油门 > 听令 > 冲线 > 手刹）
-- 返回 true = 写过字段；false = 跟游戏给的一模一样，原样放走
AD.feedInput = function(t)
	local th, br, st, hb = readInput(t)
	local oTh, oBr, oSt, oHb = th, br, st, hb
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
		if oBr <= 0.05 then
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
	-- v2.2.3：没要改的东西（没开自动 / 自动油门 / 听令文字 / 冲线 / 手刹）→ 一个字段都不写
	if th == oTh and br == oBr and st == oSt and hb == oHb then
		return false
	end
	if Wish.input.canon == "lower" then
		t.throttle = th; t.brake = br; t.steer = st; t.handbrake = hb
	else
		t.Throttle = th; t.Brake = br; t.Steer = st; t.Handbrake = hb
	end
	return true
end

Hook.make = function()
	return function(...)
		local t = G.origRead(...)
		if type(t) ~= "table" or select(1, ...) == true then
			return t
		end
		-- v2.2.2：表已经被判定写不进去（游戏锁表 / 冻结）→ 原样还回去，不碰
		if Wish.input.writeBlocked then
			return t
		end
		if not Wish.input.keys then
			local k = {}
			local hasU, hasL = false, false
			for kk in pairs(t) do
				local nm = tostring(kk)
				k[#k + 1] = nm
				if nm == "Throttle" or nm == "Brake" or nm == "Steer" or nm == "Handbrake" then
					hasU = true
				elseif nm == "throttle" or nm == "brake" or nm == "steer" or nm == "handbrake" then
					hasL = true
				end
			end
			Wish.input.keys = table.concat(k, ",")
			-- v2.2.3：认下游戏自己用的那套键名（第一次读，还没写过任何东西），以后只读写这一套
			Wish.input.canon = (hasL and not hasU) and "lower" or "upper"
		end
		-- v2.2.2：写字段包一层 pcall：表被冻结 / 只读时赋值会抛错，以前会把游戏自己的读输入也带崩（手动加油门没反应）
		local okW, errW = pcall(AD.feedInput, t)
		if not okW then
			Wish.input.writeBlocked = true
			Wish.input.msg = "CarInput.Read 的表写不进去（游戏锁了）：输入接管 / 自动油门 / 听令刹车用不了，手动开车不受影响"
			if Wish.ac and Wish.ac.write then
				Wish.ac.write("输入:表写不进", tostring(errW))
			end
			return t
		end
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
	-- v2.2.2：输入表写不进去就把钩子卸掉、不再装（装着只会每次读输入都撞锁）
	if Wish.input.writeBlocked then
		if G.readHooked then
			-- v2.28.0：pcall 闭包 → 固定函数 Lib.xSetIndex
			pcall(Lib.xSetIndex, cin, "Read", G.origRead)
			G.readHooked = false
		end
		return false, Wish.input.msg or "CarInput.Read 的表写不进去，输入接管用不了"
	end
	local want = Cfg.autoDrive or Cfg.autoGas or Pre.needHook
	if want then
		if not G.readHooked then
			if not Hook.read then
				Hook.read = Hook.make()
			end
			local ok = pcall(Lib.xSetIndex, cin, "Read", Hook.read)
			if not ok then
				return false, "CarInput.Read 写不进去"
			end
			G.readHooked = true
		end
		return true
	elseif G.readHooked then
		pcall(Lib.xSetIndex, cin, "Read", G.origRead)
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
	-- v2.15.0：3 处 pcall 闭包换固定函数（加力 / 调校开着时每 0.4 秒调一次）
	local okR, rg = pcall(Lib.xRig, cct)
	if not (okR and type(rg) == "table") then
		return false, "现在车上没 rig（车还没起步，或者没坐在车上）"
	end
	if not on then
		if G.origTune and G.boostRig == rg and rg.Tune == G.boostTune then
			pcall(Lib.xSetIndex, rg, "Tune", G.origTune)
		end
		G.boostTune = nil
		G.boostRig = nil
		G.boostCopy = nil   -- v2.23.0：副本和它的签名一起清
		G.boostSig = nil
		return true
	end
	if rg.Tune ~= G.boostTune or G.boostRig ~= rg then
		if type(rg.Tune) ~= "table" then
			return false, "rig.Tune 不是表"
		end
		G.origTune = rg.Tune
		G.boostRig = rg
		G.baseTune = deepCopy(rg.Tune)
		-- v2.23.0：底子换了（游戏把 Tune 换掉 / 换了车）→ 上次那份副本和签名作废，下面重抄重做
		G.boostCopy = nil
		G.boostSig = nil
	end
	if type(G.baseTune) ~= "table" then
		return false, "没有 Tune 的底子"
	end
	-- 五维调校（没开就全是 1，等于不改）
	local pw, tp, gr, bk, sr = 1, 1, 1, 1, 1
	if Cfg.tuneOn then
		pw = clamp(tonumber(Cfg.tunePower) or 1, 1, 10)
		tp = clamp(tonumber(Cfg.tuneTop) or 1, 1, 5)
		gr = clamp(tonumber(Cfg.tuneGrip) or 1, 0.8, 6)
		bk = clamp(tonumber(Cfg.tuneBrakes) or 1, 1, 10)
		sr = clamp(tonumber(Cfg.tuneSteer) or 1, 0.8, 5)
	end
	-- v2.23.0：倍率 / 加力都没变 → 复用上次那份副本（原来每 0.4 秒 deepCopy 一遍整张 Tune）
	local sig = pw .. "|" .. tp .. "|" .. gr .. "|" .. bk .. "|" .. sr .. "|" .. (Cfg.boost and "1" or "0") .. "|" .. tostring(Cfg.boostMul or "")
	local copy = G.boostCopy
	if type(copy) ~= "table" or G.boostSig ~= sig then
		copy = deepCopy(G.baseTune)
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
		G.boostCopy = copy
		G.boostSig = sig
	end
	local ok = pcall(Lib.xSetIndex, rg, "Tune", copy)
	if not ok then
		return false, "Tune 写不进去"
	end
	G.boostTune = copy
	return true
end

--------------------------------------------------------------------------------
-- 去雾 / 提亮（2.0.1：抢写提前到最晚 + 多处兜底，关掉还原）
-- 游戏一直把 Lighting.FogEnd 等改回原值：以前只在 RenderPriority.Camera+1（200）
-- 的渲染步和属性信号里抢，游戏要是在更晚的渲染步 / 心跳 / 镜头阶段写，就永远输给它。
-- 现在：
--   1) 渲染步绑到 Enum.RenderPriority.Last + 1（2001），别的渲染步都跑完才轮到我们；
--   2) 有 RunService.PreRender 就再接一道（排在所有渲染步之后、画面出来之前）；
--   3) 心跳再兜底一次（游戏在 Stepped / Heartbeat 里写的，下一拍前就盖回去）；
--   4) 属性变化信号里先写一次，再 task.defer 等这一拍跑完补一次（防游戏后手写回来）；
--   5) Atmosphere（Density/Haze/Glare）和提亮 ColorCorrection 也每帧盯（每 6 帧查一次），
--      不再只靠 0.2 秒轮询；
--   6) 每条属性单独 pcall，一条写不进去不连坐后面的。
--------------------------------------------------------------------------------
local Fg = {}
Fg.busy = false      -- 防信号里自己写回去又绕回来，同一条调用栈不死循环
Fg.pendingDefer = false

Fg.same = function(prop, cur)
	local t = C.fogTarget[prop]
	if type(t) == "table" and cur ~= nil and type(cur) == "table" and cur.R ~= nil then
		return math.abs(cur.R - t.R) < 0.001 and math.abs(cur.G - t.G) < 0.001 and math.abs(cur.B - t.B) < 0.001
	end
	return cur == t
end

-- 单条属性写：一条失败不连坐别的
Fg.set = function(prop, v)
	if v == nil then
		return false
	end
	-- v2.14.0：固定函数 pcall，不再每次建闭包（去雾盯着的每帧要调 7 次读 + 若干次写）
	local ok = pcall(Lib.xSetIndex, Lighting, prop, v)
	return ok == true
end

-- 只写对不上的那几条（少碰没被改的属性，少惊动游戏那边的监听）
Fg.fix = function()
	local wrote = false
	-- v2.35.0：7 个属性一次读完（原来 7 次 pcall(Lib.xIndex, Lighting, 属性)）；读不到就退回逐个读
	local okR, v1, v2, v3, v4, v5, v6, v7 = pcall(Lib.xFogRead, Lighting)
	if not okR then
		for _, prop in ipairs(C.fogProps) do
			local okG, cur = pcall(Lib.xIndex, Lighting, prop)
			if not Fg.same(prop, okG and cur) then
				Fg.set(prop, C.fogTarget[prop])
				wrote = true
			end
		end
		return wrote
	end
	local T = C.fogTarget
	if not Fg.same("FogEnd", v1) then Fg.set("FogEnd", T.FogEnd); wrote = true end
	if not Fg.same("FogStart", v2) then Fg.set("FogStart", T.FogStart); wrote = true end
	if not Fg.same("Brightness", v3) then Fg.set("Brightness", T.Brightness); wrote = true end
	if not Fg.same("ClockTime", v4) then Fg.set("ClockTime", T.ClockTime); wrote = true end
	if not Fg.same("GlobalShadows", v5) then Fg.set("GlobalShadows", T.GlobalShadows); wrote = true end
	if not Fg.same("Ambient", v6) then Fg.set("Ambient", T.Ambient); wrote = true end
	if not Fg.same("OutdoorAmbient", v7) then Fg.set("OutdoorAmbient", T.OutdoorAmbient); wrote = true end
	return wrote
end

-- 全量写一遍（开去雾的时候用）
Fg.write = function()
	for _, prop in ipairs(C.fogProps) do
		Fg.set(prop, C.fogTarget[prop])
	end
end

Fg.ccOk = function(cc)
	local okP, par = pcall(Lib.xParent, cc)
	return okP and par == Lighting
end

-- v2.14.0：提亮效果的 6 个属性写收进固定表函数（原来每次 pcall 都建闭包）
Fg.applyCc = function(cc)
	cc.Name = "DnsLightBoost"
	cc.Brightness = 0.35
	cc.Contrast = 0.12
	cc.Saturation = 0.08
	cc.Enabled = true
	cc.Parent = Lighting
end

Fg.ensureCc = function()
	local cc = Fog.cc
	if cc and not Fg.ccOk(cc) then
		cc = nil
		Fog.cc = nil
	end
	if not cc then
		local okF, old = pcall(Lib.xFindChild, Lighting, "DnsLightBoost")
		if okF and old and isA(old, "ColorCorrectionEffect") then
			cc = old
		else
			local okN, inst = pcall(Instance.new, "ColorCorrectionEffect")
			if okN then
				cc = inst
			end
		end
	end
	if cc then
		pcall(Fg.applyCc, cc)
		Fog.cc = cc
	end
end

-- v2.14.0：大气雾清零收进固定表函数（原来每次 pcall 建闭包）
Fg.zeroAtmo = function(atmo)
	atmo.Density = 0
	atmo.Haze = 0
	atmo.Glare = 0
end

-- 盯提亮：被删 / 被挪走 / 被关 / 亮度被改回 → 修好（返回有没有动过）
Fg.fixCc = function()
	local cc = Fog.cc
	if cc then
		-- v2.35.0：Parent / Enabled / Brightness 一次读完（原来 3 次 pcall）；读不到 / 不对 → 照旧 ensureCc 修一遍
		local okS, par, en, br = pcall(Lib.xCcState, cc)
		if okS and par == Lighting and en == true and type(br) == "number"
			and math.abs(br - 0.35) <= 0.001 then
			return false
		end
	end
	Fg.ensureCc()
	return true
end

Fg.findAtmo = function()
	local ok, a = pcall(Lib.xChildOfClass, Lighting, "Atmosphere")
	if ok and a then
		return a
	end
	local ok2, a2 = pcall(Lib.xFindChild, Lighting, "Atmosphere")
	if ok2 then
		return a2
	end
	return nil
end

Fg.saveAtmo = function(atmo)
	local okD, d = pcall(Lib.xIndex, atmo, "Density")
	local okH, h = pcall(Lib.xIndex, atmo, "Haze")
	local okG, g = pcall(Lib.xIndex, atmo, "Glare")
	Fog.atmoSaved = {
		Density = okD and d or 0.4,
		Haze = okH and h or 1.5,
		Glare = okG and g or 0.5,
	}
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
			Fg.saveAtmo(atmo)
		end
		pcall(Fg.zeroAtmo, atmo)
	end
end

-- 盯大气雾：Density / Haze / Glare 被改回、Atmosphere 被挪走 → 压回去（返回有没有动过）
Fg.fixAtmo = function()
	local atmo = Fog.atmo
	local okR, par, d, h, g = false, nil, nil, nil, nil
	if atmo then
		-- v2.35.0：Parent / Density / Haze / Glare 一次读完（原来 4 次 pcall）
		okR, par, d, h, g = pcall(Lib.xAtmoRead, atmo)
		if okR and par == nil then
			-- 被删了 / 被挪出 Lighting 再也找不到 → 重新找
			atmo = nil
			Fog.atmo = nil
			Fog.atmoSaved = nil
		end
	end
	if not atmo then
		atmo = Fg.findAtmo()
		if not atmo then
			return false
		end
		Fog.atmo = atmo
		if not Fog.atmoSaved then
			Fg.saveAtmo(atmo)
		end
		okR, par, d, h, g = pcall(Lib.xAtmoRead, atmo)
	end
	local fixed = false
	if not okR then
		-- 读不到（极端情况）→ 退回原来一条一条读
		local okP2, par2 = pcall(Lib.xIndex, atmo, "Parent")
		if okP2 and par2 ~= Lighting then
			local okS = pcall(Lib.xSetIndex, atmo, "Parent", Lighting)
			if okS then
				fixed = true
			end
		end
		local okD, d0 = pcall(Lib.xIndex, atmo, "Density")
		local okH, h0 = pcall(Lib.xIndex, atmo, "Haze")
		local okG, g0 = pcall(Lib.xIndex, atmo, "Glare")
		if (okD and d0 and d0 ~= 0) or (okH and h0 and h0 ~= 0) or (okG and g0 and g0 ~= 0) then
			pcall(Fg.zeroAtmo, atmo)
			fixed = true
		end
		return fixed
	end
	if par ~= Lighting then
		local okS = pcall(Lib.xSetIndex, atmo, "Parent", Lighting)
		if okS then
			fixed = true
		end
	end
	if (d and d ~= 0) or (h and h ~= 0) or (g and g ~= 0) then
		pcall(Fg.zeroAtmo, atmo)
		fixed = true
	end
	return fixed
end

Fg.disconnect = function()
	for _, c in ipairs(Fog.sigs or {}) do
		pcall(Lib.xDisconnect, c)
	end
	Fog.sigs = {}
	for _, c in ipairs(Fog.atmoSigs or {}) do
		pcall(Lib.xDisconnect, c)
	end
	Fog.atmoSigs = {}
	Fg.pendingDefer = false
end

-- 等这一拍跑完再补写一次（防游戏在同一个信号 / 同一帧里后手写回来）
Fg.schedDefer = function()
	if Fg.pendingDefer then
		return
	end
	Fg.pendingDefer = true
	task.defer(function()
		Fg.pendingDefer = false
		if STOPPED or not Cfg.noFog or not Fog.on then
			return
		end
		local f1 = Fg.fix()
		local f2 = Fg.fixAtmo()
		local f3 = Fg.fixCc()
		if f1 or f2 or f3 then
			Fog.deferRewrites = (Fog.deferRewrites or 0) + 1
		end
	end)
end

-- 属性被谁改了 → 马上写回去，再排一次推迟补写
Fg.onRestore = function(which)
	if STOPPED or not Cfg.noFog or not Fog.on then
		return
	end
	if Fg.busy then
		Fg.schedDefer()
		return
	end
	Fg.busy = true
	local fixed
	if which == "atmo" then
		fixed = Fg.fixAtmo()
	elseif which == "cc" then
		fixed = Fg.fixCc()
	else
		fixed = Fg.fix()
	end
	Fg.busy = false
	if fixed then
		Fog.restores = (Fog.restores or 0) + 1
		Fog.rewrites = (Fog.rewrites or 0) + 1
		Fg.schedDefer()
	end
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
					Fg.onRestore("light")
				end)
			end)
			if okC and conn then
				Fog.sigs[#Fog.sigs + 1] = conn
			end
		end
	end
	-- Atmosphere 的属性也盯上（游戏改大气雾密度也算被改回）
	local atmo = Fog.atmo
	if atmo then
		for _, prop in ipairs({ "Density", "Haze", "Glare" }) do
			local okS, sig = pcall(function()
				return atmo:GetPropertyChangedSignal(prop)
			end)
			if okS and sig then
				local okC, conn = pcall(function()
					return sig:Connect(function()
						Fg.onRestore("atmo")
					end)
				end)
				if okC and conn then
					Fog.atmoSigs[#Fog.atmoSigs + 1] = conn
				end
			end
		end
	end
end

Fg.renderStep = function()
	if STOPPED or not Cfg.noFog or not Fog.on then
		return
	end
	local f1 = Fg.fix()
	local f2, f3 = false, false
	Fog.frameN = (Fog.frameN or 0) + 1
	if Fog.frameN >= 6 then
		Fog.frameN = 0
		f2 = Fg.fixAtmo()
		f3 = Fg.fixCc()
	end
	if f1 or f2 or f3 then
		Fog.renderRewrites = (Fog.renderRewrites or 0) + 1
	end
end

Fg.hb = function()
	if STOPPED or not Cfg.noFog or not Fog.on then
		return
	end
	local f1 = Fg.fix()
	local f2 = Fg.fixAtmo()
	local f3 = Fg.fixCc()
	if f1 or f2 or f3 then
		Fog.hbRewrites = (Fog.hbRewrites or 0) + 1
	end
end

Fg.bound = false
Fg.bind = function()
	if not Fg.bound then
		local prio = 2001
		pcall(function()
			prio = Enum.RenderPriority.Last.Value + 1
		end)
		local ok = pcall(function()
			RunService:BindToRenderStep(C.fogBind, prio, Fg.renderStep)
		end)
		if ok then
			Fg.bound = true
			Fog.boundPrio = prio
		end
	end
	-- 心跳兜底（游戏在 Stepped / Heartbeat 里写的，下一拍前盖回去）
	if not Fog.hbConn then
		pcall(function()
			Fog.hbConn = RunService.Heartbeat:Connect(Fg.hb)
		end)
	end
	-- PreRender：真机有这个事件就接上，它排在所有渲染步之后、画面出来之前
	if not Fog.prConn then
		pcall(function()
			local sig = RunService.PreRender
			if sig and sig.Connect then
				Fog.prConn = sig:Connect(Fg.renderStep)
			end
		end)
	end
end

Fg.unbind = function()
	if Fg.bound then
		pcall(function()
			RunService:UnbindFromRenderStep(C.fogBind)
		end)
	end
	Fg.bound = false
	if Fog.hbConn then
		pcall(function()
			Fog.hbConn:Disconnect()
		end)
		Fog.hbConn = nil
	end
	if Fog.prConn then
		pcall(function()
			Fog.prConn:Disconnect()
		end)
		Fog.prConn = nil
	end
end

-- v2.14.0：关掉去雾时整块还原收进固定表函数（原来每次 pcall 建闭包）
Fg.restoreAll = function(s)
	Lighting.FogEnd = s.FogEnd
	Lighting.FogStart = s.FogStart
	Lighting.FogColor = s.FogColor
	Lighting.Brightness = s.Brightness
	Lighting.ClockTime = s.ClockTime
	Lighting.Ambient = s.Ambient
	Lighting.OutdoorAmbient = s.OutdoorAmbient
	Lighting.GlobalShadows = s.GlobalShadows
end
Fg.restoreAtmo = function(atmo, sv)
	atmo.Density = sv.Density
	atmo.Haze = sv.Haze
	atmo.Glare = sv.Glare
end

FogApply = function(on)
	if on then
		if not Fog.saved then
			local s = {}
			for _, prop in ipairs({ "FogEnd", "FogStart", "FogColor", "Brightness", "ClockTime", "Ambient", "OutdoorAmbient", "GlobalShadows" }) do
				local okV, v = pcall(Lib.xIndex, Lighting, prop)
				if okV then
					s[prop] = v
				end
			end
			Fog.saved = s
		end
		Fog.rewrites = 0
		Fog.restores = 0
		Fog.renderRewrites = 0
		Fog.hbRewrites = 0
		Fog.deferRewrites = 0
		Fog.frameN = 0
		Fg.write()
		Fg.ensureExtras()
		Fg.connect()
		Fg.bind()
		Fog.on = true
		Fog.msg = "开着，改完了"
		Fog.msgOk = false   -- v2.22.0：提示串被这里改过，缓存作废
		return true
	end

	Fg.disconnect()
	Fg.unbind()
	if Fog.saved then
		pcall(Fg.restoreAll, Fog.saved)
	end
	if Fog.cc then
		-- v2.31.0：pcall 闭包 → 现成的固定函数 Lib.xDestroy
		pcall(Lib.xDestroy, Fog.cc)
		Fog.cc = nil
	end
	if Fog.atmoSaved and Fog.atmo then
		pcall(Fg.restoreAtmo, Fog.atmo, Fog.atmoSaved)
	end
	Fog.on = false
	Fog.saved = nil
	Fog.cc = nil
	Fog.atmo = nil
	Fog.atmoSaved = nil
	Fog.msg = "关着"
	Fog.msgOk = false   -- v2.22.0：提示串被这里改过，缓存作废
	return true
end

FogTick = function()
	if STOPPED or not Cfg.noFog or not Fog.saved then
		return
	end

	local f1 = Fg.fix()
	local f2 = Fg.fixAtmo()
	local f3 = Fg.fixCc()
	if f1 or f2 or f3 then
		Fog.restores = (Fog.restores or 0) + 1
		Fog.rewrites = (Fog.rewrites or 0) + 1
	end

	-- 绑定被人卸了（不常见）→ 重新绑上
	if not Fg.bound or not Fog.hbConn then
		Fg.bind()
	end

	-- v2.22.0：5 个计数都没变就不重拼提示串（原来每 0.2 秒 string.format 一次）
	local rw, hw, dw, pw, rs = Fog.renderRewrites or 0, Fog.hbRewrites or 0, Fog.deferRewrites or 0, Fog.rewrites or 0, Fog.restores or 0
	if Fog.msgOk ~= true or Fog.msgR ~= rw or Fog.msgH ~= hw or Fog.msgD ~= dw or Fog.msgW ~= pw or Fog.msgS ~= rs then
		Fog.msgOk = true
		Fog.msgR, Fog.msgH, Fog.msgD, Fog.msgW, Fog.msgS = rw, hw, dw, pw, rs
		Fog.msg = string.format("开着 · 渲染步重写 %d · 心跳 %d · 推迟 %d · 轮询 %d · 被改回 %d 次",
			rw, hw, dw, pw, rs)
	end
end
Fog.Fg = Fg  -- 挂在 Fog 上，诊断 / 测试想直接调 Fg 也能拿到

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
		local ok, kids = pcall(Lib.xDescendants, par)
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
		-- v2.28.0：pcall 闭包 → 固定函数 Lib.xDisconnect
		pcall(Lib.xDisconnect, c)
	end
	Nc.sigs = {}
end

CarNoClipApply = function(on)
	if on then
		Cfg.carNoclip = true
		NoClip.auto = false
		NoClip.reapply = 0
		NoClip.resticks = 0
		NoClip.groundCount = 0
		NoClip.parts = 0
		NoClip.rescan = 0
		NoClip.list = {}
		NoClip.car = nil
		NoClip.lastScanAt = 0
		NoClip.groundBy = ""
		NoClip.msg = "开着，等下一轮贴上去"
		NoClip.msgOk = false   -- v2.22.0：提示串被这里改过，缓存作废
		return true
	end

	Cfg.carNoclip = false
	NoClip.auto = false
	local n = 0
	for p, v in pairs(NoClip.saved) do
		pcall(Lib.xSetCanCollide, p, v)
		n = n + 1
	end
	NoClip.saved = {}
	NoClip.list = {}
	NoClip.car = nil
	NoClip.parts = 0
	Nc.disconnectSigs()
	NoClip.msg = "关着（还原了 " .. n .. " 个零件的碰撞）"
	NoClip.msgOk = false   -- v2.22.0：提示串被这里改过，缓存作废
	return true
end

-- v2.28.0：贴地兜底射线（原来每次现建闭包）
Nc.noClipRay = function(pos)
	local excl = { pos and pos.Parent or nil }
	for _, x2 in ipairs(R.extras()) do
		excl[#excl + 1] = x2
	end
	R.noClip.FilterDescendantsInstances = excl
	return Workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -(C.rideH + 300), 0), R.noClip)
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
		-- v2.28.0：pcall 闭包 → 固定函数 Nc.noClipRay
		local okR, hit = pcall(Nc.noClipRay, pos)
		if okR and hit and hit.Position then
			return hit.Position.Y + C.rideH, "射线"
		end
	end
	return nil, "没有"
end

CarNoClipTick = function()
	if STOPPED then
		return
	end
	-- v2.2.0：路底行驶时自动临时穿上「车穿墙」（不用手动开）；关掉 / 全部停下 / 不跑了就还原
	local wantNc = Cfg.carNoclip == true or (Cfg.underRoad == true and Drive.running == true)
	if not wantNc then
		if NoClip.auto then
			CarNoClipApply(false)
		end
		return
	end
	if not Cfg.carNoclip then
		NoClip.auto = true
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
		NoClip.msgOk = false   -- v2.22.0：提示串被这里改过，下次重拼
		return
	end

	-- 零件表缓存：换车 / 表空 / 子件数变化（每 0.5 秒复核一次）才重扫
	local needRescan = (not NoClip.car or NoClip.car ~= ch or #NoClip.list == 0)
	if not needRescan and now() - (NoClip.lastScanAt or 0) > 0.5 then
		local par = ch.Parent
		local okN, n = pcall(Lib.xDescCount, par)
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
		local okN, n = pcall(Lib.xDescCount, ch.Parent)
		NoClip.childN = okN and n or 0
		for i = 1, #NoClip.list do
			local p = NoClip.list[i]
			local okS, sig = pcall(Lib.xPCCSignal, p)
			if okS and sig then
				local okC, conn = pcall(function()
					return sig:Connect(function()
						if NoClip.saved[p] ~= nil then
							pcall(Lib.xSetCanCollide, p, false)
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
		-- v2.7.0：逐零件的 pcall 不再建闭包（穿墙开着时全车零件 0.2 秒一轮）
		local okC, cc = pcall(Lib.xCanCollide, p)
		if NoClip.saved[p] == nil then
			NoClip.saved[p] = okC and cc or true
		end
		if okC and cc then
			pcall(Lib.xSetCanCollide, p, false)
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
	-- v2.21.0：这 5 个数字都没变就不重新拼提示串（原来每 0.2 秒 string.format 一次）
	local ptN, reN, gcN, rsN = NoClip.parts or 0, NoClip.reapply or 0, NoClip.groundCount or 0, NoClip.rescan or 0
	local byS = tostring(NoClip.groundBy or "没有")
	-- v2.22.0：提示串被别处改过（关掉 / 没找到车）时 msgOk 是 false → 一定要重拼
	if NoClip.msgOk ~= true or NoClip.msgP ~= ptN or NoClip.msgRe ~= reN or NoClip.msgGc ~= gcN
		or NoClip.msgRs ~= rsN or NoClip.msgBy ~= byS then
		NoClip.msgOk = true
		NoClip.msgP, NoClip.msgRe, NoClip.msgGc, NoClip.msgRs, NoClip.msgBy = ptN, reN, gcN, rsN, byS
		NoClip.msg = string.format("开着：关了 %d 个零件碰撞 · 重贴 %d 次 · 贴地 %d 次 · 重扫 %d 次（%s）",
			ptN, reN, gcN, rsN, byS)
	end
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
NoClipFrame = function()
	if STOPPED or not Cfg.carNoclip then
		return
	end
	-- v2.2.0：路底行驶时车就该在路面下面，别往上托
	if Cfg.underRoad and Drive.running then
		return
	end
	local ch = Car.chassis
	if not (ch and ch.Parent) then
		return
	end
	local okA, anch = pcall(Lib.xAnchored, ch)
	if okA and anch then
		return
	end
	local okP, pos = pcall(Lib.xPos, ch)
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
		pcall(Lib.xSetPos, ch, np)
		NoClip.resticks = (NoClip.resticks or 0) + 1
		if Wish.ac and Wish.ac.write then
			Wish.ac.write("穿墙:托底Position", np, nil)
		end
	elseif diff > 1 then
		local okV, v = pcall(Lib.xCarVel, ch)
		if okV and v then
			local want = clamp((diff - 0.5) * 6, 0, 30)
			local vy = v.Y + (want - v.Y) * 0.4
			pcall(Lib.xSetVel, ch, Vector3.new(v.X, vy, v.Z))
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
-- 转圈 / 车头朝后（v2.1.0 重写，照 Aero 的「旋转速度」「车头朝后」）
--   v1.9.2 那套只转外观件（Motor6D.Transform / Weld.C0 / 外观件 CFrame）全删了：
--   车轮、车门各转各的，跟车壳打架，真机看就是掉件 + 卡成 3 帧。
--   现在：物理接管（AD.physics）每帧只写一次车壳朝向
--       车壳朝向 = 路的方向 + 转圈角（+ 车头朝后 180 度）
--   车轮、车门这些都是焊在车上的，跟着车壳整辆刚性转，一帧就一次 CFrame 写入，
--   不卡也不掉件；车往哪走是原来那条速度矢量（AD.physics）在管，车照样沿路跑。
--   不在「自动开车 + 物理接管」时只算角度、界面写一句提示，不动车。
--------------------------------------------------------------------------------
Sp = {}

Sp.angle = 0      -- 当前转圈角（弧度）
Sp.resetState = function()
	Sp.angle = 0
end
Sp.resetState()

-- 现在的朝向偏移（弧度）：转圈角 + 车头朝后 180 度。AD.physics 摆车头时用。
Sp.yaw = function()
	local y = 0
	if Cfg.spin then
		y = y + (Sp.angle or 0)
	end
	if Cfg.spinBack then
		y = y + math.pi
	end
	return y
end

-- 清空状态（关开关 / 全部停下 / 到终点 都调）
Sp.restore = function()
	Wish.spin.angle = 0
	Wish.spin.turns = 0
	Wish.spin.active = false
	Wish.spin.mode = ""
	Wish.spin.writes = 0
	Wish.spin.msg = "关着"
	Sp.msgAt = nil  -- v2.15.0：清掉文案节流计时，下次开马上刷新
end

-- 每拍（Heartbeat）调一次：算转圈角 + 写界面那句话。真正摆车头在 AD.physics 里。
Sp.tick = function(ch, dt)
	local spinOn = Cfg.spin == true
	local backOn = Cfg.spinBack == true
	if not (spinOn or backOn) then
		if Wish.spin.active or (Sp.angle or 0) ~= 0 then
			Sp.restore()
		end
		-- v2.57.0：转圈 / 车头朝后关着时 DriveTick 每拍都调进来，已经是清零状态就不再重复写表
		if Sp.angle ~= 0 then
			Sp.angle = 0
		end
		if Wish.spin.msg ~= "关着" then
			Wish.spin.msg = "关着"
		end
		return
	end
	if not (ch and ch.Parent) then
		Wish.spin.active = false
		Wish.spin.msg = "没在车上，等坐上车再转"
		return
	end
	dt = tonumber(dt) or 0.016
	if dt < 0 then
		dt = 0
	elseif dt > 0.25 then
		dt = 0.25
	end
	if spinOn then
		local spd = clamp(tonumber(Cfg.spinSpeed) or 360, 90, 1440)
		Sp.angle = ((Sp.angle or 0) + math.rad(spd) * dt) % (2 * math.pi)
	end
	Wish.spin.angle = Sp.angle
	Wish.spin.turns = Sp.angle / (2 * math.pi)

	local physOn = Drive.running == true and Cfg.autoDrive == true and Cfg.driveMode ~= "input"
		and not Drive.endStopping and not Wish.finish.running
	-- v2.15.0：这两句文案原来每帧拼一次（转的时候一秒 60 次 string.format）→ 0.25 秒一次
	local msgNow = now()
	local msgDue = (Sp.msgAt == nil or msgNow - Sp.msgAt >= 0.25)
	if physOn then
		Wish.spin.active = true
		if spinOn then
			Wish.spin.mode = "整辆车（物理接管）"
			if msgDue then
				Sp.msgAt = msgNow
				Wish.spin.msg = string.format("转着，%d 度/秒（已转 %.1f 圈，整辆车转）",
					math.floor(tonumber(Cfg.spinSpeed) or 360), Wish.spin.turns)
			end
		else
			Wish.spin.mode = "车头朝后（物理接管）"
			Wish.spin.msg = "车头朝后开着（物理接管）"
		end
	else
		Wish.spin.active = false
		Wish.spin.mode = "等着"
		if msgDue then
			Sp.msgAt = msgNow
			Wish.spin.msg = "要「自动开车 + 物理接管」才会整辆车转（现在是 "
				.. tostring(Cfg.driveMode) .. (Drive.running and "" or " / 自动开车没开") .. "）"
		end
	end
end


--------------------------------------------------------------------------------
-- 路底行驶（v2.2.0，照视频 B「Aero暴力版」）
--   视频 B 里一开「启用自动驾驶」，车当场滚转 180°（车顶朝下、车轮朝上）掉到路面底下，
--   从地底下沿路网一路开到终点（220 公里/小时，20 英里 1:35.0，黄金）。路上的怪、路障、
--   桥洞全不碰，因为压根不在路面上。
--   做法：物理接管（AD.physics）每帧把车壳放到「路面高度 − 路底深度」那一层、再滚转 180°，
--   走线还是原来的速度矢量（跟转圈 / 车头朝后一个套路，一帧只写一次车壳 CFrame）；
--   顺带自动把车身零件碰撞关掉（CarNoClipTick / NoClipFrame 认这个开关，不用手动开车穿墙）。
--   只在「自动开车 + 物理接管」时生效；关自动开车 / 全部停下 / 到终点停，把车抬回路面。
--------------------------------------------------------------------------------
Under = {}

Under.wasOn = false   -- 上一帧还在路底（AD.physics 用：开关关掉的那一帧把车抬回路面）

Under.restore = function()
	Wish.under.active = false
	Wish.under.writes = 0
	Wish.under.msg = "关着"
	-- v2.5.0：文案缓存也清掉，下次进来重拼
	Wish.under.msgDepth = nil
	Wish.under.msgWhy = nil
end

-- 把车从路底抬回路面（停自动开车 / 全部停下 / 到终点停 / 关开关 时调；不在路底就什么都不做）
Under.liftBack = function(why)
	local ch = Car.chassis
	if not (ch and ch.Parent) then
		return false
	end
	if not (Under.wasOn or Wish.under.active or (Wish.under.writes or 0) > 0) then
		return false
	end
	Under.wasOn = false
	local sUse = type(Road.s) == "number" and Road.s or 0
	-- v2.21.0：pcall 闭包 → 现成的固定函数 Lib.xPos
	local okP, pos = pcall(Lib.xPos, ch)
	if Road.ok and okP and pos then
		local s2 = roadProject(pos.X, pos.Z)
		if type(s2) == "number" then
			sUse = s2
		end
	end
	local qx, qy, qz, dx, dz = roadPoint(sUse)
	if not (qx and qy and qz) then
		return false
	end
	if not (dx and dz) then
		dx, dz = 0, 1
	end
	local p = Vector3.new(qx, qy + C.rideH + 1, qz)
	-- v2.21.0：pcall 闭包 → 固定函数 Lib.xLiftBack
	local okC = pcall(Lib.xLiftBack, ch, p, dx, dz)
	if okC then
		Wish.under.lifts = (Wish.under.lifts or 0) + 1
		if Wish.ac and Wish.ac.write then
			Wish.ac.write("路底:抬回路面" .. (why ~= nil and ("(" .. tostring(why) .. ")") or ""))
		end
	end
	Under.restore()
	return okC
end

-- 每拍（Heartbeat）调一次：写状态 + 界面那句话。真正翻车 / 摆位置在 AD.physics 里。
Under.tick = function(ch)
	if not Cfg.underRoad then
		if Wish.under.active or (Wish.under.writes or 0) > 0 then
			Under.restore()
		end
		-- v2.57.0：路底行驶关着时 DriveTick 每拍都调进来，已经是关着状态就不再重复写 4 个字段
		if Wish.under.msg ~= "关着" then
			Wish.under.msg = "关着"
		end
		if Wish.under.msgDepth ~= nil then
			Wish.under.msgDepth = nil
		end
		if Wish.under.msgWhy ~= nil then
			Wish.under.msgWhy = nil
		end
		return
	end
	local depth = clamp(tonumber(Cfg.underDepth) or 12, 6, 60)
	if not (ch and ch.Parent) then
		Wish.under.active = false
		-- v2.23.0（修）：上面这句会盖掉提示串，4 个缓存也要一起清（不然车回来数字碰巧没变就不重拼了）
		Wish.under.msgDepth = nil
		Wish.under.msgWhy = nil
		Wish.under.msgMode = nil
		Wish.under.msgRun = nil
		Wish.under.msg = "没在车上，等坐上车再翻到路底"
		return
	end
	local physOn = Drive.running == true and Cfg.autoDrive == true and Cfg.driveMode ~= "input"
		and not Drive.endStopping and not Wish.finish.running
	if physOn then
		Wish.under.active = true
		-- v2.5.0：深度没变就不重拼这句话（原来每帧一次 string.format）
		local dInt = math.floor(depth)
		if Wish.under.msgDepth ~= dInt then
			Wish.under.msgDepth = dInt
			Wish.under.msgWhy = nil
			Wish.under.msg = string.format("在路底下开：深度 %d 格（车翻 180°，物理接管）", dInt)
		end
	else
		Wish.under.active = false
		Wish.under.msgDepth = nil
		-- v2.5.0：原因没变就不重拼（原来每帧一次字符串拼接）
		-- v2.17.0：原来每帧仍拼一遍 whyKey → 先比两个字段，变了才拼
		local dm = Cfg.driveMode
		local runOn = Drive.running == true
		if Wish.under.msgMode ~= dm or Wish.under.msgRun ~= runOn or Wish.under.msgWhy == nil then
			Wish.under.msgMode = dm
			Wish.under.msgRun = runOn
			local whyKey = tostring(dm) .. (runOn and "" or " / 自动开车没开")
			Wish.under.msgWhy = whyKey
			Wish.under.msg = "要「自动开车 + 物理接管」才会翻到路底下（现在是 " .. whyKey .. "）"
		end
	end
end

--------------------------------------------------------------------------------
-- 第三人称相机（v2.1.0，照 Aero 的「第三人称」页：启用第三人称 / 相机距离 / 相机穿墙）
--   每帧渲染步（Camera+1，排在游戏相机更新之后）里自己写 Camera.CFrame：
--     目标点 = 车壳位置上方 2.5 格；方向 = 车速水平方向（停着用路的方向，再不行用车头）；
--     相机放在目标点后方「相机距离」格，抬高 0.32 倍距离 + 3 格，看向目标点。
--   相机穿墙关：从目标点往相机位打一条射线，撞墙就把相机拉到墙前 1 格（不穿墙）；
--   相机穿墙开：不打射线，相机可以穿墙。
--   关掉时把 CameraType 还原成开之前那个（一般是 Custom）。
--   v2.2.1：不再锁视角 —— 手指在屏幕上划（PC 按住右键拖）能绕着车转视角：
--     横着划转左右（Cam.yaw），竖着划抬 / 压（Cam.pitch）；转过的角度一直保留（相对自动方向），
--     不划的时候照旧自动跟在车后；关掉第三人称 / 全部停下 就把角度归零（回正）。
--------------------------------------------------------------------------------
Cam = {}

Cam.bound = false
Cam.wasType = nil
Cam.writes = 0
Cam.yaw = 0           -- v2.2.1：手动转过的水平角（弧度，0 = 自动跟在车后）
Cam.pitch = 0         -- v2.2.1：手动转过的俯仰角（弧度，+ 往下压、- 往上抬）
Cam.sens = 0.008      -- v2.2.1：每划 1 像素转多少弧度（约 0.46 度）
Cam.dragTouch = nil   -- v2.2.1：正在拖的那根手指（同时只认第一根）
Cam.lastX = 0
Cam.lastY = 0
Cam.inputBound = false
Cam.conns = {}

-- v2.2.1：手动转视角（dx / dy 是这次划动的像素差）
Cam.addLook = function(dx, dy)
	Cam.yaw = Cam.yaw - (tonumber(dx) or 0) * Cam.sens
	Cam.pitch = clamp(Cam.pitch + (tonumber(dy) or 0) * Cam.sens, -1.1, 1.1)
	-- 偏航收在 ±π（转一整圈就回绕，免得越划数字越大）
	if Cam.yaw > math.pi then
		Cam.yaw = Cam.yaw - 2 * math.pi
	elseif Cam.yaw < -math.pi then
		Cam.yaw = Cam.yaw + 2 * math.pi
	end
end

-- v2.2.1：视角回正（关第三人称 / 全部停下 调）
Cam.lookReset = function()
	Cam.yaw = 0
	Cam.pitch = 0
	Cam.dragTouch = nil
end

-- v2.2.1：水平方向绕 Y 轴转 a 弧度（a < 0 往右看，a > 0 往左看）
Cam.rotY = function(dir, a)
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(dir.X * c + dir.Z * s, 0, -dir.X * s + dir.Z * c)
end

-- 相机朝车后看的方向：车速水平方向 → 路的方向 → 车头方向
Cam.dirOf = function(ch)
	-- v2.8.0：每帧都要调的，改用固定函数 pcall
	local okV, vel = pcall(Lib.xCarVel, ch)
	if okV and vel then
		local h = Vector3.new(vel.X, 0, vel.Z)
		if h.Magnitude > 5 then
			return h.Unit
		end
	end
	if Road.ok then
		local sNow = Road.s or 0
		-- v2.19.0：停车 / 很慢时每帧都走这条 → 同一个 s 的方向记下来（Cam.roadDir），不重复 roadPoint
		if Cam.roadDirS ~= sNow or not Cam.roadDir then
			Cam.roadDir = nil
			Cam.roadDirS = nil
			local _, _, _, fx, fz = roadPoint(sNow)
			if fx and fz then
				local m = math.sqrt(fx * fx + fz * fz)
				if m > 0.001 then
					Cam.roadDir = Vector3.new(fx / m, 0, fz / m)
					Cam.roadDirS = sNow
				end
			end
		end
		if Cam.roadDir then
			return Cam.roadDir
		end
	end
	local okC, cf = pcall(Lib.xCFrame, ch)
	if okC and cf then
		local lv = cf.LookVector
		local m = math.sqrt(lv.X * lv.X + lv.Z * lv.Z)
		if m > 0.001 then
			return Vector3.new(lv.X / m, 0, lv.Z / m)
		end
	end
	return Vector3.new(0, 0, 1)
end

-- 相机该放哪：want 是理想位置；穿墙关时打射线夹到墙前
-- v2.2.0：路底行驶（under=true）时相机也放到路底下、跟着翻过来（世界上下颠倒，照视频 B 的样子）
-- v2.2.1：多一个 pitch（手动俯仰，弧度）—— 抬高 / 压低相机，但始终看向目标点
-- v2.8.0：第三人称「相机穿墙关」每帧要打一条射线 —— 射线参数对象和过滤表改成复用的
-- （原来每帧 new 一个 RaycastParams 实例 + 一张新过滤表，一秒 60 个对象）
Cam.rayParam = nil
Cam.rayFilter = nil
Cam.raycast = function(ch, target, want)
	if not Workspace.Raycast or not RaycastParams then
		return nil
	end
	local rp = Cam.rayParam
	if not rp then
		rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		Cam.rayParam = rp
		Cam.rayFilter = {}
	end
	local fl = Cam.rayFilter
	local n = 0
	local cp = ch and ch.Parent
	if cp then
		n = n + 1
		fl[n] = cp
	end
	local chr = LocalPlayer and LocalPlayer.Character
	if chr and chr ~= cp then
		n = n + 1
		fl[n] = chr
	end
	for i = n + 1, #fl do
		fl[i] = nil
	end
	rp.FilterDescendantsInstances = fl
	return Workspace:Raycast(target, want - target, rp)
end

Cam.wantPos = function(ch, target, dist, dir, under, pitch)
	local upK = under and -1 or 1
	local elBase = math.atan(0.32 + 3 / dist)
	local el = clamp(elBase + (tonumber(pitch) or 0), -1.25, 1.25)
	local want = target - dir * dist + Vector3.new(0, upK * dist * math.tan(el), 0)
	if Cfg.camClip then
		return want
	end
	local ok, hit = pcall(Cam.raycast, ch, target, want)
	if ok and hit and hit.Distance then
		local d = math.max(1, hit.Distance - 1)
		want = target + (want - target).Unit * d
	end
	return want
end

Cam.step = function()
	if not Cfg.camThird then
		Cam.restore()
		return
	end
	local ch = Car.chassis
	local cam = Workspace.CurrentCamera
	if not (ch and ch.Parent and cam) then
		Wish.cam.active = false
		return
	end
	local okP, pos = pcall(Lib.xPos, ch)
	if not (okP and pos) then
		return
	end
	local dist = clamp(tonumber(Cfg.camDist) or 30, 5, 120)
	local dir = Cam.dirOf(ch)
	if math.abs(Cam.yaw) > 0.0001 then
		dir = Cam.rotY(dir, Cam.yaw)
	end
	local target = pos + Vector3.new(0, 2.5, 0)
	local under = (Wish.under and Wish.under.active) == true
	local want = Cam.wantPos(ch, target, dist, dir, under, Cam.pitch)
	if Cam.wasType == nil then
		local ct = Enum.CameraType.Custom
		local okT, c = pcall(Lib.xCamType, cam)
		if okT and c ~= nil then
			ct = c
		end
		Cam.wasType = ct
	end
	-- v2.13.0：已经写成 Scriptable 了就别每帧再写一次（一帧省一次 pcall 写）
	local ok1 = true
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		ok1 = pcall(Lib.xSetCamType, cam, Enum.CameraType.Scriptable)
	end
	local ok2 = pcall(Lib.xSetCamCFrame, cam, want, target, under)
	if ok1 and ok2 then
		Cam.writes = Cam.writes + 1
		Wish.cam.writes = Cam.writes
	end
	Wish.cam.active = true
	-- v2.5.0：这句提示原来每帧拼两次 string.format（一秒 60 次）→ 改成 0.25 秒一次
	local msgAt = now()
	if Cam.msgAt == nil or msgAt - Cam.msgAt >= 0.25 then
		Cam.msgAt = msgAt
		local tilt = ""
		if math.abs(Cam.yaw) > 0.01 or math.abs(Cam.pitch) > 0.01 then
			tilt = string.format(" · 手划视角 左右 %.0f° 俯仰 %.0f°", math.deg(Cam.yaw), math.deg(Cam.pitch))
		end
		Wish.cam.msg = string.format("第三人称开着：距离 %.0f 格 · 相机穿墙 %s%s · 手划屏幕能转视角%s", dist, Cfg.camClip and "开" or "关",
			under and " · 路底（上下颠倒）" or "", tilt)
	end
end

-- v2.2.1：装触摸 / 鼠标输入：手指划屏 → 转视角（鼠标右键拖着也认）
Cam.bindInput = function()
	if Cam.inputBound or not UserInputService then
		return
	end
	Cam.inputBound = true
	Cam.conns = {}
	local function add(sig, fn)
		if not sig then
			return
		end
		local ok, conn = pcall(function()
			return sig:Connect(fn)
		end)
		if ok and conn then
			Cam.conns[#Cam.conns + 1] = conn
		end
	end
	add(UserInputService.TouchStarted, function(t, gpe)
		if not Cfg.camThird or gpe then
			return
		end
		if Cam.dragTouch ~= nil then
			return
		end
		Cam.dragTouch = t
		local p = t and t.Position
		Cam.lastX = p and p.X or 0
		Cam.lastY = p and p.Y or 0
	end)
	add(UserInputService.TouchMoved, function(t, gpe)
		if Cam.dragTouch ~= t then
			return
		end
		local p = t and t.Position
		if not p then
			return
		end
		if gpe then
			-- 被界面吃掉的移动：只记位置不转（免得下一帧跳一大截）
			Cam.lastX = p.X
			Cam.lastY = p.Y
			return
		end
		Cam.addLook(p.X - Cam.lastX, p.Y - Cam.lastY)
		Cam.lastX = p.X
		Cam.lastY = p.Y
	end)
	local function endTouch(t)
		if Cam.dragTouch == t then
			Cam.dragTouch = nil
		end
	end
	add(UserInputService.TouchEnded, endTouch)
	add(UserInputService.InputEnded, function(inp)
		if inp and inp.UserInputType == Enum.UserInputType.Touch then
			endTouch(inp)
		end
	end)
	add(UserInputService.InputChanged, function(inp)
		if not inp or inp.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		if not Cfg.camThird then
			return
		end
		local down = false
		pcall(function()
			down = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButtonRight)
		end)
		if down then
			local d = inp.Delta
			if d then
				Cam.addLook(d.X, d.Y)
			end
		end
	end)
end

Cam.unbindInput = function()
	if not Cam.inputBound then
		Cam.dragTouch = nil
		return
	end
	Cam.inputBound = false
	-- v2.26.0：每个连接一个 pcall 闭包 → 固定函数 Lib.xConnClose
	for i = 1, #Cam.conns do
		pcall(Lib.xConnClose, Cam.conns[i])
	end
	Cam.conns = {}
	Cam.dragTouch = nil
end

Cam.restore = function()
	if Cam.bound then
		Cam.bound = false
		pcall(function()
			RunService:UnbindFromRenderStep("DnsCamThird")
		end)
	end
	Cam.unbindInput()
	Cam.lookReset()
	local cam = Workspace.CurrentCamera
	if cam and Cam.wasType ~= nil then
		pcall(function()
			cam.CameraType = Cam.wasType
		end)
	end
	Cam.wasType = nil
	Cam.writes = 0
	Cam.msgAt = nil
	Wish.cam.writes = 0
	Wish.cam.active = false
	Wish.cam.msg = "关着"
end

Cam.apply = function()
	if Cfg.camThird then
		if not Cam.bound then
			Cam.bound = true
			local ok = pcall(function()
				RunService:BindToRenderStep("DnsCamThird", Enum.RenderPriority.Camera.Value + 1, Cam.step)
			end)
			if not ok then
				Cam.bound = false
				Wish.cam.msg = "第三人称：绑渲染步失败"
			else
				Cam.bindInput()
			end
		end
	elseif Cam.bound then
		Cam.restore()
	end
end

-- 每拍调一次：管着绑 / 卸渲染步（开关可能在界面、读配置、全部停下 里改）
Cam.tick = function()
	if Cfg.camThird then
		if not Cam.bound then
			Cam.apply()
		end
	elseif Cam.bound then
		Cam.restore()
	end
end

--------------------------------------------------------------------------------
-- 飞天（C5）：默认锚定飞行；写不进退回速度写法；高度先 20 平滑抬到目标；保留被拉回计数
--------------------------------------------------------------------------------
Fly = {}  -- v2.24.0：从 local 改成全局（跟 Sp / Cam / Under 一样），诊断 / 测试能直接看 Fly.msgAt
Fly.ch = nil
Fly.s = nil
Fly.liftY = nil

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
		-- v2.24.0：两处 pcall 闭包 → 固定函数 Lib.xSetAnchored / Lib.xAnchored
		pcall(Lib.xSetAnchored, ch, Wish.fly.savedAnchored)
		local ok, back = pcall(Lib.xAnchored, ch)
		if ok and back == Wish.fly.savedAnchored then
			Wish.fly.anchorRestored = (Wish.fly.anchorRestored or 0) + 1
		end
	end
	Fly.ch = nil
	Fly.s = nil
	Fly.liftY = nil
	Wish.fly.lifted = false
	Wish.fly.mode = ""
	Wish.fly.line = false
	Wish.fly.msg = "关着"
	Fly.msgAt = nil  -- v2.24.0：清掉文案节流计时，下次开飞天马上刷新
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
		local okA, a = pcall(Lib.xAnchored, ch)
		Wish.fly.savedAnchored = okA and a or false
	end

	-- 尝试锚定
	local anchorOK = false
	pcall(Lib.xSetAnchored, ch, true)
	local okBack, back = pcall(Lib.xAnchored, ch)
	anchorOK = okBack and back == true
	Wish.fly.anchorOK = anchorOK
	Wish.fly.writeTries = (Wish.fly.writeTries or 0) + 1
	-- v2.9.0：飞天每帧都在跑，原来每帧拼 2~4 次 string.format → 改成 0.25 秒拼一次
	local flyNow = now()
	local flyDue = (Fly.msgAt == nil or flyNow - Fly.msgAt >= 0.25)
	if flyDue then
		Fly.msgAt = flyNow
	end

	local flySpeed = math.min(Cfg.maxSpeed, 200)
	-- v1.8：定时通关时飞天速度也按定时要求走（匀速 / 终点前等）
	if Cfg.timedRun and Wish.timed.apply then
		flySpeed = clamp(Wish.timed.apply(flySpeed, sc or Road.s or 0, Road.len), 0, 200)
	end
	-- v1.8：直线到终点——从车当前位置直接朝终点飞（直线最短），不沿路线拐
	local lineMode = Cfg.flyLine == true and Road.ok and (Road.len or 0) > 0
	local fx, fz = nil, nil
	if lineMode then
		local fx0, _, fz0 = roadPoint(Road.len)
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
			pcall(Lib.xLookCFrame, ch, np, dirV)
			if Wish.ac and Wish.ac.write then
				Wish.ac.write("飞天:锚定推进", np, true)
			end
		end
		Wish.fly.lifted = true
		if flyDue then
			Wish.fly.diag = string.format("模式=锚定%s · Anchored 原值=%s · 写回生效=%s · 高度差 %.0f · 被拉回 %d 次",
				lineMode and "·直线" or "·路线",
				tostring(Wish.fly.savedAnchored), tostring(anchorOK),
				pos and targetY and (pos.Y - targetY) or 0, Wish.fly.pullbacks or 0)
			Wish.fly.msg = string.format("飞着（锚定%s）：高出路面 %.0f 格（目标 +%d）· 速度 %.0f%s · 被拉回 %d 次",
				lineMode and "·直线" or "", pos.Y - groundY, Cfg.flyHeight, flySpeed,
				lineDist and string.format(" · 距终点 %.0f 格", lineDist) or "", Wish.fly.pullbacks or 0)
		end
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
		local flyVel = dir * fw + Vector3.new(0, vy, 0)
		pcall(Lib.xSetVel, ch, flyVel)
		if Wish.ac and Wish.ac.write then
			Wish.ac.write("飞天:速度写法")
		end
		if flyDue then
			Wish.fly.diag = string.format("锚定失败：Anchored 写不进去，改回速度写法%s；被拉回 %d 次",
				lineMode and "（直线方向）" or "", Wish.fly.pullbacks or 0)
			Wish.fly.msg = "锚定写不进去，改速度写法（被拉回 " .. tostring(Wish.fly.pullbacks or 0) .. " 次）"
		end
	end

	Fly.check(pos, v)
end

--------------------------------------------------------------------------------
-- 过弯漂移（C2）：方向 + 油门 + 手刹按住 ≥0.2s，不改 Tune / 速度 / 位置
--------------------------------------------------------------------------------
Drift = {}  -- v2.24.0：同上，从 local 改成全局，测试能直接看 Drift.throttleFloor
Drift.throttleFloor = 0

Drift.reset = function()
	Drive.inputHandbrake = false
	Wish.drift.active = false
	Wish.drift.phase = "idle"
	Wish.drift.handbrake = false
	Wish.drift.msg = "关着"
	Wish.drift.msgAt = nil  -- v2.24.0：清掉文案节流计时，下次开漂移马上刷新
	Drift.throttleFloor = 0
end

Drift.tick = function(v, steer)
	-- v2.10.0：先判开关，开着才去算东西 ——
	-- 原来不管漂移开没开，每帧都先调 AD.tuneRig()（一个闭包）+ AD.bendDeg()（建张表 + 5 次 roadPoint），
	-- 漂移关着时（绝大多数时间）这些数一个都用不上，白算
	if not (Cfg.drift and Drive.running and not Drive.endStopping) then
		if Wish.drift.active then
			Drift.reset()
		end
		Drift.throttleFloor = 0
		return steer, 0
	end
	local cct = G.CarController
	-- v2.25.0：漂移开着时这条路每帧都走 —— refreshCar 每 0.2 秒早把 Tune 记在 Car.tune 里 → 先用它，
	-- 还没读过（Car.rig == nil）才回落 AD.tuneRig（跟 v2.21.0 AD.input 卡住判定同一套写法）
	local tune = Car.tune
	if tune == nil and Car.rig == nil then
		tune = AD.tuneRig()
	end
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
			Wish.drift.holdUntil = nowAt + hold
			Wish.drift.count = (Wish.drift.count or 0) + 1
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
			-- 弯还在且车在漂 → 保持；否则出弯（物理接管不走游戏漂移状态，看弯还在就保持）
			if angAhead >= 8 and (driftOn or share > 0.05 or Cfg.driveMode ~= "input") then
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
		-- 输入接管才看游戏漂移状态（drifting / driftShare）；物理接管游戏没进漂移，只看弯度
			if Cfg.driveMode == "input" and not driftOn and share <= 0.05 then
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

	Wish.drift.handbrake = Drive.inputHandbrake == true
	-- v2.22.0：这句提示原来每帧拼一次（漂移开着时一秒 60 次 string.format）→ 0.25 秒一次
	if Wish.drift.msgAt == nil or nowAt - Wish.drift.msgAt >= 0.25 then
		Wish.drift.msgAt = nowAt
		Wish.drift.msg = string.format("漂着（%s） 弯度 %.1f° 速度 %.0f 手刹 %s · 已漂 %d 次",
			Wish.drift.phase, angAhead, v, Drive.inputHandbrake and "开" or "关", Wish.drift.count or 0)
	end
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
-- 一个弯允许多快（vt）：两种模式共用这一份（曲线限速 + 弯道最高速度 + 低调 + 到终点前减速 + 定时通关）
AD.speedPlan = function(sc)
	local rln = Road.len or 0
	local vm = tonumber(Cfg.maxSpeed) or 300
	if Cfg.stealth and (tonumber(Cfg.stealthSpeed) or 0) > 0 then
		vm = math.min(vm, Cfg.stealthSpeed)
	end
	local curved = false
	if Cfg.cornerBrake then
		-- v2.13.0：16 + 20 和下一项 36 是同一个路点 → 相邻视距共用刚算的 b 点（每帧 14 次 roadPoint → 13 次）
		local prevBx, prevBz
		for i = 1, #C.horizons do
			local d = C.horizons[i]
			local ax, az
			if i > 1 and d == C.horizons[i - 1] + 20 then
				ax, az = prevBx, prevBz
			else
				local _, _, _, pax, paz = roadPoint(sc + d)
				ax, az = pax, paz
			end
			local _, _, _, bx, bz = roadPoint(sc + d + 20)
			prevBx, prevBz = bx, bz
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
		vm = AD.timedApply(vm, sc, rln)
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
-- v2.9.0：侧向避障物理接管时每帧都要打 1~3 条射线，原来整段包在 pcall(function() …) 里（每帧一个闭包）
function Lib.xSideProbe(pos, dir, rgt, v)
	R.params.FilterDescendantsInstances = R.extras()
	local org = pos + Vector3.new(0, 1.2, 0)
	local fd = v * 0.5 + 12
	if Workspace:Raycast(org, (dir + Vector3.new(0, 0.1, 0)).Unit * fd, R.params) then
		local a1 = Workspace:Raycast(org, (dir + rgt * 0.6).Unit * fd, R.params)
		local a2 = Workspace:Raycast(org, (dir - rgt * 0.6).Unit * fd, R.params)
		if a1 and (not a2 or a2.Distance > a1.Distance) then
			return -1
		elseif a2 then
			return 1
		end
	end
	return 0
end

AD.sideProbe = function(pos, dir, rgt, v)
	if Cfg.carNoclip or Cfg.underRoad then
		return 0
	end
	if not (R.params and Workspace.Raycast) then
		return 0
	end
	local ok, sd = pcall(Lib.xSideProbe, pos, dir, rgt, v)
	if ok and type(sd) == "number" then
		return sd
	end
	return 0
end

-- 正前方有没有挡（input 模式轻刹用）
function Lib.xFrontHit(pos, dir, fd)
	R.params.FilterDescendantsInstances = R.extras()
	return Workspace:Raycast(pos + Vector3.new(0, 1.2, 0), dir * fd, R.params)
end

AD.frontHit = function(pos, dir, fd)
	if not (R.params and Workspace.Raycast) then
		return false, nil
	end
	local ok, hit = pcall(Lib.xFrontHit, pos, dir, fd)
	if ok and hit then
		return true, hit.Distance
	end
	return false, nil
end

-- v2.16.0：冲线滑行每帧那条贴地向下射线（原 finishSprintStep 里的 pcall 闭包 + 每帧新建过滤表）
-- 返回 true = 车底下 2 格内有地（dy 要抬到 45）
function Lib.xSprintFloorHit(ch, chr, pos)
	if not (R.params and Workspace.Raycast) then
		return false
	end
	local fl = R.sprintFilter
	if not fl then
		fl = {}
		R.sprintFilter = fl
	end
	local n = 0
	if ch then
		n = n + 1
		fl[n] = ch
	end
	if chr and chr ~= ch then
		n = n + 1
		fl[n] = chr
	end
	for i = n + 1, #fl do
		fl[i] = nil
	end
	R.params.FilterDescendantsInstances = fl
	local hit = Workspace:Raycast(pos, Vector3.new(0, -60, 0), R.params)
	R.params.FilterDescendantsInstances = R.extras()
	return hit ~= nil and hit.Distance ~= nil and hit.Distance < 2
end

-- rig().Tune（卡住判定阈值用）
AD.tuneRig = function()
	local cct = G.CarController
	if not cct then
		return nil
	end
	-- v2.10.0：输入接管每帧要调，闭包换成固定函数
	local ok, rg = pcall(Lib.xRig, cct)
	if ok and type(rg) == "table" and type(rg.Tune) == "table" then
		return rg.Tune
	end
	return nil
end

-- 前方弯度（度；漂移判定用）
AD.BEND_DS = { 15, 25, 35, 50, 70 }
AD.bendDeg = function(sc)
	local maxA = 0
	local prevDx, prevDz
	-- v2.10.0：原来每次调都新建一张 { 15, 25, 35, 50, 70 } 表，提出来只建一次
	local ds = AD.BEND_DS
	for i = 1, #ds do
		local _, _, _, dx, dz = roadPoint(sc + ds[i])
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
-- v2.19.0：AD.step 已经把这一帧的 cf.Position 和速度大小算好了就传下来（posIn / vIn），不再自己重读 ch.Position / 速度
AD.locate = function(ch, sPre, posIn, vIn)
	local pos = posIn or ch.Position
	local vMag = vIn
	if type(vMag) ~= "number" then
		vMag = ch.AssemblyLinearVelocity.Magnitude
	end
	-- v2.11.0：AD.step 已经把这一帧的 roadProject 算好了就直接传进来用，没有再自己算（原来每帧算两遍）
	local s = sPre
	if type(s) ~= "number" then
		s = roadProject(pos.X, pos.Z)
	end
	if type(s) ~= "number" then
		Drive.lastMsg = "RoadPath.project 没给数"
		return nil
	end
	roadRide(pos.X, pos.Z)
	local rln = Road.len or 0
	local sc = clamp(s, 0, math.max(0, rln - 1))
	Road.s = sc
	return sc, rln, vMag
end

--------------------------------------------------------------------------------
-- input 模式：只写 Drive.inputSteer / inputThrottle / inputBrake / inputHandbrake
--------------------------------------------------------------------------------
AD.input = function(ch, dt, sPre, cfIn, posIn, vIn)
	local cf = cfIn or ch.CFrame
	local pos = posIn or cf.Position
	local sc, rln, v = AD.locate(ch, sPre, pos, vIn)
	if not sc then
		return
	end

	-- 终局 / 缓停：不原地给油（1.9.7 Dr.inputSteer 原守卫）
	local stNow = Car.runStateLower or lower(tostring(Car.runState or ""))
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

	local vt = AD.speedPlan(sc)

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

	-- 过弯漂移
	local stOut, floor = Drift.tick(v, Drive.inputSteer)
	Drive.inputSteer = stOut
	if floor and floor > 0 and th < floor then
		th = floor
	end

	Drive.inputThrottle, Drive.inputBrake = th, br

	-- 卡住：速度 < 12 够久 → CarController.reset()（2 秒最多一次）
	if Cfg.stuckFix then
		local stuckSec = 2.5
		-- v2.21.0：refreshCar 每 0.2 秒早把 Tune 记在 Car.tune 里，先用它（原来每帧都调一遍 AD.tuneRig）；
		-- 还没读过（Car.rig == nil，比如刚注入还没过一拍）才回落 tuneRig
		local tune = Car.tune
		if tune == nil and Car.rig == nil then
			tune = AD.tuneRig()
		end
		if tune and type(tune.Recover) == "table" and type(tune.Recover.StuckSeconds) == "number" then
			stuckSec = tune.Recover.StuckSeconds
		end
		if v < 12 then
			Drive.inputStuck = (Drive.inputStuck or 0) + dt
		else
			Drive.inputStuck = 0
		end
		if Drive.inputStuck > stuckSec and now() - (Drive.lastNudge or 0) >= Lib.RESET_COOLDOWN then
			Drive.lastNudge = now()
			-- v3.8.3：游戏 reset 有 3 秒冷却，走统一冷却助手；冷却中不算一次卡死处理
			local ok, tag = Lib.xCctResetCooled(G.CarController)
			if tag ~= "cool" then
				Drive.stuckCalls = (Drive.stuckCalls or 0) + 1
				Drive.resets = Drive.stuckCalls
				Wish.input.resets = Drive.stuckCalls
				if Wish.ac and Wish.ac.write then
					Wish.ac.write(ok and "输入接管:调CarController.reset" or "输入接管:reset失败")
				end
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
	Wish.input.stuck = Drive.inputStuck or 0
	-- v2.15.0：这句提示原来每帧拼一次 string.format（输入接管一秒 60 次）→ 和物理接管一样 0.25 秒一次
	local msgAt = now()
	if Wish.input.msgAt == nil or msgAt - Wish.input.msgAt >= 0.25 then
		Wish.input.msgAt = msgAt
		Wish.input.msg = string.format("在开（输入接管） 速度 %.0f / 目标 %.0f · 方向盘 %.2f · 油门 %.2f 刹车 %.2f · 弯度 %.2f · 前视 %.0f",
			v, vt, Drive.inputSteer, th, br, ang, la)
		Drive.lastMsg = Wish.input.msg
	end
end

--------------------------------------------------------------------------------
-- physics 模式：KeDa8 原版（每帧写 AssemblyLinearVelocity / AssemblyAngularVelocity）
--------------------------------------------------------------------------------
AD.physics = function(ch, dt, sPre, cfIn, posIn, vIn)
	local cf = cfIn or ch.CFrame
	local pos = posIn or cf.Position
	local sc, rln, v = AD.locate(ch, sPre, pos, vIn)
	if not sc then
		return
	end
	if ch.Anchored then
		Drive.lastMsg = "车被锚定着，物理接管先不动"
		return
	end
	local cv = ch.AssemblyLinearVelocity
	local vt = AD.speedPlan(sc)

	local dx, dz, la = AD.lookDir(pos, sc, v)
	local dir = Vector3.new(dx, 0, dz)
	local rgt = Vector3.new(-dz, 0, dx)
	local qx, qy, qz = roadPoint(sc)
	-- v2.1.0：边跑边转 / 车头朝后：整辆车刚性转（朝向 = 路的方向 + 偏移角），走线不靠车头朝向
	-- v2.2.0：路底行驶：再滚转 180°、放到路面以下「路底深度」格那一层（照视频 B Aero 暴力版）
	local doSpin = (Cfg.spin == true) or (Cfg.spinBack == true)
	local spinYaw = doSpin and Sp.yaw() or 0
	local doUnder = (Cfg.underRoad == true)
	-- v2.2.0：刚从路底把开关关掉 → 当帧把车抬回路面（翻着的车 RightVector.Y 本来就是 0，摆正判据不认得它）
	if doUnder then
		Under.wasOn = true
	elseif Under.wasOn then
		Under.liftBack("关掉路底")
		return
	end
	local underDepth = clamp(tonumber(Cfg.underDepth) or 12, 6, 60)
	local ang = (doSpin or doUnder) and 0 or AD.angleTo(cf, dx, dz)
	Drive.ang = ang
	local baseSteer = clamp(ang * 1.2, -1, 1)
	Drive.steer = baseSteer

	-- 过弯漂移（2.0.1 起物理接管也能漂：转头更凶 + 横向抓地放松，车尾自己横出去）
	-- v2.1.0：转圈 / 车头朝后 时不做漂移（那会儿车头朝向是偏的，别添乱）
	-- v2.2.0：路底行驶也不做漂移（车在路底下翻着，别添乱）
	local stDrift = baseSteer
	if not (doSpin or doUnder) then
		stDrift = Drift.tick(v, baseSteer)
	end
	stDrift = clamp(stDrift or baseSteer, -1, 1)
	Drive.steer = stDrift
	local drifting = (not (doSpin or doUnder)) and Wish.drift.active == true
	if drifting and vt < 60 then
		vt = 60
	end

	-- 角速度（KeDa8：clamp(ang*3.2, -4.5, 4.5) 按 0.35 平滑；漂移时给到 4.4 / 6.2）
	local yawGain = drifting and 4.4 or 3.2
	local yawCap = drifting and 6.2 or 4.5
	local yawTarget = clamp(ang * yawGain, -yawCap, yawCap)
	if drifting and math.abs(baseSteer) > 0.01 and math.abs(stDrift) < math.abs(baseSteer) then
		yawTarget = yawTarget * (math.abs(stDrift) / math.abs(baseSteer))
	end
	if doSpin or doUnder then
		Drive.angVel = 0
	else
		Drive.angVel = Drive.angVel + (yawTarget - Drive.angVel) * 0.35
	end
	ch.AssemblyAngularVelocity = Vector3.new(0, Drive.angVel, 0)

	-- 侧向避障（KeDa8：sd*14 按 0.18 平滑）
	local sd = AD.sideProbe(pos, dir, rgt, v)
	Drive.side = Drive.side + (sd * 14 - Drive.side) * 0.18

	-- 速度：cv·dir 往 vt 追（KeDa8 的 *0.6）；漂移时横向速度只留一点（0.82），平时拉回中线（0.15）
	local fwd = cv:Dot(dir)
	local fw = clamp(fwd + (vt - fwd) * 0.6, -10, vt)
	local latKeep = drifting and 0.82 or 0.15
	local lt = clamp(cv:Dot(rgt) * latKeep + Drive.side, -25, 25)
	local qy2 = qy or pos.Y
	-- v2.2.0：路底行驶时竖直目标从「路面 + 骑高」换成「路面 − 路底深度」
	local yTgt = doUnder and (qy2 - underDepth) or (qy2 + C.rideH)
	local dy = yTgt - pos.Y
	local vy = cv.Y + (clamp(dy * 9, -70, 70) - cv.Y) * 0.6
	ch.AssemblyLinearVelocity = dir * fw + rgt * lt + Vector3.new(0, vy, 0)

	-- v2.1.0：转圈 / 车头朝后 —— 整辆车刚性转。
	-- 每帧只把车壳朝向写一次：路的方向 + 转圈角（+车头朝后 180°）。
	-- 车轮、车门这些都焊在车壳的同一辆车上，跟着车壳一起转，不再一件件改关节 / CFrame。
	-- v2.2.0：路底行驶也走这一块 —— 高度直接钉在「路面 − 路底深度」，再滚转 180°
	-- （CFrame.Angles(0, 0, math.pi)：车顶朝下、车轮朝上）。
	if doSpin or doUnder then
		local pW = pos
		if doUnder then
			pW = Vector3.new(pos.X, yTgt, pos.Z)
		end
		local okC = pcall(Lib.xSpinCFrame, ch, pW, dir, spinYaw, doUnder)
		if okC then
			if doSpin then
				Wish.spin.writes = (Wish.spin.writes or 0) + 1
			end
			if doUnder then
				Wish.under.writes = (Wish.under.writes or 0) + 1
			end
		end
		ch.AssemblyAngularVelocity = Vector3.zero
		-- 写 CFrame 怕把速度清了，这里把刚算的这条再按上去（跟上面一模一样）
		ch.AssemblyLinearVelocity = dir * fw + rgt * lt + Vector3.new(0, vy, 0)
	end

	-- 翻了 / 歪得厉害 / 离线太远：摆正（KeDa8 原版判据）
	-- v2.2.0：路底行驶时车本来就是翻的（还是自己摆的位置），不摆正
	local lv = cf.LookVector
	local offD = qx and math.sqrt((qx - pos.X) ^ 2 + (qz - pos.Z) ^ 2) or 0
	if (not doUnder) and (math.abs(cf.RightVector.Y) > 0.35 or math.abs(lv.Y) > 0.55 or math.abs(dy) > 45
		or math.abs(ang) > 2.4 or offD > 40) then
		local np = pos + dir * 4 + Vector3.new(0, dy, 0)
		-- v2.17.0：pcall 闭包 → 现成的 Lib.xSpinCFrame（lookAt(np, np+dir) * Angles(0, spinYaw, 0)）
		pcall(Lib.xSpinCFrame, ch, np, dir, spinYaw, false)
		ch.AssemblyAngularVelocity = Vector3.zero
		Drive.angVel, Drive.side = 0, 0
		Drive.flips = (Drive.flips or 0) + 1
		if Wish.ac and Wish.ac.write then
			Wish.ac.write("物理接管:摆正")
		end
	end

	-- 卡住（KeDa8）：s 不走 + 速度 < 12 → 每 1.2 秒推一把；推 5 次还不行 → reset()
	-- v2.2.0：路底行驶时不推（推一把会把车写回路面高度 + 1，直接顶出路面）
	if Cfg.stuckFix and not doUnder then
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
					-- v3.8.3：走统一冷却助手，冷却中不算一次重置
					local ok, tag = Lib.xCctResetCooled(G.CarController)
					if tag ~= "cool" then
						Drive.resets = (Drive.resets or 0) + 1
						Wish.input.resets = Drive.resets
						if Wish.ac and Wish.ac.write then
							Wish.ac.write(ok and "物理接管:调CarController.reset" or "物理接管:reset失败")
						end
					end
				else
					-- v2.17.0：pcall 闭包 → 现成的 Lib.xSpinCFrame
					local npN = Vector3.new(qx or pos.X, qy2 + C.rideH + 1, qz or pos.Z) + dir * 12
					pcall(Lib.xSpinCFrame, ch, npN, dir, spinYaw, false)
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
	Wish.input.stuck = Drive.stuck or 0
	-- v2.5.0：这句提示原来每帧拼一次 string.format（一秒 60 次）→ 改成 0.25 秒一次，数值字段照样每帧更新
	local msgAt = now()
	if Wish.input.msgAt == nil or msgAt - Wish.input.msgAt >= 0.25 then
		Wish.input.msgAt = msgAt
		Wish.input.msg = string.format("在开（物理接管%s） 速度 %.0f / 目标 %.0f · 转角 %.2f · 角速度 %.2f · 偏侧 %.1f",
			doUnder and ("·路底 " .. math.floor(underDepth) .. " 格") or "", v, vt, ang, Drive.angVel, Drive.side)
		Drive.lastMsg = Wish.input.msg
	end
end

-- 每帧入口：飞天先判（两种模式共用），抬起来以后下面两种接管都不动
AD.step = function(dt, sPre)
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
	local pos = cf.Position
	-- v2.16.0：DriveTick 已经把这一帧的 roadProject 传进来了就直接用（自动冲线和自动开车共用一遍，原来各算一次）
	local scRaw = sPre
	if type(scRaw) ~= "number" then
		scRaw = roadProject(pos.X, pos.Z)
	end
	local sc0 = scRaw
	if type(sc0) ~= "number" then
		sc0 = Road.s or 0
	end
	local v0 = ch.AssemblyLinearVelocity.Magnitude
	Fly.tick(ch, cf, pos, clamp(sc0, 0, math.max(0, (Road.len or 0) - 1)), v0, dt)
	if Wish.fly.lifted then
		return
	end
	-- v2.11.0：刚算出来的 roadProject 结果原样传下去（没算到就传 nil，locate 自己会重算），省掉每帧重复的一遍
	-- v2.19.0：这帧的 cf / pos / 速度大小也一起传下去，下面不再重读 ch.CFrame / ch.Position / ch.AssemblyLinearVelocity
	if Cfg.driveMode == "input" then
		AD.input(ch, dt, scRaw, cf, pos, v0)
	else
		AD.physics(ch, dt, scRaw, cf, pos, v0)
	end
end

--------------------------------------------------------------------------------
-- 定时通关：重写（1.9.3 删倒计时块时把算速度的函数一起删了，1.9.4 起开着就在 Dr.inputSteer 报错）
-- 返回这一帧允许的目标速度
--------------------------------------------------------------------------------
local Round = {}
Round.stateNow = function()
	if G.RunClient then
		local ok, st = pcall(Lib.xRunState, G.RunClient)
		if ok and st ~= nil then
			return tostring(st)
		end
	end
	return tostring(Car.runState or "")
end
Round.elapsedNow = function()
	local rc = G.RunClient
	if rc and rc.elapsed then
		local ok, e = pcall(Lib.xRunElapsed, rc)
		if ok and e ~= nil then
			return tonumber(e)
		end
	end
	return nil
end

AD.timedApply = function(vt, sc, rln)
	local td = Wish.timed
	local base = tonumber(vt) or 0
	if not Cfg.timedRun then
		td.on = false
		td.phase = ""
		td.msg = "关着"
		td.msgAt = nil  -- v2.24.0：清掉文案节流计时，下次开定时通关马上刷新
		td.want = base
		return base
	end
	td.on = true
	-- v2.9.0：定时通关开着时这条路每帧都走，提示字 0.25 秒拼一次就够（phase / want 字段照旧每帧更新）
	local tdNow = now()
	local tdDue = (td.msgAt == nil or tdNow - td.msgAt >= 0.25)
	if tdDue then
		td.msgAt = tdNow
	end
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
	td.elapsed = elapsed
	td.remT = remT
	td.remD = remD
	if remT <= 0 then
		td.phase = "超时"
		td.want = base
		if tdDue then
			td.msg = string.format("已超时 %.1f 秒（目标 %d 秒）· 离终点 %.0f 格", -remT, target, remD)
		end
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
				if tdDue then
					td.msg = string.format("等时间：剩 %.1f 秒（目标 %d 秒）· 离终点 %.0f 格（等 %.0f 格内）", remT, target, remD, hold)
				end
				return 0
			end
			td.phase = "冲线"
			td.want = Cfg.maxSpeed
			if tdDue then
				td.msg = string.format("冲线：剩 %.1f 秒 · 离终点 %.0f 格", remT, remD)
			end
			return math.min(base, tonumber(Cfg.maxSpeed) or base)
		end
		-- 离等待点越近限速越低（按 60 格/秒² 的保守减速度算刹车距离），否则全速冲过来停不住
		local allow = math.sqrt(2 * 60 * math.max(0, remD - hold))
		local want = math.min(Cfg.maxSpeed, allow)
		td.phase = "赶路"
		td.want = want
		if tdDue then
			td.msg = string.format("赶路：剩 %.1f 秒（目标 %d 秒）· 离终点 %.0f 格 · 限速 %.0f 格/秒", remT, target, remD, want)
		end
		return math.min(base, want)
	end
	-- 匀速模式：剩余距离 / 剩余时间 = 要跑的平均速度，别超当前弯道允许的速度
	local hi = math.max(5, tonumber(Cfg.maxSpeed) or 260)
	local want = clamp(remD / math.max(remT, 0.1), 5, hi)
	td.phase = "匀速"
	td.want = want
	if tdDue then
		td.msg = string.format("匀速：目标 %d 秒 · 已过 %.1f 秒 · 剩 %.1f 秒 / %.0f 格 · 要求 %.0f 格/秒", target, elapsed, remT, remD, want)
	end
	return math.min(base, want)
end
Wish.timed.apply = function(vt, sc, rln)
	return AD.timedApply(vt, sc, rln)
end

--------------------------------------------------------------------------------
-- 到终点：判终点 / 缓停 / 自动再开
--------------------------------------------------------------------------------
AD.checkEnd = function()
	if STOPPED then
		return
	end
	-- v2.2.2：只在自动开车管得着的时候（跑着 / 到终点待命）才判终点。
	-- 手动开车路过终点（或停在终点附近）不再被当成「到终点」去缓停、刹油门
	if not (Drive.running or Drive.armed) then
		return
	end
	local state = Car.runStateLower or lower(tostring(Car.runState or ""))
	local hitState = string.find(state, "finish", 1, true) ~= nil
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
	-- v3.0.7：哪怕关了「到终点自动停」，到终点也先把这一趟用时 / 均速记下来（同一趟只记一次）
	if not Drive.timeRecorded then
		local okRec, didRec = pcall(AD.recordRunTime)
		-- v3.8.5 新功能：记完成绩自动存一次档，不用再手动点「保存配置」
		if okRec and didRec then
			pcall(AD.autoSaveRecords)
		end
	end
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
-- v3.0.6 新功能：到终点停稳时记一趟用时；同一趟只记一次，破纪录时 bestNew = true
AD.recordRunTime = function()
	if Drive.timeRecorded or not Drive.startedAt then
		return false
	end
	Drive.timeRecorded = true
	local dt = now() - Drive.startedAt
	if dt < 0 then
		dt = 0
	end
	Drive.lastTime = dt
	-- v3.8.15：记下这趟在哪张图跑（勋章按这张图的标准算）
	Drive.lastMap = AD.currentMapId()
	-- v3.8.4 新功能：累计每一趟有效用时，用来算总用时 / 平均每趟用时
	Drive.totalTime = (Drive.totalTime or 0) + dt
	Drive.timedRuns = (Drive.timedRuns or 0) + 1
	-- v3.8.6 新功能：最慢用时（只统计 3.8.6 起记下的计时趟；老存档没有就从新版这一趟开始）
	Drive.worstRuns = (Drive.worstRuns or 0) + 1
	Drive.worstNew = false
	if Drive.worstTime == nil or dt > Drive.worstTime then
		Drive.worstTime = dt
		Drive.worstWhen = os.time()
		Drive.worstNew = true
	end
	-- v3.6.8：到终点这刻把本趟最高车速记成「上一趟最高车速」
	Drive.lastTop = Drive.topSpeed or 0
	if not Drive.bestTime or dt < Drive.bestTime then
		Drive.bestTime = dt
		Drive.bestNew = true
		-- v3.4.1：记下这个最快是什么时候跑的
		Drive.bestWhen = os.time()
		-- v3.5.8：连着破纪录的趟数 +1
		Drive.bestStreak = (Drive.bestStreak or 0) + 1
		-- v3.8.1：顺手刷新历史最高连续破纪录趟数
		if Drive.bestStreak > (Drive.bestStreakBest or 0) then
			Drive.bestStreakBest = Drive.bestStreak
		end
	else
		Drive.bestNew = false
		-- v3.5.8：这趟没破（含平最快）→ 连续破纪录清零
		Drive.bestStreak = 0
	end
	-- v3.0.7：顺手算这一趟均速（路网位置差 ÷ 用时），只在这里算一次，平时零开销
	Drive.lastAvg = nil
	Drive.avgNew = false
	if Road.ok and Drive.startS ~= nil and Road.s ~= nil then
		local dist = Road.s - Drive.startS
		if dist < 0 then
			dist = 0
		end
		local avg = dt > 0 and (dist / dt) or 0
		Drive.lastAvg = avg
		if not Drive.bestAvg or avg > Drive.bestAvg then
			Drive.bestAvg = avg
			Drive.avgNew = true
			-- v3.6.0：记下这个最快均速是什么时候跑的
			Drive.bestAvgWhen = os.time()
			-- v3.6.4：连续刷新最快均速的趟数 +1
			Drive.avgStreak = (Drive.avgStreak or 0) + 1
			-- v3.6.6：顺手刷新历史最高连刷趟数
			if Drive.avgStreak > (Drive.avgStreakBest or 0) then
				Drive.avgStreakBest = Drive.avgStreak
			end
		else
			-- v3.6.4：这趟均速没刷新（含持平）→ 清零
			Drive.avgStreak = 0
		end
	else
		-- v3.6.4：这趟没算出均速 → 没法接上，清零
		Drive.avgStreak = 0
	end
	Drive.runCount = (Drive.runCount or 0) + 1
	-- v3.1.1 新功能：记一条「最近几趟」，只留最近 5 趟；格式化也在这里做一次，显示时直接拼
	local recent = Drive.recent
	if not recent then
		recent = {}
		Drive.recent = recent
	end
	local entry = fmtTime(dt)
	if Drive.lastAvg ~= nil then
		entry = entry .. "（均速 " .. string.format("%.0f", Drive.lastAvg) .. "）"
	end
	recent[#recent + 1] = entry
	while #recent > 5 do
		table.remove(recent, 1)
	end
	return true
end

-- v3.8.4 新功能：累计总用时 / 平均每趟用时（只算有计时的趟；没数据返回 nil）
AD.avgRunStat = function()
	local n = Drive.timedRuns or 0
	local total = Drive.totalTime or 0
	if n <= 0 or total <= 0 then
		return nil
	end
	return total, total / n, n
end

-- v3.8.6：累计行拼装共用一份（原来复制通关纪录 / 总览 / 自动开车页各写了一遍）
AD.avgRunText = function()
	local total, avg, n = AD.avgRunStat()
	if not total then
		return nil
	end
	return "累计：总用时 " .. fmtTime(total) .. " · 平均每趟 " .. fmtTime(avg) .. "（" .. tostring(n) .. " 趟计时）"
end

-- v3.8.6 新功能：最慢用时行（只显示有记录时；老存档没统计过就等新版跑一趟再显示）
AD.worstRunText = function()
	if Drive.worstTime == nil then
		return nil
	end
	local s = "最慢用时：" .. fmtTime(Drive.worstTime)
	local ww = fmtWhen(Drive.worstWhen)
	if ww ~= "" then
		s = s .. " · " .. ww
	end
	local wr = Drive.worstRuns or 0
	local tr = Drive.timedRuns or 0
	if wr > 0 and wr < tr then
		s = s .. "（新计时 " .. tostring(wr) .. " 趟）"
	end
	return s
end

-- v3.8.8 新功能：上一趟跟最慢用时比（到终点通知 / 复制纪录 / 自动开车页共用）
-- 只在最慢统计覆盖全部计时趟、且至少 2 趟时显示；旧存档没统计全时不拼，免得把「新计时最慢」说成历史最慢
AD.lastVsWorstText = function()
	if Drive.lastTime == nil or Drive.worstTime == nil then
		return ""
	end
	if (Drive.worstRuns or 0) < 2 or Drive.worstRuns ~= Drive.timedRuns then
		return ""
	end
	if Drive.worstNew and Drive.worstTime == Drive.lastTime then
		return " · 这趟刷新最慢"
	end
	local d = Drive.worstTime - Drive.lastTime
	if d > 1 then
		return " · 比最慢快 " .. fmtTime(d)
	end
	return " · 平最慢"
end

-- v3.8.8：到终点通知用（原 finishBrief + 最慢对比；分开导出是为了不动旧 finishBrief 的测试文案）
AD.finishBriefFull = function()
	-- v3.8.15：末尾再带本趟按游戏勋章标准拿到的牌
	local medal = AD.finishMedalText()
	return AD.finishBrief() .. AD.lastVsWorstText() .. (medal ~= "" and (" · " .. medal) or "")
end

-- v3.8.9：自动保存状态重置统一走这里（DriveStart / 清空纪录 / 读档都调它）
AD.autoSaveReset = function()
	Drive.autoSaved = false
	Drive.autoSaveTried = false
	Drive.autoSaveWhy = ""
	Drive.autoSaveManual = false
end

-- v3.8.9：自动保存失败原因取字，空的时候统一兜底「原因不明」
AD.autoSaveReason = function()
	local why = Drive.autoSaveWhy
	if type(why) ~= "string" or why == "" then
		return "原因不明"
	end
	return why
end

-- v3.8.5 新功能：到终点自动保存通关纪录（不用再手动点「保存配置」；不支持写文件就静默跳过）
AD.autoSaveRecords = function()
	-- v3.8.10：统一走 cfgHasFs() / autoSaveReset()，记下试没试过和失败原因，通知 / 诊断报告要用
	AD.autoSaveReset()
	Drive.autoSaveTried = true
	if not cfgHasFs() then
		Drive.autoSaveWhy = "这家执行器不支持写文件"
		return false, Drive.autoSaveWhy
	end
	local ok, a, b = pcall(ConfigSave)
	local saved = ok and a == true
	Drive.autoSaved = saved
	if saved then
		return true, b
	end
	local why = ok and b or a
	Drive.autoSaveWhy = tostring(why or "原因不明")
	return false, why
end

-- v3.8.10 新功能：手动点「保存配置」统一走这里；自动保存失败过且这次手动保存成功 → 标成已手动补存
AD.manualSaveConfig = function()
	local ran, a, b = pcall(ConfigSave)
	local ok, msg
	if ran then
		ok, msg = a == true, b
	else
		ok, msg = false, a or "调用失败"
	end
	if ok and Drive.autoSaveTried and not Drive.autoSaved then
		Drive.autoSaveManual = true
	end
	return ok, msg
end

-- v3.8.10 新功能：自动保存现在是什么状态（诊断报告用；没试过 / 已保存 / 已手动补存 / 失败原因）
AD.autoSaveStateText = function()
	if Drive.autoSaved then
		return "已保存"
	end
	if Drive.autoSaveManual then
		return "已手动补存（自动保存失败：" .. AD.autoSaveReason() .. "）"
	end
	if Drive.autoSaveTried then
		return "失败：" .. AD.autoSaveReason()
	end
	return "本次还没试过"
end

-- v3.8.10 新功能：到终点通知里的自动保存提示（成功 / 手动补存 / 失败带原因和提醒 / 没试过空串）
AD.autoSaveNotice = function()
	if Drive.autoSaved then
		return "成绩已自动保存。"
	end
	if Drive.autoSaveManual then
		return "成绩已手动保存。"
	end
	if Drive.autoSaveTried then
		return "成绩没自动存上（" .. AD.autoSaveReason() .. "），退出前记得手动点「保存配置」。"
	end
	return ""
end

-- v3.8.12 新功能：自动开车页 / 诊断报告用的存档警告（只挑真正需要注意的：清空没写回 / 自动保存失败没补存）
AD.saveWarnText = function()
	if Drive.clearSaveWhy and Drive.clearSaveWhy ~= "" then
		local why = Drive.clearSaveWhy
		local tail = ""
		if cfgHasFs() then
			tail = "，点「保存配置」补存"
		elseif string.find(why, "不能写文件", 1, true) == nil and string.find(why, "不支持写文件", 1, true) == nil then
			tail = "，这家执行器不能写文件"
		end
		return "清空纪录没写回存档（" .. why .. "）" .. tail
	end
	if Drive.autoSaveTried and not Drive.autoSaved and not Drive.autoSaveManual then
		local why = AD.autoSaveReason()
		local tail = ""
		if cfgHasFs() then
			tail = "，点「保存配置」补存"
		elseif string.find(why, "不能写文件", 1, true) == nil and string.find(why, "不支持写文件", 1, true) == nil then
			tail = "，这家执行器不能写文件"
		end
		return "成绩没自动存上（" .. why .. "）" .. tail
	end
	return ""
end

-- v3.1.4 新功能：到终点通知里用的一句话（本趟用时 / 均速 / 新纪录）
-- v3.1.6 新功能：记本趟最高车速和本次注入历史极速
AD.noteTopSpeed = function(v)
	if type(v) ~= "number" then
		v = tonumber(v)
		if not v then
			return
		end
	end
	if v > (Drive.topSpeed or 0) then
		Drive.topSpeed = v
	end
	if not Drive.bestTop or v > Drive.bestTop then
		Drive.bestTop = v
		-- v3.6.2：记下这个历史极速是什么时候跑出来的
		Drive.bestTopWhen = os.time()
	end
end

AD.finishBrief = function()
	if Drive.lastTime == nil then
		return ""
	end
	local s = "用时 " .. fmtTime(Drive.lastTime)
	if Drive.lastAvg ~= nil then
		s = s .. " · 均速 " .. string.format("%.0f", Drive.lastAvg) .. " 格/秒"
	end
	if Drive.bestNew then
		-- v3.5.9：连着破纪录 2 趟以上，通知里在「（新纪录）」后面再带「 · 连续破纪录 N 趟」
		s = s .. "（新纪录）" .. ((Drive.bestStreak or 0) > 1 and (" · 连续破纪录 " .. tostring(Drive.bestStreak) .. " 趟") or "")
	elseif Drive.bestTime ~= nil then
		-- v3.3.0：没破纪录时在到终点通知里写明比最快慢多少 / 平最快；v3.3.2 改用 driveGapNote
		-- v3.6.1：没破最快用时但刷新了最快均速，后面补一个「（新最快均速）」
		s = s .. driveGapNote(Drive.lastTime, Drive.bestTime) .. (Drive.avgNew and "（新最快均速）" or "")
	end
	-- v3.6.5：刷新了最快均速且连刷 2 趟以上，通知最尾再带「 · 连续刷新最快均速 N 趟」
	if Drive.avgNew and (Drive.avgStreak or 0) > 1 then
		s = s .. " · 连续刷新最快均速 " .. tostring(Drive.avgStreak) .. " 趟"
	end
	return s
end

AD.lightStop = function()
	local okRec, didRec = pcall(AD.recordRunTime)
	if okRec and didRec then
		-- v3.8.5 新功能：收尾时补记成绩也自动存一次档
		pcall(AD.autoSaveRecords)
	elseif Drive.autoSaveTried and not Drive.autoSaved and not Drive.autoSaveManual then
		-- v3.8.10：判终点时自动保存失败过一次，停稳收尾再补存一次；手动补存过就不动它
		pcall(AD.autoSaveRecords)
	end
	Drive.running = false
	Drive.endStopping = false
	Drive.armed = true
	Drive.endLatched = true
	Cfg.autoGas = false
	Cfg.boost = false
	Pre.wantBoost = false
	Cfg.flyAuto = false
	-- v2.2.0：路底行驶到终点：先把车抬回路面，再 reset
	if Under and Under.liftBack then
		pcall(Under.liftBack, "到终点")
	end
	if Under and Under.restore then
		Under.restore()
	end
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
	-- v3.1.4 新功能：到终点通知里带上本趟用时 / 均速 / 新纪录
	-- v3.8.8：finishBriefFull 在末尾补跟最慢用时的对比
	local brief = AD.finishBriefFull()
	local tail
	if okR then
		tail = "停了，并 reset 了一次车的位置。下一局开始会自动再开。"
	elseif Drive.endResetPending then
		tail = "停了；游戏 reset 还在 3 秒冷却，冷却完自动补一次。下一局开始会自动再开。"
	else
		tail = "停了；reset 车的位置没调通。下一局开始会自动再开。"
	end
	local savedTxt = AD.autoSaveNotice()
	notify("到终点了", (brief ~= "" and (brief .. "。" .. tail) or tail) .. savedTxt, "solar:stop-bold", 4)
	local saveNote = ""
	if Drive.autoSaved then
		saveNote = "；成绩已自动保存"
	elseif Drive.autoSaveTried then
		saveNote = "；成绩没自动存上：" .. AD.autoSaveReason()
	end
	remember("到终点", "自动开车轻停（待命）：" .. tostring(Drive.finishWhy)
		.. (okR and "；reset 了一次车的位置" or (Drive.endResetPending and "；reset 冷却中，冷却完自动补" or "；reset 没调通"))
		.. saveNote)
	Drive.lastMsg = okR and "到终点，停了，reset 了一次车的位置（待命中）"
		or (Drive.endResetPending and "到终点，自动停（待命中；reset 冷却完自动补）" or "到终点，自动停（待命中）")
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
		local terminal = string.find(lower(st), "finish", 1, true) ~= nil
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
-- v2.15.0：原来整段包在 pcall 匿名函数里（冲线滑行时每帧一个闭包）→ 提到固定函数（挂 Lib 表，不占 local）
function Lib.xListenerQuietBody()
	if not G.Shared then
		return math.huge
	end
	-- v2.25.0：冲线滑行时每帧都调 —— 找到的 Listener 模块、require 结果记住（G.Shared 没换、模块还在就直接用），
	-- 省每帧 2 次 FindFirstChild + 1 次 pcall(require)；Quiet / Maps 照旧每次现读
	local LCfg = nil
	local m = Lib.lqMod
	if Lib.lqShared == G.Shared and m ~= nil and m.Parent ~= nil and type(Lib.lqCfg) == "table" then
		LCfg = Lib.lqCfg
	else
		local cf = findChild(G.Shared, "Config")
		m = cf and findChild(cf, "Listener")
		if not m then
			return math.huge
		end
		local ok, loaded = pcall(require, m)
		if not ok or type(loaded) ~= "table" then
			return math.huge
		end
		LCfg = loaded
		Lib.lqShared = G.Shared
		Lib.lqMod = m
		Lib.lqCfg = loaded
	end
	local cap = math.huge
	if type(LCfg.Quiet) == "number" then
		cap = LCfg.Quiet - 2
	end
	if LCfg.Maps and G.World and G.World.Id ~= nil and LCfg.Maps[G.World.Id] then
		cap = math.min(cap, 44)
	end
	return cap
end

function listenerQuiet()
	local ok, cap = pcall(Lib.xListenerQuietBody)
	if ok and type(cap) == "number" then
		return cap
	end
	return math.huge
end

function finishSprintStop(why)
	local f = Wish.finish
	f.running = false
	f.phase = why or ""
	f.msgAt = nil  -- v2.16.0：清掉文案节流计时，下次进冲线马上刷新
	if why == "到终点了" then
		f.msg = "到终点，冲线结束"
	else
		f.msg = "关着"
	end
end

function finishSprintStep(sPre)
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
	-- v2.16.0：DriveTick 已经把这一帧的 roadProject 传进来了就直接用，没传（或不是数）再自己算
	local s = sPre
	if type(s) ~= "number" then
		s = roadProject(pos.X, pos.Z)
	end
	if not s then
		f.msg = "RoadPath.project 没给出数"
		return
	end
	local rln = Road.len
	f.rem = math.max(0, rln - s)
	local state = Car.runStateLower or lower(tostring(Car.runState or ""))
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
		-- v2.16.0：这句原来每帧拼一次 string.format（自动冲线开着、离终点还远时一秒 60 次）→ 0.25 秒一次
		local distAt = now()
		if f.phase ~= "等距离" or f.msgAt == nil or distAt - f.msgAt >= 0.25 then
			f.msgAt = distAt
			f.msg = string.format("等离终点 ≤ %d 米（现在还有 %s）", math.floor(triggerM), fmtMeters(f.rem))
		end
		f.phase = "等距离"
		return
	end

	-- 开始滑行
	if not f.running then
		f.running = true
		f.startAt = now()
		f.phase = "滑行"
		f.msgAt = nil  -- v2.16.0：刚进滑行马上刷第一句
	end

	-- 听令减速：Listener 地图 / 屏幕出现听令文字就压到 44 以下
	local cap = listenerQuiet()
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
			-- v2.17.0：pcall 闭包 → 固定函数 Lib.xSeatFix
			pcall(Lib.xSeatFix, chr, seat, hm)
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
	-- v2.16.0：原来是 pcall 闭包 + 每帧新建过滤表 → 固定函数 + 复用过滤表
	local okFloor, lowHit = pcall(Lib.xSprintFloorHit, ch, LocalPlayer.Character, pos)
	if okFloor and lowHit then
		dy = math.max(dy, 45)
	end

	ch.AssemblyLinearVelocity = Vector3.new(dir.X * hiz, dy, dir.Z * hiz)

	-- 车头顺着路：只写角速度，不写 CFrame
	local lv = ch.CFrame.LookVector
	local yawNow = math.atan2(-lv.X, -lv.Z)
	local yawWant = math.atan2(-dir.X, -dir.Z)
	local yawErr = (yawWant - yawNow + math.pi) % (2 * math.pi) - math.pi
	local yawRate = clamp(yawErr * 2.5, -3, 3)
	ch.AssemblyAngularVelocity = Vector3.new(0, yawRate, 0)

	f.phase = "滑行"
	-- v2.16.0：这句原来每帧拼一次 string.format → 0.25 秒一次（f.rem / f.speed 等字段照旧每帧更新）
	local runAt = now()
	if f.msgAt == nil or runAt - f.msgAt >= 0.25 then
		f.msgAt = runAt
		f.msg = string.format("冲线中：离终点 %s · 按 %.0f 格/秒 · 已滑 %.1f 秒", fmtMeters(f.rem), hiz, runT)
	end
end

--------------------------------------------------------------------------------
-- DriveTick：Heartbeat 每帧（主循环里调）
--------------------------------------------------------------------------------
DriveTick = function(dt)
	if STOPPED then
		return
	end
	-- v2.73.0：Heartbeat 传进来的本来就是数字，数字直接走快路径；字符串 / 其它照旧 tonumber 兜底
	if type(dt) == "number" then
		Drive.dt = dt
	else
		Drive.dt = tonumber(dt) or 0.016
	end
	-- v1.7：心跳统计（诊断报告「性能」段用）
	Drive.hbN = (Drive.hbN or 0) + 1
	Drive.hbSum = (Drive.hbSum or 0) + Drive.dt
	if Drive.dt > (Drive.hbMax or 0) then
		Drive.hbMax = Drive.dt
	end
	-- v1.5 E2/E3：每拍（内部 0.1 秒节流）采样快照 + 反作弊响应观察
	-- v2.61.0：Wish.ac.tick 开头就是「不到 0.09 秒直接 return」；这里先用同样的间隔挡掉，没到点的帧不再白 pcall 一次
	-- v2.73.0：每帧读 4 次 Wish.ac 字段 → 收成本地变量 ac
	local ac = Wish.ac
	if ac and ac.tick then
		-- v2.83.0：到点时外面算好的这次 now() 直接传进去，ac.tick 里不再调第二遍
		local tAc = nil
		if not ac.lastTickAt then
			tAc = now()
		else
			local tTry = now()
			if tTry - ac.lastTickAt >= 0.09 then
				tAc = tTry
			end
		end
		if tAc then
			local okAC, errAC = pcall(ac.tick, tAc)
			if not okAC and Diag and Diag.err then
				Diag.err("反作弊检测", errAC)
			end
		end
	end

	-- v2.16.0：这一帧车在哪（roadProject）只算一遍 —— 自动冲线和自动开车共用这一个数
	local sFrame = nil
	if (Drive.running and not Wish.finish.running) or Cfg.autoFinish == true then
		local chF = Car.chassis
		if chF and chF.Parent then
			local okP, posF = pcall(Lib.xPos, chF)
			if okP and posF then
				sFrame = roadProject(posF.X, posF.Z)
			end
		end
	end

	-- v1.9：自动冲线先算；它只管速度，到终点会自己停
	-- v2.59.0：自动冲线关着、没在跑、状态已经是「关着 / 空 phase」时不再每帧 pcall；开着或刚关掉还没清状态（msg/phase 不对）才调
	if Cfg.autoFinish == true or Wish.finish.running or Wish.finish.msg ~= "关着" or Wish.finish.phase ~= "" then
		pcall(finishSprintStep, sFrame)
	end

	-- v2.58.0：转圈 / 车头朝后、路底行驶、第三人称都关着且没残留状态时，每帧三次 pcall 直接跳过
	-- （开着或者还挂着状态才调；关掉那一帧靠残留状态（active / angle / writes / bound）触发最后一次收尾）
	if Cfg.spin == true or Cfg.spinBack == true or Wish.spin.active or (Sp.angle or 0) ~= 0 then
		-- v2.1.0：转圈 / 车头朝后：每拍算转圈角 + 写状态（真正摆车头在 AD.physics 里）
		local okSpin, errSpin = pcall(Sp.tick, Car.chassis, Drive.dt)
		if not okSpin and Diag and Diag.err then
			Diag.err("转圈", errSpin)
		end
	end

	if Cfg.underRoad == true or Wish.under.active or (Wish.under.writes or 0) > 0 then
		-- v2.2.0：路底行驶：每拍写状态 + 界面那句话（真正翻车 / 摆位置在 AD.physics 里）
		local okUnder, errUnder = pcall(Under.tick, Car.chassis)
		if not okUnder and Diag and Diag.err then
			Diag.err("路底行驶", errUnder)
		end
	end

	if Cfg.camThird == true or Cam.bound then
		-- v2.1.0：第三人称相机：管着绑 / 卸渲染步（每帧写相机在 Cam.step 里）
		local okCam, errCam = pcall(Cam.tick)
		if not okCam and Diag and Diag.err then
			Diag.err("第三人称", errCam)
		end
	end

	-- v1.9.4：车穿墙每帧贴地（只在车沉到路面 1 格以下才托一把；平时不碰速度）
	if Cfg.carNoclip then
		local okNc, errNc = pcall(NoClipFrame)
		if not okNc and Diag and Diag.err then
			Diag.err("穿墙", errNc)
		end
	end

	if Drive.endStopping then
		local sp = Car.speed or 0
		if sp < 15 or now() - (Drive.endStopAt or 0) > 3 then
			-- v2.29.0：到终点收尾原来裸调 —— 出错会让 Heartbeat 每帧报错刷屏，现在包 pcall 记下来
			local okLs, errLs = pcall(AD.lightStop)
			if not okLs and Diag and Diag.err then
				Diag.err("到终点收尾", errLs)
			end
		end
		return
	end

	if Drive.running and not Wish.finish.running then
		local okD, errD = pcall(AD.step, Drive.dt, sFrame)
		if not okD then
			Drive.inputErrors = (Drive.inputErrors or 0) + 1
			Drive.lastMsg = "这一帧报错：" .. tostring(errD)
		end
		Drive.ticks = (Drive.ticks or 0) + 1
		-- v3.1.6 新功能：自动开车跑着时顺手记本趟最高车速 / 历史极速
		if type(Car.speed) == "number" then
			AD.noteTopSpeed(Car.speed)
		end
	end

	-- v2.65.0：速度上限这组比较原来每帧都算（哪怕没在开车也没开自动油门）；挪进「真要用」的分支里
	if (Drive.running or Cfg.autoGas) and Car.has then
		local cap = Cfg.speedCap
		if Cfg.stealth and Cfg.stealthSpeed > 0 then
			if cap == 0 or Cfg.stealthSpeed < cap then
				cap = Cfg.stealthSpeed
			end
		end
		if cap and cap > 0 then
			local ch = Car.chassis
			if ch and ch.Parent and not ch.Anchored then
				-- v2.9.0：速度上限开着时每帧走这里，闭包换成固定函数
				local okV, v = pcall(Lib.xCarVel, ch)
				if okV and v then
					local sp = v.Magnitude
					if sp > cap and sp > 0 then
						local k = cap / sp
						pcall(Lib.xSetVel, ch, Vector3.new(v.X * k, v.Y, v.Z * k))
					end
				end
			end
		end
	end

	-- v2.29.0：到终点判定（AD.checkEnd）原来是 DriveTick 里唯一裸调的一步 —— 它一报错整个
	-- Heartbeat 回调就当帧报错刷屏，也记不进「最近错误」；现在包 pcall 记「终点判定」
	-- v2.60.0：AD.checkEnd 开头就是「没 running 也没 armed 直接 return」，这里先挡掉，默认停着时每帧省 1 次 pcall
	if Drive.running or Drive.armed then
		local okEndF, errEndF = pcall(AD.checkEnd)
		if not okEndF and Diag and Diag.err then
			Diag.err("终点判定", errEndF)
		end
	end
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
	Drive.startS = Road.s or 0
	Drive.topSpeed = 0
	-- v3.7.2：记下开车前那一刻的历史极速，跑起来好判断「破历史极速」
	Drive.startBestTop = Drive.bestTop
	Drive.ticks = 0
	Drive.stuck, Drive.nudges = 0, 0
	Drive.stuckS = Road.s
	Drive.steer, Drive.inputSteer, Drive.side, Drive.angVel = 0, 0, 0, 0
	Drive.ang = 0
	Drive.worstNew = false
	Drive.inputThrottle = 1
	Drive.inputBrake = 0
	Drive.inputStuck = 0
	Drive.inputHandbrake = false
	Drive.endCount = 0
	Drive.endLatched = false
	Drive.endResetDone = false
	AD.autoSaveReset()
	Drive.endResetPending = false
	Drive.endResetRetryAt = 0
	Drive.endResetMsg = ""
	Drive.timeRecorded = false
	Drive.finishWhy = ""
	Drive.lastMsg = "开始了"
	-- v3.8.4：本趟计数一起归零（原来漏了 stuckCalls，输入接管第二趟 reset 次数会接着上一趟涨）
	Drive.flips, Drive.resets = 0, 0
	Drive.stuckCalls = 0
	Drive.lastNudge = 0
	Wish.input.resets = 0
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

-- v3.1.7 新功能：把通关纪录拼成一段能直接贴给别人的文字
DriveRecordsText = function()
	local parts = { "不要停止助手 通关纪录" }
	if Drive.bestTime ~= nil then
		-- v3.4.1：最快用时后面带上创造时间（月-日 时:分）；v3.4.2 改用 fmtWhen
		local whenStr = fmtWhen(Drive.bestWhen)
		local whenTxt = whenStr ~= "" and (" · " .. whenStr) or ""
		-- v3.5.8：连着破纪录 2 趟以上时行尾标「 · 连续破纪录 N 趟」
		parts[#parts + 1] = "最快用时：" .. fmtTime(Drive.bestTime) .. (Drive.bestNew and "（新纪录）" or "") .. whenTxt .. ((Drive.bestStreak or 0) > 1 and (" · 连续破纪录 " .. tostring(Drive.bestStreak) .. " 趟") or "")
	end
	if Drive.bestAvg ~= nil then
		-- v3.6.0：最快均速后面也带上创造时间（月-日 时:分，有才拼）
		local avgWhenStr = fmtWhen(Drive.bestAvgWhen)
		-- v3.6.4：连续刷新最快均速 2 趟以上时行尾标「 · 连续刷新最快均速 N 趟」
		parts[#parts + 1] = "最快均速：" .. string.format("%.1f", Drive.bestAvg) .. " 格/秒" .. (avgWhenStr ~= "" and (" · " .. avgWhenStr) or "") .. ((Drive.avgStreak or 0) > 1 and (" · 连续刷新最快均速 " .. tostring(Drive.avgStreak) .. " 趟") or "")
	end
	-- v3.6.6：历史最高连续刷新最快均速 2 趟以上时单独一行
	if (Drive.avgStreakBest or 0) > 1 then
		parts[#parts + 1] = "最高连刷：连续刷新最快均速 " .. tostring(Drive.avgStreakBest) .. " 趟"
	end
	-- v3.8.1：历史最高连续破最快用时纪录 2 趟以上时单独一行
	if (Drive.bestStreakBest or 0) > 1 then
		parts[#parts + 1] = "最高连破：连续破最快用时 " .. tostring(Drive.bestStreakBest) .. " 趟"
	end
	if Drive.bestTop ~= nil then
		-- v3.6.2：历史极速后面也带上创造时间（月-日 时:分，有才拼）
		local topWhenStr = fmtWhen(Drive.bestTopWhen)
		parts[#parts + 1] = "历史极速：" .. string.format("%.0f", Drive.bestTop) .. " 格/秒" .. (topWhenStr ~= "" and (" · " .. topWhenStr) or "")
	end
	if (Drive.runCount or 0) > 0 then
		parts[#parts + 1] = "已到终点：" .. tostring(Drive.runCount) .. " 趟"
	end
	-- v3.8.4 新功能：累计总用时 / 平均每趟用时（旧存档没累计数据时等新版跑一趟再显示）
	-- v3.8.6：文案改走共用 AD.avgRunText / 新增最慢用时行
	local allLine = AD.avgRunText()
	if allLine then
		parts[#parts + 1] = allLine
	end
	local worstLine = AD.worstRunText()
	if worstLine then
		parts[#parts + 1] = worstLine
	end
	-- v3.2.9：复制的通关纪录里也带上一趟用时和跟最快的差距
	if Drive.lastTime ~= nil then
		-- v3.3.7：复制的通关纪录里上一趟后面也带上一趟均速
		-- v3.4.8：均速后面也括注跟最快均速的差距
		-- v3.6.8：行尾带上一趟最高车速（有才拼）
		-- v3.6.9：有历史极速且上一趟更低时，后面括注「（比历史极速低 N 格/秒）」
		-- v3.7.7：差历史极速的括注改用共用 AD.lastTopTag（低于 / 平 / 没得比）
		local lastTopTxt = ""
		if (Drive.lastTop or 0) > 0 then
			lastTopTxt = " · 上一趟最高速度 " .. fmtSpeed(Drive.lastTop) .. AD.lastTopTag()
		end
		-- v3.7.0：行尾再标上一趟比最近平均快 / 慢多少（最近几趟为空时不拼）；v3.7.5 改用共用 AD.lastVsAvgText
		local vsAvgTxt = AD.lastVsAvgText()
		-- v3.8.8：行尾再补跟最慢用时的对比（有最慢纪录且统计覆盖全部计时趟时才拼）
		local vsWorstTxt = AD.lastVsWorstText()
		parts[#parts + 1] = "上一趟：" .. fmtTime(Drive.lastTime) .. driveGapNote(Drive.lastTime, Drive.bestTime) .. (Drive.lastAvg ~= nil and (" · 均速 " .. string.format("%.0f", Drive.lastAvg) .. " 格/秒") or "") .. avgGapNote(Drive.lastAvg, Drive.bestAvg) .. lastTopTxt .. vsAvgTxt .. vsWorstTxt
	end
	if Drive.recent and #Drive.recent > 0 then
		parts[#parts + 1] = "最近几趟：" .. table.concat(Drive.recent, " / ")
		-- v3.3.8：从「最近几趟」每条开头的时间算平均用时
		-- v3.5.4：用时和均速一次 recentStats 算完，并在行尾标出跟最快纪录差多少
		local recAvg, recSpd, recMin, recMax = recentStats(Drive.recent)
		if recAvg then
			-- v3.6.1：整段尾巴改用共用 recentTailNote（3.5.4 ~ 3.5.7 加的均速、差距、最快最慢、最近均速差距都在里面）
			parts[#parts + 1] = "最近平均用时：" .. fmtTime(recAvg) .. recentTailNote(recAvg, recSpd, recMin, recMax, Drive.bestTime, Drive.bestAvg)
		end
	end
	if #parts == 1 then
		parts[#parts + 1] = "还没有通关纪录"
	end
	return table.concat(parts, "\n")
end

-- v3.5.3：有没有通关纪录（清空和确认共用一份判断；原来只有 DriveClearRecords 里写了一份）
local function driveHasRecords()
	return Drive.bestTime ~= nil or Drive.bestAvg ~= nil or (Drive.runCount or 0) > 0 or Drive.lastTime ~= nil
		or Drive.lastAvg ~= nil or Drive.bestWhen ~= nil or Drive.bestAvgWhen ~= nil or Drive.bestTop ~= nil or Drive.bestTopWhen ~= nil or (Drive.bestStreak or 0) > 0 or (Drive.bestStreakBest or 0) > 0 or (Drive.avgStreak or 0) > 0 or (Drive.avgStreakBest or 0) > 0
		or (Drive.recent ~= nil and #Drive.recent > 0) or (Drive.topSpeed or 0) > 0 or (Drive.lastTop or 0) > 0
		or (Drive.totalTime or 0) > 0 or (Drive.timedRuns or 0) > 0 or Drive.worstTime ~= nil or (Drive.worstRuns or 0) > 0
end

-- v3.0.9 新功能：一键清空通关纪录（最快用时 / 最快均速 / 到终点趟数 / 上一趟显示）
DriveClearRecords = function()
	-- v3.1.9：（修）只有历史极速 / 最近几趟 / 本趟最高速度时原来不算「有纪录」，按钮会说「本来就没有」也不清存档
	local had = driveHasRecords()
	Drive.bestTime, Drive.bestAvg = nil, nil
	Drive.bestWhen, Drive.bestAvgWhen = nil, nil
	Drive.bestStreak = 0
	Drive.bestStreakBest = 0
	Drive.avgStreak = 0
	Drive.avgStreakBest = 0
	Drive.topSpeed, Drive.lastTop, Drive.bestTop, Drive.bestTopWhen = 0, 0, nil, nil
	Drive.startBestTop = nil
	Drive.lastTime, Drive.lastAvg = nil, nil
	Drive.lastMap = nil
	Drive.bestNew, Drive.avgNew = false, false
	Drive.runCount = 0
	Drive.totalTime, Drive.timedRuns = 0, 0
	Drive.worstTime, Drive.worstWhen, Drive.worstRuns, Drive.worstNew = nil, nil, 0, false
	Drive.timeRecorded = false
	Drive.recent = {}
	-- v3.5.4：清完顺手把「再点一次确认」的计时清掉，免得 6 秒内新纪录刚出就被误清
	Drive.clearArmAt = 0
	-- v3.8.10：原本有纪录被清空时，上一趟的自动保存状态也一起清掉（诊断报告别挂旧状态）
	local saveOK, saveWhy = true, ""
	if had then
		AD.autoSaveReset()
		-- v3.8.11：把写回存档的结果收下来，写不回去要明确提醒，不再静默吞掉 pcall(ConfigSave)
		-- v3.8.9：统一走 cfgHasFs()；没有 isfile 的执行器也写一次清空后的存档，有 isfile 才先看文件在不在（避免白建新档）
		if not cfgHasFs() then
			saveOK, saveWhy = false, "这家执行器不能写文件"
		elseif type(Wish.cfg.file) ~= "string" then
			saveOK, saveWhy = false, "存档路径不对"
		elseif type(isfile) ~= "function" or isfile(Wish.cfg.file) then
			local ranS, okS, msgS = pcall(ConfigSave)
			if not ranS or okS ~= true then
				saveOK = false
				local whyS = cleanErrText(ranS and msgS or okS or "原因不明")
				-- v3.8.12：ConfigSave 的 msg 带「保存失败：」前缀，清空提示里去掉，免得「没写回去（保存失败：…）」重复
				local pfx = "保存失败："
				if string.sub(whyS, 1, #pfx) == pfx then
					whyS = string.sub(whyS, #pfx + 1)
				end
				saveWhy = whyS
			end
		end
	end
	if had then
		if saveOK then
			Drive.clearSaveWhy = ""
			return true, "通关纪录清空了", true
		end
		Drive.clearSaveWhy = saveWhy
		local hint = cfgHasFs() and "；退出前记得手动点「保存配置」，不然重进可能又冒出来" or "；重进游戏旧纪录可能又冒出来"
		return true, "通关纪录清空了，但存档没写回去（" .. saveWhy .. "）" .. hint, false
	end
	return true, "本来就没有通关纪录"
end

-- v3.4.6：清空前要点两次确认，6 秒内再点一次才真清；过了 6 秒又得重新点
-- v3.5.3：本来就没有纪录时不用确认，点一次直接说「本来就没有通关纪录」
DriveClearRecordsAsk = function()
	if not driveHasRecords() then
		Drive.clearArmAt = 0
		return true, "本来就没有通关纪录", false, true
	end
	local t = now()
	local arm = Drive.clearArmAt
	if type(arm) == "number" and arm > 0 and t >= arm and t - arm <= 6 then
		Drive.clearArmAt = 0
		local ok, msg, saveOK = DriveClearRecords()
		return ok, msg, false, saveOK
	end
	Drive.clearArmAt = t
	return false, "6 秒内再点一次就清掉", true
end

DriveStop = function()
	Drive.running = false
	Drive.endStopping = false
	Drive.armed = false
	Drive.endLatched = false
	Cfg.autoDrive = false
	Drive.steer, Drive.inputSteer, Drive.side, Drive.angVel = 0, 0, 0, 0
	Drive.ang = 0
	Drive.worstNew = false
	Drive.inputThrottle = 1
	Drive.inputBrake = 0
	Drive.inputStuck = 0
	Drive.inputHandbrake = false
	-- v2.2.0：刚才在路底下的话，先把车抬回路面再停（不然车留在路底往下掉）
	if Under and Under.liftBack then
		pcall(Under.liftBack, "停自动开车")
	end
	Sp.restore()
	Fly.restore()
	Drift.reset()
	Wish.fly.lifted = false
	Wish.fly.msg = "关着"
	Wish.input.msg = "关着"  -- v1.7：急停后别停在「在开（输入接管）」，真机报告里容易误读
	Wish.input.msgAt = nil  -- v2.24.0：清掉文案节流计时，下次开马上刷新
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
	-- v3.8.3：走统一冷却助手，游戏 reset 冷却中直接说清楚，不空调
	local ok, tag, left = Lib.xCctResetCooled(G.CarController)
	if tag == "cool" then
		local msg = string.format("游戏 reset 冷却中，还要等 %.1f 秒", left or 0)
		Drive.lastMsg = msg
		return false, msg
	end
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
	-- v3.8.3：游戏 reset 3 秒冷却内会被静默忽略 → 撞上冷却先挂起，冷却完主循环自动补，不提前标 done
	local ok, tag, left = Lib.xCctResetCooled(cct)
	if tag == "cool" then
		Drive.endResetPending = true
		Drive.endResetRetryAt = now() + (left or 0) + 0.05
		Drive.endResetMsg = "到终点想 reset 车的位置：游戏 reset 冷却中，冷却完自动补"
		if Wish.ac and Wish.ac.write then
			Wish.ac.write("终点:reset冷却中，稍后补")
		end
		return false, Drive.endResetMsg
	end
	Drive.endResetPending = false
	if ok then
		Drive.endResetDone = true
		if Wish.ac and Wish.ac.write then
			Wish.ac.write("终点:调CarController.reset")
		end
		Drive.endResetMsg = "到终点停下来后 reset 了一次车的位置" .. (why ~= nil and ("（" .. tostring(why) .. "）") or "")
		Drive.lastMsg = "到终点，停了，reset 了一次车的位置"
	else
		if Wish.ac and Wish.ac.write then
			Wish.ac.write("终点:reset失败")
		end
		Drive.endResetMsg = "到终点想 reset 车的位置，没调通"
	end
	return ok, Drive.endResetMsg
end

-- v3.8.3：到终点 reset 撞冷却后的补调（主循环每拍只在挂起时进）
EndResetRetryTick = function()
	if not Drive.endResetPending then
		return false
	end
	if now() < (Drive.endResetRetryAt or 0) then
		return false
	end
	local ok = EndResetCarOnce("冷却后补")
	if ok then
		Drive.lastMsg = "到终点，停了，reset 了一次车的位置"
	end
	return ok
end

DriveStopAll = function(reason)
	Drive.running = false
	Drive.endStopping = false
	Drive.armed = false
	Drive.endLatched = false
	Drive.steer, Drive.inputSteer, Drive.side, Drive.angVel = 0, 0, 0, 0
	Drive.ang = 0
	Drive.worstNew = false
	Drive.inputThrottle = 1
	Drive.inputBrake = 0
	Drive.inputStuck = 0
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
	Cfg.spinBack = false
	Cfg.camThird = false
	Cfg.underRoad = false
	Cfg.flyAuto = false
	Cfg.stealth = false
	Cfg.smashAuto = false
	Cfg.stopAtEnd = false
	Cfg.finishMark = false
	Cfg.routeLine = false
	Cfg.drift = false
	Cfg.timedRun = false  -- v2.2.4：定时通关原来漏关了（只关了文案，开关还亮着）

	-- v2.2.0：刚才在路底下的话，先把车抬回路面再清状态
	if Under and Under.liftBack then
		pcall(Under.liftBack, "全部停下")
	end
	Sp.restore()
	if Under and Under.restore then
		Under.restore()
	end
	Fly.restore()
	Drift.reset()
	if Cam and Cam.restore then
		pcall(Cam.restore)
	end
	Wish.fly.lifted = false
	Wish.fly.msg = "关着"
	Wish.smash.running = false
	Wish.smash.phase = "idle"
	Wish.input.msg = "关着"  -- v1.7：急停后复位输入接管状态文本
	Wish.input.msgAt = nil  -- v2.24.0：清掉文案节流计时，下次开马上刷新
	Drive.lastMsg = "全部停下"  -- v1.7：报告「Drive 提示」别停在上一次的「在开…」
	Wish.timed.msg = "关着"  -- v1.8：急停后复位定时通关文案
	Wish.timed.msgAt = nil  -- v2.24.0：同上，清掉节流计时
	Wish.timed.phase = ""
	-- v1.9：急停后复位自动冲线 / 左下角悬浮窗
	Wish.finish.running = false
	Wish.finish.phase = ""
	Wish.finish.msg = "关着"
	Wish.finish.msgAt = nil  -- v2.24.0：清掉文案节流计时，下次开冲线马上刷新
	Wish.finish.speed = 0
	pcall(HudProgDestroy)

	if PreStopAll then
		pcall(PreStopAll)
	end
	-- v2.31.0：这里原来还有一次 pcall(InputHookApply)（跟末尾那次重复；末尾那次在 PreStopAll 之后、
	-- Pre.needHook 已经清掉，才是真正起作用的）；删掉这次的重复调用
	pcall(BoostApply, false)
	pcall(CarNoClipApply, false)
	pcall(FogApply, false)
	if FinishMarkApply then
		pcall(FinishMarkApply, false)
	end
	if RouteLineApply then
		pcall(RouteLineApply, false)
	end
	pcall(clearMarks)
	pcall(InputHookApply)

	local msg = reason or "全关了：自动开车、油门、加力、车穿墙、去雾、怪和路障标记、转圈、车头朝后、飞天、不触发、撞碎、定时通关、路线线、终点高亮、预装功能。车还给你。"
	-- v2.2.4：游戏自带的「气体 双击以自动」还开着的话，说清楚（那是游戏的自动油门，不是脚本开的）
	if type(Lib) == "table" and type(Lib.gameGasAutoOn) == "function" then
		local okG, gasOn = pcall(Lib.gameGasAutoOn)
		if okG and gasOn == true then
			msg = msg .. " 屏幕上还亮着「气体 … 0.99」：那是游戏自带的自动油门，不是脚本开的；双击一下「气体」按钮把它关掉，不然你上车车会自己往前拱。"
		end
	end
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
-- v2.17.0：循环体原来是每 0.2 秒现建一个 pcall 闭包 → 提到固定函数（tickN 当参数传）
Lib.xTickBody = function(tickN)
				if not G.bound then
					bindGame(false)
				end
				refreshCar()
				TickScan(false)

				-- v2.29.0：下面每一步的 pcall 都接返回值 —— 出错记进「最近错误」，不再悄悄吞掉
				local okPreT, errPreT = pcall(PreTick)
				Lib.xStepErr("预装循环", okPreT, errPreT)
				-- v2.3.0：错拍——PreProbe 放在第 5、10、15… 拍（1 秒一次），
				-- 换地图指纹放在第 3、11、19… 拍（1.6 秒一次），两边不再撞在同一拍
				if tickN % 5 == 0 and now() - Pre.lastProbe >= 1 then
					local okPbT, errPbT = pcall(PreProbe, false)
					Lib.xStepErr("预装探测", okPbT, errPbT)
				end

				if WishTick and (Cfg.smashAuto or Wish.smash.running or Wish.smash.phase ~= "idle" or not Wish.smash.targets or #Wish.smash.targets > 0 or (tonumber(Wish.smash.idx) or 0) ~= 0) then
					local okWsT, errWsT = pcall(WishTick)
					Lib.xStepErr("撞碎与卡怪循环", okWsT, errWsT)
				end
				-- v2.68.0：下面几步关着且没残留状态时不再每拍白 pcall；有残留（on / folder / 脏 msg / armed 等）照旧进去收尾
				if FinishMarkTick and (Cfg.finishMark or Wish.finishMark.on or Wish.finishMark.folder or Wish.finishMark.msg ~= "关着") then
					local okFmT, errFmT = pcall(FinishMarkTick)
					Lib.xStepErr("终点高亮", okFmT, errFmT)
				end
				if RouteLineTick and (Cfg.routeLine or Wish.routeLine.on or Wish.routeLine.folder or Wish.routeLine.msg ~= "关着") then
					local okRlT, errRlT = pcall(RouteLineTick)
					Lib.xStepErr("路线黄线", okRlT, errRlT)
				end

				if Cfg.noFog then
					local okFgT, errFgT = pcall(FogTick)
					Lib.xStepErr("去雾保活", okFgT, errFgT)
				end
				if Cfg.carNoclip or (Cfg.underRoad and Drive.running) or NoClip.auto then
					local okNcT, errNcT = pcall(CarNoClipTick)
					Lib.xStepErr("车穿墙", okNcT, errNcT)
				end
				if Drive.endResetPending then
					local okErT, errErT = pcall(EndResetRetryTick)
					Lib.xStepErr("终点reset补调", okErT, errErT)
				end
				if Cfg.autoDrive and Drive.armed and not Drive.running and not Drive.endStopping then
					local okArT, errArT = pcall(AutoResumeTick)
					Lib.xStepErr("自动再开", okArT, errArT)
				end
				-- v2.80.0：悬浮窗关着且没建过（HudProg.gui 为空）时跳过；开着或有窗口（要自愈清理）照旧进
				if Cfg.hudProg or HudProg.gui then
					local okHpT, errHpT = pcall(HudProgUpdate)
					Lib.xStepErr("进度悬浮窗", okHpT, errHpT)
				end

				-- v1.9：换地图检测（地图指纹连续两拍一样才重读路网，照 GitCode 脚本的思路）
				if tickN % 8 == 3 then					local sig = roadSignature()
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

				-- v2.3.0：氮气 / 调校检查每两拍看一眼（0.4 秒，原来 0.3 秒）
				-- v2.81.0：氮气 / 调校 / 自动氮气 / 待还原调校都没开着时，连 now() 都不用调
				if tickN % 2 == 0 and (Cfg.boost or Cfg.tuneOn or Pre.wantBoost or G.boostTune) then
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
				end

				if Cfg.autoDrive or Cfg.autoGas or Pre.needHook or G.readHooked then
					local okHkT, errHkT = pcall(InputHookApply)
					Lib.xStepErr("油门钩子", okHkT, errHkT)
				end
end

TickLoop = function()
	local tickN = 0
	while not STOPPED do
		task.wait(0.2)
		if not STOPPED then
			tickN = tickN + 1
			local tickT0 = now()
			local okTick, errTick = pcall(Lib.xTickBody, tickN)
			-- v2.4.0：这一圈里出错原来被 pcall 悄悄吞了，现在写进「最近错误」能查到
			if not okTick and Diag and Diag.err then
				Diag.err("后台循环", errTick)
			end
			-- v2.3.0：这一圈花了多少毫秒（给「总览」「诊断 → 性能」看）
			local tickMs = (now() - tickT0) * 1000
			Drive.tickLastMs = tickMs
			if tickMs > (Drive.tickMaxMs or 0) then
				Drive.tickMaxMs = tickMs
			end
		end
	end
end

end

--------------------------------------------------------------------------------
-- part3b：开局文字 / 按钮预装项（v1.4 真机第二轮）
-- 检测 PlayerGui 文字与按钮，挑出能本机处理的项；不靠键鼠模拟，全部走远程事件 / 按钮信号。
--
-- 10 项：turn 方向、shutter 窗板、back 后座、musicbox 音乐盒 / 手电、listen 听令减速、
--       door 开门、handbrake 手刹、retry 重试、boostNear 贴车找加速按钮、crawler 门怪 QTE。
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
local GuiCache = { at = 0, buttons = {}, tags = {}, turnCue = nil }
GuiCache.text = {}
GuiCache.texts = GuiCache.text -- 别名：text / texts 同一张表，读端用哪个都行

-- ImageButton 上没有 Text 属性，直接读会抛错；统一走 pcall，读不到就返回空串
local function textOf(inst)
	-- v2.6.0：固定函数 pcall，不再每次建闭包（扫屏对每个文字元素都要调）
	local ok, t = pcall(Lib.xText, inst)
	if ok and type(t) == "string" then
		return t
	end
	return ""
end

-- v2.30.0：原来 guiShown（看不看得见）和 guiOwn（是不是自己的界面）各往上爬一遍父级：每层各
-- 1 次 Visible + 1 次 ClassName 的 pcall，一个文字元素一趟扫屏要 ~20 次 pcall；几百个文字共享同一串
-- 父级，同一层的 ClassName / Visible 又被重复读几百遍。现在合到一趟 guiFlags 里：一趟走完，
-- 两个判定一起出；父级的 ClassName / Visible 按「这一趟扫屏」记在两张备忘表里（同一个父级只读一次，
-- scanGui 扫完清空、下次接着用）。判定结果和原来逐条一样。
local function guiClsMemo(x, clsMemo)
	local c = clsMemo[x]
	if c == nil then
		-- v2.31.0：直接读 ClassName（Instance 一定有的属性，不用 pcall）
		c = x.ClassName
		clsMemo[x] = c
	end
	return c
end

local function guiVisMemo(x, visMemo)
	local v = visMemo[x]
	if v == nil then
		local okV, vv = pcall(Lib.xVisible, x)
		v = (not okV) or vv ~= false
		visMemo[x] = v
	end
	return v
end

-- 返回 shown（这串字看不看得见：自己或父级 Visible=false、文字透明度 ≥0.95 都算看不见）,
-- own（是不是脚本自己的界面：WindUI 窗口 / 通知 / 左下角进度窗）
local function guiFlags(inst, clsMemo, visMemo)
	if WindUI and WindUI.ScreenGui then
		local ok, own = pcall(Lib.xIsDesc, inst, WindUI.ScreenGui)
		if ok and own then
			return true, true
		end
	end
	if HudProg and HudProg.gui then
		local ok, own = pcall(Lib.xIsDesc, inst, HudProg.gui)
		if ok and own then
			return true, true
		end
	end
	local shown = true
	local own = false
	local x = inst
	local depth = 0
	while x and depth < 24 do
		depth = depth + 1
		if shown and not guiVisMemo(x, visMemo) then
			shown = false
		end
		local cls = guiClsMemo(x, clsMemo)
		if cls == "ScreenGui" then
			if not own then
				local nm = tostring(x.Name or "")
				if nm == "WindUI" or nm:sub(1, 7) == "WindUI/" or nm == "DnsProgHud" then
					own = true
				end
			end
			if x.Enabled == false then
				shown = false
			end
			break
		elseif cls == "BillboardGui" then
			break
		end
		x = x.Parent
	end
	if own then
		return shown, true
	end
	if not shown then
		return false, false
	end
	local okT, tt = pcall(Lib.xTextTrans, inst)
	if okT and type(tt) == "number" and tt >= 0.95 then
		return false, false
	end
	return true, false
end

local function scanGuiOne(d, clsMemo, visMemo)
	-- v2.31.0：走到这里的都是 Instance：ClassName 直接读；TextLabel / TextButton / TextBox 都有 Text，
	-- 也直接读（不用再各套一层 pcall(className) / pcall(textOf)）
	local cls = d.ClassName
	if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
		local txt = trim(d.Text)
		if txt ~= "" then
			local shown, own = guiFlags(d, clsMemo, visMemo)
			if shown and not own then
				GuiCache.text[#GuiCache.text + 1] = txt
				if cls == "TextButton" then
					GuiCache.buttons[#GuiCache.buttons + 1] = d
				end
			end
		end
	elseif cls == "ImageButton" then
		local shown, own = guiFlags(d, clsMemo, visMemo)
		if shown and not own then
			GuiCache.buttons[#GuiCache.buttons + 1] = d
		end
	elseif cls == "BillboardGui" then
		GuiCache.tags[#GuiCache.tags + 1] = d
	end
end

-- v2.32.0：整趟扫屏一趟过 —— 先读 ClassName，不是文字 / 按钮 / 广告牌的直接跳过（Frame / Folder / ImageLabel… 不进 pcall），
-- 是才调 scanGuiOne（2.31.0 起扫屏里已经是直读属性，不再每个实例套一层 pcall）；外层在 scanGui 里用 pcall 包住
Lib.xScanGuiList = function(desc, clsMemo, visMemo)
	for i = 1, #desc do
		local d = desc[i]
		local cls = d.ClassName
		if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" or cls == "ImageButton" or cls == "BillboardGui" then
			scanGuiOne(d, clsMemo, visMemo)
		elseif cls == "Frame" and d.Name == "Call" then
			-- v3.8.3：游戏 TurnCallBox 的 Call 提示框，属性 Call = 1..6（急左/左/轻左/轻右/右/急右）
			local okA, cv = pcall(Lib.xGetAttr, d, "Call")
			cv = okA and tonumber(cv) or nil
			if cv and cv == math.floor(cv) and cv >= 1 and cv <= 6 then
				local shown, own = guiFlags(d, clsMemo, visMemo)
				if shown and not own then
					GuiCache.turnCue = cv
				end
			end
		end
	end
end

local function scanGui(force)
	-- v2.79.0：原来刷新一次调两次 now() → 只调一次；缓存判断和记录用同一个时间
	local tNow = now()
	if not force and tNow - GuiCache.at < 0.15 then
		return GuiCache
	end
	GuiCache.at = tNow
	-- v2.4.0：原地清空复用这 3 张表（原来每次刷新都新建 3 张，一秒六七次全是垃圾）
	for i = #GuiCache.text, 1, -1 do GuiCache.text[i] = nil end
	GuiCache.texts = GuiCache.text
	for i = #GuiCache.buttons, 1, -1 do GuiCache.buttons[i] = nil end
	for i = #GuiCache.tags, 1, -1 do GuiCache.tags[i] = nil end
	GuiCache.turnCue = nil

	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then
		return GuiCache
	end
	local okD, desc = pcall(Lib.xDescendants, pg)
	if not okD or type(desc) ~= "table" then
		return GuiCache
	end
	-- v2.30.0：这一趟扫屏的备忘（父级 ClassName / Visible，同一个父级只读一次）；扫完清掉不留实例引用
	local clsMemo, visMemo = GuiCache.clsMemo, GuiCache.visMemo
	if not clsMemo then
		clsMemo = {}
		GuiCache.clsMemo = clsMemo
	end
	if not visMemo then
		visMemo = {}
		GuiCache.visMemo = visMemo
	end
	-- v2.32.0：原来每个后代一个 pcall(scanGuiOne, ...)（Frame / Folder 这些直接白跑）→ 交给 Lib.xScanGuiList：
	-- 先按 ClassName 滤类，只有文字 / 按钮 / 广告牌才处理；整趟包一层 pcall 兜底
	pcall(Lib.xScanGuiList, desc, clsMemo, visMemo)
	for k in pairs(clsMemo) do clsMemo[k] = nil end
	for k in pairs(visMemo) do visMemo[k] = nil end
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
	local side = nil
	if l:find("left", 1, true) or l:find("左", 1, true) then
		side = -1
	elseif l:find("right", 1, true) or l:find("右", 1, true) then
		side = 1
	end
	if not side then
		return nil, nil
	end
	local band = 2
	if l:find("sharp", 1, true) or l:find("hard", 1, true) or l:find("急", 1, true) or l:find("死", 1, true) then
		band = 3
	elseif l:find("easy", 1, true) or l:find("light", 1, true) or l:find("轻", 1, true) then
		band = 1
	end
	return side, band
end

local function findRetryButton()
	local gui = scanGui()
	for _, b in ipairs(gui.buttons) do
		local l = lower(b.Name .. " " .. textOf(b))
		if l:find("retry", 1, true) or l:find("restart", 1, true) or l:find("again", 1, true)
			or l:find("重来", 1, true) or l:find("重新", 1, true) or l:find("重试", 1, true) then
			return b
		end
	end
	return nil
end

--------------------------------------------------------------------------------
-- 远程事件辅助（全部 pcall，找不到 / 报错都不炸）
--------------------------------------------------------------------------------
local function findRemote(name)
	-- v2.27.0：pcall 闭包 → 固定函数 Lib.xFindChild
	local ok, f = pcall(Lib.xFindChild, ReplicatedStorage, name)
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
	-- v2.27.0：pcall 闭包 + { … } + table.unpack → 直接 pcall(Lib.xFireServer, r, …)
	local ok = pcall(Lib.xFireServer, r, ...)
	return ok
end

local function clickSignal(btn)
	if not btn then
		return false
	end
	-- v2.27.0：两个 pcall 闭包 → 固定函数 Lib.xFiresignal / Lib.xFindChild / Lib.xFire
	pcall(Lib.xFiresignal, btn)
	local okA, act = pcall(Lib.xFindChild, btn, "Activated")
	if okA and act then
		pcall(Lib.xFire, act)
	end
	return true
end
Lib.xClickSignal = clickSignal   -- v2.27.0：挂到 Lib 上给测试直接调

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

-- v3.8.3：抓包源码 Shared.Rules.TurnCalls 确认 TurnCall 只收整数 1..6：
-- 1 急左（<<<）2 左（<<）3 轻左（<）4 轻右（>）5 右（>>）6 急右（>>>）；游戏提示框 Call 上有 Call 属性。
-- 旧版猜参数格式、没提示也默认发 4、SHARP LEFT 还会误判轻左；现在只读 Call 属性精确发整数，文字兜底先判急/轻再判左右。
local TURN_NUM = { [-1] = { [3] = 1, [2] = 2, [1] = 3 }, [1] = { [1] = 4, [2] = 5, [3] = 6 } }
local TURN_LABEL = { "急左", "左", "轻左", "轻右", "右", "急右" }

local function sendTurn(def)
	local gui = scanGui()
	local cue = gui.turnCue
	local num, side, band
	if cue then
		num = cue
		side = num <= 3 and -1 or 1
		band = num <= 3 and (4 - num) or (num - 3)
		-- 同一个弯的 Call 提示会一直挂着：发过一次就记住，提示消失才清空
		if def.lastCue == cue then
			return true
		end
	else
		if type(def.lastCue) == "number" then
			def.lastCue = nil
		end
		side, band = turnAngle(def)
		if not side then
			def.lastCue = nil
			def.ui = "没看到转弯提示（等游戏 Call 提示）"
			return false
		end
		num = TURN_NUM[side][band]
		-- 文字兜底没有「提示消失」信号，1.2 秒最多发一次
		if def.lastCue == ("t" .. num) and now() - (def.lastCueAt or 0) < 1.2 then
			return true
		end
	end
	def.lastSide = side
	local r = findRemote("TurnCall")
	if r and fireRemote(r, num) then
		def.lastCue = cue ~= nil and cue or ("t" .. num)
		def.lastCueAt = now()
		def.ui = "下一弯：" .. (TURN_LABEL[num] or "?") .. " → TurnCall(" .. num .. ")"
		return true
	end
	local btn = findTurnButton(side, band)
	if btn then
		clickSignal(btn)
		def.lastCue = cue ~= nil and cue or ("t" .. num)
		def.lastCueAt = now()
		def.ui = "下一弯：" .. (TURN_LABEL[num] or "?") .. " → 屏幕方向按钮"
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
		if l:find("door", 1, true) or l:find("slam", 1, true) or l:find("门", 1, true) then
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
		why = "", bestText = "", lastFire = 0, lastSide = nil, lastCue = nil, lastCueAt = 0, ui = "未检测到",
		remoteUsed = nil,
	}
	Pre.items[#Pre.items + 1] = def
	Pre.byId[id] = def
	return def
end

addPre("turn", "自动转弯", "下一弯自动打方向：读游戏 TurnCallBox 的 Call 提示属性（1~6 精确编号）只发一次 TurnCall(编号)，提示消失才重新发；没提示不乱发，远程没了才点屏幕方向按钮",
	"TurnCall(1~6 整数) / 兜底屏幕方向按钮", "游戏 Call 提示框 + 屏幕方向按钮 + TurnCall 远程", false)
addPre("shutter", "自动窗板", "自动关窗板：Runs 里有 KnockerPhase / KnockerCranker 就按属性只在你被拍窗时按住 Crank；没有属性再退回「每 0.15 秒 Crank 连发 / 窗板按钮信号」",
	"Knocker 属性 → Crank:FireServer(true/false) / 兜底 Crank 远程连发", "Runs 属性 + 窗板文字 / Crank 远程", false)
addPre("back", "后座提醒", "后座怪：Runs 有 IntruderPhase / IntruderWatcher 且它坐在你车上时，发 Flashlight(true) + FlashAim(朝车前 3.4 格)；没有属性再退回屏幕按钮 + Flashlight / Glovebox 连发",
	"Intruder 属性 → Flashlight + FlashAim / 兜底屏幕按钮 + Flashlight、Glovebox 连发", "Runs 属性 + 后座文字 / 远程", false)
addPre("musicbox", "音乐盒手电", "音乐盒：Runs 有 MusicBoxPhase / MusicBoxWound / MusicBoxTight 就走 MusicWind 远程——Play 时 Wound≤0.6 且 Tight<0.3 才点按（0.38–0.52 秒一下，间隔 0.5–1.2 秒），Open 时按住；没有属性再退回 Flashlight / Glovebox 连发",
	"MusicBox 属性 → MusicWind 点按 / 兜底屏幕按钮 + Flashlight、Glovebox 连发", "Runs 属性 + 音乐盒文字 / 远程", false)
addPre("listen", "听令减速", "听令减速：屏幕真出现听令 / LISTEN 警告文字时才接管 CarInput 刹车；没文字不接管（v1.9 修：旧版只要坐在车上就一直刹）。v2.2.2 起默认关：怕游戏 HUD 里的普通字被误认成警告，一误认就把油门刹成 0；要用再到这一页自己打开",
	"CarInput.Read 钩子（仅警告文字在时）", "警告文字 + 座位", false)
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
	-- v2.27.0：两个 pcall 闭包 → 固定函数 Lib.xFindChild
	local ok, runs = pcall(Lib.xFindChild, Workspace, "Runs")
	if not ok or not runs then
		return nil
	end
	local ok2, my = pcall(Lib.xFindChild, runs, tostring(LocalPlayer.UserId))
	if not ok2 then
		return nil
	end
	return my
end
-- v3.8.27：UI 刷新函数在 Pre 区块外面看不到 local preOwnRun，这里挂到 AD 上给总览 / 自动开车页共用
AD.ownRunLookup = preOwnRun

-- v3.0.5：PreProbe 一轮内复用同一个 preOwnRun 结果；新一轮开头会重置
local function preOwnRunCached()
	if Pre._ownRunDone then
		return Pre._ownRun
	end
	Pre._ownRunDone = true
	Pre._ownRun = preOwnRun()
	return Pre._ownRun
end

local function preAttr(inst, name)
	if not inst then
		return nil
	end
	-- v2.27.0：pcall 闭包 → 固定函数 Lib.xGetAttr
	local ok, v = pcall(Lib.xGetAttr, inst, name)
	if ok then
		return v
	end
	return nil
end

-- v3.8.16 新功能：追兵雷达（读 Runs 的 RunnerActive / CarS / RunnerS / RunnerSpeed 和 Config.Chase 阈值）
AD.runnerInfo = function(my)
	if my == nil then
		my = preOwnRun()
	end
	if not my then
		return nil
	end
	if preAttr(my, "RunnerActive") ~= true then
		return nil
	end
	local carS = tonumber(preAttr(my, "CarS"))
	if carS == nil then
		carS = tonumber(Road.s)
	end
	local runnerS = tonumber(preAttr(my, "RunnerS"))
	if carS == nil or runnerS == nil then
		return nil
	end
	local chase = type(G.ChaseCfg) == "table" and G.ChaseCfg or {}
	return {
		gap = carS - runnerS,
		carS = carS,
		runnerS = runnerS,
		runnerSpeed = tonumber(preAttr(my, "RunnerSpeed")),
		carSpeed = tonumber(Car.speed),
		lateral = tonumber(preAttr(my, "RunnerLateral")),
		catchDistance = tonumber(chase.CatchDistance) or 9,
		closeGap = tonumber(chase.CloseGap) or 70,
		sprintGap = tonumber(chase.SprintGap) or 240,
	}
end

AD.runnerLineText = function(info)
	if info == nil then
		info = AD.runnerInfo()
	elseif info == false then
		-- v3.8.27：false = 这拍已经查过 Runs 且追兵没出来，不再重复查，直接空串交给 runnerSoonLineText 兜底
		return ""
	end
	if not info then
		return ""
	end
	local gap = info.gap
	local parts = {}
	local gapTxt = string.format("%.0f", math.abs(gap))
	if gap < -2 then
		parts[#parts + 1] = "追兵：在前方 " .. gapTxt .. " 格"
	else
		local behind = "车后 " .. gapTxt .. " 格"
		if gap <= info.catchDistance then
			parts[#parts + 1] = "追兵：贴身了！" .. behind
		elseif gap <= info.closeGap then
			parts[#parts + 1] = "追兵：贴近（" .. behind .. "）"
		elseif gap <= info.sprintGap then
			parts[#parts + 1] = "追兵：冲刺距离内（" .. behind .. "）"
		else
			parts[#parts + 1] = "追兵：" .. behind
		end
	end
	if info.runnerSpeed and info.carSpeed then
		parts[#parts + 1] = string.format("追兵 %.0f / 本车 %.0f 格/秒", info.runnerSpeed, info.carSpeed)
		if gap > 0 and info.runnerSpeed > info.carSpeed + 0.5 then
			local tCatch = gap / (info.runnerSpeed - info.carSpeed)
			if tCatch <= 180 then
				parts[#parts + 1] = "按这个速度差约 " .. fmtTime(tCatch) .. " 后贴上"
			end
		elseif gap > 0 and info.carSpeed >= info.runnerSpeed then
			parts[#parts + 1] = "正在拉开"
		end
	end
	return table.concat(parts, " · ")
end

-- v3.8.16 新功能：险情摘要（读 Runs 里 RunClient 镜像的拍窗怪 / 后座怪 / 音乐盒 / 门怪属性）
AD.threatLineText = function(my)
	if my == nil then
		my = preOwnRun()
	end
	if not my then
		return ""
	end
	local parts = {}
	local kp = preAttr(my, "KnockerPhase")
	if type(kp) == "string" and kp ~= "" then
		local one = "拍窗怪：" .. kp
		local left = tonumber(preAttr(my, "KnockerLeft"))
		if kp == "Bang" and left then
			one = one .. string.format("，还剩 %.1f 秒", math.max(0, left))
		end
		local hits = tonumber(preAttr(my, "KnockerHits"))
		if hits then
			one = one .. "，拍了 " .. tostring(math.floor(hits)) .. " 下"
		end
		local open = tonumber(preAttr(my, "KnockerOpen"))
		if open then
			if open < 0 then
				open = 0
			elseif open > 1 then
				open = 1
			end
			local pct = math.floor(open * 100 + 0.5)
			one = one .. "，窗板开 " .. tostring(pct) .. "%"
		end
		parts[#parts + 1] = one
	end
	local ip = preAttr(my, "IntruderPhase")
	if type(ip) == "string" and ip ~= "" then
		local one = "后座怪：" .. ip
		local watcher = preAttr(my, "IntruderWatcher")
		if watcher ~= nil then
			if tostring(watcher) == tostring(LocalPlayer.UserId) then
				one = one .. "（盯着你）"
			elseif tonumber(watcher) == 0 or watcher == "" then
				one = one .. "（没盯你）"
			end
		end
		parts[#parts + 1] = one
	end
	local mp = preAttr(my, "MusicBoxPhase")
	if type(mp) == "string" and mp ~= "" then
		local one = "音乐盒：" .. mp
		local wound = tonumber(preAttr(my, "MusicBoxWound"))
		local tight = tonumber(preAttr(my, "MusicBoxTight"))
		if wound then
			one = one .. string.format(" Wound %.2f", wound)
		end
		if tight then
			one = one .. string.format(" Tight %.2f", tight)
		end
		parts[#parts + 1] = one
	end
	local cp = preAttr(my, "CrawlerPhase")
	if type(cp) == "string" and cp ~= "" then
		local one = "门怪：" .. cp
		if preAttr(my, "CrawlerQteOn") == true then
			one = one .. "（答题中）"
			local q = tonumber(preAttr(my, "CrawlerQte"))
			if q then
				one = one .. " QTE " .. tostring(q)
			end
		end
		parts[#parts + 1] = one
	end
	if #parts == 0 then
		return ""
	end
	return "险情：" .. table.concat(parts, " · ")
end

-- v3.8.17 新功能：本趟重试次数（Runs 的 State=Driving + Retries；游戏提示：重试还能拿勋章，但上不了榜）
AD.retryLineText = function(my)
	if my == nil then
		my = preOwnRun()
	end
	if not my then
		return ""
	end
	if preAttr(my, "State") ~= "Driving" then
		return ""
	end
	local n = tonumber(preAttr(my, "Retries"))
	if not n or n < 1 then
		return ""
	end
	return "重试：本趟已重试 " .. tostring(math.floor(n)) .. " 次（还能拿勋章，但上不了榜）"
end

-- v3.8.18 新功能：追兵还没放出来时按 Chase.ReleaseAtS 提前预告
AD.runnerSoonLineText = function(my)
	if my == nil then
		my = preOwnRun()
	end
	if not my then
		return ""
	end
	if preAttr(my, "RunnerActive") ~= false then
		return ""
	end
	local s = tonumber(preAttr(my, "CarS")) or tonumber(Road.s)
	if not s then
		return ""
	end
	local chase = type(G.ChaseCfg) == "table" and G.ChaseCfg or {}
	local rel = tonumber(chase.ReleaseAtS) or 300
	if s >= rel then
		return ""
	end
	return "追兵：还没放出来 · 到 " .. string.format("%.0f", rel) .. " 格放（还差 " .. string.format("%.0f", rel - s) .. " 格）"
end

-- v3.8.19 新功能：险情预告（游戏 Config.Knocker / Config.Intruder 的 Visits / FirstAt / EndClear / Off）
-- v3.8.28 优化：把单行险情文案拆成固定函数，外层不再每次刷新都新建 rows / parts 两张临时表
AD.hazardCfgText = function(label, cfg, first, s, finishS)
	if type(cfg) ~= "table" then
		return ""
	end
	local firstAt = tonumber(cfg.FirstAt) or first
	local txt = label
	local visits = cfg.Visits
	if type(visits) == "table" then
		local a, b = tonumber(visits[1]), tonumber(visits[2])
		if a then
			a = math.floor(a)
			b = b and math.floor(b) or a
			if b == a then
				txt = txt .. " " .. tostring(a) .. " 次"
			else
				txt = txt .. " " .. tostring(a) .. "–" .. tostring(b) .. " 次"
			end
		end
	end
	local endClear = tonumber(cfg.EndClear)
	if finishS and endClear and s > finishS - endClear then
		txt = txt .. "（最后 " .. string.format("%.0f", endClear) .. " 格不再来）"
	elseif s < firstAt then
		txt = txt .. "（最早 " .. string.format("%.0f", firstAt) .. " 格，还差 " .. string.format("%.0f", firstAt - s) .. " 格）"
	else
		txt = txt .. "（已过 " .. string.format("%.0f", firstAt) .. " 格，随时可能来）"
	end
	return txt
end

AD.hazardForecastLineText = function()
	if not Road.ok or Road.off == nil then
		return ""
	end
	local s = tonumber(Road.s)
	if not s then
		return ""
	end
	local w = G.World
	local finishS = type(w) == "table" and tonumber(w.FinishS) or tonumber(Road.len)
	local kTxt = AD.hazardCfgText("拍窗怪", G.KnockerCfg, 1000, s, finishS)
	local iTxt = ""
	local ic = G.IntruderCfg
	local off = false
	if type(ic) == "table" and type(ic.Off) == "table" then
		local mapId = AD.currentMapId()
		if type(mapId) == "string" then
			off = ic.Off[mapId] == true
		end
	end
	if not off then
		iTxt = AD.hazardCfgText("后座怪", ic, 1700, s, finishS)
	end
	if kTxt == "" then
		if iTxt == "" then
			return ""
		end
		return "险情预告：" .. iTxt
	end
	if iTxt == "" then
		return "险情预告：" .. kTxt
	end
	return "险情预告：" .. kTxt .. " · " .. iTxt
end

-- 听令警告文字：clean_main.luau 的 5 句 + GitCode 脚本的 HEAR/LISTEN + 常见中文
-- v2.2.2：去掉 quiet / slow down / 安静 / 减速 这些普通词（游戏 HUD、别的提示里都可能出现，一出现就刹死油门）
local LISTEN_PATTERNS = {
	"it heard you", "it can hear you", "it hears you", "it's listening", "its listening",
	"make a sound", "hear you", "listening",
	"听令", "别出声", "别发出", "不要出声", "它在听", "听着呢",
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
			-- v2.27.0：算角度 / 发 FlashAim / 发 Flashlight 的 3 个 pcall 闭包 → Lib.xBackAim / Lib.xFireServer
			local okAim, yaw, pitch = pcall(Lib.xBackAim, ch)
			if okAim and aim then
				pcall(Lib.xFireServer, aim, yaw, pitch, true)
			end
			if fl then
				pcall(Lib.xFireServer, fl, true)
			end
			def.lit = true
			-- v2.26.0 修复：这里原来写的是 ok（一个不存在的全局变量，恒为 nil）→ 永远走兜底那句；应该是 okAim 且找到了 FlashAim
			def.ui = (okAim and aim) and "后座怪坐着：Flashlight + FlashAim 照着" or "后座怪坐着：手电在照"
			return true
		end
		def.ui = "后座怪坐着，但没找到车"
		return true
	end
	if def.lit then
		if fl then
			pcall(Lib.xFireServer, fl, false)
		end
		def.lit = false
	end
	def.ui = "后座怪：" .. tostring(phase) .. "（不用动）"
	return true
end

-- v2.27.0：task.delay 的闭包 → 固定函数（task.delay(hold, musicboxRelease, wind, def) 传参）
local function musicboxRelease(wind, def)
	if def.windOn == true then
		local my2 = preOwnRun()
		local ph2 = my2 and preAttr(my2, "MusicBoxPhase") or nil
		if ph2 == "Play" or ph2 == nil then
			fireRemote(wind, false)
			def.windOn = false
		end
	end
end
Lib.xMusicboxRelease = musicboxRelease   -- v2.27.0：测试用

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
			def.nextWindAt = t + hold + 0.5 + math.random() * 0.7
			task.delay(hold, musicboxRelease, wind, def)
		end
	end
	def.ui = string.format("音乐盒：Play，Wound %.2f Tight %.2f", wound, tight)
	return true
end

-- v2.27.0：门怪发答题 / 0.42 秒复核的闭包 → 固定函数（task.delay(t, fn, key, q) 传参）
local function crawlerSendKey(key, q)
	if key then
		fireRemote(key, q, true)
	end
end

local function crawlerRecheck(key, q)
	local my2 = preOwnRun()
	if my2 and preAttr(my2, "CrawlerQteOn") == true and tonumber(preAttr(my2, "CrawlerQte")) == q then
		crawlerSendKey(key, q)
	end
end
Lib.xCrawlerSendKey = crawlerSendKey   -- v2.27.0：测试用
Lib.xCrawlerRecheck = crawlerRecheck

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
			task.delay(0.07 + math.random() * 0.09, crawlerSendKey, key, q)
			task.delay(0.42, crawlerRecheck, key, q)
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
-- v2.27.0：releasePre 里 4 个 pcall 闭包 → 这一个固定函数
local function preFireOff(name)
	fireRemote(findRemote(name), false)
end

local function releasePre(d)
	if d.id == "shutter" and d.crankOn then
		pcall(preFireOff, "Crank")
		d.crankOn = false
	elseif d.id == "back" and d.lit then
		pcall(preFireOff, "Flashlight")
		d.lit = false
	elseif d.id == "musicbox" and d.windOn then
		pcall(preFireOff, "MusicWind")
		d.windOn = false
	elseif d.id == "crawler" and d.holdOn then
		pcall(preFireOff, "DoorHold")
		d.holdOn = false
	end
end

--------------------------------------------------------------------------------
-- 探测：扫一轮文字 / 按钮，写 detected
--------------------------------------------------------------------------------
-- v2.32.0：原来这里有一张 PRE_FOUND_SET 词表 + PreProbe 里一段循环（每秒把屏幕上每串文字 × 40 来个关键词
-- 跑一遍 string.find，只为了算一个 local scanned，算完谁都没用；真正判断页面有没有这些词的是下面
-- Pre.probeOne 按项自己对的）—— 整段死代码删掉，词表一起删
PreProbe = function()
	local gui = scanGui(true)
	Pre.lastProbe = now()
	-- v3.0.5：一轮 PreProbe 里「Runs\<UserId>」只找一次（原来 10 个预装项各自找，最多 10 次 × 2 个 pcall）
	Pre._ownRunDone = false
	Pre._ownRun = nil

	-- v2.74.0：秒级全扫时 labels / buttons 两张表每次新建 → 原地清空复用；按钮条目表也按下标复用，少造一批临时表
	local labels = Pre._labels
	if not labels then
		labels = {}
		Pre._labels = labels
	end
	for i = #labels, 1, -1 do
		labels[i] = nil
	end
	for _, t in ipairs(gui.text) do
		labels[#labels + 1] = lower(t)
	end

	local buttons = Pre._buttons
	if not buttons then
		buttons = {}
		Pre._buttons = buttons
	end
	local gbtns = gui.buttons
	for i = #gbtns + 1, #buttons do
		buttons[i] = nil
	end
	for i = 1, #gbtns do
		local b = gbtns[i]
		local l = lower(b.Name .. " " .. textOf(b))
		local e = buttons[i]
		if e then
			e.inst = b
			e.label = l
		else
			buttons[i] = { inst = b, label = l }
		end
	end

	for _, d in ipairs(Pre.items) do
		pcall(Pre.probeOne, d, labels, buttons)
	end
end

-- v2.25.0：PreProbe 里原来每个预装项现建一个 pcall 闭包（10 个/秒）+ 一个 matchWord 闭包 → 提成固定函数
Pre.probeOne = function(d, labels, buttons)
	local hit = false
	local why = "未检测到"
	for _, l in ipairs(labels) do
		if hasAny(l, PRE_WORDS[d.id]) then
			d.bestText = l
			hit = true
			why = "文字：" .. l
			break
		end
	end
	for _, b in ipairs(buttons) do
		if hasAny(b.label, PRE_WORDS[d.id]) then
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
		local my = preOwnRunCached()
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
		d.ui = "检测到"
		-- v2.2.2：记住用户自己关过的（以前这里每次都按默认值盖回来，关了 1 秒内又开）
		if d.wantOn ~= nil then
			d.on = d.wantOn == true
		elseif d.userOff == true then
			d.on = false
		else
			d.on = d.defaultOn
		end
	else
		d.on = false
		d.ui = "未检测到"
	end
end

--------------------------------------------------------------------------------
-- 每 0.2 秒 tick：远程 / 信号动作 + 钩子 / override 状态
--------------------------------------------------------------------------------
-- v2.17.0：窗板 / 后座 / 音乐盒每 0.2 秒的 proto 尝试，原来是 PreTick 里每拍现建的 pcall 闭包 → 固定函数
function Pre.stepShutter(shutter)
	if not shutterProto(shutter) then
		repeatRemote(shutter, { "Crank" }, PRE_WORDS.shutter, true)
	end
end

function Pre.stepBack(back)
	if not backProto(back) then
		repeatRemote(back, { "Flashlight", "Glovebox" }, PRE_WORDS.back)
	end
end

function Pre.stepMusicbox(musicbox)
	if not musicboxProto(musicbox) then
		repeatRemote(musicbox, { "Flashlight", "Glovebox" }, PRE_WORDS.musicbox)
	end
end

PreTick = function()
	Pre.needHook = false
	Pre.needScan = false
	Pre.wantBoost = false
	Pre.listeningNow = false

	for _, d in ipairs(Pre.items) do
		if not (d.detected == true and d.on == true) then
			-- v2.56.0：以前每帧对 10 个预装项都调一遍 releasePre（每个都走最多 4 次 id 比较）；
			-- 只有真的还挂着对应远程（crankOn / lit / windOn / holdOn）才需要去松，其它直接跳过
			if d.crankOn or d.lit or d.windOn or d.holdOn then
				releasePre(d)
			end
			if d.id == "listen" then
				if Pre.override.listen ~= nil then Pre.override.listen = nil end
			elseif d.id == "handbrake" then
				if Pre.override.handbrake ~= nil then Pre.override.handbrake = nil end
			end
			-- v1.7：检测到但开关关着的显示「待命（开关关）」，别再显示「未检测到」自相矛盾
			-- v2.62.0：后台 0.2 秒循环每拍都对 10 个没开的项写 ui + lastFire，值没变就不重复写
			local uiNow = "未检测到"
			if d.on then
				uiNow = "关着"
			elseif d.detected then
				uiNow = "待命（开关关）"
			end
			if d.ui ~= uiNow then
				d.ui = uiNow
			end
			if d.lastFire ~= 0 then
				d.lastFire = 0
			end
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

	if turn.detected == true and turn.on == true then
		pcall(sendTurn, turn)
	end

	if shutter.detected == true and shutter.on == true then
		-- v2.17.0：pcall 闭包 → 固定函数 Pre.stepShutter
		pcall(Pre.stepShutter, shutter)
	end

	if back.detected == true and back.on == true then
		pcall(Pre.stepBack, back)
	end

	if musicbox.detected == true and musicbox.on == true then
		pcall(Pre.stepMusicbox, musicbox)
	end

	if crawler.detected == true and crawler.on == true then
		pcall(crawlerTick, crawler)
	end

	if listen.detected == true and listen.on == true then
		Pre.needHook = true
		local hot = listenWarnText()
		Pre.listeningNow = hot ~= nil
		if hot then
			if Pre.override.listen ~= "减速听令" then Pre.override.listen = "减速听令" end
			local ui = "听到警告文字，在刹车：" .. tostring(hot)
			if listen.ui ~= ui then listen.ui = ui end
		else
			-- v1.9：屏幕上没有听令文字就不接管，别再一直把油门踩成 0
			if Pre.override.listen ~= nil then Pre.override.listen = nil end
			if listen.ui ~= "屏幕上没有听令文字，不刹" then listen.ui = "屏幕上没有听令文字，不刹" end
		end
	end

	if door.detected == true and door.on == true then
		pcall(fireDoor, door)
	end

	if handbrake.detected == true and handbrake.on == true then
		Pre.needHook = true
		if Pre.override.handbrake ~= "拉手刹" then Pre.override.handbrake = "拉手刹" end
		if handbrake.ui ~= "CarInput override 接管中" then handbrake.ui = "CarInput override 接管中" end
	elseif Pre.override.handbrake ~= nil then
		Pre.override.handbrake = nil
	end

	if retry.detected == true and retry.on == true then
		local btn = findRetryButton()
		if btn then
			clickSignal(btn)
			retry.ui = "点了重试按钮"
		else
			retry.ui = "没找到重试按钮"
		end
	end

	if boostNear.detected == true and boostNear.on == true then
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
		-- v2.2.2：真关掉（记住「用户关了」），不然 1 秒后自动探测又按默认值开回来
		d.wantOn = false
		d.userOff = true
		d.ui = "已停用"
		d.lastFire = 0
	end
end

--------------------------------------------------------------------------------
-- 对外导出
--------------------------------------------------------------------------------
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
-- v2.2.4：游戏自带的「气体」自动油门还开着没？
--   自动油门开着时屏幕上会多一行「气体 … 0.99」（视频里上车那一下出现过）；
--   关着时按钮上只有「气体 双击以自动」的提示，没有 0.99。
--   只读扫描（走 scanGui 缓存，最多 0.15 秒旧），不点任何按钮。
Lib.gameGasAutoOn = function()
	local ok, on = pcall(function()
		local gui = scanGui()
		local texts = (gui and gui.text) or {}
		local sawGas, saw099 = false, false
		for i = 1, #texts do
			local raw = texts[i]
			-- v2.91.0：扫屏缓存里本来就是字符串 → 不再每条白调 tostring；看到两种都齐了就提前结束
			local t = type(raw) == "string" and raw or tostring(raw or "")
			if not sawGas and (string.find(t, "气体", 1, true) or string.find(string.lower(t), "gas", 1, true)) then
				sawGas = true
			end
			if not saw099 and string.find(t, "0.99", 1, true) then
				saw099 = true
			end
			if sawGas and saw099 then
				break
			end
		end
		return sawGas and saw099
	end)
	return ok and on == true
end

end

--------------------------------------------------------------------------------
-- part3c：许愿功能（v1.4 真机第二轮）
-- 3.6 一键撞碎：全图扫障碍根，记录线索，试 CarController 碰撞接口（bump/shove/rock/stagger），80 格内才用车速/输入压过去
-- 3.7 配置保存：DnsHelper_config.json，HttpService JSON 优先，没有就手写 JSON 往返
-- 3.8 AntiInit：开局跑一次，只读观察记录，不 hook（实验性）
--
-- 除路线 / 车辆模块是已核实的，撞碎这些是本机尝试，服务器怎么算不一定，没在真机验证。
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
	-- v2.1.0：车头朝后 / 相机距离 / 相机穿墙（第三人称开关不存，跟 spin 一样每次启动自己开）
	spinBack = "bool", camDist = "num", camClip = "bool",
	-- v2.2.0：路底深度（路底行驶开关不存，跟 spin 一样每次启动自己开）
	underDepth = "num",
	finishMark = "bool", routeLine = "bool", stopAtEnd = "bool",   -- v2.30.0：补上漏掉的「到终点自动停」
	routeLineDist = "num", panicKey = "str",
	drift = "bool", smashRange = "num", fullScan = "bool", scanRange = "num",
	flyLine = "bool", timedRun = "bool", timedTarget = "num", timedMode = "str", timedHold = "num",
	-- v1.9：五维调校 / 自动冲线 / 弯道最高速度 / 左下角悬浮窗
	tunePower = "num", tuneTop = "num", tuneGrip = "num", tuneBrakes = "num", tuneSteer = "num",
	autoFinish = "bool", finishDistM = "num", finishSpeed = "num",
	cornerMax = "num", hudProg = "bool",
}
-- 读回后强制 false：正在跑 / 有副作用的开关不自动开
-- v2.2.4：补上 spinBack（车头朝后）/ stealth（低调行驶）/ drift（漂移）/ timedRun（定时通关）
local FORCE_FALSE = {
	autoDrive = true, autoGas = true, spin = true, camThird = true, underRoad = true, flyAuto = true, boost = true,
	carNoclip = true, noFog = true, smashAuto = true,
	tuneOn = true, autoFinish = true,
	spinBack = true, stealth = true, drift = true, timedRun = true,
}
local CFG_DEFAULTS = {
	autoDrive = false, driveMode = "physics", maxSpeed = 260, cornerBrake = true, stuckFix = true,
	autoGas = false, speedCap = 0, boost = false, boostMul = 1.5,
	tuneOn = false, tunePower = 1.0, tuneTop = 1.0, tuneGrip = 1.0, tuneBrakes = 1.0, tuneSteer = 1.0,
	autoFinish = false, finishDistM = 80, finishSpeed = 215, cornerMax = 200, hudProg = false,
	espMonster = true, espHazard = true, espOutline = true, dynTrack = false,
	carNoclip = false, noFog = false,
	spin = false, spinSpeed = 360, spinBack = false, camThird = false, camDist = 30, camClip = false,
	underRoad = false, underDepth = 12,
	flyAuto = false, flyHeight = 80,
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
		-- v2.26.0：GetTags 走现成的固定函数 Lib.xTags（原来每个候选实例都现建一个 pcall 闭包）
		local ok, tags = pcall(Lib.xTags, inst)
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
Lib.xNameHit = nameHit   -- v2.26.0：挂到 Lib 上给测试直接调（nameHit 在块里 local，EXPORT 引用不到）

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
	local notes = Wish.anti.notes or {}

	-- PlayerScripts 前 20 个后代只数个数，不记录不 hook
	pcall(function()
		local ps = LocalPlayer:FindFirstChild("PlayerScripts")
		if ps then
			local n = 0
			for _, d in ipairs(ps:GetDescendants()) do
				n = n + 1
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

	Wish.anti.notes = notes
	Wish.anti.msg = "没找到本游戏自研反作弊的公开资料；没做绕过 / hook；只读记录了 " .. #notes .. " 条线索。低调措施：默认物理接管（写车速，不写位置、不瞬移、不模拟键鼠）。"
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
	local snap = { parent = false, childN = 0, health = nil, attrs = "" }
	pcall(function()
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
	local clues = { cls = className(model), methods = {}, prompt = false }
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
		-- v2.63.0：没在撞时原来每拍都无条件写 phase / idx、必要时换表；值没变就不写
		if s.phase ~= "idle" then
			s.phase = "idle"
		end
		-- v2.20.0：没在撞时每 0.2 秒都新建一张空表 → 已经是空表就接着用
		if not (s.targets and #s.targets == 0) then
			s.targets = {}
		end
		if s.idx ~= 0 then
			s.idx = 0
		end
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
	-- v2.25.0：pcall 闭包 → 固定函数 Lib.xAliveIn（出错时照旧当它还在，跟原来一样）
	local still = true
	local okAl, alNow = pcall(Lib.xAliveIn, target, Workspace)
	if okAl then
		still = alNow == true
	end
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
			-- v2.28.0：pcall 闭包 → 固定函数 Lib.xSmashDist
			local okDs, dNow = pcall(Lib.xSmashDist, target, ch)
			local d = okDs and dNow or nil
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
		-- v2.28.0：pcall 闭包 → 固定函数 Lib.xSmashAim（出错就当没算出来：dir=nil / steer=0 / d=nil）
		local okAim, dir, steer, d = pcall(Lib.xSmashAim, target, ch)
		if not okAim then
			dir, steer, d = nil, 0, nil
		end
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
			-- v2.28.0：pcall 闭包 → 固定函数 Lib.xSetIndex
			pcall(Lib.xSetIndex, Drive, "inputThrottle", 1)
			pcall(Lib.xSetIndex, Drive, "inputSteer", steer)
			if Wish.ac and Wish.ac.write then
				Wish.ac.write("撞碎:输入油门方向推")
			end
		elseif dir then
			pcall(Lib.xSmashVel, ch, dir, math.max(240, Cfg.maxSpeed))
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

ConfigApply = function(tbl)
	if type(tbl) ~= "table" then
		return
	end
	local c = tbl.cfg
	if type(c) == "table" then
		-- v2.0.1：默认方式从「输入接管」改成「物理接管」；2.0.1 之前的存档里 driveMode="input"
		-- 多半是跟着旧默认值存下来的，读回来不认，免得新默认改不动（2.0.1 之后手动选了再存就算数）
		local oldVer = type(tbl.wish) == "table" and tostring(tbl.wish.version) or ""
		local isOldCfg = (oldVer == "" or oldVer < "2.0.1")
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
						elseif key == "camDist" then
							if n >= 5 and n <= 120 then
								Cfg[key] = n
							end
						elseif key == "underDepth" then
							if n >= 6 and n <= 60 then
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
							if (v == "physics" or v == "input") and not (isOldCfg and v == "input") then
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
		-- v2.2.3：2.2.2 之前「听令减速」默认就是开的，老存档里的 listen=开 多半是旧默认值带出来的，
		-- 不是你自己想开的（开着它 CarInput.Read 钩子就一直挂着）；读老存档时按关算，要开去预装页自己开
		local oldVerP = type(tbl.wish) == "table" and tostring(tbl.wish.version) or ""
		local isOldPre = (oldVerP == "" or oldVerP < "2.2.2")
		for id, v in pairs(p) do
			local def = Pre.byId[id]
			if def and type(v) == "table" then
				local onV = v.on == true
				local userOffV = v.userOff == true
				if id == "listen" and isOldPre and onV then
					onV = false
					userOffV = true
				end
				def.wantOn = onV
				if def.detected then
					def.on = onV
					def.userOff = userOffV or nil
				end
			end
		end
	end
	-- v3.0.8：通关最快纪录跟着存档走（旧存档没有 records 就保持现状）
	local rec = tbl.records
	if type(rec) == "table" then
		local bt = tonumber(rec.bestTime)
		local ba = tonumber(rec.bestAvg)
		local rc = tonumber(rec.runCount)
		if bt and bt > 0 and bt < 86400 then
			Drive.bestTime = bt
		end
		if ba and ba > 0 and ba < 100000 then
			Drive.bestAvg = ba
		end
		if rc and rc >= 0 and rc < 1000000 then
			Drive.runCount = math.floor(rc)
		end
		-- v3.8.4：累计总用时 / 计时趟数跟着存档走（旧存档没有这两个字段就不动）
		local tt = tonumber(rec.totalTime)
		if tt and tt >= 0 and tt < 100000000000 then
			Drive.totalTime = tt
		end
		local tr = tonumber(rec.timedRuns)
		if tr and tr >= 0 and tr < 1000000 then
			Drive.timedRuns = math.floor(tr)
		end
		-- v3.8.6：最慢用时 / 时间 / 统计趟数跟着存档走（时间跟趟数都合法才恢复，坏值不覆盖现状）
		local wt = tonumber(rec.worstTime)
		local wr = tonumber(rec.worstRuns)
		local ww = tonumber(rec.worstWhen)
		if wt and wt > 0 and wt < 86400 and wr and wr >= 1 and wr < 1000000 then
			Drive.worstTime = wt
			Drive.worstRuns = math.floor(wr)
			Drive.worstWhen = (ww and ww > 0 and ww < 4000000000) and ww or nil
		end
		-- v3.1.6：历史极速也跟着存档走
		local btop = tonumber(rec.bestTop)
		if btop and btop > 0 and btop < 100000 then
			Drive.bestTop = btop
		end
		-- v3.4.1：最快纪录时间也读档恢复
		local bw = tonumber(rec.bestWhen)
		if bw and bw > 0 and bw < 4000000000 then
			Drive.bestWhen = bw
		end
		-- v3.5.8：连续破纪录趟数也读档恢复（0 合法；坏值不覆盖现状，旧存档没这个字段也不动）
		local bs = tonumber(rec.bestStreak)
		if bs and bs >= 0 and bs < 1000000 then
			Drive.bestStreak = math.floor(bs)
		end
		-- v3.8.1：历史最高连续破纪录趟数也读档恢复（0 合法；坏值不覆盖现状）
		local bsb = tonumber(rec.bestStreakBest)
		if bsb and bsb >= 0 and bsb < 1000000 then
			Drive.bestStreakBest = math.floor(bsb)
		end
		-- v3.8.2：旧存档（3.8.1 之前）只有连续破纪录 bestStreak、没有 bestStreakBest，读档时把最高连破至少补到当前连破数
		if (Drive.bestStreak or 0) > (Drive.bestStreakBest or 0) then
			Drive.bestStreakBest = Drive.bestStreak
		end
		-- v3.6.0：最快均速创造时间也读档恢复
		local baw = tonumber(rec.bestAvgWhen)
		if baw and baw > 0 and baw < 4000000000 then
			Drive.bestAvgWhen = baw
		end
		-- v3.6.2：历史极速创造时间也读档恢复
		local btw = tonumber(rec.bestTopWhen)
		if btw and btw > 0 and btw < 4000000000 then
			Drive.bestTopWhen = btw
		end
		-- v3.6.4：连续刷新最快均速趟数也读档恢复（0 合法；坏值不覆盖现状）
		local asv = tonumber(rec.avgStreak)
		if asv and asv >= 0 and asv < 1000000 then
			Drive.avgStreak = math.floor(asv)
		end
		-- v3.6.6：历史最高连续刷新最快均速趟数也读档恢复（0 合法；坏值不覆盖现状）
		local asb = tonumber(rec.avgStreakBest)
		if asb and asb >= 0 and asb < 1000000 then
			Drive.avgStreakBest = math.floor(asb)
		end
		-- v3.6.8：上一趟最高车速也读档恢复（0 合法；坏值不覆盖现状）
		local ltop = tonumber(rec.lastTop)
		if ltop and ltop >= 0 and ltop < 100000 then
			Drive.lastTop = ltop
		end
		-- v3.3.4：上一趟用时 / 上一趟均速也跟着存档走（总览和复制纪录里的「上一趟」读档后还在）
		local lt = tonumber(rec.lastTime)
		local la = tonumber(rec.lastAvg)
		if lt and lt > 0 and lt < 86400 then
			Drive.lastTime = lt
		end
		if la and la > 0 and la < 100000 then
			Drive.lastAvg = la
		end
		-- v3.1.2：最近几趟成绩也跟着存档走（只收字符串，最多留最后 5 条；旧存档没这个字段就不动）
		if type(rec.recent) == "table" then
			local list = {}
			for i = 1, #rec.recent do
				if type(rec.recent[i]) == "string" then
					list[#list + 1] = rec.recent[i]
				end
			end
			while #list > 5 do
				table.remove(list, 1)
			end
			Drive.recent = list
		end
		-- v3.5.5：读档恢复纪录后把「再点一次确认清空纪录」的计时清掉，免得刚读出来的纪录被上一次点击误清
		Drive.clearArmAt = 0
	end
end

ConfigSave = function()
	local fs = cfgHasFs()
	if not fs then
		Wish.cfg.msg = "这家执行器不支持写文件"
		return false, Wish.cfg.msg
	end
	local pre = {}
	for i = 1, #Pre.items do
		local d = Pre.items[i]
		-- v2.2.2：优先存用户自己选的开关（wantOn）；没选过才存当前 on
		local onV = d.wantOn
		if onV == nil then
			onV = d.on == true
		end
		pre[d.id] = { on = onV == true, userOff = d.userOff == true }
	end
	local payload = {
		cfg = Cfg,
		pre = pre,
		-- v3.0.8：通关最快纪录也一起存，下次注入读档恢复
		records = {
			bestTime = Drive.bestTime,
			bestAvg = Drive.bestAvg,
			runCount = Drive.runCount or 0,
			-- v3.8.4：累计总用时 / 计时趟数一起存
			totalTime = Drive.totalTime or 0,
			timedRuns = Drive.timedRuns or 0,
			-- v3.8.6：最慢用时 / 时间 / 统计趟数一起存
			worstTime = Drive.worstTime,
			worstWhen = Drive.worstWhen,
			worstRuns = Drive.worstRuns or 0,
			-- v3.1.6：历史极速一起存
			bestTop = Drive.bestTop,
			-- v3.1.2：最近几趟成绩一起存
			recent = Drive.recent or {},
			-- v3.3.4：上一趟用时 / 上一趟均速一起存
			lastTime = Drive.lastTime,
			lastAvg = Drive.lastAvg,
			-- v3.4.1：最快纪录时间一起存
			bestWhen = Drive.bestWhen,
			-- v3.5.8：连续破纪录趟数一起存
			bestStreak = Drive.bestStreak or 0,
			-- v3.8.1：历史最高连续破纪录趟数一起存
			bestStreakBest = Drive.bestStreakBest or 0,
			-- v3.6.0：最快均速创造时间一起存
			bestAvgWhen = Drive.bestAvgWhen,
			-- v3.6.2：历史极速创造时间一起存
			bestTopWhen = Drive.bestTopWhen,
			-- v3.6.4：连续刷新最快均速趟数一起存
			avgStreak = Drive.avgStreak or 0,
			-- v3.6.6：历史最高连续刷新最快均速趟数一起存
			avgStreakBest = Drive.avgStreakBest or 0,
			-- v3.6.8：上一趟最高车速一起存
			lastTop = Drive.lastTop or 0,
		},
		wish = { version = VERSION, savedAt = os.time() },
	}
	local ok, json = pcall(encodeJson, payload)
	if not ok then
		Wish.cfg.msg = "序列化失败"
		return false, Wish.cfg.msg
	end
	-- v3.8.11：有的执行器写失败是返回 false 不抛错，返回 false 也算失败（第二返回值当原因）
	local okW, resW, errW = pcall(writefile, Wish.cfg.file, json)
	if okW and resW ~= false then
		-- v3.8.12：这次保存成功，存档已经跟内存对齐，旧的清空没写回提醒可以撤了
		Drive.clearSaveWhy = ""
		Wish.cfg.savedAt = os.date("%Y-%m-%d %H:%M:%S")
		Wish.cfg.msg = "上次保存：" .. Wish.cfg.savedAt
		return true, Wish.cfg.msg
	end
	local whyW = cleanErrText((not okW and resW) or errW or resW or "写文件失败")
	Wish.cfg.msg = "保存失败：" .. whyW
	return false, Wish.cfg.msg
end

ConfigLoad = function()
	local fs = cfgHasFs()
	if not fs then
		-- v3.8.13：读档缺能力原来错写成「不支持写文件」
		Wish.cfg.msg = "这家执行器不支持读文件"
		return false, Wish.cfg.msg
	end
	local okR, raw = pcall(readfile, Wish.cfg.file)
	if not okR then
		-- v3.8.13：readfile 抛错时把真正原因写出来（权限 / 路径不对不再糊成没读到）
		Wish.cfg.msg = "读取失败：" .. cleanErrText(raw)
		return false, Wish.cfg.msg
	end
	if type(raw) ~= "string" or raw == "" then
		Wish.cfg.msg = "没读到配置文件"
		return false, Wish.cfg.msg
	end
	local okD, tbl = pcall(decodeJson, raw)
	if not okD or type(tbl) ~= "table" then
		Wish.cfg.msg = "配置文件解析不了"
		return false, Wish.cfg.msg
	end
	ConfigApply(tbl)
	-- v3.8.10：读档把纪录换成存档里的了，上一趟的自动保存状态别挂在新纪录上
	AD.autoSaveReset()
	-- v3.8.12：读档成功，内存和存档已经一致，清空没写回的旧提醒撤掉
	Drive.clearSaveWhy = ""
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

--------------------------------------------------------------------------------
-- 每 0.2 秒一圈：撞碎推进 / 自动撞碎看一眼
--------------------------------------------------------------------------------
WishTick = function()
	if STOPPED then
		return
	end

	-- v2.63.0：撞碎没在跑、状态也干净时不再每拍白调一次 SmashTick；有残留状态（running / 脏 phase / targets 为空或非空 / 非零 idx）照旧进去清
	local s = Wish.smash
	if s.running or s.phase ~= "idle" or not s.targets or #s.targets > 0 or (tonumber(s.idx) or 0) ~= 0 then
		pcall(SmashTick)
	end

	if Cfg.smashAuto and not Wish.smash.running and now() - s.lastAt >= 2 then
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
		-- v2.31.0：pcall 闭包 → 现成的固定函数 Lib.xDestroy
		local fmFolder = Wish.finishMark.folder
		if fmFolder then
			pcall(Lib.xDestroy, fmFolder)
		end
		Wish.finishMark.folder = nil
		Wish.finishMark.beam = nil
		Wish.finishMark.line = nil
		Wish.finishMark.gui = nil
		Wish.finishMark.label = nil
		Wish.finishMark.hl = nil
		Wish.finishMark.on = false
		Wish.finishMark.mTxt = nil   -- v2.18.0：标签上次写的米数也清掉，重建后第一拍一定写
		Wish.finishMark.rem = nil    -- v2.67.0：缓存的上次剩余格数也清掉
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
		pcall(FinishMarkTick)
	end

	FinishMarkTick = function()
		if STOPPED then
			return
		end
		if not Cfg.finishMark then
			-- v2.3.0：本来就关着、也没东西可拆 → 直接走（原来每 0.2 秒白走一遍销毁流程）
			if Wish.finishMark.on or Wish.finishMark.folder then
				finishMarkDestroy()
			end
			if Wish.finishMark.msg ~= "关着" then Wish.finishMark.msg = "关着" end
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
		-- v2.16.0：每 0.2 秒调两次 fmtMeters（里面是 string.format）→ 调一次两处用
		-- v2.18.0：米数没变（停着 / 没开）就不重拼、不重写标签（原来每 0.2 秒写一次 TextLabel）
		-- v2.67.0：先比剩余格数，没变连 fmtMeters 都不调；标签被销毁重建（mTxt 为 nil）照旧重算
		local fm = Wish.finishMark
		if fm.mTxt == nil or fm.rem ~= remaining then
			fm.rem = remaining
			local mTxt = fmtMeters(remaining)
			if fm.mTxt ~= mTxt then
				fm.mTxt = mTxt
				if fm.label then
					pcall(Lib.xSetText, fm.label, "终点 · 还有 " .. mTxt)
				end
				fm.msg = "标好了：离终点还有 " .. mTxt
			end
		end
	end

	--------------------------------------------------------------------------------
	-- 车头路线（黄线黄点，对象池复用）
	--------------------------------------------------------------------------------
	local SEG_STEP = 6     -- 每 6 格一段
	local DOT_EVERY = 3    -- 每 3 段（18 格）一个黄点

	local function routeLineDestroy()
		-- v2.31.0：pcall 闭包 → 现成的固定函数 Lib.xDestroy
		local rlFolder = Wish.routeLine.folder
		if rlFolder then
			pcall(Lib.xDestroy, rlFolder)
		end
		Wish.routeLine.folder = nil
		Wish.routeLine.segs = {}
		Wish.routeLine.dots = {}
		Wish.routeLine.on = false
		Wish.routeLine.redrawS = nil  -- v2.3.0：重开时一定要重画一遍
	end

	-- v2.50.0：黄线段和黄点是同一套部件属性，合成一个建部件的，两边只传名字 / 颜色 / 尺寸
	local function newRoutePart(name, color, size, alpha)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		if neonMat then
			p.Material = neonMat
		end
		p.Color = color
		if alpha then
			p.Transparency = alpha
		end
		p.Size = size
		return p
	end

	local function makeSeg()
		return newRoutePart("RouteSeg", Color3.fromRGB(255, 210, 40), Vector3.new(0.25, 0.25, 1), 0.1)
	end

	local function makeDot()
		return newRoutePart("RouteDot", Color3.fromRGB(255, 240, 120), Vector3.new(1.2, 1.2, 1.2))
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
		pcall(RouteLineTick)
	end

	RouteLineTick = function()
		if STOPPED then
			return
		end
		if not Cfg.routeLine then
			-- v2.3.0：本来就关着、也没东西可拆 → 直接走（原来每 0.2 秒白走一遍销毁 + 建两张空表）
			if Wish.routeLine.on or Wish.routeLine.folder then
				routeLineDestroy()
			end
			if Wish.routeLine.msg ~= "关着" then Wish.routeLine.msg = "关着" end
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
		-- v2.3.0：车没怎么挪（< 0.8 格）而且离上次重画不到 1.5 秒 → 不重摆（原来每 0.2 秒写 ~50 个部件）
		local rlLast = now() - (Wish.routeLine.redrawAt or 0)
		if Wish.routeLine.redrawS ~= nil and Wish.routeLine.redrawLen == Road.len
			and math.abs(s0 - Wish.routeLine.redrawS) < 0.8 and rlLast < 1.5 then
			return
		end
		Wish.routeLine.redrawAt = now()
		Wish.routeLine.redrawS = s0
		Wish.routeLine.redrawLen = Road.len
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
				pcall(Lib.xSetSeg, seg, folder, a, b, dist)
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
				pcall(Lib.xSetDot, dot, folder, pts[i])
			end
		end

		for i = segIdx + 1, #segs do
			pcall(Lib.xSetParent, segs[i], nil)
		end
		for i = dotIdx + 1, #dots do
			pcall(Lib.xSetParent, dots[i], nil)
		end

		Wish.routeLine.msg = "画着 " .. segIdx .. " 段 / " .. dotIdx .. " 个黄点"
	end
end

--------------------------------------------------------------------------------
-- part4：界面和文字
--------------------------------------------------------------------------------
local UI = {}

local C_BLUE = Color3.fromHex("#4f8cff")
local C_GREEN = Color3.fromHex("#2f9e44")
local C_RED = Color3.fromHex("#c92a2a")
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
	-- v3.0.4：本来就是字符串就直接返回，不再白调 tostring；非字符串照旧兜底
	if type(s) == "string" then
		return s
	end
	return tostring(s)
end

local function driveStateText()
	if Drive.running then
		return "在开（" .. (Cfg.driveMode == "input" and "输入接管" or "物理接管") .. "）"
	end
	return "没开"
end

-- v2.75.0：9 个界面文本构建函数原来每次 local lines = {} 新建一张表 → 共用一张缓冲表，每次开头原地清空
-- v3.5.9：和总览页的预装名单缓冲并进一张 uiScratch 表，再省 1 个顶层 local 名额
local uiScratch = { lines = {}, preNames = {} }
local function uiLines()
	local buf = uiScratch.lines
	for i = #buf, 1, -1 do
		buf[i] = nil
	end
	return buf
end

-- v3.5.5：总览页每 0.5 秒扫一遍预装项，列名字的临时表原来每次新建 → 复用一张缓冲表（v3.5.9 放进 uiScratch）
local function buildHudText()
	local lines = uiLines()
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
	-- v3.8.16 新功能：总览页显示游戏地图的当前路段 / 下一里程牌 / 下一路障，以及追兵距离和险情摘要
	local areaHudLine = AD.roadAreaText()
	if areaHudLine ~= "" then
		lines[#lines + 1] = areaHudLine
	end
	local extraHudLine = AD.roadExtraText()
	if extraHudLine ~= "" then
		lines[#lines + 1] = extraHudLine
	end
	local finaleHudLine = AD.finaleLineText()
	if finaleHudLine ~= "" then
		lines[#lines + 1] = finaleHudLine
	end
	local finaleRadioHudLine = AD.finaleRadioLineText()
	if finaleRadioHudLine ~= "" then
		lines[#lines + 1] = finaleRadioHudLine
	end
	local tunnelHudLine = AD.tunnelLineText()
	if tunnelHudLine ~= "" then
		lines[#lines + 1] = tunnelHudLine
	end
	local storyHudLine = AD.storyLineText()
	if storyHudLine ~= "" then
		lines[#lines + 1] = storyHudLine
	end
	local radioHudLine = AD.zoneRadioLineText()
	if radioHudLine ~= "" then
		lines[#lines + 1] = radioHudLine
	end
	local tipHudLine = AD.tipLineText()
	if tipHudLine ~= "" then
		lines[#lines + 1] = tipHudLine
	end
	-- v3.8.27 优化：这一拍只查一次 Runs，追兵 / 险情 / 重试共用同一个节点（false=查过但没有，不再重复查）
	local ownRunHud = AD.ownRunLookup() or false
	local runnerHudInfo = ownRunHud and AD.runnerInfo(ownRunHud) or false
	local runnerHudLine = AD.runnerLineText(runnerHudInfo)
	if runnerHudLine == "" then
		runnerHudLine = AD.runnerSoonLineText(ownRunHud)
	end
	if runnerHudLine ~= "" then
		lines[#lines + 1] = runnerHudLine
	end
	local threatHudLine = AD.threatLineText(ownRunHud)
	if threatHudLine == "" then
		threatHudLine = AD.hazardForecastLineText()
	end
	if threatHudLine ~= "" then
		lines[#lines + 1] = threatHudLine
	end
	local retryHudLine = AD.retryLineText(ownRunHud)
	if retryHudLine ~= "" then
		lines[#lines + 1] = retryHudLine
	end
	lines[#lines + 1] = "自动开车：" .. driveStateText() .. " · 自动油门：" .. (Cfg.autoGas and "开" or "关") .. " · 加力：" .. (Cfg.boost and ("开（×" .. string.format("%.1f", Cfg.boostMul) .. "）") or "关")
	-- v3.8.13 新功能：总览页也常驻显示存档警告（自动保存失败没补存 / 清空纪录没写回存档）
	local saveWarn = AD.saveWarnText()
	if saveWarn ~= "" then
		lines[#lines + 1] = "存档：" .. saveWarn
	end
	-- v3.2.0 新功能：自动开车跑着时总览页显示本趟实时用时和本趟最高速度
	if Drive.running and Drive.startedAt then
		-- v3.2.4 新功能：本趟那行再带上当前弯道限速（有算出限速才拼）
		-- v3.2.8：行尾再带当前车速（Car.speed 是数字才拼）
		-- v3.3.1：再带本趟均速（跑了多远 ÷ 已开多久，Road.startS 都在才算）
		-- v3.3.3：均速后面再带本趟已跑距离（跟均速用同一个 runDist）
		local runElapsed = now() - Drive.startedAt
		local runAvg = ""
		local runEta = ""
		if runElapsed > 0 and Road.ok and Road.s ~= nil and Drive.startS ~= nil then
			local runDist = (tonumber(Road.s) or 0) - (tonumber(Drive.startS) or 0)
			if runDist >= 0 then
				-- v3.3.5：已跑距离后面再括注全程进度（Road.len 有效才算，最多 100%）
				local pctTxt = ""
				if type(Road.len) == "number" and Road.len > 0 then
					local pct = runDist / Road.len * 100
					if pct > 100 then
						pct = 100
					end
					pctTxt = "（全程 " .. string.format("%.0f", pct) .. "%）"
				end
				-- v3.4.4：按本趟均速粗估还要多久到终点（已跑超过 1 格、还剩超过 1 格才算）
				-- v3.8.7：算法走共用 AD.runEtaInfo；跑着时再拼预计总用时 / 跟最快差距
				local eta, totalEst = AD.runEtaInfo()
				if eta then
					runEta = " · 粗估还要 " .. fmtTime(eta)
					if Drive.running then
						-- v3.8.15：预计总用时后接按这速度预计能拿的勋章
						runEta = runEta .. " · 预计总用时 " .. fmtTime(totalEst) .. AD.etaVsBestTag(totalEst) .. AD.etaMedalTag(totalEst)
					end
				end
				runAvg = " · 本趟均速 " .. string.format("%.0f", runDist / runElapsed) .. " 格/秒 · 本趟已跑 " .. string.format("%.0f", runDist) .. " 格" .. pctTxt .. runEta
			end
		end
		lines[#lines + 1] = "本趟：已开 " .. fmtTime(runElapsed) .. ((Drive.topSpeed or 0) > 0 and (" · 当前最高 " .. string.format("%.0f", Drive.topSpeed) .. " 格/秒") or "") .. ((Drive.limit or 0) > 0 and (" · 当前弯限速 " .. string.format("%.0f", Drive.limit) .. " 格/秒") or "") .. (type(Car.speed) == "number" and (" · 当前车速 " .. string.format("%.0f", Car.speed) .. " 格/秒") or "") .. runAvg .. (AD.isNewTop() and " · 新极速" or "")
	end
	lines[#lines + 1] = "速度上限：" .. (Cfg.speedCap > 0 and (string.format("%.0f 格/秒", Cfg.speedCap)) or "不限")
	lines[#lines + 1] = "车穿墙：" .. (Cfg.carNoclip and "开" or "关") .. " · 描边：" .. (Cfg.espOutline and "开" or "关") .. " · 动态追踪：" .. (Cfg.dynTrack and "开" or "关")
	-- v3.2.2 新功能：总览页显示预装功能开了几项 / 检测到几项
	local preOn, preDet = 0, 0
	local preNames = uiScratch.preNames
	for i = #preNames, 1, -1 do
		preNames[i] = nil
	end
	for i = 1, #Pre.items do
		local d = Pre.items[i]
		if d.detected == true then
			preDet = preDet + 1
			if d.on == true then
				preOn = preOn + 1
				-- v3.2.3：顺手把开着的预装项名字列出来
				preNames[#preNames + 1] = tostring(d.name or d.id or "预装项")
			end
		end
	end
	lines[#lines + 1] = "预装功能：已开 " .. tostring(preOn) .. " 项 / 检测到 " .. tostring(preDet) .. " 项" .. (#preNames > 0 and (" · 已开：" .. table.concat(preNames, "、")) or "")
	if Road.ok then
		local remain = math.max(0, Road.len - 1 - (tonumber(Road.s) or 0))
		lines[#lines + 1] = "终点：还有 " .. fmtMeters(remain)
	end
	-- v3.1.5 新功能：总览页也显示通关最快用时 / 均速 / 趟数
	-- v3.2.6：有上一趟成绩时行尾再带「 · 上一趟 分:秒」
	-- v3.2.7：上一趟后面再括注跟最快的差距（慢多少 / 平最快）
	if Drive.bestTime ~= nil then
		local lastGap = driveGapNote(Drive.lastTime, Drive.bestTime)
		-- v3.7.9：总览里 4 个纪录速度值按值缓存在 uiScratch（原来全走 fmtSpeed 四槽，加上当前车速一共 5 个值，每刷新一次互相顶掉全落空）
		local us = uiScratch
		local bestAvgTxt = ""
		if Drive.bestAvg ~= nil then
			if us.hsAvgV ~= Drive.bestAvg or not us.hsAvgS then
				us.hsAvgV, us.hsAvgS = Drive.bestAvg, fmtSpeed(Drive.bestAvg)
			end
			bestAvgTxt = " · 均速 " .. us.hsAvgS
		end
		local bestTopTxt = ""
		if Drive.bestTop ~= nil then
			if us.hsTopV ~= Drive.bestTop or not us.hsTopS then
				us.hsTopV, us.hsTopS = Drive.bestTop, fmtSpeed(Drive.bestTop)
			end
			bestTopTxt = " · 历史极速 " .. us.hsTopS
		end
		-- v3.3.6：上一趟后面再带上一趟均速
		-- v3.4.7：上一趟均速后面再括注跟最快均速的差距（均速越高越好）；v3.4.8 改用 avgGapNote
		local lastAvgTxt = ""
		if Drive.lastTime ~= nil and Drive.lastAvg ~= nil then
			if us.hsLastAvgV ~= Drive.lastAvg or not us.hsLastAvgS then
				us.hsLastAvgV, us.hsLastAvgS = Drive.lastAvg, fmtSpeed(Drive.lastAvg)
			end
			lastAvgTxt = " · 上一趟均速 " .. us.hsLastAvgS .. avgGapNote(Drive.lastAvg, Drive.bestAvg)
		end
		local lastTopTxt = ""
		if (Drive.lastTop or 0) > 0 then
			if us.hsLastTopV ~= Drive.lastTop or not us.hsLastTopS then
				us.hsLastTopV, us.hsLastTopS = Drive.lastTop, fmtSpeed(Drive.lastTop)
			end
			lastTopTxt = " · 上一趟最高 " .. us.hsLastTopS .. AD.lastTopTag()
		end
		-- v3.4.2：行尾再带最快纪录创造时间（bestWhen 有且能格式化才拼）
		local whenStr = fmtWhen(Drive.bestWhen)
		-- v3.6.3：均速 / 极速的纪录时间也带上（对应值不为空且时间能格式化才拼）
		local avgWhenStr = Drive.bestAvg ~= nil and fmtWhen(Drive.bestAvgWhen) or ""
		local topWhenStr = Drive.bestTop ~= nil and fmtWhen(Drive.bestTopWhen) or ""
		-- v3.8.14 新功能：行尾再接上一趟跟最慢用时的对比（有最慢统计且覆盖全部计时趟才拼）
		lines[#lines + 1] = "通关最快：" .. fmtTime(Drive.bestTime) .. bestAvgTxt .. bestTopTxt .. " · 已到终点 " .. tostring(Drive.runCount or 0) .. " 趟" .. (Drive.lastTime ~= nil and (" · 上一趟 " .. fmtTime(Drive.lastTime) .. lastGap) or "") .. lastAvgTxt .. (whenStr ~= "" and (" · 记录于 " .. whenStr) or "") .. ((Drive.bestStreak or 0) > 1 and (" · 连续破纪录 " .. tostring(Drive.bestStreak) .. " 趟") or "") .. (avgWhenStr ~= "" and (" · 均速于 " .. avgWhenStr) or "") .. (topWhenStr ~= "" and (" · 极速于 " .. topWhenStr) or "") .. lastTopTxt .. AD.lastVsWorstText()
	end
	-- v3.8.15 新功能：总览页显示本图勋章标准 + 上一趟拿牌情况
	local medalHudLine = AD.medalLineText()
	if medalHudLine ~= "" then
		lines[#lines + 1] = medalHudLine
	end
	-- v3.4.0：总览页单独一行显示最近几趟平均用时（用 recentAvgSecs 算）
	if Drive.recent and #Drive.recent > 0 then
		-- v3.5.4：一次 recentStats 同时拿平均用时和平均均速；行尾再标跟最快纪录差多少
		local recAvg, recSpd, recMin, recMax = recentStats(Drive.recent)
		if recAvg then
			-- v3.6.1：整段尾巴改用共用 recentTailNote
			-- v3.7.5：总览这行行尾也带上一趟跟最近平均的对比
			lines[#lines + 1] = "最近 " .. tostring(#Drive.recent) .. " 趟平均用时：" .. fmtTime(recAvg) .. recentTailNote(recAvg, recSpd, recMin, recMax, Drive.bestTime, Drive.bestAvg) .. AD.lastVsAvgText()
		end
	end
	-- v3.8.4 新功能：总览页也显示累计总用时 / 平均每趟
	-- v3.8.6：文案改走共用 AD.avgRunText / 新增最慢用时行
	do
		local allLine = AD.avgRunText()
		if allLine then
			lines[#lines + 1] = allLine
		end
		local worstLine = AD.worstRunText()
		if worstLine then
			lines[#lines + 1] = worstLine
		end
	end
	-- v3.6.7：总览页也显示历史最高连续刷新最快均速趟数（2 趟以上才有意义）
	if (Drive.avgStreakBest or 0) > 1 then
		lines[#lines + 1] = "最高连刷：连续刷新最快均速 " .. tostring(Drive.avgStreakBest) .. " 趟"
	end
	-- v3.8.1：总览页也显示历史最高连续破最快用时趟数（2 趟以上才有意义）
	if (Drive.bestStreakBest or 0) > 1 then
		lines[#lines + 1] = "最高连破：连续破最快用时 " .. tostring(Drive.bestStreakBest) .. " 趟"
	end
	if #G.missing > 0 then
		lines[#lines + 1] = "没拿到：" .. table.concat(G.missing, "；")
	end
	if Note.at > 0 then
		-- v2.76.0：now() 只有真有提醒时才需要算，原来每次刷新总览都白调一次
		local t = now()
		lines[#lines + 1] = string.format("上一次提醒（%s 前）：%s", fmtTime(t - Note.at), Note.title .. " · " .. Note.body)
	end
	-- v2.3.0：性能一行（帧率 = 心跳平均帧时的倒数；循环最慢 = TickLoop 单圈最大毫秒）
	local hbN = tonumber(Drive.hbN) or 0
	if hbN > 0 then
		local hbAvg = (tonumber(Drive.hbSum) or 0) / hbN
		local mem = 0
		-- v2.16.0：pcall 闭包 → 固定函数
		local okGC, gcKb = pcall(collectgarbage, "count")
		if okGC and type(gcKb) == "number" then
			mem = gcKb
		end
		lines[#lines + 1] = string.format("帧率：约 %.0f 帧/秒 · 最慢一帧 %.0f ms · 循环最慢 %.1f ms · Lua 内存 %.0f KB",
			hbAvg > 0 and (1 / hbAvg) or 0, (tonumber(Drive.hbMax) or 0) * 1000, tonumber(Drive.tickMaxMs) or 0, mem)
	end
	return table.concat(lines, "\n")
end

local function buildDriveText()
	local lines = uiLines()
	lines[#lines + 1] = "状态：" .. (Drive.running and ("在开，方式：" .. (DRIVE_MODES[Cfg.driveMode] or Cfg.driveMode)) or "停了")
	lines[#lines + 1] = "最高速度：设定 " .. string.format("%.0f", Cfg.maxSpeed) .. " 格/秒" .. (Drive.running and ("，眼前这个弯按 " .. string.format("%.0f", Drive.limit) .. " 格/秒跑") or "")
	-- v3.1.6 新功能：本趟最高车速 / 历史极速
	if (Drive.topSpeed or 0) > 0 or Drive.bestTop ~= nil then
		-- v3.7.3：本趟最高超过开车前历史极速时行尾标「（新极速）」
		lines[#lines + 1] = "本趟最高速度：" .. string.format("%.0f", Drive.topSpeed or 0) .. " 格/秒" .. (Drive.bestTop ~= nil and (" · 历史极速：" .. string.format("%.0f", Drive.bestTop) .. " 格/秒") or "") .. (AD.isNewTop() and "（新极速）" or "")
	end
	if Drive.running then
		lines[#lines + 1] = string.format("已经开了 %s · 跑了 %d 帧 · 扶正 %d 次 · 卡住挪车 %d 次 · reset %d 次", fmtTime(now() - Drive.startedAt), Drive.ticks, Drive.flips, Drive.nudges, Drive.resets)
	end
	-- v3.1.0 新功能：跑着的时候按这一趟平均速度粗估还要多久到终点
	-- v3.8.7：算法和文案改走共用 AD.runEtaText（加预计总用时 / 跟最快差距）
	if Drive.running then
		local etaLine = AD.runEtaText()
		if etaLine then
			lines[#lines + 1] = etaLine
		end
	end
	-- v3.0.6 新功能：到终点停稳后显示上一趟用时和最快纪录
	if Drive.lastTime ~= nil then
		-- v3.8.0：这趟没刷新最快均速时，上一趟均速后面也括注跟最快均速差多少（刷新了保持「（最快均速）」不重复括注）
		local avgTxt = ""
		if Drive.lastAvg ~= nil then
			avgTxt = " · 均速 " .. string.format("%.1f", Drive.lastAvg) .. " 格/秒"
			if Drive.avgNew then
				avgTxt = avgTxt .. "（最快均速）"
			else
				avgTxt = avgTxt .. avgGapNote(Drive.lastAvg, Drive.bestAvg)
			end
		end
		-- v3.5.9：这趟破纪录且连破 2 趟以上时行尾再带「 · 连续破纪录 N 趟」
		-- v3.6.5：这趟刷新了最快均速且连刷 2 趟以上，行尾再带「 · 连续刷新最快均速 N 趟」
		lines[#lines + 1] = "上一趟到终点：" .. fmtTime(Drive.lastTime) .. avgTxt .. (Drive.bestTime ~= nil and (" · 最快：" .. fmtTime(Drive.bestTime) .. (Drive.bestNew and "（新纪录）" or "")) or "") .. ((Drive.bestNew and (Drive.bestStreak or 0) > 1) and (" · 连续破纪录 " .. tostring(Drive.bestStreak) .. " 趟") or "") .. " · 已到终点 " .. tostring(Drive.runCount or 0) .. " 趟" .. ((Drive.avgNew and (Drive.avgStreak or 0) > 1) and (" · 连续刷新最快均速 " .. tostring(Drive.avgStreak) .. " 趟") or "") .. ((Drive.lastTop or 0) > 0 and (" · 上一趟最高 " .. fmtSpeed(Drive.lastTop) .. AD.lastTopTag()) or "") .. AD.lastVsWorstText()
		-- v3.1.5：只有 1 趟也显示「最近几趟」，不用等跑第二趟
		-- v3.3.9：行尾再带「 · 平均用时 分:秒」
		if Drive.recent and #Drive.recent > 0 then
			local recAvg, _, recMin, recMax = recentStats(Drive.recent)
			lines[#lines + 1] = "最近几趟：" .. table.concat(Drive.recent, " / ") .. (recAvg and (" · 平均用时 " .. fmtTime(recAvg)) or "") .. recentRangeNote(recMin, recMax)
		end
	end
	-- v3.8.15 新功能：自动开车页也显示本图勋章标准 + 上一趟拿牌情况
	local medalDriveLine = AD.medalLineText()
	if medalDriveLine ~= "" then
		lines[#lines + 1] = medalDriveLine
	end
	-- v3.8.4 新功能：自动开车页也显示累计总用时 / 平均每趟
	-- v3.8.6：文案改走共用 AD.avgRunText / 新增最慢用时行
	do
		local allLine = AD.avgRunText()
		if allLine then
			lines[#lines + 1] = allLine
		end
		local worstLine = AD.worstRunText()
		if worstLine then
			lines[#lines + 1] = worstLine
		end
	end
	-- v3.6.7：自动开车页也显示历史最高连续刷新最快均速趟数
	if (Drive.avgStreakBest or 0) > 1 then
		lines[#lines + 1] = "最高连刷：连续刷新最快均速 " .. tostring(Drive.avgStreakBest) .. " 趟"
	end
	-- v3.8.1：自动开车页也显示历史最高连续破最快用时趟数
	if (Drive.bestStreakBest or 0) > 1 then
		lines[#lines + 1] = "最高连破：连续破最快用时 " .. tostring(Drive.bestStreakBest) .. " 趟"
	end
	-- v3.8.12 新功能：自动保存失败没补存 / 清空纪录没写回存档时常驻提醒，不用翻诊断报告
	local saveWarn = AD.saveWarnText()
	if saveWarn ~= "" then
		lines[#lines + 1] = "存档：" .. saveWarn
	end
	lines[#lines + 1] = "最近一句：" .. orDash(Drive.lastMsg)
	if Road.ok and Road.off then
		lines[#lines + 1] = string.format("路线：%.0f / %.0f 格（%.0f%%）· 离线 %.1f 格 · 车头偏 %.0f°", Road.s, Road.len, Road.progress * 100, Road.off, math.deg(Drive.ang or 0))
	end
	-- v3.8.16 新功能：自动开车页也显示路段 / 追兵 / 险情摘要
	local areaDriveLine = AD.roadAreaText()
	if areaDriveLine ~= "" then
		lines[#lines + 1] = areaDriveLine
	end
	local extraDriveLine = AD.roadExtraText()
	if extraDriveLine ~= "" then
		lines[#lines + 1] = extraDriveLine
	end
	local finaleDriveLine = AD.finaleLineText()
	if finaleDriveLine ~= "" then
		lines[#lines + 1] = finaleDriveLine
	end
	local finaleRadioDriveLine = AD.finaleRadioLineText()
	if finaleRadioDriveLine ~= "" then
		lines[#lines + 1] = finaleRadioDriveLine
	end
	local tunnelDriveLine = AD.tunnelLineText()
	if tunnelDriveLine ~= "" then
		lines[#lines + 1] = tunnelDriveLine
	end
	local storyDriveLine = AD.storyLineText()
	if storyDriveLine ~= "" then
		lines[#lines + 1] = storyDriveLine
	end
	local radioDriveLine = AD.zoneRadioLineText()
	if radioDriveLine ~= "" then
		lines[#lines + 1] = radioDriveLine
	end
	local tipDriveLine = AD.tipLineText()
	if tipDriveLine ~= "" then
		lines[#lines + 1] = tipDriveLine
	end
	-- v3.8.27 优化：这一拍只查一次 Runs，追兵 / 险情 / 重试共用同一个节点（false=查过但没有，不再重复查）
	local ownRunDrive = AD.ownRunLookup() or false
	local runnerDriveInfo = ownRunDrive and AD.runnerInfo(ownRunDrive) or false
	local runnerDriveLine = AD.runnerLineText(runnerDriveInfo)
	if runnerDriveLine == "" then
		runnerDriveLine = AD.runnerSoonLineText(ownRunDrive)
	end
	if runnerDriveLine ~= "" then
		lines[#lines + 1] = runnerDriveLine
	end
	local threatDriveLine = AD.threatLineText(ownRunDrive)
	if threatDriveLine == "" then
		threatDriveLine = AD.hazardForecastLineText()
	end
	if threatDriveLine ~= "" then
		lines[#lines + 1] = threatDriveLine
	end
	local retryDriveLine = AD.retryLineText(ownRunDrive)
	if retryDriveLine ~= "" then
		lines[#lines + 1] = retryDriveLine
	end
	return table.concat(lines, "\n")
end

local function buildSpeedText()
	local lines = uiLines()
	lines[#lines + 1] = "当前速度：" .. (Car.has and fmtSpeed(Car.speed) or "—")
	-- v3.7.4：速度页也显示本趟最高 / 历史极速（有数据才显示；格式串缓存在 uiScratch，值没变时不重调 string.format）
	if (Drive.topSpeed or 0) > 0 or Drive.bestTop ~= nil then
		local us = uiScratch
		local tv = Drive.topSpeed or 0
		if us.spTopV ~= tv or not us.spTopS then
			us.spTopV, us.spTopS = tv, string.format("%.0f", tv)
		end
		local spTxt = "本趟最高：" .. us.spTopS .. " 格/秒"
		if Drive.bestTop ~= nil then
			if us.spBestV ~= Drive.bestTop or not us.spBestS then
				us.spBestV, us.spBestS = Drive.bestTop, string.format("%.0f", Drive.bestTop)
			end
			spTxt = spTxt .. " · 历史极速：" .. us.spBestS .. " 格/秒"
		end
		lines[#lines + 1] = spTxt .. (AD.isNewTop() and "（新极速）" or "")
	end
	if Wish.input.writeBlocked then
		lines[#lines + 1] = "油门接管：没装。CarInput.Read 的表写不进去（被游戏锁了）→ 输入接管 / 自动油门 / 听令刹车用不了，手动开车不受影响"
	else
		lines[#lines + 1] = "油门接管：" .. (G.readHooked and "已装上（CarInput.Read）" or "没装")
		if Wish.input.canon == "upper" or Wish.input.canon == "lower" then
			lines[#lines + 1] = "输入表键名：" .. (Wish.input.canon == "lower" and "小写（throttle/brake/steer/handbrake）" or "大写（Throttle/Brake/Steer/Handbrake）")
		end
	end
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
	local lines = uiLines()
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
	local lines = uiLines()
	lines[#lines + 1] = "车穿墙：" .. (Cfg.carNoclip and "开" or "关")
	lines[#lines + 1] = orDash(NoClip.msg)
	local by = NoClip.groundBy ~= "" and NoClip.groundBy or "没有"
	lines[#lines + 1] = "自动贴地：" .. by .. (NoClip.diff and string.format("（离路面目标 %.2f 格，低于 1 格才托）", NoClip.diff) or "")
	lines[#lines + 1] = "人不下车也能用，改的是车身上的零件。"
	return table.concat(lines, "\n")
end

local function buildWishDriveText()
	local lines = uiLines()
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
	local lines = uiLines()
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
	local lines = uiLines()
	lines[#lines + 1] = "去雾提亮：" .. (Cfg.noFog and "开" or "关") .. " · 重写 " .. tostring(Fog.rewrites or 0) .. " 次 · 被改回 " .. tostring(Fog.restores or 0) .. " 次"
		.. " · 渲染步 " .. tostring(Fog.renderRewrites or 0) .. " 次 · 心跳 " .. tostring(Fog.hbRewrites or 0) .. " 次"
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
	local lines = uiLines()
	lines[#lines + 1] = "—— 模块 ——"
	for i = 1, #Diag.modules do
		local m = Diag.modules[i]
		-- v3.0.3：备注是字符串就直用；非字符串才 tostring 兜底
		local note = (m.note ~= "" and ("  ※ " .. ((type(m.note) == "string" and m.note or tostring(m.note)):sub(1, 60))) or "")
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
		-- v3.1.3：Car.tune 还是同一张表就直接用上次排好的键表，不再每 0.5 秒 pairs + table.sort 一遍
		local tuneKeys = Car.tuneKeysBuf
		if not tuneKeys then
			tuneKeys = {}
			Car.tuneKeysBuf = tuneKeys
		end
		if Car.tuneKeysSrc ~= Car.tune then
			Car.tuneKeysSrc = Car.tune
			keysOf(Car.tune, tuneKeys)
		end
		lines[#lines + 1] = "Tune 的几块：" .. table.concat(tuneKeys, "、")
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
		-- v3.0.3：名字 / 依据 / 方法本来就是字符串，直接比直接用；非字符串才 tostring 兜底
		local rawName = def.name or def.desc or def.id or "预装项"
		local pname = type(rawName) == "string" and rawName or tostring(rawName)
		local rawWhy = def.why or def.lastWhy or ""
		local why = type(rawWhy) == "string" and rawWhy or tostring(rawWhy)
		if def.detected == true then
			lines[#lines + 1] = "有 " .. pname .. " —— 依据：" .. why
		else
			local rawMethod = def.method or "没写"
			local pmethod = type(rawMethod) == "string" and rawMethod or tostring(rawMethod)
			lines[#lines + 1] = "无 " .. pname .. " —— 方法：" .. pmethod .. " · 现在：" .. (why ~= "" and why or "还没检测到")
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
	-- v2.2.4：看一眼游戏自带的「气体 双击以自动」开着没（开着时屏幕上有「气体 … 0.99」）
	if type(Lib) == "table" and type(Lib.gameGasAutoOn) == "function" then
		local okG, gOn = pcall(Lib.gameGasAutoOn)
		lines[#lines + 1] = "游戏气体自动（双击气体=自动油门）：" .. ((okG and gOn == true) and "开着（屏幕上有「气体 … 0.99」，双击气体按钮关掉）" or "没看到")
	end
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
		Desc = "半秒刷一次。",
	})
	UI.hud = sec:Paragraph({
		Title = "状态",
		Desc = "正在读…",
	})

	local sec2 = tab:Section({
		Title = "常用",
		Desc = "「一键开启自动航行」= 自动开车 + 自动油门 + 过弯收油 + 卡住挪车 + 车头黄线 + 终点高亮 + 到终点自动停。转圈、飞天在「花活」页；穿墙、去雾、标记在「画面防护」页。",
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

	tab:Section({
		Title = "配置",
		Desc = "把开关和滑条存到本地，下次进游戏读回来。读回来的「正在跑」的开关一律关着（自动开车、油门、去雾、穿墙等）。",
	})
	local function reapplies()
		pcall(FinishMarkApply, Cfg.finishMark)
		pcall(RouteLineApply, Cfg.routeLine)
	end

	tab:Button({
		Title = "保存配置",
		Icon = "solar:save-bold",
		Justify = "Center",
		Callback = function()
			local ok, msg = AD.manualSaveConfig()
			SyncUI()
			notify(ok and "保存好了" or "没保存成", msg, ok and "solar:save-bold" or "solar:danger-triangle-bold", 3)
		end,
	})
	tab:Space()
	tab:Button({
		Title = "读取配置",
		Icon = "solar:folder-open-bold",
		Justify = "Center",
		Callback = function()
			local ran, a, b = pcall(ConfigLoad)
			local ok, msg = ran and a, b
			if not ran then
				ok, msg = false, a or "调用失败"
			end
			SyncUI()
			reapplies()
			notify(ok and "读回来了" or "没读成", msg, ok and "solar:folder-open-bold" or "solar:danger-triangle-bold", 3)
		end,
	})
	tab:Space()
	tab:Button({
		Title = "恢复默认",
		Icon = "solar:restart-bold",
		Justify = "Center",
		Callback = function()
			local ran, a, b = pcall(ConfigReset)
			local ok, msg = ran and a, b
			if not ran then
				ok, msg = false, a or "调用失败"
			end
			SyncUI()
			reapplies()
			notify(ok and "已恢复默认" or "没恢复成", msg, ok and "solar:restart-bold" or "solar:danger-triangle-bold", 3)
		end,
	})
	UI.wishCfg = tab:Paragraph({
		Title = "配置读写",
		Desc = "还没读。",
	})
end

--============================== 开车 ===============================
do
	local tab = Window:Tab({
		Title = "开车",
		Icon = "solar:route-bold",
		IconColor = C_GREEN,
		IconShape = "Square",
		Border = true,
	})

	local sec = tab:Section({
		Title = "自动开车",
		Desc = "默认物理接管（直接写车速和方向）；输入接管在下拉里换。",
	})
	UI.tgAuto = sec:Toggle({
		Title = "自动开车",
		Desc = "沿路线自己开。没坐在驾驶座打不开",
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
	local modeNames = { DRIVE_MODES.physics, DRIVE_MODES.input }
	sec:Dropdown({
		Title = "开车方式",
		Desc = "开着的时候换也行，下一帧就按新的来",
		Values = modeNames,
		Value = DRIVE_MODES[Cfg.driveMode] or DRIVE_MODES.physics,
		Callback = function(v)
			local name = type(v) == "table" and v.Title or v
			Cfg.driveMode = DRIVE_MODE_BY_NAME[name] or Cfg.driveMode
			Drive.lastMsg = "换了方式：" .. tostring(DRIVE_MODES[Cfg.driveMode])
		end,
	})
	sec:Slider({
		Title = "最高速度（格/秒）",
		Desc = "直道最多跑这么快（80–1000）。弯里按曲率再往下降",
		Step = 5,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 80, Max = 1000, Default = 300 },
		Callback = function(v)
			Cfg.maxSpeed = tonumber(v) or 300
		end,
	})
	sec:Toggle({
		Title = "过弯收油",
		Desc = "看前方 16–300 格弯不弯，按曲率算这个弯能过多少",
		Value = true,
		Callback = function(v)
			Cfg.cornerBrake = v == true
		end,
	})
	UI.slCornerMax = sec:Slider({
		Title = "弯道最高速度（格/秒）",
		Desc = "弯里再封一个顶（60–400）",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 60, Max = 400, Default = 200 },
		Callback = function(v)
			Cfg.cornerMax = tonumber(v) or 200
		end,
	})
	sec:Toggle({
		Title = "卡住自己想办法",
		Desc = "卡住就摆正推一把，推 5 次还不行 reset（输入接管直接 reset）",
		Value = true,
		Callback = function(v)
			Cfg.stuckFix = v == true
		end,
	})
	UI.tgDrift = sec:Toggle({
		Title = "过弯漂移（用游戏自带漂移）",
		Desc = "入弯横着滑。输入接管靠游戏漂移，物理接管放大转角、放松横向抓地",
		Value = Cfg.drift,
		Callback = function(v)
			Cfg.drift = v == true
		end,
	})
	UI.tgStealth = sec:Toggle({
		Title = "低调行驶（压限速）",
		Desc = "自动开车目标速度压到下面这条线",
		Value = Cfg.stealth,
		Callback = function(v)
			Cfg.stealth = v == true
		end,
	})
	UI.slStealthSpeed = sec:Slider({
		Title = "低调速度（格/秒）",
		Desc = "低调模式下的车速上限",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 60, Max = 300, Default = 120 },
		Callback = function(v)
			Cfg.stealthSpeed = tonumber(v) or 120
		end,
	})
	UI.tgStopAtEnd = sec:Toggle({
		Title = "到终点自动停",
		Desc = "跑到头就停，停稳后 reset 一次车位置，下一局自动再开",
		Value = Cfg.stopAtEnd,
		Callback = function(v)
			Cfg.stopAtEnd = v == true
		end,
	})
	-- v3.1.7 新功能：复制通关纪录按钮
	sec:Button({
		Title = "复制通关纪录",
		Desc = "把最快用时 / 最快均速 / 历史极速 / 最近几趟贴到剪贴板",
		Icon = "solar:copy-bold",
		Justify = "Center",
		Color = C_BLUE,
		Callback = function()
			local txt = DriveRecordsText()
			local ok = false
			if type(setclipboard) == "function" then
				ok = pcall(setclipboard, txt)
			end
			notify(ok and "复制好了" or "复制失败", ok and "通关纪录进剪贴板了，可以直接发给别人。" or "这个执行器不让写剪贴板。", ok and "solar:copy-bold" or "solar:danger-triangle-bold", 3)
		end,
	})
	-- v3.0.9 新功能：清空通关纪录按钮
	sec:Button({
		Title = "清空通关纪录",
		Desc = "清掉最快用时 / 最快均速 / 历史极速 / 到终点趟数 / 最近几趟",
		Icon = "solar:trash-bin-trash-bold",
		Justify = "Center",
		Color = C_BLUE,
		Callback = function()
			-- v3.4.6：第一次点先问一次，6 秒内再点一次才清
			-- v3.8.11：内存清了但存档没写回去时，单独弹「清了，但存档没写回」提醒
			local ok, msg, ask, saveOK = DriveClearRecordsAsk()
			if ask then
				notify("再点一次确认清空", msg, "solar:info-circle-bold", 3)
			elseif msg == "本来就没有通关纪录" then
				notify("没纪录可清", msg, "solar:info-circle-bold", 3)
			elseif saveOK == false then
				notify("清了，但存档没写回", msg, "solar:danger-triangle-bold", 5)
			else
				notify(ok and "清好了" or "没清成", msg, ok and "solar:trash-bin-trash-bold" or "solar:danger-triangle-bold", 3)
			end
		end,
	})

	tab:Space()

	local secNc = tab:Section({
		Title = "车穿墙",
		Desc = "改的是本机碰撞：车身零件关碰撞，车沉下去才轻托一下；开着时自动开车不再往旁边躲。",
	})
	UI.tgCarNoclip = secNc:Toggle({
		Title = "车穿墙（车无碰撞）",
		Desc = "车壳子和零件的 CanCollide 全关，能穿过别的东西",
		Value = false,
		Callback = function(v)
			Cfg.carNoclip = v == true
			pcall(CarNoClipApply, Cfg.carNoclip)
		end,
	})
	UI.carClip = secNc:Paragraph({
		Title = "车穿墙状态",
		Desc = "还没读。",
	})

	tab:Space()

	local sec2 = tab:Section({
		Title = "现在开到哪了",
	})
	UI.drive = sec2:Paragraph({
		Title = "进度",
		Desc = "还没开。",
	})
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

	tab:Space()

	local secT = tab:Section({
		Title = "车速和调校",
		Desc = "自动开车 / 自动油门时用。速度上限只拦自动开车、自动油门，手动开不受它管。",
	})
	UI.tgGas = secT:Toggle({
		Title = "自动油门",
		Desc = "没踩刹车就一直油门，方向还是你自己打",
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
	UI.slCap = secT:Slider({
		Title = "速度上限（格/秒）",
		Desc = "0 是不限。超了就压回这条线（只拦自动开车 / 自动油门）",
		Step = 5,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 0, Max = 500, Default = 0 },
		Callback = function(v)
			Cfg.speedCap = tonumber(v) or 0
		end,
	})
	UI.tgBoost = secT:Toggle({
		Title = "引擎加力",
		Desc = "把引擎推力乘以下面的倍数；关掉 / 急停换回原 Tune",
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
	secT:Slider({
		Title = "加力倍数",
		Desc = "Engine.Force 乘几倍（1.5 = 1.5 倍）；改完开着会立刻重套",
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
	UI.tgTune = secT:Toggle({
		Title = "五维调校",
		Desc = "按下面五个倍数改 CarTune：动力 / 极速 / 抓地 / 刹车 / 转向；关掉 / 急停换回原 Tune",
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
	secT:Dropdown({
		Title = "预设",
		Desc = "选一个先把五个滑条填上；填完还能自己拖",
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
	end
	tuneSlider("Power", "动力（Engine.Force 倍率）", "1–10", 1, 10, 1, 0.05)
	tuneSlider("Top", "极速（Drag.Air 除数）", "1–5；Drag.Air 按 动力÷极速² 变", 1, 5, 1, 0.05)
	tuneSlider("Grip", "抓地（Tyres 侧向 / 纵向倍率）", "0.8–6", 0.8, 6, 1, 0.05)
	tuneSlider("Brakes", "刹车（Brakes.Force 倍率）", "1–10", 1, 10, 1, 0.1)
	tuneSlider("Steer", "转向（Steering.Rate / ReturnRate 倍率）", "0.8–5", 0.8, 5, 1, 0.05)

	UI.speed = secT:Paragraph({
		Title = "车速状态",
		Desc = "还没读。",
	})
end

--============================== 花活 ===============================
do
	local tab = Window:Tab({
		Title = "花活",
		Icon = "solar:star-fall-bold",
		IconColor = C_VIOLET,
		IconShape = "Square",
		Border = true,
	})

	local sec = tab:Section({
		Title = "车身和飞天",
		Desc = "都是本脚本自己做的，只改本机。",
	})
	UI.tgSpin = sec:Toggle({
		Title = "边跑边转",
		Desc = "整辆车绕着转（自动开车 + 物理接管时生效）",
		Value = Cfg.spin,
		Callback = function(v)
			Cfg.spin = v == true
		end,
	})
	UI.slSpinSpeed = sec:Slider({
		Title = "转圈速度（度/秒）",
		Desc = "360 就是一圈（90–1440）",
		Step = 30,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 90, Max = 1440, Default = 360 },
		Callback = function(v)
			Cfg.spinSpeed = tonumber(v) or 360
		end,
	})
	UI.tgSpinBack = sec:Toggle({
		Title = "车头朝后",
		Desc = "车头朝车尾方向开（同样物理接管时生效）",
		Value = Cfg.spinBack,
		Callback = function(v)
			Cfg.spinBack = v == true
		end,
	})
	UI.tgUnderRoad = sec:Toggle({
		Title = "路底行驶（钻到路底下开）",
		Desc = "整辆车翻 180° 压到路面下面开，怪和路障都在头顶上；自动开车 + 物理接管时生效",
		Value = Cfg.underRoad,
		Callback = function(v)
			Cfg.underRoad = v == true
		end,
	})
	UI.slUnderDepth = sec:Slider({
		Title = "路底深度（格）",
		Desc = "车放到路面以下多少格（6–60）",
		Step = 1,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 6, Max = 60, Default = 12 },
		Callback = function(v)
			Cfg.underDepth = tonumber(v) or 12
		end,
	})
	UI.tgFlyAuto = sec:Toggle({
		Title = "飞天自动航行",
		Desc = "抬到固定高度沿路飞，落地再自己开",
		Value = Cfg.flyAuto,
		Callback = function(v)
			Cfg.flyAuto = v == true
		end,
	})
	UI.tgFlyLine = sec:Toggle({
		Title = "飞天直线飞向终点",
		Desc = "开：直着朝终点飞；关：按路线飞",
		Value = Cfg.flyLine,
		Callback = function(v)
			Cfg.flyLine = v == true
		end,
	})
	UI.slFlyHeight = sec:Slider({
		Title = "飞天高度（格）",
		Desc = "离路面多少格高",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 20, Max = 600, Default = 80 },
		Callback = function(v)
			Cfg.flyHeight = tonumber(v) or 80
		end,
	})

	tab:Space()

	local sec2 = tab:Section({ Title = "最后一段" })
	UI.tgAutoFinish = sec2:Toggle({
		Title = "自动冲线",
		Desc = "离终点够近就按路网高速滑过线（只写车速和角速度）",
		Value = Cfg.autoFinish,
		Callback = function(v)
			Cfg.autoFinish = v == true
		end,
	})
	UI.slFinishDist = sec2:Slider({
		Title = "冲线距离（米）",
		Desc = "离终点还剩多少米开始冲（10–500）",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 10, Max = 500, Default = 80 },
		Callback = function(v)
			Cfg.finishDistM = tonumber(v) or 80
		end,
	})
	UI.slFinishSpeed = sec2:Slider({
		Title = "冲线速度（格/秒）",
		Desc = "冲线滑行按多少格/秒跑（100–260）",
		Step = 5,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 100, Max = 260, Default = 215 },
		Callback = function(v)
			Cfg.finishSpeed = tonumber(v) or 215
		end,
	})
	UI.tgTimedRun = sec2:Toggle({
		Title = "定时通关",
		Desc = "按目标时间到终点：匀速，或提前到终点前等时间",
		Value = Cfg.timedRun,
		Callback = function(v)
			Cfg.timedRun = v == true
		end,
	})
	UI.slTimedTarget = sec2:Slider({
		Title = "目标通关时间（秒）",
		Desc = "想让记录显示多少秒（30–900）",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 30, Max = 900, Default = 180 },
		Callback = function(v)
			Cfg.timedTarget = tonumber(v) or 180
		end,
	})
	UI.tgTimedWait = sec2:Toggle({
		Title = "提前到终点前等",
		Desc = "开：先冲到终点前停下，等时间快到了再冲线；关：全程匀速",
		Value = Cfg.timedMode == "wait",
		Callback = function(v)
			Cfg.timedMode = v == true and "wait" or "uniform"
		end,
	})
	UI.slTimedHold = sec2:Slider({
		Title = "终点前等待距离（格）",
		Desc = "终点前多少格停下等（5–60）",
		Step = 5,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 5, Max = 60, Default = 12 },
		Callback = function(v)
			Cfg.timedHold = tonumber(v) or 12
		end,
	})

	tab:Space()

	local sec3 = tab:Section({
		Title = "撞碎",
		Desc = "全图扫障碍，试游戏自带碰撞接口和正撞；不挪车、不瞬移，成不成看游戏反馈。",
	})
	UI.tgSmashAuto = sec3:Toggle({
		Title = "自动撞碎（路上遇到就撞）",
		Desc = "路上遇到范围内的障碍就自动去撞",
		Value = Cfg.smashAuto,
		Callback = function(v)
			Cfg.smashAuto = v == true
		end,
	})
	UI.slSmashRange = sec3:Slider({
		Title = "撞碎范围（格）",
		Desc = "多远以内的障碍才试（60–600）",
		Step = 10,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 60, Max = 600, Default = 300 },
		Callback = function(v)
			Cfg.smashRange = tonumber(v) or 300
		end,
	})
	sec3:Button({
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
	UI.wish = sec3:Paragraph({
		Title = "撞碎状态",
		Desc = "还没读。",
	})
	UI.wishDrive = sec3:Paragraph({
		Title = "转圈 / 飞天 / 路线 / 终点",
		Desc = "还没读。",
	})
end

--============================== 画面防护 ===============================
do
	local tab = Window:Tab({
		Title = "画面防护",
		Icon = "solar:ghost-bold",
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
		Desc = "FogEnd 拉到一百万、调亮环境光、大气雾压 0、加提亮滤镜；被游戏改回就一直抢写",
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
	UI.misc = sec:Paragraph({
		Title = "画面状态",
		Desc = "还没读。",
	})

	tab:Space()

	local secCam = tab:Section({
		Title = "第三人称相机",
		Desc = "相机放到车后面跟着看。不锁视角：手指在屏幕上划就能绕着车转视角，不划自动跟在车后；关掉重开回正。",
	})
	UI.tgCamThird = secCam:Toggle({
		Title = "启用第三人称",
		Desc = "相机放到车后面来，跟着车看；手指划屏幕能转视角",
		Value = Cfg.camThird,
		Callback = function(v)
			Cfg.camThird = v == true
			pcall(Cam.apply)
		end,
	})
	UI.slCamDist = secCam:Slider({
		Title = "相机距离（格）",
		Desc = "相机离车多远（5–120）",
		Step = 1,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 5, Max = 120, Default = 30 },
		Callback = function(v)
			Cfg.camDist = tonumber(v) or 30
		end,
	})
	UI.tgCamClip = secCam:Toggle({
		Title = "相机穿墙",
		Desc = "开：相机能穿墙；关：撞墙就拉到墙前面",
		Value = Cfg.camClip,
		Callback = function(v)
			Cfg.camClip = v == true
		end,
	})

	tab:Space()

	tab:Section({
		Title = "路线和显示",
		Desc = "车头黄线、终点高亮、左下角进度窗，都是自己屏幕上的显示。",
	})
	UI.tgRouteLine = sec:Toggle({
		Title = "车头路线黄线",
		Desc = "车头前画黄条和黄点，表示要走的路线",
		Value = Cfg.routeLine,
		Callback = function(v)
			Cfg.routeLine = v == true
			pcall(RouteLineApply, Cfg.routeLine)
		end,
	})
	UI.slRouteLineDist = sec:Slider({
		Title = "路线长度（格）",
		Desc = "往前画多少格（60–1200）",
		Step = 20,
		IsTooltip = true,
		Width = 150,
		Value = { Min = 60, Max = 1200, Default = 200 },
		Callback = function(v)
			Cfg.routeLineDist = tonumber(v) or 200
		end,
	})
	UI.tgFinishMark = sec:Toggle({
		Title = "终点高亮",
		Desc = "终点立柱子 + 横线，写着还有多少米",
		Value = Cfg.finishMark,
		Callback = function(v)
			Cfg.finishMark = v == true
			pcall(FinishMarkApply, Cfg.finishMark)
		end,
	})
	UI.tgHudProg = sec:Toggle({
		Title = "左下角进度悬浮窗",
		Desc = "左下角一个小框显示状态、进度、速度",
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

	local sec2 = tab:Section({
		Title = "怪和路障",
		Desc = "名字牌是 Highlight + BillboardGui，隔墙也看得到。只认会互动的怪：Runner / Knocker / Intruder / Crawler / Listener / MusicBox。",
	})
	UI.tgEspM = sec2:Toggle({
		Title = "给怪贴名字牌",
		Desc = "红框 + 半透明名字和距离",
		Value = true,
		Callback = function(v)
			Cfg.espMonster = v == true
			TickScan(true)
		end,
	})
	UI.tgEspH = sec2:Toggle({
		Title = "给路障贴标记",
		Desc = "黄框 + 半透明名字和距离",
		Value = true,
		Callback = function(v)
			Cfg.espHazard = v == true
			TickScan(true)
		end,
	})
	UI.tgOutline = sec2:Toggle({
		Title = "怪物描边",
		Desc = "名字牌外面描一圈同色轮廓",
		Value = Cfg.espOutline,
		Callback = function(v)
			Cfg.espOutline = v == true
			if EspRefreshOutline then
				pcall(EspRefreshOutline)
			end
		end,
	})
	UI.tgDyn = sec2:Toggle({
		Title = "动态追踪（猜）",
		Desc = "名字对不上、但会动的当疑似怪（猜的，默认关）",
		Value = Cfg.dynTrack,
		Callback = function(v)
			Cfg.dynTrack = v == true
			TickScan(true)
		end,
	})
	UI.esp = sec2:Paragraph({
		Title = "怪和路障",
		Desc = "还没扫。",
	})

	tab:Space()

	local sec4 = tab:Section({
		Title = "急停键",
		Desc = "按一下等于点「全部停下」：所有开关关掉，车还给你。",
	})
	sec4:Dropdown({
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
		Desc = "模块、路网、Tune、扫到的名字、预装检测、远程。对不上时先来这儿看。",
	})
	UI.diag = sec:Paragraph({
		Title = "探测结果",
		Desc = "还没探测。",
	})
	sec:Button({
		Title = "重新探测",
		Icon = "solar:restart-bold",
		Justify = "Center",
		Callback = function()
			probeAll()
			pcall(BuildPreUI)
			UI.safeRefresh(UI.diag, "lastDiag", buildDiagText)
			local base = (#G.missing == 0) and "五个模块都拿到了，路网也读到了" or ("少了：" .. table.concat(G.missing, "；"))
			notify("探完了", base .. "。预装功能检测到 " .. preDetectedCount() .. " 项。", "solar:restart-bold", 4)
		end,
	})
	sec:Button({
		Title = "复制完整诊断报告到剪贴板",
		Icon = "solar:copy-bold",
		Justify = "Center",
		Color = C_BLUE,
		Callback = function()
			probeAll()
			local text = BuildReport()
			if copyText(text) then
				notify("复制好了", "整份报告进剪贴板了，发回来就能照着查。", "solar:copy-bold", 4)
			else
				notify("复制失败", "这个执行器不让写剪贴板。", "solar:danger-triangle-bold", 3)
			end
		end,
	})

	tab:Space()

	tab:Paragraph({
		Title = "不要停止助手 v" .. VERSION,
		Desc = "给《不要停止。》（Do Not Stop.）做的客户端辅助。PlaceId 白名单：116779912472448 / 107530102033104 · UniverseId 10772946647 · 执行器 " .. executorName(),
	})
	tab:Paragraph({
		Title = "几条实话",
		Desc = "只改本机：输入、车速、画面、车身碰撞、Tune 的一份拷贝。被抓、Credits（CR）、排名、结算都是服务器说了算，脚本改不了。官方简介没写反作弊，但 Roblox 规则写明第三方外挂属于违规，可能被临时中止甚至永久封号——别拿大号试。撞碎、漂移、飞天、穿墙没在真机验证过。",
	})
	tab:Paragraph({
		Title = "来源",
		Desc = "自动开车的底子：ScriptBlox 上 KeDa8 的 Open source auto drive。五维调校 / 自动冲线 / 预装属性协议：GitHub myheisenberg/Do-Not-Stop。换地图自动重读路网：GitCode love4yr6/stupidnigga。界面：WindUI v1.6.66（MIT）。",
	})
end

--------------------------------------------------------------------------------
-- v3.2.1 新功能：一键关掉全部预装功能（和急停里的预装项关闭同一套 PreStopAll，再把界面开关摆回关）
PreAllOff = function()
	local n = 0
	for i = 1, #Pre.items do
		local d = Pre.items[i]
		if d.on == true or d.wantOn == true then
			n = n + 1
		end
	end
	if PreStopAll then
		pcall(PreStopAll)
	end
	for i = 1, #Pre.items do
		local d = Pre.items[i]
		local u = Pre.ui and Pre.ui[d.id]
		if u and u.toggle then
			setToggle(u.toggle, false)
		end
	end
	if n > 0 then
		return true, "已关闭 " .. n .. " 项预装功能"
	end
	return true, "预装功能本来就全是关的"
end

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
			Desc = "预装功能先写进脚本，进游戏检测到能用才显示。检测结果和方法去「诊断」页看。默认都是关的（v2.2.2 起「听令减速」也改成默认关了），要哪个自己开；开了关掉都会被记住。",
		})
		-- v3.2.1 新功能：一键全关按钮
		Pre.tab:Button({
			Title = "全部关闭预装功能",
			Desc = "把已经开着的预装功能全部关掉（和急停里的预装项关闭一样）",
			Icon = "solar:power-bold",
			Justify = "Center",
			Color = C_BLUE,
			Callback = function()
				local ok, msg = PreAllOff()
				notify(ok and "关好了" or "没关成", msg, "solar:power-bold", 3)
			end,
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
					def.wantOn = on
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
	setToggle(UI.tgSpinBack, Cfg.spinBack)
	setToggle(UI.tgCamThird, Cfg.camThird)
	setToggle(UI.tgCamClip, Cfg.camClip)
	setToggle(UI.tgUnderRoad, Cfg.underRoad)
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
	setSlider(UI.slCamDist, Cfg.camDist)
	setSlider(UI.slUnderDepth, Cfg.underDepth)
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
		-- v2.16.0：原来每次刷新新建 pcall 闭包 → 固定函数
		pcall(Lib.xSetDesc, el, text)
	end
end

UI.safeRefresh = function(el, key, builder)
	-- v2.16.0：原来外层再包一个 pcall 闭包 → 直接 pcall(builder)，出错照旧记「刷新界面:<key>」
	local ok, text = pcall(builder)
	if ok then
		refresh(el, key, text)
		return
	end
	if Diag and Diag.err then
		Diag.err("刷新界面:" .. tostring(key), text)
	end
end

-- v2.17.0：界面刷新循环体原来是每 0.5 秒现建一个 pcall 闭包 → 提到固定函数（n 当参数传）
UI.step = function(n)
				if Pre.version ~= UI.preVersion then
					UI.preVersion = Pre.version
					-- v2.29.0：返回值原来没接（预装界面重建失败看不到）→ 记「预装界面」
					local okBp, errBp = pcall(BuildPreUI)
					Lib.xStepErr("预装界面", okBp, errBp)
				end
				-- v2.3.0：分档刷新（每 0.5 秒醒一次）
				--   每拍：总览、车速（开车时看得最多的两块）
				--   每 2 拍（1 秒）：开车 / 标记 / 穿墙 / 花活 / 花活设置
				--   每 4 拍（2 秒）：诊断（最长的一份） + 预装状态字
				UI.safeRefresh(UI.hud, "lastHud", buildHudText)
				UI.safeRefresh(UI.speed, "lastSpeed", buildSpeedText)
				if n % 2 == 0 then
					UI.safeRefresh(UI.drive, "lastDrive", buildDriveText)
					UI.safeRefresh(UI.esp, "lastEsp", buildEspText)
					UI.safeRefresh(UI.carClip, "lastCarClip", buildCarClipText)
					UI.safeRefresh(UI.misc, "lastMisc", buildMiscText)
					UI.safeRefresh(UI.wishDrive, "lastWishDrive", buildWishDriveText)
					UI.safeRefresh(UI.wish, "lastWish", buildWishText)
					UI.safeRefresh(UI.wishCfg, "lastWishCfg", buildWishCfgText)
				end
				if n % 4 == 0 then
					UI.safeRefresh(UI.diag, "lastDiag", buildDiagText)
					for id, refs in pairs(Pre.ui) do
						local def = Pre.byId[id]
						if def and refs.para and type(def.status) == "function" then
							-- v2.17.0：pcall 闭包 → pcall(def.status) + pcall(Lib.xSetDesc, …)
							local okSt, st = pcall(def.status)
							if okSt then
								-- v2.72.0：预装状态字每 2 秒无条件重写 → 内容没变就不调 xSetDesc
								local stNow = st or ""
								if refs.lastStat ~= stNow then
									refs.lastStat = stNow
									pcall(Lib.xSetDesc, refs.para, stNow)
								end
							end
						end
					end
				end
end

local function uiLoop()
	local n = 0
	while not STOPPED do
		task.wait(0.5)
		n = n + 1
		if not STOPPED then
			local okUI, errUI = pcall(UI.step, n)
			-- v2.4.0：界面刷新出错也不再悄悄吞掉
			if not okUI and Diag and Diag.err then
				Diag.err("界面刷新", errUI)
			end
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
		pcall(Lib.xDisconnect, SIGNALS[i])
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
pcall(probeAll)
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
	notify("不要停止助手 " .. VERSION, "模块和路网都拿到了。开车在「开车」页，花活在「花活」页，标记 / 穿墙 / 去雾在「画面防护」页；预装功能检测到 " .. preCount .. " 项。", "car-front", 5)
end

print("[不要停止助手] 已启动，版本 " .. VERSION .. "，PlaceId " .. tostring(game.PlaceId))
