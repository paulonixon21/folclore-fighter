extends Node

const SAVE_PATH = "user://folclore_save.json"

# Modos possíveis: "STORY", "VERSUS_CPU", "VERSUS_P2"
var current_mode: String = "VERSUS_P2"
var story_stage_index: int = 0

# Escolhas da partida atual
var p1_character: String = "curupira"
var p2_character: String = "caipora"
var selected_stage: String = "res://scenes/stages/Floresta.tscn"

# Progresso de desbloqueio
var unlocked_characters: Dictionary = {
	"curupira": true,
	"caipora": true,
	"boto": true,
	"cuca": true
}

# Mapeamento dos personagens (por enquanto todos podem apontar para o BaseFighter.tscn até você criar as cenas filhas)
var character_scenes: Dictionary = {
	"curupira": "res://scenes/fighters/curupira.tscn",
	"caipora": "res://scenes/fighters/caipora.tscn",
	"boto": "res://scenes/fighters/boto.tscn",
	"cuca": "res://scenes/fighters/cuca.tscn"
}

# Sequência oficial do Modo História
var story_sequence: Array[Dictionary] = [
	{"opponent": "caipora", "stage": "res://scenes/stages/Floresta.tscn", "unlock": ""},
	{"opponent": "boto",    "stage": "res://scenes/stages/BeiraRio.tscn", "unlock": "boto"},
	{"opponent": "cuca",    "stage": "res://scenes/stages/Caverna.tscn",  "unlock": "cuca"}
]

func _ready() -> void:
	load_game()

func unlock_character(char_id: String) -> void:
	if char_id != "" and unlocked_characters.has(char_id):
		unlocked_characters[char_id] = true
		save_game()

func save_game() -> void:
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(unlocked_characters))

func load_game() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
		var data = JSON.parse_string(file.get_as_text())
		if data is Dictionary:
			unlocked_characters.merge(data, true)
