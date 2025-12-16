# res://scripts/main.gd
extends Node2D

@export var enemy_scene: PackedScene = preload("res://scenes/Enemy.tscn")
@export var xp_orb_scene: PackedScene = preload("res://scenes/XpOrb.tscn")

@onready var player: Node2D = get_node_or_null("Player")
@onready var spawner: Timer = get_node_or_null("EnemySpawner")

# 👇 OJO: tu UI real tiene script ui.gd en el nodo CanvasLayer/UI
@onready var ui: Node = get_node_or_null("CanvasLayer/UI")

var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()

	if spawner:
		spawner.one_shot = false
		spawner.timeout.connect(_spawn_enemy)
		spawner.start()

	# ✅ Conectar level up al UI correcto
	if player and ui and player.has_signal("level_up"):
		player.level_up.connect(_on_player_level_up)

func _on_player_level_up(lv: int) -> void:
	if ui and ui.has_method("show_upgrade_choices"):
		ui.show_upgrade_choices(lv)

func _spawn_enemy() -> void:
	if enemy_scene == null or player == null:
		return

	var e = enemy_scene.instantiate()
	add_child(e)

	var angle := rng.randf_range(0.0, TAU)
	var dist := rng.randf_range(650.0, 900.0)
	e.global_position = player.global_position + Vector2(cos(angle), sin(angle)) * dist

	if e.has_method("set_target"):
		e.set_target(player)

	if spawner:
		spawner.wait_time = max(0.25, spawner.wait_time * 0.995)

func spawn_xp(at_pos: Vector2, amount: int = 1) -> void:
	if xp_orb_scene == null:
		return

	for i in range(amount):
		var orb = xp_orb_scene.instantiate()
		add_child(orb)
		orb.global_position = at_pos + Vector2(rng.randf_range(-10, 10), rng.randf_range(-10, 10))
