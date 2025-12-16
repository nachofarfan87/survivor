# res://scripts/upgrades/upgrade_manager.gd
extends Node
class_name UpgradeManager

const RARITY_WEIGHT := {
	"common": 70,
	"rare": 25,
	"epic": 5,
}

# id -> level actual
var owned_levels: Dictionary = {}

# Pool: datos puros (sin funciones dentro)
var pool: Array[Dictionary] = []

func _ready() -> void:
	_build_default_pool()

func _build_default_pool() -> void:
	pool = [
		# COMUNES
		{"id":"dmg_up", "name":"Cuchillo mejorado", "desc":"+12% daño de proyectil", "rarity":"common", "max_level":5},
		{"id":"fire_rate", "name":"Mano rápida", "desc":"+10% cadencia", "rarity":"common", "max_level":5},
		{"id":"speed", "name":"Zapatillas", "desc":"+8% velocidad", "rarity":"common", "max_level":5},
		{"id":"max_hp", "name":"Chaleco", "desc":"+15 vida máxima", "rarity":"common", "max_level":5},
		{"id":"heal", "name":"Vendas", "desc":"Curás 20 vida (instantáneo)", "rarity":"common", "max_level":99},

		# RAROS
		{"id":"pierce", "name":"Punta fina", "desc":"+1 perforación", "rarity":"rare", "max_level":3},
		{"id":"burn_tradeoff", "name":"Pólvora barata", "desc":"Balas queman (DOT) pero -8% daño base", "rarity":"rare", "max_level":1},

		# ÉPICOS (SINERGIA)
		{"id":"synergy_firepierce", "name":"Balas Incendiarias", "desc":"SINERGIA: Quemadura + Perforación => +DOT y +1 perforación", "rarity":"epic", "max_level":1, "requires":["pierce","burn_tradeoff"]},
		{"id":"synergy_survival", "name":"Seguro del Gremio", "desc":"SINERGIA: Chaleco + Vendas => curás 10 al subir de nivel", "rarity":"epic", "max_level":1, "requires":["max_hp","heal"]},
	]

func get_choices(count: int = 3) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	var candidates: Array[Dictionary] = []

	for u in pool:
		if _can_offer(u):
			candidates.append(u)

	if candidates.is_empty():
		return choices

	for i in range(count):
		var pick := _weighted_pick(candidates, choices)
		if pick.is_empty():
			break
		choices.append(pick)

	return choices

func apply_choice(choice: Dictionary, player: Node) -> void:
	if choice.is_empty():
		return

	var id := str(choice.get("id", ""))
	if id == "":
		return

	# subimos nivel
	owned_levels[id] = int(owned_levels.get(id, 0)) + 1

	# aplicamos efecto (sin lambdas)
	_apply_effect(id, player)

# -------------------------
# EFFECTS
# -------------------------
func _apply_effect(id: String, player: Node) -> void:
	match id:
		"dmg_up":
			player.apply_upgrade({"bullet_damage_mult": 1.12})

		"fire_rate":
			player.apply_upgrade({"fire_rate_mult": 1.10})

		"speed":
			player.apply_upgrade({"move_speed_mult": 1.08})

		"max_hp":
			player.apply_upgrade({"max_hp_add": 15})

		"heal":
			player.heal(20)

		"pierce":
			player.apply_upgrade({"pierce_add": 1})

		"burn_tradeoff":
			player.apply_upgrade({"burn_enable": true, "burn_dps_add": 2, "burn_dur_add": 2})
			player.apply_upgrade({"bullet_damage_mult": 0.92})

		"synergy_firepierce":
			player.apply_upgrade({"burn_dps_add": 3, "burn_dur_add": 1, "pierce_add": 1})

		"synergy_survival":
			player.apply_upgrade({"heal_on_level": 10})

		_:
			# si agregás upgrades nuevos y te olvidás del efecto, no rompe
			pass

# -------------------------
# Helpers
# -------------------------
func _can_offer(u: Dictionary) -> bool:
	var id := str(u.get("id", ""))
	if id == "":
		return false

	var max_level := int(u.get("max_level", 1))
	var current := int(owned_levels.get(id, 0))
	if current >= max_level:
		return false

	if u.has("requires"):
		for r in u["requires"]:
			if int(owned_levels.get(str(r), 0)) <= 0:
				return false

	return true

func _weighted_pick(candidates: Array[Dictionary], already: Array[Dictionary]) -> Dictionary:
	var blocked := {}
	for c in already:
		blocked[str(c.get("id",""))] = true

	var total := 0
	var weights: Array[int] = []
	var filtered: Array[Dictionary] = []

	for u in candidates:
		var id := str(u.get("id",""))
		if blocked.has(id):
			continue
		var rarity := str(u.get("rarity","common"))
		var w := int(RARITY_WEIGHT.get(rarity, 50))
		filtered.append(u)
		weights.append(w)
		total += w

	if filtered.is_empty() or total <= 0:
		return {}

	var roll := randi() % total
	var acc := 0
	for i in range(filtered.size()):
		acc += weights[i]
		if roll < acc:
			return filtered[i]

	return filtered[0]
