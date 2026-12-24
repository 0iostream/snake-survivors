extends Node2D

# 贪吃蛇幸存者 demo（自由移动版）
# 蛇头一直向前游，可以朝任意角度转。身体沿着蛇头走过的路线平滑地跟上来。
# 操作：按住 ← 或 A 向左转，按住 → 或 D 向右转；不按键盘时，蛇头会慢慢转向鼠标的位置。
# 敌人从地图边缘出现并朝蛇靠近。蛇头或身体碰到敌人会消灭它，敌人死亡掉落食物。
# 吃到食物蛇会变长并获得经验。每一节身体最多装一个武器，武器会自动攻击敌人。
# 死亡方式：撞墙、撞到自己、或者生命被敌人打光。

const CELL_SIZE := 32.0        # 参考尺寸：一“节”大约 32 像素
const SCREEN_W := 960.0
const SCREEN_H := 640.0
const HUD_H := 32.0            # 顶部状态栏高度，蛇不能进入

const HEAD_RADIUS := 14.0      # 蛇头半径
const BODY_RADIUS := 13.0      # 身体节半径
const SEGMENT_SPACING := 24.0  # 相邻两节中心之间的距离
const ENEMY_RADIUS := 12.0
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

# 自撞检查从第几节身体开始。紧跟在蛇头后面的几节不会造成自撞，转弯时不会误判
const SELF_HIT_START := 4

# 颜色
const COLOR_BG := Color(0.10, 0.11, 0.15)
const COLOR_GRID := Color(0.14, 0.15, 0.20)
const COLOR_HUD := Color(0.05, 0.05, 0.08)
const COLOR_HEAD := Color(0.55, 0.95, 0.45)
const COLOR_BODY := Color(0.25, 0.70, 0.35)
const COLOR_FOOD := Color(0.95, 0.35, 0.35)
const COLOR_ENEMY := Color(0.75, 0.40, 0.90)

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

var enemies: Array[Dictionary] = []   # pos（像素位置）
var foods: Array[Vector2] = []
var bullets: Array[Dictionary] = []   # pos、dir、pierce、hit（穿透子弹打过的敌人编号）
var pulses: Array[Dictionary] = []    # center、radius、time
var next_enemy_id := 0

var game_time := 0.0
var spawn_timer := 0.0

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
	head_pos = Vector2(SCREEN_W / 2.0, (SCREEN_H + HUD_H) / 2.0)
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
	foods.clear()
	bullets.clear()
	pulses.clear()
	game_time = 0.0
	spawn_timer = 1.0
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

	steer(delta)
	move_head(delta)
	if game_over:
		return

	update_enemies(delta)
	check_collisions()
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

func update_spawning(delta: float) -> void:
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_enemy()
		spawn_timer = max(0.4, 2.0 - game_time * 0.02)


func spawn_enemy() -> void:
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
	if pos.distance_to(head_pos) < 6 * CELL_SIZE:
		return
	next_enemy_id += 1
	enemies.append({"pos": pos, "id": next_enemy_id})


func update_enemies(delta: float) -> void:
	# 敌人比蛇慢，时间越久稍微快一点
	var enemy_speed: float = min(110.0, 65.0 + game_time * 0.4)
	for e in enemies:
		var p: Vector2 = e["pos"]
		var dir := (head_pos - p).normalized()
		e["pos"] = p + dir * enemy_speed * delta


# 蛇和敌人相碰：蛇头撞到直接消灭；身体被撞到会受伤，敌人也一起被消灭
func check_collisions() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var p: Vector2 = enemies[i]["pos"]
		if head_pos.distance_to(p) < HEAD_RADIUS + ENEMY_RADIUS:
			kill_enemy(i)
			continue
		for b in body_positions:
			if b.distance_to(p) < BODY_RADIUS + ENEMY_RADIUS:
				kill_enemy(i)
				if invincible_timer <= 0.0:
					hurt_snake()
				break


func hurt_snake() -> void:
	hp -= 1
	invincible_timer = INVINCIBLE_TIME
	if hp <= 0:
		end_game("被敌人击败了")


func kill_enemy(index: int) -> void:
	var pos: Vector2 = enemies[index]["pos"]
	enemies.remove_at(index)
	kills += 1
	score += 10
	foods.append(pos)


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
		if center.distance_to(enemies[i]["pos"]) <= radius:
			kill_enemy(i)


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
			if pos.distance_to(enemies[j]["pos"]) > ENEMY_RADIUS + 6.0:
				continue
			if b["pierce"]:
				var id: int = enemies[j]["id"]
				if b["hit"].has(id):
					continue
				b["hit"].append(id)
				kill_enemy(j)
			else:
				kill_enemy(j)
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
	hud_label.text = "分数 %d   时间 %s   生命 %s   等级 %d   经验 %d/%d   身体 %d   武器 %d/%d   消灭 %d" % [
		score, format_time(game_time), hearts, level, xp, xp_needed, segment_count,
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

	for p in pulses:
		var alpha: float = p["time"] / 0.25
		draw_circle(p["center"], p["radius"], Color(WEAPON_COLORS["pulse"], 0.18 * alpha))
		draw_arc(p["center"], p["radius"], 0, TAU, 40, Color(WEAPON_COLORS["pulse"], 0.8 * alpha), 2.0)

	for f in foods:
		draw_circle(f, FOOD_RADIUS, COLOR_FOOD)

	for e in enemies:
		var p: Vector2 = e["pos"]
		draw_rect(Rect2(p - Vector2(ENEMY_RADIUS, ENEMY_RADIUS), Vector2(ENEMY_RADIUS * 2, ENEMY_RADIUS * 2)), COLOR_ENEMY)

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
