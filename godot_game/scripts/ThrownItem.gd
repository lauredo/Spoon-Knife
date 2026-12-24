class_name ThrownItem
extends Node2D

## Stealth kit — a lobbed stone or empty can (right-click, see Player._try_throw). It flies in an
## arc with no collision (it's thrown OVER things — fun>realism), lands, and its NOISE pulls nearby
## humans to the impact point through the same HumanNPC.hear_noise() a container search uses. A
## ring on the ground shows exactly how far the noise carried, so the lure is readable. Stones
## drop where they land (retrievable — if you dare walk to where the humans now stand); cans are
## spent.

const FLY_SPEED := 560.0
const RING_TIME := 0.6

var item_id := "stone"
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _t := 0.0
var _flight := 0.4
var _arc := 40.0
var _noise := 0.0
var _landed := false
var _ring := 0.0
var _icon: Texture2D = null

func setup(id: String, from: Vector2, to: Vector2) -> void:
	item_id = id
	_from = from
	_to = to
	var dist := from.distance_to(to)
	_flight = clampf(dist / FLY_SPEED, 0.2, 0.75)
	_arc = 24.0 + dist * 0.18
	_noise = ItemDatabase.throw_noise(id)

func _ready() -> void:
	z_index = 20  # above the Y-sorted world while airborne
	global_position = _from
	_icon = Assets.item_icon(item_id)

func _process(delta: float) -> void:
	if not _landed:
		_t = minf(1.0, _t + delta / _flight)
		global_position = _from.lerp(_to, _t)
		if _t >= 1.0:
			_land()
	else:
		_ring += delta
		if _ring >= RING_TIME:
			queue_free()
	queue_redraw()

func _land() -> void:
	_landed = true
	var wg = GameManager.world.get_node_or_null("WorldGenerator") if GameManager.world else null
	var in_water: bool = wg != null and wg.is_water(global_position)
	Audio.play_sfx("clank" if item_id == "tin_can" else "hit", 0.15, -2.0)
	_alert_humans()
	if item_id == "stone" and not in_water:
		GameManager.spawn_drop(global_position, "stone", 1)

func _alert_humans() -> void:
	var mobs = GameManager.world.get_node_or_null("Mobs") if GameManager.world else null
	if mobs == null:
		return
	for m in mobs.get_children():
		if m is HumanNPC and m.global_position.distance_to(global_position) < _noise:
			m.hear_noise(global_position)

func _draw() -> void:
	if not _landed:
		var h := sin(_t * PI) * _arc
		draw_circle(Vector2(0.0, 2.0), 5.0, Color(0.0, 0.0, 0.0, 0.25))  # ground shadow
		draw_set_transform(Vector2(0.0, -h), _t * 9.0, Vector2.ONE)       # tumbling in the air
		if _icon:
			var s := 18.0
			draw_texture_rect(_icon, Rect2(-s * 0.5, -s * 0.5, s, s), false)
		else:
			var data = ItemDatabase.get_item(item_id)
			draw_circle(Vector2.ZERO, 5.0, data.color if data else Color.GRAY)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# The noise ring: expands to the true hearing radius and fades — the lure made visible.
	var k := _ring / RING_TIME
	var r := _noise * (1.0 - pow(1.0 - k, 3.0))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(1.0, 0.9, 0.5, 0.55 * (1.0 - k)), 3.0)
