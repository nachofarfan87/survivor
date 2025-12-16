# res://scripts/enemy.gd
extends CharacterBody2D

@export var speed := 120.0
@export var hp := 20
@export var xp_drop := 3

@export var debug_enemy := true
@export var debug_risk := false

# ✅ En tu Enemy.tscn: asigná esto a "ColorRect"
@export var visual_path: NodePath = NodePath("ColorRect")

# Para split (clonar la misma escena)
var spawn_scene: PackedScene = null
var split_generation: int = 0
@export var max_split_generation := 1

# Mutaciones activas
var mutations: Array[String] = []

# Parámetros de mutaciones
var damage_taken_mult := 1.0
var extra_speed_mult := 1.0
var explosive_radius := 120.0
var explosive_damage := 12

var target: Node2D

@onready var _visual: CanvasItem = _resolve_visual()

func _ready() -> void:
	add_to_group("enemy")

	if debug_enemy:
		print("✅ ENEMY.gd activo | node=", name, " | scene=", get_scene_file_path())

	var hitbox := get_node_or_null("Hitbox")
	if hitbox:
		hitbox.add_to_group("enemy_hitbox")

	var hurtbox := get_node_or_null("Hurtbox")
	if hurtbox:
		hurtbox.add_to_group("enemy_hurtbox")

	_apply_mutation_effects()
	_apply_visuals()

func _resolve_visual() -> CanvasItem:
	# 1) Si visual_path está bien, usarlo
	if visual_path != NodePath("") and has_node(visual_path):
		var v := get_node(visual_path)
		if v is CanvasItem:
			return v as CanvasItem

	# 2) fallback: ColorRect típico
	var cr := get_node_or_null("ColorRect")
	if cr and cr is CanvasItem:
		return cr as CanvasItem

	# 3) fallback: Sprite2D típico
	var s := get_node_or_null("Sprite2D")
	if s and s is CanvasItem:
		return s as CanvasItem

	# 4) último fallback
	return self

func setup_difficulty(speed_mult: float, hp_mult: float) -> void:
	speed = speed * max(speed_mult, 0.05)
	hp = int(round(float(hp) * max(hp_mult, 0.05)))
	_apply_mutation_effects()
	_apply_visuals()

func set_target(t: Node2D) -> void:
	target = t

# -------------------------
# Mutations API
# -------------------------
func add_mutation(m: String) -> void:
	if m == "" or mutations.has(m):
		return
	mutations.append(m)
	_apply_mutation_effects()
	_apply_visuals()

func get_mutations_debug() -> String:
	return ",".join(mutations)

func _apply_mutation_effects() -> void:
	damage_taken_mult = 1.0
	extra_speed_mult = 1.0

	explosive_radius = 120.0
	explosive_damage = 12

	for m in mutations:
		match m:
			"armored":
				damage_taken_mult *= 0.65
				hp = int(round(float(hp) * 1.15))
			"rabid":
				extra_speed_mult *= 1.35
			_:
				pass

func _apply_visuals() -> void:
	if _visual == null:
		return

	_visual.modulate = Color(1, 1, 1, 1)
	_visual.scale = Vector2.ONE

	for m in mutations:
		match m:
			"explosive":
				_visual.modulate = _visual.modulate * Color(1.15, 0.75, 0.75, 1.0)
			"armored":
				_visual.modulate = _visual.modulate * Color(0.80, 0.90, 1.15, 1.0)
				_visual.scale *= 1.08
			"rabid":
				_visual.modulate = _visual.modulate * Color(0.85, 1.15, 0.85, 1.0)
				_visual.scale *= 0.97
			"split":
				_visual.modulate = _visual.modulate * Color(1.10, 0.90, 1.20, 1.0)
			_:
				pass

	_visual.modulate.r = clamp(_visual.modulate.r, 0.0, 1.3)
	_visual.modulate.g = clamp(_visual.modulate.g, 0.0, 1.3)
	_visual.modulate.b = clamp(_visual.modulate.b, 0.0, 1.3)
	_visual.modulate.a = 1.0

# -------------------------
# Movement / Combat
# -------------------------
func _physics_process(_delta: float) -> void:
	if target == null:
		return
	var dir := (target.global_position - global_position).normalized()
	velocity = dir * speed * extra_speed_mult
	move_and_slide()

func take_damage(amount: int) -> void:
	var final_amount := int(round(float(amount) * damage_taken_mult))
	final_amount = max(final_amount, 1)

	hp -= final_amount
	if hp <= 0:
		die()

func die() -> void:
	if debug_enemy:
		print("💀 die() | mutations=", get_mutations_debug())

	# ✅ Riesgo
	var rm := get_node_or_null("/root/RiskManager")
	if rm and rm.has_method("on_enemy_killed"):
		rm.on_enemy_killed(1)
		if debug_risk:
			print("[RISK] enemy_killed -> +risk")

	# ✅ Explosive
	if mutations.has("explosive"):
		_explode_on_death()

	# ✅ Split
	if mutations.has("split"):
		_try_split()

	# XP normal
	var main := get_tree().current_scene
	if main and main.has_method("spawn_xp"):
		main.spawn_xp(global_position, xp_drop)

	queue_free()

func _explode_on_death() -> void:
	if target == null:
		return

	var d2 := global_position.distance_squared_to(target.global_position)
	if d2 <= explosive_radius * explosive_radius:
		if target.has_method("take_damage"):
			target.take_damage(explosive_damage)

func _try_split() -> void:
	if spawn_scene == null:
		return
	if split_generation >= max_split_generation:
		return
	if target == null:
		return

	for i in range(2):
		var child := spawn_scene.instantiate()
		if child == null:
			continue

		var offset := Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0))
		child.global_position = global_position + offset

		if child.has_method("set_target"):
			child.set_target(target)

		if "spawn_scene" in child:
			child.spawn_scene = spawn_scene
		if "split_generation" in child:
			child.split_generation = split_generation + 1

		# heredar mutaciones menos split (evita cascada)
		if child.has_method("add_mutation"):
			for m in mutations:
				if m != "split":
					child.add_mutation(m)

		# stats de hijos: más débiles
		if "hp" in child:
			child.hp = int(round(float(hp) * 0.45))
		if "speed" in child:
			child.speed = float(speed) * 1.10
		if "xp_drop" in child:
			child.xp_drop = max(1, int(round(float(xp_drop) * 0.60)))

		get_tree().current_scene.add_child(child)
