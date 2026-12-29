extends SceneTree
## Converte uma pasta de WAV em recursos comprimidos (QOA, 1/5 do tamanho) dentro de audio/.
## Uso: godot --headless --path . -s res://tools/import_audio.gd -- pasta_wav
## Músicas têm introdução e depois repetem entre as duas amostras (achadas comparando a gravação com ela mesma).
const LOOPS := {
	"menu": [2198746, 5118488], "dia": [189383, 5632584], "dia_luta": [964329, 4668711],
	"noite": [657403, 4029327], "noite_luta": [1935598, 6773999], "alfa": [174728, 6525128],
}

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".wav"):
			continue
		var n := f.get_basename()
		var s := AudioStreamWAV.load_from_file(dir.path_join(f), {"compress/mode": 2, "edit/trim": false, "edit/normalize": false})
		if n in LOOPS:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = LOOPS[n][0]
			s.loop_end = LOOPS[n][1]
		var err := ResourceSaver.save(s, "res://audio/%s.res" % n)
		if err != OK:
			print(n, " erro=", err)
	quit()
