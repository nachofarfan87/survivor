# res://scripts/upgrade_menu.gd
extends Control
class_name UpgradeMenu

var current_choices: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	print("[UPGRADE_MENU] ready")

func open_menu() -> void:
	current_choices = UpgradeDB.get_random_choices(rng, 3)
	print("[UPGRADE_MENU] open_menu choices=", current_choices)
	show()

func choose(index: int) -> void:
	print("[UPGRADE_MENU] choose(", index, ") called")

	if index < 0 or index >= current_choices.size():
		print("[UPGRADE_MENU] index invalido. size=", current_choices.size())
		return

	var data := current_choices[index]
	print("[UPGRADE_MENU] chosen data=", data)

	var player := get_tree().get_first_node_in_group("player")
	print("[UPGRADE_MENU] player=", player)

	# 1) Aplicar efecto del upgrade
	if player:
		UpgradeDB.apply(player, String(data.get("id", "")))

	# 2) Aplicar riesgo (fuente única)
	print("[UPGRADE_MENU] RM.risk antes=", RM.risk)
	UpgradeDB.apply_risk_for_upgrade(data)
	print("[UPGRADE_MENU] RM.risk despues=", RM.risk, " tier=", RM.tier)

	hide()
