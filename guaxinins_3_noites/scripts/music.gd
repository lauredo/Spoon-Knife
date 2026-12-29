extends Node

## Trilha. Dia e noite têm uma música calma e uma de briga: a de briga entra quando ela firma
## e sai uns segundos depois. Quem sai fica em pausa e volta de onde parou, para a introdução não
## se repetir a cada briga. Créditos dos autores em CREDITOS.txt.

const TRACKS := ["menu", "dia", "noite", "alfa", "dia_luta", "noite_luta"]
const GAIN := {"menu": 2.0, "dia": 2.0, "dia_luta": 1.5}   # gravadas mais baixas que as outras
const FADE := 1.8
const ENTER := 0.7   # segundos de briga até a música de briga entrar
const LEAVE := 8.0   # segundos de sossego até ela sair

var _players: Dictionary = {}   # faixa -> {p, v}
var _now := ""
var _heat := 0.0
var _hold := 0.0
var _duck := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for t: String in TRACKS:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://audio/%s.res" % t)
		p.bus = "Musica"
		p.volume_db = -60.0
		add_child(p)
		_players[t] = {"p": p, "v": 0.0}

func play(track: String) -> void:
	if track == _now:
		return
	_now = track
	if track == "":
		return
	var p: AudioStreamPlayer = _players[track]["p"]
	if p.stream_paused:
		p.stream_paused = false
	elif not p.playing:
		p.play()

## Chamada a cada quadro. duck: abaixa enquanto se escolhe carta.
func mood(track: String, fighting: bool, duck: bool) -> void:
	var d := get_process_delta_time() / maxf(Engine.time_scale, 0.01)
	_heat = _heat + d if fighting else 0.0
	_hold = LEAVE if _heat >= ENTER else _hold - d
	_duck = move_toward(_duck, 1.0 if duck else 0.0, d * 3.0)
	play(track + "_luta" if _hold > 0.0 and _players.has(track + "_luta") else track)

func _process(d: float) -> void:
	d /= maxf(Engine.time_scale, 0.01)
	for t: String in _players:
		var q: Dictionary = _players[t]
		var p: AudioStreamPlayer = q["p"]
		q["v"] = move_toward(q["v"], 1.0 if t == _now else 0.0, d / FADE)
		if q["v"] <= 0.0:
			# na partida, dia e noite só pausam; no menu e no fim, tudo volta ao começo
			if _now in ["", "menu"] or t in ["menu", "alfa"]:
				p.stream_paused = false
				p.stop()
			elif p.playing:
				p.stream_paused = true
			continue
		p.volume_db = linear_to_db(sin(float(q["v"]) * PI * 0.5) + 0.0001) - 4.0 + float(GAIN.get(t, 0.0)) - 7.0 * _duck
