extends Node
## Genera las maquetas de los 5 niveles de combate de la Tierra (necesita ventana):
##   godot --path . res://tests/art/combats_preview.tscn -- <carpeta_salida> --save-dir=user://test_saves
## Crea nivel_<n>.png y niveles_tierra.png (los 5 en fila).

const CombatPreview := preload("res://tests/art/combat_preview.gd")


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	var out: String = args[0] if args.size() > 0 else "user://"
	Game.set_process(false)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var shots: Array[Image] = []
	for n in range(1, 6):
		var node: Control = CombatPreview.new()
		node.level = n
		layer.add_child(node)
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(out.path_join("nivel_%d.png" % n))
		shots.append(img)
		node.queue_free()
		await get_tree().process_frame
	var w := 360
	var h := 640
	var gap := 20
	var sheet := Image.create(5 * w + 6 * gap, h + 2 * gap, false, shots[0].get_format())
	sheet.fill(Color("0e0c10"))
	for i in shots.size():
		var s: Image = shots[i].duplicate()
		s.resize(w, h, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(s, Rect2i(0, 0, w, h), Vector2i(gap + i * (w + gap), gap))
	sheet.save_png(out.path_join("niveles_tierra.png"))
	print("Maquetas en: ", out)
	get_tree().quit()
