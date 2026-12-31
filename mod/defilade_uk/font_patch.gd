extends RefCounted
## Cyrillic-safe font patcher for Defilade UK on macOS.
## Uses mod/defilade_uk/fonts/custom.ttf if present, otherwise builds a clean
## SystemFont fallback with full Ukrainian Cyrillic coverage (І, Ї, Є, Ґ).
## Attaches fallbacks to Inter.woff2, ThemeDB.fallback_font, MenuStyle._fonts,
## and the FPV drone OSD font so text never renders as boxes.

const _INTER := "res://Assets/UI/fonts/Inter.woff2"
const _MENU_STYLE := "res://scripts/ui/menu_style.gd"
const _FPV := "res://scripts/weapons/fpv_pilot.gd"
const _WGHT := 2003265652 # OpenType 'wght' tag as int

static var _keep: Array[Font] = []
static var _custom_font: FontFile = null
static var _sys_fonts: Dictionary = {} # weight -> SystemFont / FontVariation
static var _menu_style: Script = null
static var _fpv: Script = null
static var _seen_menu_fonts := -1
static var _fallback_active := false


static func apply(base_dir: String) -> void:
	var custom_path := base_dir.path_join("fonts/custom.ttf")
	if FileAccess.file_exists(custom_path):
		var data := FileAccess.get_file_as_bytes(custom_path)
		if not data.is_empty():
			var ff := FontFile.new()
			ff.data = data
			_custom_font = ff
			print("[DefiladeUK] Loaded custom font: ", custom_path)
		else:
			push_warning("[DefiladeUK] Failed to read custom font: " + custom_path)

	if ResourceLoader.exists(_MENU_STYLE):
		_menu_style = load(_MENU_STYLE)
	if ResourceLoader.exists(_FPV):
		_fpv = load(_FPV)

	var inter_res: Resource = load(_INTER) if ResourceLoader.exists(_INTER) else null
	if inter_res is FontFile:
		var inter_font: FontFile = inter_res
		var needs_fallback := _custom_font != null or _missing_uk_glyphs(inter_font)
		if needs_fallback:
			_fallback_active = true
			var fb := _fallback_for(450)
			_prepend_fallback(inter_font, fb)
			_keep = [inter_font]
	else:
		_fallback_active = true

	var theme_fb := ThemeDB.fallback_font
	if theme_fb is FontFile and (_custom_font != null or _fallback_active or _missing_uk_glyphs(theme_fb)):
		_fallback_active = true
		_prepend_fallback(theme_fb as FontFile, _fallback_for((theme_fb as FontFile).font_weight))


static func _missing_uk_glyphs(font: Font) -> bool:
	# Check core Ukrainian-specific Cyrillic letters (uppercase & lowercase)
	for ch in ["І", "і", "Ї", "ї", "Є", "є", "Ґ", "ґ", "Ж", "Щ"]:
		if not font.has_char(ch.unicode_at(0)):
			return true
	return false


static func _prepend_fallback(target: FontFile, fb: Font) -> void:
	var next_fb: Array[Font] = [fb]
	for existing in target.fallbacks:
		if existing != null and existing != fb:
			next_fb.append(existing)
	target.fallbacks = next_fb


static func _fallback_for(latin_weight: int) -> Font:
	var w := 700 if latin_weight > 500 else 400
	if _sys_fonts.has(w):
		return _sys_fonts[w]
	if _custom_font != null:
		var v := FontVariation.new()
		v.base_font = _custom_font
		v.variation_opentype = { _WGHT: w }
		_sys_fonts[w] = v
		return v
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Helvetica Neue", "SF Pro Text", "Arial", "DejaVu Sans"])
	sf.font_weight = w
	_sys_fonts[w] = sf
	return sf


## Called before each frame to attach Cyrillic fallback to dynamically created UI fonts.
static func sync_fonts() -> void:
	if not _fallback_active:
		return
	if _fpv != null:
		var pilot: Variant = _fpv.get("current")
		if is_instance_valid(pilot):
			var osd: Variant = (pilot as Object).get("_font")
			if osd is FontVariation and (osd as FontVariation).fallbacks.is_empty():
				var base := (osd as FontVariation).base_font
				var weight := (base as SystemFont).font_weight if base is SystemFont else 400
				var fb: Font = _fallback_for(weight)
				if fb is FontVariation:
					var dup := (fb as FontVariation).duplicate() as FontVariation
					dup.spacing_glyph = (osd as FontVariation).spacing_glyph
					(osd as FontVariation).fallbacks = [dup]
				else:
					(osd as FontVariation).fallbacks = [fb]
	if _menu_style == null:
		return
	var fonts: Variant = _menu_style.get("_fonts")
	if not (fonts is Dictionary) or (fonts as Dictionary).size() == _seen_menu_fonts:
		return
	_seen_menu_fonts = (fonts as Dictionary).size()
	for v in (fonts as Dictionary).values():
		if v is FontVariation and (v as FontVariation).fallbacks.is_empty():
			var w := int((v as FontVariation).variation_opentype.get(_WGHT, 400))
			(v as FontVariation).fallbacks = [_fallback_for(w)]
