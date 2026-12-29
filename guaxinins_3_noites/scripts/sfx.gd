extends Node

## Sons curtos. Nomes com várias gravações (sword_1, sword_2...) alternam sozinhos, e há um
## intervalo mínimo por som: 40 golpes no mesmo instante não viram uma parede de ruído.

var _streams: Dictionary = {}   # nome -> [gravações]
var _pool: Array[AudioStreamPlayer] = []
var _last: Dictionary = {}
var _pick: Dictionary = {}
var _next := 0
var _turn := 0

func _enter_tree() -> void:
	for b: String in ["Musica", "Efeitos"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.8
	AudioServer.add_bus_effect(0, lim)

func _ready() -> void:
	for f in ResourceLoader.list_directory("res://audio"):
		var n := f.get_basename()
		if n in Music.TRACKS:
			continue
		var parts := n.rsplit("_", true, 1)
		var key := parts[0] if parts.size() == 2 and parts[1].is_valid_int() else n
		if not _streams.has(key):
			_streams[key] = []
		_streams[key].append(load("res://audio/" + f))
	for k in 20:
		var p := AudioStreamPlayer.new()
		p.bus = "Efeitos"
		add_child(p)
		_pool.append(p)
	volume()

func volume() -> void:
	for b: Array in [["Musica", Meta.vol_music], ["Efeitos", Meta.vol_sfx]]:
		var i := AudioServer.get_bus_index(b[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(b[1], 0.0001)))
		AudioServer.set_bus_mute(i, b[1] < 0.01)

## Devolve o tocador e a vez dele, para quem quiser calar o som antes do fim (hush).
func play(n: String, db := 0.0, pitch := 1.0, gap_ms := 50) -> Array:
	if not _streams.has(n):
		push_warning("som inexistente: " + n)
		return []
	var now := Time.get_ticks_msec()
	if now - int(_last.get(n, -9999)) < gap_ms:
		return []
	_last[n] = now
	var takes: Array = _streams[n]
	var k := int(_pick.get(n, 0))
	if takes.size() > 1:   # nunca a mesma gravação duas vezes seguidas
		k = (k + randi_range(1, takes.size() - 1)) % takes.size()
	_pick[n] = k
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	_turn += 1
	p.set_meta("turn", _turn)
	p.stream = takes[k]
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.play()
	return [p, _turn]

func hush(who: Variant) -> void:
	if who is Array and who.size() == 2 and who[0].playing and who[0].get_meta("turn") == who[1]:
		var tw := create_tween()
		tw.tween_property(who[0], "volume_db", -50.0, 0.15)
