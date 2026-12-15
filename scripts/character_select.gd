extends Control

@onready var status_label: Label = $StatusLabel
var selecting_p1: bool = true

func _on_btn_back_pressed() -> void:
	if GameManager.current_mode != "STORY" and not selecting_p1:
		selecting_p1 = true
		status_label.text = "JOGADOR 1: ESCOLHA SEU LUTADOR"
	else:
		get_tree().change_scene_to_file("res://scenes/ui/ModeSelect.tscn")


func _ready() -> void:
	if GameManager.current_mode == "STORY":
		status_label.text = "MODO HISTÓRIA: ESCOLHA SEU HERÓI"
	else:
		status_label.text = "JOGADOR 1: ESCOLHA SEU LUTADOR"
		
	# Bloqueia Boto e Cuca caso ainda não tenham sido desbloqueados no Modo História
	$GridContainer/BtnBoto.disabled = not GameManager.unlocked_characters.get("boto", false)
	$GridContainer/BtnCuca.disabled = not GameManager.unlocked_characters.get("cuca", false)
	
	# Conecta os 4 botões passando o ID de cada personagem
	$GridContainer/BtnCurupira.pressed.connect(_on_char_selected.bind("curupira"))
	$GridContainer/BtnCaipora.pressed.connect(_on_char_selected.bind("caipora"))
	$GridContainer/BtnBoto.pressed.connect(_on_char_selected.bind("boto"))
	$GridContainer/BtnCuca.pressed.connect(_on_char_selected.bind("cuca"))

func _on_char_selected(char_id: String) -> void:
	if GameManager.current_mode == "STORY":
		if GameManager.story_step > 0:
			GameManager.continue_story_with_hero(char_id)
		else:
			GameManager.start_story_mode(char_id)
		get_tree().change_scene_to_file("res://scenes/ui/StoryDialogue.tscn")
		return
		
	# Fluxo normal para 1v1 e vs CPU
	if selecting_p1:
		GameManager.p1_character = char_id
		selecting_p1 = false
		status_label.text = "JOGADOR 2: ESCOLHA SEU LUTADOR"
	else:
		GameManager.p2_character = char_id
		get_tree().change_scene_to_file("res://scenes/ui/StageSelect.tscn")
