extends CharacterBody2D
class_name BaseFighter

const PROJECTILE_SCENE := preload("res://scenes/projectiles/Projectile.tscn")

@export var player_prefix: String = "p1_" # Mudar para "p2_" no segundo jogador
@export var is_cpu: bool = false

# Atributos ajustáveis por personagem no Inspector
@export_group("Stats")
@export var max_hp: int = 200
@export var walk_speed: float = 260.0
@export var jump_force: float = -850.0
@export var gravity: float = 1600.0
@export var damage_multiplier: float = 1.0 # balanceamento: 0.9 = mais leve, 1.2 = mais forte

@export_group("Especial")
@export var special_cooldown: float = 3.0
@export var special_projectile_texture: Texture2D = null
@export var special_projectile_anims: AnimationLibrary = null
@export var special_projectile_speed: float = 520.0
@export var special_projectile_spawn_delay: float = 0.22
@export var special_projectile_offset: Vector2 = Vector2(90, -90)
@export var special_projectile_hitbox_size: Vector2 = Vector2(80, 48)
@export var special_projectile_angle_deg: float = 0.0
@export var special_projectile_gravity: float = 0.0

@export_group("Golpes")
## Sobrescreve o dano base de um golpe. Ex.: {"kick": 18, "jump_kick": 20}
@export var damage_overrides: Dictionary = {}

@export_group("Colisão entre lutadores")
## Impulso para cima ao pisar na cabeça do oponente (quique leve)
@export var head_bounce_speed: float = 280.0
## Velocidade horizontal ao escorregar para fora da cabeça do oponente
@export var slide_off_speed: float = 340.0

enum State { IDLE, WALK, JUMP, CROUCH, ATTACK, BLOCK, HITSTUN, KO }

const COMBO_WINDOW_TIME := 0.38

const STATE_TO_ANIM := {
	State.IDLE: "idle",
	State.WALK: "walk",
	State.JUMP: "jump",
	State.CROUCH: "crouch",
	State.BLOCK: "block",
	State.HITSTUN: "hitstun",
	State.KO: "ko",
}

const ATTACK_DAMAGE := {
	"punch": 10,
	"punch_2": 12,
	"punch_3": 16,
	"kick": 15,
	"kick_2": 17,
	"kick_3": 21,
	"crouch_punch": 12,
	"crouch_kick": 14,
	"jump_punch": 12,
	"jump_kick": 16,
	"special": 22,
}

const ATTACK_HITBOX_CONFIG := {
	"crouch_punch": {"pos": Vector2(95, -56), "size": Vector2(100, 52), "startup": 0.06, "active": 0.12, "recovery": 0.10},
	"crouch_kick":  {"pos": Vector2(105, -18), "size": Vector2(118, 42), "startup": 0.08, "active": 0.14, "recovery": 0.14},
	"jump_punch":   {"pos": Vector2(82, -55), "size": Vector2(95, 70),  "startup": 0.05, "active": 0.18, "recovery": 0.10},
	"jump_kick":    {"pos": Vector2(90, -30), "size": Vector2(110, 75), "startup": 0.06, "active": 0.22, "recovery": 0.10},
}

var current_state: State = State.IDLE
var _active_anim: String = ""
var _attack_posture: String = "stand"
var _air_attack_used: bool = false
var _attack_seq: int = 0
var _block_crouched: bool = false
var _special_ready: bool = true
var _special_seq: int = 0
var current_attack_damage: int = 10
var _attack_has_hit: bool = false
var _combo_family: String = ""
var _combo_step: int = 0
var _combo_window_timer: float = 0.0
var _queued_combo_family: String = ""

var _stand_push_size: Vector2 = Vector2(76, 190)
var _stand_push_pos: Vector2 = Vector2(0, -85)
var _stand_hurt_size: Vector2 = Vector2(92, 195)
var _stand_hurt_pos: Vector2 = Vector2(0, -87.5)
var _default_hitbox_size: Vector2 = Vector2(95, 75)
var _default_hitbox_pos: Vector2 = Vector2(90, -105)

# Lutador em cima do qual estou pisando (null = nenhum). Atualizado a cada frame.
var _on_fighter: BaseFighter = null
var _was_on_fighter: bool = false

var current_hp: int
var opponent: BaseFighter = null
var facing_dir: int = 1 # 1 = direita, -1 = esquerda
var can_move: bool = true
var start_position: Vector2

# ---------- IA da CPU ----------
const CPU_ATTACK_RANGE := 130.0

# 0 = fácil, 1 = médio, 2 = difícil
# reaction: tempo até reagir a uma ameaça (menor = reflexo melhor)
# block_chance: chance de defender uma ameaça percebida
# think_*/close_*: tempo entre decisões (longe / perto do oponente)
# aggression / attack_chance / special_chance: agressividade geral
# speed: multiplicador da velocidade de andar
# counter_chance: chance de contra-atacar logo depois de defender
# pressure: bônus de agressividade por 1,5 s depois de acertar um golpe
# punish: chance de punir um golpe errado do oponente (ele ficou vulnerável)
# poke: chance de cortar o oponente que está andando na direção dela
# evade: chance de pular um projétil que vem de longe (em vez de só defender)
# antiair: chance (por reflexo) de bater em quem está caindo de um pulo
# combo: chance de continuar batendo se o oponente está em hitstun / defendendo
const CPU_PROFILES := {
	0: {"reaction": 0.50, "block_chance": 0.20, "think_min": 0.60, "think_max": 1.10,
		"aggression": 0.45, "attack_chance": 0.35, "special_chance": 0.15, "speed": 0.65,
		"counter_chance": 0.0, "pressure": 0.0,
		"close_min": 0.50, "close_max": 0.90, "punish": 0.0, "poke": 0.0,
		"evade": 0.0, "antiair": 0.15, "combo": 0.0},
	1: {"reaction": 0.22, "block_chance": 0.50, "think_min": 0.35, "think_max": 0.70,
		"aggression": 0.70, "attack_chance": 0.60, "special_chance": 0.35, "speed": 0.85,
		"counter_chance": 0.35, "pressure": 0.20,
		"close_min": 0.20, "close_max": 0.40, "punish": 0.50, "poke": 0.25,
		"evade": 0.35, "antiair": 0.30, "combo": 0.30},
	2: {"reaction": 0.08, "block_chance": 0.75, "think_min": 0.15, "think_max": 0.40,
		"aggression": 0.85, "attack_chance": 0.80, "special_chance": 0.50, "speed": 1.00,
		"counter_chance": 0.70, "pressure": 0.30,
		"close_min": 0.10, "close_max": 0.25, "punish": 0.90, "poke": 0.50,
		"evade": 0.65, "antiair": 0.50, "combo": 0.60},
}

# Estilo da CPU para este personagem (muda no Inspetor de cada cena)
@export_group("IA da CPU")
@export_enum("balanced", "rushdown", "zoner") var cpu_style: String = "balanced"

# Se o GameManager tiver uma variável "cpu_difficulty", ela é usada no _ready()
var cpu_difficulty: int = 1
var _cpu_plan: String = "approach"   # approach, retreat, wait
var _cpu_think_timer: float = 0.0
var _cpu_react_timer: float = 0.0
var _cpu_threat_seen: bool = false
var _cpu_will_block: bool = false
var _cpu_block_until: int = 0
var _cpu_counter_pending: bool = false
var _cpu_counter_at: int = 0
var _cpu_pressure_until: int = 0
var _cpu_threat_times: Array = []
var _cpu_reflex_timer: float = 0.0
var _cpu_opp_was_attacking: bool = false
var _cpu_opp_attack_since: int = 0
# Humor: alterna entre fases agressivas e defensivas para a CPU não ser robótica
var _cpu_mood: String = "aggressive"   # aggressive, defensive
var _cpu_mood_timer: float = 0.0
# Evitar projétil: só sorteia de novo depois deste instante (ms)
var _cpu_evade_ready_at: int = 0
# Variedade de golpes: lembra os últimos para não repetir sempre o mesmo
var _cpu_last_attacks: Array = []

@onready var visuals: Node2D = $Visuals
@onready var pushbox_col: CollisionShape2D = $CollisionShape2D
@onready var hurtbox_col: CollisionShape2D = $Visuals/Hurtbox/CollisionShape2D
@onready var hitbox: Area2D = $Visuals/Hitbox
@onready var hitbox_col: CollisionShape2D = $Visuals/Hitbox/CollisionShape2D
@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var sfx_punch: AudioStreamPlayer = $SfxPunch
@onready var sfx_pulo: AudioStreamPlayer = $SfxPulo
@onready var sfx_special: AudioStreamPlayer = $SfxEspecial

func _ready() -> void:
	start_position = global_position
	current_hp = max_hp
	if is_cpu:
		# Usa a dificuldade escolhida no jogo, se o GameManager tiver essa variável
		var gm_diff = GameManager.get("cpu_difficulty")
		if gm_diff != null:
			cpu_difficulty = clampi(int(gm_diff), 0, 2)
	if pushbox_col.shape is RectangleShape2D:
		pushbox_col.shape = pushbox_col.shape.duplicate()
		_stand_push_size = (pushbox_col.shape as RectangleShape2D).size
		_stand_push_pos = pushbox_col.position
	if hurtbox_col.shape is RectangleShape2D:
		hurtbox_col.shape = hurtbox_col.shape.duplicate()
		_stand_hurt_size = (hurtbox_col.shape as RectangleShape2D).size
		_stand_hurt_pos = hurtbox_col.position
	if hitbox_col.shape is RectangleShape2D:
		hitbox_col.shape = hitbox_col.shape.duplicate()
		_default_hitbox_size = (hitbox_col.shape as RectangleShape2D).size
		_default_hitbox_pos = hitbox_col.position
	hitbox.monitoring = false
	hitbox.area_entered.connect(_on_hitbox_area_entered)
	anim.animation_finished.connect(_on_animation_finished)
	update_boxes()
	update_animation()

func _physics_process(delta: float) -> void:
	_on_fighter = _find_fighter_underfoot()
	apply_gravity(delta)

	if current_state != State.ATTACK and _combo_window_timer > 0.0:
		_combo_window_timer = max(0.0, _combo_window_timer - delta)
		if _combo_window_timer <= 0.0:
			_combo_family = ""
			_combo_step = 0
			_queued_combo_family = ""

	if can_move:
		update_facing()
		if current_state in [State.IDLE, State.WALK, State.CROUCH]:
			if is_cpu:
				process_cpu_ai(delta)
			else:
				process_player_input()
		elif current_state == State.JUMP:
			if is_cpu:
				process_cpu_air()
			else:
				process_air_input()
		elif current_state == State.ATTACK and not is_cpu and _attack_posture == "stand" and _combo_family != "":
			if _combo_step < 3 and Input.is_action_just_pressed(player_prefix + _combo_family):
				if anim.has_animation(_combo_anim_name(_combo_family, _combo_step + 1)):
					_queued_combo_family = _combo_family
	else:
		velocity.x = 0
	_slide_off_fighter()
	move_and_slide()
	update_boxes()
	update_animation()

# Procura (nas colisões do último move_and_slide) outro lutador sob os meus pés
func _find_fighter_underfoot() -> BaseFighter:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var other := col.get_collider() as BaseFighter
		# normal.y < -0.5 = superfície de "chão" (eu estou em cima dele)
		if other != null and other != self and col.get_normal().y < -0.5:
			return other
	return null

# Ao cair na cabeça do oponente: dá um quique leve e escorrega para o lado,
# em vez de ficar preso em cima dele.
func _slide_off_fighter() -> void:
	if _on_fighter == null:
		_was_on_fighter = false
		return

	# Não deixa o personagem "assumir o controle" em pé na cabeça do outro
	if current_state in [State.IDLE, State.WALK, State.CROUCH]:
		current_state = State.JUMP

	# Só reage no primeiro frame de contato; depois o movimento segue a física normal
	if _was_on_fighter:
		return
	_was_on_fighter = true

	# Direção: para o lado em que estou em relação ao oponente.
	# Se estou quase exatamente em cima, mantém o embalo do pulo (ou volta pelo lado de onde veio).
	var offset_x := global_position.x - _on_fighter.global_position.x
	var dir := signf(offset_x)
	if absf(offset_x) < 8.0:
		dir = signf(velocity.x) if velocity.x != 0.0 else -float(facing_dir)
	if is_on_wall():
		dir = signf(get_wall_normal().x) # encostado na parede: escorrega para o lado livre

	# Se já vinha na mesma direção, mantém a velocidade que tinha
	var speed := slide_off_speed
	if signf(velocity.x) == dir:
		speed = maxf(speed, absf(velocity.x))
	velocity.x = dir * speed
	velocity.y = -head_bounce_speed

func _set_box(col: CollisionShape2D, size: Vector2, pos: Vector2) -> void:
	if col.shape is RectangleShape2D:
		var rect := col.shape as RectangleShape2D
		if rect.size != size:
			rect.size = size
	if col.position != pos:
		col.position = pos

func update_boxes() -> void:
	var is_crouched := (
		current_state == State.CROUCH
		or (current_state == State.ATTACK and _attack_posture == "crouch")
		or (current_state == State.BLOCK and _block_crouched)
	)
	if is_crouched:
		_set_box(pushbox_col, Vector2(76, 122), Vector2(0, -51.0))
		_set_box(hurtbox_col, Vector2(96, 124), Vector2(0, -52.0))
	else:
		_set_box(pushbox_col, _stand_push_size, _stand_push_pos)
		_set_box(hurtbox_col, _stand_hurt_size, _stand_hurt_pos)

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
		_finish_attack()

func apply_gravity(delta: float) -> void:
	# Pisar em outro lutador não conta como pousar: continua "no ar" até chegar ao chão de verdade
	if not is_on_floor() or _on_fighter != null:
		velocity.y += gravity * delta
	else:
		_air_attack_used = false
		if current_state == State.JUMP and velocity.y >= 0:
			current_state = State.IDLE
		elif current_state == State.ATTACK and _attack_posture == "air" and velocity.y >= 0:
			_cancel_attack()
			current_state = State.IDLE

func update_facing() -> void:
	if opponent and is_on_floor() and current_state in [State.IDLE, State.WALK, State.CROUCH]:
		var new_dir = 1 if opponent.global_position.x > global_position.x else -1
		if new_dir != facing_dir:
			facing_dir = new_dir
			visuals.scale.x = facing_dir

func process_air_input() -> void:
	if _air_attack_used:
		return
	if Input.is_action_just_pressed(player_prefix + "punch"):
		_air_attack_used = true
		start_attack("jump_punch", "air")
	elif Input.is_action_just_pressed(player_prefix + "kick"):
		_air_attack_used = true
		start_attack("jump_kick", "air")

func _combo_anim_name(family: String, step: int) -> String:
	return family if step <= 1 else "%s_%d" % [family, step]

func _reset_combo() -> void:
	_combo_family = ""
	_combo_step = 0
	_combo_window_timer = 0.0
	_queued_combo_family = ""

func _start_combo_attack(family: String) -> void:
	_queued_combo_family = ""
	var next_step := 1
	if _combo_family == family and _combo_window_timer > 0.0 and _combo_step >= 1 and _combo_step < 3:
		if anim.has_animation(_combo_anim_name(family, _combo_step + 1)):
			next_step = _combo_step + 1
	_combo_family = family
	_combo_step = next_step
	_combo_window_timer = 0.0
	start_attack(_combo_anim_name(family, next_step), "stand")

func process_player_input() -> void:
	var dir_x = Input.get_axis(player_prefix + "left", player_prefix + "right")
	var crouch = Input.is_action_pressed(player_prefix + "down")

	# Ataques (em pé ou agachado)
	if Input.is_action_just_pressed(player_prefix + "punch"):
		if crouch and is_on_floor():
			_reset_combo()
			start_attack("crouch_punch", "crouch")
		else:
			_start_combo_attack("punch")
		return
	elif Input.is_action_just_pressed(player_prefix + "kick"):
		if crouch and is_on_floor():
			_reset_combo()
			start_attack("crouch_kick", "crouch")
		else:
			_start_combo_attack("kick")
		return
	elif Input.is_action_just_pressed(player_prefix + "special"):
		try_special()
		return

	# Pulo
	if Input.is_action_just_pressed(player_prefix + "up") and is_on_floor():
		_reset_combo()
		sfx_pulo.play()
		velocity.x = dir_x * walk_speed
		velocity.y = jump_force
		current_state = State.JUMP
		return

	# Agachar
	if crouch and is_on_floor():
		_reset_combo()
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
	_cancel_attack()
	_reset_combo()
	_special_seq += 1
	_special_ready = true
	_air_attack_used = false
	_block_crouched = false
	_cpu_block_until = 0
	_cpu_plan = "approach"
	_cpu_threat_seen = false
	_cpu_will_block = false
	_cpu_counter_pending = false
	_cpu_pressure_until = 0
	_cpu_threat_times.clear()
	_cpu_reflex_timer = 0.0
	_cpu_opp_was_attacking = false
	_cpu_mood = "aggressive"
	_cpu_mood_timer = 0.0
	_cpu_evade_ready_at = 0
	_cpu_last_attacks.clear()
	for p in get_tree().get_nodes_in_group("projectiles"):
		if p is FighterProjectile and p.owner_fighter == self:
			p.queue_free()
	global_position = pos
	velocity = Vector2.ZERO
	current_hp = max_hp
	current_state = State.IDLE
	visuals.modulate = Color.WHITE
	_active_anim = ""
	anim.stop()
	update_facing()
	update_boxes()
	update_animation()

func _cancel_attack() -> void:
	_attack_seq += 1
	_attack_posture = "stand"
	_attack_has_hit = false
	current_attack_damage = 0
	_reset_combo()
	hitbox.set_deferred("monitoring", false)
	_set_box(hitbox_col, _default_hitbox_size, _default_hitbox_pos)
	if has_node("Visuals/Hitbox/ColorRect"):
		$Visuals/Hitbox/ColorRect.visible = false

func _finish_attack() -> void:
	var finished_posture := _attack_posture
	_attack_posture = "stand"
	_attack_has_hit = false
	current_attack_damage = 0
	hitbox.set_deferred("monitoring", false)
	_set_box(hitbox_col, _default_hitbox_size, _default_hitbox_pos)
	if has_node("Visuals/Hitbox/ColorRect"):
		$Visuals/Hitbox/ColorRect.visible = false
	if current_state != State.ATTACK:
		return
	if (
		finished_posture == "stand"
		and _combo_family != ""
		and _queued_combo_family == _combo_family
		and _combo_step < 3
		and is_on_floor()
	):
		var next_name := _combo_anim_name(_combo_family, _combo_step + 1)
		_queued_combo_family = ""
		if anim.has_animation(next_name):
			_combo_step += 1
			_combo_window_timer = 0.0
			start_attack(next_name, "stand")
			return
	if (
		finished_posture == "stand"
		and _combo_family != ""
		and _combo_step < 3
		and anim.has_animation(_combo_anim_name(_combo_family, _combo_step + 1))
	):
		_combo_window_timer = COMBO_WINDOW_TIME
	else:
		_reset_combo()
	if not is_on_floor():
		current_state = State.JUMP
	elif not is_cpu and Input.is_action_pressed(player_prefix + "down"):
		current_state = State.CROUCH
	else:
		current_state = State.IDLE

func try_special() -> void:
	if not _special_ready or not is_on_floor():
		return
	if current_state in [State.ATTACK, State.KO, State.HITSTUN, State.BLOCK]:
		return
	_reset_combo()
	_special_ready = false
	_special_seq += 1
	var seq := _special_seq
	usar_especial()
	await get_tree().create_timer(special_cooldown).timeout
	if seq == _special_seq:
		_special_ready = true

func usar_especial() -> void:
	if special_projectile_texture != null and special_projectile_anims != null:
		start_attack("special", "stand")
		var seq := _attack_seq
		var proj_damage := current_attack_damage
		await get_tree().create_timer(special_projectile_spawn_delay).timeout
		if seq != _attack_seq or current_state != State.ATTACK:
			return
		_spawn_special_projectile(proj_damage)
	elif anim.has_animation("special"):
		start_attack("special", "stand")
	else:
		print("Especial ainda não implementado em ", name)

func _spawn_special_projectile(proj_damage: int) -> void:
	var proj := PROJECTILE_SCENE.instantiate() as FighterProjectile
	if proj == null:
		return
	var parent_node := get_parent()
	if parent_node == null:
		proj.queue_free()
		return
	parent_node.add_child(proj)
	proj.global_position = global_position + Vector2(special_projectile_offset.x * facing_dir, special_projectile_offset.y)
	proj.setup(
		self,
		facing_dir,
		special_projectile_speed,
		proj_damage,
		special_projectile_texture,
		special_projectile_anims,
		special_projectile_hitbox_size,
		special_projectile_angle_deg,
		special_projectile_gravity
	)

func start_attack(attack_name: String, posture: String = "stand") -> void:
	_attack_seq += 1
	var seq := _attack_seq
	_attack_posture = posture
	var base_damage: int = damage_overrides.get(attack_name, ATTACK_DAMAGE.get(attack_name, 10))
	current_attack_damage = max(1, int(round(base_damage * damage_multiplier)))
	_attack_has_hit = false
	if posture != "air":
		velocity.x = 0
	current_state = State.ATTACK
	if "special" in attack_name:
		sfx_special.play()
	else:
		sfx_punch.pitch_scale = randf_range(0.9, 1.1)
		sfx_punch.play()
	_set_box(hitbox_col, _default_hitbox_size, _default_hitbox_pos)
	update_boxes()
	if anim.has_animation(attack_name):
		_active_anim = attack_name
		hitbox.set_deferred("monitoring", false)
		if anim.current_animation == attack_name:
			anim.seek(0.0, true)
		else:
			anim.play(attack_name)
	else:
		# Sem animação própria ainda (ex: ataques agachados/aéreos ou placeholders):
		# mantém a pose atual (crouch/jump) e dispara a hitbox dinâmica
		if posture == "stand":
			_active_anim = ""
		var cfg: Dictionary = ATTACK_HITBOX_CONFIG.get(attack_name, {
			"pos": _default_hitbox_pos,
			"size": _default_hitbox_size,
			"startup": 0.0,
			"active": 0.15,
			"recovery": 0.2,
		})
		_set_box(hitbox_col, cfg["size"], cfg["pos"])
		var startup: float = cfg["startup"]
		var active: float = cfg["active"]
		var recovery: float = cfg["recovery"]
		if startup > 0.0:
			hitbox.monitoring = false
			await get_tree().create_timer(startup).timeout
			if seq != _attack_seq or current_state != State.ATTACK:
				return
		hitbox.monitoring = true
		if has_node("Visuals/Hitbox/ColorRect"):
			$Visuals/Hitbox/ColorRect.visible = true
		await get_tree().create_timer(active).timeout
		if seq != _attack_seq or current_state != State.ATTACK:
			return
		hitbox.monitoring = false
		if has_node("Visuals/Hitbox/ColorRect"):
			$Visuals/Hitbox/ColorRect.visible = false
		await get_tree().create_timer(recovery).timeout
		if seq != _attack_seq or current_state != State.ATTACK:
			return
		_finish_attack()

func is_blocking() -> bool:
	if is_cpu:
		return Time.get_ticks_msec() < _cpu_block_until \
			and current_state in [State.IDLE, State.WALK, State.CROUCH]
	# Padrão Street Fighter: segurar para trás enquanto o oponente ataca defende
	var back_action = player_prefix + ("left" if facing_dir == 1 else "right")
	return Input.is_action_pressed(back_action) and current_state in [State.IDLE, State.WALK, State.CROUCH]

func _on_hitbox_area_entered(area: Area2D) -> void:
	if current_state != State.ATTACK or _attack_has_hit:
		return
	var target = area.get_parent().get_parent() # Sobe de Hurtbox -> Visuals -> BaseFighter
	if target is BaseFighter and target != self:
		_attack_has_hit = true
		target.take_damage(current_attack_damage, facing_dir)
		if is_cpu:
			_cpu_on_hit()
		hitbox.set_deferred("monitoring", false) # Evita acertar múltiplas vezes no mesmo golpe

func take_damage(amount: int, knockback_dir: int) -> void:
	if current_state == State.KO or not can_move:
		return

	var blocking := is_blocking()
	var was_crouched := (current_state == State.CROUCH)
	_cancel_attack()

	if blocking:
		current_hp -= int(amount * 0.2)
		if is_cpu:
			_cpu_on_blocked()
		velocity.x = knockback_dir * 120.0
		_block_crouched = was_crouched
		if current_hp <= 0:
			current_hp = 0
			_block_crouched = false
			current_state = State.KO
			_active_anim = ""
			update_boxes()
			update_animation()
			trigger_hitstop(0.06, true)
			return
		current_state = State.BLOCK
		_active_anim = ""
		update_boxes()
		update_animation()
		trigger_hitstop(0.03, false)
		await get_tree().create_timer(0.18).timeout
		if current_hp > 0 and current_state == State.BLOCK:
			_block_crouched = false
			current_state = State.IDLE if is_on_floor() else State.JUMP
	else:
		_block_crouched = false
		current_hp -= amount
		velocity.x = knockback_dir * 220.0
		if current_hp <= 0:
			current_hp = 0
			current_state = State.KO
			_active_anim = ""
			update_boxes()
			update_animation()
			trigger_hitstop(0.06, true)
			return
		current_state = State.HITSTUN
		_active_anim = ""
		update_boxes()
		update_animation()
		trigger_hitstop(0.06, true) # Impacto forte com tremor de tela
		await get_tree().create_timer(0.25).timeout
		if current_hp > 0 and current_state == State.HITSTUN:
			current_state = State.IDLE if is_on_floor() else State.JUMP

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

# ---------- IA da CPU ----------
func process_cpu_ai(delta: float) -> void:
	if opponent == null or opponent.current_state == State.KO:
		velocity.x = 0
		current_state = State.IDLE
		return

	var p: Dictionary = CPU_PROFILES[clampi(cpu_difficulty, 0, 2)]
	var dist: float = absf(opponent.global_position.x - global_position.x)

	# Anota quando o oponente começou a atacar (usado para punir golpes errados)
	var tick := Time.get_ticks_msec()
	var opp_attacking: bool = opponent.current_state == State.ATTACK
	if opp_attacking and not _cpu_opp_was_attacking:
		_cpu_opp_attack_since = tick
	_cpu_opp_was_attacking = opp_attacking

	# Humor: de vez em quando a CPU alterna entre agressiva e defensiva
	_cpu_update_mood(delta)

	# 1) Defesa reativa: tem prioridade sobre tudo
	_cpu_update_defense(delta, p, dist)

	# Pular projétil que vem de longe (em vez de só ficar parada esperando)
	if _cpu_try_evade_projectile(p, tick):
		return

	# Contra-ataque: logo depois de defender, quando o oponente termina a sequência
	if _cpu_counter_pending:
		var now := Time.get_ticks_msec()
		if now > _cpu_counter_at + 700:
			_cpu_counter_pending = false
		elif now >= _cpu_counter_at and opponent.current_state != State.ATTACK:
			_cpu_counter_pending = false
			if dist <= CPU_ATTACK_RANGE + 30.0:
				_cpu_block_until = 0
				_cpu_attack(p)
				return
	if Time.get_ticks_msec() < _cpu_block_until:
		velocity.x = 0
		var low: bool = opponent.current_state == State.ATTACK and opponent._attack_posture == "crouch"
		current_state = State.CROUCH if low else State.IDLE
		return

	# Reflexos rápidos (8 vezes por segundo): punir erro, anti-aéreo, combo e cortar aproximação
	_cpu_reflex_timer -= delta
	if _cpu_reflex_timer <= 0.0:
		_cpu_reflex_timer = 0.12
		if _cpu_reflex(p, dist, tick):
			return

	# 2) Decide o que fazer de tempos em tempos (mais rápido quando está perto)
	_cpu_think_timer -= delta
	if _cpu_think_timer <= 0.0:
		if dist <= CPU_ATTACK_RANGE + 40.0:
			_cpu_think_timer = randf_range(p["close_min"], p["close_max"])
		else:
			_cpu_think_timer = randf_range(p["think_min"], p["think_max"])
		_cpu_decide(p, dist)
		if current_state == State.ATTACK or current_state == State.JUMP:
			return

	# 3) Executa o plano atual (andar, recuar ou esperar)
	_cpu_move(p, dist)

func _cpu_update_mood(delta: float) -> void:
	# No fácil a CPU não muda de humor
	if cpu_difficulty < 1:
		_cpu_mood = "aggressive"
		return
	_cpu_mood_timer -= delta
	if _cpu_mood_timer > 0.0:
		return
	_cpu_mood_timer = randf_range(3.0, 6.0)
	var defensive_chance := 0.30
	match cpu_style:
		"rushdown":
			defensive_chance = 0.15
		"zoner":
			defensive_chance = 0.50
	_cpu_mood = "defensive" if randf() < defensive_chance else "aggressive"

func _cpu_update_defense(delta: float, p: Dictionary, dist: float) -> void:
	var threat: bool = (opponent.current_state == State.ATTACK and dist < 260.0) \
		or _cpu_incoming_projectile()
	if threat and not _cpu_threat_seen:
		# Acabou de perceber a ameaça: sorteia se vai defender e quando
		_cpu_threat_seen = true
		_cpu_react_timer = p["reaction"]
		# Se o jogador está atacando muito, a CPU aprende e defende mais (médio/difícil)
		var now := Time.get_ticks_msec()
		_cpu_threat_times.append(now)
		while _cpu_threat_times.size() > 0 and now - _cpu_threat_times[0] > 4000:
			_cpu_threat_times.pop_front()
		var bonus := 0.0
		if cpu_difficulty >= 1:
			bonus = minf(0.25, 0.08 * maxi(0, _cpu_threat_times.size() - 2))
		# Com pouca vida e no difícil, joga mais seguro
		if cpu_difficulty >= 2 and float(current_hp) / float(max_hp) < 0.25:
			bonus += 0.10
		# Na fase defensiva, defende mais
		if _cpu_mood == "defensive":
			bonus += 0.10
		_cpu_will_block = randf() < minf(0.95, p["block_chance"] + bonus)
	elif not threat:
		_cpu_threat_seen = false
		_cpu_will_block = false
	if _cpu_threat_seen and _cpu_will_block:
		_cpu_react_timer -= delta
		if _cpu_react_timer <= 0.0:
			_cpu_block_until = Time.get_ticks_msec() + 400
			_cpu_will_block = false

# Distância (em x) do projétil inimigo mais próximo que vem na minha direção.
# Retorna -1.0 se não há nenhum.
func _cpu_nearest_projectile_dist() -> float:
	var best := -1.0
	for pr in get_tree().get_nodes_in_group("projectiles"):
		if pr is FighterProjectile and pr.owner_fighter != self and not pr._has_hit:
			var dx: float = global_position.x - pr.global_position.x
			if int(signf(dx)) == pr.direction and absf(dx) < 320.0:
				if best < 0.0 or absf(dx) < best:
					best = absf(dx)
	return best

func _cpu_incoming_projectile() -> bool:
	return _cpu_nearest_projectile_dist() >= 0.0

# Se um projétil vem de longe, às vezes pula por cima dele. Retorna true se pulou.
func _cpu_try_evade_projectile(p: Dictionary, tick: int) -> bool:
	if cpu_difficulty < 1 or not is_on_floor():
		return false
	if tick < _cpu_evade_ready_at or tick < _cpu_block_until:
		return false
	var d := _cpu_nearest_projectile_dist()
	# Janela boa para pular: nem perto demais (não dá tempo), nem longe demais
	if d < 200.0 or d > 320.0:
		return false
	# Sorteia uma vez por projétil (espera um pouco antes de sortear de novo)
	_cpu_evade_ready_at = tick + 700
	if randf() >= p["evade"]:
		return false
	_cpu_will_block = false
	_cpu_threat_seen = true
	_cpu_jump_in()
	return true

func _cpu_decide(p: Dictionary, dist: float) -> void:
	var aggression: float = p["aggression"]
	var attack_chance: float = p["attack_chance"]
	var special_chance: float = p["special_chance"]
	var retreat_bias := 0.5
	match cpu_style:
		"rushdown":
			aggression += 0.15
			attack_chance += 0.10
			retreat_bias = 0.25
		"zoner":
			aggression -= 0.20
			special_chance *= 1.6
			retreat_bias = 0.8
	# Humor defensivo: mais cautelosa, recua mais
	if _cpu_mood == "defensive":
		aggression -= 0.25
		attack_chance -= 0.15
		retreat_bias = minf(1.0, retreat_bias + 0.2)
	# Situação de vida (médio/difícil): vai para cima se o oponente está quase morrendo
	if cpu_difficulty >= 1:
		var opp_ratio := float(opponent.current_hp) / float(maxi(1, opponent.max_hp))
		var my_ratio := float(current_hp) / float(maxi(1, max_hp))
		if opp_ratio < 0.25:
			aggression += 0.15
			attack_chance += 0.15
		elif my_ratio < 0.25 and cpu_difficulty >= 2:
			retreat_bias = minf(1.0, retreat_bias + 0.2)
	# Pressão: depois de acertar um golpe, continua atacando
	if Time.get_ticks_msec() < _cpu_pressure_until:
		attack_chance += p["pressure"]
		retreat_bias = 0.0
	aggression = clampf(aggression, 0.05, 0.95)
	attack_chance = clampf(attack_chance, 0.05, 0.95)

	# Especial de projétil à distância
	if dist > 220.0 and _has_ranged_special() and _special_ready and randf() < special_chance:
		try_special()
		return
	if dist > CPU_ATTACK_RANGE:
		var r := randf()
		if r < aggression:
			_cpu_plan = "approach"
		elif r < aggression + 0.10 and is_on_floor():
			_cpu_jump_in()
		else:
			_cpu_plan = "wait"
	else:
		# Encurralada no canto: às vezes pula por cima do oponente
		if _cpu_cornered() and is_on_floor() and randf() < 0.3:
			_cpu_jump_in()
			return
		if randf() < attack_chance:
			_cpu_attack(p)
		else:
			_cpu_plan = "retreat" if randf() < retreat_bias else "wait"

func _cpu_reflex(p: Dictionary, dist: float, tick: int) -> bool:
	if dist > CPU_ATTACK_RANGE + 60.0:
		return false
	# Punir: o oponente atacou, não acertou ninguém e está se recuperando
	if opponent.current_state == State.ATTACK \
			and tick - _cpu_opp_attack_since > 220 \
			and not opponent.hitbox.monitoring \
			and not opponent._attack_has_hit \
			and dist <= CPU_ATTACK_RANGE + 40.0 \
			and randf() < p["punish"]:
		start_attack("kick" if randf() < 0.5 else "punch", "stand")
		return true
	# Anti-aéreo: o oponente está caindo de um pulo bem em cima de mim
	if opponent.current_state == State.JUMP \
			and opponent.velocity.y > -100.0 \
			and dist <= CPU_ATTACK_RANGE + 30.0 \
			and randf() < p["antiair"]:
		start_attack("punch", "stand")
		return true
	# Continuar o combo: o oponente está atordoado (ou defendendo) bem na minha frente
	if dist <= CPU_ATTACK_RANGE + 20.0:
		var combo_chance: float = p["combo"]
		if opponent.current_state == State.BLOCK:
			combo_chance *= 0.6
		if (opponent.current_state == State.HITSTUN or opponent.current_state == State.BLOCK) \
				and randf() < combo_chance:
			_cpu_pick_attack()
			return true
	# Cortar a aproximação: o oponente está andando na minha direção
	if opponent.current_state == State.WALK \
			and opponent.velocity.x * facing_dir < 0.0 \
			and dist <= CPU_ATTACK_RANGE + 50.0 \
			and randf() < p["poke"]:
		start_attack("kick" if randf() < 0.6 else "punch", "stand")
		return true
	return false

func _cpu_cornered() -> bool:
	var screen_w: float = get_viewport_rect().size.x
	return global_position.x < 100.0 or global_position.x > screen_w - 100.0

func _cpu_on_blocked() -> void:
	var p: Dictionary = CPU_PROFILES[clampi(cpu_difficulty, 0, 2)]
	if randf() < p["counter_chance"]:
		_cpu_counter_pending = true
		_cpu_counter_at = Time.get_ticks_msec() + 250

func _cpu_on_hit() -> void:
	var p: Dictionary = CPU_PROFILES[clampi(cpu_difficulty, 0, 2)]
	if p["pressure"] > 0.0:
		_cpu_pressure_until = Time.get_ticks_msec() + 1500
		_cpu_think_timer = 0.05

# Escolhe um golpe no chão evitando repetir sempre o mesmo
func _cpu_pick_attack() -> void:
	var options := [
		{"name": "punch", "posture": "stand", "w": 35.0},
		{"name": "kick", "posture": "stand", "w": 35.0},
		{"name": "crouch_punch", "posture": "crouch", "w": 15.0},
		{"name": "crouch_kick", "posture": "crouch", "w": 15.0},
	]
	var total := 0.0
	for o in options:
		# Golpe usado recentemente pesa menos (menos previsível)
		if o["name"] in _cpu_last_attacks:
			o["w"] = float(o["w"]) * 0.35
		total += float(o["w"])
	var roll := randf() * total
	var chosen: Dictionary = options[0]
	for o in options:
		roll -= float(o["w"])
		if roll <= 0.0:
			chosen = o
			break
	_cpu_last_attacks.append(chosen["name"])
	if _cpu_last_attacks.size() > 2:
		_cpu_last_attacks.pop_front()
	start_attack(chosen["name"], chosen["posture"])

func _cpu_attack(p: Dictionary) -> void:
	# Anti-aéreo: se o jogador está pulando em cima, soca
	if opponent.current_state == State.JUMP and randf() < 0.6:
		start_attack("punch", "stand")
		return
	# Especial corpo a corpo (se o personagem tiver um sem projétil)
	if _special_ready and _has_melee_special() and randf() < p["special_chance"]:
		try_special()
		return
	_cpu_pick_attack()
	# Depois de atacar, às vezes recua para não ficar só trocando golpes
	if randf() < 0.35:
		_cpu_plan = "retreat"

func _cpu_move(p: Dictionary, dist: float) -> void:
	var screen_w: float = get_viewport_rect().size.x
	match _cpu_plan:
		"approach":
			if dist > CPU_ATTACK_RANGE - 20.0:
				velocity.x = facing_dir * walk_speed * p["speed"]
				current_state = State.WALK
			else:
				velocity.x = 0
				current_state = State.IDLE
				_cpu_plan = "wait"
		"retreat":
			var back: int = -facing_dir
			var next_x: float = global_position.x + back * 60.0
			if next_x < 80.0 or next_x > screen_w - 80.0:
				velocity.x = 0
				current_state = State.IDLE
				_cpu_plan = "wait"
			else:
				velocity.x = back * walk_speed * p["speed"] * 0.8
				current_state = State.WALK
		_:
			velocity.x = 0
			current_state = State.IDLE

func _cpu_jump_in() -> void:
	sfx_pulo.play()
	velocity.x = facing_dir * walk_speed
	velocity.y = jump_force
	current_state = State.JUMP

func process_cpu_air() -> void:
	if _air_attack_used or opponent == null:
		return
	var dist: float = absf(opponent.global_position.x - global_position.x)
	if dist < 150.0 and randf() < 0.03 * (cpu_difficulty + 1):
		_air_attack_used = true
		start_attack("jump_kick" if randf() < 0.6 else "jump_punch", "air")

func _has_ranged_special() -> bool:
	return special_projectile_texture != null and special_projectile_anims != null

func _has_melee_special() -> bool:
	return not _has_ranged_special() and anim.has_animation("special")
