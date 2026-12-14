@tool
extends EditorPlugin
## Incluye el plugin de Android (bin/dialcara-services.aar) y sus dependencias al exportar con Gradle.
## Para recompilar el .aar: plugins/android -> gradlew assembleRelease

var _export: AndroidExport


func _enter_tree() -> void:
	_export = AndroidExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class AndroidExport extends EditorExportPlugin:
	## Las mismas que plugins/android/build.gradle (ext.deps)
	const DEPENDENCIES := [
		"androidx.core:core:1.13.1",
		"androidx.credentials:credentials:1.3.0",
		"androidx.credentials:credentials-play-services-auth:1.3.0",
		"com.google.android.libraries.identity.googleid:googleid:1.1.1",
		"com.google.firebase:firebase-messaging:24.1.0",
		"com.android.billingclient:billing:8.0.0",
		"com.google.android.gms:play-services-ads:24.4.0",
		"com.google.android.ump:user-messaging-platform:3.2.0",
	]

	func _get_name() -> String:
		return "DialcaraServices"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["dialcara_services/bin/dialcara-services.aar"])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(DEPENDENCIES)
