extends CharacterBody2D
class_name BaseFighter

const PROJECTILE_SCENE := preload("res://scenes/projectiles/Projectile.tscn")

@export var player_prefix: String = "p1_" # Mudar para "p2_" no segundo jogador
@export var is_cpu: bool = false

# Atributos ajustáveis por personagem no Inspector
@export_group("Stats")
@export var max_hp: int = 200
@export var walk_speed: float = 260.0
@export var jump_force: float = -620.0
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

const ATTACK_DAMAGE := {
	"punch": 10,
	"kick": 15,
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

var _stand_push_size: Vector2 = Vector2(76, 190)
var _stand_push_pos: Vector2 = Vector2(0, -85)
var _stand_hurt_size: Vector2 = Vector2(92, 195)
var _stand_hurt_pos: Vector2 = Vector2(0, -87.5)
var _default_hitbox_size: Vector2 = Vector2(95, 75)
var _default_hitbox_pos: Vector2 = Vector2(90, -105)

var current_hp: int
var opponent: BaseFighter = null
var facing_dir: int = 1 # 1 = direita, -1 = esquerda
var can_move: bool = true
var start_position: Vector2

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
	# Se o GameManager tiver uma variável cpu_difficulty (0, 1 ou 2), ela vale mais que o Inspector
	if is_cpu and GameManager.get("cpu_difficulty") != null:
		cpu_difficulty = int(GameManager.get("cpu_difficulty"))
	
	# Cada lutador precisa ter as PRÓPRIAS formas de colisão. Sem isso, os dois
	# compartilham o mesmo recurso e um agachar muda o tamanho da caixa do outro.
	if pushbox_col.shape != null:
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
	apply_gravity(delta)

	if can_move:
		update_facing()
		if current_state in [State.IDLE, State.WALK, State.CROUCH]:
			if is_cpu:
				process_cpu_ai()
			else:
				process_player_input()
		elif current_state == State.JUMP and not is_cpu:
			process_air_input()
	else:
		velocity.x = 0
	move_and_slide()
	update_boxes()
	update_animation()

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
	if not is_on_floor():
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


func process_player_input() -> void:
	var dir_x = Input.get_axis(player_prefix + "left", player_prefix + "right")
	var crouch = Input.is_action_pressed(player_prefix + "down")

	# Ataques (em pé ou agachado)
	if Input.is_action_just_pressed(player_prefix + "punch"):
		if crouch and is_on_floor():
			start_attack("crouch_punch", "crouch")
		else:
			start_attack("punch", "stand")
		return
	elif Input.is_action_just_pressed(player_prefix + "kick"):
		if crouch and is_on_floor():
			start_attack("crouch_kick", "crouch")
		else:
			start_attack("kick", "stand")
		return
	elif Input.is_action_just_pressed(player_prefix + "special"):
		try_special()
		return

	# Pulo
	if Input.is_action_just_pressed(player_prefix + "up") and is_on_floor():
		sfx_pulo.play()
		velocity.x = dir_x * walk_speed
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
	_cancel_attack()
	_special_seq += 1
	_special_ready = true
	_air_attack_used = false
	_block_crouched = false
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
	hitbox.set_deferred("monitoring", false)
	_set_box(hitbox_col, _default_hitbox_size, _default_hitbox_pos)
	if has_node("Visuals/Hitbox/ColorRect"):
		$Visuals/Hitbox/ColorRect.visible = false

func _finish_attack() -> void:
	_attack_posture = "stand"
	_attack_has_hit = false
	current_attack_damage = 0
	hitbox.set_deferred("monitoring", false)
	_set_box(hitbox_col, _default_hitbox_size, _default_hitbox_pos)
	if has_node("Visuals/Hitbox/ColorRect"):
		$Visuals/Hitbox/ColorRect.visible = false
	if current_state != State.ATTACK:
		return
	if not is_on_floor():
		current_state = State.JUMP
	elif not is_cpu and Input.is_action_pressed(player_prefix + "down"):
		current_state = State.CROUCH
	else:
		current_state = State.IDLE

func try_special() -> void:
	if not tem_especial() or not _special_ready or is_attacking or not is_on_floor():
		return
	if current_state in [State.ATTACK, State.KO, State.HITSTUN, State.BLOCK]:
		return
	_special_ready = false
	_special_seq += 1
	var seq := _special_seq
	usar_especial()
	await get_tree().create_timer(special_cooldown).timeout
	if seq == _special_seq:
		_special_ready = true

# Sobrescreva nos scripts de cada personagem (Curupira, Caipora, Boto, Cuca)
func tem_especial() -> bool:
	return false # personagens com especial pronto devolvem true

# Distância (mín, máx) em que a CPU considera usar o especial
func cpu_special_range() -> Vector2:
	return Vector2(180.0, 500.0)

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
		special_projectile_hitbox_size
	)

func start_attack(attack_name: String, posture: String = "stand") -> void:
	_attack_seq += 1
	var seq := _attack_seq
	_attack_posture = posture
	current_attack_damage = max(1, int(round(ATTACK_DAMAGE.get(attack_name, 10) * damage_multiplier)))
	_attack_has_hit = false
	if posture != "air":
		velocity.x = 0
	current_state = State.ATTACK
	if "special" in attack_name:
		
		sfx_special.play()
	else:
		sfx_punch.pitch_scale = randf_range(0.9, 1.1) # leve variação de tom (opcional)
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
	# Padrão Street Fighter: segurar para trás enquanto o oponente ataca defende
	if is_cpu:
		return _ai_guard_time > 0.0 and current_state in [State.IDLE, State.WALK, State.CROUCH]
	var back_action = player_prefix + ("left" if facing_dir == 1 else "right")
	return Input.is_action_pressed(back_action) and current_state in [State.IDLE, State.WALK, State.CROUCH]

func _on_hitbox_area_entered(area: Area2D) -> void:
	if current_state != State.ATTACK or _attack_has_hit:
		return
	var target = area.get_parent().get_parent() # Sobe de Hurtbox -> Visuals -> BaseFighter
	if target is BaseFighter and target != self:
		_attack_has_hit = true
		target.take_damage(current_attack_damage, facing_dir)
		hitbox.set_deferred("monitoring", false) # Evita acertar múltiplas vezes no mesmo golpe

func take_damage(amount: int, knockback_dir: int) -> void:
	if current_state == State.KO or not can_move:
		return

	var blocking := is_blocking()
	var was_crouched := (current_state == State.CROUCH)
	_cancel_attack()

	if blocking:
		current_hp -= int(amount * 0.2)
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

# ---------- IA DA CPU ----------
@export_group("IA da CPU")
@export_enum("Fácil", "Média", "Difícil") var cpu_difficulty: int = 1

# reaction = tempo (s) para reagir a um golpe | block = chance de defender
# attack_chance / special_chance = chance por quadro de física (60 por segundo)
# speed = fração da velocidade de andar
const AI_PARAMS := {
	0: {"reaction": 0.25, "block": 0.20, "attack_chance": 0.015, "special_chance": 0.004, "speed": 0.60},
	1: {"reaction": 0.12, "block": 0.45, "attack_chance": 0.035, "special_chance": 0.010, "speed": 0.80},
	2: {"reaction": 0.05, "block": 0.70, "attack_chance": 0.060, "special_chance": 0.020, "speed": 1.00},
}
const AI_PREFERRED_DISTANCE := 105.0
const AI_MIN_DISTANCE := 60.0

var _ai_guard_time: float = 0.0
var _ai_react_left: float = 0.0
var _ai_saw_threat: bool = false
var _ai_will_block: bool = false

func process_cpu_ai() -> void:
	if opponent == null or opponent.current_state == State.KO:
		velocity.x = 0
		return

	var p: Dictionary = AI_PARAMS[clampi(cpu_difficulty, 0, 2)]
	var delta := get_physics_process_delta_time()
	var dist := absf(opponent.global_position.x - global_position.x)

	# 1) Defesa reativa: se o adversário ataca de perto, tenta defender
	_ai_update_guard(p, dist, delta)
	if _ai_guard_time > 0.0:
		velocity.x = 0
		if is_on_floor():
			current_state = State.IDLE
		return

	# 2) Especial (só personagens que já têm)
	if tem_especial() and _special_ready:
		var r := cpu_special_range()
		if dist >= r.x and dist <= r.y and randf() < p["special_chance"]:
			try_special()
			return

	# 3) Movimento: aproxima, mantém distância e recua se ficar colado
	if dist > AI_PREFERRED_DISTANCE + 25.0:
		velocity.x = facing_dir * walk_speed * p["speed"]
		current_state = State.WALK
	elif dist < AI_MIN_DISTANCE:
		velocity.x = -facing_dir * walk_speed * 0.5
		current_state = State.WALK
	else:
		velocity.x = 0
		if is_on_floor():
			current_state = State.IDLE

	# 4) Ataque normal quando está no alcance
	if dist <= 130.0 and randf() < p["attack_chance"]:
		_ai_attack(dist)

func _ai_update_guard(p: Dictionary, dist: float, delta: float) -> void:
	if _ai_guard_time > 0.0:
		_ai_guard_time -= delta
	var threat: bool = opponent.is_attacking and dist < 170.0
	if threat:
		if not _ai_saw_threat:
			_ai_saw_threat = true
			_ai_react_left = p["reaction"]
			_ai_will_block = randf() < p["block"]
		_ai_react_left -= delta
		if _ai_will_block and _ai_react_left <= 0.0 and _ai_guard_time <= 0.0:
			_ai_guard_time = 0.35
	else:
		_ai_saw_threat = false

func _ai_attack(dist: float) -> void:
	var r := randf()
	if cpu_difficulty == 0 or dist > 115.0:
		# fácil: só soco/chute | longe: só o chute alcança
		start_attack("kick" if (dist > 115.0 or r < 0.5) else "punch")
	elif r < 0.35:
		start_attack("punch")
	elif r < 0.65:
		start_attack("kick")
	elif r < 0.83:
		start_attack("crouch_punch")
	else:
		start_attack("crouch_kick")
