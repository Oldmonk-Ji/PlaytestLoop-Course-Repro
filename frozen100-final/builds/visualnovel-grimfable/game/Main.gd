extends Node2D

const FONT_SIZE = 24
const TITLE_SIZE = 64
const SUBTITLE_SIZE = 28
const CHOICE_SIZE = 26
const HUD_SIZE = 22

const COL_BG = Color("#0f0a18")
const COL_PANEL = Color("#1a1428")
const COL_PANEL_LIGHT = Color("#2d1f3d")
const COL_BORDER = Color("#8a6a4a")
const COL_BORDER_LIGHT = Color("#c4a060")
const COL_TEXT = Color("#e8dcc8")
const COL_TEXT_DIM = Color("#a09080")
const COL_ACCENT = Color("#c02848")
const COL_ACCENT_LIGHT = Color("#e84060")
const COL_GOLD = Color("#d4a040")
const COL_GREEN = Color("#4a8a4a")
const COL_BLUE = Color("#4a6a9a")

var forest_tex = preload("res://assets/authored/forest.svg")
var cottage_tex = preload("res://assets/authored/cottage.svg")
var knife_tex = preload("res://assets/authored/knife.svg")
var rose_tex = preload("res://assets/authored/rose.svg")

var font = null

var state = "title"
var current_scene = 0
var current_line = 0
var choices = []
var selected_choice = 0
var clues = []
var flags = {}
var ending_id = ""
var ending_title = ""
var ending_text = ""
var ending_color = COL_ACCENT
var fade_alpha = 0.0
var fade_target = 0.0
var time = 0.0
var examine_mode = false
var examine_hotspots = []
var examine_hover = -1
var examine_found = []
var scene_lines = []
var scene_bg = "forest"
var scene_char = ""
var scene_char_name = ""
var scene_char_color = COL_TEXT
var show_choices = false
var choice_prompt = ""
var transition_timer = 0.0
var pulse = 0.0
var clue_popup = ""
var clue_popup_timer = 0.0
var choice_flash = 0.0
var last_choice_text = ""

var scenes = {}

func _ready():
	font = ThemeDB.fallback_font
	_build_scenes()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "examine":
		_start_examine_scenario()
	elif scenario == "ending_truth":
		_start_ending_scenario("truth")
	elif scenario == "ending_grim":
		_start_ending_scenario("grim")
	elif scenario == "ending_escape":
		_start_ending_scenario("escape")
	elif scenario == "ending_subversion":
		_start_ending_scenario("subversion")
	else:
		state = "title"

func _build_scenes():
	scenes = {
		"opening": {
			"bg": "forest",
			"lines": [
				{"speaker": "", "text": "Once, in a wood that the maps forgot, there lived a girl whose name the storybooks would later change."},
				{"speaker": "", "text": "They called her Little Red, because the cloak her grandmother sewed was the color of a wound that would not close."},
				{"speaker": "Red", "text": "Grandmother's cottage is just past the thornline. She hasn't written in three weeks.", "color": COL_ACCENT_LIGHT},
				{"speaker": "", "text": "The trees lean close. Somewhere ahead, a woodcutter's axe bites into silence and does not let go."},
				{"speaker": "", "text": "You could go straight to the cottage. Or you could look closer at what the wood has left for you."},
			],
			"choices": [
				{"text": "Examine the wood before going on.", "action": "examine_wood"},
				{"text": "Go straight to Grandmother's cottage.", "action": "go_cottage"},
			],
			"prompt": "What do you do?",
		},
		"examine_wood": {
			"bg": "forest",
			"lines": [
				{"speaker": "", "text": "You kneel in the wet leaves. The wood is not empty. It is holding its breath."},
				{"speaker": "", "text": "A knife lies half-buried in the moss. The blade is clean, but the handle is dark with something that is not rain."},
				{"speaker": "Red", "text": "A woodcutter's knife. But there's no woodcutter. And the blood is old.", "color": COL_ACCENT_LIGHT},
				{"speaker": "", "text": "You pocket the knife. It is heavier than it should be."},
			],
			"clue": "bloody_knife",
			"choices": [
				{"text": "Follow the thornline to the cottage.", "action": "go_cottage"},
			],
			"prompt": "The wood has given you something. What now?",
		},
		"go_cottage": {
			"bg": "cottage",
			"lines": [
				{"speaker": "", "text": "The cottage squats at the edge of the clearing like a thing that has eaten and is waiting for dessert."},
				{"speaker": "", "text": "The door is ajar. Inside, a candle burns. Grandmother's chair is empty, but it is still warm."},
				{"speaker": "Red", "text": "Grandmother? It's me. It's Red.", "color": COL_ACCENT_LIGHT},
				{"speaker": "???", "text": "Come in, child. The door was never locked. Not for you.", "color": COL_GOLD},
				{"speaker": "", "text": "The voice is Grandmother's. Almost. There is a second voice underneath it, like a hand inside a glove."},
			],
			"choices": [
				{"text": "Step inside and sit by the fire.", "action": "sit_fire"},
				{"text": "Stay in the doorway. Ask who is speaking.", "action": "challenge_voice"},
			],
			"prompt": "The voice waits.",
		},
		"sit_fire": {
			"bg": "cottage",
			"lines": [
				{"speaker": "", "text": "You sit. The fire is too hot. The room smells of iron and roses."},
				{"speaker": "Grandmother", "text": "Such a good child. Such a good, obedient child. The story always liked you best that way.", "color": COL_GOLD},
				{"speaker": "Red", "text": "You're not her. Grandmother never called me obedient. She called me stubborn.", "color": COL_ACCENT_LIGHT},
				{"speaker": "Grandmother", "text": "Stories change, little one. The ones who tell them change them. And I have been telling this one for a very long time.", "color": COL_GOLD},
				{"speaker": "", "text": "The thing in the chair smiles with too many teeth. It is wearing Grandmother's face like a borrowed coat."},
			],
			"choices": [
				{"text": "Reach for the knife in your pocket.", "action": "knife_reveal", "requires": "bloody_knife"},
				{"text": "Ask what it wants.", "action": "ask_wants"},
				{"text": "Run for the door.", "action": "run_door"},
			],
			"prompt": "The fire crackles. The thing waits.",
		},
		"challenge_voice": {
			"bg": "cottage",
			"lines": [
				{"speaker": "Red", "text": "Grandmother's voice never shakes on the word 'child.' Who are you?", "color": COL_ACCENT_LIGHT},
				{"speaker": "", "text": "The candle gutters. The thing in the chair stands, and it is taller than the ceiling should allow."},
				{"speaker": "The Wolf", "text": "Clever. The story never liked clever girls. They were harder to swallow.", "color": COL_ACCENT},
				{"speaker": "", "text": "It sheds Grandmother's face like a snake sheds skin. Underneath is something older than the wood, older than the tale."},
				{"speaker": "The Wolf", "text": "I am the thing the story was built to hide. Every version needs a villain. I have been yours for three hundred years.", "color": COL_ACCENT},
			],
			"clue": "wolf_truth",
			"choices": [
				{"text": "Ask why it wore Grandmother's face.", "action": "ask_face"},
				{"text": "Demand to know where Grandmother is.", "action": "ask_grandmother"},
			],
			"prompt": "The Wolf waits. It has waited longer than you.",
		},
		"knife_reveal": {
			"bg": "cottage",
			"lines": [
				{"speaker": "", "text": "You draw the knife. The blade catches the firelight and the thing in the chair flinches."},
				{"speaker": "The Wolf", "text": "That blade. I know that blade. The woodcutter's. He was the first to try.", "color": COL_ACCENT},
				{"speaker": "Red", "text": "Try what?", "color": COL_ACCENT_LIGHT},
				{"speaker": "The Wolf", "text": "To end the story. To cut the page. He failed. The story grew back around him.", "color": COL_ACCENT},
				{"speaker": "", "text": "The Wolf's eyes are not cruel. They are tired. They are the eyes of something that has been playing a role for too long."},
			],
			"clue": "wolf_truth",
			"choices": [
				{"text": "Ask the Wolf what it wants.", "action": "ask_wants"},
				{"text": "Offer the Wolf the knife.", "action": "offer_knife"},
			],
			"prompt": "The blade trembles in your hand.",
		},
		"ask_wants": {
			"bg": "cottage",
			"lines": [
				{"speaker": "The Wolf", "text": "I want to stop. Three hundred years of being the monster in someone else's bedtime story. I want to be something else.", "color": COL_ACCENT},
				{"speaker": "Red", "text": "Then stop.", "color": COL_ACCENT_LIGHT},
				{"speaker": "The Wolf", "text": "I cannot. The story will not let me. Unless someone rewrites it. Unless someone chooses differently than the tale demands.", "color": COL_ACCENT},
				{"speaker": "", "text": "The fire pops. The cottage creaks. Somewhere in the wood, a page turns."},
			],
			"choices": [
				{"text": "Tell the Wolf you will rewrite the story with it.", "action": "rewrite_together"},
				{"text": "Tell the Wolf the story ends here, with you.", "action": "end_story"},
				{"text": "Ask where Grandmother really is.", "action": "ask_grandmother"},
			],
			"prompt": "The Wolf waits for your answer.",
		},
		"ask_face": {
			"bg": "cottage",
			"lines": [
				{"speaker": "The Wolf", "text": "Because she was kind to me. Once. Before the story made her the reward and me the punishment.", "color": COL_ACCENT},
				{"speaker": "The Wolf", "text": "She used to leave bread out for the wolves. The story turned that into a warning. 'Don't feed the wolves, children.' As if hunger were a crime.", "color": COL_ACCENT},
				{"speaker": "Red", "text": "Where is she now?", "color": COL_ACCENT_LIGHT},
				{"speaker": "The Wolf", "text": "Inside the story. Where all the ones who are done being told go. She is resting. She asked me to wear her face so you would not be afraid.", "color": COL_ACCENT},
			],
			"clue": "grandmother_rest",
			"choices": [
				{"text": "Ask the Wolf what it wants.", "action": "ask_wants"},
				{"text": "Ask to see Grandmother.", "action": "see_grandmother"},
			],
			"prompt": "The Wolf's borrowed face is very still.",
		},
		"ask_grandmother": {
			"bg": "cottage",
			"lines": [
				{"speaker": "The Wolf", "text": "She is where the story keeps the ones it is done with. Behind the page. Between the lines.", "color": COL_ACCENT},
				{"speaker": "Red", "text": "Can I reach her?", "color": COL_ACCENT_LIGHT},
				{"speaker": "The Wolf", "text": "Only if you stop reading. Only if you close the book. But the book does not like to be closed.", "color": COL_ACCENT},
			],
			"clue": "grandmother_rest",
			"choices": [
				{"text": "Ask to see Grandmother.", "action": "see_grandmother"},
				{"text": "Ask the Wolf what it wants.", "action": "ask_wants"},
			],
			"prompt": "The Wolf's eyes are very old.",
		},
		"see_grandmother": {
			"bg": "cottage",
			"lines": [
				{"speaker": "", "text": "The Wolf touches your forehead with a claw that is almost gentle. The cottage folds like a page."},
				{"speaker": "Grandmother", "text": "Red. You came. You always came. Even when the story said you shouldn't.", "color": COL_GOLD},
				{"speaker": "Red", "text": "Grandmother. I thought you were dead.", "color": COL_ACCENT_LIGHT},
				{"speaker": "Grandmother", "text": "I am done. There is a difference. The story used me up and put me on a shelf. But you are still being written, child. You can choose the ending.", "color": COL_GOLD},
				{"speaker": "Grandmother", "text": "The Wolf is not the villain. The story is. Remember that when it asks you to decide.", "color": COL_GOLD},
			],
			"clue": "grandmother_blessing",
			"choices": [
				{"text": "Return to the cottage and face the Wolf.", "action": "final_choice"},
			],
			"prompt": "The page turns back.",
		},
		"offer_knife": {
			"bg": "cottage",
			"lines": [
				{"speaker": "", "text": "You hold out the knife, handle first. The Wolf stares at it for a long time."},
				{"speaker": "The Wolf", "text": "You would give me the blade that was meant to kill me.", "color": COL_ACCENT},
				{"speaker": "Red", "text": "It was meant to end the story. Maybe you should be the one to do it.", "color": COL_ACCENT_LIGHT},
				{"speaker": "", "text": "The Wolf takes the knife. Its hand shakes. For the first time, it looks small."},
			],
			"clue": "wolf_trust",
			"choices": [
				{"text": "Tell the Wolf to cut the page.", "action": "end_story"},
				{"text": "Tell the Wolf you will rewrite the story together.", "action": "rewrite_together"},
			],
			"prompt": "The Wolf holds the blade.",
		},
		"run_door": {
			"bg": "forest",
			"lines": [
				{"speaker": "", "text": "You run. The door slams behind you. The wood is darker than it was, and the path is gone."},
				{"speaker": "The Wolf", "text": "You can run. The story will catch you. It always does.", "color": COL_ACCENT},
				{"speaker": "", "text": "You run until your lungs burn. The trees close in. The moon is a coin someone spent a long time ago."},
				{"speaker": "", "text": "You are out of the story. But you are also out of the ending. There is only the wood, and the running, and the dark."},
			],
			"ending": "escape",
		},
		"rewrite_together": {
			"bg": "cottage",
			"lines": [
				{"speaker": "Red", "text": "Then we rewrite it. Together. Not a story where the wolf is the villain and the girl is the reward.", "color": COL_ACCENT_LIGHT},
				{"speaker": "The Wolf", "text": "The story will fight us.", "color": COL_ACCENT},
				{"speaker": "Red", "text": "Let it. I have a knife and a grandmother who taught me to be stubborn.", "color": COL_ACCENT_LIGHT},
				{"speaker": "", "text": "The Wolf laughs. It is a terrible sound, and a wonderful one. The cottage shudders. The page begins to tear."},
				{"speaker": "", "text": "You do not know what the new story will be. But it will be yours. Both of yours."},
			],
			"ending": "subversion",
		},
		"end_story": {
			"bg": "cottage",
			"lines": [
				{"speaker": "Red", "text": "The story ends here. Not with a wolf and a girl. With a choice.", "color": COL_ACCENT_LIGHT},
				{"speaker": "", "text": "You take the knife. The Wolf does not stop you. It closes its eyes."},
				{"speaker": "", "text": "The blade goes into the page, not the Wolf. The cottage screams. The wood screams. The story screams."},
				{"speaker": "", "text": "And then there is silence. And Grandmother's chair is empty. And the Wolf is gone. And you are alone with the knife and the quiet."},
				{"speaker": "", "text": "You have ended the story. But endings are not the same as escapes."},
			],
			"ending": "grim",
		},
		"final_choice": {
			"bg": "cottage",
			"lines": [
				{"speaker": "", "text": "You are back in the cottage. The Wolf is waiting. The fire is low."},
				{"speaker": "The Wolf", "text": "You have seen her. You know what the story did. What will you do, little Red?", "color": COL_ACCENT},
			],
			"choices": [
				{"text": "Rewrite the story with the Wolf.", "action": "rewrite_together"},
				{"text": "End the story with the knife.", "action": "end_story"},
				{"text": "Walk away from the story entirely.", "action": "run_door"},
			],
			"prompt": "The page is blank. You hold the pen.",
		},
	}

func _start_examine_scenario():
	state = "play"
	current_scene = 0
	current_line = 0
	_load_scene("opening")
	clues = ["bloody_knife"]
	flags = {"examined": true}

func _start_ending_scenario(eid):
	state = "ending"
	ending_id = eid
	_set_ending_data(eid)
	fade_alpha = 0.0

func _set_ending_data(eid):
	if eid == "truth":
		ending_title = "The Hidden Truth"
		ending_text = "You saw the Wolf for what it was: not a monster, but a prisoner of the tale. You learned Grandmother's fate and carried her blessing out of the story. The wood remembers a girl who looked closer than the story allowed. Somewhere, a page is still turning, and the truth is written on it in a hand that is yours."
		ending_color = COL_GOLD
	elif eid == "grim":
		ending_title = "The Grim Reckoning"
		ending_text = "You ended the story with a blade and a choice. The Wolf is gone. The cottage is quiet. But endings are not escapes, and the wood does not forget. You walk out of the tale with blood on your hands and a silence where the story used to be. Some doors, once closed, do not open again."
		ending_color = COL_ACCENT
	elif eid == "escape":
		ending_title = "The Quiet Escape"
		ending_text = "You ran. The story did not catch you, but it did not let you go. You are out of the tale and out of the ending, walking a road that has no last page. The wood is dark and the path is long, but you are still moving, and that is its own kind of story."
		ending_color = COL_BLUE
	elif eid == "subversion":
		ending_title = "The Rewritten Tale"
		ending_text = "You did not end the story. You rewrote it. The Wolf is not the villain. The girl is not the reward. The cottage is not a cage. Somewhere, a new page is being written, and it is being written by two hands instead of one. The wood is still dark. But it is no longer a trap. It is a beginning."
		ending_color = COL_GREEN

func _load_scene(key):
	if not scenes.has(key):
		return
	var sc = scenes[key]
	scene_lines = sc["lines"]
	scene_bg = sc.get("bg", "forest")
	current_line = 0
	show_choices = false
	choices = []
	choice_prompt = ""
	examine_mode = false
	examine_hotspots = []
	examine_found = []
	if sc.has("clue"):
		var c = sc["clue"]
		if not clues.has(c):
			clues.append(c)
			clue_popup = _clue_name(c)
			clue_popup_timer = 2.5
	if sc.has("ending"):
		ending_id = sc["ending"]
		_set_ending_data(ending_id)
		state = "ending"
		fade_alpha = 0.0
		return
	if sc.has("choices"):
		choices = sc["choices"]
		choice_prompt = sc.get("prompt", "")
		selected_choice = 0
		show_choices = false

func _clue_name(c):
	if c == "bloody_knife":
		return "Clue: The Woodcutter's Knife"
	elif c == "wolf_truth":
		return "Clue: The Wolf's Confession"
	elif c == "grandmother_rest":
		return "Clue: Grandmother's Rest"
	elif c == "grandmother_blessing":
		return "Clue: Grandmother's Blessing"
	elif c == "wolf_trust":
		return "Clue: The Wolf's Trust"
	return "Clue Found"

func _process(delta):
	time += delta
	pulse += delta
	if clue_popup_timer > 0:
		clue_popup_timer -= delta
	if choice_flash > 0:
		choice_flash -= delta
	if fade_alpha != fade_target:
		var speed = 2.0
		if fade_alpha < fade_target:
			fade_alpha = min(fade_alpha + delta * speed, fade_target)
		else:
			fade_alpha = max(fade_alpha - delta * speed, fade_target)
	queue_redraw()

func _input(event):
	if state == "title":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				_start_game()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_start_game()
		return
	if state == "ending":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				state = "title"
				fade_alpha = 0.0
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			state = "title"
			fade_alpha = 0.0
		return
	if state == "play":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
				_advance()
			elif event.keycode == KEY_UP:
				if show_choices and choices.size() > 0:
					selected_choice = (selected_choice - 1 + choices.size()) % choices.size()
			elif event.keycode == KEY_DOWN:
				if show_choices and choices.size() > 0:
					selected_choice = (selected_choice + 1) % choices.size()
			elif event.keycode >= KEY_1 and event.keycode <= KEY_9:
				var idx = event.keycode - KEY_1
				if show_choices and idx < choices.size():
					selected_choice = idx
					_pick_choice()
			elif event.keycode == KEY_ESCAPE:
				state = "title"
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(event.position)
		elif event is InputEventMouseMotion:
			_handle_motion(event.position)

func _start_game():
	state = "play"
	clues = []
	flags = {}
	current_scene = 0
	_load_scene("opening")
	fade_alpha = 0.0

func _advance():
	if show_choices:
		return
	if current_line < scene_lines.size() - 1:
		current_line += 1
	else:
		if choices.size() > 0:
			show_choices = true
		else:
			_auto_advance()

func _auto_advance():
	var sc = scenes.get(_current_scene_key(), {})
	if sc.has("choices"):
		show_choices = true
	else:
		state = "ending"

func _current_scene_key():
	for k in scenes.keys():
		if scenes[k]["lines"] == scene_lines:
			return k
	return ""

func _pick_choice():
	if selected_choice < 0 or selected_choice >= choices.size():
		return
	var ch = choices[selected_choice]
	if ch.has("requires"):
		if not clues.has(ch["requires"]):
			return
	last_choice_text = ch["text"]
	choice_flash = 0.6
	var action = ch["action"]
	show_choices = false
	_load_scene(action)

func _handle_click(pos):
	if show_choices:
		var base_y = 480
		for i in range(choices.size()):
			var r = Rect2(140, base_y + i * 64, 1000, 56)
			if r.has_point(pos):
				selected_choice = i
				_pick_choice()
				return
		return
	if pos.y > 560:
		_advance()

func _handle_motion(pos):
	examine_hover = -1
	if show_choices:
		var base_y = 480
		for i in range(choices.size()):
			var r = Rect2(140, base_y + i * 64, 1000, 56)
			if r.has_point(pos):
				selected_choice = i
				return

func _draw():
	if state == "title":
		_draw_title()
	elif state == "play":
		_draw_play()
	elif state == "ending":
		_draw_ending()

func _draw_title():
	draw_texture_rect(forest_tex, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.03, 0.08, 0.55))
	var f = font
	var title_y = 220
	draw_string(f, Vector2(0, title_y), "GRIM FABLE", HORIZONTAL_ALIGNMENT_CENTER, 1280, TITLE_SIZE, COL_ACCENT_LIGHT)
	draw_string(f, Vector2(0, title_y + 50), "A Storybook You Thought You Knew", HORIZONTAL_ALIGNMENT_CENTER, 1280, SUBTITLE_SIZE, COL_TEXT_DIM)
	var pulse_a = 0.6 + 0.4 * sin(pulse * 2.0)
	draw_string(f, Vector2(0, 520), "Press ENTER or Click to Begin", HORIZONTAL_ALIGNMENT_CENTER, 1280, FONT_SIZE, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, pulse_a))
	draw_string(f, Vector2(0, 680), "A branching dark-fairytale visual novel", HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, COL_TEXT_DIM)
	_draw_rose_icon(Vector2(640, 380), 1.0)

func _draw_rose_icon(pos, scale):
	var r = 40 * scale
	draw_circle(pos, r, Color(0.6, 0.1, 0.2, 0.8))
	draw_circle(pos, r * 0.7, Color(0.8, 0.2, 0.3, 0.9))
	draw_circle(pos, r * 0.4, Color(0.4, 0.05, 0.1, 1.0))
	draw_circle(pos, r * 0.2, Color(0.9, 0.3, 0.4, 1.0))

func _draw_play():
	if scene_bg == "cottage":
		draw_texture_rect(cottage_tex, Rect2(0, 0, 1280, 720), false)
	else:
		draw_texture_rect(forest_tex, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.03, 0.08, 0.35))
	_draw_hud()
	_draw_dialogue_box()
	if show_choices:
		_draw_choices()
	if clue_popup_timer > 0:
		_draw_clue_popup()

func _draw_hud():
	var f = font
	draw_rect(Rect2(0, 0, 1280, 56), Color(0.08, 0.05, 0.12, 0.9))
	draw_line(Vector2(0, 56), Vector2(1280, 56), COL_BORDER, 3)
	draw_string(f, Vector2(24, 38), "GRIM FABLE", HORIZONTAL_ALIGNMENT_LEFT, 300, HUD_SIZE, COL_ACCENT_LIGHT)
	var clue_text = "Clues: " + str(clues.size())
	draw_string(f, Vector2(1000, 38), clue_text, HORIZONTAL_ALIGNMENT_RIGHT, 256, HUD_SIZE, COL_GOLD)
	for i in range(clues.size()):
		var cx = 900 + i * 28
		draw_circle(Vector2(cx, 28), 10, COL_GOLD)
		draw_circle(Vector2(cx, 28), 6, COL_ACCENT)

func _draw_dialogue_box():
	var f = font
	var box_y = 560
	draw_rect(Rect2(40, box_y, 1200, 140), Color(0.1, 0.06, 0.15, 0.95))
	draw_rect(Rect2(40, box_y, 1200, 140), COL_BORDER, false, 3)
	draw_line(Vector2(40, box_y), Vector2(1240, box_y), COL_BORDER_LIGHT, 2)
	if current_line < scene_lines.size():
		var line = scene_lines[current_line]
		var speaker = line.get("speaker", "")
		var text = line.get("text", "")
		var color = line.get("color", COL_TEXT)
		if speaker != "":
			draw_string(f, Vector2(70, box_y + 36), speaker, HORIZONTAL_ALIGNMENT_LEFT, 400, FONT_SIZE, color)
		draw_multiline_string(f, Vector2(70, box_y + 72), text, HORIZONTAL_ALIGNMENT_LEFT, 1140, FONT_SIZE, 3, COL_TEXT)
		if current_line < scene_lines.size() - 1 or choices.size() > 0:
			var pulse_a = 0.5 + 0.5 * sin(pulse * 3.0)
			draw_string(f, Vector2(1180, box_y + 120), "▼", HORIZONTAL_ALIGNMENT_RIGHT, 40, 28, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, pulse_a))

func _draw_choices():
	var f = font
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.03, 0.08, 0.6))
	draw_string(f, Vector2(0, 440), choice_prompt, HORIZONTAL_ALIGNMENT_CENTER, 1280, SUBTITLE_SIZE, COL_GOLD)
	var base_y = 480
	for i in range(choices.size()):
		var ch = choices[i]
		var r = Rect2(140, base_y + i * 64, 1000, 56)
		var is_sel = (i == selected_choice)
		var locked = false
		if ch.has("requires") and not clues.has(ch["requires"]):
			locked = true
		var bg_col = Color(0.15, 0.1, 0.2, 0.95)
		if is_sel and not locked:
			bg_col = Color(0.25, 0.12, 0.18, 0.98)
		draw_rect(r, bg_col)
		var border_col = COL_BORDER
		if is_sel and not locked:
			border_col = COL_ACCENT_LIGHT
		if locked:
			border_col = Color(0.3, 0.25, 0.2)
		draw_rect(r, border_col, false, 3)
		var txt_col = COL_TEXT
		if locked:
			txt_col = Color(0.4, 0.35, 0.3)
		elif is_sel:
			txt_col = COL_ACCENT_LIGHT
		var label = str(i + 1) + ". " + ch["text"]
		if locked:
			label += "  [Requires a clue]"
		draw_string(f, Vector2(r.position.x + 24, r.position.y + 38), label, HORIZONTAL_ALIGNMENT_LEFT, 950, CHOICE_SIZE, txt_col)
		if is_sel and not locked:
			draw_circle(Vector2(r.position.x + 12, r.position.y + 28), 6, COL_ACCENT_LIGHT)

func _draw_clue_popup():
	var f = font
	var a = min(clue_popup_timer, 1.0)
	var y = 80
	draw_rect(Rect2(340, y, 600, 50), Color(0.15, 0.1, 0.05, 0.95 * a))
	draw_rect(Rect2(340, y, 600, 50), Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, a), false, 3)
	draw_string(f, Vector2(0, y + 34), clue_popup, HORIZONTAL_ALIGNMENT_CENTER, 1280, FONT_SIZE, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, a))

func _draw_ending():
	var f = font
	if ending_id == "subversion":
		draw_texture_rect(forest_tex, Rect2(0, 0, 1280, 720), false)
	elif ending_id == "escape":
		draw_texture_rect(forest_tex, Rect2(0, 0, 1280, 720), false)
	else:
		draw_texture_rect(cottage_tex, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.03, 0.08, 0.7))
	draw_rect(Rect2(100, 100, 1080, 520), Color(0.08, 0.05, 0.12, 0.95))
	draw_rect(Rect2(100, 100, 1080, 520), ending_color, false, 4)
	draw_line(Vector2(100, 180), Vector2(1180, 180), ending_color, 2)
	draw_string(f, Vector2(0, 160), ending_title, HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, ending_color)
	draw_multiline_string(f, Vector2(160, 240), ending_text, HORIZONTAL_ALIGNMENT_LEFT, 960, FONT_SIZE, 10, COL_TEXT)
	var clue_str = "Clues gathered: " + str(clues.size())
	draw_string(f, Vector2(0, 560), clue_str, HORIZONTAL_ALIGNMENT_CENTER, 1280, HUD_SIZE, COL_GOLD)
	var pulse_a = 0.6 + 0.4 * sin(pulse * 2.0)
	draw_string(f, Vector2(0, 660), "Press ENTER to return to the title", HORIZONTAL_ALIGNMENT_CENTER, 1280, FONT_SIZE, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, pulse_a))
	_draw_rose_icon(Vector2(640, 620), 0.6)