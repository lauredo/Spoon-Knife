extends Node

## Trilha. Dia e noite têm uma segunda camada (percussão e metais) no mesmo compasso, que sobe
## quando a briga começa e desce uns segundos depois. Trocar de música é sempre um cruzamento.

const TRACKS := ["menu", "dia", "noite", "alfa", "dia_luta", "noite_luta"]
const FADE := 1.6

var _players: Dictionary = {}   # faixa -> {p, s (camadas), v}
var _now := ""
var _fight := 0.0
var _hold := 0.0
var _duck := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for t: String in ["menu", "dia", "noite", "alfa"]:
		var s := AudioStreamSynchronized.new()
		var two := ResourceLoader.exists("res://audio/%s_luta.res" % t)
		s.stream_count = 2 if two else 1
		s.set_sync_stream(0, load("res://audio/%s.res" % t))
		if two:
			s.set_sync_stream(1, load("res://audio/%s_luta.res" % t))
			s.set_sync_stream_volume(1, -60.0)
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.bus = "Musica"
		p.volume_db = -60.0
		add_child(p)
		_players[t] = {"p": p, "s": s, "v": 0.0}

func play(track: String) -> void:
	if track == _now:
		return
	_now = track
	if track != "" and not _players[track]["p"].playing:
		_players[track]["p"].play()

## Chamada a cada quadro na partida. duck: abaixa enquanto se escolhe carta.
func mood(track: String, fighting: bool, duck: bool) -> void:
	play(track)
	_hold = 3.5 if fighting else _hold
	_duck = 1.0 if duck else 0.0

func _process(d: float) -> void:
	d /= maxf(Engine.time_scale, 0.01)
	_hold -= d
	_fight = move_toward(_fight, 1.0 if _hold > 0.0 else 0.0, d * (1.4 if _hold > 0.0 else 0.45))
	for t: String in _players:
		var q: Dictionary = _players[t]
		q["v"] = move_toward(q["v"], 1.0 if t == _now else 0.0, d / FADE)
		var p: AudioStreamPlayer = q["p"]
		if q["v"] <= 0.0:
			if p.playing:
				p.stop()
			continue
		p.volume_db = linear_to_db(sin(float(q["v"]) * PI * 0.5) + 0.0001) - 5.0 - lerpf(0.0, 7.0, _duck)
		if q["s"].stream_count == 2:
			q["s"].set_sync_stream_volume(1, linear_to_db(_fight * 0.75 + 0.0001))
