extends Area2D
class_name FighterProjectile

var owner_fighter: BaseFighter = null
var direction: int = 1
var speed: float = 500.0
var damage: int = 20
var lifetime: float = 3.0
var _has_hit: bool = false

@onready var sprite: Sprite2D = $Sprite2D
@onready var col: CollisionShape2D = $CollisionShape2D
@onready var anim: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	add_to_group("projectiles")
	if col.shape is RectangleShape2D:
		col.shape = col.shape.duplicate()
	area_entered.connect(_on_area_entered)
	anim.animation_finished.connect(_on_animation_finished)


func setup(
	p_owner: BaseFighter,
	p_dir: int,
	p_speed: float,
	p_damage: int,
	p_tex: Texture2D,
	p_anim_lib: AnimationLibrary,
	p_hitbox_size: Vector2
) -> void:
	owner_fighter = p_owner
	direction = 1 if p_dir >= 0 else -1
	speed = p_speed
	damage = p_damage
	sprite.texture = p_tex
	sprite.flip_h = (direction < 0)
	if col.shape is RectangleShape2D:
		(col.shape as RectangleShape2D).size = p_hitbox_size
	if p_anim_lib != null:
		if anim.has_animation_library(""):
			anim.remove_animation_library("")
		anim.add_animation_library("", p_anim_lib)
	if anim.has_animation("fly"):
		anim.play("fly")


func _physics_process(delta: float) -> void:
	if _has_hit:
		return
	global_position.x += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0 or global_position.x < -120.0 or global_position.x > 1320.0:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if _has_hit:
		return
	if area is FighterProjectile:
		if area.owner_fighter != owner_fighter and not area._has_hit:
			_explode()
			area._explode()
		return
	if area.name == "Hurtbox":
		var target = area.get_parent().get_parent()
		if target is BaseFighter and target != owner_fighter:
			target.take_damage(damage, direction)
			_explode()


func _explode() -> void:
	if _has_hit:
		return
	_has_hit = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	if anim.has_animation("impact"):
		anim.play("impact")
	else:
		queue_free()


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == &"impact":
		queue_free()
