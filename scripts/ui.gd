# res://scripts/ui.gd
extends Control

const UpgradeDB = preload("res://scripts/upgrade_db.gd")

@onready var panel: Control = $UpgradePanel
@onready var title: Label = $UpgradePanel/VBoxContainer/Title
@onready var b1: Button = $UpgradePanel/VBoxContainer/Choice1
@onready var b2: Button = $UpgradePanel/VBoxContainer/Choice2
@onready var b3: Button = $UpgradePanel/VBoxContainer/Choice3

var rng := RandomNumberGenerator.new()
var current_choices: Array = []
var player_ref: Node

func _ready() -> void:
	rng.randomize()

	# ✅ IMPORTANTÍSIMO: la UI debe seguir procesando aunque el juego esté pausado
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	b1.process_mode = Node.PROCESS_MODE_ALWAYS
	b2.process_mode = Node.PROCESS_MODE_ALWAYS
	b3.process_mode = Node.PROCESS_MODE_ALWAYS

	panel.visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	# ✅ Conectar botones
	b1.pressed.connect(func(): _on_choice_pressed(b1))
	b2.pressed.connect(func(): _on_choice_pressed(b2))
	b3.pressed.connect(func(): _on_choice_pressed(b3))

func show_upgrade_choices(level: int) -> void:
	# Player estable
	player_ref = get_tree().current_scene.get_node_or_null("Player")
	if player_ref == null:
		push_error("UI: No encuentro Player en la escena actual.")
		return

	# Traer 3 opciones
	current_choices = UpgradeDB.get_random_choices(rng, 3)

	title.text = "Nivel %d — Elegí una mejora" % level
	_set_button(b1, 0)
	_set_button(b2, 1)
	_set_button(b3, 2)

	panel.visible = true
	get_tree().paused = true

func _choice_get(c, key: String, fallback := ""):
	# Compatible con Dictionary o con un objeto con propiedades
	if c is Dictionary:
		return c.get(key, fallback)
	if c != null and c.has_meta(key):
		return c.get_meta(key)
	# si fuera un Resource con props: c.name, c.desc, c.id
	if key == "id" and "id" in c:
		return c.id
	if key == "name" and "name" in c:
		return c.name
	if key == "desc" and "desc" in c:
		return c.desc
	return fallback

func _set_button(btn: Button, idx: int) -> void:
	if idx >= current_choices.size():
		btn.visible = false
		return

	btn.visible = true
	var c = current_choices[idx]

	var name = _choice_get(c, "name", "???")
	var desc = _choice_get(c, "desc", "")
	var id = _choice_get(c, "id", "")

	btn.text = "%s\n%s" % [name, desc]

	# ✅ Guardamos el ID y el índice para recuperar la choice completa luego
	btn.set_meta("upgrade_id", id)
	btn.set_meta("choice_idx", idx)

func _on_choice_pressed(btn: Button) -> void:
	if player_ref == null:
		player_ref = get_tree().current_scene.get_node_or_null("Player")
		if player_ref == null:
			return

	var id: String = str(btn.get_meta("upgrade_id", ""))
	if id == "":
		return

	# ✅ Aplicar upgrade
	UpgradeDB.apply(player_ref, id)

	# ✅ SUMAR RIESGO por elegir upgrade (clave para HUD + tiers + mutaciones)
	var idx := int(btn.get_meta("choice_idx", -1))
	if idx >= 0 and idx < current_choices.size():
		var c = current_choices[idx]
		var add := 0.0
		if c is Dictionary:
			add = float(c.get("risk_add", 0.0))
		# Si en el futuro lo haces Resource, podés mapearlo también acá.

		if add > 0.0:
			RM.on_upgrade_chosen(add)

	panel.visible = false
	get_tree().paused = false
