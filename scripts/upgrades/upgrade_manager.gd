# res://scripts/upgrades/upgrade_manager.gd
extends Node
class_name UpgradeManager

const RARITY_WEIGHT := {
	"common": 70,
	"rare": 25,
	"epic": 5,
}

# =========================
# RUTA A: Balance de riesgo por upgrade
# =========================
@export var enable_upgrade_risk := true

# Base de riesgo por rareza (minutos 0–3 se siente fuerte; después escala por tiempo)
@export var rarity_risk_base := {
	"common": 2.0,
	"rare": 3.5,
	"epic": 5.5,
}

# Incremento por nivel del mismo upgrade (para que spammear "common" también tenga costo)
@export var risk_per_level_step := 0.75

# Multiplicador por tier actual (a mayor tier, más “peligroso” elegir poder)
@export var tier_risk_mult := [1.00, 1.10, 1.25, 1.45, 1.70]

# Escalado por tiempo (minutos). Fórmula:
# cost *= (1 + minutes * time_risk_slope_per_min)
@export var time_risk_slope_per_min := 0.05

# Bonus extra para sinergias épicas (porque son power spikes)
@export var synergy_extra_risk := 2.0


# id -> level actual
var owned_levels: Dictionary = {}

# Pool: datos puros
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
	var new_level := int(owned_levels.get(id, 0)) + 1
	owned_levels[id] = new_level

	# aplicamos efecto
	_apply_effect(id, player)

	# aplicamos riesgo por elegir upgrade (balance RUTA A)
	if enable_upgrade_risk:
		var cost := _compute_risk_cost(choice, new_level)
		if cost > 0.0:
			_apply_risk_cost(cost)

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
			pass

# -------------------------
# RISK COST (RUTA A)
# -------------------------
func _compute_risk_cost(choice: Dictionary, new_level: int) -> float:
	var rarity := str(choice.get("rarity", "common"))
	var base := float(rarity_risk_base.get(rarity, 2.0))

	# escala por nivel del mismo upgrade
	var level_part := risk_per_level_step * float(max(new_level - 1, 0))

	var cost := base + level_part

	# sinergias = pico de poder => extra
	var id := str(choice.get("id", ""))
	if id.begins_with("synergy_"):
		cost += synergy_extra_risk

	# multiplicador por tier actual
	var t := 0
	if Engine.has_singleton("RM"):
		t = int(RM.tier)
	cost *= float(tier_risk_mult[clamp(t, 0, tier_risk_mult.size() - 1)])

	# multiplicador por tiempo (minutos)
	if Engine.has_singleton("RM"):
		var minutes := float(RM.get_elapsed_seconds()) / 60.0
		cost *= (1.0 + minutes * time_risk_slope_per_min)

	# clamp defensivo
	return clamp(cost, 0.0, 25.0)

func _apply_risk_cost(cost: float) -> void:
	if Engine.has_singleton("RM") and RM:
		RM.on_upgrade_chosen(cost)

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
