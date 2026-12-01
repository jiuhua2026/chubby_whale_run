extends Node
## GameConfig —— 全局可调参数，单一事实来源。
##
## 为什么输入映射写在这里而不是 project.godot：
##   手写 project.godot 的 InputEvent 序列化格式极易出错，
##   用 InputMap 代码注册既稳又能随代码版本管理。
##
## 调参建议顺序（从影响最大的往下）：
##   1. jump_velocity + gravity       —— 跳跃高度和滞空时间，决定一切
##   2. fall_gravity_mult             —— 下落加速度倍率，影响"坠手感"
##   3. run_speed_start / 加速曲线    —— 决定反应窗口宽度
##   4. coyote_time / jump_buffer     —— 手感三件套，先给足再往回收
##   5. 追逐与减速参数                —— 最后调，因为它依赖上面全部

# ---------------------------------------------------------------- 网格
## 逻辑图块尺寸。角色归一化后高约 130px，缩到约 110px（≈1.7 格）以保证平台可读性。
const TILE := 64
## 角色视觉缩放（精灵已按 1.0 归一化切好，这里只做整体缩放）
const CHARACTER_SCALE := 0.85

# ---------------------------------------------------------------- 玩家 · 水平速度
## 起步速度（px/s）
const run_speed_start := 470.0
## 距离每推进 1px 提升的速度（还有上限）
const run_speed_gain := 0.010
## 速度提升上限。
##
## ⚠ **2026-09-26 晚：250 → 185（满速 720 → 655）。**
##   原因见 run_cycle_px_default 的长注释：8 帧素材要恢复旧素材的步频（5 步/s），
##   动画必须走 20fps，而 20fps 档只能容忍 1.43 倍的速度区间，
##   470→720 的 1.53 倍装不下 ⇒ 必须把上限压到 656.25（20↔30 分界）以内。
##   代价：「越跑越快」从 +53% 减到 +39%，换回正确的步频。
const run_speed_bonus_max := 185.0
## 正常状态下的加速度（恢复到目标速度）
const accel_normal := 420.0

# ---------------------------------------------------------------- 玩家 · 跳跃
## 起跳初速度（负值向上）。apex = v^2 / (2g) = 760^2/4200 ≈ 137px ≈ 2.15 格
const jump_velocity := -760.0
const gravity := 2100.0
## 下落时重力倍率。
##
## 1.35 是很多平台游戏的默认做法——下落更快，操作"利落"。
## 但本作是**水下**，而且用户明确要求「下落要跟起跳一样缓缓、像被压下去」，
## 所以改成 1.0：上升 0.362 秒 / 下落 0.353 秒，两段几乎等长，观感对称。
##
## 调法：<1.0 更飘（更像水下、滞空更长）；>1.0 更利落（落地更"砸"）。
## 注意：改这个值会同时改变滞空时间和跳跃覆盖距离，
## 地形生成器的安全余量是从这里现算的，所以改完建议跑一次 --solvable 长验证。
const fall_gravity_mult := 1.0
## 最大下落速度
const max_fall_speed := 1500.0
## 松开跳跃键时纵向速度乘数（可变跳跃高度）
const jump_cut_mult := 0.42
## 土狼时间：离开平台后仍可起跳的窗口
const coyote_time := 0.10
## 输入缓冲：落地前按跳，落地瞬间自动生效
const jump_buffer := 0.12

# ---------------------------------------------------------------- 玩家 · 下滑
## 下滑时碰撞盒高度（相对站立高度）
const slide_height_ratio := 0.52
## 下滑最短持续时间（防止连点抖动）
const slide_min_time := 0.32
## 下滑时水平速度倍率
const slide_speed_mult := 1.06
## 空中按下滑 = 快速下落（不新增按键，仍是两个键）
const air_fastfall_enabled := true
const air_fastfall_boost := 900.0

## 跳跃动画里「最高点」对应的帧序位置（占整段的比例）。
## 上升段走 0 -> 这个位置，下落段走 这个位置 -> 最后一帧。
## 13 帧的表取 0.5 即第 6 帧为最高点。
const jump_apex_frame_ratio := 0.5
## 下落段帧序推进的曲线指数。
##
## prog 的含义：`prog = (1 - 离地高度/最高点高度) ^ jump_fall_curve`
##   · 0.5 = **按时间推进**（下落是匀加速，时间进度正好等于距离比的平方根）。
##         播放节奏均匀，每个姿势停留时间接近，看起来最顺。
##   · 1.0 = 按距离推进。起落两端的帧停留时间极不均匀——顶点姿挂很久、
##           落地姿一闪而过，观感就是"啪一下砸下去"。
##   · >1  会让后段更挤，虽然落地姿更贴地，但会牺牲下落过程的流畅度。
##
## 结论：**用 0.5**。落地姿贴不贴地不靠压缩后段来换，
## 而是靠下面「留出最后一帧」的做法——那才是正解。
const jump_fall_curve := 0.5
## 跳跃表末尾有多少帧属于「落地演出」而不是空中姿。
##
## 素材实测：末尾 3 帧（第 10 / 11 / 12 帧）脚后带**落地尘土**——
## 第 10 帧一小团，第 11 帧更大（落地滑行），第 12 帧尘土散去、角色站定。
## 这三帧若按比例分给下落过程，就会出现「人还在离地 68px 的空中，
## 脚后已经扬起落地尘土」——也就是玩家说的"虚空踏气"。
##
## 所以它们整体保留给触地那一刻，由一个独立的落地演出状态来播。
const jump_landing_frames := 3
## 落地演出的总时长（秒）。3 帧分摊，约 47ms 一帧。
const jump_landing_time := 0.14

# ---------------------------------------------------------------- 玩法 · 擦身而过 → 冲刺
## 「擦身而过」（near miss）是这套极简操作里唯一能造出**主动选择**的机制。
## 加它之前，贴着障碍过去和远远躲开是同一件事 —— 玩家全程只有反应，没有取舍。
##
## 判定：障碍本体外面套一圈「近失外圈」。玩家进圈、**且圈内没有撞到本体**，才算一次。
## 圈内撞了就作废（用受击序号判断，见 Player.near_miss_exit）。
##
## 参数取值是个"手感窗口"，两边都不能过：
##   margin 太小 → 只有毫米级贴边才算，玩家感觉不到，机制等于不存在；
##   margin 太大 → 离老远躲开也算，风险感消失，变成白送。
## ## ⚠ 2026-10-17 起：这个数**只对矮障碍生效，而且量的是"离碰撞盒顶(64)的净空"**
## 旧实现是拿它给障碍套一个膨胀矩形、按"进圈/出圈"判定 —— 那套在两种障碍上给出相反的错误，
## 详见 `NearMissGate` 的文件头。现在的含义：
##   `脚底高度 ≤ 64 + 45 = 109` 才算擦身。
## 为什么是 45：四款贴图 94/96/128/128 高，**脚在 109 时视觉上刚好压着 94/96 两款的顶部**
## （差 15px）—— 这个数就是玩家嘴里"贴着过去"的那个量。
## ## 为什么是 48（定标依据，不是拍脑袋）
## 一个追击间隔（6500px ≈ 100 列）里大约只有 **3~4 个障碍**，而势能上限是 **3 格**
## ⇒ 想让玩家"每个间隔基本能攒满"，擦身率就要在 **50%~60%** 左右。
## 实测：自动驾驶（跳得不算紧）的净空集中在 **39~52px**，取 48 正好切在中间 ⇒ 约 60% 给、
## 40% 不给 —— 有区分度、又不至于让人一整局攒不满。
## 调参：嫌太难拿往上加（60 = 脚 124，几乎必给）；嫌白送往下减（26 = 脚 90，只有极贴才给）。
const near_miss_margin := 48.0
## 悬顶类障碍的「擦身」判据：**起滑点离障碍左沿多近**（px）才算。
##
## 为什么悬顶不能用距离判：它的净空**恒为 11.9px**（66 净空 − 54.1 滑铲身高），
## 只有"滑过去"和"撞上"两种结果，距离上根本不存在"更贴"这回事
## ⇒ 改量**反应**：越晚起滑越算擦身。150px ≈ 2.3 格 ≈ 0.23s（655px/s 下）。
const near_miss_slide_lead := 150.0
## 势能上限（格）。
## ⚠ **攒满后不自动释放**，由玩家**按空格**主动放（独立的 dash 键，不占跳/滑）。
##   第一版做成攒满自动放，实测反馈"很奇怪"：自动触发会在玩家正准备跳坑的那一刻
##   突然加速，把提前量整个打乱。改成主动之后它反而成了一个真正的抉择：
##   **现在放，还是留到下一段更难的地形**。
## 取 3 格（而不是 5）：攒满的节奏要快到让玩家**每一小段地形都有一次"放不放"的决策**，
## 太慢就变成"跑很久才想起来还有这回事"，机制的存在感就没了。
const dash_charge_max := 3
## 冲刺时的水平速度倍率。它乘在目标速度上（655 × 1.35 ≈ 884），
## 于是 fps_raw 会越过 20↔30 的分界、帧率跳到 30fps —— 这是**想要的**：
## 冲刺时腿本来就该倒得更快，动画变快正好表现速度感。
const dash_speed_mult := 1.35
## 冲刺持续时间（秒）。
## 0.55 → 1.0（2026-09-26 深夜，用户实机反馈「不然太短了」）。
## 这一秒不是"一闪而过"，而是一段可以规划的距离：满速下约前进 884px，
## 比一次跳跃的覆盖距离（475px）还长 —— 冲刺期间无视障碍，所以它真的是
## "我能硬吃一段地形"。太短的话这个价值读不出来，只剩一次加速。
const dash_time := 1.0
## 冲刺期间是否无视障碍（撞上去不减速）。
## 用户明确要的 —— 冲刺的价值就是"能硬穿"，否则它只是个加速，强度配不上攒 5 格的代价。
const dash_ignores_hazard := true
## 撞到障碍时是否清空已攒的势能。
## true = 赌注明确（贴险失败就白攒），这是机制成立的关键；
## 改成 false 会退化成"只有好处没有代价"，玩家就会无脑贴。
const dash_charge_lose_on_hit := true
## 测试模式下可手动设定的速度范围与步长。
## 下限允许调到近乎静止，用来逐帧看动作；上限与正式模式的满速（655）对齐。
const test_speed_min := 0.0
const test_speed_max := 655.0
const test_speed_step := 60.0
## 测试模式进入时的默认速度
const test_speed_default := 420.0

## 向下测距射线的长度（px）。用来判断下落时离地面还有多高。
const ray_probe_len := 2400.0
## 打开后，每次落地会把上一跳的「离地高度 -> 帧号」逐帧打印出来。
## 用来验证最后一帧确实只在触地那一刻出现。
const debug_jump_trace := false

# ---------------------------------------------------------------- 玩家 · 撞击（只减速，不致命）
## 撞击后速度乘数
const hit_speed_mult := 0.40
## 撞击后的短暂僵直（秒），期间几乎没有速度
const hit_stun := 0.22
## 撞击后无敌时间
const hit_invuln := 0.80
## 撞击后的恢复加速度（比正常加速慢，这是"被追上"压力的来源）
const accel_recover := 240.0

# ---------------------------------------------------------------- 死亡边界（常态压力）
## 起跑时边界在玩家身后多远
const wall_start_gap := 620.0
## 巡航目标间距：间距超过它，边界会加速追近（橡皮筋）
const wall_comfort_gap := 560.0
## 橡皮筋追赶系数：gap 每超出 comfort 1px，边界速度 +此值
const wall_catchup_k := 0.85
## 边界基础速度随距离的成长
const wall_speed_base := 455.0
const wall_speed_gain := 0.0095
## ⚠ 必须与 run_speed_bonus_max 同步下调：玩家满速从 720 降到 655 之后，
##   边界若还保持 690 就会**反超玩家**、变成必死。
##   现为 455 + 175 = 630 < 655 ✓
const wall_speed_bonus_max := 175.0
## 允许把玩家推着走的软墙（防止玩家故意停下刷分）
const wall_soft_push := true

# ---------------------------------------------------------------- 高潮追逐战（实体追兵）
## 首次触发追击的距离，以及后续间隔
const chase_first_at := 7680.0
const chase_interval := 11520.0
## 追击段长度（px）
const chase_segment_len := 2600.0
## 追兵初始落后距离 / 追击段内最多逼近到多少（按视觉轮廓补偿右侧约 25px 透明留白）
const chaser_start_gap := 492.0
## ★ **她收网收到底的那个缺口**（2026-10-17 起这个常量才真正起作用；随 CATCH_MARGIN 同步收紧）。
## 抵达这里之后她**只跟速、不再追** ⇒ 低于它的缺口**不会自己恢复**：
## 每次失误永久吃掉一段余量，102 − 咬到线(6) = **96px 就是整场追击的容错额度**。
const chaser_min_gap := 102.0
## ★ **追兵速度 = 玩家速度 × 这个倍率**（2026-10-17 改，替代旧的 `chaser_close_rate` 恒速逼近）。
##
## ## 为什么必须按倍率，不能按恒速
## 追击段是**固定距离**(2600px)，而旧的 "玩家速度 + 78px/s" 是**恒速逼近** ⇒
## **跑得越快，在段里待的时间越短、她逼近得越少**：实测 470 速时她能收到缺口 89px（有压迫），
## 655 速时只到 210px（离咬到线 6 还有好几个身位）⇒ **越玩越好，她越没威胁**，正好反了。
## 改成倍率之后：任何速度下她都在这一段里逼近 **2600 × (1 − 1/1.18) ≈ 397px**
## ⇒ 缺口从 492 一路收到 **102（正好被 `chaser_min_gap` 卡住）** ⇒ 每次追击结束时她都**贴着你**，
## 而且和你的速度无关。之后任何失误（猛扑 60px）都会把缺口压到 102 以下，**不再恢复**。
const chaser_close_ratio := 1.18
## 追击中**失误一次她猛扑多少 px**（平滑高速前冲完成，不再单帧瞬移）。
const chaser_hit_lunge := 60.0
## 失误触发急冲时在当前追击速度之外额外叠加的前扑速率（px/s，60px / 300 ≈ 0.20s 完成）
const chaser_lunge_speed := 300.0
## 失误/开场示威时"亮一下爪子"的时长（用咬击素材里的 蓄力/前扑 两帧）。
const chaser_taunt_time := 0.22
## 追击压迫感的镜头参数：屏震幅度（px，在她贴到最近时）与暗角强度上限。
## 基础震动幅度（她贴到最近时）。**2.4 太弱了**（实测屏幕上只有 1~2px，感觉不到）
## ⇒ 提到 6px，并且改用 `pressure³`：前段几乎不抖、最后 1 秒明显。
const chase_shake_px := 6.0
## 命中冲击：撞到障碍时的一次性震幅（px），0.25s 衰减。
## 这是"失误有代价"最直接的可感知形式 —— 比任何特效都有效。
const hit_shake_px := 8.0
const chase_vignette_max := 0.85

## 黑鲸娘的**淡入 / 淡出速率**（透明度每秒变化多少）。
##
## 出现 ≈ 1.43s、消失 ≈ 0.91s。
##
## ⚠ 两个都刻意放慢，理由不只是"好看"：
##   ① 出现那段同时发生"从画面左缘滑进来"，而**黑鲸娘身体（含拖尾）有 564px 长、
##      玩家左侧只有 384px 可视空间** —— 它永远只能露出前段。淡入太快（实测 0.45s）
##      就只作用在一个"鼻尖"上，玩家根本看不到渐变；
##      放慢到 1.4s 才覆盖"从只露头 → 整个前段可见"的整个过程。
##   ② 原来 `end()` 直接 `visible = false`，而追击结束时黑鲸娘**正好在屏幕里**
##      （身体落在可视区内），所以它是"啪一下没了"。
##      淡出必须跑在 `active = false` 之后（见 `Chaser._step_fade`）。
const chaser_fade_in_speed := 0.7
const chaser_fade_out_speed := 1.1

## 追击结束后黑鲸娘**后退**的速率（px/s）。
##
## 为什么淡出期间还要它后退、而不是原地或随玩家并行：
##   · 若 `x` 停在原地 —— 玩家继续跑，0.75s 就把它甩出画面（实测缺口 137→628），
##     淡出有一大半发生在屏幕外，等于没做；
##   · 若与玩家并行 —— 读起来是"一个还在追杀你的东西正在淡出"，和"追击已结束"矛盾。
##   取 150 ⇒ 淡出全程退 ~112px（缺口 137→249），**身体始终在可视区内**，
##   读作"它退下去了"，与 `ChaseDirector._finish()` 的语义一致。
const chaser_leave_rate := 150.0

# ---------------------------------------------------------------- 摄像机
## 玩家在屏幕上的水平位置比例（0=最左）
const camera_player_screen_ratio := 0.30
## 纵向跟随平滑
const camera_y_smooth := 6.0

# ---------------------------------------------------------------- 动画
## 跑步动画跑完**一整个循环**时角色前进的距离（px）。
## 这是跑步动画唯一的调节旋钮，也是"脚会不会打滑"和"看起来卡不卡"的根源。
##
## 帧率不写死，而是由速度反推：fps = 速度 × 帧数 / run_cycle_px
##   —— 这样"走多远"和"动画播多少"严格同步，速度变化时不会跳帧。
##
## 调法：跑起来盯脚底，用 [ 和 ] 键**实时**调，不用改代码重开。
##   脚往后搓地（动画跟不上位移）→ 按 ] 调大
##   脚像在原地倒腾（腿转得太快）  → 按 [ 调小
## 换算关系：**fps = 速度 × 帧数 / run_cycle_px**，即
##   **每帧停留时间 = run_cycle_px / 速度**（与帧数无关的另一半在这里）。
##
## ⚠ **2026-09-26 二次修正：240 → 210。**
##   下面那条「舒适区是每帧 40~50ms」的判据**是不完整的**——它漏掉了显示刷新率。
##   60Hz 屏幕上，每帧停留必须是 1/60s 的**整数倍**，否则停留时长会在
##   n 个 / n+1 个显示帧之间来回交替，人眼读作 ~12Hz 的节拍抖动。
##
##   旧值 240 的实测：起步 470px/s → 23.5fps → 每帧 42.6ms = **2.55 个显示帧**，
##   交替模式 3,2,3,2…；满速 720 → 36fps → 1.67 个显示帧，交替模式 2,1,2,2,1…
##   ——整个速度区间恰好压在 1.67~2.55 这个**抖动最重**的窗口里。
##   "看着在 40~50ms 舒适区内"和"每帧停留恒定"是两件事，前者不能替代后者。
##
## 取 **210** 是为了让 470~720 全程吸附到同一档 **30fps**（恰好 2 个显示帧）：
##     raw(speed) = speed × 12 / 210 → 470 得 26.9、720 得 41.1，
##     两个端点离 30 都比离 20 / 60 近 ⇒ 全程零档位跳变、每帧时长绝对恒定。
##   20 ↔ 30 的分界落在 437.5 px/s（低于起步速度），所以正常跑动不会碰到它。
##   撞击掉速后恢复的那一段会依次经过 10→15→20→30，那是"加速感"，是想要的。
##
## 改这个值前先跑一遍档位体检，确认速度区间没跨档：
##     --headless --quit-after 30 -- --selftest --ladder
## 或者游戏里按 F3（同一个表会一起打印出来）。
##
## 当前 run 素材 = **8 帧**（2026-09-26 晚换的第五版分镜图）。
##
## ⚠ **同日四次修正：210 → 140 → 回到 210。**
##
##   **140 是错的，错在"锚错了量"。** 当时的想法是保住
##   「每帧前进距离 = rc / 帧数 = 17.5px」，让帧率档位行为与旧素材一致 ——
##   档位行为确实保住了，但**丢掉了「一个循环的时长」**：
##     旧 12 帧 @30fps → 循环 0.400s（5.0 步/s）
##     新  8 帧 @30fps → 循环 **0.267s（7.5 步/s）**  ← 快了 50%
##   而步幅并没有变小（腿部横向张合 旧 97px / 新 92px，实测比值 0.95）。
##   ⇒ 实机观感就是用户报的「腿倒腾得太快太碎」。
##
##   **正确该锚的是「循环时长」—— 也就是 rc 本身**（rc 的物理含义就是
##   "一个循环角色前进的距离"）。它应当保持 **210**：那是旧素材调好的值
##   （当时按"起步 470 时每步前进 94px ≈ 画面步幅 97px"定的）。于是：
##     8 帧 / 20fps = **0.400s**，与旧素材的 12 帧 / 30fps **完全相同** ✓
##
##   **代价（数学死结）**：要让 470~720 全程锁 20fps，需 fps_raw ∈ [17.5, 25]，
##   即 470 要求 rc ≤ 214.9、720 要求 rc ≥ 230.4 —— 矛盾
##   （速度区间 1.53 倍 > 20fps 档能容忍的 1.43 倍）。
##   ⇒ 必须把最高速度压到 **655**（run_speed_bonus_max 250 → 185，见该处注释），
##     并同步下调墙速上限（wall_speed_bonus_max 235 → 175）。
##
##   校验（rc = 210，8 帧）：fps_raw = 速度 × 8 / 210
##     470 → 17.90 ｜ 655 → 24.95   两端都落在 20fps 档 [17.5, 25] 内 ✓
##     20↔15 分界 = 459.4（低于起步）｜ 20↔30 分界 = 656.3（高于新上限）⇒ **零换档** ✓
##
##   📌 别把"降到 20fps"读成"变卡"：帧数从 12 减到 8，每一步本来就该播得更久。
##      20fps 是把**步频**调回旧手感，不是把画面放慢。
##      该盯的指标是 **帧数 / fps = 一个循环的时长**，现在它与旧素材一致。
##
## 参考区间（未吸附时的名义值）：210 = 当前（配 20fps）/ 140 = 上一版（已废弃）。
const run_cycle_px_default := 210.0
## 运行时可改，`[` `]` 键调
var run_cycle_px := run_cycle_px_default

# ---------------------------------------------------------------- 动画 · 帧率吸附
## 打开后，动画帧率会被吸附到「显示刷新率的整数分之一」上。
##
## 这是「跑起来鬼畜」的主力修复项：只有 刷新率/n（60Hz 上即 30 / 20 / 15fps）
## 才能让每帧停留严格恒定，不会在 n 和 n+1 个显示帧之间摆动。
## 代价是动画推进与位移不再严格同步（约有百分之几的对不齐），
## 在本作素材上完全看不出来（脚本来就没有地面接触相位）。
##
## `-` 键运行时开关，用来 A/B 对比。
var anim_fps_snap := true
## 档位切换迟滞比例。避免速度在档位边界附近反复横跳导致帧率抖动。
const anim_fps_hysteresis := 0.12
## 上一帧选中的档位，供迟滞使用。-1 表示还没有档位。
var _anim_fps_prev := -1.0


## 当前显示刷新率。取不到（无头 / 虚拟显示）就按 60Hz 算。
func anim_refresh_rate() -> float:
	var r := DisplayServer.screen_get_refresh_rate()
	if r < 30.0 or r > 360.0:
		r = 60.0
	return r


## 把原始帧率吸附到「刷新率 / n」（n = 1..12）里最近的一档。
##
## 为什么用暴力枚举而不是 round(刷新率 / 原始值)：
##   刷新率/n 关于 n 是凸的，round 会选错档。60Hz 上 24.5fps 为例，
##   round(60/24.5) = 2 → 给出 30fps，但 |24.5−20| = 4.5 < |24.5−30| = 5.5，
##   正确答案是 20fps。差一档就是每帧 2 个显示帧 vs 3 个，观感完全不同。
func snap_anim_fps(raw_fps: float) -> float:
	if not anim_fps_snap or raw_fps <= 0.0:
		_anim_fps_prev = -1.0
		return raw_fps
	var r := anim_refresh_rate()
	var best := r
	var best_d := INF
	for n in range(1, 13):
		var cand := r / float(n)
		var d := absf(cand - raw_fps)
		if d < best_d:
			best_d = d
			best = cand
	# 迟滞：旧档位只要不比新档位差太多（默认 12% 容差）就保持不动。
	#
	# ⚠ **但必须加一条「不得跨档保持」的约束（2026-09-26 晚补）。**
	#   滑铲时水平速度乘了 slide_speed_mult(1.06)，会短暂冲到速度上限的 1.06 倍
	#   （645 × 1.06 ≈ 684 → fps_raw 26.0 → 最近档是 30fps）。等滑铲结束、速度回落，
	#   fps_raw 降到 24.95 —— 单看 12% 容差它会**继续粘在 30fps 并且不再恢复**，
	#   表现就是「每次滑铲之后跑步动画突然快一档」。
	#   加上「prev 与 best 不得相差一个档位」（比例 1.4 / 0.7 之内）之后，
	#   这种瞬态污染会被立刻纠正；而真正的同档边界抖动（prev ≈ best）不受影响，
	#   迟滞的原始目的仍然成立。
	if _anim_fps_prev > 0.0 \
			and _anim_fps_prev <= best * 1.4 \
			and _anim_fps_prev >= best * 0.7 \
			and absf(raw_fps - _anim_fps_prev) \
				<= absf(raw_fps - best) * (1.0 + anim_fps_hysteresis):
		return _anim_fps_prev
	_anim_fps_prev = best
	return best


## 清掉吸附的「上一档」记忆。
## 档位体检会连续扫过整个速度区间，把迟滞状态写脏；
## 扫完必须清一次，否则下一帧的真实播放会拿着扫描的残留档位去比迟滞。
func reset_anim_fps_ladder() -> void:
	_anim_fps_prev = -1.0


# ---------------------------------------------------------------- 动画 · 帧身高统一
## 打开后，每帧按「帧高中位数 / 该帧帧高」做整体微缩，让头顶和脚底**同时**钉住。
##
## 为什么需要：这份 run 素材各帧的包围盒高度跨 128~137px（AI 生成不一致），
## 而 anchorY 是「逐帧对齐到该帧自己的脚底」——脚钉住了，
## 头却会随帧高一起上下起伏约 9px（屏幕上 ≈7.7px），而且**毫无规律**
## （实测 129,129,129,128,130,132,132,132,137,131,132,134），
## 叠在跑步上就是一层持续的上下抽动。
##
## 代价：每帧比例有 ±3.5% 的浮动。1px 采样（nearest）下影响很小，
## 但如果实测觉得角色在"呼吸"，用 `=` 键关掉，回到逐帧原尺寸。
var anim_uniform_height := true
## 帧身高统一**只对循环动画生效**。
## jump / slide 的帧高变化是真实姿势差异（起跳拉伸、落地压缩、滑铲趴下），
## 对它们做统一身高会把动作本身抹平 —— 那是把药吃错了地方。
const anim_uniform_height_actions := ["run"]

## 各动作的纵向微调（px，正数=整体上移）。
## 切图时每帧已经按自己的脚底对齐，但 AI 稿的个别帧总有偏差，
## 这里给一个整体微调口子：用 ; 和 ' 键调**当前正在播的那个动作**。
## 把调好的数填进来即可固化。
var anim_y_offset := {"run": 0.0, "jump": 0.0, "slide": 0.0}
const anim_y_offset_step := 2.0

## 滑铲动画播完所需时长（秒）。滑铲表是「起手 / 滑行 / 起身」三段，
## 按已滑时间线性映射进度，不走循环。
const slide_anim_time := 0.70

# ---------------------------------------------------------------- 生成器
## 单块列数
const chunk_cols := 12
## 地形层数（0 = 最高层，数值越大越深）
const level_count := 3
## 前方预生成距离（px）与回收距离
const generate_ahead := 2600.0
const recycle_behind := 900.0


func _ready() -> void:
	_register_inputs()


## 代码注册输入映射，缺哪个补哪个，不覆盖用户已有配置。
func _register_inputs() -> void:
	# 游戏操作键：**只有三个** —— 上（跳）/ 下（滑）/ 空格（冲刺）。
	#
	# 这里用 _set_action 强制覆盖，而不是像下面那些那样"只补不禁"：
	#   旧的「空格 / W / J 也能跳」必须被**真的移除**，否则空格会同时挂在
	#   jump 和 dash 两个 action 上，满格时按空格到底算跳还是算冲刺就说不清了。
	_set_action("jump", [KEY_UP])
	_set_action("slide", [KEY_DOWN])
	_set_action("dash", [KEY_SPACE])
	_ensure_action("restart", [KEY_R])
	_ensure_action("debug_toggle", [KEY_F3])
	# 手感热调：不用改代码重开就能把动画调顺
	_ensure_action("tune_faster", [KEY_BRACKETLEFT])    # 跑步循环变快（腿转更快）
	_ensure_action("tune_slower", [KEY_BRACKETRIGHT])   # 跑步循环变慢
	_ensure_action("nudge_up", [KEY_APOSTROPHE])        # 当前动作整体上移
	_ensure_action("nudge_down", [KEY_SEMICOLON])       # 当前动作整体下移
	# 动画修复项的 A/B 对比开关（定稿后连同实现一起删掉）
	_ensure_action("toggle_fps_snap", [KEY_MINUS])      # 帧率吸附 开/关
	_ensure_action("toggle_uniform_h", [KEY_EQUAL])     # 帧身高统一 开/关
	# 主界面导航
	_ensure_action("menu_up", [KEY_UP, KEY_W])
	_ensure_action("menu_down", [KEY_DOWN, KEY_S])
	_ensure_action("menu_confirm", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	# 设置界面调数值用（也接 A/D，和 WS 那对保持一致）
	_ensure_action("menu_left", [KEY_LEFT, KEY_A])
	_ensure_action("menu_right", [KEY_RIGHT, KEY_D])
	_ensure_action("back_to_menu", [KEY_ESCAPE])
	# 测试模式：手动调速（一路调到很慢就是逐帧慢放）
	_ensure_action("test_slower", [KEY_COMMA])
	_ensure_action("test_faster", [KEY_PERIOD])


## 强制设定某个 action 的按键集合：**先清空再添加**。
##
## 与 _ensure_action 的差别就是它会**移除**多余的键。游戏操作键必须精确 ——
## 只补不禁的话，历史上加过的键会永久留在 action 上（比如"空格 = 跳"），
## 于是新键（空格 = 冲刺）和它抢同一个物理键，行为取决于两个 action 谁先被读。
func _set_action(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _ensure_action(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var existing := InputMap.action_get_events(action)
	for k in keys:
		var already := false
		for e in existing:
			if e is InputEventKey and e.physical_keycode == k:
				already = true
				break
		if not already:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- 由物理常量反推的运动包络
## 以下三个函数是「可解性」的数学依据。生成器不允许产出超出包络的地形，
## 所以理论上任意一段地形都只用「跳」或「滑」就能通过。

## 跳跃最高点（px）
func jump_apex_height() -> float:
	return jump_velocity * jump_velocity / (2.0 * gravity)


## 一次跳跃的总滞空时间（秒），已计入下落重力倍率
func jump_air_time() -> float:
	var rise := absf(jump_velocity) / gravity
	var fall := sqrt(2.0 * jump_apex_height() / (gravity * fall_gravity_mult))
	return rise + fall


## 一次跳跃的水平覆盖距离（px），按当前目标速度计算
func jump_distance(speed: float = -1.0) -> float:
	var s := speed if speed > 0.0 else run_speed_start
	return s * jump_air_time()


# ---------------------------------------------------------------- v2.0 Phase 1 · 鲸尾兜采植与黑鲸娘二阶段 Boss
## 初始「鲸尾兜」容量：3 格常规海生植物 + 0 格星光藻专属格（Lv.1 才解锁第 1 格星光藻；满级 5+2=7 格）
const cooler_basic_base_capacity := 3
const cooler_star_base_capacity := 0
const cooler_base_capacity := 3


## 根据鲸尾兜升级等级返回 Vector2i(常规容量, 星光藻专属容量)
## Lv.0: 3+0=3 | Lv.1: 3+1=4 | Lv.2: 5+1=6 | Lv.3(满级): 5+2=7
static func cooler_caps_for_lv(lv: int) -> Vector2i:
	if lv <= 0:
		return Vector2i(3, 0)
	if lv == 1:
		return Vector2i(3, 1)
	if lv == 2:
		return Vector2i(5, 1)
	return Vector2i(5, 2)
## 撞击障碍未开冲刺/无水泡护盾时，从鲸尾兜意外滑落 1 株采集物的概率（30%）
const hit_plant_drop_chance := 0.30

## 黑鲸娘一阶段红色血条上限（保持 3 格，每次冲刺命中削减 1 格）
const boss_max_hp := 3
## 追击期间释放 Space 冲刺对黑鲸娘的有效击退范围（px，须黑鲸娘近身才可弹开）与击退距离
const boss_dash_hit_range := 240.0
const boss_dash_knockback := 160.0
## 弹开后先用新怒态迅速回逼追击一截，随后慢慢消散
const boss_post_hit_rush_sec := 1.80
const boss_post_hit_close_ratio := 1.42
## 追击与波次按「时间（秒）」调度，防止掉入实体凹槽顶墙停滞时卡停 Boss 流程
const chase_first_delay_sec := 15.0
const chase_interval_sec := 18.0
const chase_segment_sec := 5.0
## 二阶段（红转黑锁血狂暴）后，追击段与召弹段的时间与压迫参数
const boss_p2_wave_interval_sec := 6.5
const boss_p2_chase_sec := 5.2
const boss_p2_fade_in_speed := 1.35
const boss_p2_close_ratio := 1.28
const boss_p2_min_gap := 76.0

## 二阶段右→左技能飞行物：右侧预警时长（秒）、世界坐标系向左飞行速率、星光藻纯随机掉率(12%无保底)
const boss_proj_warn_time := 0.95
const boss_proj_world_speed := 460.0
const boss_proj_star_drop_chance := 0.12
## 二阶段每次召弹试炼波次发射数与间隔（秒）
const boss_p2_barrage_count := 3
const boss_proj_interval := 2.05
