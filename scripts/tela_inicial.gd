extends Control

const SETTINGS_SCENE = preload("res://scenes/ui/SettingsMenu.tscn")


func _ready() -> void:
	get_tree().paused = false
	$BtnSettings.pressed.connect(GameManager.open_settings)
	$Button.grab_focus()

func _on_button_pressed() -> void:
	GameManager.play_select()
	get_tree().change_scene_to_file("res://scenes/ui/ModeSelect.tscn")
