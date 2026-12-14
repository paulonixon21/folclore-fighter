extends Control

@onready var status_label: Label = $StatusLabel
var selecting_p1: bool = true

func _ready() -> void:
	status_label.text = "JOGADOR 1: ESCOLHA SEU LUTADOR"
	# Conecta os 4 botões passando o ID de cada personagem
	$GridContainer/BtnCurupira.pressed.connect(_on_char_selected.bind("curupira"))
	$GridContainer/BtnCaipora.pressed.connect(_on_char_selected.bind("caipora"))
	$GridContainer/BtnBoto.pressed.connect(_on_char_selected.bind("boto"))
	$GridContainer/BtnCuca.pressed.connect(_on_char_selected.bind("cuca"))

func _on_char_selected(char_id: String) -> void:
	if selecting_p1:
		GameManager.p1_character = char_id
		selecting_p1 = false
		status_label.text = "JOGADOR 2: ESCOLHA SEU LUTADOR"
	else:
		GameManager.p2_character = char_id
		get_tree().change_scene_to_file("res://scenes/ui/StageSelect.tscn")
