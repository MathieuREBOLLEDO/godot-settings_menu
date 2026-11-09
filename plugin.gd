@tool
extends EditorPlugin

## Active l'addon Settings Menu : déclare l'autoload Settings et le paramètre
## du projet settings_menu/config (SettingsConfig du jeu).
## Dans un jeu sans test runner (addons/test_runner), les tests de l'addon
## sont cachés à Godot (tests/.gdignore, ignoré par git) : sans lui, leur
## classe TestCase manque et l'éditeur affiche une erreur par fichier.

const AUTOLOAD_NAME: String = "Settings"
const AUTOLOAD_PATH: String = "res://addons/settings_menu/settings.gd"
const CONFIG_SETTING: String = "settings_menu/config"
const TESTS_IGNORE: String = "res://addons/settings_menu/tests/.gdignore"
const TEST_RUNNER: String = "res://addons/test_runner/test_case.gd"


func _enter_tree() -> void:
	if FileAccess.file_exists(TEST_RUNNER) or FileAccess.file_exists(TESTS_IGNORE):
		return
	var file: FileAccess = FileAccess.open(TESTS_IGNORE, FileAccess.WRITE)
	if file != null:
		file.close()
		get_editor_interface().get_resource_filesystem().scan()


func _enable_plugin() -> void:
	add_autoload_singleton(AUTOLOAD_NAME, AUTOLOAD_PATH)
	if not ProjectSettings.has_setting(CONFIG_SETTING):
		ProjectSettings.set_setting(CONFIG_SETTING, "")
	ProjectSettings.set_initial_value(CONFIG_SETTING, "")
	ProjectSettings.add_property_info({
		"name": CONFIG_SETTING,
		"type": TYPE_STRING,
		"hint": PROPERTY_HINT_FILE,
		"hint_string": "*.tres,*.res",
	})
	ProjectSettings.save()


func _disable_plugin() -> void:
	remove_autoload_singleton(AUTOLOAD_NAME)
