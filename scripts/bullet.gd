# res://scripts/bullet.gd
extends Area2D

var speed := 650.0
var damage := 10
var life_time := 1.2
var dir := Vector2.RIGHT

# Mods
var pierce_left := 0
var burn_enabled := false
var burn_dps := 0
var burn_duration := 0

@onready var ttl: Timer = Timer.new()

func _ready() -> void:
	monitoring = true
	monitorable = true

	# 👇 IMPORTANTE: escuchamos ambos
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)

	ttl.one_shot = true
	ttl.wait_time = life_time
	add_child(ttl)
	ttl.timeout.connect(queue_free)
	ttl.start()

func setup(
	p_dir: Vector2,
	p_speed: float,
	p_damage: int,
	p_life: float,
	p_pierce_add: int = 0,
	p_burn_enabled: bool = false,
	p_burn_dps: int = 0,
	p_burn_duration: int = 0
) -> void:
	dir = p_dir.normalized()
	speed = p_speed
	damage = p_damage
	life_time = p_life

	pierce_left = max(0, p_pierce_add)
	burn_enabled = p_burn_enabled
	burn_dps = p_burn_dps
	burn_duration = p_burn_duration

func _physics_process(delta: float) -> void:
	global_position += dir * speed * delta

# --- Detecta enemigos que son Area2D
func _on_area_entered(a: Area2D) -> void:
	_try_apply_damage(a)

# --- Detecta enemigos que son PhysicsBody2D (CharacterBody2D, RigidBody2D, etc.)
func _on_body_entered(b: Node) -> void:
	_try_apply_damage(b)

func _try_apply_damage(target: Node) -> void:
	if target == null:
		return

	# A veces el collider es un hijo (Hitbox). Intentamos subir al parent si hace falta.
	var receiver: Node = target
	if not receiver.has_method("take_damage") and receiver.get_parent() != null:
		if receiver.get_parent().has_method("take_damage"):
			receiver = receiver.get_parent()

	# Daño directo
	if receiver.has_method("take_damage"):
		receiver.take_damage(damage)

	# Quemadura opcional
	if burn_enabled and burn_dps > 0 and burn_duration > 0:
		if receiver.has_method("apply_burn"):
			receiver.apply_burn(burn_dps, burn_duration)

	# Perforación
	if pierce_left > 0:
		pierce_left -= 1
		return

	queue_free()
