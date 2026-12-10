extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const SVG_HALL = preload("res://assets/authored/guild_hall.svg")
const SVG_BOARD = preload("res://assets/authored/quest_board.svg")
const SVG_WARRIOR = preload("res://assets/authored/hero_warrior.svg")
const SVG_MAGE = preload("res://assets/authored/hero_mage.svg")
const SVG_ROGUE = preload("res://assets/authored/hero_rogue.svg")
const SVG_HEALER = preload("res://assets/authored/hero_healer.svg")

const CLASSES = ["warrior", "mage", "rogue", "healer"]
const CLASS_COLORS = {
	"warrior": Color(0.72, 0.78, 0.85),
	"mage": Color(0.55, 0.42, 0.85),
	"rogue": Color(0.35, 0.55, 0.35),
	"healer": Color(0.9, 0.85, 0.65),
}
const DUNGEONS = [
	{"name": "Rat Cellar", "tier": 1, "dur": 6.0, "power": 10, "gold": 20, "xp": 15},
	{"name": "Goblin Warrens", "tier": 2, "dur": 8.0, "power": 25, "gold": 45, "xp": 30},
	{"name": "Sunken Crypt", "tier": 3, "dur": 10.0, "power": 45, "gold": 80, "xp": 55},
	{"name": "Dragon's Spire", "tier": 4, "dur": 12.0, "power": 70, "gold": 140, "xp": 90},
]
const ITEM_NAMES = ["Rusty Blade", "Iron Sword", "Oak Shield", "Leather Vest", "Silver Ring", "Mystic Amulet", "Steel Helm", "Enchanted Robe"]
const ITEM_SLOTS = ["weapon", "weapon", "armor", "armor", "accessory", "accessory", "armor", "armor"]

var state = "title"
var heroes = []
var items = []
var gold = 0
var reputation = 0.0
var rep_max = 100.0
var generation = 1
var recruit_pool = []
var selected_hero = -1
var selected_item = -1
var selected_dungeon = -1
var party = []
var quest_active = false
var quest_timer = 0.0
var quest_duration = 0.0
var quest_dungeon = -1
var result_data = {}
var time = 0.0
var rng = RandomNumberGenerator.new()
var message = ""
var message_timer = 0.0
var hover_item = -1
var hover_hero = -1
var font = null
var scenario = ""

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_init_game()
	if scenario != "":
		_apply_scenario(scenario)

func _init_game():
	heroes.clear()
	items.clear()
	gold = 50
	reputation = 0.0
	generation = 1
	party.clear()
	quest_active = false
	selected_hero = -1
	selected_item = -1
	selected_dungeon = -1
	_refresh_recruit_pool()
	_add_item("Rusty Blade", 0, 2)
	_add_item("Leather Vest", 3, 2)

func _apply_scenario(s):
	if s == "guild":
		state = "guild"
		_add_hero("warrior", "Bran")
		_add_hero("mage", "Lyra")
		_add_hero("rogue", "Kip")
		_add_hero("healer", "Mira")
		_add_item("Iron Sword", 1, 5)
		_add_item("Oak Shield", 2, 4)
		gold = 120
	elif s == "quest":
		state = "guild"
		_add_hero("warrior", "Bran")
		_add_hero("mage", "Lyra")
		_add_hero("rogue", "Kip")
		_add_hero("healer", "Mira")
		party = [0, 1, 2, 3]
		_start_quest(1)
		quest_timer = 3.0
	elif s == "result":
		state = "guild"
		_add_hero("warrior", "Bran")
		_add_hero("mage", "Lyra")
		_add_hero("rogue", "Kip")
		_add_hero("healer", "Mira")
		party = [0, 1, 2, 3]
		_start_quest(1)
		quest_timer = quest_duration
		_complete_quest()
	elif s == "prestige":
		state = "guild"
		_add_hero("warrior", "Bran")
		_add_hero("mage", "Lyra")
		reputation = 100.0
		gold = 500
		generation = 2

func _refresh_recruit_pool():
	recruit_pool.clear()
	for i in range(3):
		var cls = CLASSES[rng.randi() % CLASSES.size()]
		var names = ["Aldric", "Bryn", "Cael", "Dara", "Ewan", "Faye", "Gwen", "Hale", "Iris", "Jorn"]
		var nm = names[rng.randi() % names.size()]
		recruit_pool.append({"name": nm, "cls": cls, "cost": 30 + i * 15})

func _add_hero(cls, nm):
	var h = {
		"name": nm, "cls": cls, "level": 1, "xp": 0, "xp_next": 30,
		"str": 5, "int": 5, "agi": 5, "vit": 5,
		"weapon": -1, "armor": -1, "accessory": -1,
		"injury": 0.0,
	}
	if cls == "warrior":
		h.str = 8; h.vit = 7
	elif cls == "mage":
		h.int = 9; h.vit = 4
	elif cls == "rogue":
		h.agi = 9; h.str = 6
	elif cls == "healer":
		h.int = 7; h.vit = 6
	heroes.append(h)
	return heroes.size() - 1

func _add_item(nm, slot_idx, power):
	var slot = ITEM_SLOTS[slot_idx]
	items.append({"name": nm, "slot": slot, "power": power, "assigned": -1})

func _hero_power(h):
	var p = h.str + h.int + h.agi + h.vit + h.level * 3
	for k in ["weapon", "armor", "accessory"]:
		var idx = h[k]
		if idx >= 0 and idx < items.size():
			p += items[idx].power * 2
	return p

func _party_power():
	var p = 0
	for i in party:
		if i < heroes.size():
			p += _hero_power(heroes[i])
	return p

func _start_quest(dungeon_idx):
	if party.size() == 0:
		_show_message("Select heroes for the party first!")
		return
	quest_active = true
	quest_dungeon = dungeon_idx
	quest_duration = DUNGEONS[dungeon_idx].dur
	quest_timer = 0.0
	state = "guild"

func _complete_quest():
	quest_active = false
	var d = DUNGEONS[quest_dungeon]
	var power = _party_power()
	var success = power >= d.power
	var gold_gain = d.gold if success else int(d.gold * 0.3)
	var xp_gain = d.xp if success else int(d.xp * 0.3)
	gold += gold_gain
	reputation = min(rep_max, reputation + (d.tier * 8.0 if success else 2.0))
	var loot = []
	if success and rng.randf() < 0.7:
		var idx = rng.randi() % ITEM_NAMES.size()
		var pw = d.tier + rng.randi() % 3
		_add_item(ITEM_NAMES[idx], idx, pw)
		loot.append(ITEM_NAMES[idx])
	var levelups = []
	for i in party:
		if i < heroes.size():
			var h = heroes[i]
			h.xp += xp_gain
			while h.xp >= h.xp_next:
				h.xp -= h.xp_next
				h.level += 1
				h.xp_next = int(h.xp_next * 1.4)
				h.str += 1; h.int += 1; h.agi += 1; h.vit += 1
				levelups.append(h.name)
			if not success and rng.randf() < 0.3:
				h.injury = 5.0
	result_data = {
		"success": success, "gold": gold_gain, "xp": xp_gain,
		"loot": loot, "levelups": levelups, "dungeon": d.name,
	}
	state = "result"
	party.clear()

func _prestige():
	generation += 1
	reputation = 0.0
	heroes.clear()
	party.clear()
	selected_hero = -1
	_refresh_recruit_pool()
	_show_message("Generation %d begins! Heroes level faster." % generation)

func _show_message(m):
	message = m
	message_timer = 3.0

func _process(delta):
	time += delta
	if message_timer > 0:
		message_timer -= delta
	if quest_active:
		quest_timer += delta
		if quest_timer >= quest_duration:
			_complete_quest()
	queue_redraw()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventMouseMotion:
		_handle_hover(event.position)

func _handle_key(k):
	if k == KEY_ESCAPE:
		if state == "result":
			state = "guild"
		elif state == "guild":
			state = "title"
		return
	if state == "title" and (k == KEY_ENTER or k == KEY_SPACE):
		state = "guild"
	elif state == "result" and (k == KEY_ENTER or k == KEY_SPACE):
		state = "guild"
	elif state == "guild":
		if k >= KEY_1 and k <= KEY_4:
			var idx = k - KEY_1
			if idx < heroes.size():
				if idx in party:
					party.erase(idx)
				else:
					if party.size() < 4:
						party.append(idx)
		elif k == KEY_Q:
			if selected_dungeon >= 0:
				_start_quest(selected_dungeon)
		elif k == KEY_R:
			_try_recruit(0)
		elif k == KEY_P:
			if reputation >= rep_max:
				_prestige()

func _handle_click(pos):
	if state == "title":
		if Rect2(490, 480, 300, 80).has_point(pos):
			state = "guild"
		return
	if state == "result":
		if Rect2(490, 600, 300, 70).has_point(pos):
			state = "guild"
		return
	if state == "guild":
		# Recruit buttons
		for i in range(recruit_pool.size()):
			var r = Rect2(40, 200 + i * 90, 260, 80)
			if r.has_point(pos):
				_try_recruit(i)
				return
		# Hero cards
		for i in range(heroes.size()):
			var r = Rect2(340 + (i % 4) * 220, 200 + (i / 4) * 130, 200, 115)
			if r.has_point(pos):
				selected_hero = i
				if i in party:
					party.erase(i)
				elif party.size() < 4:
					party.append(i)
				return
		# Dungeon buttons
		for i in range(DUNGEONS.size()):
			var r = Rect2(340 + i * 220, 480, 200, 100)
			if r.has_point(pos):
				selected_dungeon = i
				return
		# Dispatch
		if Rect2(340, 600, 200, 60).has_point(pos):
			if selected_dungeon >= 0 and not quest_active:
				_start_quest(selected_dungeon)
			return
		# Prestige
		if Rect2(1000, 600, 240, 60).has_point(pos):
			if reputation >= rep_max:
				_prestige()
			return
		# Items
		for i in range(items.size()):
			var r = Rect2(40, 480 + i * 40, 260, 36)
			if r.has_point(pos):
				selected_item = i
				return

func _handle_hover(pos):
	hover_item = -1
	hover_hero = -1
	for i in range(items.size()):
		if Rect2(40, 480 + i * 40, 260, 36).has_point(pos):
			hover_item = i
	for i in range(heroes.size()):
		if Rect2(340 + (i % 4) * 220, 200 + (i / 4) * 130, 200, 115).has_point(pos):
			hover_hero = i

func _try_recruit(idx):
	if idx >= recruit_pool.size():
		return
	var r = recruit_pool[idx]
	if gold < r.cost:
		_show_message("Not enough gold!")
		return
	gold -= r.cost
	_add_hero(r.cls, r.name)
	recruit_pool.remove_at(idx)
	_show_message("%s the %s joined the guild!" % [r.name, r.cls])

func _draw():
	var f = font
	if state == "title":
		_draw_title(f)
	elif state == "guild":
		_draw_guild(f)
	elif state == "result":
		_draw_result(f)

func _draw_title(f):
	draw_texture_rect(SVG_HALL, Rect2(0, 0, 1280, 720), false)
	RenderKit.draw_title(self, time)
	draw_string(f, Vector2(340, 300), "IDLE DUNGEON GUILD", HORIZONTAL_ALIGNMENT_CENTER, 600, 64, Color(0.95, 0.82, 0.5))
	draw_string(f, Vector2(340, 360), "Recruit heroes. Send quests. Build a legend.", HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(0.85, 0.75, 0.6))
	var btn = Rect2(490, 480, 300, 80)
	RenderKit.draw_button(self, btn, true)
	draw_string(f, Vector2(490, 530), "ENTER GUILD", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color(0.15, 0.1, 0.05))
	draw_string(f, Vector2(490, 680), "Press ENTER or click to begin", HORIZONTAL_ALIGNMENT_CENTER, 300, 22, Color(0.7, 0.6, 0.45))

func _draw_guild(f):
	draw_texture_rect(SVG_HALL, Rect2(0, 0, 1280, 720), false)
	RenderKit.draw_top_bar(self)
	draw_string(f, Vector2(20, 40), "Guild Hall", HORIZONTAL_ALIGNMENT_LEFT, 300, 30, Color(0.95, 0.82, 0.5))
	draw_string(f, Vector2(400, 40), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, 200, 26, Color(0.95, 0.85, 0.4))
	draw_string(f, Vector2(620, 40), "Gen %d" % generation, HORIZONTAL_ALIGNMENT_LEFT, 150, 26, Color(0.8, 0.75, 0.65))
	# Reputation meter
	RenderKit.draw_meter(self, Rect2(800, 18, 460, 30), reputation / rep_max, false)
	draw_string(f, Vector2(800, 42), "Reputation %d/%d" % [int(reputation), int(rep_max)], HORIZONTAL_ALIGNMENT_LEFT, 460, 20, Color(0.95, 0.85, 0.6))
	# Recruit panel
	RenderKit.draw_panel(self, Rect2(20, 70, 300, 380))
	draw_string(f, Vector2(40, 105), "RECRUIT", HORIZONTAL_ALIGNMENT_LEFT, 260, 26, Color(0.95, 0.82, 0.5))
	for i in range(recruit_pool.size()):
		var r = recruit_pool[i]
		var rect = Rect2(40, 200 + i * 90, 260, 80)
		RenderKit.draw_button(self, rect, gold >= r.cost)
		draw_string(f, Vector2(50, 230 + i * 90), r.name, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.15, 0.1, 0.05))
		draw_string(f, Vector2(50, 258 + i * 90), "%s  -  %d gold" % [r.cls.capitalize(), r.cost], HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color(0.3, 0.2, 0.1))
	# Hero roster
	draw_string(f, Vector2(340, 105), "HEROES (click to toggle party)", HORIZONTAL_ALIGNMENT_LEFT, 600, 24, Color(0.95, 0.82, 0.5))
	for i in range(heroes.size()):
		var h = heroes[i]
		var rect = Rect2(340 + (i % 4) * 220, 200 + (i / 4) * 130, 200, 115)
		var in_party = i in party
		RenderKit.draw_card(self, rect, in_party)
		var tex = _hero_tex(h.cls)
		draw_texture_rect(tex, Rect2(rect.position.x + 10, rect.position.y + 10, 60, 80), false)
		draw_string(f, Vector2(rect.position.x + 78, rect.position.y + 30), h.name, HORIZONTAL_ALIGNMENT_LEFT, 120, 22, Color(0.95, 0.85, 0.6))
		draw_string(f, Vector2(rect.position.x + 78, rect.position.y + 55), "Lv %d %s" % [h.level, h.cls.capitalize()], HORIZONTAL_ALIGNMENT_LEFT, 120, 18, Color(0.8, 0.75, 0.65))
		draw_string(f, Vector2(rect.position.x + 78, rect.position.y + 78), "PWR %d" % _hero_power(h), HORIZONTAL_ALIGNMENT_LEFT, 120, 18, Color(0.9, 0.7, 0.4))
		if in_party:
			draw_string(f, Vector2(rect.position.x + 10, rect.position.y + 108), "IN PARTY", HORIZONTAL_ALIGNMENT_LEFT, 180, 16, Color(0.4, 0.9, 0.4))
	# Dungeon board
	draw_texture_rect(SVG_BOARD, Rect2(340, 340, 420, 130), false)
	draw_string(f, Vector2(360, 375), "QUEST BOARD", HORIZONTAL_ALIGNMENT_LEFT, 380, 24, Color(0.95, 0.82, 0.5))
	for i in range(DUNGEONS.size()):
		var d = DUNGEONS[i]
		var rect = Rect2(340 + i * 220, 480, 200, 100)
		var sel = i == selected_dungeon
		RenderKit.draw_button(self, rect, sel)
		draw_string(f, Vector2(rect.position.x + 10, rect.position.y + 28), d.name, HORIZONTAL_ALIGNMENT_LEFT, 180, 20, Color(0.15, 0.1, 0.05))
		draw_string(f, Vector2(rect.position.x + 10, rect.position.y + 52), "Tier %d  PWR %d" % [d.tier, d.power], HORIZONTAL_ALIGNMENT_LEFT, 180, 18, Color(0.3, 0.2, 0.1))
		draw_string(f, Vector2(rect.position.x + 10, rect.position.y + 76), "%ds  %dg" % [int(d.dur), d.gold], HORIZONTAL_ALIGNMENT_LEFT, 180, 18, Color(0.3, 0.2, 0.1))
	# Dispatch button
	var dispatch_rect = Rect2(340, 600, 200, 60)
	RenderKit.draw_button(self, dispatch_rect, selected_dungeon >= 0 and not quest_active)
	draw_string(f, Vector2(340, 638), "DISPATCH", HORIZONTAL_ALIGNMENT_CENTER, 200, 26, Color(0.15, 0.1, 0.05))
	# Party power
	draw_string(f, Vector2(560, 638), "Party PWR: %d" % _party_power(), HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.95, 0.85, 0.6))
	# Quest progress
	if quest_active:
		var prog = quest_timer / quest_duration
		RenderKit.draw_meter(self, Rect2(340, 670, 400, 24), prog, false)
		draw_string(f, Vector2(340, 692), "Quest in progress... %d%%" % int(prog * 100), HORIZONTAL_ALIGNMENT_LEFT, 400, 18, Color(0.95, 0.85, 0.6))
	# Prestige
	var prestige_rect = Rect2(1000, 600, 240, 60)
	RenderKit.draw_button(self, prestige_rect, reputation >= rep_max)
	draw_string(f, Vector2(1000, 638), "NEW GENERATION", HORIZONTAL_ALIGNMENT_CENTER, 240, 22, Color(0.15, 0.1, 0.05))
	# Equipment rack
	RenderKit.draw_panel(self, Rect2(20, 460, 300, 240))
	draw_string(f, Vector2(40, 490), "EQUIPMENT RACK", HORIZONTAL_ALIGNMENT_LEFT, 260, 22, Color(0.95, 0.82, 0.5))
	for i in range(min(items.size(), 5)):
		var it = items[i]
		var rect = Rect2(40, 500 + i * 38, 260, 34)
		var sel = i == selected_item
		RenderKit.draw_card(self, rect, sel)
		draw_string(f, Vector2(50, 524 + i * 38), "%s +%d" % [it.name, it.power], HORIZONTAL_ALIGNMENT_LEFT, 240, 18, Color(0.9, 0.85, 0.7))
	# Message
	if message_timer > 0:
		draw_string(f, Vector2(340, 160), message, HORIZONTAL_ALIGNMENT_LEFT, 600, 24, Color(1, 0.9, 0.4))

func _draw_result(f):
	RenderKit.draw_result_backdrop(self, time)
	RenderKit.draw_panel(self, Rect2(340, 100, 600, 500))
	draw_string(f, Vector2(340, 160), "QUEST COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, 600, 40, Color(0.95, 0.82, 0.5))
	var d = result_data
	if d.get("success", false):
		draw_string(f, Vector2(340, 220), "Victory in %s!" % d.get("dungeon", ""), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.5, 0.9, 0.5))
	else:
		draw_string(f, Vector2(340, 220), "Defeated in %s..." % d.get("dungeon", ""), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.9, 0.4, 0.4))
	draw_string(f, Vector2(340, 280), "Gold: +%d" % d.get("gold", 0), HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(0.95, 0.85, 0.4))
	draw_string(f, Vector2(340, 320), "XP: +%d" % d.get("xp", 0), HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(0.6, 0.8, 1.0))
	var loot = d.get("loot", [])
	if loot.size() > 0:
		draw_string(f, Vector2(340, 370), "Loot: %s" % ", ".join(loot), HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.9, 0.7, 0.4))
	var lvls = d.get("levelups", [])
	if lvls.size() > 0:
		draw_string(f, Vector2(340, 420), "Level Up: %s" % ", ".join(lvls), HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.5, 0.9, 0.5))
	var btn = Rect2(490, 600, 300, 70)
	RenderKit.draw_button(self, btn, true)
	draw_string(f, Vector2(490, 645), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color(0.15, 0.1, 0.05))

func _hero_tex(cls):
	if cls == "warrior":
		return SVG_WARRIOR
	elif cls == "mage":
		return SVG_MAGE
	elif cls == "rogue":
		return SVG_ROGUE
	return SVG_HEALER