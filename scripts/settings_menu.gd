extends Control

@onready var panel: Panel = $Panel
@onready var vbox: VBoxContainer = $Panel/VBoxContainer
@onready var music_slider: HSlider = $Panel/VBoxContainer/MusicSlider
@onready var sfx_slider: HSlider = $Panel/VBoxContainer/SFXSlider
@onready var p1_device_option: OptionButton = $Panel/VBoxContainer/P1DeviceOption
@onready var remap_container: VBoxContainer = $Panel/VBoxContainer/RemapContainer
@onready var btn_close: Button = $Panel/BtnClose

var p2_device_option: OptionButton
var columns_hbox: HBoxContainer

var actions_list: Array[Array] = [
	["left", "Esquerda"],
	["right", "Direita"],
	["up", "Pular"],
	["down", "Agachar"],
	["punch", "Soco"],
	["kick", "Chute"],
	["special", "Especial"]
]

var waiting_for_action: String = ""
var waiting_button: Button = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	setup_clean_layout()
	
	music_slider.value = GameManager.music_volume
	sfx_slider.value = GameManager.sfx_volume
	
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	p1_device_option.item_selected.connect(_on_device_changed.bind(1))
	p2_device_option.item_selected.connect(_on_device_changed.bind(2))
	btn_close.pressed.connect(_on_close_pressed)
	
	p1_device_option.selected = 1 if GameManager.p1_use_gamepad else 0
	p2_device_option.selected = 1 if GameManager.p2_use_gamepad else 0
	
	build_remap_columns()
	btn_close.grab_focus()

func setup_clean_layout() -> void:
	# Deixa o painel mais largo, alto e bem centralizado com fundo sólido
	panel.custom_minimum_size = Vector2(800, 590)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -400
	panel.offset_top = -295
	panel.offset_right = 400
	panel.offset_bottom = 295
	
	if has_node("Panel/TitleLabel"):
		var title_lbl: Label = $Panel/TitleLabel
		title_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		title_lbl.offset_top = 14
		title_lbl.offset_bottom = 42
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.add_theme_font_size_override("font_size", 26)
		title_lbl.add_theme_color_override("font_color", Color("#F6D28D"))
	
	# Ajusta margens internas do VBoxContainer para não encostar nas bordas nem no botão fechar
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 36
	vbox.offset_top = 60
	vbox.offset_right = -36
	vbox.offset_bottom = -72
	vbox.add_theme_constant_override("separation", 8)
	
	# Esconde o label e option antigos do P1 para organizá-los dentro das 2 colunas
	if has_node("Panel/VBoxContainer/InputModeLabel"):
		$Panel/VBoxContainer/InputModeLabel.visible = false
	p1_device_option.visible = false
	
	p2_device_option = OptionButton.new()
	p2_device_option.add_item("Teclado")
	p2_device_option.add_item("Controle (Gamepad)")
	
	# Botão Salvar e Fechar bem centralizado na base com folga
	btn_close.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	btn_close.offset_left = 278
	btn_close.offset_right = -278
	btn_close.offset_top = -54
	btn_close.offset_bottom = -17

func build_remap_columns() -> void:
	for child in remap_container.get_children():
		child.queue_free()
		
	columns_hbox = HBoxContainer.new()
	columns_hbox.add_theme_constant_override("separation", 32)
	columns_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remap_container.add_child(columns_hbox)
	
	# Coluna P1 e Coluna P2 lado a lado
	columns_hbox.add_child(create_player_column(1, "JOGADOR 1", Color(0.35, 0.80, 1.0)))
	columns_hbox.add_child(create_player_column(2, "JOGADOR 2", Color(1.0, 0.45, 0.45)))

func create_player_column(player_num: int, title: String, title_color: Color) -> VBoxContainer:
	var col = VBoxContainer.new()
	col.theme = preload("res://themes/folclore_remap_theme.tres")
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	
	var header = Label.new()
	header.text = title
	header.add_theme_color_override("font_color", title_color)
	col.add_child(header)
	
	# Seletor de dispositivo daquele jogador
	var dev_opt = OptionButton.new()
	dev_opt.custom_minimum_size.y = 32
	dev_opt.alignment = HORIZONTAL_ALIGNMENT_CENTER
	dev_opt.add_item("Teclado")
	dev_opt.add_item("Controle (Gamepad)")
	dev_opt.selected = (1 if GameManager.p1_use_gamepad else 0) if player_num == 1 else (1 if GameManager.p2_use_gamepad else 0)
	dev_opt.item_selected.connect(_on_device_changed.bind(player_num))
	col.add_child(dev_opt)
	dev_opt.get_popup().about_to_popup.connect(
		_center_device_options.bind(dev_opt)
	)
	
	
	
	var prefix = "p1_" if player_num == 1 else "p2_"
	for item in actions_list:
		var action_name = prefix + item[0]
		var label_text = item[1]
		
		var row = HBoxContainer.new()
		var lbl = Label.new()
		lbl.text = label_text + ":"
		lbl.custom_minimum_size.x = 95
		
		var btn = Button.new()
		btn.custom_minimum_size.y = 32
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var events = InputMap.action_get_events(action_name)
		btn.text = format_event_name(events[0]) if events.size() > 0 else "Não definido"
		btn.pressed.connect(_start_listening.bind(action_name, btn))
		
		row.add_child(lbl)
		row.add_child(btn)
		col.add_child(row)
		
	return col

func _center_device_options(device: OptionButton) -> void:
	var popup := device.get_popup()
	popup.add_theme_constant_override("indent", 1)

	var font := popup.get_theme_font("font")
	var font_size := popup.get_theme_font_size("font_size")

	var left_margin := (
		popup.get_theme_stylebox("panel").get_margin(SIDE_LEFT)
		+ popup.get_theme_constant("item_start_padding")
		+ popup.get_theme_icon("radio_checked").get_width()
		+ popup.get_theme_constant("h_separation")
	)

	for i in range(popup.item_count):
		var text_width := font.get_string_size(
			popup.get_item_text(i),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size
		).x

		var indent := (device.size.x - text_width) / 2.0 - left_margin

		popup.set_item_indent(i, maxi(0, roundi(indent)))

func format_event_name(ev: InputEvent) -> String:
	if ev is InputEventJoypadButton:
		match ev.button_index:
			JOY_BUTTON_A: return "Botão A / Cruz"
			JOY_BUTTON_B: return "Botão B / Círculo"
			JOY_BUTTON_X: return "Botão X / Quadrado"
			JOY_BUTTON_Y: return "Botão Y / Triângulo"
			JOY_BUTTON_DPAD_UP: return "D-Pad Cima"
			JOY_BUTTON_DPAD_DOWN: return "D-Pad Baixo"
			JOY_BUTTON_DPAD_LEFT: return "D-Pad Esquerda"
			JOY_BUTTON_DPAD_RIGHT: return "D-Pad Direita"
			JOY_BUTTON_LEFT_SHOULDER: return "LB / L1"
			JOY_BUTTON_RIGHT_SHOULDER: return "RB / R2"
			_: return "Botão " + str(ev.button_index)
	elif ev is InputEventJoypadMotion:
		return "Analógico"
	return ev.as_text().replace(" (Physical)", "").replace(" - Physical", "")


func _on_music_changed(val: float) -> void:
	GameManager.music_volume = val
	GameManager.apply_audio_volumes()

func _on_sfx_changed(val: float) -> void:
	GameManager.sfx_volume = val
	GameManager.apply_audio_volumes()

func _on_device_changed(index: int, player_num: int) -> void:
	var use_pad = (index == 1)
	if player_num == 1:
		GameManager.p1_use_gamepad = use_pad
	else:
		GameManager.p2_use_gamepad = use_pad
	GameManager.apply_saved_input_devices()
	build_remap_columns()



func apply_device_preset(player_num: int, use_gamepad: bool) -> void:
	var prefix = "p1_" if player_num == 1 else "p2_"
	for item in actions_list:
		InputMap.action_erase_events(prefix + item[0])
		
	if use_gamepad:
		var device_id = 0 if player_num == 1 else 1
		add_joy_button(prefix + "left", JOY_BUTTON_DPAD_LEFT, device_id)
		add_joy_button(prefix + "right", JOY_BUTTON_DPAD_RIGHT, device_id)
		add_joy_button(prefix + "up", JOY_BUTTON_DPAD_UP, device_id)
		add_joy_button(prefix + "down", JOY_BUTTON_DPAD_DOWN, device_id)
		add_joy_button(prefix + "punch", JOY_BUTTON_X, device_id)
		add_joy_button(prefix + "kick", JOY_BUTTON_Y, device_id)
		add_joy_button(prefix + "special", JOY_BUTTON_B, device_id)
	else:
		if player_num == 1:
			add_key_event("p1_left", KEY_A)
			add_key_event("p1_right", KEY_D)
			add_key_event("p1_up", KEY_W)
			add_key_event("p1_down", KEY_S)
			add_key_event("p1_punch", KEY_J)
			add_key_event("p1_kick", KEY_K)
			add_key_event("p1_special", KEY_L)
		else:
			add_key_event("p2_left", KEY_LEFT)
			add_key_event("p2_right", KEY_RIGHT)
			add_key_event("p2_up", KEY_UP)
			add_key_event("p2_down", KEY_DOWN)
			add_key_event("p2_punch", KEY_KP_1)
			add_key_event("p2_kick", KEY_KP_2)
			add_key_event("p2_special", KEY_KP_3)

func add_key_event(action: String, keycode: Key) -> void:
	var ev = InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)

func add_joy_button(action: String, btn: JoyButton, device_id: int) -> void:
	var ev = InputEventJoypadButton.new()
	ev.button_index = btn
	ev.device = device_id
	InputMap.action_add_event(action, ev)

func _start_listening(action: String, btn: Button) -> void:
	waiting_for_action = action
	waiting_button = btn
	btn.text = "Pressione tecla..."
	# Libera o foco do botão para Enter/Espaço/J não reativarem o clique durante a captura
	btn.release_focus()

func _input(event: InputEvent) -> void:
	if waiting_for_action == "":
		return
		
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.pressed):
		var vp = get_viewport()
		if vp:
			vp.set_input_as_handled()
		InputMap.action_erase_events(waiting_for_action)
		InputMap.action_add_event(waiting_for_action, event)
		if is_instance_valid(waiting_button):
			waiting_button.text = format_event_name(event)
			waiting_button.grab_focus()
		waiting_for_action = ""
		waiting_button = null

func _on_close_pressed() -> void:
	GameManager.save_settings()
	# Se foi aberto a partir do PausePanel na BattleScene, devolve o foco ao BtnResume
	var parent = get_parent()
	if parent and parent.has_node("PausePanel/BtnResume"):
		parent.get_node("PausePanel/BtnResume").grab_focus()
	queue_free()
