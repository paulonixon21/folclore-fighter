extends Node

const SAVE_PATH = "user://folclore_save.json"
const SETTINGS_PATH = "user://folclore_settings.json"
const SETTINGS_SCENE = preload("res://scenes/ui/SettingsMenu.tscn")

var current_mode: String = "VERSUS_P2" # "VERSUS_P2", "VERSUS_CPU", "STORY"
var p1_character: String = "curupira"
var p2_character: String = "caipora"
var selected_stage: String = "Floresta"

# --- Configurações ---
var music_volume: float = 0.8
var sfx_volume: float = 0.8
var p1_use_gamepad: bool = false
var p2_use_gamepad: bool = false

# --- Personagens ---
var character_scenes: Dictionary = {
	"curupira": "res://scenes/fighters/curupira.tscn",
	"caipora": "res://scenes/fighters/caipora.tscn",
	"boto": "res://scenes/fighters/boto.tscn",
	"cuca": "res://scenes/fighters/cuca.tscn"
}

var unlocked_characters: Dictionary = {
	"curupira": true,
	"caipora": true,
	"boto": false,
	"cuca": false
}

# --- Controle do Modo História ---
var story_step: int = 0
var showing_post_battle: bool = false

var story_battles: Array[Dictionary] = [
	{
		"opponent": "caipora",
		"stage": "Floresta",
		"pre_dialogue": [
			{"speaker": "Guardião da Mata", "text": "Estranhos rastos e fogo apagado perto da aldeia... Quem está por trás disso?"},
			{"speaker": "Protetor", "text": "Antes de seguir rumo ao rio, precisamos testar se você está pronto para o que vem pela frente!"}
		],
		"post_dialogue": [
			{"speaker": "Protetor", "text": "Você luta bem! Moradores disseram que um homem elegante surgiu do rio durante a festa da vila..."},
			{"speaker": "Guardião da Mata", "text": "O Boto Cor-de-Rosa! Ele está enfeitiçando os ribeirinhos. Vamos para a beira do rio!"}
		]
	},
	{
		"opponent": "boto",
		"stage": "BeiraMar",
		"pre_dialogue": [
			{"speaker": "Boto Cor-de-Rosa", "text": "Ora, ora... Vieram estragar a minha festa na margem do rio?"},
			{"speaker": "Guardião da Mata", "text": "Devolva a paz aos moradores da vila, Boto! Seus truques acabam aqui."},
			{"speaker": "Boto Cor-de-Rosa", "text": "Vocês não entendem... A magia da floresta está mudando, e eu só estou do lado de quem vai vencer!"}
		],
		"post_dialogue": [
			{"speaker": "Boto Cor-de-Rosa", "text": "Argh... Você é forte. Mas já é tarde demais: a Cuca já reuniu as ervas na caverna."},
			{"speaker": "Guardião da Mata", "text": "Então ela está por trás de tudo! Vamos até o covil dela agora!"}
		]
	},
	{
		"opponent": "cuca",
		"stage": "Caverna",
		"pre_dialogue": [
			{"speaker": "Cuca", "text": "Hehehe! O Boto falhou em atrasar vocês? Não importa, meu caldeirão já está fervendo!"},
			{"speaker": "Guardião da Mata", "text": "Sua feitiçaria não vai dominar a mata, Cuca!"},
			{"speaker": "Cuca", "text": "Venham sentir o poder das sombras da floresta!"}
		],
		"post_dialogue": [
			{"speaker": "Cuca", "text": "Impossível! Minha magia... dissipada!"},
			{"speaker": "Sistema", "text": "A paz voltou às vilas e à floresta! BOTO COR-DE-ROSA e CUCA foram desbloqueados!"}
		]
	}
]

# Musica 

var music_menu: AudioStreamPlayer
const MENU_MUSIC := preload("res://sounds/musicaMenu001.mp3")
var sfx_select: AudioStreamPlayer
const SELECT_SFX := preload("res://sounds/BotaoSelect.mp3")
var sfx_selectPersonagem: AudioStreamPlayer
const SELECT_SFX_Personagem := preload("res://sounds/BotaoSelectPersonagem.wav")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_game()
	load_settings()
	
	# adicionei linhas em ready ( cristian )
	music_menu = AudioStreamPlayer.new()
	music_menu.stream = MENU_MUSIC
	music_menu.volume_db = -8.0 # ajuste de som
	add_child(music_menu)
	play_menu_music()
	
	sfx_select = AudioStreamPlayer.new()
	sfx_select.stream = SELECT_SFX
	sfx_select.volume_db = 0.0 # ajuste de som
	add_child(sfx_select)
	
	sfx_selectPersonagem = AudioStreamPlayer.new()
	sfx_selectPersonagem.stream = SELECT_SFX_Personagem
	sfx_selectPersonagem.volume_db = 0.0 # ajuste de som
	add_child(sfx_selectPersonagem)
	

func _process(_delta: float) -> void:
	# Mantém sempre um botão focado nas telas de UI para navegação por teclado/controle
	var vp = get_viewport()
	if not vp:
		return
	if vp.gui_get_focus_owner() == null:
		var root = get_tree().current_scene
		if root:
			var first_btn = _find_first_focusable(root)
			if first_btn:
				first_btn.grab_focus()

func _find_first_focusable(node: Node) -> Control:
	if node is Control and node.visible and node.focus_mode != Control.FOCUS_NONE:
		if node is BaseButton or node is Slider:
			if not (node is BaseButton and node.disabled):
				return node
	for child in node.get_children():
		var found = _find_first_focusable(child)
		if found:
			return found
	return null

# --- Modo História ---
func start_story_mode(chosen_hero: String) -> void:
	current_mode = "STORY"
	p1_character = chosen_hero
	showing_post_battle = false
	prepare_current_story_battle()

func continue_story_with_hero(chosen_hero: String) -> void:
	p1_character = chosen_hero
	showing_post_battle = false
	prepare_current_story_battle()

func prepare_current_story_battle() -> void:
	var battle = story_battles[story_step]
	var opp = battle["opponent"]
	if opp == p1_character:
		opp = "curupira" if p1_character == "caipora" else "caipora"
	p2_character = opp
	selected_stage = battle["stage"]

func unlock_story_rewards() -> void:
	unlocked_characters["boto"] = true
	unlocked_characters["cuca"] = true
	story_step = 0
	save_game()

# --- Save / Load Progresso ---
func save_game() -> void:
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		var save_data = {
			"unlocked": unlocked_characters,
			"story_step": story_step
		}
		file.store_string(JSON.stringify(save_data))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file:
		var data = JSON.parse_string(file.get_as_text())
		if data is Dictionary:
			if data.has("unlocked"):
				unlocked_characters = data["unlocked"]
				story_step = data.get("story_step", 0)
			else:
				unlocked_characters = data

# --- Save / Load Configurações ---
func save_settings() -> void:
	var file = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file:
		var data = {
			"music_volume": music_volume,
			"sfx_volume": sfx_volume,
			"p1_use_gamepad": p1_use_gamepad,
			"p2_use_gamepad": p2_use_gamepad
		}
		file.store_string(JSON.stringify(data))

func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var file = FileAccess.open(SETTINGS_PATH, FileAccess.READ)
		if file:
			var data = JSON.parse_string(file.get_as_text())
			if data is Dictionary:
				music_volume = data.get("music_volume", 0.8)
				sfx_volume = data.get("sfx_volume", 0.8)
				p1_use_gamepad = data.get("p1_use_gamepad", false)
				p2_use_gamepad = data.get("p2_use_gamepad", false)
	apply_audio_volumes()
	apply_saved_input_devices()

func apply_audio_volumes() -> void:
	var m_idx = AudioServer.get_bus_index("Music")
	var s_idx = AudioServer.get_bus_index("SFX")
	if m_idx != -1:
		AudioServer.set_bus_volume_db(m_idx, linear_to_db(music_volume))
	if s_idx != -1:
		AudioServer.set_bus_volume_db(s_idx, linear_to_db(sfx_volume))

func apply_saved_input_devices() -> void:
	# Reaplica o preset salvo de P1 e P2 assim que o jogo abre
	apply_player_device(1, p1_use_gamepad)
	apply_player_device(2, p2_use_gamepad)

func apply_player_device(player_num: int, use_gamepad: bool) -> void:
	var prefix := "p1_" if player_num == 1 else "p2_"
	var actions := ["left", "right", "up", "down", "punch", "kick", "special"]
	for act in actions:
		InputMap.action_erase_events(prefix + act)

	if use_gamepad:
		# Se só um jogador usa controle, ele pega o controle 0; se os dois usam, P1=0 e P2=1
		var device_id := 0
		if player_num == 2 and p1_use_gamepad:
			device_id = 1

		_add_joy_btn(prefix + "left", JOY_BUTTON_DPAD_LEFT, device_id)
		_add_joy_btn(prefix + "right", JOY_BUTTON_DPAD_RIGHT, device_id)
		_add_joy_btn(prefix + "up", JOY_BUTTON_DPAD_UP, device_id)
		_add_joy_btn(prefix + "down", JOY_BUTTON_DPAD_DOWN, device_id)

		InputMap.action_set_deadzone(prefix + "left", 0.4)
		InputMap.action_set_deadzone(prefix + "right", 0.4)
		InputMap.action_set_deadzone(prefix + "up", 0.5)
		InputMap.action_set_deadzone(prefix + "down", 0.5)
		_add_joy_axis(prefix + "left", JOY_AXIS_LEFT_X, -1.0, device_id)
		_add_joy_axis(prefix + "right", JOY_AXIS_LEFT_X, 1.0, device_id)
		_add_joy_axis(prefix + "up", JOY_AXIS_LEFT_Y, -1.0, device_id)
		_add_joy_axis(prefix + "down", JOY_AXIS_LEFT_Y, 1.0, device_id)

		_add_joy_btn(prefix + "punch", JOY_BUTTON_X, device_id)
		_add_joy_btn(prefix + "kick", JOY_BUTTON_Y, device_id)
		_add_joy_btn(prefix + "special", JOY_BUTTON_B, device_id)
	else:
		if player_num == 1:
			_add_key("p1_left", KEY_A)
			_add_key("p1_right", KEY_D)
			_add_key("p1_up", KEY_W)
			_add_key("p1_down", KEY_S)
			_add_key("p1_punch", KEY_J)
			_add_key("p1_kick", KEY_K)
			_add_key("p1_special", KEY_L)
		else:
			_add_key("p2_left", KEY_LEFT)
			_add_key("p2_right", KEY_RIGHT)
			_add_key("p2_up", KEY_UP)
			_add_key("p2_down", KEY_DOWN)
			_add_key("p2_punch", KEY_KP_1)
			_add_key("p2_kick", KEY_KP_2)
			_add_key("p2_special", KEY_KP_3)

func _add_key(action: String, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)

func _add_joy_btn(action: String, btn: JoyButton, device_id: int) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.device = device_id
	InputMap.action_add_event(action, ev)

func _add_joy_axis(action: String, axis: JoyAxis, val: float, device_id: int) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = val
	ev.device = device_id
	InputMap.action_add_event(action, ev)	

func open_settings() -> void:
	if get_tree().root.has_node("SettingsMenu"):
		return
	var settings_popup = SETTINGS_SCENE.instantiate()
	get_tree().current_scene.add_child(settings_popup)
	

# funcionamento da musica

func play_menu_music() -> void:
	if not music_menu.playing:
		music_menu.play()

func stop_menu_music() -> void:
	music_menu.stop()
	
func play_select() -> void:
	sfx_select.play()
	
func play_selectPersonagem() -> void:
	sfx_selectPersonagem.play()
