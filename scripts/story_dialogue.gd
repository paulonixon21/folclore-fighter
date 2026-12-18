extends Control

signal dialogue_finished

const PORTRAITS := {
	"curupira": preload("res://assets/portraits/curupira.png"),
	"caipora": preload("res://assets/portraits/caipora.png"),
	"boto": preload("res://assets/portraits/boto.png"),
	"cuca": preload("res://assets/portraits/cuca.png"),
}

@onready var portrait_rect: TextureRect = $DialoguePanel/PortraitRect
@onready var speaker_label: Label = $DialoguePanel/SpeakerLabel
@onready var text_label: Label = $DialoguePanel/TextLabel
@onready var next_button: Button = $DialoguePanel/NextButton
@onready var sfx_dialogue: AudioStreamPlayer = $SfxDialogue

const CHARS_PER_SECOND := 45.0

var typing_tween: Tween
var lines: Array = []
var current_line_index: int = 0

func _ready() -> void:
	if has_node("Background"):
		$Background.visible = false
	next_button.pressed.connect(_on_next_pressed)
	load_dialogue_lines()
	show_current_line()

func _update_dialogue_layout() -> void:
	var has_portrait := portrait_rect.visible
	speaker_label.visible = has_portrait

	$DialoguePanel/PortraitBackground.visible = has_portrait
	$DialoguePanel/PortraitFrame.visible = has_portrait
	$DialoguePanel/DialogueSeparator.visible = has_portrait

	if has_portrait:
		speaker_label.position = Vector2(790, 183)
		speaker_label.size = Vector2(260, 44)

		text_label.position = Vector2(55, 40)
		text_label.size = Vector2(690, 130)
		text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP

		next_button.position = Vector2(534, 185)
		
	else:
		text_label.position = Vector2(55, 40)
		text_label.size = Vector2(970, 130)
		text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

		next_button.position = Vector2(425, 185)

func _start_typewriter() -> void:
	if typing_tween != null and typing_tween.is_valid():
		typing_tween.kill()

	text_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	text_label.visible_ratio = 0.0

	var duration := text_label.text.length() / CHARS_PER_SECOND
	
	sfx_dialogue.play()

	typing_tween = create_tween()
	typing_tween.tween_property(
		text_label,
		"visible_ratio",
		1.0,
		duration
	)
	typing_tween.finished.connect(func(): sfx_dialogue.stop())

func load_dialogue_lines() -> void:
	var battle = GameManager.story_battles[GameManager.story_step]
	lines = battle["post_dialogue"] if GameManager.showing_post_battle else battle["pre_dialogue"]
	current_line_index = 0

func _resolve_portrait_id(entry: Dictionary) -> String:
	if entry.has("portrait") and PORTRAITS.has(entry["portrait"]):
		return entry["portrait"]
	var spk := String(entry.get("speaker", "")).to_lower()
	if spk == "guardião da mata" or spk == "guardiao da mata":
		return GameManager.p1_character
	if spk == "protetor":
		return GameManager.p2_character
	for key in PORTRAITS.keys():
		if spk.contains(key):
			return key
	return ""

func show_current_line() -> void:
	if current_line_index >= lines.size():
		dialogue_finished.emit()
		queue_free()
		return
		
	var entry = lines[current_line_index]
	speaker_label.text = entry["speaker"]
	text_label.text = entry["text"]
	var pid := _resolve_portrait_id(entry)
	if pid != "" and PORTRAITS.has(pid):
		portrait_rect.texture = PORTRAITS[pid]
		portrait_rect.visible = true
	else:
		portrait_rect.texture = null
		portrait_rect.visible = false
		
	_update_dialogue_layout()
	_start_typewriter()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("p1_punch"):
		var vp = get_viewport()
		if vp:
			vp.set_input_as_handled()
		_on_next_pressed()

func _on_next_pressed() -> void:
	if typing_tween != null and typing_tween.is_running():
		typing_tween.kill()
		text_label.visible_ratio = 1.0
		return
		
	sfx_dialogue.stop()
	current_line_index += 1
	show_current_line()
	
