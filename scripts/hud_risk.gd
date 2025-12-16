# res://scripts/hud_risk.gd
extends CanvasLayer
class_name HudRisk

@export var hud_layer := 20

@onready var risk_label: Label = $Control/MarginContainer/HBoxContainer/RiskLabel
@onready var risk_bar: ProgressBar = $Control/MarginContainer/HBoxContainer/RiskBar
@onready var hbox: HBoxContainer = $Control/MarginContainer/HBoxContainer
@onready var margin: MarginContainer = $Control/MarginContainer

func _ready() -> void:
	layer = hud_layer

	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	hbox.add_theme_constant_override("separation", 12)

	_disable_progress_percentage(risk_bar)
	risk_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	risk_bar.custom_minimum_size = Vector2(220, 18)

	# ✅ RM es el autoload
	risk_bar.min_value = RM.min_risk
	risk_bar.max_value = RM.max_risk

	_on_risk_changed(RM.risk, RM.risk)
	_on_tier_changed(RM.tier, RM.tier)

	RM.risk_changed.connect(_on_risk_changed)
	RM.risk_tier_changed.connect(_on_tier_changed)

func _on_risk_changed(new_value: float, _old_value: float) -> void:
	risk_bar.value = new_value
	risk_label.text = "RIESGO: %d%% (T%d)" % [int(round(new_value)), RM.tier]

func _on_tier_changed(new_tier: int, _old_tier: int) -> void:
	risk_label.text = "RIESGO: %d%% (T%d)" % [int(round(RM.risk)), new_tier]

func _disable_progress_percentage(pb: ProgressBar) -> void:
	if pb.has_method("set_show_percentage"):
		pb.set_show_percentage(false)
	else:
		pb.set("show_percentage", false)
