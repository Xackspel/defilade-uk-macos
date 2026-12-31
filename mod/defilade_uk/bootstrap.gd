extends Node
## Defilade UK Autoload entry point.
## - Loads Ukrainian dictionary (messages_uk.json + patterns_uk.json)
## - Registers a single custom Translation with Godot's TranslationServer
## - Attaches Cyrillic-safe fallback fonts (font_patch.gd)
## - Supports hotkeys: F7 = reload dictionary, F8 = toggle UK/EN live
## - Logs untranslated UI strings to user://defilade_uk/misses_uk.tsv

const _TRANSLATOR_SCRIPT := preload("translator.gd")
const _PATCHER_SCRIPT := preload("patcher.gd")
const _FONT_SCRIPT := preload("font_patch.gd")

const _LOCALE := "uk"

var _base_dir: String = ""
var _enabled: bool = true
var _log_missing: bool = true
var _hotkeys: bool = true
var _translator: Translation = null
var _released: bool = false
var _locale_pending: bool = false
var _miss_timer: float = 0.0
var _toast: Label = null
var _toast_timer: float = 0.0


func _resolve_base_dir() -> String:
	var sp: String = get_script().resource_path
	if sp != "":
		return sp.get_base_dir()
	return OS.get_executable_path().get_base_dir().path_join("../../../defilade_uk").simplify_path()


func _load_config() -> void:
	var cfg := ConfigFile.new()
	var cfg_path := _base_dir.path_join("config.cfg")
	if cfg.load(cfg_path) == OK:
		var raw_lang := String(cfg.get_value("defilade_uk", "lang", "uk")).strip_edges().to_lower()
		_enabled = not (raw_lang == "en" or raw_lang == "off" or raw_lang == "disabled")
		_log_missing = bool(cfg.get_value("defilade_uk", "log_missing", true))
		_hotkeys = bool(cfg.get_value("defilade_uk", "hotkeys", true))


func _init() -> void:
	_base_dir = _resolve_base_dir()
	_load_config()
	if OS.get_environment("DEFILADE_UK_MODE") == "dump":
		_enabled = true
		_log_missing = true
	if _enabled:
		var msg_path := _base_dir.path_join("messages_uk.json")
		_PATCHER_SCRIPT.ensure_and_mount(_LOCALE, msg_path)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not _enabled:
		set_process(false)
		set_process_input(false)
		return

	_FONT_SCRIPT.apply(_base_dir)
	RenderingServer.frame_pre_draw.connect(_FONT_SCRIPT.sync_fonts)

	_mount_translator()
	set_process(_log_missing or _hotkeys)
	set_process_input(_hotkeys)

	if OS.get_environment("DEFILADE_UK_MODE") == "dump":
		_run_dump_and_quit.call_deferred()


func _mount_translator() -> void:
	var tr: Translation = _TRANSLATOR_SCRIPT.new()
	tr.locale = _LOCALE
	tr.log_missing = _log_missing
	var msg_path := _base_dir.path_join("messages_uk.json")
	var pat_path := _base_dir.path_join("patterns_uk.json")
	if tr.load_bundle(msg_path, pat_path):
		if _translator != null:
			TranslationServer.remove_translation(_translator)
		_translator = tr
		TranslationServer.add_translation(_translator)
		TranslationServer.set_locale(_LOCALE)
		get_tree().root.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
		_queue_locale_check()


func _reload_dictionary() -> void:
	if _translator == null:
		return
	var msg_path := _base_dir.path_join("messages_uk.json")
	var pat_path := _base_dir.path_join("patterns_uk.json")
	if _translator.call("load_bundle", msg_path, pat_path):
		TranslationServer.set_locale("en")
		TranslationServer.set_locale(_LOCALE)
		_show_toast("Defilade UK: словник перезавантажено")


func _toggle_language() -> void:
	_enabled = not _enabled
	if _enabled:
		TranslationServer.set_locale(_LOCALE)
		_show_toast("Мова: Українська")
	else:
		TranslationServer.set_locale("en")
		_show_toast("Language: English")


func _show_toast(msg: String) -> void:
	if _toast == null or not is_instance_valid(_toast):
		var layer := CanvasLayer.new()
		layer.layer = 128
		get_tree().root.add_child(layer)
		_toast = Label.new()
		_toast.position = Vector2(20, 20)
		_toast.add_theme_font_size_override("font_size", 18)
		_toast.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
		_toast.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		_toast.add_theme_constant_override("shadow_offset_x", 1)
		_toast.add_theme_constant_override("shadow_offset_y", 1)
		_toast.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		layer.add_child(_toast)
	_toast.text = msg
	_toast.visible = true
	_toast_timer = 2.5


func _input(event: InputEvent) -> void:
	if not _hotkeys:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_F7:
			_reload_dictionary()
		elif k == KEY_F8:
			_toggle_language()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast != null and is_instance_valid(_toast):
			_toast.visible = false
	if _log_missing and _translator != null:
		_miss_timer += delta
		if _miss_timer >= 10.0:
			_miss_timer = 0.0
			_translator.call("flush_misses", "user://defilade_uk/misses_uk.tsv")


func _queue_locale_check() -> void:
	if _locale_pending or _released or not _enabled or _translator == null:
		return
	_locale_pending = true
	_restore_locale.call_deferred()


func _restore_locale() -> void:
	_locale_pending = false
	if _released or not _enabled or _translator == null:
		return
	const NATIVE := "res://scripts/ui/language.gd"
	if ResourceLoader.has_cached(NATIVE):
		var native := load(NATIVE)
		if native is Script:
			var current: Variant = native.get("current")
			if current is String and current != "en" and Callable(native, "use").is_valid():
				Callable(native, "use").call("en")
	if TranslationServer.get_locale() != _LOCALE:
		TranslationServer.set_locale(_LOCALE)


func _run_dump_and_quit() -> void:
	# Wait a few seconds so main menu finishes mounting and registering strings
	for i in 180:
		await get_tree().process_frame
	if _translator != null:
		_translator.call("flush_misses", "user://defilade_uk/misses_uk.tsv")
	print("[DefiladeUK] Dump complete -> user://defilade_uk/misses_uk.tsv")
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_queue_locale_check()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _log_missing and _translator != null:
			_translator.call("flush_misses", "user://defilade_uk/misses_uk.tsv")
	elif what == NOTIFICATION_PREDELETE:
		_release()


func _exit_tree() -> void:
	_release()


func _release() -> void:
	if _released:
		return
	_released = true
	if _translator != null:
		if _log_missing:
			_translator.call("flush_misses", "user://defilade_uk/misses_uk.tsv")
		TranslationServer.remove_translation(_translator)
		_translator = null
