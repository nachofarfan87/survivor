# res://scripts/enemy_spawner.gd
extends Node
class_name EnemySpawner

@export var enemy_scene: PackedScene
@export var player_path: NodePath

@export var base_spawn_interval := 1.20
@export var min_spawn_interval := 0.25

@export var spawn_radius_min := 520.0
@export var spawn_radius_max := 760.0

@export var tier_spawn_mult := [1.00, 1.25, 1.55, 1.90, 2.40]
@export var tier_speed_mult := [1.00, 1.10, 1.20, 1.35, 1.55]
@export var tier_hp_mult    := [1.00, 1.10, 1.25, 1.45, 1.70]

@export var mutation_chance := [0.00, 0.00, 0.20, 0.35, 0.55]
@export var second_mutation_chance_tier4 := 0.25
@export var mutation_pool := ["explosive", "split", "armored", "rabid"]
@export var force_mutations_debug := false

# Balance mutaciones 3–4 min
@export var mutation_unlock_time := 180.0
@export var mutation_full_time   := 240.0

# Catástrofes
@export var catastrophe_duration_90 := 8.0
@export var catastrophe_duration_95 := 10.0
@export var catastrophe_duration_100 := 12.0

@export var catastrophe_spawn_mult := 2.2
@export var catastrophe_burst_count := 8
@export var catastrophe_burst_interval := 0.06

@export var debug_spawner := false

var _player: Node2D
var _timer: Timer
var _tier: int = 0

var _catastrophe_active: bool = false
var _catastrophe_end_time: float = 0.0
var _burst_left: int = 0
var _burst_timer: Timer

func _ready() -> void:
	_player = get_node_or_null(player_path) as Node2D

	_timer = Timer.new()
	_timer.one_shot = false
	_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_timer)
	_timer.timeout.connect(_spawn_one)

	_burst_timer = Timer.new()
	_burst_timer.one_shot = false
	_burst_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_burst_timer)
	_burst_timer.timeout.connect(_on_burst_tick)

	# ✅ Conectar RM (autoload)
	RM.risk_tier_changed.connect(_on_risk_tier_changed)
	RM.catastrophe_triggered.connect(_on_catastrophe_triggered)

	_tier = int(RM.tier)
	_apply_tier_settings(_tier)
	_timer.start()

func _process(_delta: float) -> void:
	if _catastrophe_active and Time.get_ticks_msec() / 1000.0 >= _catastrophe_end_time:
		_catastrophe_active = false
		_apply_tier_settings(_tier)
		if debug_spawner:
			print("[CATA] end")

func _on_risk_tier_changed(new_tier: int, _old_tier: int) -> void:
	_tier = clamp(new_tier, 0, 4)
	_apply_tier_settings(_tier)

func _on_catastrophe_triggered(level: int) -> void:
	var dur: float = catastrophe_duration_90
	if level >= 100:
		dur = catastrophe_duration_100
	elif level >= 95:
		dur = catastrophe_duration_95

	_catastrophe_active = true
	_catastrophe_end_time = (Time.get_ticks_msec() / 1000.0) + dur

	_burst_left = catastrophe_burst_count
	_burst_timer.wait_time = catastrophe_burst_interval
	_burst_timer.start()

	_apply_tier_settings(_tier)

	if debug_spawner:
		print("[CATA] start level=", level, " dur=", dur, " burst=", catastrophe_burst_count)

func _on_burst_tick() -> void:
	if !_catastrophe_active:
		_burst_timer.stop()
		return
	if _burst_left <= 0:
		_burst_timer.stop()
		return

	_burst_left -= 1
	_spawn_one()

func _apply_tier_settings(t: int) -> void:
	var spawn_mult: float = float(_get_array_value(tier_spawn_mult, t, 1.0))
	if _catastrophe_active:
		spawn_mult *= catastrophe_spawn_mult

	var new_interval: float = base_spawn_interval / max(spawn_mult, 0.01)
	new_interval = max(min_spawn_interval, new_interval)
	_timer.wait_time = new_interval

	if debug_spawner:
		print("[SPAWNER] tier=", t, " interval=", _timer.wait_time, " cata=", _catastrophe_active)

func _spawn_one() -> void:
	if enemy_scene == null:
		return
	if _player == null:
		_player = get_node_or_null(player_path) as Node2D
		if _player == null:
			return

	var enemy := enemy_scene.instantiate()
	if enemy == null:
		return

	var pos := _random_ring_pos(_player.global_position, spawn_radius_min, spawn_radius_max)
	enemy.global_position = pos

	if enemy.has_method("set_target"):
		enemy.set_target(_player)

	var s_mult: float = float(_get_array_value(tier_speed_mult, _tier, 1.0))
	var h_mult: float = float(_get_array_value(tier_hp_mult, _tier, 1.0))

	if enemy.has_method("setup_difficulty"):
		enemy.setup_difficulty(s_mult, h_mult)
	else:
		if "speed" in enemy:
			enemy.speed = float(enemy.speed) * s_mult
		if "hp" in enemy:
			enemy.hp = int(round(float(enemy.hp) * h_mult))

	_apply_mutations(enemy)

	if "spawn_scene" in enemy:
		enemy.spawn_scene = enemy_scene

	get_tree().current_scene.add_child(enemy)

func _apply_mutations(enemy: Node) -> void:
	if force_mutations_debug:
		var dm: String = _pick_mutation("")
		if enemy.has_method("add_mutation"):
			enemy.add_mutation(dm)
		return

	var base_chance: float = float(_get_array_value(mutation_chance, _tier, 0.0))
	var chance: float = base_chance
	var two_chance: float = second_mutation_chance_tier4 if _tier >= 4 else 0.0

	if _catastrophe_active:
		chance = 1.0
		two_chance = 0.60
	else:
		var elapsed := float(RM.get_elapsed_seconds())
		if elapsed <= mutation_unlock_time:
			chance = 0.0
		elif elapsed >= mutation_full_time:
			chance = base_chance
		else:
			var t := inverse_lerp(mutation_unlock_time, mutation_full_time, elapsed)
			chance = lerp(0.0, base_chance, t)

	if randf() > chance:
		return

	var m1: String = _pick_mutation("")
	if enemy.has_method("add_mutation"):
		enemy.add_mutation(m1)

	if randf() < two_chance:
		var m2: String = _pick_mutation(m1)
		if enemy.has_method("add_mutation"):
			enemy.add_mutation(m2)

func _pick_mutation(exclude: String) -> String:
	if mutation_pool.is_empty():
		return "explosive"

	var tries := 6
	while tries > 0:
		var m: String = String(mutation_pool[randi() % mutation_pool.size()])
		if m != exclude:
			return m
		tries -= 1

	return String(mutation_pool[0])

func _random_ring_pos(center: Vector2, rmin: float, rmax: float) -> Vector2:
	var r := randf_range(rmin, rmax)
	var a := randf() * TAU
	return center + Vector2(cos(a), sin(a)) * r

func _get_array_value(arr: Array, idx: int, fallback):
	if idx >= 0 and idx < arr.size():
		return arr[idx]
	return fallback
