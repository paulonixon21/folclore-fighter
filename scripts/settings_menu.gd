extends Control


@onready var music_slider: HSlider = $Panel/VBoxContainer/MusicSlider
@onready var sfx_slider: HSlider = $Panel/VBoxContainer/SFXSlider
@onready var p1_device_option: OptionButton = $Panel/VBoxContainer/P1DeviceOption
@onready var remap_container: VBoxContainer = $Panel/VBoxContainer/RemapContainer
@onready var btn_close: Button = $Panel/BtnClose

# Ações configuráveis do P1 e seus nomes amigáveis na tela
var actions_to_remap: Dictionary = {
	"p1_left": "Esquerda",
	"p1_right": "Direita",
	"p1_up": "Pular",
	"p1_punch": "Soco",
	"p1_kick": "Chute"
	#"p1_block": "Defender"
}

var waiting_for_action: String = ""
var waiting_button: Button = null

func _ready() -> void:
	# Carrega volumes atuais dos barramentos de áudio
	var music_idx = AudioServer.get_bus_index("Music")
	var sfx_idx = AudioServer.get_bus_index("SFX")
	if music_idx != -1:
		music_slider.value = db_to_linear(AudioServer.get_bus_volume_db(music_idx))
	if sfx_idx != -1:
		sfx_slider.value = db_to_linear(AudioServer.get_bus_volume_db(sfx_idx))
		
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	p1_device_option.item_selected.connect(_on_device_changed)
	btn_close.pressed.connect(_on_close_pressed)
	
	# Sincroniza o seletor com o estado salvo no GameManager
	p1_device_option.selected = 1 if GameManager.p1_use_gamepad else 0
	build_remap_buttons()

func _on_music_changed(val: float) -> void:
	GameManager.music_volume = val
	GameManager.apply_audio_volumes()

func _on_sfx_changed(val: float) -> void:
	GameManager.sfx_volume = val
	GameManager.apply_audio_volumes()

func _on_device_changed(index: int) -> void:
	GameManager.p1_use_gamepad = (index == 1)
	apply_device_preset(GameManager.p1_use_gamepad)
	build_remap_buttons()

func apply_device_preset(use_gamepad: bool) -> void:
	# Limpa os eventos atuais do P1 e aplica o padrão de Teclado ou Controle
	for action in actions_to_remap.keys():
		InputMap.action_erase_events(action)
		
	if use_gamepad:
		add_joy_button("p1_left", JOY_BUTTON_DPAD_LEFT)
		add_joy_button("p1_right", JOY_BUTTON_DPAD_RIGHT)
		add_joy_button("p1_up", JOY_BUTTON_DPAD_UP)
		add_joy_button("p1_punch", JOY_BUTTON_X)      # Quadrado / X
		add_joy_button("p1_kick", JOY_BUTTON_Y)       # Triângulo / Y
		#add_joy_button("p1_block", JOY_BUTTON_RIGHT_SHOULDER) # R1 / RB
	else:
		add_key_event("p1_left", KEY_A)
		add_key_event("p1_right", KEY_D)
		add_key_event("p1_up", KEY_W)
		add_key_event("p1_punch", KEY_J)
		add_key_event("p1_kick", KEY_K)
		#add_key_event("p1_block", KEY_L)

func add_key_event(action: String, keycode: Key) -> void:
	var ev = InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)

func add_joy_button(action: String, btn: JoyButton) -> void:
	var ev = InputEventJoypadButton.new()
	ev.button_index = btn
	InputMap.action_add_event(action, ev)

func build_remap_buttons() -> void:
	for child in remap_container.get_children():
		child.queue_free()
		
	for action in actions_to_remap.keys():
		var hbox = HBoxContainer.new()
		var lbl = Label.new()
		lbl.text = actions_to_remap[action] + ": "
		lbl.custom_minimum_size.x = 120
		
		var btn = Button.new()
		var events = InputMap.action_get_events(action)
		btn.text = events[0].as_text() if events.size() > 0 else "Não definido"
		btn.pressed.connect(_start_listening.bind(action, btn))
		
		hbox.add_child(lbl)
		hbox.add_child(btn)
		remap_container.add_child(hbox)

func _start_listening(action: String, btn: Button) -> void:
	waiting_for_action = action
	waiting_button = btn
	btn.text = "Pressione uma tecla ou botão..."

func _input(event: InputEvent) -> void:
	if waiting_for_action == "":
		return
		
	# Captura tecla do teclado OU botão do controle
	if (event is InputEventKey and event.pressed) or (event is InputEventJoypadButton and event.pressed):
		InputMap.action_erase_events(waiting_for_action)
		InputMap.action_add_event(waiting_for_action, event)
		waiting_button.text = event.as_text()
		waiting_for_action = ""
		waiting_button = null
		get_viewport().set_input_as_handled()

func _on_close_pressed() -> void:
	GameManager.save_settings()
	queue_free() # Fecha o popup e revela a tela que estava por baixo!
