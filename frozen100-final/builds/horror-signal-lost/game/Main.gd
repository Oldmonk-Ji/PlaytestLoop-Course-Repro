extends Node2D

const FONT_SIZE = 24
const SMALL = 20
const BIG = 44
const TITLE = 64

const COL_BG = Color("#0a0d12")
const COL_PANEL = Color("#161d26")
const COL_PANEL2 = Color("#1c242c")
const COL_EDGE = Color("#2a3540")
const COL_GLOW = Color("#7fe0c0")
const COL_GLOW_DIM = Color("#2f6b5a")
const COL_TEXT = Color("#c9d6e0")
const COL_WARN = Color("#e0a030")
const COL_DANGER = Color("#c0303a")
const COL_PAPER = Color("#d8cba8")
const COL_INK = Color("#2a2018")

const RADIO_DESK = preload("res://assets/authored/radio_desk.svg")
const MAP_BOARD = preload("res://assets/authored/map_board.svg")
const ENTITY = preload("res://assets/authored/entity_silhouette.svg")
const BATTERY = preload("res://assets/authored/battery_icon.svg")

enum State { TITLE, PLAY, RESULT }

var state = State.TITLE
var t = 0.0
var rng = RandomNumberGenerator.new()

# Radio
var dial = 0.5
var dial_target = 0.5
var scan_range = 1.0
var power_mode = 1  # 0 low, 1 normal, 2 high
var battery = 100.0
var battery_max = 100.0

# Signals
var signals = []
var locked_signal = -1
var transcript = ""
var transcript_timer = 0.0

# Map pins
var pins = []
var triangulated = 0
var story_stage = 0

# Jamming
var jam_active = false
var jam_timer = 0.0
var jam_next = 8.0
var jam_strength = 0.0
var corruption = 0.0

# Entity
var entity_approach = 0.0
var entity_visible = false

# UI
var play_btn = Rect2(540, 480, 200, 70)
var power_btns = [Rect2(60, 640, 120, 50), Rect2(190, 640, 120, 50), Rect2(320, 640, 120, 50)]
var map_rect = Rect2(880, 120, 360, 300)
var dial_rect = Rect2(60, 560, 760, 40)
var restart_btn = Rect2(540, 560, 200, 70)

var story_texts = [
    "Signal 1: '...cargo vessel Meridian... hull breach... coordinates 44.2N 12.8W...'",
    "Signal 2: '...outpost Theta... we see something in the water... it's not a ship...'",
    "Signal 3: '...Kestrel Station, do you read? It followed us. It knows your frequency...'",
    "Signal 4: '...it's inside the signal. It's been inside the signal all along...'",
    "Signal 5: '...you are the last one. It is coming for the transmitter. Cut the power...'",
]

func _ready():
    rng.seed = 1337
    var args = OS.get_cmdline_user_args()
    var scenario = ""
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scenario = args[i + 1]
    _setup_signals()
    if scenario == "play":
        state = State.PLAY
        battery = 80.0
    elif scenario == "jam":
        state = State.PLAY
        battery = 60.0
        jam_active = true
        jam_timer = 3.0
        jam_strength = 0.8
    elif scenario == "late":
        state = State.PLAY
        battery = 40.0
        triangulated = 3
        story_stage = 3
        pins = [Vector2(120, 90), Vector2(240, 170), Vector2(160, 230)]
        entity_approach = 0.6
        entity_visible = true
    elif scenario == "result":
        state = State.RESULT
        triangulated = 5
        story_stage = 5
        battery = 15.0

func _setup_signals():
    signals = []
    for i in range(5):
        signals.append({
            "freq": 0.15 + i * 0.17 + rng.randf_range(-0.03, 0.03),
            "found": false,
            "text": story_texts[i],
            "coord": Vector2(80 + rng.randf_range(0, 200), 60 + rng.randf_range(0, 180)),
        })

func _input(event):
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_ESCAPE:
            if state == State.PLAY:
                state = State.TITLE
            return
        if state == State.TITLE:
            if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
                _start_game()
        elif state == State.PLAY:
            if event.keycode == KEY_LEFT:
                dial_target = max(0.0, dial_target - 0.05)
            elif event.keycode == KEY_RIGHT:
                dial_target = min(1.0, dial_target + 0.05)
            elif event.keycode == KEY_1:
                _set_power(0)
            elif event.keycode == KEY_2:
                _set_power(1)
            elif event.keycode == KEY_3:
                _set_power(2)
            elif event.keycode == KEY_SPACE:
                _try_lock()
        elif state == State.RESULT:
            if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
                _reset()
    elif event is InputEventMouseButton and event.pressed:
        if state == State.TITLE:
            if play_btn.has_point(event.position):
                _start_game()
        elif state == State.PLAY:
            if dial_rect.grow(20).has_point(event.position):
                dial_target = clamp((event.position.x - dial_rect.position.x) / dial_rect.size.x, 0.0, 1.0)
            for i in range(3):
                if power_btns[i].has_point(event.position):
                    _set_power(i)
        elif state == State.RESULT:
            if restart_btn.has_point(event.position):
                _reset()

func _start_game():
    state = State.PLAY
    battery = 100.0
    dial = 0.5
    dial_target = 0.5
    pins = []
    triangulated = 0
    story_stage = 0
    jam_active = false
    jam_timer = 0.0
    jam_next = 8.0
    corruption = 0.0
    entity_approach = 0.0
    entity_visible = false
    _setup_signals()

func _reset():
    state = State.TITLE
    _setup_signals()

func _set_power(mode):
    power_mode = mode
    if mode == 0:
        scan_range = 0.5
    elif mode == 1:
        scan_range = 1.0
    else:
        scan_range = 1.5

func _try_lock():
    if jam_active:
        # Retune to escape jam
        if abs(dial - 0.5) > 0.3:
            jam_active = false
            jam_timer = 0.0
            jam_next = 10.0 + rng.randf_range(0, 5)
            corruption = max(0.0, corruption - 0.3)
        return
    for i in range(signals.size()):
        if signals[i].found:
            continue
        if abs(dial - signals[i].freq) < 0.04 * scan_range:
            signals[i].found = true
            locked_signal = i
            transcript = signals[i].text
            transcript_timer = 5.0
            pins.append(signals[i].coord)
            triangulated += 1
            story_stage = triangulated
            battery = min(battery_max, battery + 8.0)
            if triangulated >= 5:
                state = State.RESULT
            return

func _process(delta):
    t += delta
    if state != State.PLAY:
        return
    dial = lerp(dial, dial_target, delta * 8.0)
    # Battery drain
    var drain = 0.0
    if power_mode == 0:
        drain = 0.4
    elif power_mode == 1:
        drain = 1.2
    else:
        drain = 2.5
    if jam_active:
        drain *= 2.0
    battery -= drain * delta
    if battery <= 0:
        battery = 0
        entity_approach = min(1.0, entity_approach + delta * 0.3)
        entity_visible = true
    else:
        entity_approach = max(0.0, entity_approach - delta * 0.05)
        if entity_approach < 0.3:
            entity_visible = false
    # Jamming
    if jam_active:
        jam_timer -= delta
        jam_strength = 0.5 + 0.5 * sin(t * 8.0)
        corruption = min(1.0, corruption + delta * 0.15)
        if jam_timer <= 0:
            jam_active = false
            battery -= 10.0
            corruption = min(1.0, corruption + 0.3)
            jam_next = 8.0 + rng.randf_range(0, 6)
    else:
        jam_next -= delta
        if jam_next <= 0 and triangulated >= 1:
            jam_active = true
            jam_timer = 4.0
            jam_strength = 0.5
    if transcript_timer > 0:
        transcript_timer -= delta
    # Entity escalation
    if triangulated >= 3:
        entity_approach = max(entity_approach, 0.3 + triangulated * 0.1)
        if triangulated >= 4:
            entity_visible = true

func _draw():
    var font = ThemeDB.fallback_font
    if state == State.TITLE:
        _draw_title(font)
    elif state == State.PLAY:
        _draw_play(font)
    elif state == State.RESULT:
        _draw_result(font)

func _draw_title(font):
    draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
    # Static noise
    for i in range(80):
        var x = fmod(i * 137.0 + t * 50.0, 1280.0)
        var y = fmod(i * 89.0 + t * 30.0, 720.0)
        var a = 0.05 + 0.05 * sin(t * 3.0 + i)
        draw_rect(Rect2(x, y, 3, 3), Color(0.5, 0.7, 0.65, a))
    # Radio desk illustration
    draw_texture_rect(RADIO_DESK, Rect2(320, 100, 640, 360), false, Color(1, 1, 1, 0.6))
    # Flickering title
    var flicker = 0.7 + 0.3 * sin(t * 12.0) * sin(t * 7.3)
    if rng.randf() > 0.05:
        draw_string(font, Vector2(640, 200), "SIGNAL LOST", HORIZONTAL_ALIGNMENT_CENTER, 0, TITLE, Color(COL_GLOW.r, COL_GLOW.g, COL_GLOW.b, flicker))
    draw_string(font, Vector2(640, 250), "THE KESTREL STATION", HORIZONTAL_ALIGNMENT_CENTER, 0, 28, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.7))
    # Play button as radio dial
    var btn_col = COL_PANEL2 if not play_btn.has_point(get_local_mouse_position()) else COL_GLOW_DIM
    draw_rect(play_btn, btn_col)
    draw_rect(play_btn, COL_GLOW, false, 3)
    draw_circle(play_btn.position + Vector2(40, 35), 20, COL_GLOW_DIM)
    draw_circle(play_btn.position + Vector2(40, 35), 8, COL_GLOW)
    draw_string(font, play_btn.position + Vector2(75, 45), "TUNE IN", HORIZONTAL_ALIGNMENT_LEFT, 0, 28, COL_TEXT)
    draw_string(font, Vector2(640, 620), "ENTER or click to begin", HORIZONTAL_ALIGNMENT_CENTER, 0, SMALL, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.5))

func _draw_play(font):
    draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
    # Room glow based on power
    var glow_a = 0.15 + power_mode * 0.1
    if battery <= 0:
        glow_a = 0.02
    draw_rect(Rect2(0, 0, 1280, 400), Color(COL_GLOW_DIM.r, COL_GLOW_DIM.g, COL_GLOW_DIM.b, glow_a))
    # Radio desk
    draw_texture_rect(RADIO_DESK, Rect2(0, 0, 800, 450), false, Color(1, 1, 1, 0.5 + glow_a))
    # Map board
    draw_texture_rect(MAP_BOARD, map_rect, false)
    # Pins on map
    for p in pins:
        var mp = map_rect.position + Vector2(10, 10) + p * Vector2(0.9, 0.9)
        draw_circle(mp, 8, COL_DANGER)
        draw_circle(mp, 4, COL_WARN)
    # Triangulation lines
    if pins.size() >= 2:
        for i in range(pins.size() - 1):
            var a = map_rect.position + Vector2(10, 10) + pins[i] * Vector2(0.9, 0.9)
            var b = map_rect.position + Vector2(10, 10) + pins[i + 1] * Vector2(0.9, 0.9)
            draw_line(a, b, Color(COL_DANGER.r, COL_DANGER.g, COL_DANGER.b, 0.5), 2)
    # Entity silhouette
    if entity_visible:
        var ea = entity_approach
        var ex = 1100 - ea * 200
        var ey = 300 + sin(t * 2.0) * 20
        draw_texture_rect(ENTITY, Rect2(ex, ey, 120, 156), false, Color(1, 1, 1, ea * 0.8))
    # HUD panel
    draw_rect(Rect2(0, 460, 1280, 260), COL_PANEL)
    draw_rect(Rect2(0, 460, 1280, 260), COL_EDGE, false, 2)
    # Battery gauge
    draw_texture_rect(BATTERY, Rect2(60, 480, 120, 60), false)
    var bat_ratio = battery / battery_max
    var bat_col = COL_GLOW if bat_ratio > 0.3 else COL_DANGER
    draw_rect(Rect2(190, 490, 200, 30), COL_PANEL2)
    draw_rect(Rect2(190, 490, 200 * bat_ratio, 30), bat_col)
    draw_string(font, Vector2(400, 515), "%d%%" % int(battery), HORIZONTAL_ALIGNMENT_LEFT, 0, SMALL, COL_TEXT)
    # Power mode buttons
    var labels = ["LOW", "NORM", "HIGH"]
    for i in range(3):
        var r = power_btns[i]
        var active = power_mode == i
        draw_rect(r, COL_GLOW_DIM if active else COL_PANEL2)
        draw_rect(r, COL_GLOW if active else COL_EDGE, false, 2)
        draw_string(font, r.position + Vector2(20, 33), labels[i], HORIZONTAL_ALIGNMENT_LEFT, 0, SMALL, COL_TEXT)
    # Frequency dial
    draw_rect(dial_rect, COL_PANEL2)
    draw_rect(dial_rect, COL_EDGE, false, 2)
    # Signal markers
    for i in range(signals.size()):
        var s = signals[i]
        var sx = dial_rect.position.x + s.freq * dial_rect.size.x
        var col = COL_GLOW if s.found else Color(COL_WARN.r, COL_WARN.g, COL_WARN.b, 0.4)
        draw_rect(Rect2(sx - 3, dial_rect.position.y - 8, 6, dial_rect.size.y + 16), col)
    # Dial needle
    var nx = dial_rect.position.x + dial * dial_rect.size.x
    draw_rect(Rect2(nx - 4, dial_rect.position.y - 12, 8, dial_rect.size.y + 24), COL_GLOW)
    draw_string(font, Vector2(60, 545), "FREQUENCY", HORIZONTAL_ALIGNMENT_LEFT, 0, SMALL, COL_TEXT)
    # Transcript
    if transcript_timer > 0:
        draw_rect(Rect2(60, 610, 760, 80), Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, 0.9))
        draw_multiline_string(font, Vector2(75, 640), transcript, HORIZONTAL_ALIGNMENT_LEFT, 730, SMALL, 3, COL_INK)
    # Jamming overlay
    if jam_active:
        for i in range(30):
            var jx = rng.randf() * 1280
            var jy = rng.randf() * 720
            draw_rect(Rect2(jx, jy, rng.randf() * 40 + 10, 3), Color(COL_DANGER.r, COL_DANGER.g, COL_DANGER.b, jam_strength * 0.5))
        draw_string(font, Vector2(640, 100), "!! JAMMING — RETUNE !!", HORIZONTAL_ALIGNMENT_CENTER, 0, 32, COL_DANGER)
    # Corruption
    if corruption > 0.1:
        for i in range(int(corruption * 20)):
            var cx = rng.randf() * 1280
            var cy = rng.randf() * 720
            draw_rect(Rect2(cx, cy, rng.randf() * 60 + 20, 2), Color(0.8, 0.1, 0.1, corruption * 0.3))
    # Instructions
    draw_string(font, Vector2(640, 710), "LEFT/RIGHT tune  |  SPACE lock  |  1/2/3 power", HORIZONTAL_ALIGNMENT_CENTER, 0, 18, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.5))
    # Story progress
    draw_string(font, Vector2(880, 100), "SIGNALS: %d/5" % triangulated, HORIZONTAL_ALIGNMENT_LEFT, 0, SMALL, COL_GLOW)

func _draw_result(font):
    draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
    # Entity looming
    draw_texture_rect(ENTITY, Rect2(440, 80, 400, 520), false, Color(1, 1, 1, 0.6))
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.02, 0.03, 0.5))
    draw_string(font, Vector2(640, 200), "SIGNAL LOST", HORIZONTAL_ALIGNMENT_CENTER, 0, TITLE, COL_DANGER)
    draw_string(font, Vector2(640, 260), "The final transmission was your own voice.", HORIZONTAL_ALIGNMENT_CENTER, 0, 28, COL_TEXT)
    draw_string(font, Vector2(640, 300), "All 5 signals triangulated. The source was inside the station.", HORIZONTAL_ALIGNMENT_CENTER, 0, SMALL, COL_TEXT)
    draw_string(font, Vector2(640, 340), "Battery remaining: %d%%" % int(battery), HORIZONTAL_ALIGNMENT_CENTER, 0, SMALL, COL_WARN)
    # Restart button
    draw_rect(restart_btn, COL_PANEL2)
    draw_rect(restart_btn, COL_GLOW, false, 3)
    draw_string(font, restart_btn.position + Vector2(100, 45), "RETURN", HORIZONTAL_ALIGNMENT_CENTER, 0, 28, COL_TEXT)
    draw_string(font, Vector2(640, 680), "ENTER to return to title", HORIZONTAL_ALIGNMENT_CENTER, 0, SMALL, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.5))