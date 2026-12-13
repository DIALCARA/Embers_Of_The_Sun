extends Node
## Genera la maqueta vectorial de cada planeta (necesita ventana, no headless):
##   godot --path . res://tests/art/planets_preview.tscn -- <carpeta_salida> [id_planeta] --save-dir=user://test_saves
## Crea planeta_<id>.png por planeta y planetas.png (todos en una hoja 3x3).

const PlanetPreview := preload("res://tests/art/planet_preview.gd")


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	var out: String = args[0] if args.size() > 0 else "user://"
	var only: String = args[1] if args.size() > 1 else ""
	Game.set_process(false)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var shots: Array[Image] = []
	for p in PlanetPreview.PLANETS:
		if only != "" and p.id != only:
			continue
		var node: Control = PlanetPreview.new()
		node.planet = p
		layer.add_child(node)
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(out.path_join("planeta_%s.png" % p.id))
		shots.append(img)
		node.queue_free()
		await get_tree().process_frame
	if shots.size() > 1:
		var w := 360
		var h := 640
		var gap := 24
		var cols := 3
		var rows := ceili(shots.size() / float(cols))
		var sheet := Image.create(cols * w + (cols + 1) * gap, rows * h + (rows + 1) * gap, false, shots[0].get_format())
		sheet.fill(Color("0e0c10"))
		for i in shots.size():
			var s: Image = shots[i].duplicate()
			s.resize(w, h, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(s, Rect2i(0, 0, w, h), Vector2i(gap + (i % cols) * (w + gap), gap + (i / cols) * (h + gap)))
		sheet.save_png(out.path_join("planetas.png"))
	print("Maquetas en: ", out)
	get_tree().quit()
