extends Node2D


# --- Configurações da Câmera Dinâmica ---
@export var cam_follow_speed: float = 6.0
@export var cam_zoom_speed: float = 5.0
@export var min_zoom: float = 1.0       # Quão longe/aberta ela pode ficar
@export var max_zoom: float = 1.05       # Quão perto/fechada ela fica (no spawn ou corpo a corpo)
@export var screen_margin: float = 350.0 # Folga lateral para os lutadores não encostarem na borda
@export var cam_vertical_offset: float = -180.0 # Sobe um pouco a visão para não focar só no chão

@onready var camera: Camera2D = $Camera2D
@onready var p1_bar: ProgressBar = $HUD/P1HealthBar
@onready var p2_bar: ProgressBar = $HUD/P2HealthBar
@onready var p1_rounds_label: Label = $HUD/P1RoundsLabel
@onready var p2_rounds_label: Label = $HUD/P2RoundsLabel
@onready var timer_label: Label = $HUD/TimerLabel
@onready var result_label: Label = $HUD/ResultLabel
@onready var game_over_panel: Panel = $HUD/GameOverPanel
@onready var btn_rematch: Button = $HUD/GameOverPanel/BtnRematch
@onready var btn_quit: Button = $HUD/GameOverPanel/BtnQuit
@onready var pause_panel: Panel = $HUD/PausePanel
@onready var btn_resume: Button = $HUD/PausePanel/BtnResume
@onready var btn_quit_match: Button = $HUD/PausePanel/BtnQuitMatch
@onready var btn_settings_pause: Button = $HUD/PausePanel/BtnSettingsPause
@onready var sfx_fight: AudioStreamPlayer = $SfxFight

const SETTINGS_SCENE = preload("res://scenes/ui/SettingsMenu.tscn")
const DIALOGUE_SCENE = preload("res://scenes/ui/StoryDialogue.tscn")
const ROUND_EMPTY = preload("res://assets/ui/textures/round_empty.png")
const ROUND_FILLED = preload("res://assets/ui/textures/round_filled.png")

const STAGE_TEXTURES := {
	"Floresta": preload("res://assets/stages/map_floresta.webp"),
	"BeiraMar": preload("res://assets/stages/map_beira_mar.webp"),
	"Caverna": preload("res://assets/stages/map_caverna.webp"),
	"Dunas": preload("res://assets/stages/map_dunas.webp")
}

const ANNOUNCEMENTS = {
	"ROUND 1": preload("res://assets/ui/announcements/round_1.png"),
	"ROUND 2": preload("res://assets/ui/announcements/round_2.png"),
	"ROUND 3": preload("res://assets/ui/announcements/round_3.png"),
	"LUTEM!": preload("res://assets/ui/announcements/lutem.png"),
	"K.O.!": preload("res://assets/ui/announcements/ko.png"),
	"TEMPO ESGOTADO!": preload("res://assets/ui/announcements/tempo_esgotado.png"),
	"JOGADOR 1 VENCEU A LUTA!": preload("res://assets/ui/announcements/p1_venceu.png"),
	"JOGADOR 2 VENCEU A LUTA!": preload("res://assets/ui/announcements/p2_venceu.png")
}

var min_player_distance: float = 350.0

var p1: CharacterBody2D
var p2: CharacterBody2D

var p1_wins: int = 0
var p2_wins: int = 0
var current_round: int = 1
var time_left: float = 99.0
var round_active: bool = false
var shake_strength: float = 0.0

func _ready() -> void:
	GameManager.stop_menu_music()
	game_over_panel.visible = false
	btn_rematch.pressed.connect(_on_rematch_pressed)
	btn_quit.pressed.connect(_on_quit_pressed)
	pause_panel.visible = false
	btn_resume.pressed.connect(_on_resume_pressed)
	btn_quit_match.pressed.connect(_on_quit_match_pressed)
	btn_settings_pause.pressed.connect(_on_settings_pause_pressed)
	
	setup_stage_visual()
	spawn_fighters()
	setup_hud_portraits()
	update_round_icons()
	setup_camera()
	
	if GameManager.current_mode == "STORY":
		await play_story_intro()
		
	start_round()

func setup_hud_portraits() -> void:
	$HUD/P1Portrait.texture = load(
		"res://assets/portraits/%s.png" % GameManager.p1_character
	) as Texture2D

	$HUD/P2Portrait.texture = load(
		"res://assets/portraits/%s.png" % GameManager.p2_character
	) as Texture2D

func setup_stage_visual() -> void:
	$StageArt.texture = STAGE_TEXTURES.get(
		GameManager.selected_stage,
		STAGE_TEXTURES["Floresta"]
	)

func spawn_fighters() -> void:
	var p1_scene = load(GameManager.character_scenes[GameManager.p1_character])
	var p2_scene = load(GameManager.character_scenes[GameManager.p2_character])
	
	p1 = p1_scene.instantiate()
	p2 = p2_scene.instantiate()

	p1.player_prefix = "p1_"
	p1.is_cpu = false
	
	p2.player_prefix = "p2_"
	p2.is_cpu = (GameManager.current_mode == "VERSUS_CPU" or GameManager.current_mode == "STORY")
	
	add_child(p1)
	add_child(p2)
	
	p1.opponent = p2
	p2.opponent = p1

	p1_bar.max_value = p1.max_hp
	p2_bar.max_value = p2.max_hp
	p1_bar.value = p1.max_hp
	p2_bar.value = p2.max_hp
	
func set_announcement(message: String) -> void:
	var graphic: TextureRect = result_label.get_node("Announcement")

	if ANNOUNCEMENTS.has(message):
		result_label.text = ""
		graphic.texture = ANNOUNCEMENTS[message]
		graphic.show()
	else:
		graphic.hide()
		result_label.text = message	

func play_story_intro() -> void:
	round_active = false
	p1.can_move = false
	p2.can_move = false
	result_label.visible = false

	p1.set_physics_process(false)
	p2.set_physics_process(false)

	var target_p1: Vector2 = $SpawnP1.global_position
	var target_p2: Vector2 = $SpawnP2.global_position

	p1.reset_fighter(Vector2(target_p1.x - 500.0, target_p1.y))
	p2.reset_fighter(Vector2(target_p2.x + 500.0, target_p2.y))

	p1.facing_dir = 1
	p1.visuals.scale.x = 1
	p2.facing_dir = -1
	p2.visuals.scale.x = -1

	var tween = create_tween().set_parallel(true)

	tween.tween_property(p1, "global_position:x", target_p1.x, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(p2, "global_position:x", target_p2.x, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await tween.finished

	p1.set_physics_process(true)
	p2.set_physics_process(true)

	GameManager.showing_post_battle = false
	await _show_story_dialogue()
	
	

func start_round() -> void:
	round_active = false
	time_left = 99.0
	timer_label.text = "99"
	
	p1.can_move = false
	p2.can_move = false
	p1.reset_fighter($SpawnP1.global_position)
	p2.reset_fighter($SpawnP2.global_position)

	p1.facing_dir = 1
	p1.visuals.scale.x = abs(p1.visuals.scale.x)
	p2.facing_dir = -1
	p2.visuals.scale.x = -abs(p2.visuals.scale.x)
	
	p1_bar.value = p1.max_hp
	p2_bar.value = p2.max_hp
	
	set_announcement("ROUND " + str(current_round))
	result_label.visible = true
	await get_tree().create_timer(1.2).timeout
	
	set_announcement("LUTEM!")
	sfx_fight.play()
	await get_tree().create_timer(0.6).timeout
	
	result_label.visible = false
	p1.can_move = true
	p2.can_move = true
	round_active = true

func _process(delta: float) -> void:
	process_camera_shake(delta)
	
	if not round_active or not p1 or not p2:
		return
		
	p1_bar.value = p1.current_hp
	p2_bar.value = p2.current_hp
	
	time_left -= delta
	timer_label.text = str(maxi(0, ceili(time_left)))
	
	if p1.current_hp <= 0:
		end_round(2, "K.O.!")
	elif p2.current_hp <= 0:
		end_round(1, "K.O.!")
	elif time_left <= 0:
		var winner = 1 if p1.current_hp >= p2.current_hp else 2
		end_round(winner, "TEMPO ESGOTADO!")
	
	update_camera(delta)

func end_round(winner_id: int, announcement: String) -> void:
	round_active = false
	p1.can_move = false
	p2.can_move = false
	
	if winner_id == 1:
		p1_wins += 1
	else:
		p2_wins += 1
		
	update_round_icons()
	
	set_announcement(announcement)
	result_label.visible = true
	await get_tree().create_timer(2.0).timeout
	
	if p1_wins >= 2:
		end_match("JOGADOR 1 VENCEU A LUTA!")
	elif p2_wins >= 2:
		end_match("JOGADOR 2 VENCEU A LUTA!")
	else:
		current_round += 1
		start_round()

func update_round_icons() -> void:
	p1_rounds_label.text = ""
	p2_rounds_label.text = ""

	$HUD/P1RoundsLabel/Round1.texture = ROUND_FILLED if p1_wins >= 1 else ROUND_EMPTY
	$HUD/P1RoundsLabel/Round2.texture = ROUND_FILLED if p1_wins >= 2 else ROUND_EMPTY

	$HUD/P2RoundsLabel/Round1.texture = ROUND_FILLED if p2_wins >= 1 else ROUND_EMPTY
	$HUD/P2RoundsLabel/Round2.texture = ROUND_FILLED if p2_wins >= 2 else ROUND_EMPTY

func end_match(final_text: String) -> void:
	set_announcement(final_text)
	result_label.visible = true
	await get_tree().create_timer(2.0).timeout
	result_label.visible = false

	# Diálogo pós-luta do Modo História
	if GameManager.current_mode == "STORY" and p1_wins >= 2:
		GameManager.showing_post_battle = true

		await _show_story_dialogue()

		GameManager.showing_post_battle = false
		GameManager.story_step += 1

		if GameManager.story_step < GameManager.story_battles.size():
			GameManager.save_game()
			get_tree().change_scene_to_file("res://scenes/ui/CharacterSelect.tscn")
		else:
			GameManager.unlock_story_rewards()
			get_tree().change_scene_to_file("res://scenes/ui/TitleScreen.tscn")
	else:
		$HUD/GameOverPanel/WinnerHeading.texture = ANNOUNCEMENTS.get(final_text) as Texture2D
		game_over_panel.visible = true
		btn_rematch.grab_focus()

func _on_rematch_pressed() -> void:
	get_tree().reload_current_scene()

func _on_quit_pressed() -> void:
	GameManager.play_menu_music()
	if GameManager.current_mode == "STORY":
		get_tree().change_scene_to_file("res://scenes/ui/TitleScreen.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/ui/CharacterSelect.tscn")

func apply_screen_shake(amount: float) -> void:
	shake_strength = amount

func process_camera_shake(delta: float) -> void:
	if shake_strength > 0 and has_node("Camera2D"):
		shake_strength = lerpf(shake_strength, 0.0, 15.0 * delta)
		$Camera2D.offset = Vector2(
			randf_range(-shake_strength, shake_strength),
			randf_range(-shake_strength, shake_strength)
		)
	elif has_node("Camera2D"):
		$Camera2D.offset = Vector2.ZERO

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and round_active:
		toggle_pause()

func toggle_pause() -> void:
	var is_paused = not get_tree().paused
	get_tree().paused = is_paused
	pause_panel.visible = is_paused
	if is_paused:
		btn_resume.grab_focus()

func _on_resume_pressed() -> void:
	toggle_pause()

func _on_quit_match_pressed() -> void:
	GameManager.play_menu_music()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/TitleScreen.tscn")

func _on_settings_pause_pressed() -> void:
	var settings_popup = SETTINGS_SCENE.instantiate()
	$HUD.add_child(settings_popup)


func _show_story_dialogue() -> void:
	$HUD.hide()

	var dialogue_ui = DIALOGUE_SCENE.instantiate()
	$StoryLayer.add_child(dialogue_ui)

	await dialogue_ui.dialogue_finished

	$HUD.show()

func setup_camera() -> void:
	camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	camera.offset = Vector2.ZERO

	
	min_player_distance = abs($SpawnP2.global_position.x - $SpawnP1.global_position.x)
	
	# Garante que os limites sejam exatamente o retângulo do StageBackground
	var bg_rect: Rect2 = Rect2($StageArt.global_position, $StageArt.size)
	camera.limit_left = int(bg_rect.position.x)
	camera.limit_right = int(bg_rect.end.x)
	camera.limit_top = int(bg_rect.position.y)
	camera.limit_bottom = int(bg_rect.end.y)
	camera.limit_smoothed = true
	
	# Começa no centro dos spawns
	camera.global_position = Vector2(
		($SpawnP1.global_position.x + $SpawnP2.global_position.x) * 0.5,
		638.0 + cam_vertical_offset
	)
	camera.zoom = Vector2(max_zoom, max_zoom)

func update_camera(delta: float) -> void:
	if not is_instance_valid(p1) or not is_instance_valid(p2):
		return
		
	# 1. Ponto médio entre os dois jogadores
	var midpoint_x: float = (p1.global_position.x + p2.global_position.x) * 0.5
	var midpoint_y: float = (p1.global_position.y + p2.global_position.y) * 0.5 + cam_vertical_offset
	var target_pos := Vector2(midpoint_x, midpoint_y)
	
	camera.global_position = camera.global_position.lerp(target_pos, cam_follow_speed * delta)
	
	# 2. Distância entre os jogadores (nunca menor que a distância dos Spawns)
	var dist_x: float = abs(p1.global_position.x - p2.global_position.x)
	var clamped_dist: float = max(dist_x, min_player_distance)
	
	# 3. Calcula o zoom necessário para caber a distância + margem na largura da tela
	var viewport_width: float = get_viewport_rect().size.x
	var desired_zoom_val: float = viewport_width / (clamped_dist + screen_margin)
	desired_zoom_val = clamp(desired_zoom_val, min_zoom, max_zoom)
	
	var target_zoom := Vector2(desired_zoom_val, desired_zoom_val)
	camera.zoom = camera.zoom.lerp(target_zoom, cam_zoom_speed * delta)

