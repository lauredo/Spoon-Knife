extends SceneTree
# args: lista.txt (origem|destino). Decodifica para float32 estereo 44.1k
func _initialize() -> void:
	var rate := AudioServer.get_mix_rate()
	for l in FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]).split("\n", false):
		var p := l.strip_edges().split("|")
		var s: AudioStream
		match p[0].get_extension().to_lower():
			"ogg": s = AudioStreamOggVorbis.load_from_file(p[0])
			"mp3": s = AudioStreamMP3.load_from_file(p[0])
			"wav": s = AudioStreamWAV.load_from_file(p[0])
			"res": s = ResourceLoader.load(p[0])
		if s == null:
			print("ERRO ", p[0]); continue
		if s is AudioStreamWAV: s.loop_mode = 0
		var pb := s.instantiate_playback()
		pb.start(0.0)
		var n := int((s.get_length() + 0.02) * rate)
		var f := FileAccess.open(p[1], FileAccess.WRITE)
		while n > 0:
			var k := mini(n, 65536)
			f.store_buffer(pb.mix_audio(1.0, k).to_byte_array())
			n -= k
	print("rate ", rate)
	quit()
