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

var lines: Array = []
var current_line_index: int = 0

func _ready() -> void:
	if has_node("Background"):
		$Background.visible = false
	next_button.pressed.connect(_on_next_pressed)
	load_dialogue_lines()
	show_current_line()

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

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("p1_punch"):
		var vp = get_viewport()
		if vp:
			vp.set_input_as_handled()
		_on_next_pressed()

func _on_next_pressed() -> void:
	current_line_index += 1
	show_current_line()
