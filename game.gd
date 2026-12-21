extends Node2D

const TW := 48.0
const TH := 24.0
const MAP_W := 24
const MAP_H := 18
const ORIGIN := Vector2(640, 115)

var units: Array[Dictionary] = []
var buildings: Array[Dictionary] = []
var gold := 999999
var selected := -1
var spawn_counter := 0
var message := "Tap a unit, then tap a tile to move it."
var message_timer := 5.0
var sim_speed := 1.0
var paused := false
var unit_types := {
	"Knight": {"hp": 120, "damage": 18, "speed": 2.0, "team": 0, "color": Color(0.25, 0.65, 0.95)},
	"Archer": {"hp": 75, "damage": 13, "speed": 2.5, "team": 0, "color": Color(0.35, 0.85, 0.45)},
	"Mage": {"hp": 65, "damage": 24, "speed": 1.8, "team": 0, "color": Color(0.7, 0.4, 0.95)},
	"Soldier": {"hp": 100, "damage": 15, "speed": 2.2, "team": 0, "color": Color(0.7, 0.75, 0.35)},
	"Dragon": {"hp": 260, "damage": 38, "speed": 1.5, "team": 0, "color": Color(0.95, 0.35, 0.2)},
	"Enemy": {"hp": 90, "damage": 12, "speed": 1.7, "team": 1, "color": Color(0.9, 0.2, 0.22)}
}

func _ready() -> void:
	_build_ui()
	_spawn("Knight", Vector2(9, 8))
	_spawn("Archer", Vector2(10, 9))
	_spawn("Enemy", Vector2(15, 8))
	_spawn("Enemy", Vector2(16, 10))
	queue_redraw()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var top := PanelContainer.new()
	top.position = Vector2(12, 10)
	top.size = Vector2(1256, 58)
	layer.add_child(top)
	var top_row := HBoxContainer.new()
	top.add_child(top_row)
	var title := Label.new()
	title.text = "  EMPIRES AT WAR 2D     |     SANDBOX"
	title.add_theme_font_size_override("font_size", 22)
	top_row.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)
	var stats := Label.new()
	stats.name = "Stats"
	stats.text = "GOLD: 999999   |   UNITS: 4"
	stats.add_theme_font_size_override("font_size", 20)
	top_row.add_child(stats)

	var bottom := PanelContainer.new()
	bottom.position = Vector2(12, 590)
	bottom.size = Vector2(1256, 118)
	layer.add_child(bottom)
	var rows := VBoxContainer.new()
	bottom.add_child(rows)
	var info := Label.new()
	info.name = "Info"
	info.text = message
	info.add_theme_font_size_override("font_size", 16)
	rows.add_child(info)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	rows.add_child(buttons)
	_add_button(buttons, "Spawn Knight", func(): _spawn("Knight"))
	_add_button(buttons, "Archer", func(): _spawn("Archer"))
	_add_button(buttons, "Mage", func(): _spawn("Mage"))
	_add_button(buttons, "Soldier", func(): _spawn("Soldier"))
	_add_button(buttons, "Dragon", func(): _spawn("Dragon"))
	_add_button(buttons, "Enemy", func(): _spawn("Enemy"))
	_add_button(buttons, "Build Tower", func(): _build_tower())
	_add_button(buttons, "Save", func(): _save_game())
	_add_button(buttons, "Load", func(): _load_game())
	_add_button(buttons, "Pause", func(): paused = !paused; _say("Simulation " + ("paused" if paused else "running")))
	_add_button(buttons, "Speed x2", func(): sim_speed = 2.0 if sim_speed == 1.0 else 1.0; _say("Simulation speed: x" + str(sim_speed)))

func _add_button(parent: HBoxContainer, caption: String, action: Callable) -> void:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(105, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(action)
	parent.add_child(b)

func _say(text: String) -> void:
	message = text
	message_timer = 4.0
	var info := get_node_or_null("CanvasLayer/Bottom/Rows/Info")
	if info:
		info.text = message
	queue_redraw()

func _spawn(kind: String, at: Vector2 = Vector2(-1, -1)) -> void:
	var data: Dictionary = unit_types[kind].duplicate(true)
	spawn_counter += 1
	var pos := at
	if pos.x < 0:
		pos = Vector2(8 + (spawn_counter % 8), 7 + ((spawn_counter / 3) % 6))
	data["kind"] = kind
	data["pos"] = pos
	data["target"] = pos
	data["hp_now"] = data["hp"]
	data["cooldown"] = 0.0
	units.append(data)
	_say(kind + " spawned. Select it and tap a destination.")
	queue_redraw()

func _build_tower() -> void:
	var p := Vector2(12 + (buildings.size() % 5), 10)
	buildings.append({"pos": p, "kind": "Tower"})
	_say("Tower built instantly. Unlimited resources enabled.")
	queue_redraw()

func _process(delta: float) -> void:
	if message_timer > 0:
		message_timer -= delta
	if not paused:
		_simulate(delta * sim_speed)
	queue_redraw()

func _simulate(delta: float) -> void:
	for i in range(units.size()):
		var u: Dictionary = units[i]
		var pos: Vector2 = u["pos"]
		var target_index := -1
		var best := 999.0
		for j in range(units.size()):
			if i == j or units[j]["team"] == u["team"]:
				continue
			var d: float = pos.distance_to(units[j]["pos"])
			if d < best and d < 1.35:
				best = d
				target_index = j
		if target_index >= 0:
			u["cooldown"] = float(u["cooldown"]) - delta
			if float(u["cooldown"]) <= 0:
				units[target_index]["hp_now"] = int(units[target_index]["hp_now"]) - int(u["damage"])
				u["cooldown"] = 0.8
				if int(units[target_index]["hp_now"]) <= 0:
					units.remove_at(target_index)
					if target_index < i:
						i -= 1
					if selected >= units.size():
						selected = -1
		else:
			var dest: Vector2 = u["target"]
			if pos.distance_to(dest) > 0.04:
				u["pos"] = pos.move_toward(dest, float(u["speed"]) * delta)
		units[i] = u

func _draw() -> void:
	for y in range(MAP_H):
		for x in range(MAP_W):
			var c := _iso(Vector2(x, y))
			var points := PackedVector2Array([
				c + Vector2(0, -TH / 2), c + Vector2(TW / 2, 0),
				c + Vector2(0, TH / 2), c + Vector2(-TW / 2, 0)
			])
			var base := Color(0.20, 0.43, 0.25) if (x + y) % 2 == 0 else Color(0.23, 0.48, 0.28)
			draw_colored_polygon(points, base)
			draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), Color(0.12, 0.28, 0.16), 1.0)
	for b in buildings:
		var p: Vector2 = _iso(b["pos"])
		draw_colored_polygon(PackedVector2Array([p + Vector2(0,-22), p + Vector2(17,-10), p + Vector2(0,2), p + Vector2(-17,-10)]), Color(0.55,0.56,0.58))
		draw_rect(Rect2(p + Vector2(-12,-10), Vector2(24,22)), Color(0.42,0.34,0.25))
		draw_rect(Rect2(p + Vector2(-4,-4), Vector2(8,16)), Color(0.18,0.15,0.12))
	for i in range(units.size()):
		var u: Dictionary = units[i]
		var p: Vector2 = _iso(u["pos"])
		var col: Color = u["color"]
		draw_ellipse(p + Vector2(0, 5), Vector2(13, 7), Color(0.04,0.08,0.05,0.45))
		draw_circle(p + Vector2(0,-7), 11, col)
		draw_arc(p + Vector2(0,-7), 11, 0, TAU, 24, Color(0.08,0.08,0.08), 2)
		var initials := str(u["kind"]).substr(0, 1)
		draw_string(ThemeDB.fallback_font, p + Vector2(-5,-3), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
		var hp_ratio := clampf(float(u["hp_now"]) / float(u["hp"]), 0.0, 1.0)
		draw_rect(Rect2(p + Vector2(-13,-25), Vector2(26,4)), Color(0.25,0.08,0.08))
		draw_rect(Rect2(p + Vector2(-13,-25), Vector2(26 * hp_ratio,4)), Color(0.2,0.9,0.25))
		if i == selected:
			draw_arc(p + Vector2(0,5), 19, 0, TAU, 32, Color(1.0,0.9,0.2), 3)

func _iso(tile: Vector2) -> Vector2:
	return ORIGIN + Vector2((tile.x - tile.y) * TW / 2.0, (tile.x + tile.y) * TH / 2.0)

func _screen_to_tile(screen_pos: Vector2) -> Vector2:
	var d := screen_pos - ORIGIN
	var a := d.x / (TW / 2.0)
	var b := d.y / (TH / 2.0)
	return Vector2(round((a + b) / 2.0), round((b - a) / 2.0))

func _unhandled_input(event: InputEvent) -> void:
	var p := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch and event.pressed:
		p = event.position
		pressed = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		p = event.position
		pressed = true
	if not pressed or p.y < 75 or p.y > 585:
		return
	var tile := _screen_to_tile(p)
	if tile.x < 0 or tile.y < 0 or tile.x >= MAP_W or tile.y >= MAP_H:
		return
	var hit := -1
	for i in range(units.size()):
		if units[i]["pos"].distance_to(tile) < 0.9:
			hit = i
			break
	if hit >= 0:
		selected = hit
		_say(str(units[hit]["kind"]) + " selected. Tap a tile to move.")
	elif selected >= 0:
		units[selected]["target"] = tile
		_say("Move order issued.")
	else:
		_say("Spawn a unit using the buttons below.")
	queue_redraw()

func _save_game() -> void:
	var data := {"units": units, "buildings": buildings, "gold": gold}
	var file := FileAccess.open("user://savegame.json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		file.close()
		_say("Game saved on this device.")

func _load_game() -> void:
	if not FileAccess.file_exists("user://savegame.json"):
		_say("No saved game found yet.")
		return
	var file := FileAccess.open("user://savegame.json", FileAccess.READ)
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		units.clear()
		for u in parsed.get("units", []):
			units.append(u)
		buildings = parsed.get("buildings", [])
		gold = int(parsed.get("gold", 999999))
		selected = -1
		_say("Saved game loaded.")
