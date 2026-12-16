extends Node

var current_mode: String = "VERSUS_P2" # "VERSUS_P2", "VERSUS_CPU", "STORY"
var p1_character: String = "curupira"
var p2_character: String = "caipora"
var selected_stage: String = "Floresta"


#settings
const SETTINGS_PATH = "user://folclore_settings.json"
var music_volume: float = 0.8
var sfx_volume: float = 0.8
var p1_use_gamepad: bool = false
var p2_use_gamepad: bool = false

var character_scenes: Dictionary = {
	"curupira": "res://scenes/fighters/curupira.tscn",
	"caipora": "res://scenes/fighters/caipora.tscn",
	"boto": "res://scenes/fighters/boto.tscn",
	"cuca": "res://scenes/fighters/cuca.tscn"
}

# Boto e Cuca começam bloqueados até vencer o Modo História
var unlocked_characters: Dictionary = {
	"curupira": true,
	"caipora": true,
	"boto": false,
	"cuca": false
}

# --- Controle do Modo História ---
var story_step: int = 0
var showing_post_battle: bool = false
const SAVE_PATH = "user://folclore_save.json"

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
		"stage": "BeiraRio",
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

func _ready() -> void:
	load_game()
	load_settings()

func setup_ui_navigation_keys() -> void:
	# Permite navegar e confirmar botões em TODAS as telas com W/A/S/D + J ou Setas + Enter/Num1
	var ui_bindings: Dictionary = {
		"ui_up": [KEY_W, KEY_UP],
		"ui_down": [KEY_S, KEY_DOWN],
		"ui_left": [KEY_A, KEY_LEFT],
		"ui_right": [KEY_D, KEY_RIGHT],
		"ui_accept": [KEY_J, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_KP_1]
	}
	for ui_action in ui_bindings.keys():
		for keycode in ui_bindings[ui_action]:
			var already_has := false
			for ev in InputMap.action_get_events(ui_action):
				if ev is InputEventKey and ev.physical_keycode == keycode:
					already_has = true
					break
			if not already_has:
				var new_ev = InputEventKey.new()
				new_ev.physical_keycode = keycode
				InputMap.action_add_event(ui_action, new_ev)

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
			# Compatibilidade caso exista o save antigo só com os personagens
			if data.has("unlocked"):
				unlocked_characters = data["unlocked"]
				story_step = data.get("story_step", 0)
			else:
				unlocked_characters = data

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
	if not FileAccess.file_exists(SETTINGS_PATH):
		apply_audio_volumes()
		return
	var file = FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file:
		var data = JSON.parse_string(file.get_as_text())
		if data is Dictionary:
			music_volume = data.get("music_volume", 0.8)
			sfx_volume = data.get("sfx_volume", 0.8)
			p1_use_gamepad = data.get("p1_use_gamepad", false)
			p2_use_gamepad = data.get("p2_use_gamepad", false)
	apply_audio_volumes()

func apply_audio_volumes() -> void:
	var m_idx = AudioServer.get_bus_index("Music")
	var s_idx = AudioServer.get_bus_index("SFX")
	if m_idx != -1:
		AudioServer.set_bus_volume_db(m_idx, linear_to_db(music_volume))
	if s_idx != -1:
		AudioServer.set_bus_volume_db(s_idx, linear_to_db(sfx_volume))

const SETTINGS_SCENE = preload("res://scenes/ui/SettingsMenu.tscn")

func open_settings() -> void:
	# Evita abrir duas janelas de configuração ao mesmo tempo
	if get_tree().root.has_node("SettingsMenu"):
		return
	var settings_popup = SETTINGS_SCENE.instantiate()
	get_tree().current_scene.add_child(settings_popup)
