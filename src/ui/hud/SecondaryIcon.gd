extends Sprite2D

# The small weapon icon beside the arrow count: it changes as soon as the shop equips a
# different secondary, so the player can see which one the ranged button will use. The bow
# stays in the menu, so its old arrow icon is the one shown when nothing else is equipped.

const POP := 1.3
const POP_TIME := 0.2

var _base_scale := Vector2.ONE

func _ready() -> void:
	_base_scale = scale
	Game.secondary_equipped.connect(_show)
	_show(Secondaries.equipped())

func _show(kind: int) -> void:
	var shown := kind if Secondaries.is_valid(kind) else Secondaries.Kind.BOW
	texture = Secondaries.ICONS[shown]
	scale = _base_scale * POP
	var tween := create_tween()
	tween.tween_property(self, "scale", _base_scale, POP_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
