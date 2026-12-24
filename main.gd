extends Node2D

# 贪吃蛇幸存者 demo（水晶核心版 + 多种敌人）
# 蛇头一直向前游，可以朝任意角度转。身体沿着蛇头走过的路线平滑地跟上来。
# 操作：按住 ← 或 A 向左转，按住 → 或 D 向右转；不按键盘时，蛇头会慢慢转向鼠标的位置。
# 地图中央有一个水晶核心，需要保护它。敌人从地图边缘出现，大多数朝水晶走，少数追蛇。
# 敌人有七种：普通、敏捷、分裂、自爆、远程、城墙、首领，按时间逐渐出现。
# 敌人有血量：蛇头撞击、身体撞击、武器命中都会造成伤害，血量归零才算消灭并掉食物。
# 敌人碰到水晶会扣水晶生命并消失；水晶生命归零，游戏结束。
# 吃到食物蛇会变长并获得经验。每一节身体最多装一个武器，武器会自动攻击敌人。
# 结束方式：撞墙、撞到自己、生命被敌人打光，或者水晶被摧毁。

const CELL_SIZE := 32.0        # 参考尺寸：一“节”大约 32 像素
const SCREEN_W := 960.0
const SCREEN_H := 640.0
const HUD_H := 32.0            # 顶部状态栏高度，蛇不能进入

const HEAD_RADIUS := 14.0      # 蛇头半径
const BODY_RADIUS := 13.0      # 身体节半径
const SEGMENT_SPACING := 24.0  # 相邻两节中心之间的距离
const ENEMY_RADIUS := 12.0     # 普通敌人的半径
const FOOD_RADIUS := 8.0

const START_SPEED := 150.0     # 蛇一开始的速度（像素/秒）
const MAX_SPEED := 280.0
const KEY_TURN_SPEED := 3.4    # 键盘转向速度（弧度/秒）
const MOUSE_TURN_SPEED := 3.0  # 鼠标转向的最大速度（弧度/秒）

const START_SEGMENTS := 3      # 一开始的身体节数（不含蛇头）
const MAX_HP := 5
const INVINCIBLE_TIME := 1.0
const BULLET_SPEED := 340.0
const TRAIL_STEP := 2.0        # 蛇头每移动这么多像素，记录一个路线点

# 伤害
const HEAD_DAMAGE := 2         # 蛇头撞到敌人造成的伤害
const BODY_DAMAGE := 2         # 蛇的身体撞到敌人造成的伤害（蛇也会受伤）
const WEAPON_DAMAGE := 2       # 射击、穿透子弹、脉冲每次命中的伤害
const TOUGH_HIT_COOLDOWN := 0.5  # 同一个坚硬敌人被蛇头/身体连续撞击的间隔（秒）

# 水晶核心
const CRYSTAL_MAX_HP := 10     # 水晶的生命
const CRYSTAL_RADIUS := 22.0   # 水晶的大小（碰撞用）
const CRYSTAL_HIT_FLASH := 0.3 # 水晶被攻击后闪红的时间
const SNAKE_HUNTER_CHANCE := 0.2   # 普通等敌人中追蛇的比例，其余敌人都去攻击水晶
const CRYSTAL_ATTACKER_SPEED := 0.8  # 难度调整：朝水晶走的敌人速度倍率，让它们晚一点到达水晶
const START_OFFSET := Vector2(0, -110)   # 蛇开局位置相对水晶的偏移，避免压在水晶上

# 自撞检查从第几节身体开始。紧跟在蛇头后面的几节不会造成自撞，转弯时不会误判
const SELF_HIT_START := 4

# ---------- 敌人种类 ----------
# hp 生命；radius 半径；speed 速度倍率（相对普通敌人）；crystal 碰到水晶扣的水晶生命
# food 消灭后掉落的食物数；score 消灭得分；tough 坚硬：蛇头/身体撞一次不会立刻死，撞击有间隔
# unlock 从第几秒开始出现
const ENEMY_TYPES := {
	"normal":    {"hp": 2,  "radius": 12.0, "speed": 1.0,  "crystal": 1, "food": 1, "score": 10,  "tough": false, "unlock": 0.0},
	"agile":     {"hp": 1,  "radius": 8.0,  "speed": 1.8,  "crystal": 1, "food": 1, "score": 15,  "tough": false, "unlock": 20.0},
	"split":     {"hp": 4,  "radius": 14.0, "speed": 0.8,  "crystal": 1, "food": 1, "score": 15,  "tough": false, "unlock": 25.0},
	"small":     {"hp": 1,  "radius": 7.0,  "speed": 1.5,  "crystal": 1, "food": 1, "score": 5,   "tough": false, "unlock": 0.0},
	"bomber":    {"hp": 4,  "radius": 14.0, "speed": 0.6,  "crystal": 3, "food": 1, "score": 20,  "tough": false, "unlock": 28.0},
	"ranged":    {"hp": 4,  "radius": 12.0, "speed": 0.9,  "crystal": 0, "food": 1, "score": 20,  "tough": false, "unlock": 31.0},
	"wall":      {"hp": 16, "radius": 20.0, "speed": 0.0,  "crystal": 0, "food": 2, "score": 30,  "tough": true,  "unlock": 34.0},
	"boss":      {"hp": 30, "radius": 28.0, "speed": 0.45, "crystal": 3, "food": 5, "score": 100, "tough": true,  "unlock": 37.0},
}
const ENEMY_NAMES := {
	"normal": "普通", "agile": "敏捷", "split": "分裂", "small": "小分裂体",
	"bomber": "自爆", "ranged": "远程", "wall": "城墙", "boss": "首领",
}
const ENEMY_COLORS := {
	"normal": Color(0.75, 0.40, 0.90),   # 紫色方块
	"agile": Color(1.00, 0.90, 0.20),    # 黄色小三角
	"split": Color(0.35, 0.85, 0.45),    # 绿色六边形
	"small": Color(0.60, 0.95, 0.65),    # 浅绿色小圆
	"bomber": Color(1.00, 0.45, 0.10),   # 橙色圆，中间有深色引线点
	"ranged": Color(0.35, 0.55, 1.00),   # 蓝色菱形
	"wall": Color(0.55, 0.57, 0.62),     # 灰色砖墙
	"boss": Color(0.85, 0.12, 0.20),     # 深红色大圆，金色边
}

# 特殊敌人的出现
const WALL_INTERVAL := 25.0      # 城墙型每隔多少秒尝试出现一个
const WALL_MAX := 2              # 场上最多同时存在的城墙型
const BOSS_INTERVAL := 60.0      # 首领每隔多少秒出现一个

# 射击
const WALL_FIRE_INTERVAL := 3.5   # 城墙型射击间隔（秒）
const WALL_SHOT_SPEED := 90.0    # 城墙型的弹速度（慢）
const RANGED_RANGE := 240.0      # 远程型走到离水晶这么近就停下
const RANGED_FIRE_INTERVAL := 2.5
const RANGED_SHOT_SPEED := 130.0
const ENEMY_SHOT_RADIUS := 6.0

# 颜色
const COLOR_BG := Color(0.10, 0.11, 0.15)
const COLOR_GRID := Color(0.14, 0.15, 0.20)
const COLOR_HUD := Color(0.05, 0.05, 0.08)
const COLOR_HEAD := Color(0.55, 0.95, 0.45)
const COLOR_BODY := Color(0.25, 0.70, 0.35)
const COLOR_FOOD := Color(0.95, 0.35, 0.35)
const COLOR_ENEMY := Color(0.75, 0.40, 0.90)
const COLOR_CRYSTAL := Color(0.25, 0.85, 1.00)        # 青色水晶
const COLOR_CRYSTAL_LIGHT := Color(0.75, 0.97, 1.00)  # 水晶的亮面
const COLOR_CRYSTAL_DARK := Color(0.10, 0.50, 0.75)   # 水晶的暗面

const WEAPON_TYPES: Array[String] = ["shot", "pulse", "pierce"]
const WEAPON_NAMES := {"shot": "射击", "pulse": "脉冲", "pierce": "穿透"}
const WEAPON_COLORS := {
	"shot": Color(1.00, 0.85, 0.25),    # 黄色
	"pulse": Color(0.30, 0.85, 1.00),   # 蓝色
	"pierce": Color(1.00, 0.50, 0.20),  # 橙色
}

# 蛇的状态
var head_pos := Vector2.ZERO
var angle := 0.0                 # 蛇头朝向（弧度），0 表示向右
var speed := START_SPEED
var segment_count := START_SEGMENTS   # 身体节数（不含蛇头）
var grow_pending := 0
var body_positions: Array[Vector2] = []   # 每一节身体的位置，第 0 个是最靠近蛇头的一节
var trail: Array[Vector2] = []   # 蛇头走过的路线，最后一个点离蛇头最近
var trail_length := 0.0

# 每一节身体的武器，和 body_positions 一一对应。
# 没有武器时是空字典 {}，有武器时是 {"type": 类型, "level": 等级, "timer": 计时}
var weapons: Array[Dictionary] = []

var hp := MAX_HP
var invincible_timer := 0.0

# 敌人：pos、id、kind（种类）、target（crystal 或 snake）、hp、max_hp、radius、
#       hit_cd（被蛇撞击的间隔计时）、fire（射击计时）、flash（受伤闪白计时）
var enemies: Array[Dictionary] = []
var enemy_shots: Array[Dictionary] = []   # 敌人发射的弹：pos、dir、speed
var foods: Array[Vector2] = []
var bullets: Array[Dictionary] = []   # pos、dir、pierce、hit（穿透子弹打过的敌人编号）
var pulses: Array[Dictionary] = []    # center、radius、time
var next_enemy_id := 0

# 水晶核心
var crystal_pos := Vector2.ZERO
var crystal_hp := CRYSTAL_MAX_HP
var crystal_flash := 0.0   # 被攻击后的闪红计时

var game_time := 0.0
var spawn_timer := 0.0
var wall_timer := 0.0
var boss_timer := 0.0
var boss_spawned := 0

var score := 0
var kills := 0
var level := 1
var xp := 0
var xp_needed := 3

var game_over := false
var choosing_upgrade := false
var upgrade_options: Array[Dictionary] = []

@onready var hud_label: Label = $UI/HudLabel
@onready var upgrade_panel: PanelContainer = $UI/UpgradePanel
@onready var upgrade_title: Label = $UI/UpgradePanel/VBox/Title
@onready var upgrade_buttons: Array[Button] = [
	$UI/UpgradePanel/VBox/Option1,
	$UI/UpgradePanel/VBox/Option2,
	$UI/UpgradePanel/VBox/Option3,
]
@onready var game_over_panel: PanelContainer = $UI/GameOverPanel
@onready var game_over_label: Label = $UI/GameOverPanel/VBox/Result


func _ready() -> void:
	start_game()


func start_game() -> void:
	# 水晶放在场地中央
	crystal_pos = Vector2(SCREEN_W / 2.0, (SCREEN_H + HUD_H) / 2.0)
	crystal_hp = CRYSTAL_MAX_HP
	crystal_flash = 0.0
	# 蛇开局在中央区域，但在水晶上方一点，不会压在水晶上
	head_pos = crystal_pos + START_OFFSET
	angle = 0.0
	speed = START_SPEED
	segment_count = START_SEGMENTS
	grow_pending = 0
	# 路线从尾巴一直记到蛇头，身体一开始排在蛇头左边
	trail.clear()
	var tail_distance := SEGMENT_SPACING * (START_SEGMENTS + 1)
	var steps := int(tail_distance / TRAIL_STEP)
	for i in range(steps, -1, -1):
		trail.append(head_pos - Vector2(i * TRAIL_STEP, 0))
	weapons.clear()
	for i in segment_count:
		weapons.append({})
	weapons[0] = make_weapon("shot")   # 第一节身体一开始就带“射击”
	hp = MAX_HP
	invincible_timer = 0.0
	enemies.clear()
	enemy_shots.clear()
	foods.clear()
	bullets.clear()
	pulses.clear()
	game_time = 0.0
	spawn_timer = 1.4
	wall_timer = 0.0
	boss_timer = 0.0
	boss_spawned = 0
	score = 0
	kills = 0
	level = 1
	xp = 0
	xp_needed = 3
	game_over = false
	choosing_upgrade = false
	upgrade_panel.visible = false
	game_over_panel.visible = false
	update_body()
	update_hud()
	queue_redraw()


func make_weapon(kind: String) -> Dictionary:
	return {"type": kind, "level": 1, "timer": randf() * 0.5}


func _process(delta: float) -> void:
	if game_over or choosing_upgrade:
		return

	game_time += delta
	if invincible_timer > 0.0:
		invincible_timer -= delta
	if crystal_flash > 0.0:
		crystal_flash -= delta

	steer(delta)
	move_head(delta)
	if game_over:
		return

	update_enemies(delta)
	check_collisions()
	if game_over:
		return
	check_crystal_hits()
	if game_over:
		return
	update_enemy_shots(delta)
	if game_over:
		return
	eat_food()
	update_spawning(delta)
	update_weapons(delta)
	update_bullets(delta)
	update_pulses(delta)
	update_hud()
	queue_redraw()


# ---------- 转向和移动 ----------

func steer(delta: float) -> void:
	var turn := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		turn -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		turn += 1.0
	if turn != 0.0:
		# 键盘优先：按住左/右时，按键盘转
		angle += turn * KEY_TURN_SPEED * delta
	else:
		# 否则蛇头以有限的速度转向鼠标
		var to_mouse := get_global_mouse_position() - head_pos
		if to_mouse.length() > 8.0:
			var diff := angle_difference(angle, to_mouse.angle())
			var max_turn := MOUSE_TURN_SPEED * delta
			angle += clampf(diff, -max_turn, max_turn)
	angle = wrapf(angle, -PI, PI)


func move_head(delta: float) -> void:
	head_pos += Vector2.from_angle(angle) * speed * delta

	# 记录路线
	if trail.is_empty() or trail[-1].distance_to(head_pos) >= TRAIL_STEP:
		trail.append(head_pos)

	# 变长：每次移动后多长出一节
	if grow_pending > 0:
		segment_count += 1
		weapons.append({})
		grow_pending -= 1

	update_body()
	trim_trail()

	# 撞墙
	if head_pos.x < HEAD_RADIUS or head_pos.x > SCREEN_W - HEAD_RADIUS \
			or head_pos.y < HUD_H + HEAD_RADIUS or head_pos.y > SCREEN_H - HEAD_RADIUS:
		end_game("撞墙了")
		return

	# 撞到自己：只检查离蛇头有一段距离之后的身体节
	for i in range(SELF_HIT_START - 1, body_positions.size()):
		if head_pos.distance_to(body_positions[i]) < HEAD_RADIUS + BODY_RADIUS - 6.0:
			end_game("撞到自己了")
			return


# 根据路线计算每一节身体的位置：第 i 节在蛇头后面 (i+1) * SEGMENT_SPACING 的路程处
func update_body() -> void:
	body_positions.clear()
	if trail.is_empty():
		return
	var seg := 0
	for s in segment_count:
		var target := SEGMENT_SPACING * (s + 1)
		var walked := 0.0
		var p := head_pos
		var found := false
		var idx := trail.size() - 1
		while idx >= 0:
			var q := trail[idx]
			var d := p.distance_to(q)
			if walked + d >= target and d > 0.0:
				body_positions.append(p.lerp(q, (target - walked) / d))
				found = true
				break
			walked += d
			p = q
			idx -= 1
		if not found:
			# 路线不够长时，放在路线最旧的点上
			body_positions.append(trail[0])
	seg = seg


# 删掉身体用不到的旧路线点，防止路线越来越长
func trim_trail() -> void:
	var needed := SEGMENT_SPACING * (segment_count + 2)
	var walked := 0.0
	var p := head_pos
	var idx := trail.size() - 1
	while idx >= 0:
		walked += p.distance_to(trail[idx])
		p = trail[idx]
		if walked > needed:
			break
		idx -= 1
	if idx > 0:
		trail = trail.slice(idx)


# ---------- 敌人 ----------

# 在地图边缘随机选一个位置；离蛇头太近时返回 false
func random_edge_pos() -> Vector2:
	var pos := Vector2.ZERO
	match randi() % 4:
		0:
			pos = Vector2(randf_range(20, SCREEN_W - 20), HUD_H + 16)
		1:
			pos = Vector2(randf_range(20, SCREEN_W - 20), SCREEN_H - 16)
		2:
			pos = Vector2(16, randf_range(HUD_H + 20, SCREEN_H - 20))
		3:
			pos = Vector2(SCREEN_W - 16, randf_range(HUD_H + 20, SCREEN_H - 20))
	return pos


func unlocked(kind: String) -> bool:
	return game_time >= float(ENEMY_TYPES[kind]["unlock"])


# 生成一个指定种类的敌人。返回生成的敌人字典
func add_enemy(kind: String, pos: Vector2, target: String) -> Dictionary:
	var t: Dictionary = ENEMY_TYPES[kind]
	next_enemy_id += 1
	var e := {
		"pos": pos, "id": next_enemy_id, "kind": kind, "target": target,
		"hp": int(t["hp"]), "max_hp": int(t["hp"]), "radius": float(t["radius"]),
		"hit_cd": 0.0, "fire": 0.0, "flash": 0.0, "safe": 0.0,
	}
	if kind == "wall":
		e["fire"] = 2.0   # 出现后 2 秒开第一枪
	elif kind == "ranged":
		e["fire"] = 1.0
	enemies.append(e)
	return e


func count_kind(kind: String) -> int:
	var n := 0
	for e in enemies:
		if e["kind"] == kind:
			n += 1
	return n


func update_spawning(delta: float) -> void:
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_enemy()
		# 难度调整：前期刷怪慢一些，减少水晶前期掉血；随时间逐渐加快，后期仍有压力
		spawn_timer = max(0.45, 2.8 - game_time * 0.03)

	# 城墙型：到时间后每隔一段时间出现一个，数量有上限
	if unlocked("wall"):
		wall_timer -= delta
		if wall_timer <= 0.0:
			wall_timer = WALL_INTERVAL
			if count_kind("wall") < WALL_MAX:
				spawn_wall()

	# 首领：到时间后每隔一段时间出现一个，场上已有首领时不再出现
	if unlocked("boss"):
		if boss_spawned == 0:
			spawn_boss()
		else:
			boss_timer -= delta
			if boss_timer <= 0.0 and count_kind("boss") == 0:
				spawn_boss()


# 普通刷怪：按时间决定这次出现哪种敌人
func spawn_enemy() -> void:
	var pos := random_edge_pos()
	if pos.distance_to(head_pos) < 6 * CELL_SIZE:
		return
	var roll := randf()
	var kind := "normal"
	if unlocked("ranged") and roll < 0.08:
		kind = "ranged"
	elif unlocked("bomber") and roll < 0.17:
		kind = "bomber"
	elif unlocked("split") and roll < 0.28:
		kind = "split"
	elif unlocked("agile") and roll < 0.43:
		kind = "agile"
	var target := "crystal"
	if kind == "agile":
		target = "snake"   # 敏捷型主要追蛇
	elif kind == "normal" or kind == "split":
		# 大多数敌人去攻击水晶，少数追蛇
		target = "snake" if randf() < SNAKE_HUNTER_CHANCE else "crystal"
	add_enemy(kind, pos, target)


func spawn_wall() -> void:
	for attempt in 8:
		var pos := random_edge_pos()
		if pos.distance_to(head_pos) < 4 * CELL_SIZE:
			continue
		var near_wall := false
		for e in enemies:
			if e["kind"] == "wall" and pos.distance_to(e["pos"]) < 120.0:
				near_wall = true
		if near_wall:
			continue
		add_enemy("wall", pos, "crystal")
		return


func spawn_boss() -> void:
	var pos := random_edge_pos()
	# 首领比较大，离边缘再往里一点
	pos.x = clampf(pos.x, 36.0, SCREEN_W - 36.0)
	pos.y = clampf(pos.y, HUD_H + 36.0, SCREEN_H - 36.0)
	add_enemy("boss", pos, "crystal")
	boss_spawned += 1
	boss_timer = BOSS_INTERVAL


func update_enemies(delta: float) -> void:
	# 敌人比蛇慢，时间越久稍微快一点
	var base_speed: float = min(110.0, 65.0 + game_time * 0.4)
	for e in enemies:
		var kind: String = e["kind"]
		if e["hit_cd"] > 0.0:
			e["hit_cd"] -= delta
		if e["flash"] > 0.0:
			e["flash"] -= delta
		if e["safe"] > 0.0:
			e["safe"] -= delta
		var p: Vector2 = e["pos"]
		var spd: float = base_speed * float(ENEMY_TYPES[kind]["speed"])

		if kind == "wall":
			# 城墙型不能移动，定期朝水晶发射慢弹
			e["fire"] -= delta
			if e["fire"] <= 0.0:
				e["fire"] = WALL_FIRE_INTERVAL
				fire_enemy_shot(p, crystal_pos, WALL_SHOT_SPEED)
			continue

		if kind == "ranged":
			# 远程型先走到离水晶一段距离的位置，然后停下射击
			var dist := p.distance_to(crystal_pos)
			if dist > RANGED_RANGE:
				e["pos"] = p + (crystal_pos - p).normalized() * min(spd * delta, dist - RANGED_RANGE)
			else:
				e["fire"] -= delta
				if e["fire"] <= 0.0:
					e["fire"] = RANGED_FIRE_INTERVAL
					fire_enemy_shot(p, crystal_pos, RANGED_SHOT_SPEED)
			continue

		# 默认走向水晶；标记为追蛇的敌人走向蛇头
		var goal := head_pos if e["target"] == "snake" else crystal_pos
		if e["target"] != "snake":
			spd *= CRYSTAL_ATTACKER_SPEED
		var dir := (goal - p).normalized()
		e["pos"] = p + dir * spd * delta


func fire_enemy_shot(from: Vector2, to: Vector2, shot_speed: float) -> void:
	var dir := (to - from).normalized()
	enemy_shots.append({"pos": from, "dir": dir, "speed": shot_speed})


# 敌人的弹：打中水晶扣水晶 1 点生命；打中蛇（蛇头或身体）扣蛇 1 点生命
func update_enemy_shots(delta: float) -> void:
	for i in range(enemy_shots.size() - 1, -1, -1):
		var s := enemy_shots[i]
		var pos: Vector2 = s["pos"] + s["dir"] * float(s["speed"]) * delta
		s["pos"] = pos
		if pos.x < 0 or pos.x > SCREEN_W or pos.y < HUD_H or pos.y > SCREEN_H:
			enemy_shots.remove_at(i)
			continue
		if pos.distance_to(crystal_pos) < CRYSTAL_RADIUS + ENEMY_SHOT_RADIUS:
			enemy_shots.remove_at(i)
			damage_crystal(1)
			if game_over:
				return
			continue
		var hit_snake := head_pos.distance_to(pos) < HEAD_RADIUS + ENEMY_SHOT_RADIUS
		if not hit_snake:
			for b in body_positions:
				if b.distance_to(pos) < BODY_RADIUS + ENEMY_SHOT_RADIUS:
					hit_snake = true
					break
		if hit_snake:
			enemy_shots.remove_at(i)
			if invincible_timer <= 0.0:
				hurt_snake()
			if game_over:
				return


func damage_crystal(amount: int) -> void:
	crystal_hp -= amount
	crystal_flash = CRYSTAL_HIT_FLASH
	if crystal_hp <= 0:
		crystal_hp = 0
		end_game("水晶被摧毁了")


# 蛇和敌人相碰：蛇头撞到造成伤害，蛇不受伤；身体撞到会让蛇受伤，同时也伤害敌人。
# 普通敌人一次撞击就会死；坚硬的敌人（城墙、首领）一次撞击不会死，并且同一个敌人短时间内只会被撞一次
func check_collisions() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var e := enemies[i]
		var p: Vector2 = e["pos"]
		var r: float = e["radius"]
		var tough: bool = ENEMY_TYPES[e["kind"]]["tough"]
		if e["safe"] > 0.0:
			continue
		if head_pos.distance_to(p) < HEAD_RADIUS + r:
			if tough and e["hit_cd"] > 0.0:
				continue
			if tough:
				e["hit_cd"] = TOUGH_HIT_COOLDOWN
			damage_enemy(i, HEAD_DAMAGE)
			continue
		for b in body_positions:
			if b.distance_to(p) < BODY_RADIUS + r:
				if tough and e["hit_cd"] > 0.0:
					break
				if tough:
					e["hit_cd"] = TOUGH_HIT_COOLDOWN
				if invincible_timer <= 0.0:
					hurt_snake()
				damage_enemy(i, BODY_DAMAGE)
				break
		if game_over:
			return


# 敌人碰到水晶：扣水晶生命，这个敌人消失（不掉食物）。自爆型一次扣 3 点，首领扣 3 点
func check_crystal_hits() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var e := enemies[i]
		var p: Vector2 = e["pos"]
		if p.distance_to(crystal_pos) < CRYSTAL_RADIUS + float(e["radius"]):
			var dmg: int = ENEMY_TYPES[e["kind"]]["crystal"]
			enemies.remove_at(i)
			if dmg <= 0:
				continue
			damage_crystal(dmg)
			if game_over:
				return


func hurt_snake() -> void:
	hp -= 1
	invincible_timer = INVINCIBLE_TIME
	if hp <= 0:
		end_game("被敌人击败了")


# 对敌人造成伤害，血量归零时消灭它
func damage_enemy(index: int, amount: int) -> void:
	var e := enemies[index]
	e["hp"] -= amount
	e["flash"] = 0.12
	if e["hp"] <= 0:
		kill_enemy(index)


func kill_enemy(index: int) -> void:
	var e := enemies[index]
	var pos: Vector2 = e["pos"]
	var kind: String = e["kind"]
	var t: Dictionary = ENEMY_TYPES[kind]
	enemies.remove_at(index)
	kills += 1
	score += int(t["score"])
	var n: int = t["food"]
	for k in n:
		var offset := Vector2.ZERO if n == 1 else Vector2.from_angle(TAU * k / n) * 16.0
		foods.append(pos + offset)
	# 分裂型被消灭后变成两个更小、更快的小分裂体；小分裂体不会再分裂
	if kind == "split":
		var away := (pos - crystal_pos).normalized()
		if away == Vector2.ZERO:
			away = Vector2.RIGHT
		var side := Vector2(-away.y, away.x)
		for sgn in [-1.0, 1.0]:
			var child_pos: Vector2 = pos + side * 20.0 * sgn
			var child := add_enemy("small", child_pos, e["target"])
			child["safe"] = 0.4   # 刚分裂出来的一小段时间内不会被蛇撞到


func eat_food() -> void:
	for i in range(foods.size() - 1, -1, -1):
		var f := foods[i]
		var eaten := head_pos.distance_to(f) < HEAD_RADIUS + FOOD_RADIUS
		if not eaten:
			for b in body_positions:
				if b.distance_to(f) < BODY_RADIUS + FOOD_RADIUS:
					eaten = true
					break
		if eaten:
			foods.remove_at(i)
			grow_pending += 1
			score += 5
			xp += 1
			if xp >= xp_needed:
				xp -= xp_needed
				level_up()
				return


# ---------- 武器 ----------

func nearest_enemy(from: Vector2) -> int:
	var nearest := -1
	var best := INF
	for i in enemies.size():
		var d := from.distance_to(enemies[i]["pos"])
		if d < best:
			best = d
			nearest = i
	return nearest


func update_weapons(delta: float) -> void:
	for i in range(min(weapons.size(), body_positions.size())):
		var w := weapons[i]
		if w.is_empty():
			continue
		w["timer"] -= delta
		if w["timer"] > 0.0:
			continue
		var lv: int = w["level"]
		var from := body_positions[i]
		match w["type"]:
			"shot":
				w["timer"] = max(0.35, 1.1 - 0.15 * lv)
				var n := nearest_enemy(from)
				if n != -1 and from.distance_to(enemies[n]["pos"]) <= 12 * CELL_SIZE:
					fire_bullet(from, enemies[n]["pos"], false)
			"pierce":
				w["timer"] = max(0.6, 1.8 - 0.2 * lv)
				var n := nearest_enemy(from)
				if n != -1 and from.distance_to(enemies[n]["pos"]) <= 14 * CELL_SIZE:
					fire_bullet(from, enemies[n]["pos"], true)
			"pulse":
				w["timer"] = max(0.8, 2.2 - 0.25 * lv)
				do_pulse(from, (1.6 + 0.4 * lv) * CELL_SIZE)


func fire_bullet(from: Vector2, target: Vector2, pierce: bool) -> void:
	var dir := (target - from).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.from_angle(angle)
	bullets.append({"pos": from, "dir": dir, "pierce": pierce, "hit": []})


func do_pulse(center: Vector2, radius: float) -> void:
	pulses.append({"center": center, "radius": radius, "time": 0.25})
	for i in range(enemies.size() - 1, -1, -1):
		if center.distance_to(enemies[i]["pos"]) <= radius + float(enemies[i]["radius"]) - ENEMY_RADIUS:
			damage_enemy(i, WEAPON_DAMAGE)


func update_bullets(delta: float) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var b := bullets[i]
		var pos: Vector2 = b["pos"] + b["dir"] * BULLET_SPEED * delta
		b["pos"] = pos
		if pos.x < 0 or pos.x >= SCREEN_W or pos.y < HUD_H or pos.y >= SCREEN_H:
			bullets.remove_at(i)
			continue
		var removed := false
		for j in range(enemies.size() - 1, -1, -1):
			if pos.distance_to(enemies[j]["pos"]) > float(enemies[j]["radius"]) + 6.0:
				continue
			if b["pierce"]:
				var id: int = enemies[j]["id"]
				if b["hit"].has(id):
					continue
				b["hit"].append(id)
				damage_enemy(j, WEAPON_DAMAGE)
			else:
				damage_enemy(j, WEAPON_DAMAGE)
				bullets.remove_at(i)
				removed = true
				break
		if removed:
			continue


func update_pulses(delta: float) -> void:
	for i in range(pulses.size() - 1, -1, -1):
		pulses[i]["time"] -= delta
		if pulses[i]["time"] <= 0.0:
			pulses.remove_at(i)


func count_weapons() -> int:
	var n := 0
	for w in weapons:
		if not w.is_empty():
			n += 1
	return n


func count_empty_slots() -> int:
	return weapons.size() - count_weapons()


# ---------- 升级 ----------

func level_up() -> void:
	level += 1
	xp_needed += 2
	choosing_upgrade = true
	upgrade_options.clear()

	if count_empty_slots() > 0:
		upgrade_options.append({"kind": "equip", "type": WEAPON_TYPES[randi() % WEAPON_TYPES.size()]})
	else:
		upgrade_options.append({"kind": "grow", "type": ""})

	if count_weapons() > 0:
		upgrade_options.append({"kind": "upgrade", "type": ""})
	else:
		upgrade_options.append({"kind": "heal", "type": ""})

	var pool: Array[String] = ["grow", "speed", "heal"]
	pool.shuffle()
	for k in pool:
		if upgrade_options[0]["kind"] != k:
			upgrade_options.append({"kind": k, "type": ""})
			break

	for i in 3:
		upgrade_buttons[i].text = upgrade_text(upgrade_options[i])
	upgrade_title.text = "升级！等级 %d，选择一个强化" % level
	upgrade_panel.visible = true
	upgrade_buttons[0].grab_focus()


func upgrade_text(option: Dictionary) -> String:
	match option["kind"]:
		"equip":
			return "装武器：给一节空身体装上「%s」" % WEAPON_NAMES[option["type"]]
		"upgrade":
			return "强化已有武器：所有武器等级 +1"
		"grow":
			if count_empty_slots() == 0 and count_weapons() > 0:
				return "生长：身体变长 2 节（没有空位，先变长才能装武器）"
			return "生长：身体立刻变长 2 节"
		"speed":
			return "加速：蛇游得更快"
		"heal":
			return "回复：恢复 2 点生命"
	return option["kind"]


func choose_upgrade(index: int) -> void:
	if not choosing_upgrade:
		return
	match upgrade_options[index]["kind"]:
		"equip":
			for i in weapons.size():
				if weapons[i].is_empty():
					weapons[i] = make_weapon(upgrade_options[index]["type"])
					break
		"upgrade":
			for w in weapons:
				if not w.is_empty():
					w["level"] += 1
		"grow":
			grow_pending += 2
		"speed":
			speed = min(MAX_SPEED, speed + 20.0)
		"heal":
			hp = min(MAX_HP, hp + 2)
	choosing_upgrade = false
	upgrade_panel.visible = false
	update_hud()
	queue_redraw()


func _on_option1_pressed() -> void:
	choose_upgrade(0)

func _on_option2_pressed() -> void:
	choose_upgrade(1)

func _on_option3_pressed() -> void:
	choose_upgrade(2)


# ---------- 游戏结束 ----------

func end_game(reason: String) -> void:
	game_over = true
	game_over_label.text = "游戏结束：%s\n\n分数：%d\n存活时间：%s\n消灭敌人：%d\n等级：%d\n身体节数：%d\n武器数量：%d" % [
		reason, score, format_time(game_time), kills, level, segment_count, count_weapons()
	]
	game_over_panel.visible = true
	$UI/GameOverPanel/VBox/RestartButton.grab_focus()
	queue_redraw()


func _on_restart_button_pressed() -> void:
	start_game()


func _on_menu_button_pressed() -> void:
	get_tree().change_scene_to_file("res://menu.tscn")


func format_time(t: float) -> String:
	var total := int(t)
	return "%02d:%02d" % [total / 60, total % 60]


func update_hud() -> void:
	var hearts := ""
	for i in MAX_HP:
		hearts += "♥" if i < hp else "♡"
	hud_label.text = "分数 %d   时间 %s   生命 %s   水晶 %d/%d   等级 %d   经验 %d/%d   身体 %d   武器 %d/%d   消灭 %d" % [
		score, format_time(game_time), hearts, crystal_hp, CRYSTAL_MAX_HP, level, xp, xp_needed, segment_count,
		count_weapons(), segment_count, kills
	]


# ---------- 画面 ----------

func _draw() -> void:
	draw_rect(Rect2(0, 0, SCREEN_W, SCREEN_H), COLOR_BG)
	var x := 0.0
	while x <= SCREEN_W:
		draw_line(Vector2(x, HUD_H), Vector2(x, SCREEN_H), COLOR_GRID)
		x += CELL_SIZE
	var y := HUD_H
	while y <= SCREEN_H:
		draw_line(Vector2(0, y), Vector2(SCREEN_W, y), COLOR_GRID)
		y += CELL_SIZE
	draw_rect(Rect2(0, 0, SCREEN_W, HUD_H), COLOR_HUD)
	# 场地边框，方便看出墙在哪里
	draw_rect(Rect2(1, HUD_H + 1, SCREEN_W - 2, SCREEN_H - HUD_H - 2), Color(0.35, 0.38, 0.48), false, 2.0)

	draw_crystal()

	for p in pulses:
		var alpha: float = p["time"] / 0.25
		draw_circle(p["center"], p["radius"], Color(WEAPON_COLORS["pulse"], 0.18 * alpha))
		draw_arc(p["center"], p["radius"], 0, TAU, 40, Color(WEAPON_COLORS["pulse"], 0.8 * alpha), 2.0)

	for f in foods:
		draw_circle(f, FOOD_RADIUS, COLOR_FOOD)

	for e in enemies:
		draw_enemy(e)

	# 敌人发射的弹：红色圆点带亮边
	for s in enemy_shots:
		draw_circle(s["pos"], ENEMY_SHOT_RADIUS, Color(1.0, 0.25, 0.3))
		draw_arc(s["pos"], ENEMY_SHOT_RADIUS, 0, TAU, 16, Color(1.0, 0.8, 0.8), 1.5)

	for b in bullets:
		if b["pierce"]:
			var d: Vector2 = b["dir"]
			draw_line(b["pos"] - d * 10, b["pos"] + d * 10, WEAPON_COLORS["pierce"], 5.0)
		else:
			draw_circle(b["pos"], 6.0, WEAPON_COLORS["shot"])

	# 身体：从尾巴往前画
	for i in range(body_positions.size() - 1, -1, -1):
		var p := body_positions[i]
		var color := COLOR_BODY
		if invincible_timer > 0.0 and int(invincible_timer * 10) % 2 == 0:
			color = color.lightened(0.4)
		draw_circle(p, BODY_RADIUS, color)
		if i < weapons.size() and not weapons[i].is_empty():
			var w := weapons[i]
			draw_circle(p, BODY_RADIUS * 0.5, WEAPON_COLORS[w["type"]])
			for k in min(w["level"], 4):
				draw_circle(p + Vector2(-6 + k * 4, BODY_RADIUS - 3), 1.6, Color.WHITE)

	# 蛇头和眼睛
	var head_color := COLOR_HEAD
	if invincible_timer > 0.0 and int(invincible_timer * 10) % 2 == 0:
		head_color = head_color.lightened(0.4)
	draw_circle(head_pos, HEAD_RADIUS, head_color)
	var d := Vector2.from_angle(angle)
	var side := Vector2(-d.y, d.x)
	draw_circle(head_pos + d * 6 + side * 6, 3, Color.BLACK)
	draw_circle(head_pos + d * 6 - side * 6, 3, Color.BLACK)


func polygon_points(c: Vector2, r: float, n: int, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		pts.append(c + Vector2.from_angle(rot + TAU * k / n) * r)
	return pts


# 按种类画敌人：颜色和形状不同，方便区分
func draw_enemy(e: Dictionary) -> void:
	var p: Vector2 = e["pos"]
	var r: float = e["radius"]
	var kind: String = e["kind"]
	var color: Color = ENEMY_COLORS[kind]
	if e["flash"] > 0.0:
		color = color.lightened(0.6)
	match kind:
		"normal":
			draw_rect(Rect2(p - Vector2(r, r), Vector2(r * 2, r * 2)), color)
		"agile":
			var pts := polygon_points(p, r * 1.3, 3, 0.0)
			if e["target"] == "snake":
				pts = polygon_points(p, r * 1.3, 3, (head_pos - p).angle())
			draw_colored_polygon(pts, color)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0.5, 0.4, 0.0), 1.5)
		"split":
			var pts := polygon_points(p, r * 1.1, 6, PI / 6.0)
			draw_colored_polygon(pts, color)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[5], pts[0]]), Color(0.1, 0.4, 0.2), 2.0)
			# 中间一条裂缝，表示会裂开
			draw_line(p + Vector2(-2, -r * 0.8), p + Vector2(2, 0), Color(0.05, 0.2, 0.1), 2.0)
			draw_line(p + Vector2(2, 0), p + Vector2(-2, r * 0.8), Color(0.05, 0.2, 0.1), 2.0)
		"small":
			draw_circle(p, r, color)
			draw_arc(p, r, 0, TAU, 16, Color(0.1, 0.4, 0.2), 1.5)
		"bomber":
			draw_circle(p, r, color)
			draw_arc(p, r, 0, TAU, 24, Color(0.5, 0.15, 0.0), 2.0)
			# 中间的深色圆和上方的引线，像一颗炸弹
			draw_circle(p, r * 0.45, Color(0.25, 0.08, 0.02))
			draw_line(p + Vector2(0, -r * 0.4), p + Vector2(r * 0.4, -r * 1.2), Color(0.9, 0.8, 0.5), 2.0)
			draw_circle(p + Vector2(r * 0.45, -r * 1.25), 3.0, Color(1.0, 0.95, 0.4))
		"ranged":
			var pts := PackedVector2Array([p + Vector2(0, -r * 1.2), p + Vector2(r * 1.2, 0), p + Vector2(0, r * 1.2), p + Vector2(-r * 1.2, 0)])
			draw_colored_polygon(pts, color)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.8, 0.85, 1.0), 1.5)
			draw_circle(p, 3.5, Color(1.0, 0.4, 0.4))
		"wall":
			var rect := Rect2(p - Vector2(r, r * 0.8), Vector2(r * 2, r * 1.6))
			draw_rect(rect, color)
			draw_rect(rect, Color(0.25, 0.26, 0.30), false, 2.0)
			# 砖缝
			var mortar := Color(0.28, 0.29, 0.33)
			for row in 3:
				var yy := rect.position.y + rect.size.y * (row + 1) / 4.0
				draw_line(Vector2(rect.position.x, yy), Vector2(rect.end.x, yy), mortar, 1.5)
			for row in 4:
				var y0 := rect.position.y + rect.size.y * row / 4.0
				var y1 := rect.position.y + rect.size.y * (row + 1) / 4.0
				var xs := [0.5] if row % 2 == 0 else [0.25, 0.75]
				for fx in xs:
					var xx: float = rect.position.x + rect.size.x * fx
					draw_line(Vector2(xx, y0), Vector2(xx, y1), mortar, 1.5)
		"boss":
			draw_circle(p, r, color)
			draw_arc(p, r, 0, TAU, 40, Color(1.0, 0.8, 0.25), 3.0)
			# 头顶的小王冠
			var cy := p.y - r - 2.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(p.x - 14, cy), Vector2(p.x - 14, cy - 8), Vector2(p.x - 7, cy - 3),
				Vector2(p.x, cy - 12), Vector2(p.x + 7, cy - 3), Vector2(p.x + 14, cy - 8), Vector2(p.x + 14, cy)
			]), Color(1.0, 0.8, 0.25))
			# 眼睛
			draw_circle(p + Vector2(-9, -4), 5, Color.WHITE)
			draw_circle(p + Vector2(9, -4), 5, Color.WHITE)
			draw_circle(p + Vector2(-9, -4), 2.5, Color.BLACK)
			draw_circle(p + Vector2(9, -4), 2.5, Color.BLACK)

	# 血量较多的敌人显示血条
	if int(e["max_hp"]) >= 4:
		var bar_w: float = max(24.0, r * 2.0)
		var bar_y: float = p.y + r * (0.8 if kind == "wall" else 1.15) + 4.0
		if kind == "boss":
			bar_y = p.y + r + 6.0
		draw_rect(Rect2(p.x - bar_w / 2.0, bar_y, bar_w, 4.0), Color(0.05, 0.05, 0.08, 0.85))
		var ratio: float = clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
		draw_rect(Rect2(p.x - bar_w / 2.0, bar_y, bar_w * ratio, 4.0), Color(0.3, 0.9, 0.35) if ratio > 0.35 else Color(1.0, 0.45, 0.3))


# 画中央的水晶核心：青色菱形晶体，加一圈底座光环；被攻击时闪红
func draw_crystal() -> void:
	var c := crystal_pos
	var r := CRYSTAL_RADIUS
	var flash := crystal_flash > 0.0
	var main := Color(1.0, 0.35, 0.35) if flash else COLOR_CRYSTAL
	var light := Color(1.0, 0.75, 0.75) if flash else COLOR_CRYSTAL_LIGHT
	var dark := Color(0.7, 0.15, 0.15) if flash else COLOR_CRYSTAL_DARK
	# 底座光环，让水晶在地图上更显眼
	draw_circle(c, r + 14.0, Color(main, 0.12))
	draw_arc(c, r + 14.0, 0, TAU, 48, Color(main, 0.7), 2.0)
	# 菱形：上、右、下、左四个顶点
	var top := c + Vector2(0, -r * 1.3)
	var right := c + Vector2(r * 0.85, 0)
	var bottom := c + Vector2(0, r * 1.3)
	var left := c + Vector2(-r * 0.85, 0)
	draw_colored_polygon(PackedVector2Array([top, right, c, left]), main)
	draw_colored_polygon(PackedVector2Array([left, c, bottom]), dark)
	draw_colored_polygon(PackedVector2Array([c, right, bottom]), main.darkened(0.15))
	draw_colored_polygon(PackedVector2Array([top, c, left]), light)
	# 白色描边
	draw_polyline(PackedVector2Array([top, right, bottom, left, top]), Color(1, 1, 1, 0.9), 2.0)
	draw_line(top, bottom, Color(1, 1, 1, 0.35), 1.0)
	# 水晶下方的生命条
	var bar_w := 64.0
	var bar_y := c.y + r + 20.0
	draw_rect(Rect2(c.x - bar_w / 2.0, bar_y, bar_w, 6.0), Color(0.05, 0.05, 0.08, 0.8))
	var ratio := float(crystal_hp) / float(CRYSTAL_MAX_HP)
	var bar_color := COLOR_CRYSTAL if ratio > 0.3 else Color(1.0, 0.4, 0.3)
	draw_rect(Rect2(c.x - bar_w / 2.0, bar_y, bar_w * ratio, 6.0), bar_color)
