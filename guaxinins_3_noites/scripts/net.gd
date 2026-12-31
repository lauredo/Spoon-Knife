extends Node

## Sala online. Um jogador é o anfitrião (roda a horda); os outros entram pelo endereço dele.
## Jogar sozinho usa o mesmo caminho, sem rede: há um jeito só de o jogo funcionar.

signal changed
signal started(seed_value: int, map_id: String)
signal everyone_ready
signal back_to_lobby
signal left(id: int)
signal closed(reason: String)

const PORT := 24817
const MAX_PLAYERS := 4
const VERSION := 8   # aumentar sempre que as regras ou a rede mudarem: quem tem outra não entra

var players: Dictionary = {}   # id -> {name, color, meta}
var map := "parque"            # escolha do anfitrião ("" = sortear)
var in_run := false
var online := false
var bot := false               # --bot: joga sozinho (testes)
var bot_gong := false          # --gongo: o robô também chama o chefe
var _loaded: Dictionary = {}
var _wait := 0.0
var _first := -1               # chefe da primeira noite na última partida
var _linking := 0.0           # esperando o anfitrião responder

func _ready() -> void:
	bot = "--bot" in OS.get_cmdline_user_args()
	bot_gong = "--gongo" in OS.get_cmdline_user_args()
	map = Meta.map
	Rooms.hosted.connect(_on_room)
	Rooms.joined.connect(_on_lobby)
	Rooms.failed.connect(_drop)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	# Na Steam os jogadores se ligam todos entre si; só o anfitrião (1) interessa para entrar e cair.
	multiplayer.peer_connected.connect(func(id: int) -> void:
		if id == 1 and not multiplayer.is_server():
			_register.rpc_id(1, Meta.player_name, Meta.levels, Meta.cls, Meta.skin(Meta.cls), VERSION))
	multiplayer.connection_failed.connect(func() -> void: _drop("Não achei a sala nesse endereço."))
	multiplayer.server_disconnected.connect(func() -> void: _drop("A sala foi fechada pelo anfitrião."))

func me() -> int:
	return multiplayer.get_unique_id()

func solo() -> void:
	leave()
	players[1] = _clean(Meta.player_name, Meta.levels, 0, Meta.cls, Meta.skin(Meta.cls))
	changed.emit()

## Com Steam, a sala nasce com código. Sem ela, pelo endereço na rede local.
func host(use_steam := true) -> String:
	leave()
	if use_steam and Rooms.ready_to_use():
		Rooms.create()
		return "espera"
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, MAX_PLAYERS - 1) != OK:
		return "Não consegui abrir a sala. A porta %d já está em uso?" % PORT
	multiplayer.multiplayer_peer = p
	online = true
	players[1] = _clean(Meta.player_name, Meta.levels, 0, Meta.cls, Meta.skin(Meta.cls))
	changed.emit()
	return ""

func _on_room(_code: String) -> void:
	var p: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	p.set("no_nagle", true)
	if p.call("host_with_lobby", Rooms.lobby) != OK:
		_drop("A Steam criou a sala, mas não abriu a conexão.")
		return
	multiplayer.multiplayer_peer = p
	online = true
	players[1] = _clean(Meta.player_name, Meta.levels, 0, Meta.cls, Meta.skin(Meta.cls))
	changed.emit()

func _on_lobby() -> void:
	var p: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	p.set("no_nagle", true)
	if p.call("connect_to_lobby", Rooms.lobby) != OK:
		_drop("Achei a sala, mas não consegui falar com o anfitrião.")
		return
	multiplayer.multiplayer_peer = p
	online = true
	_linking = 20.0

func join_lobby(id: int) -> void:
	if in_run or not Rooms.ready_to_use():
		return
	leave()
	Rooms.enter(id)

## Um campo só: código de 5 letras vai pela Steam, o resto é endereço.
func join(addr: String) -> String:
	leave()
	if Rooms.looks_like_code(addr):
		if not Rooms.ready_to_use():
			return Rooms.why_off
		Rooms.find(addr)
		return ""
	var p := ENetMultiplayerPeer.new()
	if addr.strip_edges() == "" or p.create_client(addr.strip_edges(), PORT) != OK:
		return "Endereço inválido."
	multiplayer.multiplayer_peer = p
	online = true
	_linking = 20.0
	return ""

func leave() -> void:
	if multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	_loaded.clear()
	Rooms.close()
	_linking = 0.0
	in_run = false
	online = false

func _drop(reason: String) -> void:
	if not online and players.is_empty() and reason.begins_with("A sala foi"):
		return   # já saímos por outro aviso
	leave()
	closed.emit(reason)

func _on_peer_left(id: int) -> void:
	if id == 1 and online and not multiplayer.is_server():
		_drop.call_deferred("A sala foi fechada pelo anfitrião.")
		return
	if not multiplayer.is_server() or not players.has(id):
		return
	players.erase(id)
	_sync.rpc(players)
	left.emit(id)
	_check_ready()

## Dados de outro jogador nunca entram crus: nome curto, melhorias dentro do limite.
func _clean(nm: String, meta: Dictionary, color: int, cls: String, look: Array) -> Dictionary:
	var m := {}
	for k: String in Data.META:
		var v: Variant = meta.get(k, 0)
		m[k] = clampi(int(v), 0, int(Data.META[k]["max"])) if (v is int or v is float) else 0
	var n := nm.strip_edges().replace("\n", " ").substr(0, 14)
	return {"name": n if n != "" else "Guaxinim", "color": color, "meta": m, "cls": cls if Data.CLASSES.has(cls) else "paladino", "skin": Data.skin(look)}

@rpc("any_peer", "reliable")
func _register(nm: String, meta: Dictionary, cls: String, look: Array, version: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if version != VERSION:
		_refuse(id, "Versões diferentes do jogo. Baixem a mais nova os dois.")
		return
	if in_run:
		_refuse(id, "A partida já começou. Espere ela acabar.")
		return
	if players.has(id):
		return
	var used: Array = players.values().map(func(p: Dictionary) -> int: return p["color"])
	var c := 0
	while c in used:
		c += 1
	players[id] = _clean(nm, meta, c, cls, look)
	_set_map.rpc_id(id, map)
	_sync.rpc(players)
	changed.emit()

func _refuse(id: int, why: String) -> void:
	_refused.rpc_id(id, why)
	await get_tree().create_timer(0.6).timeout
	if online and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)

@rpc("authority", "reliable")
func _refused(why: String) -> void:
	_drop(why)

@rpc("authority", "call_local", "reliable")
func _sync(p: Dictionary) -> void:
	_linking = 0.0
	players = p
	changed.emit()

func start_run() -> void:
	if multiplayer.is_server():
		_loaded.clear()
		_wait = 30.0
		var where: String = map if map != "" else Meta.open_maps().pick_random()
		var n := randi() % 1000000
		while Data.nights(where, n)[0] == _first:   # a partida seguinte nunca abre com o mesmo chefe
			n = randi() % 1000000
		_first = Data.nights(where, n)[0]
		_start.rpc(n, where)

## Só o anfitrião escolhe o mapa; a sala inteira vê.
func choose_map(id: String) -> void:
	Meta.map = id
	Meta.save()
	map = id
	if online and multiplayer.is_server():
		_set_map.rpc(id)
	else:
		changed.emit()

@rpc("authority", "call_local", "reliable")
func _set_map(id: String) -> void:
	map = id if Data.MAPS.has(id) else ""
	changed.emit()

@rpc("authority", "call_local", "reliable")
func _start(seed_value: int, map_id: String) -> void:
	Rooms.open_doors(false)
	in_run = true
	started.emit(seed_value, map_id if Data.MAPS.has(map_id) else "parque")

## Cada um avisa quando terminou de montar o parque; só então a horda começa.
func loaded() -> void:
	_i_am_ready.rpc_id(1)

@rpc("any_peer", "call_local", "reliable")
func _i_am_ready() -> void:
	var id := multiplayer.get_remote_sender_id()
	_loaded[id if id != 0 else 1] = true
	_check_ready()

func _check_ready() -> void:
	if _wait <= 0.0 or not in_run:
		return
	for id: int in players:
		if not _loaded.has(id):
			return
	_wait = 0.0
	everyone_ready.emit()

func _process(d: float) -> void:
	if _linking > 0.0:
		_linking -= d / maxf(Engine.time_scale, 0.01)
		if _linking <= 0.0:
			_drop("O anfitrião não respondeu.")
	if _wait > 0.0 and in_run and multiplayer.is_server():
		_wait -= d
		if _wait <= 0.0:
			_wait = 0.01
			for id: int in players.keys():
				if not _loaded.has(id) and id != 1:
					_refuse(id, "Seu jogo demorou demais para carregar.")

func to_lobby() -> void:
	if multiplayer.is_server():
		_lobby.rpc()

@rpc("authority", "call_local", "reliable")
func _lobby() -> void:
	Rooms.open_doors(true)
	in_run = false
	back_to_lobby.emit()

func addresses() -> Array[String]:
	var out: Array[String] = []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("26.") or a.begins_with("25."):
			out.append(a)
	return out

func choose_class(cls: String) -> void:
	Meta.cls = cls
	Meta.save()
	if players.has(me()):
		_set_class.rpc_id(1, cls, Meta.skin(cls))

## Muda uma linha do visual da classe atual (ver Data.SKIN).
func choose_skin(row: int, v: int) -> void:
	var look := Meta.skin(Meta.cls)
	look[row] = v
	Meta.skins[Meta.cls] = look
	choose_class(Meta.cls)

@rpc("any_peer", "call_local", "reliable")
func _set_class(cls: String, look: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	id = id if id != 0 else 1
	if not multiplayer.is_server() or in_run or not players.has(id) or not Data.CLASSES.has(cls):
		return
	players[id]["cls"] = cls
	players[id]["skin"] = Data.skin(look)
	_sync.rpc(players)
