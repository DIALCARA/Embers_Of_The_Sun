extends Node
## Genera las maquetas de arte (necesita ventana, no headless):
##   godot --path . res://tests/art/art_preview.tscn -- <carpeta_salida> --save-dir=user://test_saves
## Crea pixel.png, vector.png y comparacion.png (las dos lado a lado).

const PixelPreview := preload("res://tests/art/pixel_preview.gd")
const VectorPreview := preload("res://tests/art/vector_preview.gd")


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	var out: String = args[0] if args.size() > 0 else "user://"
	Game.set_process(false)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var shots: Array[Image] = []
	for script in [PixelPreview, VectorPreview]:
		var node: Control = script.new()
		layer.add_child(node)
		for i in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		shots.append(get_viewport().get_texture().get_image())
		node.queue_free()
		await get_tree().process_frame
	shots[0].save_png(out.path_join("pixel.png"))
	shots[1].save_png(out.path_join("vector.png"))
	var gap := 40
	var w := shots[0].get_width()
	var h := shots[0].get_height()
	var both := Image.create(w * 2 + gap * 3, h + gap * 2, false, shots[0].get_format())
	both.fill(Color("0e0c10"))
	both.blit_rect(shots[0], Rect2i(0, 0, w, h), Vector2i(gap, gap))
	both.blit_rect(shots[1], Rect2i(0, 0, w, h), Vector2i(w + gap * 2, gap))
	both.save_png(out.path_join("comparacion.png"))
	print("Maquetas en: ", out)
	get_tree().quit()
