extends Control

const SETTINGS_SCENE = preload("res://scenes/ui/SettingsMenu.tscn")

func _on_btn_versus_p2_pressed() -> void:
	GameManager.current_mode = "VERSUS_P2"
	get_tree().change_scene_to_file("res://scenes/ui/CharacterSelect.tscn")

func _on_btn_versus_cpu_pressed() -> void:
	GameManager.current_mode = "VERSUS_CPU"
	get_tree().change_scene_to_file("res://scenes/ui/CharacterSelect.tscn")

func _on_btn_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/TitleScreen.tscn")

func _on_btn_versus_p_2_pressed() -> void:
	pass # Replace with function body.


func _ready() -> void:
	$BtnSettings.pressed.connect(GameManager.open_settings)

func _on_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/ModeSelect.tscn")

func _on_btn_story_pressed() -> void:
	GameManager.current_mode = "STORY"
	get_tree().change_scene_to_file("res://scenes/ui/CharacterSelect.tscn")
