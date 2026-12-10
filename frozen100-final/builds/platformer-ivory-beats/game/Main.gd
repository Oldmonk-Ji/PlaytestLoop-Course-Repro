extends Node2D

const FONT_SIZE_TITLE = 72
const FONT_SIZE_HUGE = 56
const FONT_SIZE_LARGE = 34
const FONT_SIZE_MED = 26
const FONT_SIZE_SMALL = 22

const LANE_COUNT = 4
const LANE_KEYS = [KEY_A, KEY_S, KEY_D, KEY_F]
const LANE_KEYS_ALT = [KEY_J, KEY_K, KEY_L, KEY_SEMICOLON]
const LANE_LABELS = ["A", "S", "D", "F"]

const BOARD_X = 320.0
const BOARD_W = 640.0
const LANE_W = BOARD_W / LANE_COUNT
const STRIKE_Y = 600.0
const SPAWN_Y = -80.0
const TILE_H = 110.0

const COLOR_BG = Color("#0a0a12")
const COLOR_PANEL = Color("#12121c")
const COLOR_PANEL_LIGHT = Color("#1a1a28")
const COLOR_BORDER = Color("#2a2a3c")
const COLOR_TEXT = Color("#f4f4f8")
const COLOR_TEXT_DIM = Color("#8a8a9c")
const COLOR_ACCENT = Color("#00e5ff")
const COLOR_ACCENT_DIM = Color("#0a5a6a")
const COLOR_HIT = Color("#00ffb0")
const COLOR_MISS = Color("#ff2a5a")
const COLOR_GOLD = Color("#ffb800")
const COLOR_TILE = Color("#1a1a24")
const COLOR_TILE_EDGE = Color("#3a3a4c")

const MODE_SPRINT = 0
const MODE_SURVIVAL = 1
const MODE_BLITZ = 2
const MODE_NAMES = ["SPRINT", "SURVIVAL", "BLITZ"]
const MODE_DESCS = [
    "Clear 30 tiles. Speed climbs.",
    "Endless. Accelerates forever.",
    "60 seconds. Every tile counts."
]

const STATE_TITLE = 0
const STATE_PLAYING = 1
const STATE_RESULT = 2

const TILE_SHARD = preload("res://assets/authored/tile_shard.svg")
const STRIKE_LINE = preload("res://assets/authored/strike_line.svg")
const LANE_ICON = preload("res://assets/authored/lane_icon.svg")
const RECORD_BADGE = preload("res://assets/authored/record_badge.svg")
const GRID_BACKDROP = preload("res://assets/authored/grid_backdrop.svg")

var state = STATE_TITLE
var mode = MODE_SPRINT
var selected_mode = 0

var tiles = []
var next_tile_id = 0
var spawn_timer = 0.0
var spawn_interval = 1.4
var scroll_speed = 220.0
var base_speed = 220.0

var score = 0
var hits = 0
var misses = 0
var combo = 0
var best_combo = 0
var time_elapsed = 0.0
var time_remaining = 60.0
var target_count = 30

var best_scores = [0, 0, 0]
var new_record = false

var shake_amount = 0.0
var flash_timer = 0.0
var flash_color = COLOR_HIT
var flash_pos = Vector2.ZERO
var pulse_t = 0.0
var result_t = 0.0
var title_t = 0.0
var prompt_pulse = 0.0
var started = false
var rng = RandomNumberGenerator.new()
var particles = []
var fault_lane = -1
var fault_timer = 0.0

var font = null

func _ready():
    font = ThemeDB.fallback_font
    rng.seed = 12345
    _load_best()
    _parse_scenario()

func _parse_scenario():
    var args = OS.get_cmdline_user_args()
    var scen = ""
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scen = args[i + 1]
    if scen == "":
        return
    if scen == "survival":
        mode = MODE_SURVIVAL
        _start_game()
    elif scen == "sprint":
        mode = MODE_SPRINT
        _start_game()
    elif scen == "blitz":
        mode = MODE_BLITZ
        _start_game()
    elif scen == "result":
        mode = MODE_SPRINT
        _start_game()
        score = 12
        hits = 12
        _end_game(-1)

func _load_best():
    best_scores = [0, 0, 0]

func _start_game():
    state = STATE_PLAYING
    tiles.clear()
    particles.clear()
    score = 0
    hits = 0
    misses = 0
    combo = 0
    best_combo = 0
    time_elapsed = 0.0
    time_remaining = 60.0
    spawn_timer = 0.6
    started = false
    new_record = false
    fault_lane = -1
    fault_timer = 0.0
    shake_amount = 0.0
    rng.seed = 12345 + mode * 777
    if mode == MODE_SPRINT:
        base_speed = 200.0
        spawn_interval = 1.5
        target_count = 30
    elif mode == MODE_SURVIVAL:
        base_speed = 180.0
        spawn_interval = 1.6
    else:
        base_speed = 240.0
        spawn_interval = 1.2
        time_remaining = 60.0
    scroll_speed = base_speed

func _end_game(fault):
    state = STATE_RESULT
    result_t = 0.0
    fault_lane = fault
    fault_timer = 0.0
    shake_amount = 18.0
    if score > best_scores[mode]:
        best_scores[mode] = score
        new_record = true

func _spawn_tile():
    var lane = rng.randi_range(0, LANE_COUNT - 1)
    var t = {
        "id": next_tile_id,
        "lane": lane,
        "y": SPAWN_Y,
        "alive": true,
        "hit": false,
        "hit_t": 0.0,
        "flash": 0.0
    }
    next_tile_id += 1
    tiles.append(t)

func _process(delta):
    pulse_t += delta
    title_t += delta
    prompt_pulse += delta
    if flash_timer > 0:
        flash_timer -= delta
    if shake_amount > 0:
        shake_amount = max(0.0, shake_amount - delta * 60.0)
    if fault_timer > 0:
        fault_timer -= delta
    for p in particles:
        p["life"] -= delta
        p["pos"] += p["vel"] * delta
        p["vel"] *= 0.94
    particles = particles.filter(func(p): return p["life"] > 0)

    if state == STATE_PLAYING:
        _update_play(delta)
    elif state == STATE_RESULT:
        result_t += delta
    queue_redraw()

func _update_play(delta):
    if not started:
        return
    time_elapsed += delta
    if mode == MODE_BLITZ:
        time_remaining -= delta
        if time_remaining <= 0:
            time_remaining = 0
            _end_game(-1)
            return

    if mode == MODE_SURVIVAL:
        scroll_speed = base_speed + hits * 8.0
        spawn_interval = max(0.45, 1.6 - hits * 0.03)
    elif mode == MODE_SPRINT:
        scroll_speed = base_speed + hits * 6.0
        spawn_interval = max(0.55, 1.5 - hits * 0.025)
    else:
        scroll_speed = base_speed + hits * 4.0
        spawn_interval = max(0.5, 1.2 - hits * 0.02)

    spawn_timer -= delta
    if spawn_timer <= 0:
        _spawn_tile()
        spawn_timer = spawn_interval

    for t in tiles:
        if not t["alive"]:
            t["hit_t"] += delta
            continue
        t["y"] += scroll_speed * delta
        if t["y"] > STRIKE_Y + TILE_H * 0.5:
            t["alive"] = false
            _on_miss(t["lane"])

    tiles = tiles.filter(func(t): return t["alive"] or t["hit_t"] < 0.4)

func _on_miss(lane):
    misses += 1
    combo = 0
    _end_game(lane)

func _try_hit(lane):
    if state != STATE_PLAYING:
        return
    if not started:
        started = true
        spawn_timer = 0.3
        return
    var best = null
    var best_dist = 99999.0
    for t in tiles:
        if not t["alive"]:
            continue
        if t["lane"] != lane:
            continue
        var d = abs(t["y"] - STRIKE_Y)
        if d < best_dist:
            best_dist = d
            best = t
    if best != null and best_dist < TILE_H * 1.1:
        _hit_tile(best)
    else:
        _wrong_tap(lane)

func _hit_tile(t):
    t["alive"] = false
    t["hit"] = true
    t["hit_t"] = 0.0
    hits += 1
    combo += 1
    if combo > best_combo:
        best_combo = combo
    var pts = 10 + combo * 2
    score += pts
    flash_timer = 0.25
    flash_color = COLOR_HIT
    flash_pos = Vector2(BOARD_X + t["lane"] * LANE_W + LANE_W * 0.5, STRIKE_Y)
    _spawn_particles(flash_pos, COLOR_HIT, 14)
    if mode == MODE_SPRINT and hits >= target_count:
        _end_game(-1)

func _wrong_tap(lane):
    combo = 0
    flash_timer = 0.2
    flash_color = COLOR_MISS
    flash_pos = Vector2(BOARD_X + lane * LANE_W + LANE_W * 0.5, STRIKE_Y)
    _end_game(lane)

func _spawn_particles(pos, col, count):
    for i in range(count):
        var ang = rng.randf() * TAU
        var spd = 120.0 + rng.randf() * 260.0
        particles.append({
            "pos": pos,
            "vel": Vector2(cos(ang), sin(ang)) * spd,
            "life": 0.4 + rng.randf() * 0.3,
            "max_life": 0.7,
            "color": col,
            "size": 3.0 + rng.randf() * 5.0
        })

func _input(event):
    if event is InputEventKey and event.pressed and not event.echo:
        _handle_key(event.keycode)
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _handle_click(event.position)

func _handle_key(kc):
    if state == STATE_TITLE:
        if kc == KEY_1 or kc == KEY_KP_1:
            selected_mode = 0
            mode = MODE_SPRINT
            _start_game()
        elif kc == KEY_2 or kc == KEY_KP_2:
            selected_mode = 1
            mode = MODE_SURVIVAL
            _start_game()
        elif kc == KEY_3 or kc == KEY_KP_3:
            selected_mode = 2
            mode = MODE_BLITZ
            _start_game()
        elif kc == KEY_UP:
            selected_mode = (selected_mode + 2) % 3
        elif kc == KEY_DOWN:
            selected_mode = (selected_mode + 1) % 3
        elif kc == KEY_ENTER or kc == KEY_SPACE:
            mode = selected_mode
            _start_game()
        return
    if state == STATE_RESULT:
        if kc == KEY_ENTER or kc == KEY_SPACE or kc == KEY_R:
            _start_game()
        elif kc == KEY_ESCAPE:
            state = STATE_TITLE
        return
    if state == STATE_PLAYING:
        if kc == KEY_ESCAPE:
            state = STATE_TITLE
            return
        for i in range(LANE_COUNT):
            if kc == LANE_KEYS[i] or kc == LANE_KEYS_ALT[i]:
                _try_hit(i)
                return

func _handle_click(pos):
    if state == STATE_TITLE:
        for i in range(3):
            var r = _mode_rect(i)
            if r.has_point(pos):
                selected_mode = i
                mode = i
                _start_game()
                return
        return
    if state == STATE_RESULT:
        var rr = Rect2(440, 480, 400, 70)
        if rr.has_point(pos):
            _start_game()
            return
        var tr = Rect2(440, 570, 400, 60)
        if tr.has_point(pos):
            state = STATE_TITLE
            return
        return
    if state == STATE_PLAYING:
        if pos.x >= BOARD_X and pos.x <= BOARD_X + BOARD_W:
            var lane = int((pos.x - BOARD_X) / LANE_W)
            lane = clampi(lane, 0, LANE_COUNT - 1)
            _try_hit(lane)

func _mode_rect(i):
    return Rect2(340, 260 + i * 110, 600, 90)

func _draw():
    var shake = Vector2.ZERO
    if shake_amount > 0:
        shake = Vector2(rng.randf_range(-shake_amount, shake_amount), rng.randf_range(-shake_amount, shake_amount))
    draw_set_transform(shake, 0, Vector2.ONE)

    draw_texture_rect(GRID_BACKDROP, Rect2(0, 0, 1280, 720), false)

    if state == STATE_TITLE:
        _draw_title()
    elif state == STATE_PLAYING:
        _draw_play()
    elif state == STATE_RESULT:
        _draw_play()
        _draw_result()

    draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_title():
    var cx = 640.0
    draw_string(font, Vector2(cx - 260, 130), "IVORY BEATS", HORIZONTAL_ALIGNMENT_CENTER, 520, FONT_SIZE_TITLE, COLOR_TEXT)
    draw_string(font, Vector2(cx - 260, 175), "a rhythm-reaction arcade", HORIZONTAL_ALIGNMENT_CENTER, 520, FONT_SIZE_SMALL, COLOR_ACCENT)

    var pulse = 0.5 + 0.5 * sin(title_t * 3.0)
    draw_texture_rect(LANE_ICON, Rect2(cx - 48, 195, 96, 96), false, Color(1, 1, 1, 0.6 + 0.4 * pulse))

    for i in range(3):
        var r = _mode_rect(i)
        var sel = (i == selected_mode)
        var bg = COLOR_PANEL_LIGHT if sel else COLOR_PANEL
        draw_rect(r, bg, true)
        draw_rect(r, COLOR_ACCENT if sel else COLOR_BORDER, false, 3.0)
        var label = "%d  %s" % [i + 1, MODE_NAMES[i]]
        draw_string(font, Vector2(r.position.x + 24, r.position.y + 38), label, HORIZONTAL_ALIGNMENT_LEFT, 400, FONT_SIZE_LARGE, COLOR_TEXT if sel else COLOR_TEXT_DIM)
        draw_string(font, Vector2(r.position.x + 24, r.position.y + 72), MODE_DESCS[i], HORIZONTAL_ALIGNMENT_LEFT, 500, FONT_SIZE_SMALL, COLOR_TEXT_DIM)
        var best = "BEST  %d" % best_scores[i]
        draw_string(font, Vector2(r.position.x + r.size.x - 200, r.position.y + 52), best, HORIZONTAL_ALIGNMENT_RIGHT, 180, FONT_SIZE_MED, COLOR_GOLD)

    draw_string(font, Vector2(cx - 300, 640), "1/2/3 or UP/DOWN to select   ENTER to start", HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_SMALL, COLOR_TEXT_DIM)
    draw_string(font, Vector2(cx - 300, 675), "A S D F  or  J K L ;  to strike lanes", HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_SMALL, COLOR_TEXT_DIM)

func _draw_play():
    draw_rect(Rect2(BOARD_X, 0, BOARD_W, 720), Color(0, 0, 0, 0.3), true)
    for i in range(1, LANE_COUNT):
        var x = BOARD_X + i * LANE_W
        draw_line(Vector2(x, 0), Vector2(x, 720), COLOR_BORDER, 2.0)

    for t in tiles:
        _draw_tile(t)

    for p in particles:
        var a = p["life"] / p["max_life"]
        draw_circle(p["pos"], p["size"] * a, Color(p["color"], a))

    draw_texture_rect(STRIKE_LINE, Rect2(BOARD_X, STRIKE_Y - 32, BOARD_W, 64), false)

    for i in range(LANE_COUNT):
        var x = BOARD_X + i * LANE_W + LANE_W * 0.5
        var col = COLOR_ACCENT if (fault_lane == i and fault_timer > 0) else COLOR_TEXT_DIM
        draw_string(font, Vector2(x - 20, 690), LANE_LABELS[i], HORIZONTAL_ALIGNMENT_CENTER, 40, FONT_SIZE_MED, col)

    if flash_timer > 0:
        var a = flash_timer / 0.25
        draw_circle(flash_pos, 80 * a, Color(flash_color, a * 0.4))

    _draw_hud()

    if not started:
        var pulse = 0.5 + 0.5 * sin(prompt_pulse * 4.0)
        draw_rect(Rect2(BOARD_X + 40, 280, BOARD_W - 80, 120), Color(0, 0, 0, 0.7), true)
        draw_rect(Rect2(BOARD_X + 40, 280, BOARD_W - 80, 120), Color(COLOR_ACCENT, 0.5 + 0.5 * pulse), false, 3.0)
        draw_string(font, Vector2(BOARD_X + 40, 340), "TAP ANY LANE TO BEGIN", HORIZONTAL_ALIGNMENT_CENTER, BOARD_W - 80, FONT_SIZE_LARGE, Color(COLOR_TEXT, 0.6 + 0.4 * pulse))
        draw_string(font, Vector2(BOARD_X + 40, 375), MODE_NAMES[mode], HORIZONTAL_ALIGNMENT_CENTER, BOARD_W - 80, FONT_SIZE_SMALL, COLOR_ACCENT)

func _draw_tile(t):
    var x = BOARD_X + t["lane"] * LANE_W + 8
    var w = LANE_W - 16
    var y = t["y"] - TILE_H * 0.5
    if t["hit"]:
        var a = 1.0 - t["hit_t"] / 0.4
        if a <= 0:
            return
        draw_rect(Rect2(x, y, w, TILE_H), Color(COLOR_HIT, a * 0.5), true)
        draw_rect(Rect2(x, y, w, TILE_H), Color(COLOR_HIT, a), false, 3.0)
        return
    var dist = abs(t["y"] - STRIKE_Y)
    var near = dist < TILE_H * 0.8
    draw_texture_rect(TILE_SHARD, Rect2(x, y, w, TILE_H), false)
    if near:
        var glow = 1.0 - dist / (TILE_H * 0.8)
        draw_rect(Rect2(x, y, w, TILE_H), Color(COLOR_ACCENT, glow * 0.8), false, 3.0)

func _draw_hud():
    draw_rect(Rect2(0, 0, 1280, 70), Color(0, 0, 0, 0.6), true)
    draw_line(Vector2(0, 70), Vector2(1280, 70), COLOR_BORDER, 2.0)
    draw_string(font, Vector2(30, 46), "SCORE", HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_SMALL, COLOR_TEXT_DIM)
    draw_string(font, Vector2(30, 46), "", HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_SMALL, COLOR_TEXT_DIM)
    draw_string(font, Vector2(110, 50), str(score), HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_LARGE, COLOR_TEXT)

    draw_string(font, Vector2(340, 46), "COMBO", HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_SMALL, COLOR_TEXT_DIM)
    draw_string(font, Vector2(440, 50), "x%d" % combo, HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_LARGE, COLOR_HIT if combo > 0 else COLOR_TEXT_DIM)

    draw_string(font, Vector2(640, 46), "MODE", HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_SMALL, COLOR_TEXT_DIM)
    draw_string(font, Vector2(720, 50), MODE_NAMES[mode], HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_MED, COLOR_ACCENT)

    if mode == MODE_SPRINT:
        draw_string(font, Vector2(920, 46), "CLEARED", HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_SMALL, COLOR_TEXT_DIM)
        draw_string(font, Vector2(1030, 50), "%d/%d" % [hits, target_count], HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_MED, COLOR_TEXT)
    elif mode == MODE_BLITZ:
        draw_string(font, Vector2(920, 46), "TIME", HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_SMALL, COLOR_TEXT_DIM)
        var tc = COLOR_MISS if time_remaining < 10 else COLOR_TEXT
        draw_string(font, Vector2(990, 50), "%.1f" % time_remaining, HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_MED, tc)
    else:
        draw_string(font, Vector2(920, 46), "HITS", HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_SMALL, COLOR_TEXT_DIM)
        draw_string(font, Vector2(990, 50), str(hits), HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_MED, COLOR_TEXT)

func _draw_result():
    var a = min(1.0, result_t / 0.4)
    draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.75 * a), true)
    var panel = Rect2(340, 140, 600, 520)
    draw_rect(panel, Color(COLOR_PANEL, a), true)
    draw_rect(panel, Color(COLOR_ACCENT, a), false, 3.0)

    var title = "RUN COMPLETE"
    var tcol = COLOR_ACCENT
    if fault_lane >= 0:
        title = "MISSED!"
        tcol = COLOR_MISS
    elif mode == MODE_BLITZ and time_remaining <= 0:
        title = "TIME UP"
        tcol = COLOR_GOLD
    draw_string(font, Vector2(340, 210), title, HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_HUGE, Color(tcol, a))

    if new_record:
        draw_texture_rect(RECORD_BADGE, Rect2(560, 230, 160, 160), false, Color(1, 1, 1, a))
        draw_string(font, Vector2(340, 420), "NEW RECORD!", HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_LARGE, Color(COLOR_GOLD, a))

    draw_string(font, Vector2(380, 300), "SCORE", HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_MED, Color(COLOR_TEXT_DIM, a))
    draw_string(font, Vector2(900, 300), str(score), HORIZONTAL_ALIGNMENT_RIGHT, 200, FONT_SIZE_LARGE, Color(COLOR_TEXT, a))
    draw_string(font, Vector2(380, 350), "BEST", HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_MED, Color(COLOR_TEXT_DIM, a))
    draw_string(font, Vector2(900, 350), str(best_scores[mode]), HORIZONTAL_ALIGNMENT_RIGHT, 200, FONT_SIZE_LARGE, Color(COLOR_GOLD, a))
    draw_string(font, Vector2(380, 400), "BEST COMBO", HORIZONTAL_ALIGNMENT_LEFT, 200, FONT_SIZE_MED, Color(COLOR_TEXT_DIM, a))
    draw_string(font, Vector2(900, 400), "x%d" % best_combo, HORIZONTAL_ALIGNMENT_RIGHT, 200, FONT_SIZE_LARGE, Color(COLOR_HIT, a))

    var rr = Rect2(440, 480, 400, 70)
    draw_rect(rr, Color(COLOR_ACCENT_DIM, a), true)
    draw_rect(rr, Color(COLOR_ACCENT, a), false, 3.0)
    draw_string(font, Vector2(440, 525), "RETRY  [ENTER]", HORIZONTAL_ALIGNMENT_CENTER, 400, FONT_SIZE_LARGE, Color(COLOR_TEXT, a))

    var tr = Rect2(440, 570, 400, 60)
    draw_rect(tr, Color(COLOR_PANEL_LIGHT, a), true)
    draw_rect(tr, Color(COLOR_BORDER, a), false, 2.0)
    draw_string(font, Vector2(440, 610), "MENU  [ESC]", HORIZONTAL_ALIGNMENT_CENTER, 400, FONT_SIZE_MED, Color(COLOR_TEXT_DIM, a))