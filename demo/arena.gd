extends Node2D
## RunForge free demo: a tiny survivor-like arena.
## Move with WASD or arrows. You fire at the nearest enemy automatically.
## Kill enemies, collect green XP gems, and pick upgrades when you level up.
## Everything upgrade-related goes through the RunManager autoload.

const POOL: RFUpgradePool = preload("res://demo/data/demo_pool.tres")
const SCHEMA: RFStatSchema = preload("res://demo/data/stat_schema.tres")
const XP_CURVE: RFXpCurve = preload("res://demo/data/xp_curve.tres")

const ARENA := Rect2(-900, -600, 1800, 1200)
const PLAYER_RADIUS := 14.0
const ENEMY_RADIUS := 13.0
const ORBIT_DISTANCE := 70.0
const ORBIT_RADIUS := 10.0

## Data used for new runs. Subclasses (like the Pro demo) swap these.
var pool: RFUpgradePool = POOL
var schema: RFStatSchema = SCHEMA
var xp_curve: RFXpCurve = XP_CURVE

var stats: RFStatBlock
var player_pos := Vector2.ZERO
var hp := 100.0
var alive := true
var elapsed := 0.0
var kills := 0

var enemies: Array[Dictionary] = []      # {pos, hp, speed, hit_cd}
var bullets: Array[Dictionary] = []      # {pos, vel, life}
var gems: Array[Dictionary] = []         # {pos, xp}
var orbit_count := 0
var orbit_angle := 0.0

var _fire_cd := 0.0
var _spawn_cd := 0.0
var _hurt_cd := 0.0
var _camera := Camera2D.new()
var _hud := Label.new()
var _end_label := Label.new()


func _ready() -> void:
	add_child(_camera)
	_hud.position = Vector2(16, 12)
	_hud.add_theme_font_size_override("font_size", 16)
	$UI.add_child(_hud)
	$UI.move_child(_hud, 0)
	_end_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.add_theme_font_size_override("font_size", 28)
	_end_label.visible = false
	$UI.add_child(_end_label)
	RunManager.run_ended.connect(_on_run_ended)
	_start()


func _start() -> void:
	enemies.clear()
	bullets.clear()
	gems.clear()
	orbit_count = 0
	elapsed = 0.0
	kills = 0
	player_pos = Vector2.ZERO
	alive = true
	_end_label.visible = false
	var run := _begin_run()
	stats = run.stats
	hp = stats.get_value(&"max_hp")
	# Taking more max HP also heals that much.
	stats.stat_changed.connect(func(stat: StringName, old: float, new: float) -> void:
		if stat == &"max_hp" and new > old:
			hp += new - old
		hp = minf(hp, stats.get_value(&"max_hp")))


## Starts (or resumes) the run. Override to resume a saved run instead.
func _begin_run() -> RFRunState:
	return RunManager.start_run(pool, schema, xp_curve, -1, self)


# --- Called by upgrade effects (run.context is this node) -------------------

func add_orbiter() -> void:
	orbit_count += 1


func clear_orbiters() -> void:
	orbit_count = 0


func heal(amount: float) -> void:
	hp = minf(hp + amount, stats.get_value(&"max_hp"))


# --- Game loop --------------------------------------------------------------

func _process(delta: float) -> void:
	if not alive:
		if Input.is_physical_key_pressed(KEY_R):
			_start()
		queue_redraw()
		return
	elapsed += delta
	_move_player(delta)
	_spawn_enemies(delta)
	_shoot(delta)
	_update_bullets(delta)
	_update_enemies(delta)
	_update_orbiters(delta)
	_collect_gems(delta)
	hp = minf(hp + stats.get_value(&"regen") * delta, stats.get_value(&"max_hp"))
	_camera.position = player_pos
	_update_hud()
	queue_redraw()


func _move_player(delta: float) -> void:
	var dir := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	if dir == Vector2.ZERO:
		dir = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).normalized()
	player_pos += dir * stats.get_value(&"move_speed") * delta
	player_pos = player_pos.clamp(ARENA.position, ARENA.end)


func _spawn_enemies(delta: float) -> void:
	_spawn_cd -= delta
	if _spawn_cd > 0.0:
		return
	# Spawns speed up over time.
	_spawn_cd = maxf(0.18, 1.1 - elapsed * 0.01)
	var angle := randf() * TAU
	var pos := player_pos + Vector2.from_angle(angle) * 720.0
	enemies.append({
		"pos": pos.clamp(ARENA.position, ARENA.end),
		"hp": 12.0 + elapsed * 0.25,
		"speed": randf_range(70.0, 110.0) + elapsed * 0.3,
		"hit_cd": 0.0,
	})


func _shoot(delta: float) -> void:
	_fire_cd -= delta
	if _fire_cd > 0.0 or enemies.is_empty():
		return
	_fire_cd = 1.0 / stats.get_value(&"fire_rate")
	var target := _nearest_enemy()
	var base_dir := (target["pos"] - player_pos).normalized() as Vector2
	var count := stats.get_int(&"projectile_count")
	var spread := deg_to_rad(10.0)
	for i in count:
		var offset := (i - (count - 1) / 2.0) * spread
		bullets.append({
			"pos": player_pos,
			"vel": base_dir.rotated(offset) * stats.get_value(&"projectile_speed"),
			"life": 1.6,
		})


func _nearest_enemy() -> Dictionary:
	var best: Dictionary = enemies[0]
	var best_d := INF
	for e in enemies:
		var d := player_pos.distance_squared_to(e["pos"])
		if d < best_d:
			best_d = d
			best = e
	return best


func _update_bullets(delta: float) -> void:
	var dmg := stats.get_value(&"damage")
	for b in bullets:
		b["pos"] += b["vel"] * delta
		b["life"] -= delta
		for e in enemies:
			if e["hp"] > 0.0 and b["pos"].distance_to(e["pos"]) < ENEMY_RADIUS + 4.0:
				e["hp"] -= dmg
				b["life"] = 0.0
				break
	bullets = bullets.filter(func(b): return b["life"] > 0.0)


func _update_enemies(delta: float) -> void:
	_hurt_cd -= delta
	for e in enemies:
		var to_player: Vector2 = player_pos - e["pos"]
		e["pos"] += to_player.normalized() * e["speed"] * delta
		e["hit_cd"] -= delta
		if to_player.length() < PLAYER_RADIUS + ENEMY_RADIUS and _hurt_cd <= 0.0:
			hp -= 10.0
			_hurt_cd = 0.5
	for e in enemies:
		if e["hp"] <= 0.0:
			kills += 1
			gems.append({"pos": e["pos"], "xp": 1})
	enemies = enemies.filter(func(e): return e["hp"] > 0.0)
	if hp <= 0.0:
		alive = false
		RunManager.end_run({"time": elapsed, "kills": kills})


func _update_orbiters(delta: float) -> void:
	if orbit_count == 0:
		return
	orbit_angle += stats.get_value(&"orbit_speed") * delta
	for i in orbit_count:
		var p := _orbiter_pos(i)
		for e in enemies:
			if e["hit_cd"] <= 0.0 and p.distance_to(e["pos"]) < ORBIT_RADIUS + ENEMY_RADIUS:
				e["hp"] -= stats.get_value(&"damage") * 0.8
				e["hit_cd"] = 0.35


func _orbiter_pos(i: int) -> Vector2:
	return player_pos + Vector2.from_angle(orbit_angle + TAU * i / orbit_count) * ORBIT_DISTANCE


func _collect_gems(delta: float) -> void:
	var radius := stats.get_value(&"pickup_radius")
	var collected := 0
	for g in gems:
		var d := player_pos.distance_to(g["pos"])
		if d < radius:
			g["pos"] = g["pos"].move_toward(player_pos, 600.0 * delta)
		if d < PLAYER_RADIUS + 6.0:
			collected += g["xp"]
			g["xp"] = 0
	gems = gems.filter(func(g): return g["xp"] > 0)
	if collected > 0:
		RunManager.add_xp(collected)


func _update_hud() -> void:
	var run := RunManager.run
	if run == null:
		return
	var lines := [
		"HP %d / %d" % [ceili(hp), stats.get_int(&"max_hp")],
		"Level %d   XP %d / %d" % [run.level, run.xp, run.xp_to_next()],
		"Time %ds   Kills %d   Seed %d" % [int(elapsed), kills, run.run_seed],
		"",
		"Damage %.1f   Fire rate %.2f/s   Shots %d" % [stats.get_value(&"damage"), stats.get_value(&"fire_rate"), stats.get_int(&"projectile_count")],
		"Speed %d   Pickup %d   Regen %.1f/s" % [stats.get_int(&"move_speed"), stats.get_int(&"pickup_radius"), stats.get_value(&"regen")],
	]
	var owned: PackedStringArray = []
	for id in run.stacks:
		var u := run.get_owned_def(id)
		if u and u.id != &"snack":
			owned.append("%s %d" % [u.display_name, run.stacks[id]])
	if not owned.is_empty():
		lines.append("")
		lines.append(", ".join(owned))
	_hud.text = "\n".join(lines)


func _on_run_ended(result: Dictionary) -> void:
	_end_label.text = "YOU FELL\nLevel %d   %ds   %d kills\n\nPress R to start a new run" % [result["level"], int(result.get("time", 0)), int(result.get("kills", 0))]
	_end_label.visible = true


func _draw() -> void:
	draw_rect(ARENA, Color(0.08, 0.08, 0.1))
	for x in range(int(ARENA.position.x), int(ARENA.end.x) + 1, 100):
		draw_line(Vector2(x, ARENA.position.y), Vector2(x, ARENA.end.y), Color(1, 1, 1, 0.04))
	for y in range(int(ARENA.position.y), int(ARENA.end.y) + 1, 100):
		draw_line(Vector2(ARENA.position.x, y), Vector2(ARENA.end.x, y), Color(1, 1, 1, 0.04))
	draw_rect(ARENA, Color(1, 1, 1, 0.2), false, 2.0)
	for g in gems:
		draw_circle(g["pos"], 5.0, Color("#59ff8a"))
	for e in enemies:
		draw_circle(e["pos"], ENEMY_RADIUS, Color("#e0475b"))
	for b in bullets:
		draw_circle(b["pos"], 4.0, Color("#ffe066"))
	for i in orbit_count:
		draw_circle(_orbiter_pos(i), ORBIT_RADIUS, Color("#7fd4ff"))
	var body := Color("#f2f2f2") if _hurt_cd <= 0.3 else Color("#ff8080")
	draw_circle(player_pos, PLAYER_RADIUS, body if alive else Color(0.4, 0.4, 0.4))
	draw_circle(player_pos, stats.get_value(&"pickup_radius") if stats else 0.0, Color(0.35, 1, 0.55, 0.05))
