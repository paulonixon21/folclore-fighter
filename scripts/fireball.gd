extends Area2D
# Projétil de fogo, montado inteiramente por código (não precisa de arquivo .tscn).
# Move em linha reta e some ao acertar o adversário.

const TEXTURE := preload("res://assets/sprites/curupira/curupira_fireball.png")
const ANIMS := preload("res://assets/sprites/curupira/curupira_fireball_anims.tres")

var direction: int = 1
var damage: int = 15
var speed: float = 500.0
var owner_fighter: BaseFighter = null
var _hit: bool = false
var sprite: Sprite2D
var anim: AnimationPlayer

func setup(dir: int, dmg: int, from: BaseFighter, spd: float) -> void:
	direction = dir
	damage = dmg
	owner_fighter = from
	speed = spd

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # camada da hurtbox dos lutadores

	sprite = Sprite2D.new()
	sprite.name = "Sprite2D" # a animação procura por este nome
	sprite.texture = TEXTURE
	sprite.hframes = 3
	sprite.vframes = 2
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(2 * direction, 2)
	add_child(sprite)

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 20.0
	col.shape = circle
	add_child(col)

	anim = AnimationPlayer.new()
	add_child(anim)
	anim.add_animation_library("", ANIMS)
	anim.play("fly")

	area_entered.connect(_on_area_entered)
	# segurança: some depois de 3 segundos se não acertar nada
	await get_tree().create_timer(3.0).timeout
	if is_inside_tree() and not _hit:
		queue_free()

func _physics_process(delta: float) -> void:
	if not _hit:
		position.x += direction * speed * delta

func _on_area_entered(area: Area2D) -> void:
	if _hit:
		return
	var target = area.get_parent().get_parent()
	if target is BaseFighter and target != owner_fighter:
		_hit = true
		target.take_damage(damage, direction)
		set_deferred("monitoring", false)
		anim.play("impact")
		await anim.animation_finished
		queue_free()
