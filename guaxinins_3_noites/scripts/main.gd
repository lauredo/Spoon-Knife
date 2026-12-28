extends Node

## Tela inicial, sala e toca. O fundo é o próprio parque, com a turma dançando na praça.

var _game: Game
var _world: World
var _stage: Node3D
var _cam: Camera3D
var _racs: Array[Raccoon] = []
var _ui: CanvasLayer
var _box: VBoxContainer
var _msg := ""
var _msg_l: Label
var _page := "menu"
var _t := 0.0

func _ready() -> void:
	randomize()
	_keys()
	Net.changed.connect(_on_players)
	Net.started.connect(_start_game)
	Net.back_to_lobby.connect(_leave_game.bind("sala"))
	Net.closed.connect(_on_closed)
	_build_stage()
	_open("menu")
	_check_update()
	_cli()

func _keys() -> void:
	var map := {"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "dash": [KEY_SPACE, KEY_SHIFT], "use": [KEY_E], "skill0": [KEY_Q], "skill1": [KEY_R], "skill2": [KEY_F]}
	var axis := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0]}
	for a: String in map:
		InputMap.add_action(a, 0.25)
		for k: Key in map[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		if axis.has(a):
			var m := InputEventJoypadMotion.new()
			m.axis = axis[a][0]
			m.axis_value = axis[a][1]
			InputMap.action_add_event(a, m)
	var j := InputEventJoypadButton.new()
	j.button_index = JOY_BUTTON_A
	InputMap.action_add_event("dash", j)
	var x := InputEventJoypadButton.new()
	x.button_index = JOY_BUTTON_X
	InputMap.action_add_event("use", x)
	var pads := [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_Y]
	var mice := [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
	for k in 3:
		var p := InputEventJoypadButton.new()
		p.button_index = pads[k]
		InputMap.action_add_event("skill%d" % k, p)
		var mb := InputEventMouseButton.new()
		mb.button_index = mice[k]
		InputMap.action_add_event("skill%d" % k, mb)

# ── Palco do menu ───────────────────────────────────────────────────────────

func _build_stage() -> void:
	_stage = Node3D.new()
	add_child(_stage)
	_world = World.new()
	_stage.add_child(_world)
	_world.build(2026)
	_world.rotation.y = 0.5   # alinha um caminho com a câmera (sem poste na frente da turma)
	_cam = Camera3D.new()
	_cam.fov = 34.0
	_stage.add_child(_cam)
	_cam.make_current()
	_ui = CanvasLayer.new()
	add_child(_ui)

func _process(d: float) -> void:
	if _stage == null or not _stage.visible:
		return
	_t += d
	_cam.position = Vector3(1.6 + sin(_t * 0.16) * 0.35, 3.3, 18.2)
	_cam.look_at(Vector3(-1.5, 2.35, 2.0))
	_world.set_time(0.0, true, 0.0, d)
	Music.mood("menu", false, false)
	for r in _racs:
		r.set_night(0.5)

# ── Páginas ─────────────────────────────────────────────────────────────────

func _open(page: String) -> void:
	_page = page
	for c in _ui.get_children():
		c.queue_free()
	var root := Control.new()
	root.theme = Ui.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(root)
	var t1 := Ui.label("GUAXININS", 84, Ui.SUN, 26)
	t1.position = Vector2(58, 34)
	root.add_child(t1)
	var t2 := Ui.label("3 NOITES", 40, Color("ff8f6b"), 16)
	t2.position = Vector2(66, 132)
	root.add_child(t2)
	_box = VBoxContainer.new()
	_box.position = Vector2(64, 206)
	_box.add_theme_constant_override("separation", 9)
	root.add_child(_box)
	match page:
		"menu": _page_menu()
		"sala": _page_room()
		"toca": _page_den()
	if page != "toca":
		_class_picker(root)
	_cast(page)
	var ver := str(ProjectSettings.get_setting("application/config/version", "teste"))
	var vl := Ui.label("versão %s" % ver, 13, Color(1, 1, 1, 0.55), 5)
	vl.position = Vector2(1130, 696)
	root.add_child(vl)
	if _newer != "" and page == "menu":
		var nb := Ui.button("Versão nova! Baixar %s" % _newer, Ui.LEAF, OS.shell_open.bind(PAGE), 330)
		nb.position = Vector2(500, 24)
		root.add_child(nb)
	_msg_l = Ui.label(_msg, 18, Color("ffb3a6"), 7)
	_msg_l.position = Vector2(66, 684)
	root.add_child(_msg_l)
	_msg = ""

func _page_menu() -> void:
	var nm := LineEdit.new()
	nm.text = Meta.player_name
	nm.placeholder_text = "Seu nome"
	nm.max_length = 14
	nm.custom_minimum_size = Vector2(340, 48)
	nm.text_changed.connect(func(t: String) -> void:
		Meta.player_name = t
		Meta.save())
	_box.add_child(nm)
	_box.add_child(Ui.button("Jogar sozinho", Ui.SUN, func() -> void:
		Net.solo()
		Net.start_run(), 340))
	_box.add_child(Ui.button("Criar sala", Ui.LEAF, func() -> void:
		var err := Net.host()
		if err == "":
			_open("sala")
		else:
			_say("Criando a sala..." if err == "espera" else err), 340))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var ip := LineEdit.new()
	ip.placeholder_text = "Código da sala"
	ip.custom_minimum_size = Vector2(212, 54)
	ip.text_submitted.connect(func(t: String) -> void:
		var e := Net.join(t)
		_say(e if e != "" else "Procurando a sala..."))
	h.add_child(ip)
	h.add_child(Ui.button("Entrar", Color("6fc3ff"), func() -> void:
		var err := Net.join(ip.text)
		_say(err if err != "" else "Procurando a sala..."), 120))
	_box.add_child(h)
	_box.add_child(Ui.button("Toca  ·  %d tampinhas" % Meta.caps, Color("d9a8ff"), _open.bind("toca"), 340))
	_box.add_child(Ui.button("Sair", Color("a9a3bd"), get_tree().quit, 340))
	_box.add_child(Ui.volume("vol_music"))
	_box.add_child(Ui.volume("vol_sfx"))

func _page_room() -> void:
	_box.add_child(Ui.label("Sala  ·  %d de %d" % [Net.players.size(), Net.MAX_PLAYERS], 26, Ui.PAPER, 8))
	for id: int in Net.players:
		var p: Dictionary = Net.players[id]
		_box.add_child(Ui.label("●  %s, %s%s" % [p["name"], Data.CLASSES[p["cls"]]["nome"], "  (anfitrião)" if id == 1 else ""], 22, Raccoon.COLORS[p["color"]].lightened(0.2), 8))
	if multiplayer.is_server():
		_box.add_child(Ui.button("Começar!", Ui.SUN, Net.start_run, 340))
		if Rooms.code != "":
			_box.add_child(_code_card())
		elif Net.online:
			var a := Net.addresses()
			_box.add_child(Ui.label("Endereço para quem está na mesma rede:\n%s" % (", ".join(a) if not a.is_empty() else "seu IP"), 18, Color("bfe6ff"), 7))
			_box.add_child(Ui.label(Rooms.why_off, 15, Color("ffd9a0"), 6))
	else:
		if Rooms.code != "":
			_box.add_child(Ui.label("Código  %s" % Rooms.code, 22, Ui.SUN, 8))
		_box.add_child(Ui.label("Esperando o anfitrião começar...", 18, Color(1, 1, 1, 0.8), 7))
	_box.add_child(Ui.button("Sair da sala", Color("ff8f80"), func() -> void:
		Net.leave()
		_open("menu"), 340))

func _page_den() -> void:
	_box.add_child(Ui.label("A toca  ·  %d tampinhas" % Meta.caps, 26, Ui.SUN, 8))
	for id: String in Data.META:
		var m: Dictionary = Data.META[id]
		var l := int(Meta.levels.get(id, 0))
		var full := l >= int(m["max"])
		var cost := Data.meta_cost(id, l)
		var b := Ui.button("%s  %d/%d   —   %s\n%s" % [m["nome"], l, m["max"], "completo" if full else "%d tampinhas" % cost, m["desc"]], Color("d9a8ff"), func() -> void:
			if Meta.buy(id):
				Sfx.play("craft", -4.0)
			_open("toca"), 460)
		b.disabled = full or Meta.caps < cost
		b.add_theme_font_size_override("font_size", 17)
		_box.add_child(b)
	_box.add_child(Ui.button("Voltar", Color("a9a3bd"), _open.bind("menu"), 460))

func _say(t: String) -> void:
	_msg_l.text = t

func _on_players() -> void:
	if _game == null and Net.online and not Net.players.is_empty():
		_open("sala")

func _on_closed(reason: String) -> void:
	Net.leave()
	_msg = reason
	_leave_game("menu")

# ── Partida ─────────────────────────────────────────────────────────────────

func _start_game(seed_value: int) -> void:
	_drop_game()
	_stage.visible = false
	_ui.visible = false
	remove_child(_stage)   # só um céu e um sol por vez
	_game = Game.new()
	_game.name = "Game"
	add_child(_game)
	_game.setup(seed_value)

func _drop_game() -> void:
	if _game != null:
		remove_child(_game)
		_game.queue_free()
		_game = null

func _leave_game(page: String) -> void:
	_drop_game()
	if _stage.get_parent() == null:
		add_child(_stage)
	_stage.visible = true
	_ui.visible = true
	_cam.make_current()
	_open(page if page != "sala" or Net.online else "menu")

## Atalhos de teste: --solo, --host=N (começa com N jogadores, pela rede local), --sala=N (o mesmo, pela Steam), --join=IP, --speed=X
func _cli() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--speed="):
			Engine.time_scale = float(a.trim_prefix("--speed="))
		elif a == "--solo":
			Net.solo()
			Net.start_run.call_deferred()
		elif a.begins_with("--host="):
			var n := int(a.trim_prefix("--host="))
			print("HOST ", Net.host(false))
			Net.changed.connect(func() -> void:
				if Net.players.size() >= n and not Net.in_run:
					Net.in_run = true
					Net.start_run.call_deferred())
		elif a.begins_with("--sala="):
			Rooms.hosted.connect(func(c: String) -> void: print("SALA ", c))
			print("STEAM ", Net.host(true))
		elif a.begins_with("--join="):
			Net.join(a.trim_prefix("--join="))

func _exit_tree() -> void:
	if _stage != null and _stage.get_parent() == null:
		_stage.free()   # durante a partida o palco fica fora da árvore

# ── Classes ─────────────────────────────────────────────────────────────────

## No menu, as quatro classes posam lado a lado e a escolhida dança. Na sala, aparece a turma.
func _cast(page: String) -> void:
	for r in _racs:
		r.queue_free()
	_racs.clear()
	var list: Array = []
	if page == "sala":
		for id: int in Net.players:
			list.append([Net.players[id]["cls"], Net.players[id]["color"], true, Net.players[id]["name"]])
	else:
		for c: String in Data.CLASS_IDS:
			list.append([c, 0, c == Meta.cls, ""])
	for k in list.size():
		var r := Raccoon.new()
		_stage.add_child(r)
		r.setup(list[k][0], list[k][1], list[k][3], list[k][2])
		r.position = Vector3(-2.75 + k * 1.95, 0, 5.2 + (0.5 if list[k][2] else 0.0))
		r.rotation.y = 0.12
		r.face(Vector2(0.12, 1.0))
		r.dance = list[k][2]
		_racs.append(r)

func _class_picker(root: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.position = Vector2(440, 628)
	root.add_child(row)
	for c: String in Data.CLASS_IDS:
		var d: Dictionary = Data.CLASSES[c]
		var on := c == Meta.cls
		var b := Ui.button(d["nome"], (d["cor"] as Color) if on else (d["cor"] as Color).darkened(0.45), func() -> void:
			Net.choose_class(c)
			_open(_page), 194)
		b.add_theme_font_size_override("font_size", 19)
		row.add_child(b)
	var d: Dictionary = Data.CLASSES[Meta.cls]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.box(Color(0.10, 0.07, 0.18, 0.86), 18, 3, d["cor"], 16))
	p.position = Vector2(866, 24)
	p.custom_minimum_size = Vector2(390, 0)
	root.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	v.add_child(Ui.label("%s  ·  %s" % [d["nome"], d["papel"]], 24, d["cor"]))
	_line(v, d["resumo"], 15, Color(1, 1, 1, 0.92))
	_line(v, "%s: %s" % [d["gauge"], d["gauge_como"]], 15, d["gauge_cor"])
	_line(v, "%s. %s" % [d["arma"], d["arma_desc"]], 14, Color(1, 1, 1, 0.8))
	for k in 3:
		var s: Dictionary = d["skills"][k]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.add_child(Ui.Icon.new(Meta.cls + str(k), 40))
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", 0)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		t.add_child(Ui.label("[%s] %s%s" % [Data.SKILL_KEYS[k], s["nome"], "  ·  %d %s" % [s["cost"], d["gauge"]] if s["cost"] > 0 else ""], 16, Ui.PAPER))
		_line(t, s["desc"], 13, Color(1, 1, 1, 0.75))
		v.add_child(h)

func _line(v: Container, text: String, size: int, col: Color) -> void:
	var l := Ui.label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)

## O código da sala, grande para ditar no Discord, e um botão para copiar.
func _code_card() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.box(Color(0.10, 0.07, 0.18, 0.88), 16, 3, Ui.SUN, 12))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.add_child(Ui.label("Código da sala", 15, Color(1, 1, 1, 0.8)))
	v.add_child(Ui.label(Rooms.code, 42, Ui.SUN, 6))
	h.add_child(v)
	var b := Ui.button("Copiar", Color("6fc3ff"), func() -> void:
		DisplayServer.clipboard_set(Rooms.code)
		_say("Código copiado! Todos precisam estar com a Steam aberta."), 104)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	return p

# ── Versão nova ─────────────────────────────────────────────────────────────

const PAGE := "https://github.com/lauredo/Spoon-Knife/releases/tag/guaxinins"
const API := "https://api.github.com/repos/lauredo/Spoon-Knife/releases/tags/guaxinins"
var _newer := ""

## Só o executável publicado confere (o projeto aberto no Godot é sempre "teste").
func _check_update() -> void:
	var mine := str(ProjectSettings.get_setting("application/config/version", "teste"))
	if mine == "teste":
		return
	var h := HTTPRequest.new()
	h.timeout = 8.0
	add_child(h)
	h.request_completed.connect(func(_r: int, status: int, _hd: PackedStringArray, body: PackedByteArray) -> void:
		h.queue_free()
		if status != 200:
			return
		var j: Variant = JSON.parse_string(body.get_string_from_utf8())
		if j is Dictionary:
			var last := str(j.get("name", "")).trim_prefix("Guaxinins ")
			if last.is_valid_filename() and last != "" and last != mine:
				_newer = last
				if _game == null and _page == "menu":
					_open("menu"))
	h.request(API, ["User-Agent: guaxinins"])
