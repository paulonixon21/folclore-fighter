extends BaseFighter
# Curupira: especial = bola de fogo (tecla L)

const FIREBALL_SCENE := preload("res://scenes/projectiles/fireball.tscn")

@export_group("Bola de fogo")
@export var fireball_damage: int = 18
@export var fireball_speed: float = 520.0
@export var windup: float = 0.20      # tempo antes de soltar a bola
@export var recovery: float = 0.25    # tempo parado depois de soltar

func tem_especial() -> bool:
	return true

func usar_especial() -> void:
	_attack_seq += 1
	var my_seq := _attack_seq
	velocity.x = 0
	current_state = State.ATTACK
	_active_anim = ""
	if anim.has_animation("special"):
		anim.play("special")

	await get_tree().create_timer(windup).timeout
	if my_seq != _attack_seq:
		return # levou dano e o especial foi interrompido

	var fb := FIREBALL_SCENE.instantiate()
	fb.setup(facing_dir, int(round(fireball_damage * damage_multiplier)), self, fireball_speed)
	fb.global_position = global_position + Vector2(70 * facing_dir, -100)
	get_parent().add_child(fb)

	await get_tree().create_timer(recovery).timeout
	if my_seq != _attack_seq:
		return
	_active_anim = ""
	if current_state == State.ATTACK:
		current_state = State.IDLE if is_on_floor() else State.JUMP
