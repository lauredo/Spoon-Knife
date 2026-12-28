extends Node

## Sala online. Um jogador é o anfitrião (roda a horda); os outros entram pelo endereço dele.
## Jogar sozinho usa o mesmo caminho, sem rede: há um jeito só de o jogo funcionar.

signal changed
signal started(seed_value: int)
signal everyone_ready
signal back_to_lobby
signal left(id: int)
signal closed(reason: String)

const PORT := 24817
const MAX_PLAYERS := 4
const VERSION := 2

var players: Dictionary = {}   # id -> {name, color, meta}
var in_run := false
var online := false
var bot := false               # --bot: joga sozinho (testes)
var _loaded: Dictionary = {}
var _wait := 0.0

func _ready() -> void:
	bot = "--bot" in OS.get_cmdline_user_args()
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(func() -> void: _register.rpc_id(1, Meta.player_name, Meta.levels, Meta.cls, VERSION))
	multiplayer.connection_failed.connect(func() -> void: _drop("Não achei a sala nesse endereço."))
	multiplayer.server_disconnected.connect(func() -> void: _drop("A sala foi fechada pelo anfitrião."))

func me() -> int:
	return multiplayer.get_unique_id()

func solo() -> void:
	leave()
	players[1] = _clean(Meta.player_name, Meta.levels, 0, Meta.cls)
	changed.emit()

func host() -> String:
	leave()
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, MAX_PLAYERS - 1) != OK:
		return "Não consegui abrir a sala. A porta %d já está em uso?" % PORT
	multiplayer.multiplayer_peer = p
	online = true
	players[1] = _clean(Meta.player_name, Meta.levels, 0, Meta.cls)
	changed.emit()
	return ""

func join(addr: String) -> String:
	leave()
	var p := ENetMultiplayerPeer.new()
	if addr.strip_edges() == "" or p.create_client(addr.strip_edges(), PORT) != OK:
		return "Endereço inválido."
	multiplayer.multiplayer_peer = p
	online = true
	return ""

func leave() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	_loaded.clear()
	in_run = false
	online = false

func _drop(reason: String) -> void:
	leave()
	closed.emit(reason)

func _on_peer_left(id: int) -> void:
	if not multiplayer.is_server() or not players.has(id):
		return
	players.erase(id)
	_sync.rpc(players)
	left.emit(id)
	_check_ready()

## Dados de outro jogador nunca entram crus: nome curto, melhorias dentro do limite.
func _clean(nm: String, meta: Dictionary, color: int, cls: String) -> Dictionary:
	var m := {}
	for k: String in Data.META:
		var v: Variant = meta.get(k, 0)
		m[k] = clampi(int(v), 0, int(Data.META[k]["max"])) if (v is int or v is float) else 0
	var n := nm.strip_edges().replace("\n", " ").substr(0, 14)
	return {"name": n if n != "" else "Guaxinim", "color": color, "meta": m, "cls": cls if Data.CLASSES.has(cls) else "paladino"}

@rpc("any_peer", "reliable")
func _register(nm: String, meta: Dictionary, cls: String, version: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if version != VERSION:
		_refuse(id, "Versões diferentes do jogo. Atualizem os dois.")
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
	players[id] = _clean(nm, meta, c, cls)
	_sync.rpc(players)
	changed.emit()

func _refuse(id: int, why: String) -> void:
	_refused.rpc_id(id, why)
	await get_tree().create_timer(0.6).timeout
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)

@rpc("authority", "reliable")
func _refused(why: String) -> void:
	_drop(why)

@rpc("authority", "call_local", "reliable")
func _sync(p: Dictionary) -> void:
	players = p
	changed.emit()

func start_run() -> void:
	if multiplayer.is_server():
		_loaded.clear()
		_wait = 30.0
		_start.rpc(randi() % 1000000)

@rpc("authority", "call_local", "reliable")
func _start(seed_value: int) -> void:
	in_run = true
	started.emit(seed_value)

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
		_set_class.rpc_id(1, cls)

@rpc("any_peer", "call_local", "reliable")
func _set_class(cls: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	id = id if id != 0 else 1
	if not multiplayer.is_server() or in_run or not players.has(id) or not Data.CLASSES.has(cls):
		return
	players[id]["cls"] = cls
	_sync.rpc(players)
