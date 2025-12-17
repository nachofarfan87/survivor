# res://scripts/risk_manager.gd
extends Node
class_name RiskManager

signal risk_changed(new_value: float, old_value: float)
signal risk_tier_changed(new_tier: int, old_tier: int)
signal catastrophe_triggered(level: int)

@export var debug_risk := true

@export var min_risk: float = 0.0
@export var max_risk: float = 100.0

@export var risk_per_kill: float = 0.05
@export var risk_per_level: float = 2.0

# Tiers 0..4 (por default)
@export var tier_thresholds: Array[float] = [0.0, 25.0, 50.0, 75.0, 90.0]

# =========================
# RUTA A: Riesgo por tiempo (piso)
# =========================
@export var use_time_risk_floor := true
# Curve: X = segundos de partida, Y = riesgo mínimo (0..100)
@export var time_risk_floor_curve: Curve

# ✅ Tiempo de partida (para mutaciones 3–4 min)
var elapsed_seconds: float = 0.0

# Backing field real (evita recursión del setter)
var _risk: float = 0.0
var tier: int = 0

var _catastrophe_levels_triggered: Dictionary = {}

var risk: float:
	get:
		return _risk
	set(value):
		set_risk(value)

func _ready() -> void:
	# Esto asegura que siga corriendo aun si get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS

	if debug_risk:
		print("✅ RiskManager AUTOLOAD OK (RM)")

	add_to_group("risk_manager")
	_recompute_tier_and_emit_if_needed(true)

	if debug_risk:
		print("[RISK] ready | risk=", "%.2f" % _risk, " tier=", tier)

func _process(delta: float) -> void:
	elapsed_seconds += delta

	# Piso de riesgo por tiempo (controla la curva minuto a minuto)
	if use_time_risk_floor and time_risk_floor_curve:
		var floor_risk := clamp(time_risk_floor_curve.sample(elapsed_seconds), min_risk, max_risk)
		if _risk < floor_risk:
			# Subimos al piso sin “sumar” (es el director del juego, no una recompensa/costo)
			set_risk(floor_risk)

func get_elapsed_seconds() -> float:
	return elapsed_seconds

func reset() -> void:
	_catastrophe_levels_triggered.clear()
	elapsed_seconds = 0.0
	set_risk(min_risk)

func set_risk(value: float) -> void:
	var old := _risk
	_risk = clamp(value, min_risk, max_risk)

	if !is_equal_approx(old, _risk):
		emit_signal("risk_changed", _risk, old)
		_recompute_tier_and_emit_if_needed(false)
		_check_catastrophes(old, _risk)

		if debug_risk:
			print("[RISK] set ->", "%.2f" % _risk, " tier=", tier)

func add_risk(amount: float) -> void:
	if is_equal_approx(amount, 0.0):
		return
	set_risk(_risk + amount)

func sub_risk(amount: float) -> void:
	if is_equal_approx(amount, 0.0):
		return
	set_risk(_risk - amount)

func on_enemy_killed(count := 1) -> void:
	add_risk(risk_per_kill * float(max(count, 1)))
	if debug_risk:
		print("[RISK] on_enemy_killed x", count, " => ", "%.2f" % _risk)

func on_level_up(levels := 1) -> void:
	add_risk(risk_per_level * float(max(levels, 1)))
	if debug_risk:
		print("[RISK] on_level_up x", levels, " => ", "%.2f" % _risk)

func on_upgrade_chosen(upgrade_cost: float) -> void:
	add_risk(upgrade_cost)
	if debug_risk:
		print("[RISK] on_upgrade_chosen +", "%.2f" % upgrade_cost, " => ", "%.2f" % _risk)

func apply_risk_relief(amount: float) -> void:
	sub_risk(amount)

func get_tier_for_value(value: float) -> int:
	var t := 0
	for i in range(1, tier_thresholds.size()):
		if value >= tier_thresholds[i]:
			t = i
	return clamp(t, 0, 4)

func _recompute_tier_and_emit_if_needed(force_emit: bool) -> void:
	var old_tier := tier
	tier = get_tier_for_value(_risk)
	if force_emit or tier != old_tier:
		emit_signal("risk_tier_changed", tier, old_tier)
		if debug_risk:
			print("[RISK] TIER:", old_tier, "->", tier)

func _check_catastrophes(old_value: float, new_value: float) -> void:
	var checkpoints: Array[float] = [90.0, 95.0, 100.0]
	for c in checkpoints:
		if old_value < c and new_value >= c:
			var key := int(c)
			if !_catastrophe_levels_triggered.has(key):
				_catastrophe_levels_triggered[key] = true
				emit_signal("catastrophe_triggered", key)
				if debug_risk:
					print("[RISK] CATASTROPHE TRIGGERED:", key)
