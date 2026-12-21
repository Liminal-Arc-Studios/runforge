@tool
extends EditorPlugin
## Registers the RunManager autoload when the plugin is enabled.

const AUTOLOAD_NAME := "RunManager"
const AUTOLOAD_PATH := "res://addons/runforge/runtime/run_manager.gd"


func _enable_plugin() -> void:
	add_autoload_singleton(AUTOLOAD_NAME, AUTOLOAD_PATH)


func _disable_plugin() -> void:
	remove_autoload_singleton(AUTOLOAD_NAME)
