extends Node2D

func _ready() -> void:
	$BaseFighter.opponent = $BaseFighter2
	$BaseFighter2.opponent = $BaseFighter
