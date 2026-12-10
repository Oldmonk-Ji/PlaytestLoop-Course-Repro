extends Node2D

const FONT_PATH = "res://assets/authored/press.svg"
const PRESS_TEX = preload("res://assets/authored/press.svg")
const REPORTER_TEX = preload("res://assets/authored/reporter.svg")
const STORY_TEX = preload("res://assets/authored/story.svg")
const EDITION_TEX = preload("res://assets/authored/edition.svg")

const PAL = {
	"bg": Color("#1b1f2a"),
	"panel": Color("#232838"),
	"panel2": Color("#2b3142"),
	"ink": Color("#141821"),
	"paper": Color("#f6efdc"),
	"paper2": Color("#e2d6b8"),
	"gold": Color("#e8c96a"),
	"gold2": Color("#c9a24a"),
	"text": Color("#e8e2d0"),
	"dim": Color("#8a94a6"),
	"good": Color("#6fbf73"),
	"bad": Color("#d96a5a"),
	"warn": Color("#e0a84a"),
	"blue": Color("#5b8fb0"),
}

const TOPICS = ["Politics", "Crime", "Business", "Science", "Sports", "Culture"]
const TOPIC_COLORS = {
	"Politics": Color("#c96a5a"),
	"Crime": Color("#8a6ab0"),
	"Business": Color("#5b8fb0"),
	"Science": Color("#5bb08a"),
	"Sports": Color("#e0a84a"),
	"Culture": Color("#d96a9a"),
}

const REPORTER_NAMES = ["Mara Voss", "Theo Kwan", "Ines Rook", "Dax Holloway", "Priya Sen", "Otto Brandt"]
const REPORTER_SPECS = ["Politics", "Crime", "Business", "Science", "Sports", "Culture"]

const STORY_TITLES = [
	"Mayor's secret land deal",
	"Port heist leaves no prints",
	"Steelworks buyout rumors",
	"Lab claims cold fusion",
	"Underdog team's miracle run",
	"Gallery forgery scandal",
	"Council budget leak",
	"Night market extortion",
	"Bank merger on the rocks",
	"Comet sighting disputed",
	"Stadium funding probe",
	"Opera star's sudden exit",
	"Water board corruption",
	"Smuggling ring busted",
	"Startup unicorn collapse",
	"New antibiotic discovered",
	"Referee bribery tape",
	"Street artist unmasked",
]

var state = "title"
var t = 0.0
var rng = RandomNumberGenerator.new()
var scenario = ""

var edition = 1
var max_editions = 20
var money = 500
var reputation = 50
var subscribers = 1000
var accuracy_total = 0.0
var accuracy_count = 0
var last_summary = {}

var reporters = []
var leads = []
var edition_slots = []  # {story, slot}
var selected_lead = -1
var selected_reporter = -1
var selected_mode = "fast"
var message = ""
var message_timer = 0.0
var day_timer = 0.0
var day_length = 30.0
var leads_spawned = 0
var leads_target = 4
var factcheck_level = 0
var coverage_level = 0
var hire_cost = 250
var factcheck_cost = 300
var coverage_cost = 350

var buttons = []

func _ready():
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	setup_reporters()
	if scenario == "play":
		start_game()
	elif scenario == "late":
		start_game()
		edition = 12
		money = 900
		reputation = 62
		subscribers = 2400
		factcheck_level = 2
		coverage_level = 1
		spawn_leads(5)
	elif scenario == "summary":
		start_game()
		edition = 3
		last_summary = {"edition": 3, "published": 3, "accuracy": 0.72, "readers": 180, "profit": 240, "errors": 1}
		state = "summary"
	elif scenario == "title":
		state = "title"
	else:
		state = "title"

func setup_reporters():
	reporters.clear()
	for i in range(4):
		reporters.append({
			"name": REPORTER_NAMES[i],
			"spec": REPORTER_SPECS[i],
			"reliability": 0.6 + 0.08 * i,
			"busy": false,
			"story": -1,
		})

func start_game():
	state = "desk"
	edition = 1
	money = 500
	reputation = 50
	subscribers = 1000
	accuracy_total = 0.0
	accuracy_count = 0
	factcheck_level = 0
	coverage_level = 0
	edition_slots.clear()
	leads.clear()
	spawn_leads(4)
	day_timer = 0.0
	message = "Assign reporters to leads. Publish when ready."
	message_timer = 3.0

func spawn_leads(n):
	for i in range(n):
		if leads.size() >= 6:
			break
		var topic = TOPICS[rng.randi() % TOPICS.size()]
		var title = STORY_TITLES[rng.randi() % STORY_TITLES.size()]
		var complexity = 1 + rng.randi() % 3 + int(edition / 6)
		var urgency = 1 + rng.randi() % 3
		var impact = 1 + rng.randi() % 3 + int(edition / 8)
		leads.append({
			"title": title,
			"topic": topic,
			"complexity": complexity,
			"urgency": urgency,
			"impact": impact,
			"assigned": -1,
			"progress": 0.0,
			"mode": "",
			"done": false,
			"error": false,
			"quality": 0.0,
		})
		leads_spawned += 1

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if state == "desk":
		day_timer += delta
		update_assignments(delta)
		if day_timer > day_length and leads.size() < 6:
			day_timer = 0.0
			spawn_leads(1)
	queue_redraw()

func update_assignments(delta):
	for i in range(leads.size()):
		var lead = leads[i]
		if lead["assigned"] >= 0 and not lead["done"]:
			var rep = reporters[lead["assigned"]]
			var speed = 1.0
			if lead["mode"] == "fast":
				speed = 1.6
			else:
				speed = 0.7
			var spec_bonus = 1.0
			if rep["spec"] == lead["topic"]:
				spec_bonus = 1.4
			lead["progress"] += delta * speed * spec_bonus / (lead["complexity"] * 2.0)
			if lead["progress"] >= 1.0:
				lead["progress"] = 1.0
				lead["done"] = true
				rep["busy"] = false
				rep["story"] = -1
				var err_chance = 0.0
				if lead["mode"] == "fast":
					err_chance = 0.45 - factcheck_level * 0.1
				else:
					err_chance = 0.12 - factcheck_level * 0.05
				err_chance -= (rep["reliability"] - 0.6) * 0.3
				err_chance = clamp(err_chance, 0.02, 0.7)
				lead["error"] = rng.randf() < err_chance
				lead["quality"] = 1.0 - err_chance
				message = "%s filed: %s" % [rep["name"], lead["title"]]
				message_timer = 2.5

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_click(event.position)

func handle_key(k):
	if state == "title":
		if k == KEY_ENTER or k == KEY_SPACE:
			start_game()
	elif state == "desk":
		if k == KEY_1:
			selected_mode = "fast"
		elif k == KEY_2:
			selected_mode = "deep"
		elif k == KEY_ENTER or k == KEY_SPACE:
			publish_edition()
		elif k == KEY_ESCAPE:
			state = "title"
	elif state == "summary":
		if k == KEY_ENTER or k == KEY_SPACE:
			next_edition()
	elif state == "gameover":
		if k == KEY_ENTER or k == KEY_SPACE:
			state = "title"

func handle_click(pos):
	if state == "title":
		if Rect2(490, 480, 300, 70).has_point(pos):
			start_game()
		return
	if state == "summary":
		if Rect2(490, 600, 300, 60).has_point(pos):
			next_edition()
		return
	if state == "gameover":
		if Rect2(490, 560, 300, 60).has_point(pos):
			state = "title"
		return
	if state != "desk":
		return
	# Lead cards
	for i in range(leads.size()):
		var r = lead_rect(i)
		if r.has_point(pos):
			selected_lead = i
			return
	# Reporter cards
	for i in range(reporters.size()):
		var r = reporter_rect(i)
		if r.has_point(pos):
			selected_reporter = i
			try_assign()
			return
	# Mode buttons
	if Rect2(40, 620, 140, 50).has_point(pos):
		selected_mode = "fast"
		return
	if Rect2(190, 620, 140, 50).has_point(pos):
		selected_mode = "deep"
		return
	# Publish
	if Rect2(1000, 620, 240, 60).has_point(pos):
		publish_edition()
		return
	# Hire
	if Rect2(1000, 540, 240, 60).has_point(pos):
		hire_reporter()
		return
	# Factcheck
	if Rect2(1000, 460, 240, 60).has_point(pos):
		upgrade_factcheck()
		return
	# Coverage
	if Rect2(1000, 380, 240, 60).has_point(pos):
		upgrade_coverage()
		return

func try_assign():
	if selected_lead < 0 or selected_lead >= leads.size():
		return
	if selected_reporter < 0 or selected_reporter >= reporters.size():
		return
	var lead = leads[selected_lead]
	var rep = reporters[selected_reporter]
	if lead["done"] or lead["assigned"] >= 0:
		message = "Story already assigned or done."
		message_timer = 2.0
		return
	if rep["busy"]:
		message = "%s is busy." % rep["name"]
		message_timer = 2.0
		return
	lead["assigned"] = selected_reporter
	lead["mode"] = selected_mode
	lead["progress"] = 0.0
	rep["busy"] = true
	rep["story"] = selected_lead
	message = "%s on %s (%s)" % [rep["name"], lead["title"], selected_mode]
	message_timer = 2.5
	selected_lead = -1
	selected_reporter = -1

func hire_reporter():
	if money < hire_cost:
		message = "Not enough money to hire."
		message_timer = 2.0
		return
	if reporters.size() >= 6:
		message = "Newsroom is full."
		message_timer = 2.0
		return
	money -= hire_cost
	var idx = reporters.size()
	reporters.append({
		"name": REPORTER_NAMES[idx],
		"spec": REPORTER_SPECS[idx],
		"reliability": 0.55 + 0.05 * idx,
		"busy": false,
		"story": -1,
	})
	hire_cost += 100
	message = "Hired %s!" % REPORTER_NAMES[idx]
	message_timer = 2.5

func upgrade_factcheck():
	if money < factcheck_cost:
		message = "Not enough money."
		message_timer = 2.0
		return
	if factcheck_level >= 3:
		message = "Fact-check maxed."
		message_timer = 2.0
		return
	money -= factcheck_cost
	factcheck_level += 1
	factcheck_cost += 150
	message = "Fact-check upgraded to Lv %d" % factcheck_level
	message_timer = 2.5

func upgrade_coverage():
	if money < coverage_cost:
		message = "Not enough money."
		message_timer = 2.0
		return
	if coverage_level >= 3:
		message = "Coverage maxed."
		message_timer = 2.0
		return
	money -= coverage_cost
	coverage_level += 1
	coverage_cost += 150
	message = "Coverage expanded to Lv %d" % coverage_level
	message_timer = 2.5

func publish_edition():
	var done_stories = []
	for i in range(leads.size()):
		if leads[i]["done"]:
			done_stories.append(leads[i])
	if done_stories.size() == 0:
		message = "No completed stories to publish!"
		message_timer = 2.5
		return
	done_stories.sort_custom(func(a, b): return a["impact"] > b["impact"])
	var published = 0
	var errors = 0
	var reader_gain = 0
	var revenue = 0
	var acc_sum = 0.0
	for i in range(done_stories.size()):
		var s = done_stories[i]
		var slot = "front" if i == 0 else ("inside" if i < 3 else "buried")
		var slot_mult = 1.0
		if slot == "front":
			slot_mult = 1.5
		elif slot == "inside":
			slot_mult = 1.0
		else:
			slot_mult = 0.5
		var impact = s["impact"] * slot_mult
		if s["error"]:
			errors += 1
			reputation -= 3
			reader_gain -= 20
		else:
			reputation += 2
			reader_gain += int(impact * 40)
		acc_sum += s["quality"]
		revenue += int(impact * 30)
		published += 1
	accuracy_total += acc_sum / max(1, published)
	accuracy_count += 1
	reputation = clamp(reputation, 0, 100)
	subscribers += reader_gain
	subscribers = max(100, subscribers)
	var ad_revenue = int(subscribers * 0.08)
	var total_revenue = revenue + ad_revenue
	var costs = 80 + reporters.size() * 30
	var profit = total_revenue - costs
	money += profit
	last_summary = {
		"edition": edition,
		"published": published,
		"accuracy": acc_sum / max(1, published),
		"readers": reader_gain,
		"profit": profit,
		"errors": errors,
	}
	state = "summary"

func next_edition():
	edition += 1
	if edition > max_editions:
		state = "gameover"
		return
	if money < 0:
		state = "gameover"
		return
	leads.clear()
	edition_slots.clear()
	selected_lead = -1
	selected_reporter = -1
	day_timer = 0.0
	spawn_leads(3 + coverage_level)
	state = "desk"
	message = "Edition %d — new leads on the wire." % edition
	message_timer = 3.0

func lead_rect(i):
	return Rect2(40, 130 + i * 78, 560, 70)

func reporter_rect(i):
	return Rect2(640, 130 + i * 78, 320, 70)

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		draw_title(font)
	elif state == "desk":
		draw_desk(font)
	elif state == "summary":
		draw_summary(font)
	elif state == "gameover":
		draw_gameover(font)

func draw_title(font):
	draw_rect(Rect2(0, 0, 1280, 720), PAL["bg"])
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.12, 0.16, 0.5))
	draw_texture_rect(PRESS_TEX, Rect2(320, 60, 640, 420), false)
	draw_string(font, Vector2(0, 540), "NEWS EDITOR", HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, PAL["gold"])
	draw_string(font, Vector2(0, 590), "Deadline Edition", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, PAL["text"])
	var btn = Rect2(490, 480, 300, 70)
	draw_rect(btn, PAL["gold2"])
	draw_rect(btn, PAL["gold"], false, 3)
	draw_string(font, Vector2(btn.position.x, btn.position.y + 46), "START PRESS", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 30, PAL["ink"])
	draw_string(font, Vector2(0, 680), "Press ENTER or click to begin", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, PAL["dim"])

func draw_desk(font):
	draw_rect(Rect2(0, 0, 1280, 720), PAL["bg"])
	# Top bar
	draw_rect(Rect2(0, 0, 1280, 100), PAL["panel"])
	draw_rect(Rect2(0, 98, 1280, 4), PAL["gold2"])
	draw_string(font, Vector2(30, 42), "THE DAILY PRESS", HORIZONTAL_ALIGNMENT_LEFT, 400, 30, PAL["gold"])
	draw_string(font, Vector2(30, 78), "Edition %d / %d" % [edition, max_editions], HORIZONTAL_ALIGNMENT_LEFT, 300, 22, PAL["text"])
	draw_string(font, Vector2(400, 42), "Money: $%d" % money, HORIZONTAL_ALIGNMENT_LEFT, 250, 24, PAL["good"] if money >= 0 else PAL["bad"])
	draw_string(font, Vector2(400, 78), "Reputation: %d" % reputation, HORIZONTAL_ALIGNMENT_LEFT, 250, 22, PAL["text"])
	draw_string(font, Vector2(680, 42), "Subscribers: %d" % subscribers, HORIZONTAL_ALIGNMENT_LEFT, 300, 24, PAL["text"])
	draw_string(font, Vector2(680, 78), "Fact-check Lv %d  |  Coverage Lv %d" % [factcheck_level, coverage_level], HORIZONTAL_ALIGNMENT_LEFT, 400, 20, PAL["dim"])
	# Rep bar
	var rep_ratio = reputation / 100.0
	draw_rect(Rect2(1000, 30, 240, 20), PAL["ink"])
	draw_rect(Rect2(1000, 30, 240 * rep_ratio, 20), PAL["good"] if rep_ratio > 0.4 else PAL["bad"])
	draw_string(font, Vector2(1000, 78), "Reputation", HORIZONTAL_ALIGNMENT_LEFT, 240, 18, PAL["dim"])
	# Leads header
	draw_string(font, Vector2(40, 120), "STORY LEADS", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, PAL["gold"])
	draw_string(font, Vector2(640, 120), "REPORTERS", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, PAL["gold"])
	# Leads
	for i in range(leads.size()):
		var lead = leads[i]
		var r = lead_rect(i)
		var bg = PAL["panel2"]
		if i == selected_lead:
			bg = Color("#3a4560")
		draw_rect(r, bg)
		draw_rect(r, PAL["gold2"] if i == selected_lead else PAL["dim"], false, 2)
		var tc = TOPIC_COLORS.get(lead["topic"], PAL["dim"])
		draw_rect(Rect2(r.position.x, r.position.y, 8, r.size.y), tc)
		draw_string(font, Vector2(r.position.x + 18, r.position.y + 26), lead["title"], HORIZONTAL_ALIGNMENT_LEFT, 400, 20, PAL["text"])
		draw_string(font, Vector2(r.position.x + 18, r.position.y + 52), "%s  Cx%d  Urg%d  Imp%d" % [lead["topic"], lead["complexity"], lead["urgency"], lead["impact"]], HORIZONTAL_ALIGNMENT_LEFT, 400, 16, PAL["dim"])
		if lead["assigned"] >= 0:
			var rep = reporters[lead["assigned"]]
			draw_string(font, Vector2(r.position.x + 380, r.position.y + 26), rep["name"], HORIZONTAL_ALIGNMENT_LEFT, 180, 16, PAL["blue"])
			draw_rect(Rect2(r.position.x + 380, r.position.y + 40, 160, 12), PAL["ink"])
			draw_rect(Rect2(r.position.x + 380, r.position.y + 40, 160 * lead["progress"], 12), PAL["good"] if not lead["done"] else PAL["gold"])
			if lead["done"]:
				var status = "ERROR" if lead["error"] else "CLEAN"
				draw_string(font, Vector2(r.position.x + 380, r.position.y + 66), status, HORIZONTAL_ALIGNMENT_LEFT, 180, 14, PAL["bad"] if lead["error"] else PAL["good"])
	# Reporters
	for i in range(reporters.size()):
		var rep = reporters[i]
		var r = reporter_rect(i)
		var bg = PAL["panel2"]
		if i == selected_reporter:
			bg = Color("#3a4560")
		draw_rect(r, bg)
		draw_rect(r, PAL["gold2"] if i == selected_reporter else PAL["dim"], false, 2)
		var tc = TOPIC_COLORS.get(rep["spec"], PAL["dim"])
		draw_rect(Rect2(r.position.x, r.position.y, 8, r.size.y), tc)
		draw_string(font, Vector2(r.position.x + 18, r.position.y + 28), rep["name"], HORIZONTAL_ALIGNMENT_LEFT, 250, 20, PAL["text"])
		draw_string(font, Vector2(r.position.x + 18, r.position.y + 54), "%s  Rel %d%%" % [rep["spec"], int(rep["reliability"] * 100)], HORIZONTAL_ALIGNMENT_LEFT, 250, 16, PAL["dim"])
		if rep["busy"]:
			draw_string(font, Vector2(r.position.x + 220, r.position.y + 28), "BUSY", HORIZONTAL_ALIGNMENT_LEFT, 100, 16, PAL["warn"])
		else:
			draw_string(font, Vector2(r.position.x + 220, r.position.y + 28), "FREE", HORIZONTAL_ALIGNMENT_LEFT, 100, 16, PAL["good"])
	# Mode buttons
	draw_string(font, Vector2(40, 610), "Coverage mode:", HORIZONTAL_ALIGNMENT_LEFT, 200, 18, PAL["dim"])
	var fast_btn = Rect2(40, 620, 140, 50)
	var deep_btn = Rect2(190, 620, 140, 50)
	draw_rect(fast_btn, PAL["gold2"] if selected_mode == "fast" else PAL["panel2"])
	draw_rect(fast_btn, PAL["gold"] if selected_mode == "fast" else PAL["dim"], false, 2)
	draw_string(font, Vector2(fast_btn.position.x, fast_btn.position.y + 32), "1: FAST", HORIZONTAL_ALIGNMENT_CENTER, fast_btn.size.x, 20, PAL["ink"] if selected_mode == "fast" else PAL["text"])
	draw_rect(deep_btn, PAL["gold2"] if selected_mode == "deep" else PAL["panel2"])
	draw_rect(deep_btn, PAL["gold"] if selected_mode == "deep" else PAL["dim"], false, 2)
	draw_string(font, Vector2(deep_btn.position.x, deep_btn.position.y + 32), "2: DEEP", HORIZONTAL_ALIGNMENT_CENTER, deep_btn.size.x, 20, PAL["ink"] if selected_mode == "deep" else PAL["text"])
	# Right panel buttons
	var hire_btn = Rect2(1000, 540, 240, 60)
	var fc_btn = Rect2(1000, 460, 240, 60)
	var cov_btn = Rect2(1000, 380, 240, 60)
	var pub_btn = Rect2(1000, 620, 240, 60)
	draw_rect(hire_btn, PAL["panel2"])
	draw_rect(hire_btn, PAL["dim"], false, 2)
	draw_string(font, Vector2(hire_btn.position.x, hire_btn.position.y + 26), "HIRE REPORTER", HORIZONTAL_ALIGNMENT_CENTER, hire_btn.size.x, 18, PAL["text"])
	draw_string(font, Vector2(hire_btn.position.x, hire_btn.position.y + 48), "$%d" % hire_cost, HORIZONTAL_ALIGNMENT_CENTER, hire_btn.size.x, 16, PAL["gold"])
	draw_rect(fc_btn, PAL["panel2"])
	draw_rect(fc_btn, PAL["dim"], false, 2)
	draw_string(font, Vector2(fc_btn.position.x, fc_btn.position.y + 26), "FACT-CHECK Lv%d" % factcheck_level, HORIZONTAL_ALIGNMENT_CENTER, fc_btn.size.x, 18, PAL["text"])
	draw_string(font, Vector2(fc_btn.position.x, fc_btn.position.y + 48), "$%d" % factcheck_cost, HORIZONTAL_ALIGNMENT_CENTER, fc_btn.size.x, 16, PAL["gold"])
	draw_rect(cov_btn, PAL["panel2"])
	draw_rect(cov_btn, PAL["dim"], false, 2)
	draw_string(font, Vector2(cov_btn.position.x, cov_btn.position.y + 26), "COVERAGE Lv%d" % coverage_level, HORIZONTAL_ALIGNMENT_CENTER, cov_btn.size.x, 18, PAL["text"])
	draw_string(font, Vector2(cov_btn.position.x, cov_btn.position.y + 48), "$%d" % coverage_cost, HORIZONTAL_ALIGNMENT_CENTER, cov_btn.size.x, 16, PAL["gold"])
	draw_rect(pub_btn, PAL["gold2"])
	draw_rect(pub_btn, PAL["gold"], false, 3)
	draw_string(font, Vector2(pub_btn.position.x, pub_btn.position.y + 38), "PUBLISH EDITION", HORIZONTAL_ALIGNMENT_CENTER, pub_btn.size.x, 22, PAL["ink"])
	# Message
	if message_timer > 0:
		draw_rect(Rect2(340, 680, 600, 34), PAL["panel"])
		draw_string(font, Vector2(340, 704), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 18, PAL["gold"])

func draw_summary(font):
	draw_rect(Rect2(0, 0, 1280, 720), PAL["bg"])
	draw_texture_rect(EDITION_TEX, Rect2(460, 40, 360, 240), false)
	draw_string(font, Vector2(0, 320), "EDITION %d SUMMARY" % last_summary.get("edition", 1), HORIZONTAL_ALIGNMENT_CENTER, 1280, 40, PAL["gold"])
	var y = 380
	var lines = [
		"Stories published: %d" % last_summary.get("published", 0),
		"Accuracy rate: %d%%" % int(last_summary.get("accuracy", 0) * 100),
		"Errors printed: %d" % last_summary.get("errors", 0),
		"Readership change: %+d" % last_summary.get("readers", 0),
		"Profit / Loss: $%+d" % last_summary.get("profit", 0),
	]
	for line in lines:
		draw_string(font, Vector2(0, y), line, HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, PAL["text"])
		y += 40
	var btn = Rect2(490, 600, 300, 60)
	draw_rect(btn, PAL["gold2"])
	draw_rect(btn, PAL["gold"], false, 3)
	draw_string(font, Vector2(btn.position.x, btn.position.y + 38), "NEXT EDITION", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 24, PAL["ink"])

func draw_gameover(font):
	draw_rect(Rect2(0, 0, 1280, 720), PAL["bg"])
	draw_texture_rect(PRESS_TEX, Rect2(320, 60, 640, 420), false)
	draw_string(font, Vector2(0, 540), "CAMPAIGN OVER", HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, PAL["gold"])
	draw_string(font, Vector2(0, 590), "Final reputation: %d  |  Subscribers: %d" % [reputation, subscribers], HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, PAL["text"])
	var btn = Rect2(490, 560, 300, 60)
	draw_rect(btn, PAL["gold2"])
	draw_rect(btn, PAL["gold"], false, 3)
	draw_string(font, Vector2(btn.position.x, btn.position.y + 38), "RETURN TO TITLE", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 22, PAL["ink"])