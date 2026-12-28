extends Node

## Salas por código, pela Steam. Ela encontra a sala e faz a ponte entre as máquinas, então ninguém
## mexe em roteador. Tudo é acessado de forma dinâmica: sem Steam (ou sem o plugin), o jogo abre
## igual e o online cai para o endereço na rede local.

signal hosted(code: String)
signal joined
signal failed(why: String)

const APP_ID := 480   # aplicativo de testes da Steam; trocar quando o jogo tiver o próprio número
const TAG := "guaxinins3noites"
const LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"   # sem I, L, O, 0 e 1, que se confundem ao ditar
const CODE_LEN := 5

var steam: Object = null
var why_off := ""
var code := ""
var lobby := 0
var _want := ""     # "criar" | "procurar"
var _wait := 0.0
var _links: Dictionary = {}

func _ready() -> void:
	if "--sem-steam" in OS.get_cmdline_user_args() or not Engine.has_singleton("Steam"):
		why_off = "Salas por código não estão disponíveis nesta versão."
		return
	var s := Engine.get_singleton("Steam")
	var r: Dictionary = s.steamInitEx(APP_ID, false)
	if int(r.get("status", 1)) != 0:
		why_off = "Abra a Steam e reinicie o jogo para usar o código de sala."
		return
	steam = s
	s.initRelayNetworkAccess()
	_links = {"lobby_created": _on_created, "lobby_match_list": _on_found, "lobby_joined": _on_joined, "join_requested": _on_invited}
	for sig: String in _links:
		s.connect(sig, _links[sig])

func ready_to_use() -> bool:
	return steam != null

func looks_like_code(t: String) -> bool:
	t = t.strip_edges().to_upper()
	if t.length() != CODE_LEN:
		return false
	for c in t:
		if not c in LETTERS:
			return false
	return true

func create() -> void:
	close()
	_want = "criar"
	_wait = 12.0
	steam.createLobby(2, Net.MAX_PLAYERS)   # 2 = pública: é o que permite achar pelo código

func find(text: String) -> void:
	close()
	code = text.strip_edges().to_upper()
	_want = "procurar"
	_wait = 12.0
	steam.addRequestLobbyListStringFilter("jogo", TAG, 0)
	steam.addRequestLobbyListStringFilter("codigo", code, 0)
	steam.addRequestLobbyListDistanceFilter(3)   # no mundo todo
	steam.requestLobbyList()

func enter(id: int) -> void:
	_want = "procurar"
	_wait = 12.0
	steam.joinLobby(id)

func close() -> void:
	_want = ""
	_wait = 0.0
	if steam != null and lobby != 0:
		steam.leaveLobby(lobby)
	lobby = 0
	code = ""

## "Entrar no jogo" na lista de amigos da Steam.
func _on_invited(id: int, _friend: int) -> void:
	Net.join_lobby(id)

func open_doors(yes: bool) -> void:
	if steam != null and lobby != 0 and multiplayer.is_server():
		steam.setLobbyJoinable(lobby, yes)

func _process(d: float) -> void:
	if steam != null:
		steam.run_callbacks()
	if _wait > 0.0:
		_wait -= d / maxf(Engine.time_scale, 0.01)
		if _wait <= 0.0:
			_fail("A Steam demorou demais para responder. Tente de novo.")

func _fail(why: String) -> void:
	close()
	failed.emit(why)

func _on_created(ok: int, id: int) -> void:
	if _want != "criar":
		if ok == 1:
			steam.leaveLobby(id)   # o jogador desistiu antes da resposta
		return
	if ok != 1:
		_fail("A Steam não conseguiu criar a sala (erro %d)." % ok)
		return
	_want = ""
	_wait = 0.0
	lobby = id
	code = ""
	for k in CODE_LEN:
		code += LETTERS[randi() % LETTERS.length()]
	steam.setLobbyData(id, "jogo", TAG)
	steam.setLobbyData(id, "codigo", code)
	steam.setLobbyData(id, "versao", str(Net.VERSION))
	hosted.emit(code)

func _on_found(list: Array) -> void:
	if _want != "procurar":
		return
	for id: int in list:
		if steam.getLobbyData(id, "codigo") != code:
			continue
		if steam.getLobbyData(id, "versao") != str(Net.VERSION):
			_fail("A sala é de outra versão do jogo. Atualizem os dois.")
			return
		_wait = 12.0
		steam.joinLobby(id)
		return
	_fail("Não achei a sala %s. Confira o código, ou a partida já começou." % code)

func _on_joined(id: int, _perm: int, _locked: bool, response: int) -> void:
	if _want != "procurar":
		return   # é o próprio anfitrião entrando na sala que criou
	if response != 1:
		_fail("A sala está cheia ou não aceita mais ninguém.")
		return
	_want = ""
	_wait = 0.0
	lobby = id
	joined.emit()

func _exit_tree() -> void:
	# Desligar na ordem: conexão, sala, Steam. Sem isso o programa quebra ao fechar.
	if multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	close()
	if steam != null:
		for sig: String in _links:   # sinal ainda ligado ao fechar derruba o programa
			steam.disconnect(sig, _links[sig])
		_links.clear()
		steam.steamShutdown()
		steam = null
