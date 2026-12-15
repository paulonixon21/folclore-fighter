extends Control

func _on_btn_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/CharacterSelect.tscn")

func _ready() -> void:
	$HBoxContainer/BtnFloresta.pressed.connect(_on_stage_selected.bind("Floresta"))
	$HBoxContainer/BtnBeiraRio.pressed.connect(_on_stage_selected.bind("BeiraRio"))
	$HBoxContainer/BtnCaverna.pressed.connect(_on_stage_selected.bind("Caverna"))

func _on_stage_selected(stage_name: String) -> void:
	GameManager.selected_stage = stage_name
	get_tree().change_scene_to_file("res://scenes/BattleScene.tscn")
