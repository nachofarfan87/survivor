# res://scripts/xp_orb.gd
extends Area2D

@export var value := 1
@export var debug_pickup := false

func _ready() -> void:
	monitoring = true
	monitorable = true

	# ✅ evita que falle raro si el juego se pausa cuando aparece el panel
	process_mode = Node.PROCESS_MODE_PAUSABLE

func consume(player: Node) -> void:
	if debug_pickup:
		print("[XP ORB] consumed value=", value, " by=", player)

	if player and player.has_method("add_xp"):
		player.add_xp(value)

	queue_free()
