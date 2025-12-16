# res://scripts/ui/level_up_panel.gd
extends Control
class_name LevelUpPanel

@export var upgrade_manager_path: NodePath
@export var player_path: NodePath

@onready var title_label: Label = %Title
@onready var btn1: Button = %Btn1
@onready var btn2: Button = %Btn2
@onready var btn3: Button = %Btn3

# 👇 IMPORTANTE: nodo panel (ruta relativa a tu escena actual)
@onready var panel: Control = $CenterContainer/Panel

var upgrade_manager: UpgradeManager
var player: Node2D
var current_choices: Array[Dictionary] = []

# Offset opcional para que no tape al player (sube un poco el panel)
@export var panel_offset := Vector2(0, -140)

func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP

	upgrade_manager = _resolve_upgrade_manager()
	player = _resolve_player()

	btn1.pressed.connect(func(): _pick(0))
	btn2.pressed.connect(func(): _pick(1))
	btn3.pressed.connect(func(): _pick(2))

	# Wrap + tamaños
	btn1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn1.custom_minimum_size = Vector2(0, 70)
	btn2.custom_minimum_size = Vector2(0, 70)
	btn3.custom_minimum_size = Vector2(0, 70)

func _resolve_upgrade_manager() -> UpgradeManager:
	if upgrade_manager_path != NodePath("") and has_node(upgrade_manager_path):
		var n = get_node(upgrade_manager_path)
		if n is UpgradeManager:
			return n
	var found = get_tree().get_first_node_in_group("upgrade_manager")
	if found and found is UpgradeManager:
		return found
	push_error("LevelUpPanel: No se encontró UpgradeManager.")
	return null

func _resolve_player() -> Node2D:
	if player_path != NodePath("") and has_node(player_path):
		var p = get_node(player_path)
		if p is Node2D:
			return p
	# fallback: buscar en escena actual
	var root = get_tree().current_scene
	if root and root.has_node("Player"):
		var p2 = root.get_node("Player")
		if p2 is Node2D:
			return p2
	push_error("LevelUpPanel: No se encontró Player.")
	return null

func open_for_level(level: int) -> void:
	if upgrade_manager == null:
		upgrade_manager = _resolve_upgrade_manager()
	if player == null:
		player = _resolve_player()
	if upgrade_manager == null or player == null:
		return

	current_choices = upgrade_manager.get_choices(3)

	title_label.text = "NIVEL %d - Elegí una mejora" % level
	_set_button(btn1, 0)
	_set_button(btn2, 1)
	_set_button(btn3, 2)

	show()
	get_tree().paused = true

	# ✅ posicionar el panel sobre el jugador
	call_deferred("_position_panel_over_player")

func _position_panel_over_player() -> void:
	if player == null or panel == null:
		return

	# Convertimos la posición global del player a coordenadas de pantalla (viewport)
	var cam := get_viewport().get_camera_2d()
	var screen_pos: Vector2

	if cam:
		# En Godot 4, Camera2D tiene get_screen_center_position(); pero lo más robusto:
		# Convertimos mundo->pantalla: (player - cam_center) + (viewport_size/2)
		var cam_center = cam.get_screen_center_position()
		screen_pos = (player.global_position - cam_center) + (get_viewport_rect().size * 0.5)
	else:
		# Si no hay cámara, asumimos mundo==pantalla
		screen_pos = player.global_position

	screen_pos += panel_offset

	# Queremos que el panel quede centrado en ese punto
	var desired = screen_pos - (panel.size * 0.5)

	# Clamp para que no se salga de la pantalla
	var vp = get_viewport_rect().size
	desired.x = clamp(desired.x, 8.0, vp.x - panel.size.x - 8.0)
	desired.y = clamp(desired.y, 8.0, vp.y - panel.size.y - 8.0)

	# ⚠️ IMPORTANTE:
	# Para moverlo libremente, el Panel debe estar en Layout Mode: Position
	# y NO depender de CenterContainer para centrar.
	panel.position = desired

func _rarity_label(r: String) -> String:
	match r:
		"epic": return "ÉPICO"
		"rare": return "RARO"
		_: return "COMÚN"

func _set_button(btn: Button, idx: int) -> void:
	if idx >= current_choices.size():
		btn.hide()
		return

	btn.show()
	var c = current_choices[idx]
	var id := str(c.get("id",""))
	var name := str(c.get("name","???"))
	var desc := str(c.get("desc",""))
	var rarity := _rarity_label(str(c.get("rarity","common")))
	var lvl := int(upgrade_manager.owned_levels.get(id, 0))
	var max_lvl := int(c.get("max_level", 1))

	btn.text = "[%s] %s (Lv %d/%d)\n%s" % [rarity, name, lvl, max_lvl, desc]

func _pick(idx: int) -> void:
	if idx >= current_choices.size():
		return
	upgrade_manager.apply_choice(current_choices[idx], player)
	close()

func close() -> void:
	hide()
	get_tree().paused = false
