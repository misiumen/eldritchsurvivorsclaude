extends Node
# Przepływ gry: menu -> akta badacza -> wyprawa (awans, pauza) -> raport. Ekrany, przejścia, profil.

const Data = preload("res://data.gd")
const Game = preload("res://game.gd")
const Hud = preload("res://hud.gd")
const PROFILE := "user://profil.json"

var game: Node3D
var holder: Node
var ui: Control
var screen: Control
var hud: Control
var fx_rect: ColorRect
var fade: ColorRect
var serif: Font
var serif_b: Font
var mono: Font
var grain: NoiseTexture2D
var page: AudioStreamPlayer
var state := ""
var busy := false
var blur := 0.0
var blur_to := 0.0
var args := {}
var profile := {"wyprawy": 0, "wiedza": 0, "rekord": 0.0}
var _lvl_shot := false
var _frames := 0
var _time := 0.0
var _worst := 0.0
var _max_foes := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_inputs()
	_buses()
	var wght := TextServerManager.get_primary_interface().name_to_tag("wght")
	var base: Font = load("res://assets/fonts/EBGaramond.ttf")
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {wght: 500}
	serif = fv
	var fb := FontVariation.new()
	fb.base_font = base
	fb.variation_opentype = {wght: 750}
	serif_b = fb
	mono = load("res://assets/fonts/CourierPrime-Regular.ttf")
	grain = NoiseTexture2D.new()
	grain.width = 256
	grain.height = 256
	grain.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.035
	fn.fractal_octaves = 4
	grain.noise = fn
	holder = Node.new()
	holder.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(holder)
	var l1 := CanvasLayer.new()
	l1.layer = 1
	add_child(l1)
	fx_rect = ColorRect.new()
	fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://screen.gdshader")
	fx_rect.material = sm
	l1.add_child(fx_rect)
	var l2 := CanvasLayer.new()
	l2.layer = 2
	add_child(l2)
	ui = _full()
	l2.add_child(ui)
	hud = Hud.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.serif = serif
	hud.mono = mono
	hud.grain = grain
	ui.add_child(hud)
	var l3 := CanvasLayer.new()
	l3.layer = 10
	add_child(l3)
	fade = ColorRect.new()
	fade.color = Color(0.02, 0.016, 0.014, 1.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l3.add_child(fade)
	page = AudioStreamPlayer.new()
	page.volume_db = -12.0
	add_child(page)
	if FileAccess.file_exists(PROFILE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PROFILE))
		if d is Dictionary:
			profile.merge(d, true)
	_menu()
	_tween().tween_property(fade, "color:a", 0.0, 1.2)
	if args.has("shots"):
		_shots()


func _inputs() -> void:
	var keys := {"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "roll": [KEY_SPACE, KEY_SHIFT], "pause": [KEY_ESCAPE, KEY_P]}
	var axes := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0]}
	var btns := {"left": [JOY_BUTTON_DPAD_LEFT], "right": [JOY_BUTTON_DPAD_RIGHT], "up": [JOY_BUTTON_DPAD_UP], "down": [JOY_BUTTON_DPAD_DOWN], "roll": [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER], "pause": [JOY_BUTTON_START]}
	for a in keys:
		InputMap.add_action(a, 0.25)
		for k in keys[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		for b in btns[a]:
			var e := InputEventJoypadButton.new()
			e.button_index = b
			InputMap.action_add_event(a, e)
		if axes.has(a):
			var e := InputEventJoypadMotion.new()
			e.axis = axes[a][0]
			e.axis_value = axes[a][1]
			InputMap.action_add_event(a, e)


func _buses() -> void:
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(0, lp)
	for n in ["SFX", "Amb"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, n)
		AudioServer.set_bus_send(i, "Master")
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.55
	rv.damping = 0.7
	rv.wet = 0.13
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), rv)


func _process(dt: float) -> void:
	blur = move_toward(blur, blur_to, dt * 4.0)
	var m: ShaderMaterial = fx_rect.material
	m.set_shader_parameter("blur", blur)
	var h := 0.0
	if state == "run" and is_instance_valid(game):
		h = game.hurt_fx
		if game.hp < 30.0:
			h = maxf(h, 0.35 + 0.15 * sin(Time.get_ticks_msec() * 0.006))
		_frames += 1
		_time += dt
		_worst = maxf(_worst, dt)
		_max_foes = maxi(_max_foes, game.foes.size())
	m.set_shader_parameter("hurt", h)


func _unhandled_input(e: InputEvent) -> void:
	if busy:
		return
	if e.is_action_pressed("pause"):
		match state:
			"run": _pause()
			"pause": _resume()
			"akta": _go(_menu)


# --- narzędzia UI -----------------------------------------------------------

func _full() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _tween() -> Tween:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	return tw


func _wait(s: float) -> Signal:
	return get_tree().create_timer(s, true, false, true).timeout


func _flip() -> void:
	page.stream = load("res://assets/audio/page%d.ogg" % randi_range(1, 10))
	page.pitch_scale = randf_range(0.9, 1.15)
	page.play()


func _set_screen(c: Control) -> void:
	if is_instance_valid(screen):
		screen.queue_free()
	screen = c
	if c != null:
		ui.add_child(c)


func _go(fn: Callable) -> void:
	if busy:
		return
	busy = true
	var tw := _tween()
	tw.tween_property(fade, "color:a", 1.0, 0.35)
	await tw.finished
	fn.call()
	await get_tree().process_frame
	await get_tree().process_frame
	tw = _tween()
	tw.tween_property(fade, "color:a", 0.0, 0.6)
	busy = false


func _label(txt: String, f: Font, px: int, col: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _btn(txt: String, fn: Callable, px := 40, col := Data.PAPER) -> Button:
	var b := Button.new()
	b.text = txt
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", serif)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_color_override("font_color", Color(col, 0.62))
	b.add_theme_color_override("font_focus_color", col)
	b.add_theme_color_override("font_hover_color", col)
	b.add_theme_color_override("font_pressed_color", Data.BRASS)
	b.add_theme_color_override("font_disabled_color", Color(col, 0.28))
	var idle := StyleBoxEmpty.new()
	idle.content_margin_left = 26
	idle.content_margin_top = 4
	idle.content_margin_bottom = 4
	var foc := StyleBoxFlat.new()
	foc.bg_color = Color(col, 0.07)
	foc.border_color = Data.BRASS
	foc.border_width_left = 5
	foc.content_margin_left = 26
	foc.content_margin_top = 4
	foc.content_margin_bottom = 4
	for s in ["normal", "pressed", "disabled"]:
		b.add_theme_stylebox_override(s, idle)
	for s in ["hover", "focus"]:
		b.add_theme_stylebox_override(s, foc)
	b.pressed.connect(fn)
	b.focus_entered.connect(_flip)
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			b.grab_focus())
	return b


func _card(w: float, h: float) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(w, h)
	p.pivot_offset = Vector2(w, h) / 2.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Data.PAPER
	sb.border_color = Data.SEPIA
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 22
	sb.shadow_offset = Vector2(6, 12)
	p.add_theme_stylebox_override("panel", sb)
	var g := TextureRect.new()
	g.texture = grain
	g.stretch_mode = TextureRect.STRETCH_TILE
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.modulate = Color(0.35, 0.28, 0.2, 0.24)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(g)
	return p


func _card_body(p: Panel, margin := 34) -> VBoxContainer:
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + side, margin)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_child(v)
	p.add_child(mc)
	return v


# Niewidzialny przycisk na całej karcie: fokus unosi kartę, wybór ją zatwierdza.
func _pickable(p: Panel, fn: Callable, tilt: float) -> Button:
	var b := Button.new()
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["normal", "pressed", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	p.add_child(b)
	p.rotation = tilt
	p.modulate = Color(0.72, 0.7, 0.68)
	b.focus_entered.connect(func() -> void:
		_flip()
		var tw := _tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "scale", Vector2.ONE * 1.06, 0.18)
		tw.tween_property(p, "rotation", 0.0, 0.18)
		tw.tween_property(p, "modulate", Color.WHITE, 0.12)
		p.z_index = 1)
	b.focus_exited.connect(func() -> void:
		var tw := _tween().set_parallel()
		tw.tween_property(p, "scale", Vector2.ONE, 0.15)
		tw.tween_property(p, "rotation", tilt, 0.15)
		tw.tween_property(p, "modulate", Color(0.72, 0.7, 0.68), 0.15)
		p.z_index = 0)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(fn)
	return b


func _stamp(parent: Control, txt: String, at: Vector2) -> void:
	var l := _label(txt, serif_b, 58, Data.BLOOD)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Data.BLOOD
	sb.set_border_width_all(5)
	sb.set_content_margin_all(10)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	l.add_theme_stylebox_override("normal", sb)
	l.position = at
	l.rotation = -0.2
	l.modulate.a = 0.0
	l.scale = Vector2.ONE * 2.2
	parent.add_child(l)
	l.pivot_offset = l.get_minimum_size() / 2.0
	var tw := _tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(l, "scale", Vector2.ONE, 0.16)
	tw.tween_property(l, "modulate:a", 0.88, 0.1)


func _center(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(c)
	return cc


func _hint(root: Control, txt: String) -> void:
	var l := _label(txt, mono, 16, Color(Data.PAPER, 0.7))
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.position.y -= 54
	root.add_child(l)


# --- ekrany -----------------------------------------------------------------

func _new_game(attract: bool) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if is_instance_valid(game):
		game.free()
	game = Game.new()
	game.attract = attract
	game.bot = args.has("shots")
	holder.add_child(game)
	if not attract:
		game.leveled.connect(_on_level)
		game.ended.connect(_on_end)
	hud.game = null if attract else game
	hud.visible = not attract


func _menu() -> void:
	state = "menu"
	blur_to = 0.0
	if not is_instance_valid(game) or not game.attract:
		_new_game(true)
	var root := _full()
	var shade := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.02, 0.016, 0.014, 0.92))
	gr.set_color(1, Color(0.02, 0.016, 0.014, 0.0))
	gt.gradient = gr
	gt.fill_to = Vector2(0.72, 0)
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_left", 150)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mc)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_theme_constant_override("separation", 0)
	mc.add_child(v)
	v.add_child(_label("AKTA 1928/D  ·  DUNWICH, MASSACHUSETTS", mono, 19, Color(Data.BRASS, 0.95)))
	var t1 := _label("Eldritch", serif_b, 168, Data.PAPER)
	var t2 := _label("Survivors", serif, 168, Data.PAPER)
	v.add_child(t1)
	var up := MarginContainer.new()
	up.add_theme_constant_override("margin_top", -78)
	up.add_theme_constant_override("margin_bottom", 6)
	up.add_child(t2)
	v.add_child(up)
	var rule := ColorRect.new()
	rule.color = Data.BRASS
	rule.custom_minimum_size = Vector2(520, 2)
	v.add_child(rule)
	var sp := Control.new()
	sp.custom_minimum_size.y = 44
	v.add_child(sp)
	var first := _btn("Rozpocznij wyprawę", func() -> void: _go(_akta))
	v.add_child(first)
	var arch := _btn("Archiwum Miskatonic  —  w opracowaniu", func() -> void: pass)
	arch.disabled = true
	arch.focus_mode = Control.FOCUS_NONE
	v.add_child(arch)
	v.add_child(_btn("Zakończ", func() -> void: get_tree().quit()))
	var foot := _label("fragment pokazowy 0.1   ·   wypraw: %d   ·   Wiedza Zakazana: %d" % [profile.wyprawy, profile.wiedza], mono, 15, Color(Data.PAPER, 0.55))
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	foot.position = Vector2(150, -70) + Vector2(0, foot.position.y)
	root.add_child(foot)
	_set_screen(root)
	first.grab_focus.call_deferred()


func _akta() -> void:
	state = "akta"
	blur_to = 1.0
	var root := _full()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 34)
	var head := _label("Kto wyruszy do Dunwich?", serif_b, 60, Data.PAPER)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 56)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	var first: Button
	for id in ["legrasse", "mercer"]:
		var d: Dictionary = Data.INVESTIGATORS[id]
		var p := _card(540, 620)
		var v := _card_body(p)
		v.add_child(_label("BADACZ  ·  AKTA OSOBOWE", mono, 15, Data.SEPIA))
		v.add_child(_label(d.nazwa, serif_b, 42, Data.INK, true))
		v.add_child(_label(d.tytul, serif, 25, Data.SEPIA))
		var r := ColorRect.new()
		r.color = Color(Data.SEPIA, 0.6)
		r.custom_minimum_size.y = 2
		v.add_child(r)
		v.add_child(_label(d.akta, serif, 25, Data.INK, true))
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(gap)
		v.add_child(_label("BROŃ SŁUŻBOWA", mono, 14, Data.SEPIA))
		v.add_child(_label(d.bron, serif_b, 28, Data.INK))
		v.add_child(_label(d.styl, serif, 23, Data.INK, true))
		row.add_child(p)
		if id == "legrasse":
			first = _pickable(p, func() -> void: _go(_start_run), -0.012)
		else:
			p.rotation = 0.02
			p.modulate = Color(0.5, 0.48, 0.46)
			_stamp(p, "AKTA UTAJNIONE", Vector2(60, 250))
	root.add_child(_center(col))
	_hint(root, "Enter / A — wyrusz        Esc / Start — wróć")
	_set_screen(root)
	first.grab_focus.call_deferred()


func _start_run() -> void:
	state = "run"
	blur_to = 0.0
	blur = 0.0
	_set_screen(null)
	_new_game(false)


func _on_level(choices: Array) -> void:
	get_tree().paused = true
	state = "awans"
	blur_to = 1.0
	var root := _full()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 30)
	var head := _label("Nowy trop", serif_b, 64, Data.PAPER)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	var sub := _label("POZIOM %d  ·  WYBIERZ JEDEN DOWÓD" % game.level, mono, 18, Data.BRASS)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 44)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	var buttons: Array[Button] = []
	for i in choices.size():
		var ch: Dictionary = choices[i]
		var it: Dictionary = Data.ITEMS[ch.id]
		var p := _card(430, 600)
		var v := _card_body(p, 30)
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(370, 190)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.draw.connect(func() -> void:
			pic.draw_rect(Rect2(Vector2.ZERO, pic.size), Color(Data.PAPER_DARK, 0.55))
			pic.draw_rect(Rect2(Vector2.ZERO, pic.size), Data.SEPIA, false, 1.5)
			Hud.draw_icon(pic, ch.id, pic.size / 2.0, 1.05))
		v.add_child(pic)
		var kind: String = it.rodzaj + ("  ·  NOWY" if ch.lvl == 1 else "  ·  POZIOM %s" % Hud.ROMAN[mini(ch.lvl, 8)])
		v.add_child(_label(kind, mono, 15, Data.BLOOD if ch.lvl == 1 else Data.SEPIA))
		v.add_child(_label(it.nazwa, serif_b, 34, Data.INK, true))
		if it.max <= 8:
			var pips := ""
			for k in it.max:
				pips += "● " if k < ch.lvl else "○ "
			v.add_child(_label(pips, mono, 16, Data.SEPIA))
		v.add_child(_label(it.opis[mini(ch.lvl, it.opis.size()) - 1], serif, 24, Data.INK, true))
		row.add_child(p)
		p.modulate.a = 0.0
		var b := _pickable(p, func() -> void: _take(p, ch.id), [-0.025, 0.012, 0.03][i])
		buttons.append(b)
		var tw := _tween()
		tw.tween_interval(0.08 * i)
		tw.tween_property(p, "modulate:a", 1.0, 0.22)
	root.add_child(_center(col))
	_hint(root, "← →  wybór        Enter / A  przyjmij")
	_set_screen(root)
	buttons[1].grab_focus.call_deferred()
	if args.has("shots"):
		await _wait(0.9)
		if not _lvl_shot:
			_lvl_shot = true
			await _shot("06_awans")
		buttons[0].pressed.emit()


func _take(p: Panel, id: String) -> void:
	if state != "awans":
		return
	state = "awans_ok"
	_stamp(p, "PRZYJĘTO", Vector2(70, 60))
	await _wait(0.42)
	game.take(id)
	_set_screen(null)
	blur_to = 0.0
	state = "run"
	get_tree().paused = false


func _pause() -> void:
	get_tree().paused = true
	state = "pause"
	blur_to = 1.0
	var root := _full()
	var p := _card(620, 520)
	var v := _card_body(p, 44)
	v.add_child(_label("WYPRAWA WSTRZYMANA", mono, 16, Data.SEPIA))
	v.add_child(_label("Chwila oddechu", serif_b, 54, Data.INK))
	v.add_child(_label("Plan terenu: brak. Mapa Dunwich leży gdzieś w okolicy i czeka na znalazcę.", serif, 24, Data.SEPIA, true))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	var first := _btn("Wróć do walki", _resume, 38, Data.INK)
	v.add_child(first)
	v.add_child(_btn("Przerwij wyprawę", func() -> void: _go(_menu), 38, Data.INK))
	root.add_child(_center(p))
	_set_screen(root)
	first.grab_focus.call_deferred()


func _resume() -> void:
	_set_screen(null)
	blur_to = 0.0
	state = "run"
	get_tree().paused = false


func _on_end(rep: Dictionary) -> void:
	get_tree().paused = true
	state = "raport"
	blur_to = 1.0
	hud.visible = false
	var gain: int = rep.kills / 8 + rep.level * 2 + (25 if rep.survived else 0)
	profile.wyprawy += 1
	profile.wiedza += gain
	profile.rekord = maxf(profile.rekord, rep.time)
	var f := FileAccess.open(PROFILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(profile))
	var root := _full()
	var p := _card(760, 840)
	var v := _card_body(p, 52)
	v.add_child(_label("ARCHIWUM MISKATONIC  ·  RAPORT Z WYPRAWY NR %d" % profile.wyprawy, mono, 15, Data.SEPIA))
	v.add_child(_label("Przetrwałeś noc w Dunwich" if rep.survived else "Ślad urywa się w Dunwich", serif_b, 52, Data.INK, true))
	var r := ColorRect.new()
	r.color = Color(Data.SEPIA, 0.6)
	r.custom_minimum_size.y = 2
	v.add_child(r)
	var names: Array = []
	for id in rep.items:
		names.append("%s %s" % [Data.ITEMS[id].nazwa, Hud.ROMAN[mini(rep.items[id], 8)]])
	var rows := [
		["Czas w terenie", "%02d:%02d" % [int(rep.time) / 60, int(rep.time) % 60]],
		["Zabitych istot", str(rep.kills)],
		["Poziom badacza", str(rep.level)],
		["Najniższa poczytalność", "%d%%" % int(rep.sanity_min)],
		["Wiedza Zakazana", "+%d  (razem %d)" % [gain, profile.wiedza]],
	]
	for row in rows:
		var h := HBoxContainer.new()
		h.add_child(_label(row[0], mono, 21, Data.INK))
		var dots := _label(" ......................................................................", mono, 21, Color(Data.SEPIA, 0.6))
		dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dots.clip_text = true
		h.add_child(dots)
		h.add_child(_label(" " + row[1], mono, 21, Data.INK))
		v.add_child(h)
	v.add_child(_label("ZABEZPIECZONE DOWODY", mono, 15, Data.SEPIA))
	v.add_child(_label(",  ".join(names), serif, 24, Data.INK, true))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	var first := _btn("Wyrusz ponownie", func() -> void: _go(_start_run), 36, Data.INK)
	v.add_child(first)
	v.add_child(_btn("Wróć do menu", func() -> void: _go(_menu), 36, Data.INK))
	root.add_child(_center(p))
	_set_screen(root)
	first.grab_focus.call_deferred()
	await _wait(0.5)
	if is_instance_valid(p):
		_stamp(p, "PRZETRWAŁ" if rep.survived else "ZAGINĄŁ", Vector2(360, 590))


# --- tryb zrzutów: gra sama gra i zapisuje ekrany do sprawdzenia -------------

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(String(args["shots"]).path_join(n + ".png"))


func _shots() -> void:
	await _wait(3.0)
	await _shot("01_menu")
	_go(_akta)
	await _wait(1.6)
	await _shot("02_akta")
	_go(_start_run)
	await _wait(1.2)
	if args.has("t0"):
		game.t = float(args["t0"])
		game.items = {"rewolwer": 5, "busola": 2, "znak": 1}
		game.level = 8
	if args.has("sanity"):
		game.sanity = float(args["sanity"])
	await _wait(5.0)
	await _shot("03_start")
	game.zoom = 0.28
	await _wait(0.7)
	await _shot("04_zblizenie")
	game.zoom = 1.0
	var total := float(args.get("len", "40"))
	var i := 0
	while _time < total and state != "raport":
		await _wait(8.0)
		i += 1
		if state == "run":
			await _shot("05_walka_%d" % i)
	if state == "run":
		_pause()
		await _wait(0.8)
		await _shot("07_pauza")
		_resume()
		game._finish(true)
	await _wait(4.0)
	await _shot("08_raport")
	print("FPS avg %.1f | worst frame %.1f ms | max foes %d | kills %d" % [_frames / maxf(_time, 0.001), _worst * 1000.0, _max_foes, game.kills])
	get_tree().quit()
