# res://scripts/player.gd
extends CharacterBody2D

signal level_up(level: int)

@export var move_speed := 220.0
@export var max_hp := 100
@export var invuln_time := 0.35
@export var contact_damage := 10

# Disparo
@export var bullet_scene: PackedScene = preload("res://scenes/Bullet.tscn")
@export var fire_interval := 0.55
@export var shoot_range := 420.0
@export var bullet_speed := 650.0
@export var bullet_damage := 10
@export var bullet_life_time := 1.2

# XP / Level
@export var xp_to_level_base := 10
@export var xp_to_level_growth := 6

# Debug opcional
@export var debug_xp := false
@export var debug_risk := false

var hp := 100
var invuln := 0.0

var level := 1
var xp := 0
var xp_to_next := 10

@onready var shoot_timer: Timer = Timer.new()
@onready var pickup_area: Area2D = get_node_or_null("PickupArea")

func _ready() -> void:
	hp = max_hp
	xp_to_next = _calc_xp_to_next()

	# ✅ Auto-disparo (estable)
	shoot_timer.one_shot = false
	shoot_timer.wait_time = fire_interval
	shoot_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(shoot_timer)
	shoot_timer.timeout.connect(_auto_shoot)
	shoot_timer.start()

	# ✅ Pickup XP (necesita un Area2D hijo llamado PickupArea)
	if pickup_area:
		# Aseguramos que el área esté monitoreando
		pickup_area.monitoring = true
		pickup_area.monitorable = true
		pickup_area.process_mode = Node.PROCESS_MODE_PAUSABLE
		pickup_area.area_entered.connect(_on_pickup_area_entered)

func _physics_process(delta: float) -> void:
	var input_dir = Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
	).normalized()

	velocity = input_dir * move_speed
	move_and_slide()

	if invuln > 0.0:
		invuln -= delta

func take_damage(amount: int) -> void:
	if invuln > 0.0:
		return
	hp -= amount
	invuln = invuln_time
	if hp <= 0:
		queue_free()

# -------------------------
# XP / Level Up
# -------------------------
func add_xp(amount: int) -> void:
	xp += amount

	if debug_xp:
		print("[XP] +", amount, " | xp=", xp, "/", xp_to_next, " | level=", level)

	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = _calc_xp_to_next()

		# ✅ RIESGO: subir nivel suma riesgo (1 por nivel, o más si lo configuraste)
		if Engine.has_singleton("RiskManager"):
			# por si lo registraste como AutoLoad con ese nombre
			var rm = Engine.get_singleton("RiskManager")
			if rm and rm.has_method("on_level_up"):
				rm.on_level_up(1)
				if debug_risk:
					print("[RISK] level_up -> +risk (lvl=", level, ")")
		elif has_node("/root/RiskManager"):
			# forma estándar de AutoLoad
			(get_node("/root/RiskManager") as Node).call("on_level_up", 1)
			if debug_risk:
				print("[RISK] level_up -> +risk (lvl=", level, ")")

		if debug_xp:
			print("[LEVEL UP] level=", level, " next=", xp_to_next, " remaining_xp=", xp)

		level_up.emit(level)

func _calc_xp_to_next() -> int:
	return xp_to_level_base + (level - 1) * xp_to_level_growth

# -------------------------
# Auto-disparo
# -------------------------
func _auto_shoot() -> void:
	# Si está pausado, no dispares (evita estados raros)
	if get_tree().paused:
		return

	var enemy := _get_nearest_enemy()
	if enemy == null:
		return

	var d2 := global_position.distance_squared_to(enemy.global_position)
	if d2 > shoot_range * shoot_range:
		return

	var b = bullet_scene.instantiate()
	get_parent().add_child(b)
	b.global_position = global_position

	if "dir" in b:
		b.dir = (enemy.global_position - global_position).normalized()

	if b.has_method("setup"):
		b.setup(
			(enemy.global_position - global_position).normalized(),
			bullet_speed,
			bullet_damage,
			bullet_life_time
		)

func _get_nearest_enemy() -> Node2D:
	var nearest: Node2D = null
	var best_d2 := INF

	for n in get_tree().get_nodes_in_group("enemy"):
		if n is Node2D:
			var d2 = global_position.distance_squared_to(n.global_position)
			if d2 < best_d2:
				best_d2 = d2
				nearest = n

	return nearest

# -------------------------
# XP Pickup
# -------------------------
func _on_pickup_area_entered(a: Area2D) -> void:
	if a == null:
		return

	# Evitar errores si se disparó durante pausa / cierre
	if a.has_method("consume"):
		a.consume(self)
