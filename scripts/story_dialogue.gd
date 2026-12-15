extends Control

@onready var background: ColorRect = $Background
@onready var speaker_label: Label = $DialoguePanel/SpeakerLabel
@onready var text_label: Label = $DialoguePanel/TextLabel
@onready var next_button: Button = $DialoguePanel/NextButton

var lines: Array = []
var current_line_index: int = 0

func _ready() -> void:
	next_button.pressed.connect(_on_next_pressed)
	setup_visuals()
	load_dialogue_lines()
	show_current_line()

func setup_visuals() -> void:
	match GameManager.selected_stage:
		"Floresta": background.color = Color(0.12, 0.28, 0.12)
		"BeiraRio": background.color = Color(0.12, 0.20, 0.38)
		"Caverna":  background.color = Color(0.20, 0.10, 0.25)

func load_dialogue_lines() -> void:
	var battle = GameManager.story_battles[GameManager.story_step]
	lines = battle["post_dialogue"] if GameManager.showing_post_battle else battle["pre_dialogue"]
	current_line_index = 0

func show_current_line() -> void:
	if current_line_index >= lines.size():
		finish_dialogue()
		return
		
	var entry = lines[current_line_index]
	speaker_label.text = entry["speaker"]
	text_label.text = entry["text"]

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("p1_punch"):
		_on_next_pressed()

func _on_next_pressed() -> void:
	current_line_index += 1
	show_current_line()

func finish_dialogue() -> void:
	if not GameManager.showing_post_battle:
		get_tree().change_scene_to_file("res://scenes/BattleScene.tscn")
	else:
		GameManager.showing_post_battle = false
		GameManager.story_step += 1
		
		if GameManager.story_step < GameManager.story_battles.size():
			GameManager.save_game()
			# Vai para a seleção de personagem para escolher o herói da próxima luta
			get_tree().change_scene_to_file("res://scenes/ui/CharacterSelect.tscn")
		else:
			GameManager.unlock_story_rewards()
			get_tree().change_scene_to_file("res://scenes/ui/TitleScreen.tscn") # Confira seu caminho aqui!