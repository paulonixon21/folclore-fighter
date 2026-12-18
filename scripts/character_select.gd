extends Control

@onready var status_label: Label = $StatusLabel
@onready var controls_label: Label = $ControlsLabel
@onready var grid: GridContainer = $GridContainer

var buttons: Array[Button] = []
var char_ids: Array[String] = ["curupira", "caipora", "boto", "cuca"]

var p1_index: int = 0
var p2_index: int = 1
var p1_confirmed: bool = false
var p2_confirmed: bool = false

# No modo VERSUS_CPU, P1 escolhe primeiro o dele e depois o da CPU
var cpu_picking_opponent: bool = false

var border_overlays: Array[Control] = []

const COLOR_P1 := Color(0.15, 0.75, 1.0, 1.0) # Azul P1
const COLOR_P2 := Color(1.0, 0.25, 0.25, 1.0) # Vermelho P2
const SELECTION_FRAME: Texture2D = preload("res://assets/ui/selection_frame.png")
const LOCK_ICON: Texture2D = preload("res://assets/ui/lock_icon.png")

func _ready() -> void:
	buttons = [
		$GridContainer/BtnCurupira,
		$GridContainer/BtnCaipora,
		$GridContainer/BtnBoto,
		$GridContainer/BtnCuca
	]
	
	# Desativa o foco automático do Godot para não conflitar com nossa navegação customizada
	for i in range(buttons.size()):
		var btn = buttons[i]
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_button_clicked.bind(i))
		
		# Cria um nó Control transparente por cima de cada botão para desenhar as bordas
		var overlay = Control.new()
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.draw.connect(_draw_selection_border.bind(overlay, i))
		btn.add_child(overlay)
		border_overlays.append(overlay)

	# Bloqueia Boto e Cuca caso ainda não tenham sido desbloqueados
	buttons[2].disabled = not GameManager.unlocked_characters.get("boto", false)
	buttons[3].disabled = not GameManager.unlocked_characters.get("cuca", false)

	for btn in buttons:
		var portrait := btn.get_node_or_null("Portrait") as CanvasItem
		if portrait:
			portrait.modulate = Color(0.22, 0.22, 0.28, 1.0) if btn.disabled else Color.WHITE
	
	update_status_text()
	redraw_all_borders()

func _unhandled_input(event: InputEvent) -> void:
	# Cancelar / Voltar
	if event.is_action_pressed("ui_cancel"):
		_on_btn_back_pressed()
		return

	# --- CONTROLE DO JOGADOR 1 ---
	if not p1_confirmed:
		if event.is_action_pressed("p1_left"):
			p1_index = move_cursor(p1_index, -1, 0)
		elif event.is_action_pressed("p1_right"):
			p1_index = move_cursor(p1_index, 1, 0)
		elif event.is_action_pressed("p1_up"):
			p1_index = move_cursor(p1_index, 0, -1)
		elif event.is_action_pressed("p1_down"):
			p1_index = move_cursor(p1_index, 0, 1)
		elif event.is_action_pressed("p1_punch") or event.is_action_pressed("ui_accept"):
			confirm_p1()
	elif GameManager.current_mode == "VERSUS_CPU" and cpu_picking_opponent and not p2_confirmed:
		# P1 escolhendo o oponente da CPU
		if event.is_action_pressed("p1_left"):
			p2_index = move_cursor(p2_index, -1, 0)
		elif event.is_action_pressed("p1_right"):
			p2_index = move_cursor(p2_index, 1, 0)
		elif event.is_action_pressed("p1_up"):
			p2_index = move_cursor(p2_index, 0, -1)
		elif event.is_action_pressed("p1_down"):
			p2_index = move_cursor(p2_index, 0, 1)
		elif event.is_action_pressed("p1_punch") or event.is_action_pressed("ui_accept"):
			confirm_p2()

	# --- CONTROLE DO JOGADOR 2 (1v1 Local) ---
	if GameManager.current_mode == "VERSUS_P2" and not p2_confirmed:
		if event.is_action_pressed("p2_left"):
			p2_index = move_cursor(p2_index, -1, 0)
		elif event.is_action_pressed("p2_right"):
			p2_index = move_cursor(p2_index, 1, 0)
		elif event.is_action_pressed("p2_up"):
			p2_index = move_cursor(p2_index, 0, -1)
		elif event.is_action_pressed("p2_down"):
			p2_index = move_cursor(p2_index, 0, 1)
		elif event.is_action_pressed("p2_punch"):
			confirm_p2()

	redraw_all_borders()

func move_cursor(current_idx: int, dx: int, dy: int) -> int:
	var cols = max(1, grid.columns)
	var total = buttons.size()
	var next_idx = current_idx
	
	if dx != 0:
		next_idx = (current_idx + dx + total) % total
	elif dy != 0:
		next_idx = (current_idx + dy * cols + total) % total
		
	# Pula personagens ainda bloqueados
	var attempts = 0
	while buttons[next_idx].disabled and attempts < total:
		next_idx = (next_idx + (dx if dx != 0 else dy) + total) % total
		attempts += 1
		
	return next_idx

func confirm_p1() -> void:
	GameManager.play_selectPersonagem()
	if buttons[p1_index].disabled:
		return
	var chosen = char_ids[p1_index]
	GameManager.p1_character = chosen
	p1_confirmed = true
	
	if GameManager.current_mode == "STORY":
		if GameManager.story_step > 0:
			GameManager.continue_story_with_hero(chosen)
		else:
			GameManager.start_story_mode(chosen)
		get_tree().change_scene_to_file("res://scenes/BattleScene.tscn")
		return
	elif GameManager.current_mode == "VERSUS_CPU":
		cpu_picking_opponent = true
		
	update_status_text()
	check_both_ready()

func confirm_p2() -> void:
	GameManager.play_selectPersonagem()
	if buttons[p2_index].disabled:
		return
	GameManager.p2_character = char_ids[p2_index]
	p2_confirmed = true
	update_status_text()
	check_both_ready()

func check_both_ready() -> void:
	if p1_confirmed and p2_confirmed:
		redraw_all_borders()
		await get_tree().create_timer(0.35).timeout
		get_tree().change_scene_to_file("res://scenes/ui/StageSelect.tscn")

func _on_button_clicked(index: int) -> void:
	# Suporte extra caso alguém clique com o mouse
	if not p1_confirmed:
		p1_index = index
		confirm_p1()
	elif not p2_confirmed and GameManager.current_mode != "STORY":
		p2_index = index
		confirm_p2()
	redraw_all_borders()

func update_status_text() -> void:
	if GameManager.current_mode == "STORY":
		status_label.text = "Escolha seu herói"
		controls_label.text = "A / D: Navegar  •  J: Confirmar"

	elif GameManager.current_mode == "VERSUS_CPU":
		controls_label.text = "A / D: Navegar  •  J: Confirmar"

		if not p1_confirmed:
			status_label.text = "Escolha seu personagem"
		elif not p2_confirmed:
			status_label.text = "Escolha seu adversário"
		else:
			status_label.text = "Lutadores confirmados!"

	else:
		var p1_txt = "P1: Confirmado" if p1_confirmed else "P1: Selecionando"
		var p2_txt = "P2: Confirmado" if p2_confirmed else "P2: Selecionando"

		status_label.text = p1_txt + "     |     " + p2_txt
		controls_label.text = "P1: A / D + J     |     P2: ← / → + NUM1/U"

func redraw_all_borders() -> void:
	for overlay in border_overlays:
		overlay.queue_redraw()

func _draw_selection_border(overlay: Control, index: int) -> void:
	if buttons[index].disabled:
		var icon_size := Vector2(60, 60)
		var icon_position := (overlay.size - icon_size) / 2.0

		overlay.draw_texture_rect(
			LOCK_ICON,
			Rect2(icon_position, icon_size),
			false
		)
		return	
	var has_p1 = (p1_index == index)
	var has_p2 = (p2_index == index) and (
		GameManager.current_mode == "VERSUS_P2"
		or (
			GameManager.current_mode == "VERSUS_CPU"
			and cpu_picking_opponent
		)
	)

	if not has_p1 and not has_p2:
		return

	var rect := Rect2(Vector2.ZERO, overlay.size)
	var w := overlay.size.x
	var h := overlay.size.y
	var tex_size := SELECTION_FRAME.get_size()
	var p2_label := "CPU" if GameManager.current_mode == "VERSUS_CPU" else "P2"

	if has_p1 and has_p2:
		overlay.draw_texture_rect_region(
			SELECTION_FRAME,
			Rect2(0, 0, w / 2.0, h),
			Rect2(0, 0, tex_size.x / 2.0, tex_size.y),
			COLOR_P1
		)
		overlay.draw_texture_rect_region(
			SELECTION_FRAME,
			Rect2(w / 2.0, 0, w / 2.0, h),
			Rect2(tex_size.x / 2.0, 0, tex_size.x / 2.0, tex_size.y),
			COLOR_P2
		)
		_draw_player_badge(overlay, "P1", COLOR_P1, p1_confirmed, w / 4.0)
		_draw_player_badge(overlay, p2_label, COLOR_P2, p2_confirmed, w * 0.75)

	elif has_p1:
		overlay.draw_texture_rect(SELECTION_FRAME, rect, false, COLOR_P1)
		_draw_player_badge(overlay, "P1", COLOR_P1, p1_confirmed, w / 2.0)

	elif has_p2:
		overlay.draw_texture_rect(SELECTION_FRAME, rect, false, COLOR_P2)
		_draw_player_badge(overlay, p2_label, COLOR_P2, p2_confirmed, w / 2.0)
		
func _draw_player_badge(overlay: Control, player: String, color: Color, confirmed: bool, center_x: float) -> void:
	var caption := player + " OK" if confirmed else player
	var font := overlay.get_theme_default_font()
	var font_size := 15

	var text_width := font.get_string_size(
		caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x

	var badge_width := text_width + 20.0

	var badge := Rect2(
		center_x - badge_width / 2.0,
		8.0,
		badge_width,
		24.0
	)

	overlay.draw_rect(badge, Color(0.07, 0.10, 0.09, 0.96), true)
	overlay.draw_rect(badge, color, false, 2.0)

	var baseline := badge.position.y + (
		badge.size.y - font.get_height(font_size)
	) / 2.0 + font.get_ascent(font_size)

	overlay.draw_string(
		font,
		Vector2(center_x - text_width / 2.0, baseline),
		caption,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color.WHITE
	)

func _on_btn_back_pressed() -> void:
	if GameManager.current_mode == "VERSUS_CPU" and p1_confirmed and not p2_confirmed:
		p1_confirmed = false
		cpu_picking_opponent = false
		update_status_text()
		redraw_all_borders()
	elif GameManager.current_mode == "VERSUS_P2" and (p1_confirmed or p2_confirmed):
		p1_confirmed = false
		p2_confirmed = false
		update_status_text()
		redraw_all_borders()
	else:
		get_tree().change_scene_to_file("res://scenes/ui/ModeSelect.tscn")
