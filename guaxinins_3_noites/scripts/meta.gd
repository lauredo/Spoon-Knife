extends Node

## O que fica entre as partidas: tampinhas, melhorias da toca e o nome do jogador.

var path := "user://toca.cfg"
var caps := 0
var levels: Dictionary = {}
var player_name := "Guaxinim"
var best_day := 0
var cls := "paladino"
var skins: Dictionary = {}    # classe -> visual (ver Data.SKIN)
var map := "parque"           # último mapa escolhido ("" = sortear)
var wins := 0
var stage := 0                # quantos mapas já venceu: libera o seguinte
var vol_music := 0.7
var vol_sfx := 0.8
var look := 1                 # imagem no celular: 0 leve, 1 médio, 2 bonito
var auto_atk := OS.has_feature("mobile") or "--toque" in OS.get_cmdline_user_args()   # ataca sozinho quem chega perto: no celular já vem ligado
var lock := true              # trava de alvo disponível
var fps := 60                 # celular: 60 mais liso, 30 esquenta menos

func _ready() -> void:
	var forced := ""
	var forced_map := "-"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cls="):
			forced = a.trim_prefix("--cls=")
		if a.begins_with("--map="):
			forced_map = a.trim_prefix("--map=")
		if a.begins_with("--save="):  # testes nunca tocam no save de verdade
			path = "user://" + a.trim_prefix("--save=") + ".cfg"
	var c := ConfigFile.new()
	if c.load(path) == OK:
		caps = maxi(0, int(c.get_value("toca", "caps", 0)))
		player_name = str(c.get_value("toca", "name", "Guaxinim"))
		cls = str(c.get_value("toca", "cls", "paladino"))
		if not Data.CLASSES.has(cls):
			cls = "paladino"
		for id: String in Data.CLASS_IDS:
			skins[id] = Data.skin(c.get_value("visual", id, []))
		map = str(c.get_value("toca", "map", "parque"))
		if map != "" and not Data.MAPS.has(map):
			map = "parque"
		best_day = int(c.get_value("toca", "best_day", 0))
		wins = int(c.get_value("toca", "wins", 0))
		stage = clampi(int(c.get_value("toca", "stage", 0)), 0, Data.MAP_IDS.size())
		if not open_maps().has(map) and not (map == "" and stage > 0):
			map = open_maps()[-1]
		vol_music = clampf(float(c.get_value("som", "musica", 0.7)), 0.0, 1.0)
		vol_sfx = clampf(float(c.get_value("som", "efeitos", 0.8)), 0.0, 1.0)
		look = clampi(int(c.get_value("som", "imagem", 1)), 0, 2)
		fps = 30 if int(c.get_value("som", "quadros", 60)) == 30 else 60
		auto_atk = bool(c.get_value("controles", "ataque_auto", auto_atk))
		lock = bool(c.get_value("controles", "trava", true))
		for id: String in Data.META:
			levels[id] = clampi(int(c.get_value("ups", id, 0)), 0, int(Data.META[id]["max"]))
	if forced != "":
		cls = forced
	if forced_map != "-":
		map = forced_map if Data.MAPS.has(forced_map) else ""
	Net.map = map   # Net pode ter acordado antes deste save

func save() -> void:
	var c := ConfigFile.new()
	c.set_value("toca", "caps", caps)
	c.set_value("toca", "name", player_name)
	c.set_value("toca", "cls", cls)
	c.set_value("toca", "map", map)
	c.set_value("toca", "best_day", best_day)
	c.set_value("toca", "wins", wins)
	c.set_value("toca", "stage", stage)
	c.set_value("som", "musica", vol_music)
	c.set_value("som", "efeitos", vol_sfx)
	c.set_value("som", "imagem", look)
	c.set_value("som", "quadros", fps)
	c.set_value("controles", "ataque_auto", auto_atk)
	c.set_value("controles", "trava", lock)
	for id: String in skins:
		c.set_value("visual", id, skins[id])
	for id: String in levels:
		c.set_value("ups", id, levels[id])
	c.save(path)

func skin(id: String) -> Array:
	return Data.skin(skins.get(id, []))

## Os vencidos e o próximo da fila.
func open_maps() -> Array:
	return Data.MAP_IDS.slice(0, stage + 1)

## Venceu: devolve o mapa que acabou de liberar ("" se nenhum).
func beat(id: String) -> String:
	var at := Data.MAP_IDS.find(id)
	if at < stage:
		return ""
	stage = at + 1
	return Data.MAP_IDS[stage] if stage < Data.MAP_IDS.size() else ""

func buy(id: String) -> bool:
	var l := int(levels.get(id, 0))
	var cost := Data.meta_cost(id, l)
	if l >= int(Data.META[id]["max"]) or caps < cost:
		return false
	caps -= cost
	levels[id] = l + 1
	save()
	return true
