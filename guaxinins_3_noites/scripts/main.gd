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
	if Ui.touch and not OS.has_feature("mobile"):
		Input.emulate_touch_from_mouse = true   # --toque no PC: o mouse é o dedo
	_build_stage()
	_open("menu")
	_check_update()
	_cli()

func _keys() -> void:
	var map := {"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "dash": [KEY_SPACE, KEY_SHIFT], "use": [KEY_E], "potion": [KEY_V], "lock": [KEY_TAB], "skill0": [KEY_Q], "skill1": [KEY_R], "skill2": [KEY_F], "stance": [KEY_C], "map": [KEY_M]}
	var axis := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0]}
	for a: String in map:
		InputMap.add_action(a, 0.25)
		for k: Key in map[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		if axis.has(a):
			var m := InputEventJoypadMotion.new()
			m.device = -1   # qualquer controle ligado, não só o primeiro
			m.axis = axis[a][0]
			m.axis_value = axis[a][1]
			InputMap.action_add_event(a, m)
	var j := InputEventJoypadButton.new()
	j.device = -1
	j.button_index = JOY_BUTTON_A
	InputMap.action_add_event("dash", j)
	var jb := InputEventJoypadButton.new()
	jb.device = -1
	jb.button_index = JOY_BUTTON_B
	InputMap.action_add_event("dash", jb)
	var x := InputEventJoypadButton.new()
	x.device = -1
	x.button_index = JOY_BUTTON_X
	InputMap.action_add_event("use", x)
	var dp := InputEventJoypadButton.new()
	dp.device = -1
	dp.button_index = JOY_BUTTON_DPAD_UP
	InputMap.action_add_event("stance", dp)
	var mp := InputEventJoypadButton.new()
	mp.device = -1
	mp.button_index = JOY_BUTTON_BACK
	InputMap.action_add_event("map", mp)
	var pads := [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_Y]
	for k in 3:
		var p := InputEventJoypadButton.new()
		p.device = -1
		p.button_index = pads[k]
		InputMap.action_add_event("skill%d" % k, p)
	for q: Array in [["attack", MOUSE_BUTTON_LEFT], ["cancel", MOUSE_BUTTON_RIGHT]]:
		InputMap.add_action(q[0], 0.4)
		var mb := InputEventMouseButton.new()
		mb.button_index = q[1]
		InputMap.action_add_event(q[0], mb)
	for q: Array in [["lock_next", MOUSE_BUTTON_WHEEL_DOWN], ["lock_prev", MOUSE_BUTTON_WHEEL_UP], ["lock", MOUSE_BUTTON_MIDDLE]]:
		if not InputMap.has_action(q[0]):
			InputMap.add_action(q[0], 0.4)
		var mw := InputEventMouseButton.new()
		mw.button_index = q[1]
		InputMap.action_add_event(q[0], mw)
	var r3 := InputEventJoypadButton.new()
	r3.device = -1
	r3.button_index = JOY_BUTTON_RIGHT_STICK
	InputMap.action_add_event("lock", r3)
	var rt := InputEventJoypadMotion.new()
	rt.device = -1
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 1.0
	InputMap.action_add_event("attack", rt)
	var lt := InputEventJoypadMotion.new()
	lt.device = -1
	lt.axis = JOY_AXIS_TRIGGER_LEFT
	lt.axis_value = 1.0
	InputMap.action_add_event("potion", lt)

# ── Palco do menu ───────────────────────────────────────────────────────────

func _build_stage() -> void:
	_stage = Node3D.new()
	add_child(_stage)
	_world = World.new()
	_stage.add_child(_world)
	_world.build(2026, true)
	_world.rotation.y = 0.5   # alinha um caminho com a câmera (sem poste na frente da turma)
	_cam = Camera3D.new()
	_cam.fov = 34.0
	_stage.add_child(_cam)
	_cam.make_current()
	_ui = CanvasLayer.new()
	add_child(_ui)
	var pad := Pad.new()
	pad.screen = func() -> Control: return _game.hud.pad_screen() if _game != null and _game.hud != null else (_root if _game == null else null)
	pad.back = _pad_back
	pad.start = func() -> void:
		if _game != null and _game.hud != null:
			_game.hud.pad_start()
	add_child(pad)

## Celular: menu, cartas e pausa não precisam de mais que 30 quadros. Na partida vale a escolha dos ajustes.
func _pace() -> void:
	var calm := _game == null or _game.hud == null or _game.hud.busy() or _game.paused or _game.over
	Engine.max_fps = 30 if calm else Meta.fps

func _process(d: float) -> void:
	if Ui.touch:
		_pace()
	if _stage == null or not _stage.visible:
		return
	_t += d
	if Ui.touch:   # o teclado do celular não pode cobrir o campo
		var f := get_viewport().gui_get_focus_owner() as LineEdit
		var up := 0.0
		if f != null:
			var free := 720.0 - DisplayServer.virtual_keyboard_get_height() * 720.0 / maxf(DisplayServer.window_get_size().y, 1.0)
			up = minf(0.0, free - 14.0 - f.position.y - f.size.y - (f.get_parent() as Control).global_position.y)
		_ui.offset.y = lerpf(_ui.offset.y, up, 1.0 - exp(-14.0 * d))
	_cam.position = Vector3(1.6 + sin(_t * 0.16) * 0.35, 3.3, 18.2)
	_cam.look_at(Vector3(-1.5, 2.35, 2.0))
	_world.set_time(0.0, true, 0.0, d)
	Music.mood("menu", false, false)
	for r in _racs:
		r.set_night(0.5)
	if _page == "visual" and is_instance_valid(_turn):   # dá uma volta devagar, para ver as costas
		_turn.face(Vector2.from_angle(PI * 0.5 - 0.25 + _t * 0.7))

# ── Páginas ─────────────────────────────────────────────────────────────────

## B nas páginas de dentro volta ao menu. Na sala não faz nada: sair dela sem querer derrubaria a turma.
func _pad_back() -> bool:
	if _game != null:
		return _game.hud != null and _game.hud.pad_back()
	if _page in ["toca", "creditos", "ajustes", "visual"]:
		_open("sala" if _page == "visual" and Net.online else "menu")
	return true

var _root: Control
var _tab := 0   # postura mostrada na ficha do Paladino

func _open(page: String) -> void:
	_page = page
	for c in _ui.get_children():
		c.queue_free()
	var root := Control.new()
	root.theme = Ui.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.set_meta("pagina", page)
	_root = root
	_ui.add_child(root)
	var t1 := Ui.label("GUAXININS", 84, Ui.SUN, 26)
	t1.position = Vector2(58, 34)
	root.add_child(t1)
	var t2 := Ui.label("3 NOITES", 40, Color("ff8f6b"), 16)
	t2.position = Vector2(66, 132)
	root.add_child(t2)
	_box = VBoxContainer.new()
	_box.position = Vector2(64 + Ui.inset() * 0.5, 206)
	_box.add_theme_constant_override("separation", 9)
	root.add_child(_box)
	match page:
		"menu": _page_menu()
		"sala": _page_room()
		"toca": _page_den()
		"creditos": _page_credits()
		"ajustes": _page_settings()
		"visual": _page_look()
	if not page in ["toca", "creditos", "ajustes"]:
		_class_picker(root)
	_cast(page)
	var ver := str(ProjectSettings.get_setting("application/config/version", "teste"))
	var vl := Ui.label("versão %s" % ver, 13, Color(1, 1, 1, 0.55), 5)
	vl.position = Vector2(1130, 700)
	root.add_child(vl)
	if page == "menu":
		var cb := Ui.button("Ajustes", Color("a9a3bd"), _open.bind("ajustes"), 110)
		cb.add_theme_font_size_override("font_size", 15)
		cb.position = Vector2(742, 82)
		root.add_child(cb)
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
	_box.add_child(_map_picker(true))
	var go := Ui.button("Jogar sozinho", Ui.SUN, func() -> void:
		Net.solo()
		Net.start_run(), 340)
	go.set_meta("primeiro", true)
	_box.add_child(go)
	_box.add_child(Ui.button("Criar sala", Ui.LEAF, func() -> void:
		var err := Net.host()
		if err == "":
			_open("sala")
		else:
			_say("Criando a sala..." if err == "espera" else err), 340))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var ip := LineEdit.new()
	ip.placeholder_text = "Código da sala" if not Ui.touch else "Endereço da sala"
	ip.custom_minimum_size = Vector2(212, 54)
	ip.text_submitted.connect(func(t: String) -> void:
		var e := Net.join(t)
		_say(e if e != "" else "Procurando a sala..."))
	h.add_child(ip)
	h.add_child(Ui.button("Entrar", Color("6fc3ff"), func() -> void:
		var err := Net.join(ip.text)
		_say(err if err != "" else "Procurando a sala..."), 120))
	_box.add_child(h)
	var h2 := HBoxContainer.new()
	h2.add_theme_constant_override("separation", 8)
	h2.add_child(Ui.button("Toca  ·  %d" % Meta.caps, Color("d9a8ff"), _open.bind("toca"), 212))
	h2.add_child(Ui.button("Sair", Color("a9a3bd"), get_tree().quit, 120))
	_box.add_child(h2)
	if not Ui.touch:   # no celular ficam na página de ajustes
		_box.add_child(Ui.volume("vol_music"))
		_box.add_child(Ui.volume("vol_sfx"))

func _page_settings() -> void:
	_box.add_child(Ui.label("Ajustes", 28, Ui.SUN, 8))
	_box.add_child(Ui.volume("vol_music"))
	_box.add_child(Ui.volume("vol_sfx"))
	_box.add_child(Ui.toggle("auto_atk", 340))
	_box.add_child(Ui.toggle("lock", 340))
	if Ui.touch:
		_box.add_child(Ui.graphics(340, func() -> void: _world.set_look(Meta.look)))
		_box.add_child(Ui.frames(340))
		_box.add_child(Ui.label("Se o celular esquentar, use 30 quadros e Leve.", 15, Ui.PAPER, 6))
	else:
		_box.add_child(Ui.label("Trava: %s liga e solta.\n%s troca de alvo." % (["R3", "Analógico direito"] if Pad.on else ["Tab ou botão do meio", "A roda do mouse"]), 15, Ui.PAPER, 6))
	_box.add_child(Ui.button("Créditos", Color("a9a3bd"), _open.bind("creditos"), 340))
	_box.add_child(Ui.button("Voltar", Ui.LEAF, _open.bind("menu"), 340))

func _page_room() -> void:
	_box.add_child(Ui.label("Sala  ·  %d de %d" % [Net.players.size(), Net.MAX_PLAYERS], 26, Ui.PAPER, 8))
	for id: int in Net.players:
		var p: Dictionary = Net.players[id]
		_box.add_child(Ui.label("●  %s, %s%s" % [p["name"], Data.CLASSES[p["cls"]]["nome"], "  (anfitrião)" if id == 1 else ""], 22, Raccoon.COLORS[p["color"]].lightened(0.2), 8))
	_box.add_child(_map_picker(multiplayer.is_server()))
	if multiplayer.is_server():
		var go := Ui.button("Começar!", Ui.SUN, Net.start_run, 340)
		go.set_meta("primeiro", true)
		_box.add_child(go)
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

## Escolha do mapa: setas para quem manda na sala, só o nome para os outros.
func _map_picker(mine: bool) -> Control:
	var ids: Array = Meta.open_maps() + ([""] if Meta.stage > 0 else [])
	var at := maxi(0, ids.find(Net.map))
	var info: Dictionary = Data.MAPS.get(Net.map, {"nome": "Sortear mapa", "desc": "Um dos que vocês já abriram."})
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	var nm := Ui.label(info["nome"], 20, Ui.SUN, 8)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.custom_minimum_size = Vector2(340, 0)
	for k: int in [-1, 1]:
		if mine and ids.size() > 1:
			h.add_child(Ui.button("<" if k < 0 else ">", Ui.SUN, func() -> void:
				Net.choose_map(ids[posmod(at + k, ids.size())])
				if _page == "menu":
					_open("menu"), 46))
		if k < 0:
			h.add_child(nm)
	var ds := Ui.label(info["desc"], 14, Color(1, 1, 1, 0.85), 6)
	ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.custom_minimum_size = Vector2(340, 0)
	v.add_child(ds)
	if mine:   # a fila de mapas: vencidos, o de agora e os que faltam
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		for k in Data.MAP_IDS.size():
			var won := k < Meta.stage
			var open := k <= Meta.stage
			var chip := PanelContainer.new()
			chip.add_theme_stylebox_override("panel", Ui.box(Ui.LEAF.darkened(0.35) if won else (Color("7a5a14") if open else Color(0.18, 0.15, 0.25, 0.9)), 8, 2, Ui.LEAF if won else (Ui.SUN if open else Color(1, 1, 1, 0.2)), 4))
			chip.add_child(Ui.label(["Parque", "Praia", "Ferro", "Largo"][k], 13, Color.WHITE if open else Color(1, 1, 1, 0.45)))
			row.add_child(chip)
		if Meta.stage < Data.MAP_IDS.size() - 1:
			var nx := Ui.label("Vença em %s para abrir o próximo" % Data.MAPS[Data.MAP_IDS[Meta.stage]]["nome"], 13, Color(1, 1, 1, 0.7), 5)
			nx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(nx)
	return v

func _page_credits() -> void:
	var pn := PanelContainer.new()
	pn.add_theme_stylebox_override("panel", Ui.box(Color(0.10, 0.07, 0.18, 0.92), 18, 3, Ui.SUN, 16))
	_box.add_child(pn)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pn.add_child(v)
	for b: Array in Data.CREDITS:
		v.add_child(Ui.label(b[0], 22, Ui.SUN, 8))
		v.add_child(Ui.label(b[1], 16, Ui.PAPER, 0))
	var back := Ui.button("Voltar", Ui.LEAF, _open.bind("menu"), 200)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_box.add_child(back)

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
	if _game == null and Net.online and not Net.players.is_empty() and _page != "visual":
		_open("sala")

func _on_closed(reason: String) -> void:
	Net.leave()
	_msg = reason
	_leave_game("menu")

# ── Partida ─────────────────────────────────────────────────────────────────

func _start_game(seed_value: int, map_id: String) -> void:
	_drop_game()
	_stage.visible = false
	_ui.visible = false
	remove_child(_stage)   # só um céu e um sol por vez
	_game = Game.new()
	_game.name = "Game"
	add_child(_game)
	_game.setup(seed_value, map_id)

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
		elif a == "--relato":
			_report()

## Teste no aparelho: escreve no registro o que está acontecendo, a cada 2 s.
func _report() -> void:
	while true:
		await get_tree().create_timer(2.0).timeout
		var t := "RELATO %s tela=%s quadros=%d" % [RenderingServer.get_current_rendering_method(), get_viewport().get_visible_rect().size, Engine.get_frames_per_second()]
		if _game != null and _game.states.has(_game.me):
			var s: PState = _game.states[_game.me]
			var k := Vector2(DisplayServer.window_get_size()) / get_viewport().get_visible_rect().size
			if _game.gating and _game.hud._gate_map != null:
				t += " porta=%s" % ((_game.hud._gate_map.get_child(3) as Control).get_global_rect().get_center() * k).round()
			if _game.hud.touch != null:
				t += " alavanca=%s golpe=%s" % [(_game.hud.touch._rest() * k).round(), (_game.hud.touch.spot("atk") * k).round()]
			t += " entrada=%s pos=%s vida=%d bichos=%d ataque=%s menu=%s mapa=%s" % [_game.gating, s.pos.round(), s.hp, _game.foes.size(), s.atk, _game.hud._menu != null, _game.hud._big != null]
		print(t)

## Botão voltar do Android, e o aplicativo saindo da frente (ligação, outra tela).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _game != null:
			var h: Hud = _game.hud
			if h._big != null:
				h.toggle_map()
			elif h._end == null:
				h._toggle_menu()
		elif _page == "menu":
			get_tree().quit()
		else:
			if _page == "sala":
				Net.leave()
			_open("sala" if _page == "visual" and Net.online else "menu")
	elif what == NOTIFICATION_APPLICATION_PAUSED and _game != null and _game.hud != null:
		if _game.hud.touch != null:
			_game.hud.touch.drop()
		if not Net.online and not _game.hud.busy():
			_game.hud._toggle_menu()

func _exit_tree() -> void:
	if _stage != null and _stage.get_parent() == null:
		_stage.free()   # durante a partida o palco fica fora da árvore

# ── Classes ─────────────────────────────────────────────────────────────────

## No menu, as classes posam lado a lado e a escolhida dança. Na sala, aparece a turma. No visual, só a sua, de perto.
func _cast(page: String) -> void:
	for r in _racs:
		r.queue_free()
	_racs.clear()
	if _stand != null:
		_stand.queue_free()
		_stand = null
	var list: Array = []
	if page == "sala":
		for id: int in Net.players:
			list.append([Net.players[id]["cls"], Net.players[id]["color"], true, Net.players[id]["name"], Net.players[id]["skin"]])
	elif page == "visual":
		list.append([Meta.cls, 0, true, "", Meta.skin(Meta.cls)])
	else:
		for c: String in Data.CLASS_IDS:
			list.append([c, 0, c == Meta.cls, "", Meta.skin(c)])
	var back := 0
	for k in list.size():
		var r := Raccoon.new()
		_stage.add_child(r)
		r.setup(list[k][0], list[k][1], list[k][3], list[k][2], list[k][4])
		r.position = Vector3(-2.75 + k * 1.95, 0, 5.2 + (0.5 if list[k][2] else 0.0))
		if page != "sala" and page != "visual":   # a escolhida vem para a frente, entre o menu e a ficha
			r.position = Vector3(0.0, 0, 7.8) if list[k][2] else Vector3([-3.55, -2.45, 0.45, 1.4][back], 0, 3.4)
			back += int(not list[k][2])
		r.rotation.y = 0.12
		r.face(Vector2(0.12, 1.0))
		r.dance = list[k][2] and page != "visual"
		if page == "visual":
			r.position = Vector3(1.75, 0.95, 9.0)
			_turn = r
			var mb := MB.new().cyl(Vector3(0, -0.12, 0), 1.0, 1.0, 0.24, Color("b9b2cc"), Vector3.ZERO, 24)
			mb.cyl(Vector3(0, -0.70, 0), 0.82, 0.95, 0.95, Color("8b86a3"), Vector3.ZERO, 24)
			_stand = MB.inst(mb.build(), MB.toon(0.03))
			_stand.position = r.position
			_stage.add_child(_stand)
		_racs.append(r)

var _stand: MeshInstance3D
var _turn: Raccoon   # quem gira devagar na página do visual

## Personalizar: vale para a classe escolhida embaixo, e cada classe guarda o seu.
func _page_look() -> void:
	_box.add_theme_constant_override("separation", 7)
	_box.add_child(Ui.label("Visual  ·  %s" % Data.CLASSES[Meta.cls]["nome"], 26, Ui.SUN, 8))
	var look := Meta.skin(Meta.cls)
	for row in Data.SKIN.size():
		var ops: Array = Data.SKIN[row]["op"]
		var nm := Ui.label("%s:  %s" % [Data.SKIN[row]["nome"], ops[look[row]][0]], 17, Ui.PAPER, 6)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		_box.add_child(line)
		if (ops[0] as Array).size() > 1:   # cores
			_box.add_child(nm)
			_box.move_child(line, -1)
			for k in ops.size():
				line.add_child(_swatch(ops[k][1], k == look[row], func() -> void: _dress(row, k)))
		else:
			for k: int in [-1, 1]:
				line.add_child(Ui.button("<" if k < 0 else ">", Ui.SUN, func() -> void: _dress(row, posmod(look[row] + k, ops.size())), 60))
				(line.get_child(-1) as Button).custom_minimum_size.y = 42
				if k < 0:
					nm.custom_minimum_size.x = 270
					nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
					nm.size_flags_vertical = Control.SIZE_FILL
					line.add_child(nm)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(Ui.button("Usar em todas", Color("d9a8ff"), func() -> void:
		for c: String in Data.CLASS_IDS:
			Meta.skins[c] = look.duplicate()
		Meta.save()
		_say("Todas as classes ficaram com este visual."), 194))
	h.add_child(Ui.button("Voltar", Ui.LEAF, _pad_back, 150))
	h.get_child(1).set_meta("primeiro", true)
	_box.add_child(h)

func _dress(row: int, v: int) -> void:
	Net.choose_skin(row, v)
	_open("visual")

func _swatch(col: Color, on: bool, cb: Callable) -> Button:
	var b := Ui.button("", col, cb, 40)
	b.custom_minimum_size = Vector2(40, 40)
	if on:
		for st: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, Ui.box(col, 14, 5, Color.WHITE, 4))
	return b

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
			_open(_page), 156)
		b.add_theme_font_size_override("font_size", 19)
		row.add_child(b)
	if root.get_meta("pagina") == "visual":
		return
	var look := Ui.button("Personalizar", Color("ff9ed2"), _open.bind("visual"), 142)
	look.add_theme_font_size_override("font_size", 16)
	look.position = Vector2(590, 82)
	root.add_child(look)
	var d: Dictionary = Data.CLASSES[Meta.cls]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.box(Color(0.10, 0.07, 0.18, 0.86), 18, 3, d["cor"], 16))
	p.position = Vector2(866 if not Ui.touch else get_viewport().get_visible_rect().size.x - 414.0 - Ui.inset(), 24)
	p.custom_minimum_size = Vector2(390, 0)
	root.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	v.add_child(Ui.label("%s  ·  %s" % [d["nome"], d["papel"]], 24, d["cor"]))
	_line(v, d["resumo"], 15, Color(1, 1, 1, 0.92))
	var two: String = "2" if d.has("skills2") and _tab == 1 else ""
	if d.has("skills2"):
		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 8)
		for k in 2:
			var tb := Ui.button(["Defesa", "Ataque"][k], [Color("8fc4ff"), Color("ffc24d")][k].darkened(0.0 if _tab == k else 0.5), func() -> void:
				_tab = k
				_open(_page), 174)
			tb.add_theme_font_size_override("font_size", 16)
			tb.custom_minimum_size.y = 36
			tabs.add_child(tb)
		v.add_child(tabs)
	_line(v, "%s: %s" % [d["gauge"], d["gauge_como" + two]], 15, d["gauge_cor"])
	_line(v, "%s. %s" % [d["arma"], d["arma_desc" + two]], 14, Color(1, 1, 1, 0.8))
	for k in 3:
		var s: Dictionary = d["skills" + two][k]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.add_child(Ui.Icon.new(Meta.cls + str(k + (3 if two != "" else 0)), 40))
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
