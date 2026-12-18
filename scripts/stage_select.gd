extends Control

var stage_buttons: Array[Button] = []
var stage_names: Array[String] = ["Floresta", "BeiraMar", "Caverna", "Dunas"]
var current_index: int = 0
var overlays: Array[Control] = []

const COLOR_P1 := Color(0.15, 0.75, 1.0, 1.0)
const SELECTION_FRAME: Texture2D = preload("res://assets/ui/selection_frame.png")

func _ready() -> void:
	stage_buttons = [
		$HBoxContainer/BtnFloresta,
		$HBoxContainer/BtnBeiraMar,
		$HBoxContainer/BtnCaverna,
		$HBoxContainer/BtnDunas
	]
	
	for i in range(stage_buttons.size()):
		var btn = stage_buttons[i]
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_stage_selected.bind(stage_names[i]))
		
		var ov = Control.new()
		ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ov.draw.connect(_draw_p1_border.bind(ov, i))
		btn.add_child(ov)
		overlays.append(ov)
		
	redraw_borders()

func _unhandled_input(event: InputEvent) -> void:
	# Apenas o Jogador 1 controla a seleção de cenário
	if event.is_action_pressed("p1_left"):
		current_index = (current_index - 1 + stage_buttons.size()) % stage_buttons.size()
		redraw_borders()
	elif event.is_action_pressed("p1_right"):
		current_index = (current_index + 1) % stage_buttons.size()
		redraw_borders()
	elif event.is_action_pressed("p1_punch") or event.is_action_pressed("ui_accept"):
		_on_stage_selected(stage_names[current_index])
	elif event.is_action_pressed("ui_cancel"):
		_on_btn_back_pressed()

func redraw_borders() -> void:
	for ov in overlays:
		ov.queue_redraw()

func _draw_p1_border(ov: Control, index: int) -> void:
	if index != current_index:
		return

	var rect := Rect2(Vector2.ZERO, ov.size)

	ov.draw_texture_rect(
		SELECTION_FRAME,
		rect,
		false,
		COLOR_P1
	)

func _on_btn_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/CharacterSelect.tscn")

func _on_stage_selected(stage_name: String) -> void:
	GameManager.selected_stage = stage_name
	GameManager.play_select()
	get_tree().change_scene_to_file("res://scenes/BattleScene.tscn")
