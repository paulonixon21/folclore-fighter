extends CharacterBody2D
class_name BaseFighter

@export var player_prefix: String = "p1_" # Mudar para "p2_" no segundo jogador
@export var is_cpu: bool = false

# Atributos ajustáveis por personagem no Inspector
@export_group("Stats")
@export var max_hp: int = 200
@export var walk_speed: float = 260.0
@export var jump_force: float = -620.0
@export var gravity: float = 1600.0

enum State { IDLE, WALK, JUMP, CROUCH, ATTACK, BLOCK, HITSTUN, KO }

const STATE_TO_ANIM := {
	State.IDLE: "idle",
	State.WALK: "walk",
	State.JUMP: "jump",
	State.CROUCH: "crouch",
	State.BLOCK: "block",
	State.HITSTUN: "hitstun",
	State.KO: "ko",
}

var current_state: State = State.IDLE
var _active_anim: String = ""
var current_hp: int
var opponent: BaseFighter = null
var facing_dir: int = 1 # 1 = direita, -1 = esquerda
var can_move: bool = true
var start_position: Vector2

@onready var visuals: Node2D = $Visuals
@onready var hitbox: Area2D = $Visuals/Hitbox
@onready var anim: AnimationPlayer = $AnimationPlayer

func _ready() -> void:
	start_position = global_position
	current_hp = max_hp
	hitbox.monitoring = false
	hitbox.area_entered.connect(_on_hitbox_area_entered)
	anim.animation_finished.connect(_on_animation_finished)
	update_animation()

func _physics_process(delta: float) -> void:
	apply_gravity(delta)

	if can_move:
		update_facing()
		if current_state in [State.IDLE, State.WALK, State.CROUCH]:
			if is_cpu:
				process_cpu_ai()
			else:
				process_player_input()
	else:
		velocity.x = 0
	move_and_slide()
	update_animation()

func update_animation() -> void:
	if current_state == State.ATTACK:
		return
	var anim_name: String = STATE_TO_ANIM.get(current_state, "")
	if anim_name != "" and anim.has_animation(anim_name) and _active_anim != anim_name:
		_active_anim = anim_name
		if anim.current_animation == anim_name:
			anim.seek(0.0, true)
		else:
			anim.play(anim_name)

func _on_animation_finished(_anim_name: StringName) -> void:
	if current_state == State.ATTACK:
		hitbox.set_deferred("monitoring", false)
		current_state = State.IDLE

func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	elif current_state == State.JUMP and velocity.y >= 0:
		current_state = State.IDLE

func update_facing() -> void:
	if opponent and is_on_floor() and current_state in [State.IDLE, State.WALK, State.CROUCH]:
		var new_dir = 1 if opponent.global_position.x > global_position.x else -1
		if new_dir != facing_dir:
			facing_dir = new_dir
			visuals.scale.x = facing_dir

func process_player_input() -> void:
	var dir_x = Input.get_axis(player_prefix + "left", player_prefix + "right")
	var crouch = Input.is_action_pressed(player_prefix + "down")
	
	# Ataques
	if Input.is_action_just_pressed(player_prefix + "punch"):
		start_attack("punch")
		return
	elif Input.is_action_just_pressed(player_prefix + "kick"):
		start_attack("kick")
		return
	elif Input.is_action_just_pressed(player_prefix + "special"):
		start_attack("special")
		return
	
	# Pulo
	if Input.is_action_just_pressed(player_prefix + "up") and is_on_floor():
		velocity.y = jump_force
		current_state = State.JUMP
		return
		
	# Agachar
	if crouch and is_on_floor():
		velocity.x = 0
		current_state = State.CROUCH
		return
		
	# Andar
	if dir_x != 0:
		velocity.x = dir_x * walk_speed
		current_state = State.WALK
	else:
		velocity.x = 0
		current_state = State.IDLE

func reset_fighter(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	current_hp = max_hp
	current_state = State.IDLE
	visuals.modulate = Color.WHITE
	hitbox.set_deferred("monitoring", false)
	if has_node("Visuals/Hitbox/ColorRect"):
		$Visuals/Hitbox/ColorRect.visible = false
	_active_anim = ""
	anim.stop()
	update_facing()
	update_animation()

func start_attack(attack_name: String) -> void:
	velocity.x = 0
	current_state = State.ATTACK
	if anim.has_animation(attack_name):
		_active_anim = attack_name
		hitbox.set_deferred("monitoring", false)
		if anim.current_animation == attack_name:
			anim.seek(0.0, true)
		else:
			anim.play(attack_name)
	else:
		_active_anim = ""
		# Fallback caso ainda não tenha animação criada (testes com placeholder)
		hitbox.monitoring = true
		if has_node("Visuals/Hitbox/ColorRect"):
			$Visuals/Hitbox/ColorRect.visible = true
		await get_tree().create_timer(0.15).timeout
		hitbox.monitoring = false
		if has_node("Visuals/Hitbox/ColorRect"):
			$Visuals/Hitbox/ColorRect.visible = false
		await get_tree().create_timer(0.2).timeout
		if current_state == State.ATTACK:
			current_state = State.IDLE
			
func is_blocking() -> bool:
	# Padrão Street Fighter: segurar para trás enquanto o oponente ataca defende
	if is_cpu:
		return randf() < 0.35 # IA tem 35% de chance de defender ao ser atacada
	var back_action = player_prefix + ("left" if facing_dir == 1 else "right")
	return Input.is_action_pressed(back_action) and current_state in [State.IDLE, State.WALK, State.CROUCH]

func _on_hitbox_area_entered(area: Area2D) -> void:
	var target = area.get_parent().get_parent() # Sobe de Hurtbox -> Visuals -> BaseFighter
	if target is BaseFighter and target != self:
		target.take_damage(10, facing_dir)
		hitbox.set_deferred("monitoring", false) # Evita acertar múltiplas vezes no mesmo golpe

func take_damage(amount: int, knockback_dir: int) -> void:
	if current_state == State.KO or not can_move:
		return

	if is_blocking():
		current_hp -= int(amount * 0.2)
		velocity.x = knockback_dir * 120.0
		if current_hp <= 0:
			current_hp = 0
			current_state = State.KO
			_active_anim = ""
			update_animation()
			trigger_hitstop(0.06, true)
			return
		current_state = State.BLOCK
		_active_anim = ""
		update_animation()
		trigger_hitstop(0.03, false)
		await get_tree().create_timer(0.18).timeout
		if current_hp > 0 and current_state == State.BLOCK:
			current_state = State.IDLE
	else:
		current_hp -= amount
		velocity.x = knockback_dir * 220.0
		if current_hp <= 0:
			current_hp = 0
			current_state = State.KO
			_active_anim = ""
			update_animation()
			trigger_hitstop(0.06, true)
			return
		current_state = State.HITSTUN
		_active_anim = ""
		update_animation()
		trigger_hitstop(0.06, true) # Impacto forte com tremor de tela
		await get_tree().create_timer(0.25).timeout
		if current_hp > 0 and current_state == State.HITSTUN:
			current_state = State.IDLE

func trigger_hitstop(duration: float, shake_camera: bool) -> void:
	# Chama o tremor da câmera na BattleScene
	if shake_camera and get_parent().has_method("apply_screen_shake"):
		get_parent().apply_screen_shake(10.0)
	
	# Pisca o visual de vermelho intenso por 0.12s (independente do time_scale)
	visuals.modulate = Color(1.0, 0.2, 0.2)
	
	# Micro-pausa dramática (Hitstop)
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	
	# Mantém a cor de dano só mais um instante para o olho registrar
	await get_tree().create_timer(0.08).timeout
	visuals.modulate = Color.WHITE

# IA simples provisória para testes
func process_cpu_ai() -> void:
	if not opponent:
		return
	var dist = abs(opponent.global_position.x - global_position.x)
	if dist > 110:
		velocity.x = facing_dir * (walk_speed * 0.8)
		current_state = State.WALK
	else:
		velocity.x = 0
		if randf() < 0.04: # Frequência de ataque por frame de física
			start_attack("punch")
			
