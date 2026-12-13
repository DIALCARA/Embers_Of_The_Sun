class_name TestUtil
extends RefCounted
## Utilidades para las pruebas.


static func clear_dir(dir: String) -> void:
	Selene.force = 0  # las pruebas no dependen de la luna de hoy (las de Selene la fuerzan)
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	# El taller (de la cuenta) se cargó al arrancar, antes de limpiar: sin esto, una prueba
	# anterior le dejaría niveles de cuadrilla o Hundidos liberados que cambian la producción.
	var workshop: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Workshop")
	if workshop:
		workshop.load_state()
