class_name Touch
extends Control

## Controles de toque. Alavanca onde o polegar esquerdo encostar; à direita, ataque, skills e esquiva.
## Tocar mira sozinho em quem estiver mais perto. Arrastar mira na mão, e soltar lança
## (voltar o dedo ao centro cancela).

const STICK := 96.0          # raio da alavanca
const DRAG := 24.0           # daqui em diante o dedo está mirando
const SPOTS := {   # distância do canto de baixo à direita, e raio
	"atk": [Vector2(-158, -150), 80.0], "s0": [Vector2(-330, -92), 52.0], "s1": [Vector2(-318, -226), 52.0], "s2": [Vector2(-196, -330), 52.0],
	"dash": [Vector2(-62, -296), 46.0], "stance": [Vector2(-456, -72), 44.0], "use": [Vector2(-470, -196), 54.0],
	"pot": [Vector2(-318, -350), 44.0], "lock": [Vector2(-62, -402), 38.0]}

var game: Game
var hud: Hud
var dir := Vector2.ZERO
var fire := false
var dash := false            # pedido de esquiva, consumido pelo jogo
var _off := Vector2.ZERO     # mira na mão, em metros a partir do guaxinim
var _hold: Dictionary = {}   # dedo -> {what, from, at, far}
var _use := ""
var _icon: Ui.Icon

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon = Ui.Icon.new(hud.icon_id("arma", game.states[game.me].cls), 100)
	_icon.show_behind_parent = false
	add_child(_icon)
	resized.connect(_layout)
	_layout.call_deferred()

func spot(id: String) -> Vector2:
	return size + SPOTS[id][0] - Vector2(Ui.inset(), 0)

func _rest() -> Vector2:
	return Vector2(178 + Ui.inset(), size.y - 168)

func _layout() -> void:
	_icon.position = spot("atk") - Vector2(50, 50)
	for k in hud._slots.size():
		var sl: Control = hud._slots[k]
		var z := 1.5 if k < 3 else 1.3
		sl.size = Vector2(68, 68) if k < 3 else Vector2(62, 72)
		sl.scale = Vector2.ONE * z
		sl.position = spot("s%d" % k if k < 3 else "stance") - sl.size * z * 0.5
	hud._pot.size = Vector2(62, 72)
	hud._pot.scale = Vector2.ONE * 1.35
	hud._pot.position = spot("pot") - Vector2(31, 35) * 1.35

func _pause_at() -> Vector2:
	return Vector2(size.x - 238 - Ui.inset(), 48)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and not e.canceled:
			_down(e.index, e.position)
		else:
			_up(e.index, e.canceled)
	elif e is InputEventScreenDrag and _hold.has(e.index):
		_hold[e.index]["at"] = e.position
		_follow(_hold[e.index])

func _down(n: int, p: Vector2) -> void:
	if hud._big != null:
		hud.toggle_map()
		return
	if hud.busy() or game.over or not game.running:
		return
	if p.distance_to(_pause_at()) < 44.0:
		hud._toggle_menu.call_deferred()
		return
	if hud._map.get_global_rect().grow(6).has_point(p):
		hud.toggle_map()
		return
	var what := ""
	var near := INF
	for id: String in SPOTS:
		if (id == "stance" and hud._slots.size() < 4) or (id == "use" and _use == "") or (id == "lock" and not Meta.lock):
			continue
		var gap := p.distance_to(spot(id)) - float(SPOTS[id][1])
		if gap < 16.0 and gap < near:
			near = gap
			what = id
	if what == "" and p.x < size.x * 0.45 and p.y > size.y * 0.22:
		what = "stick"
	if what == "":   # dedo solto no meio da luta: trava em quem ele encostou
		game.lock_tap(p)
		return
	for h: Dictionary in _hold.values():
		if h["what"] == what:
			return   # um dedo por botão
	_hold[n] = {"what": what, "from": p, "at": p, "far": false}
	match what:
		"dash": dash = true
		"use": game.use()
		"pot": game.drink()
		"lock": game.toggle_lock()
		"stance": game.swap_stance()
		"atk": fire = true

func _follow(h: Dictionary) -> void:
	var v: Vector2 = h["at"] - h["from"]
	if h["what"] == "stick":
		if v.length() > STICK:   # a base acompanha o polegar: nunca se perde a alavanca
			h["from"] += v - v.limit_length(STICK)
			v = v.limit_length(STICK)
		var k := inverse_lerp(0.14, 0.85, v.length() / STICK)
		dir = v.normalized() * clampf(k, 0.0, 1.0)
		return
	if h["what"] == "atk" or (h["what"] as String).length() == 2:
		if v.length() > DRAG:
			h["far"] = true
		if h["what"] == "atk":
			if game.aiming < 0:
				_off = v.normalized() * 11.0 if v.length() > DRAG else Vector2.ZERO
		elif h["far"]:
			var k := int(h["what"].substr(1))
			var s: PState = game.states[game.me]
			_off = v.normalized() * clampf((v.length() - DRAG * 0.5) / 125.0, 0.1, 1.0) * 13.0
			if s.skills()[k].has("aim") and s.can(k):
				game.aiming = k if v.length() > DRAG else -1

func _up(n: int, canceled: bool) -> void:
	if not _hold.has(n):
		return
	var h: Dictionary = _hold[n]
	_hold.erase(n)
	match h["what"]:
		"stick": dir = Vector2.ZERO
		"atk":
			fire = false
			_off = Vector2.ZERO
		"s0", "s1", "s2":
			var k := int(h["what"].substr(1))
			var s: PState = game.states[game.me]
			var to := s.pos + _off
			var back: bool = h["far"] and (h["at"] as Vector2).distance_to(h["from"]) <= DRAG
			game.aiming = -1
			_off = Vector2.ZERO
			if canceled or back or hud.busy():
				return
			game.skill(k, to if h["far"] else game.auto_pick(s, k))

## Tudo solto: abriu um painel, o jogo parou ou o aplicativo saiu da frente.
func drop() -> void:
	_hold.clear()
	dir = Vector2.ZERO
	_off = Vector2.ZERO
	fire = false
	dash = false
	game.aiming = -1

func take_dash() -> bool:
	var d := dash
	dash = false
	return d

## Para onde o guaxinim mira agora.
func aim(s: PState) -> Vector2:
	if _off != Vector2.ZERO:
		return s.pos + _off
	return game.auto_aim(s)

func _process(_d: float) -> void:
	if not game.states.has(game.me):
		return
	var s: PState = game.states[game.me]
	if (hud.busy() or game.paused or game.over or s.downed) and not _hold.is_empty():
		var stick := s.downed and not hud.busy() and not game.paused and not game.over
		if not stick:
			drop()
	visible = not hud.busy() and not game.over
	_icon.visible = not Pad.on
	var id := hud.icon_id("w%d" % s.lv("w") if s.lv("w") > 0 else "arma", s.cls)
	if _icon.id != id:
		_icon.id = id
		_icon.queue_redraw()
	var q := game.usable(s.pos)
	_use = "" if q.is_empty() or s.downed else {"chest": "ABRIR", "stall": "COMPRAR", "gong": "BATER", "totem": "ACEITAR"}[q["t"]]
	queue_redraw()

func _say(p: Vector2, t: String, sz: int, col: Color) -> void:
	var f := Ui.font()
	var o := p - Vector2(f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x * 0.5, 0)
	draw_string_outline(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 7, Ui.INK)
	draw_string(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _held(id: String) -> bool:
	for h: Dictionary in _hold.values():
		if h["what"] == id:
			return true
	return false

func _draw() -> void:
	var pp := _pause_at()
	draw_circle(pp, 30, Color(0.08, 0.06, 0.14, 0.72))
	draw_arc(pp, 30, 0, TAU, 40, Color(1, 1, 1, 0.55), 2.5, true)
	for x: float in [-7.0, 7.0]:
		draw_rect(Rect2(pp + Vector2(x - 3.5, -11), Vector2(7, 22)), Color.WHITE)
	if Pad.on:
		return
	# alavanca
	var base := _rest()
	var knob := base
	var on := false
	for h: Dictionary in _hold.values():
		if h["what"] == "stick":
			on = true
			base = h["from"]
			knob = base + ((h["at"] as Vector2) - base).limit_length(STICK)
	draw_circle(base, STICK, Color(0.08, 0.06, 0.14, 0.40 if on else 0.24))
	draw_arc(base, STICK, 0, TAU, 56, Color(1, 1, 1, 0.65 if on else 0.35), 3.0, true)
	draw_circle(knob, 42, Color(1, 0.96, 0.88, 0.88 if on else 0.42))
	# ataque
	var a := spot("atk")
	var r: float = SPOTS["atk"][1]
	draw_circle(a, r, Color(0.95, 0.36, 0.25, 0.50 if _held("atk") else 0.30))
	draw_arc(a, r, 0, TAU, 56, Color(1, 1, 1, 0.95 if _held("atk") else 0.6), 4.0, true)
	for h: Dictionary in _hold.values():   # arrastando: mostra para onde
		if h["what"] != "stick" and h["far"]:
			var v: Vector2 = ((h["at"] as Vector2) - (h["from"] as Vector2)).limit_length(150)
			var o := spot(h["what"])
			draw_line(o, o + v, Color(1, 1, 1, 0.45), 6.0, true)
			draw_circle(o + v, 22, Color(1, 1, 1, 0.75))
	# esquiva
	var c := spot("dash")
	var s: PState = game.states[game.me]
	draw_circle(c, 46, Color(0.30, 0.66, 0.95, 0.75 if _held("dash") else 0.45))
	draw_arc(c, 46, 0, TAU, 48, Color(1, 1, 1, 0.7), 3.0, true)
	for x: float in [-13.0, 5.0]:
		draw_polyline(PackedVector2Array([c + Vector2(x - 4, -15), c + Vector2(x + 11, 0), c + Vector2(x - 4, 15)]), Color.WHITE, 6.0, true)
	if game._dash_cd > 0.05:
		draw_arc(c, 40, -PI / 2, -PI / 2 + TAU * clampf(game._dash_cd / s.dash_cd, 0, 1), 40, Color(0.05, 0.03, 0.1, 0.75), 11.0, true)
	if Meta.auto_atk:
		_say(a + Vector2(0, r - 6.0), "AUTO", 17, Color.WHITE)
	if Meta.lock:   # alvo
		var l := spot("lock")
		var red := Color("ff5a4a") if game.lock != null else Color(0.08, 0.06, 0.14, 0.72)
		draw_circle(l, 38, red)
		draw_arc(l, 38, 0, TAU, 44, Color(1, 1, 1, 0.75), 3.0, true)
		draw_arc(l, 15, 0, TAU, 32, Color.WHITE, 4.0, true)
		draw_circle(l, 4.0, Color.WHITE)
		for k in 4:
			var v := Vector2.from_angle(k * PI / 2.0)
			draw_line(l + v * 13.0, l + v * 24.0, Color.WHITE, 4.0, true)
	if _use != "":
		var u := spot("use")
		draw_circle(u, 54 + 3.0 * sin(Time.get_ticks_msec() * 0.007), Ui.SUN)
		draw_arc(u, 54, 0, TAU, 48, Ui.INK, 4.0, true)
		var f := Ui.font()
		var w := f.get_string_size(_use, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(f, u + Vector2(-w * 0.5, 7), _use, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Ui.INK)
