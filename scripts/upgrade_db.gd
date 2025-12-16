# res://scripts/upgrade_db.gd
extends Node
class_name UpgradeDB

static func get_random_choices(rng: RandomNumberGenerator, n := 3) -> Array[Dictionary]:
	var pool: Array[Dictionary] = [
		{"id":"spd", "name":"Botas ligeras", "desc":"+10% velocidad", "risk_add": 3.0},
		{"id":"hp",  "name":"Piel dura",     "desc":"+20 HP máximo",  "risk_add": 4.0},
		{"id":"mag", "name":"Imán",          "desc":"Mejora pick-up",  "risk_add": 2.0},
	]
	pool.shuffle()
	return pool.slice(0, n)

static func apply(player: Node, upgrade_id: String) -> void:
	match upgrade_id:
		"spd":
			if "move_speed" in player:
				player.move_speed *= 1.10
		"hp":
			if "max_hp" in player:
				player.max_hp += 20
			if "hp" in player:
				player.hp += 20
		"mag":
			if player.has_node("PickupArea/CollisionShape2D"):
				var shape = player.get_node("PickupArea/CollisionShape2D").shape
				if shape and shape is CircleShape2D:
					shape.radius = min(220.0, shape.radius + 20.0)

# ✅ Esto se llama cuando el jugador elige un upgrade
static func apply_risk_for_upgrade(upgrade_data: Dictionary) -> void:
	var add := float(upgrade_data.get("risk_add", 0.0))
	if add <= 0.0:
		return

	var rm := _get_risk_manager()
	if rm == null:
		return

	# Usamos el método del RiskManager (logs/debug consistentes)
	if rm.has_method("on_upgrade_chosen"):
		rm.on_upgrade_chosen(add)
	else:
		rm.add_risk(add)

static func _get_risk_manager() -> RiskManager:
	var tree := Engine.get_main_loop()
	if tree == null or !(tree is SceneTree):
		return null

	var root := (tree as SceneTree).root
	if root and root.has_node("RiskManager"):
		return root.get_node("RiskManager") as RiskManager

	# Fallback por group (RiskManager ya hace add_to_group("risk_manager"))
	var arr := (tree as SceneTree).get_nodes_in_group("risk_manager")
	if arr.size() > 0:
		return arr[0] as RiskManager

	return null
