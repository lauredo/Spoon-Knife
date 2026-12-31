class_name Pad
extends Node

## Controle (Xbox, PlayStation e parecidos), no PC e no celular. Na partida os botões são ações
## comuns; aqui fica a navegação nas telas: direcional ou analógico escolhe, A aperta, B volta.
## O destaque é desenhado por cima, então vale para botão, carta, número do mapa e volume.

const BUTTONS := {"A": JOY_BUTTON_A, "B": JOY_BUTTON_B, "X": JOY_BUTTON_X, "Y": JOY_BUTTON_Y}
const SONY := {"A": "✕", "B": "○", "X": "□", "Y": "△", "LB": "L1", "RB": "R1", "RT": "R2", "LT": "L2", "Start": "Options", "View": "Share"}
## O texto de teclado e mouse, e o que ele vira com o controle na mão. {A} é o nome do botão.
const TALK := [
	["WASD andar   ·   Clique atacar (pode segurar)   ·   Q R F skills   ·   Espaço esquivar   ·   E usar   ·   V poção   ·   Tab travar alvo   ·   M mapa", "{RT} atacar (pode segurar)   ·   {LB} {RB} {Y} skills   ·   {A} esquivar   ·   {X} usar   ·   {LT} poção   ·   {R3} travar alvo   ·   {View} mapa   ·   {Start} pausa"],
	["   ·   C trocar postura", "   ·   Direcional para cima: postura"], ["Troca de postura com C", "Troca de postura no direcional para cima"],
	["Clique ou aperte 1, 2, 3", "Escolha e aperte {A}"], ["Clique num número ou aperte 1 a 8", "Escolha um número e aperte {A}"],
	["M fecha. O jogo não para!", "{B} fecha. O jogo não para!"], ["Mire e clique", "Mire no analógico direito e aperte"],
	["Clique parado", "Segure {RT} parado"], ["Clique para", "Segure {RT} para"],
	["o amigo que estiver debaixo do mouse", "o amigo na sua mira ou o mais ferido por perto"],
	["na direção do mouse", "na direção da mira"], ["perto do mouse", "perto da mira"], ["no mouse", "na mira"],
	["[E]", "[{X}]"], ["[Q]", "[{LB}]"], ["[R]", "[{RB}]"], ["[F]", "[{Y}]"]]

static var on := false        # o último aperto veio do controle
static var dev := 0
static var _sony := false
static var _used := -99

var screen: Callable          # devolve a tela aberta (Control) ou null
var back: Callable            # B
var start: Callable           # Start
var at: Control               # item escolhido
var _screen: Control
var _key := ""
var _spot := Vector2.INF      # onde estava a escolha: a página se refaz a cada clique
var _wait := 0
var _calm := 0.0              # tela que surge no meio da luta não aceita o botão que já vinha apertado
var _dir := Vector2i.ZERO
var _rep := 0.0
var _rest := false
var _ring: Ring

func _ready() -> void:
	var l := CanvasLayer.new()
	l.layer = 90
	add_child(l)
	_ring = Ring.new()
	_ring.pad = self
	l.add_child(_ring)

static func key(k: String) -> String:
	return SONY.get(k, k) if _sony else k

static func say(t: String) -> String:
	for q: Array in TALK:
		if t.contains(q[0]):
			var to: String = q[1]
			for k: String in ["A", "B", "X", "Y", "LB", "RB", "RT", "LT", "R3", "Start", "View"]:
				to = to.replace("{%s}" % k, key(k))
			t = t.replace(q[0], to)
	return t

static func talks(t: String) -> bool:
	for q: Array in TALK:
		if t.contains(q[0]):
			return true
	return false

## O aperto acabou de ser gasto numa tela: não vale também como esquiva.
static func spent() -> bool:
	return Engine.get_physics_frames() - _used <= 3

func _input(e: InputEvent) -> void:
	var was := on
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.4):
		on = true
		dev = maxi(e.device, 0)
	elif e is InputEventScreenTouch or e is InputEventMouseButton or e is InputEventKey or (e is InputEventMouseMotion and e.relative.length() > 2.0):
		on = false
	if on != was:
		if on:
			var n := Input.get_joy_name(dev).to_lower()
			_sony = n.contains("ps3") or n.contains("ps4") or n.contains("ps5") or n.contains("dual") or n.contains("sony") or n.contains("playstation")
		at = null
		_wait = 1
		for l: Node in get_tree().get_nodes_in_group("fala"):
			(l as Label).text = Ui.say(l.get_meta("fala"))
	var b := e as InputEventJoypadButton
	if b == null:
		if e is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
		return
	if b.button_index == JOY_BUTTON_BACK:
		return   # é a ação "map"
	get_viewport().set_input_as_handled()   # sem isto o Godot navegaria por conta própria, até atrás do painel
	if not b.pressed:
		return
	if b.button_index == JOY_BUTTON_START:
		start.call()
	elif b.button_index == JOY_BUTTON_B:
		var f := get_viewport().gui_get_focus_owner() as LineEdit
		if f != null:
			f.release_focus()
			_used = Engine.get_physics_frames()
		elif back.call():
			_used = Engine.get_physics_frames()
	elif _screen != null and is_instance_valid(_screen):
		match b.button_index:
			JOY_BUTTON_A:
				_used = Engine.get_physics_frames()
				if was and _calm <= 0.0:
					_press()
			JOY_BUTTON_DPAD_LEFT: _go(Vector2i.LEFT)
			JOY_BUTTON_DPAD_RIGHT: _go(Vector2i.RIGHT)
			JOY_BUTTON_DPAD_UP: _go(Vector2i.UP)
			JOY_BUTTON_DPAD_DOWN: _go(Vector2i.DOWN)

func _process(d: float) -> void:
	var s: Control = screen.call()
	_calm = maxf(0.0, _calm - d)
	if s != _screen:
		_screen = s
		at = null
		_wait = 2
		_rest = true
		var k: String = str(s.get_meta("pagina", "")) if s != null else ""
		if k == "" or k != _key:
			_spot = Vector2.INF
		_key = k
		_calm = 0.35 if k == "" else 0.0
	_ring.visible = on and s != null and _ok(at)
	if not on or s == null:
		return
	if not _ok(at):
		if at != null:
			at = null
			_wait = 2   # os itens novos só ganham lugar no quadro seguinte
		_wait -= 1
		if _wait < 0:
			at = _pick(s)
		return
	_spot = _rect(at).get_center()
	# segurar o direcional ou o analógico repete
	var v := Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
	var want := Vector2i.ZERO
	var pad := false
	for q: Array in [[JOY_BUTTON_DPAD_LEFT, Vector2i.LEFT], [JOY_BUTTON_DPAD_RIGHT, Vector2i.RIGHT], [JOY_BUTTON_DPAD_UP, Vector2i.UP], [JOY_BUTTON_DPAD_DOWN, Vector2i.DOWN]]:
		if Input.is_joy_button_pressed(dev, q[0]):
			want = q[1]
			pad = true
	if not pad and v.length() > (0.35 if _dir != Vector2i.ZERO else 0.55):
		want = Vector2i(signi(int(v.x * 100.0)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, signi(int(v.y * 100.0)))
	if want == Vector2i.ZERO:
		_rest = false
	elif _rest:   # vinha andando quando a tela abriu
		want = Vector2i.ZERO
	if want != _dir:
		_dir = want
		_rep = 0.38
		if want != Vector2i.ZERO and not pad:   # o direcional já andou no aperto
			_go(want)
	elif want != Vector2i.ZERO:
		_rep -= d
		if _rep <= 0.0:
			_rep = 0.11
			_go(want)

func _ok(c: Variant) -> bool:
	return is_instance_valid(c) and not (c as Control).is_queued_for_deletion() and _screen != null and _screen.is_ancestor_of(c) and _usable(c)

func _usable(c: Control) -> bool:
	return c.is_visible_in_tree() and ((c is Button and not c.disabled) or (c is LineEdit and c.editable) or c is HSlider)

func _rect(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)

func _all(n: Node, out: Array[Control]) -> void:
	for c in n.get_children():
		if c.is_queued_for_deletion():
			continue
		if c is Control and _usable(c):
			out.append(c)
		_all(c, out)

func _pick(s: Control) -> Control:
	var list: Array[Control] = []
	_all(s, list)
	var best: Control = null
	var bd := INF
	for c in list:
		if _spot != Vector2.INF:
			var q := _rect(c).get_center().distance_to(_spot)
			if q < bd:
				bd = q
				best = c
		elif c.has_meta("primeiro"):
			return c
	return best if best != null else (list[0] if not list.is_empty() else null)

func _go(dir: Vector2i) -> void:
	if not _ok(at) or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var sl := at as HSlider
	if sl != null and dir.x != 0:
		sl.value += dir.x * 0.05
		sl.drag_ended.emit(true)
		return
	var from := _rect(at)
	var f := Vector2(dir)
	var side := Vector2(absf(f.y), absf(f.x))
	var list: Array[Control] = []
	_all(_screen, list)
	var best: Control = null
	var bd := INF
	for c in list:
		if c == at:
			continue
		var r := _rect(c)
		var v := r.get_center() - from.get_center()
		var ahead := v.dot(f)
		if ahead < 6.0:
			continue
		var gap := maxf(0.0, ahead - ((from.size + r.size) * 0.5).dot(f.abs()))
		var off := maxf(0.0, absf(v.dot(side)) - ((from.size + r.size) * 0.5).dot(side))   # quanto falta para ficarem alinhados
		if off > 0.0 and off > ahead * 2.5:
			continue
		var score := gap + off * 2.4 + absf(v.dot(side)) * 0.12 + ahead * 0.1
		if score < bd:
			bd = score
			best = c
	if best != null:
		at = best
		_spot = _rect(at).get_center()
		_ring.pop = 1.0
		Sfx.play("click", -16.0, 1.5)

func _press() -> void:
	if not _ok(at):
		return
	if at is LineEdit:
		if at.has_focus():
			at.release_focus()
		else:
			at.grab_focus()
			(at as LineEdit).edit()
	elif at is Button:
		(at as Button).pressed.emit()

class Ring extends Control:
	var pad: Pad
	var pop := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		pop = maxf(0.0, pop - d * 6.0)
		queue_redraw()
	func _draw() -> void:
		if not pad._ok(pad.at):
			return
		var r := pad._rect(pad.at).grow(6.0 + 5.0 * pop + 1.5 * sin(Time.get_ticks_msec() * 0.006))
		var round := int(minf(22.0, r.size.y * 0.35))
		for q: Array in [[Ui.INK, 9, 2.5], [Color.WHITE, 4, 0.0]]:
			var b := Ui.box(Color(0, 0, 0, 0), round, q[1], q[0], 0)
			b.draw_center = false
			draw_style_box(b, r.grow(q[2]))
