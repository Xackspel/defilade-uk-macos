extends Translation
## Custom Translation subclass for Defilade UK.
## Lookup order:
##   1. Exact context match ("ctx\u0004msgid")
##   2. Exact default match ("msgid")
##   3. Case-insensitive match (preserves ALL CAPS when source is uppercase)
##   4. Regex pattern match (patterns_uk.json with $1..$9 group substitution)
##   5. Missing-string logger (when log_missing is enabled)

const MAX_CACHE := 8192
const MAX_MISSES := 8192

var exact_default: Dictionary = {}   # msgid -> msgstr
var exact_ctx: Dictionary = {}       # "ctx\u0004msgid" -> msgstr
var lower_default: Dictionary = {}   # msgid.to_lower() -> msgstr
var patterns: Array = []             # [{regex, replace, prefix, contains}]
var log_missing: bool = false
var calls := 0
var hits := 0

var _cache: Dictionary = {}          # StringName ctx -> {StringName msg -> StringName res}
var _cache_size := 0
var _misses: Dictionary = {}         # "ctx\tmsgid" -> count
var _skip_rx: RegEx = null
var _cyr_rx: RegEx = null
var _ascii_word_rx: RegEx = null


func _init() -> void:
	_skip_rx = RegEx.new()
	# Skip pure numbers, punctuation, times, versions, FPS counters
	_skip_rx.compile("^([0-9\\s.,:/%+\\-*#()\\[\\]|]+|v[0-9]+\\.[0-9]+.*|.*\\bFPS\\b.*|https?://.*)$")
	_cyr_rx = RegEx.new()
	_cyr_rx.compile("[\\x{0400}-\\x{04FF}]")
	_ascii_word_rx = RegEx.new()
	_ascii_word_rx.compile("[A-Za-z]{2,}")


func load_bundle(messages_path: String, patterns_path: String) -> bool:
	exact_default.clear()
	exact_ctx.clear()
	lower_default.clear()
	patterns.clear()
	_cache.clear()
	_cache_size = 0
	_misses.clear()

	if not FileAccess.file_exists(messages_path):
		push_warning("[DefiladeUK] Messages file not found: " + messages_path)
		return false

	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(messages_path))
	if not (parsed is Dictionary):
		push_warning("[DefiladeUK] Invalid JSON in: " + messages_path)
		return false

	var ui_dict: Variant = parsed.get("ui", parsed)
	if ui_dict is Dictionary:
		for k in ui_dict:
			var v := String(ui_dict[k])
			if v == "":
				continue
			var ks := String(k)
			if ks.contains("\u0004"):
				exact_ctx[ks] = v
			else:
				exact_default[ks] = v
				var lk := ks.to_lower()
				if not lower_default.has(lk):
					lower_default[lk] = v

	if FileAccess.file_exists(patterns_path):
		var p_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(patterns_path))
		if p_parsed is Array:
			for item in p_parsed:
				if not (item is Dictionary):
					continue
				var rx_src := String(item.get("regex", ""))
				var repl := String(item.get("replace", ""))
				if rx_src == "" or repl == "":
					continue
				var rx := RegEx.new()
				if rx.compile(rx_src) != OK:
					push_warning("[DefiladeUK] Skipping invalid regex pattern: " + rx_src)
					continue
				patterns.append({
					"regex": rx,
					"replace": repl,
					"prefix": String(item.get("prefix", "")),
					"contains": String(item.get("contains", "")),
				})

	print("[DefiladeUK] Loaded %d exact strings, %d ctx strings, %d patterns" % [
		exact_default.size(), exact_ctx.size(), patterns.size()
	])
	return true


func _get_message(src_message: StringName, context: StringName) -> StringName:
	calls += 1
	if src_message == &"":
		return &""

	var bucket: Variant = _cache.get(context)
	if bucket is Dictionary:
		var cached: Variant = (bucket as Dictionary).get(src_message)
		if cached != null:
			if cached != &"":
				hits += 1
			return cached as StringName

	var raw := String(src_message)
	var ctx := String(context)
	if ctx.ends_with("#w"):
		ctx = ctx.substr(0, ctx.length() - 2)
	var resolved := _resolve(raw, ctx)
	var result := StringName(resolved) if resolved != "" else &""

	if _cache_size >= MAX_CACHE:
		_cache.clear()
		_cache_size = 0
	if not (bucket is Dictionary):
		bucket = {}
		_cache[context] = bucket
	(bucket as Dictionary)[src_message] = result
	_cache_size += 1

	if resolved != "":
		hits += 1
	elif log_missing:
		_record_miss(raw, ctx)
	return result


func _get_plural_message(src_message: StringName, _src_plural_message: StringName, _n: int, context: StringName) -> StringName:
	return _get_message(src_message, context)


func _resolve(raw: String, ctx: String) -> String:
	# 1. Exact context lookup
	if ctx != "":
		var ck := ctx + "\u0004" + raw
		if exact_ctx.has(ck):
			return String(exact_ctx[ck])

	# 2. Exact lookup
	if exact_default.has(raw):
		return String(exact_default[raw])

	var trimmed := raw.strip_edges()
	if trimmed != raw and exact_default.has(trimmed):
		var lead := raw.substr(0, raw.find(trimmed))
		var trail := raw.substr(raw.find(trimmed) + trimmed.length())
		return lead + String(exact_default[trimmed]) + trail

	# 3. Case-insensitive lookup (preserve ALL CAPS if source is uppercase)
	var lower := trimmed.to_lower()
	if lower != "" and lower_default.has(lower):
		var tr := String(lower_default[lower])
		var out := tr.to_upper() if _is_all_caps(trimmed) else tr
		if trimmed != raw:
			var lead := raw.substr(0, raw.find(trimmed))
			var trail := raw.substr(raw.find(trimmed) + trimmed.length())
			return lead + out + trail
		return out

	# 4. Regex patterns
	for pat in patterns:
		var prefix: String = pat["prefix"]
		if prefix != "" and not raw.begins_with(prefix):
			continue
		var needle: String = pat["contains"]
		if needle != "" and not raw.contains(needle):
			continue
		var rx: RegEx = pat["regex"]
		var m := rx.search(raw)
		if m != null:
			return _apply_pattern(raw, m, String(pat["replace"]))

	return ""


func _is_all_caps(s: String) -> bool:
	var has_alpha := false
	for i in s.length():
		var c := s[i]
		var u := c.to_upper()
		var l := c.to_lower()
		if u != l:
			has_alpha = true
			if c != u:
				return false
	return has_alpha


func _apply_pattern(raw: String, m: RegExMatch, repl: String) -> String:
	var out := repl
	var group_count := m.get_group_count()
	for i in range(group_count, 0, -1):
		var val := m.get_string(i)
		out = out.replace("$t%d" % i, _translate_token(val))
		out = out.replace("$%d" % i, val)
	return raw.substr(0, m.get_start()) + out + raw.substr(m.get_end())


func _translate_token(token: String) -> String:
	if exact_default.has(token):
		return String(exact_default[token])
	var lt := token.to_lower()
	if lower_default.has(lt):
		var tr := String(lower_default[lt])
		return tr.to_upper() if _is_all_caps(token) else tr
	return token


func _record_miss(raw: String, ctx: String) -> void:
	if _misses.size() >= MAX_MISSES:
		return
	var t := raw.strip_edges()
	if t.length() < 2:
		return
	if _skip_rx.search(t) != null:
		return
	if _cyr_rx.search(t) != null:
		return
	if _ascii_word_rx.search(t) == null:
		return
	var key := ctx + "\t" + t.replace("\n", "\\n").replace("\r", "\\r").replace("\t", " ")
	_misses[key] = int(_misses.get(key, 0)) + 1


func flush_misses(path: String) -> void:
	if _misses.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	var rows: Array = []
	for k in _misses:
		rows.append([int(_misses[k]), String(k)])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	f.store_line("count\tctx\ttext")
	for row in rows:
		f.store_line("%d\t%s" % [row[0], row[1]])
	f.close()
