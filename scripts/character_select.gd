extends Control

@onready var status_label: Label = $StatusLabel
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
		status_label.text = "MODO HISTÓRIA: ESCOLHA SEU HERÓI (W/A/S/D + J)"
	elif GameManager.current_mode == "VERSUS_CPU":
		if not p1_confirmed:
			status_label.text = "JOGADOR 1: ESCOLHA SEU LUTADOR (W/A/S/D + J)"
		else:
			status_label.text = "ESCOLHA O OPONENTE DA CPU (W/A/S/D + J)"
	else:
		var p1_txt = "P1 PRONTO!" if p1_confirmed else "P1: W/A/S/D + J"
		var p2_txt = "P2 PRONTO!" if p2_confirmed else "P2: SETAS + NUM1/U"
		status_label.text = p1_txt + "   |   " + p2_txt

func redraw_all_borders() -> void:
	for overlay in border_overlays:
		overlay.queue_redraw()

func _draw_selection_border(overlay: Control, index: int) -> void:
	var has_p1 = (p1_index == index)
	var has_p2 = (GameManager.current_mode != "STORY") and (p2_index == index)
	
	if not has_p1 and not has_p2:
		return
		
	var rect = Rect2(Vector2.ZERO, overlay.size)
	var w = rect.size.x
	var h = rect.size.y
	var thickness = 6.0
	var half = thickness * 0.5
	
	if has_p1 and has_p2:
		# P1 ocupa metade SUPERIOR e DIREITA (do canto sup-esq -> sup-dir -> inf-dir)
		var pts_p1 = PackedVector2Array([
			Vector2(half, half),
			Vector2(w - half, half),
			Vector2(w - half, h - half)
		])
		overlay.draw_polyline(pts_p1, COLOR_P1, thickness)
		
		# P2 ocupa metade INFERIOR e ESQUERDA (do canto sup-esq -> inf-esq -> inf-dir)
		var pts_p2 = PackedVector2Array([
			Vector2(half, half),
			Vector2(half, h - half),
			Vector2(w - half, h - half)
		])
		overlay.draw_polyline(pts_p2, COLOR_P2, thickness)
	elif has_p1:
		overlay.draw_rect(rect.grow(-half), COLOR_P1, false, thickness)
	elif has_p2:
		overlay.draw_rect(rect.grow(-half), COLOR_P2, false, thickness)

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
