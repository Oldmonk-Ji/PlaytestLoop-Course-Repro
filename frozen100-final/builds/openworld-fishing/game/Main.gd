extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const LAKE_SVG = preload("res://assets/authored/lake_scene.svg")
const FISH_SVG = preload("res://assets/authored/fish_sprite.svg")
const JOURNAL_SVG = preload("res://assets/authored/journal_book.svg")
const WEATHER_SVG = preload("res://assets/authored/weather_icons.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0

const PAL = {
	"ink": Color("#1d2a2f"),
	"paper": Color("#f6e6c4"),
	"paper_dark": Color("#d8c39a"),
	"wood": Color("#8a5a3a"),
	"wood_dark": Color("#5a3620"),
	"water": Color("#2f7f8f"),
	"water_deep": Color("#1d3f52"),
	"water_light": Color("#7fd6c8"),
	"sun": Color("#f6d9a8"),
	"sun_hot": Color("#fff3c4"),
	"rose": Color("#c98a7a"),
	"leaf": Color("#4a6b52"),
	"leaf_dark": Color("#2c4436"),
	"danger": Color("#c94a3a"),
	"good": Color("#7fc98a"),
	"night": Color("#1a2438"),
}

const SPECIES = [
	{"id": "sunperch", "name": "Sunperch", "habitat": "lake", "size": [12, 26], "rarity": 0, "weather": ["clear", "cloudy"], "time": ["day"], "flavor": "A cheerful little fish that basks in the shallows.", "color": Color("#f2b98a")},
	{"id": "silverfin", "name": "Silverfin Trout", "habitat": "river", "size": [20, 42], "rarity": 1, "weather": ["clear", "rain"], "time": ["day", "dusk"], "flavor": "Quick and bright, it flashes like a coin in the current.", "color": Color("#c8d8e8")},
	{"id": "moonbream", "name": "Moonbream", "habitat": "lake", "size": [18, 34], "rarity": 2, "weather": ["clear"], "time": ["night"], "flavor": "Only surfaces when the moon paints the lake silver.", "color": Color("#a8b8e8")},
	{"id": "embercarp", "name": "Ember Carp", "habitat": "river", "size": [24, 48], "rarity": 2, "weather": ["rain"], "time": ["dusk", "night"], "flavor": "Its scales glow faintly in the rain like banked coals.", "color": Color("#e88a5a")},
	{"id": "tideking", "name": "Tide King", "habitat": "ocean", "size": [40, 80], "rarity": 3, "weather": ["storm"], "time": ["night"], "flavor": "A legendary deep-dweller that rides the storm surge.", "color": Color("#7fd6c8")},
	{"id": "reefangel", "name": "Reef Angel", "habitat": "ocean", "size": [16, 30], "rarity": 1, "weather": ["clear", "cloudy"], "time": ["day"], "flavor": "Drifts between coral like a ribbon of sunlight.", "color": Color("#f6d9a8")},
	{"id": "mudscale", "name": "Mudscale", "habitat": "lake", "size": [14, 28], "rarity": 0, "weather": ["rain", "cloudy"], "time": ["day", "dusk"], "flavor": "Hides in the reeds, patient as the mud itself.", "color": Color("#8a7a5a")},
	{"id": "stormray", "name": "Storm Ray", "habitat": "ocean", "size": [30, 60], "rarity": 2, "weather": ["storm", "rain"], "time": ["dusk", "night"], "flavor": "Glides beneath thunderheads, wings crackling with static.", "color": Color("#5a6a8a")},
]

const WATER_BODIES = [
	{"id": "lake", "name": "Mirror Lake", "rect": Rect2(120, 380, 380, 240), "color": Color("#2f7f8f")},
	{"id": "river", "name": "Rushing River", "rect": Rect2(560, 300, 200, 340), "color": Color("#3f8f9f")},
	{"id": "ocean", "name": "Deep Shore", "rect": Rect2(820, 360, 420, 300), "color": Color("#1d3f52")},
]

var state = "title"
var t = 0.0
var player_pos = Vector2(640, 620)
var player_target = Vector2(640, 620)
var facing = 1.0
var current_water = ""
var cast_charge = 0.0
var casting = false
var bobber_pos = Vector2.ZERO
var bobber_target = Vector2.ZERO
var bobber_landed = false
var bite_timer = 0.0
var bite_window = 0.0
var hooked = false
var tension = 0.0
var reel_progress = 0.0
var fish_stamina = 1.0
var current_fish = null
var caught_fish = null
var journal = {}
var weather = "clear"
var time_of_day = "day"
var day_phase = 0.0
var message = ""
var message_timer = 0.0
var splash_timer = 0.0
var splash_pos = Vector2.ZERO
var journal_open = false
var journal_scroll = 0
var rng = RandomNumberGenerator.new()
var scenario = ""
var title_btn = Rect2(490, 440, 300, 70)
var journal_btn = Rect2(1120, 20, 140, 50)
var weather_btn = Rect2(960, 20, 140, 50)
var cast_btn = Rect2(560, 640, 160, 60)
var reel_btn = Rect2(560, 640, 160, 60)
var hook_btn = Rect2(560, 640, 160, 60)
var close_btn = Rect2(560, 620, 160, 60)
var continue_btn = Rect2(490, 560, 300, 70)
var weather_cycle = ["clear", "cloudy", "rain", "storm"]
var time_cycle = ["day", "dusk", "night"]

func _ready():
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "ocean":
		state = "play"
		player_pos = Vector2(1000, 620)
		player_target = player_pos
		current_water = "ocean"
		weather = "storm"
		time_of_day = "night"
		day_phase = 0.75
	elif scenario == "lake":
		state = "play"
		player_pos = Vector2(300, 620)
		player_target = player_pos
		current_water = "lake"
		weather = "clear"
		time_of_day = "day"
	elif scenario == "journal":
		state = "play"
		journal_open = true
		journal["sunperch"] = {"size": 18.5, "count": 2}
		journal["silverfin"] = {"size": 32.0, "count": 1}
		journal["reefangel"] = {"size": 22.0, "count": 1}
	set_process(true)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if kc == KEY_ESCAPE:
			if journal_open:
				journal_open = false
			elif state == "play":
				state = "title"
			elif state == "result":
				state = "play"
			return
		if state == "title":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = "play"
				message = "Walk to water and press SPACE to cast."
				message_timer = 3.0
			return
		if state == "result":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = "play"
				caught_fish = null
			return
		if journal_open:
			if kc == KEY_J:
				journal_open = false
			elif kc == KEY_DOWN:
				journal_scroll = min(journal_scroll + 1, max(0, SPECIES.size() - 4))
			elif kc == KEY_UP:
				journal_scroll = max(0, journal_scroll - 1)
			return
		if kc == KEY_J:
			journal_open = true
			return
		if kc == KEY_T:
			cycle_weather()
			return
		if kc == KEY_Y:
			cycle_time()
			return
		if state == "play":
			if kc == KEY_LEFT or kc == KEY_A:
				player_target.x -= 40
			elif kc == KEY_RIGHT or kc == KEY_D:
				player_target.x += 40
			elif kc == KEY_UP or kc == KEY_W:
				player_target.y -= 40
			elif kc == KEY_DOWN or kc == KEY_S:
				player_target.y += 40
			player_target.x = clamp(player_target.x, 60, VIEW_W - 60)
			player_target.y = clamp(player_target.y, 300, VIEW_H - 60)
			if kc == KEY_SPACE:
				handle_space_press()
	elif event is InputEventKey and not event.pressed:
		if event.keycode == KEY_SPACE and state == "play":
			handle_space_release()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_click(event.position)

func handle_click(pos):
	if state == "title":
		if title_btn.has_point(pos):
			state = "play"
			message = "Walk to water and press SPACE to cast."
			message_timer = 3.0
		return
	if state == "result":
		if continue_btn.has_point(pos):
			state = "play"
			caught_fish = null
		return
	if journal_open:
		if close_btn.has_point(pos):
			journal_open = false
		return
	if journal_btn.has_point(pos):
		journal_open = true
		return
	if weather_btn.has_point(pos):
		cycle_weather()
		return
	if state == "play":
		if casting and not bobber_landed:
			handle_space_release()
		elif not casting and not hooked:
			handle_space_press()

func handle_space_press():
	if state != "play" or journal_open:
		return
	if hooked:
		return
	if casting and not bobber_landed:
		return
	if not casting:
		var wb = get_water_at(player_pos)
		if wb == "":
			message = "Stand near water to cast."
			message_timer = 2.0
			return
		current_water = wb
		casting = true
		cast_charge = 0.0
		message = "Charging cast..."
		message_timer = 1.0
	elif bobber_landed and bite_window > 0:
		hooked = true
		bite_window = 0.0
		tension = 0.3
		reel_progress = 0.0
		fish_stamina = 1.0
		current_fish = pick_fish()
		message = "Hooked! Hold SPACE to reel, release to rest."
		message_timer = 2.5

func handle_space_release():
	if state != "play" or journal_open:
		return
	if casting and not bobber_landed:
		casting = false
		var dist = 80.0 + cast_charge * 220.0
		var wb = get_water_at(player_pos)
		if wb == "":
			message = "Cast missed the water."
			message_timer = 1.5
			return
		var wb_data = get_water_data(wb)
		var center = wb_data.rect.get_center()
		var dir = (center - player_pos).normalized()
		bobber_target = player_pos + dir * dist
		bobber_target.x = clamp(bobber_target.x, wb_data.rect.position.x + 20, wb_data.rect.end.x - 20)
		bobber_target.y = clamp(bobber_target.y, wb_data.rect.position.y + 20, wb_data.rect.end.y - 20)
		bobber_pos = player_pos
		bobber_landed = false
		splash_timer = 0.0
		message = "Line flying..."
		message_timer = 1.0

func cycle_weather():
	var idx = weather_cycle.find(weather)
	weather = weather_cycle[(idx + 1) % weather_cycle.size()]
	message = "Weather: " + weather.capitalize()
	message_timer = 2.0

func cycle_time():
	var idx = time_cycle.find(time_of_day)
	time_of_day = time_cycle[(idx + 1) % time_cycle.size()]
	day_phase = float(idx + 1) / 3.0
	message = "Time: " + time_of_day.capitalize()
	message_timer = 2.0

func get_water_at(pos):
	for wb in WATER_BODIES:
		if wb.rect.grow(60).has_point(pos):
			return wb.id
	return ""

func get_water_data(id):
	for wb in WATER_BODIES:
		if wb.id == id:
			return wb
	return WATER_BODIES[0]

func pick_fish():
	var candidates = []
	for sp in SPECIES:
		if sp.habitat != current_water:
			continue
		if not weather in sp.weather:
			continue
		if not time_of_day in sp.time:
			continue
		var weight = 10 - sp.rarity * 2
		for i in range(weight):
			candidates.append(sp)
	if candidates.is_empty():
		for sp in SPECIES:
			if sp.habitat == current_water:
				candidates.append(sp)
	if candidates.is_empty():
		candidates.append(SPECIES[0])
	return candidates[rng.randi() % candidates.size()]

func _process(delta):
	t += delta
	day_phase += delta * 0.005
	if day_phase > 1.0:
		day_phase -= 1.0
		update_time_from_phase()
	if message_timer > 0:
		message_timer -= delta
	player_pos = player_pos.lerp(player_target, delta * 8.0)
	if abs(player_target.x - player_pos.x) > 2:
		facing = sign(player_target.x - player_pos.x)
	if casting and not bobber_landed:
		cast_charge = min(cast_charge + delta * 1.2, 1.0)
		bobber_pos = bobber_pos.lerp(bobber_target, delta * 6.0)
		if bobber_pos.distance_to(bobber_target) < 8:
			bobber_landed = true
			splash_timer = 0.6
			splash_pos = bobber_target
			bite_timer = rng.randf_range(1.5, 3.5)
			message = "Waiting for a bite..."
			message_timer = 2.0
	if bobber_landed and not hooked and bite_window <= 0:
		bite_timer -= delta
		if bite_timer <= 0:
			bite_window = 1.2
			message = "BITE! Press SPACE!"
			message_timer = 1.2
	if bite_window > 0:
		bite_window -= delta
		if bite_window <= 0:
			message = "The fish got away..."
			message_timer = 2.0
			casting = false
			bobber_landed = false
	if hooked:
		update_reel(delta)
	if splash_timer > 0:
		splash_timer -= delta

func update_time_from_phase():
	if day_phase < 0.33:
		time_of_day = "day"
	elif day_phase < 0.66:
		time_of_day = "dusk"
	else:
		time_of_day = "night"

func update_reel(delta):
	var reeling = Input.is_key_pressed(KEY_SPACE)
	if reeling:
		tension += delta * 0.55
		reel_progress += delta * 0.35
		fish_stamina -= delta * 0.25
	else:
		tension -= delta * 0.4
		reel_progress -= delta * 0.08
		fish_stamina -= delta * 0.05
	tension = clamp(tension, 0.0, 1.0)
	reel_progress = clamp(reel_progress, 0.0, 1.0)
	fish_stamina = clamp(fish_stamina, 0.0, 1.0)
	if tension >= 1.0:
		message = "SNAP! The line broke."
		message_timer = 2.5
		hooked = false
		casting = false
		bobber_landed = false
		current_fish = null
		return
	if reel_progress >= 1.0:
		land_fish()
		return
	if fish_stamina <= 0.0 and reel_progress < 0.5:
		message = "The fish shook free!"
		message_timer = 2.5
		hooked = false
		casting = false
		bobber_landed = false
		current_fish = null

func land_fish():
	var sp = current_fish
	var size = rng.randf_range(sp.size[0], sp.size[1])
	caught_fish = {"species": sp, "size": size}
	if not journal.has(sp.id):
		journal[sp.id] = {"size": size, "count": 1}
	else:
		journal[sp.id].count += 1
		if size > journal[sp.id].size:
			journal[sp.id].size = size
	state = "result"
	hooked = false
	casting = false
	bobber_landed = false
	message = ""

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		draw_title_screen(font)
	elif state == "result":
		draw_result_screen(font)
	else:
		draw_play_screen(font)
	if journal_open:
		draw_journal(font)

func draw_title_screen(font):
	draw_texture_rect(LAKE_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.05, 0.1, 0.15, 0.35))
	RenderKit.draw_title(self, t)
	draw_string(font, Vector2(0, 200), "TIDEBOUND", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 96, PAL.sun_hot)
	draw_string(font, Vector2(0, 270), "A Quiet Catch", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 40, PAL.paper)
	RenderKit.draw_button(self, title_btn, true)
	draw_string(font, Vector2(title_btn.position.x, title_btn.position.y + 46), "CAST OFF", HORIZONTAL_ALIGNMENT_CENTER, title_btn.size.x, 32, PAL.ink)
	draw_string(font, Vector2(0, 560), "WASD / Arrows to walk  •  SPACE to cast & reel  •  J journal  •  T weather  •  Y time", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, PAL.paper)
	draw_texture_rect(FISH_SVG, Rect2(80, 560, 160, 106), false)
	draw_texture_rect(WEATHER_SVG, Rect2(1040, 560, 180, 60), false)

func draw_play_screen(font):
	draw_texture_rect(LAKE_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	var night_alpha = 0.0
	if time_of_day == "dusk":
		night_alpha = 0.25
	elif time_of_day == "night":
		night_alpha = 0.55
	if night_alpha > 0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.05, 0.08, 0.2, night_alpha))
	if weather == "rain" or weather == "storm":
		draw_rain()
	RenderKit.draw_map(self, t)
	for wb in WATER_BODIES:
		var r = wb.rect
		draw_rect(r, Color(wb.color.r, wb.color.g, wb.color.b, 0.55))
		draw_rect(r, Color(0.1, 0.2, 0.25, 0.8), false, 4)
		draw_string(font, Vector2(r.position.x + 10, r.position.y + 30), wb.name, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 24, PAL.sun_hot)
		if wb.id == "river":
			for i in range(4):
				var yy = r.position.y + 60 + i * 70 + sin(t * 2 + i) * 10
				draw_line(Vector2(r.position.x + 20, yy), Vector2(r.end.x - 20, yy), Color(0.7, 0.9, 0.95, 0.4), 3)
	draw_player()
	if casting:
		draw_line(player_pos, bobber_pos, Color(0.9, 0.9, 0.8, 0.8), 2)
		draw_circle(bobber_pos, 8, PAL.rose)
		draw_circle(bobber_pos, 4, PAL.sun_hot)
		if splash_timer > 0:
			var sr = (0.6 - splash_timer) * 60
			draw_arc(splash_pos, sr, 0, TAU, 24, Color(0.9, 0.95, 1.0, splash_timer), 3)
	RenderKit.draw_top_bar(self)
	draw_string(font, Vector2(20, 44), "Tidebound", HORIZONTAL_ALIGNMENT_LEFT, 300, 28, PAL.sun_hot)
	draw_string(font, Vector2(20, 72), "Weather: " + weather.capitalize() + "  •  " + time_of_day.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, 400, 22, PAL.paper)
	RenderKit.draw_button(self, journal_btn, true)
	draw_string(font, Vector2(journal_btn.position.x, journal_btn.position.y + 34), "JOURNAL", HORIZONTAL_ALIGNMENT_CENTER, journal_btn.size.x, 22, PAL.ink)
	RenderKit.draw_button(self, weather_btn, true)
	draw_string(font, Vector2(weather_btn.position.x, weather_btn.position.y + 34), "WEATHER", HORIZONTAL_ALIGNMENT_CENTER, weather_btn.size.x, 22, PAL.ink)
	if casting and not bobber_landed:
		RenderKit.draw_meter(self, Rect2(440, 600, 400, 30), cast_charge, false)
		draw_string(font, Vector2(440, 590), "CAST POWER", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, PAL.sun_hot)
	elif hooked:
		RenderKit.draw_meter(self, Rect2(440, 560, 400, 30), tension, tension > 0.75)
		draw_string(font, Vector2(440, 550), "LINE TENSION", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, PAL.sun_hot)
		RenderKit.draw_meter(self, Rect2(440, 620, 400, 30), reel_progress, false)
		draw_string(font, Vector2(440, 610), "REEL PROGRESS", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, PAL.sun_hot)
		if current_fish != null:
			draw_string(font, Vector2(440, 680), "Fighting: " + current_fish.name, HORIZONTAL_ALIGNMENT_LEFT, 400, 24, PAL.sun_hot)
	elif bobber_landed and bite_window > 0:
		draw_string(font, Vector2(0, 600), "BITE! Press SPACE!", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 40, PAL.sun_hot)
	if message_timer > 0:
		RenderKit.draw_panel(self, Rect2(340, 100, 600, 60))
		draw_string(font, Vector2(340, 140), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, PAL.ink)
	draw_texture_rect(WEATHER_SVG, Rect2(20, 640, 180, 60), false)

func draw_rain():
	for i in range(60):
		var x = fmod(i * 137.0 + t * 200, VIEW_W)
		var y = fmod(i * 89.0 + t * 400, VIEW_H)
		draw_line(Vector2(x, y), Vector2(x - 6, y + 18), Color(0.7, 0.85, 0.95, 0.4), 2)

func draw_player():
	var bob = sin(t * 6) * 2
	var p = player_pos + Vector2(0, bob)
	draw_circle(p + Vector2(0, 20), 18, Color(0.1, 0.15, 0.2, 0.3))
	draw_rect(Rect2(p.x - 12, p.y - 10, 24, 30), PAL.wood)
	draw_circle(p + Vector2(0, -18), 14, PAL.sun)
	draw_circle(p + Vector2(facing * 4, -20), 3, PAL.ink)
	draw_line(p + Vector2(facing * 14, -10), p + Vector2(facing * 30, -30), PAL.wood_dark, 4)

func draw_result_screen(font):
	draw_texture_rect(LAKE_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.05, 0.1, 0.15, 0.5))
	RenderKit.draw_result_backdrop(self, t)
	if caught_fish != null:
		var sp = caught_fish.species
		var is_new = journal.get(sp.id, {}).get("count", 0) <= 1
		RenderKit.draw_panel(self, Rect2(340, 120, 600, 420))
		draw_string(font, Vector2(340, 180), "CATCH!", HORIZONTAL_ALIGNMENT_CENTER, 600, 48, PAL.wood_dark)
		draw_texture_rect(FISH_SVG, Rect2(540, 200, 200, 133), false)
		draw_string(font, Vector2(340, 370), sp.name, HORIZONTAL_ALIGNMENT_CENTER, 600, 36, PAL.ink)
		draw_string(font, Vector2(340, 410), "Size: %.1f cm" % caught_fish.size, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, PAL.wood_dark)
		draw_string(font, Vector2(340, 450), sp.flavor, HORIZONTAL_ALIGNMENT_CENTER, 600, 22, PAL.ink)
		if is_new:
			RenderKit.draw_badge(self, Vector2(880, 160), 40, "star")
			draw_string(font, Vector2(820, 220), "NEW!", HORIZONTAL_ALIGNMENT_CENTER, 120, 28, PAL.sun_hot)
	RenderKit.draw_button(self, continue_btn, true)
	draw_string(font, Vector2(continue_btn.position.x, continue_btn.position.y + 46), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, continue_btn.size.x, 30, PAL.ink)

func draw_journal(font):
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.05, 0.08, 0.12, 0.7))
	RenderKit.draw_panel(self, Rect2(140, 60, 1000, 600))
	draw_texture_rect(JOURNAL_SVG, Rect2(160, 80, 160, 120), false)
	draw_string(font, Vector2(340, 130), "FISHING JOURNAL", HORIZONTAL_ALIGNMENT_LEFT, 600, 40, PAL.wood_dark)
	var caught_count = journal.size()
	var pct = int(float(caught_count) / SPECIES.size() * 100)
	draw_string(font, Vector2(340, 170), "Completion: %d%%  (%d/%d species)" % [pct, caught_count, SPECIES.size()], HORIZONTAL_ALIGNMENT_LEFT, 600, 24, PAL.ink)
	var start_y = 210
	var visible = SPECIES.slice(journal_scroll, journal_scroll + 4)
	for i in range(visible.size()):
		var sp = visible[i]
		var y = start_y + i * 100
		var caught = journal.has(sp.id)
		draw_rect(Rect2(180, y, 920, 88), PAL.paper_dark if i % 2 == 0 else PAL.paper)
		draw_rect(Rect2(180, y, 920, 88), PAL.wood, false, 3)
		if caught:
			draw_texture_rect(FISH_SVG, Rect2(200, y + 10, 100, 66), false)
			draw_string(font, Vector2(320, y + 36), sp.name, HORIZONTAL_ALIGNMENT_LEFT, 400, 26, PAL.ink)
			draw_string(font, Vector2(320, y + 66), "Best: %.1f cm  •  Caught %d" % [journal[sp.id].size, journal[sp.id].count], HORIZONTAL_ALIGNMENT_LEFT, 400, 20, PAL.wood_dark)
		else:
			draw_rect(Rect2(200, y + 10, 100, 66), Color(0.2, 0.25, 0.3, 0.5))
			draw_string(font, Vector2(320, y + 36), "???", HORIZONTAL_ALIGNMENT_LEFT, 400, 26, PAL.wood_dark)
			draw_string(font, Vector2(320, y + 66), "Habitat: " + sp.habitat.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, 400, 20, PAL.wood_dark)
		var rarity_names = ["Common", "Uncommon", "Rare", "Legendary"]
		draw_string(font, Vector2(900, y + 50), rarity_names[sp.rarity], HORIZONTAL_ALIGNMENT_LEFT, 180, 22, PAL.rose if sp.rarity >= 2 else PAL.wood_dark)
	RenderKit.draw_button(self, close_btn, true)
	draw_string(font, Vector2(close_btn.position.x, close_btn.position.y + 40), "CLOSE", HORIZONTAL_ALIGNMENT_CENTER, close_btn.size.x, 26, PAL.ink)
	draw_string(font, Vector2(180, 640), "UP/DOWN to scroll  •  J or ESC to close", HORIZONTAL_ALIGNMENT_LEFT, 600, 20, PAL.wood_dark)