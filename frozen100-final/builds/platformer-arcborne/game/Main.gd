extends Node2D

const AcrobatTex = preload("res://assets/authored/acrobat.svg")
const AnchorTex = preload("res://assets/authored/anchor.svg")
const SpikeTex = preload("res://assets/authored/spike.svg")
const BeaconTex = preload("res://assets/authored/beacon.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const GRAVITY = 1400.0
const SWING_GRAVITY = 900.0
const MOVE_ACCEL = 900.0
const MAX_SPEED = 520.0
const HOOK_RANGE = 420.0
const ROPE_MIN = 60.0
const ROPE_MAX = 380.0
const PLAYER_R = 16.0
const PUMP_ACCEL = 700.0
const REEL_SPEED = 260.0
const PULL_SPEED = 900.0
const CHECKPOINT_TIME_PENALTY = 2.0

enum State { TITLE, PLAY, RESULT }
enum HookMode { SWING, PULL }

var state: int = State.TITLE
var hook_mode: int = HookMode.SWING
var font: Font

var player_pos: Vector2 = Vector2(200, 400)
var player_vel: Vector2 = Vector2.ZERO
var hooked: bool = false
var hook_anchor: Vector2 = Vector2.ZERO
var hook_anchor_idx: int = -1
var rope_len: float = 0.0
var rope_taut: bool = false
var facing: float = 1.0
var alive: bool = true
var respawn_timer: float = 0.0
var trail: Array = []

var world_idx: int = 0
var level_idx: int = 0
var run_time: float = 0.0
var best_time: float = -1.0
var medal: String = ""
var checkpoint_pos: Vector2 = Vector2(200, 400)
var checkpoint_time: float = 0.0
var deaths: int = 0
var swings: int = 0
var flash: float = 0.0
var flash_color: Color = Color.WHITE
var shake: float = 0.0
var t_anim: float = 0.0
var goal_reached: bool = false
var result_timer: float = 0.0
var particles: Array = []

var worlds: Array = []
var current_level: Dictionary = {}

var keys: Dictionary = {}

func _ready() -> void:
    font = ThemeDB.fallback_font
    _build_worlds()
    var args = OS.get_cmdline_user_args()
    var scenario = ""
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scenario = args[i + 1]
    if scenario == "play" or scenario == "swing_chain" or scenario == "pull_mode":
        _start_run(0, 0)
    elif scenario == "world2":
        _start_run(1, 0)
    elif scenario == "world3":
        _start_run(2, 0)
    elif scenario == "result":
        _start_run(0, 0)
        run_time = 24.5
        _finish_run()
    else:
        state = State.TITLE

func _build_worlds() -> void:
    worlds = [
        {
            "name": "Verdant Rift",
            "modifier": "Standard gravity",
            "sky_top": Color(0.10, 0.16, 0.28),
            "sky_bot": Color(0.28, 0.42, 0.55),
            "ground": Color(0.18, 0.30, 0.22),
            "accent": Color(0.55, 0.95, 0.75),
            "gravity_mult": 1.0,
            "wind": 0.0,
            "levels": [
                {
                    "anchors": [Vector2(420, 180), Vector2(720, 140), Vector2(1020, 200), Vector2(1180, 320)],
                    "spikes": [Rect2(560, 620, 160, 60), Rect2(880, 620, 200, 60)],
                    "platforms": [Rect2(0, 640, 480, 80), Rect2(760, 640, 120, 80), Rect2(1120, 640, 160, 80)],
                    "goal": Vector2(1200, 600),
                    "start": Vector2(180, 560),
                    "par": 22.0,
                },
            ],
        },
        {
            "name": "Gale Spires",
            "modifier": "Gusts shove mid-arc",
            "sky_top": Color(0.20, 0.10, 0.30),
            "sky_bot": Color(0.55, 0.30, 0.45),
            "ground": Color(0.30, 0.18, 0.32),
            "accent": Color(1.0, 0.75, 0.55),
            "gravity_mult": 1.0,
            "wind": 260.0,
            "levels": [
                {
                    "anchors": [Vector2(380, 160), Vector2(640, 120), Vector2(900, 180), Vector2(1140, 260)],
                    "spikes": [Rect2(500, 620, 200, 60), Rect2(820, 620, 180, 60)],
                    "platforms": [Rect2(0, 640, 440, 80), Rect2(720, 640, 100, 80), Rect2(1080, 640, 200, 80)],
                    "goal": Vector2(1180, 600),
                    "start": Vector2(160, 560),
                    "par": 20.0,
                },
            ],
        },
        {
            "name": "Hollow Moon",
            "modifier": "Low gravity glide",
            "sky_top": Color(0.05, 0.05, 0.12),
            "sky_bot": Color(0.15, 0.18, 0.30),
            "ground": Color(0.20, 0.22, 0.30),
            "accent": Color(0.65, 0.85, 1.0),
            "gravity_mult": 0.55,
            "wind": 0.0,
            "levels": [
                {
                    "anchors": [Vector2(360, 140), Vector2(620, 100), Vector2(880, 160), Vector2(1120, 220)],
                    "spikes": [Rect2(480, 620, 220, 60), Rect2(800, 620, 200, 60)],
                    "platforms": [Rect2(0, 640, 420, 80), Rect2(700, 640, 100, 80), Rect2(1060, 640, 220, 80)],
                    "goal": Vector2(1160, 600),
                    "start": Vector2(160, 560),
                    "par": 26.0,
                },
            ],
        },
    ]

func _start_run(w: int, l: int) -> void:
    world_idx = w
    level_idx = l
    current_level = worlds[w]["levels"][l]
    player_pos = current_level["start"]
    player_vel = Vector2.ZERO
    checkpoint_pos = player_pos
    checkpoint_time = 0.0
    run_time = 0.0
    deaths = 0
    swings = 0
    hooked = false
    hook_anchor_idx = -1
    alive = true
    respawn_timer = 0.0
    goal_reached = false
    result_timer = 0.0
    trail.clear()
    particles.clear()
    state = State.PLAY
    hook_mode = HookMode.SWING

func _finish_run() -> void:
    state = State.RESULT
    goal_reached = true
    result_timer = 0.0
    var par = current_level.get("par", 20.0)
    if run_time <= par * 0.75:
        medal = "GOLD"
    elif run_time <= par:
        medal = "SILVER"
    elif run_time <= par * 1.4:
        medal = "BRONZE"
    else:
        medal = "CLEAR"
    if best_time < 0.0 or run_time < best_time:
        best_time = run_time

func _input(event: InputEvent) -> void:
    if event is InputEventKey:
        var k = event as InputEventKey
        var code = k.keycode
        if k.pressed:
            keys[code] = true
        else:
            keys[code] = false
        if k.pressed and not k.echo:
            _on_key_press(code)
    elif event is InputEventMouseButton:
        var mb = event as InputEventMouseButton
        if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
            _on_click(mb.position)

func _on_key_press(code: int) -> void:
    if state == State.TITLE:
        if code == KEY_ENTER or code == KEY_SPACE:
            _start_run(0, 0)
    elif state == State.RESULT:
        if code == KEY_ENTER or code == KEY_SPACE:
            _start_run(world_idx, level_idx)
        elif code == KEY_N:
            var nw = world_idx
            var nl = level_idx + 1
            if nl >= worlds[nw]["levels"].size():
                nw += 1
                nl = 0
            if nw < worlds.size():
                _start_run(nw, nl)
        elif code == KEY_ESCAPE:
            state = State.TITLE
    elif state == State.PLAY:
        if code == KEY_1:
            hook_mode = HookMode.SWING
        elif code == KEY_2:
            hook_mode = HookMode.PULL
        elif code == KEY_R:
            _respawn(true)
        elif code == KEY_ESCAPE:
            state = State.TITLE

func _on_click(pos: Vector2) -> void:
    if state == State.TITLE:
        _start_run(0, 0)
    elif state == State.RESULT:
        if pos.y > 480:
            _start_run(world_idx, level_idx)
        else:
            var nw = world_idx
            var nl = level_idx + 1
            if nl >= worlds[nw]["levels"].size():
                nw += 1
                nl = 0
            if nw < worlds.size():
                _start_run(nw, nl)

func _process(delta: float) -> void:
    t_anim += delta
    if flash > 0.0:
        flash = max(0.0, flash - delta * 2.5)
    if shake > 0.0:
        shake = max(0.0, shake - delta * 30.0)
    for p in particles:
        p["life"] -= delta
        p["pos"] += p["vel"] * delta
        p["vel"].y += 400.0 * delta
    particles = particles.filter(func(p): return p["life"] > 0.0)
    if state == State.PLAY:
        _update_play(delta)
    elif state == State.RESULT:
        result_timer += delta
    queue_redraw()

func _update_play(delta: float) -> void:
    if not alive:
        respawn_timer -= delta
        if respawn_timer <= 0.0:
            _respawn(false)
        return
    run_time += delta
    var w = worlds[world_idx]
    var gmult = w["gravity_mult"]
    var wind = w["wind"]
    var space_held = keys.get(KEY_SPACE, false)
    var left = keys.get(KEY_LEFT, false) or keys.get(KEY_A, false)
    var right = keys.get(KEY_RIGHT, false) or keys.get(KEY_D, false)
    var up = keys.get(KEY_UP, false) or keys.get(KEY_W, false)
    var down = keys.get(KEY_DOWN, false) or keys.get(KEY_S, false)

    if space_held and not hooked:
        _try_hook()
    if not space_held and hooked:
        _release_hook()

    if hooked:
        var to_anchor = hook_anchor - player_pos
        var dist = to_anchor.length()
        if dist < 1.0:
            dist = 1.0
        var dir = to_anchor / dist
        if hook_mode == HookMode.PULL:
            player_vel = dir * PULL_SPEED
            if dist < 40.0:
                _release_hook()
                player_vel = dir * 300.0
        else:
            if up:
                rope_len = max(ROPE_MIN, rope_len - REEL_SPEED * delta)
            if down:
                rope_len = min(ROPE_MAX, rope_len + REEL_SPEED * delta)
            var tangent = Vector2(-dir.y, dir.x)
            if left:
                player_vel += tangent * -PUMP_ACCEL * delta
            if right:
                player_vel += tangent * PUMP_ACCEL * delta
            player_vel.y += GRAVITY * gmult * delta
            player_vel.x += wind * delta
            player_pos += player_vel * delta
            var new_to = hook_anchor - player_pos
            var new_dist = new_to.length()
            if new_dist > rope_len:
                var ndir = new_to / new_dist
                player_pos = hook_anchor - ndir * rope_len
                var radial = player_vel.dot(ndir)
                if radial < 0.0:
                    player_vel -= ndir * radial
                rope_taut = true
            else:
                rope_taut = false
    else:
        player_vel.y += GRAVITY * gmult * delta
        player_vel.x += wind * delta
        if left:
            player_vel.x -= MOVE_ACCEL * delta
        if right:
            player_vel.x += MOVE_ACCEL * delta
        if not left and not right:
            player_vel.x *= (1.0 - 2.0 * delta)
        player_vel.x = clamp(player_vel.x, -MAX_SPEED * 1.6, MAX_SPEED * 1.6)
        player_pos += player_vel * delta

    if player_vel.x > 20.0:
        facing = 1.0
    elif player_vel.x < -20.0:
        facing = -1.0

    trail.append({"pos": player_pos, "life": 0.4})
    for t in trail:
        t["life"] -= delta
    trail = trail.filter(func(t): return t["life"] > 0.0)

    _check_collisions()

func _try_hook() -> void:
    var anchors = current_level["anchors"]
    var best = -1
    var best_d = HOOK_RANGE
    for i in range(anchors.size()):
        var a = anchors[i]
        var d = player_pos.distance_to(a)
        if d < best_d and a.y < player_pos.y + 40.0:
            best_d = d
            best = i
    if best >= 0:
        hooked = true
        hook_anchor_idx = best
        hook_anchor = anchors[best]
        rope_len = clamp(player_pos.distance_to(hook_anchor), ROPE_MIN, ROPE_MAX)
        swings += 1
        _spawn_particles(hook_anchor, Color(0.5, 0.95, 1.0), 8)

func _release_hook() -> void:
    hooked = false
    hook_anchor_idx = -1
    _spawn_particles(player_pos, Color(1.0, 0.85, 0.4), 6)

func _check_collisions() -> void:
    var platforms = current_level["platforms"]
    var spikes = current_level["spikes"]
    var on_ground = false
    for p in platforms:
        var r = p as Rect2
        if player_pos.x > r.position.x - PLAYER_R and player_pos.x < r.position.x + r.size.x + PLAYER_R:
            if player_pos.y + PLAYER_R > r.position.y and player_pos.y - PLAYER_R < r.position.y + r.size.y:
                if player_vel.y > 0.0 and player_pos.y < r.position.y + 20.0:
                    player_pos.y = r.position.y - PLAYER_R
                    player_vel.y = 0.0
                    on_ground = true
                    if hooked:
                        _release_hook()
    for s in spikes:
        var r = s as Rect2
        if r.grow(-4.0).has_point(player_pos):
            _die()
            return
    if player_pos.y > VIEW_H + 100.0:
        _die()
        return
    if player_pos.x < -50.0 or player_pos.x > VIEW_W + 50.0:
        _die()
        return
    var goal = current_level["goal"]
    if player_pos.distance_to(goal) < 50.0:
        _finish_run()

func _die() -> void:
    if not alive:
        return
    alive = false
    deaths += 1
    respawn_timer = 0.7
    shake = 12.0
    flash = 0.6
    flash_color = Color(1.0, 0.3, 0.3)
    _spawn_particles(player_pos, Color(1.0, 0.4, 0.3), 16)
    hooked = false

func _respawn(manual: bool) -> void:
    player_pos = checkpoint_pos
    player_vel = Vector2.ZERO
    alive = true
    hooked = false
    hook_anchor_idx = -1
    trail.clear()
    if manual:
        run_time += CHECKPOINT_TIME_PENALTY
    flash = 0.4
    flash_color = Color(0.5, 0.9, 1.0)

func _spawn_particles(pos: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        var ang = randf() * TAU
        var spd = 80.0 + randf() * 200.0
        particles.append({
            "pos": pos,
            "vel": Vector2(cos(ang), sin(ang)) * spd,
            "life": 0.4 + randf() * 0.4,
            "max_life": 0.8,
            "color": col,
        })

func _draw() -> void:
    var w = worlds[world_idx] if worlds.size() > 0 else worlds[0]
    if state == State.TITLE:
        _draw_title()
    elif state == State.PLAY:
        _draw_play(w)
    elif state == State.RESULT:
        _draw_result(w)

func _draw_title() -> void:
    var sky_top = Color(0.08, 0.06, 0.18)
    var sky_bot = Color(0.30, 0.18, 0.42)
    _draw_gradient_bg(sky_top, sky_bot)
    for i in range(40):
        var x = fmod(i * 137.0 + t_anim * 8.0, VIEW_W)
        var y = fmod(i * 89.0, VIEW_H * 0.7)
        var a = 0.3 + 0.3 * sin(t_anim * 2.0 + i)
        draw_circle(Vector2(x, y), 1.5 + (i % 3), Color(1, 1, 1, a))
    var anchor_positions = [Vector2(200, 180), Vector2(500, 140), Vector2(800, 200), Vector2(1080, 160)]
    for i in range(anchor_positions.size()):
        var ap = anchor_positions[i]
        var bob = sin(t_anim * 1.5 + i) * 6.0
        draw_texture_rect(AnchorTex, Rect2(ap.x - 30, ap.y - 30 + bob, 60, 60), false)
    var swing_ang = sin(t_anim * 1.2) * 0.6
    var pivot = Vector2(640, 140)
    var rope_end = pivot + Vector2(sin(swing_ang), cos(swing_ang)) * 260.0
    draw_line(pivot, rope_end, Color(1.0, 0.85, 0.4, 0.8), 3.0)
    draw_texture_rect(AcrobatTex, Rect2(rope_end.x - 40, rope_end.y - 50, 80, 100), false)
    var title_y = 340.0
    draw_string(font, Vector2(0, title_y), "ARCBORNE", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 96, Color(1.0, 0.85, 0.4))
    draw_string(font, Vector2(0, title_y + 50), "A Grappling-Hook Swing-Momentum Time-Attack", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, Color(0.85, 0.9, 1.0))
    var pulse = 0.6 + 0.4 * sin(t_anim * 3.0)
    draw_string(font, Vector2(0, 520), "PRESS ENTER OR CLICK TO BEGIN", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(1, 1, 1, pulse))
    draw_string(font, Vector2(0, 600), "SPACE: Hook / Release   1: Swing   2: Pull   R: Respawn", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.7, 0.75, 0.85))
    draw_string(font, Vector2(0, 640), "Chain swings across three worlds. Beat the clock.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.7, 0.75, 0.85))

func _draw_play(w: Dictionary) -> void:
    var sky_top = w["sky_top"]
    var sky_bot = w["sky_bot"]
    _draw_gradient_bg(sky_top, sky_bot)
    var shake_off = Vector2.ZERO
    if shake > 0.0:
        shake_off = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
    draw_set_transform(shake_off, 0.0, Vector2.ONE)
    for i in range(30):
        var x = fmod(i * 173.0, VIEW_W)
        var y = fmod(i * 97.0, VIEW_H * 0.6)
        var a = 0.2 + 0.2 * sin(t_anim * 1.5 + i)
        draw_circle(Vector2(x, y), 1.5, Color(1, 1, 1, a))
    var platforms = current_level["platforms"]
    for p in platforms:
        var r = p as Rect2
        draw_rect(r, w["ground"])
        draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 6), w["accent"].darkened(0.3))
        for j in range(int(r.size.x / 40)):
            draw_line(Vector2(r.position.x + j * 40, r.position.y + 6), Vector2(r.position.x + j * 40, r.position.y + r.size.y), w["ground"].darkened(0.3), 2.0)
    var spikes = current_level["spikes"]
    for s in spikes:
        var r = s as Rect2
        var count = int(r.size.x / 40)
        for j in range(count):
            draw_texture_rect(SpikeTex, Rect2(r.position.x + j * 40, r.position.y, 40, 60), false)
    var anchors = current_level["anchors"]
    for i in range(anchors.size()):
        var a = anchors[i]
        var bob = sin(t_anim * 2.0 + i) * 4.0
        var is_target = hooked and hook_anchor_idx == i
        var sz = 70.0 if is_target else 56.0
        draw_texture_rect(AnchorTex, Rect2(a.x - sz * 0.5, a.y - sz * 0.5 + bob, sz, sz), false)
    var goal = current_level["goal"]
    var goal_bob = sin(t_anim * 2.5) * 6.0
    draw_texture_rect(BeaconTex, Rect2(goal.x - 40, goal.y - 100 + goal_bob, 80, 112), false)
    if hooked:
        var rope_col = Color(1.0, 0.85, 0.4) if hook_mode == HookMode.SWING else Color(1.0, 0.5, 0.3)
        draw_line(player_pos, hook_anchor, rope_col, 4.0)
        draw_circle(hook_anchor, 8.0, rope_col)
    for t in trail:
        var a = t["life"] / 0.4
        draw_circle(t["pos"], PLAYER_R * 0.6 * a, Color(1.0, 0.85, 0.4, a * 0.4))
    for p in particles:
        var a = p["life"] / p["max_life"]
        draw_circle(p["pos"], 4.0 * a, Color(p["color"].r, p["color"].g, p["color"].b, a))
    if alive:
        var psz = 64.0
        var flip = facing < 0.0
        var rect = Rect2(player_pos.x - psz * 0.5, player_pos.y - psz * 0.7, psz, psz * 1.2)
        if flip:
            draw_set_transform(shake_off + Vector2(player_pos.x, player_pos.y), 0.0, Vector2(-1, 1))
            draw_texture_rect(AcrobatTex, Rect2(-psz * 0.5, -psz * 0.7, psz, psz * 1.2), false)
            draw_set_transform(shake_off, 0.0, Vector2.ONE)
        else:
            draw_texture_rect(AcrobatTex, rect, false)
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    _draw_hud(w)
    if flash > 0.0:
        draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(flash_color.r, flash_color.g, flash_color.b, flash * 0.4))
    if not alive:
        draw_string(font, Vector2(0, 360), "RESPAWNING...", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, Color(1, 0.5, 0.4))

func _draw_hud(w: Dictionary) -> void:
    draw_rect(Rect2(0, 0, VIEW_W, 70), Color(0.05, 0.05, 0.10, 0.85))
    draw_line(Vector2(0, 70), Vector2(VIEW_W, 70), w["accent"], 3.0)
    draw_string(font, Vector2(24, 44), w["name"], HORIZONTAL_ALIGNMENT_LEFT, 400, 30, w["accent"])
    draw_string(font, Vector2(24, 62), w["modifier"], HORIZONTAL_ALIGNMENT_LEFT, 400, 18, Color(0.7, 0.75, 0.85))
    var time_str = "%.2f" % run_time
    draw_string(font, Vector2(0, 48), time_str, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 40, Color(1.0, 0.95, 0.7))
    var mode_str = "SWING" if hook_mode == HookMode.SWING else "PULL"
    var mode_col = Color(1.0, 0.85, 0.4) if hook_mode == HookMode.SWING else Color(1.0, 0.5, 0.3)
    draw_rect(Rect2(VIEW_W - 220, 14, 200, 42), Color(0.1, 0.1, 0.15, 0.9))
    draw_rect(Rect2(VIEW_W - 220, 14, 200, 42), mode_col, false, 2.0)
    draw_string(font, Vector2(VIEW_W - 220, 44), "MODE: " + mode_str, HORIZONTAL_ALIGNMENT_CENTER, 200, 24, mode_col)
    draw_string(font, Vector2(VIEW_W - 460, 44), "Swings: %d" % swings, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(0.8, 0.85, 0.95))
    draw_string(font, Vector2(VIEW_W - 460, 62), "Deaths: %d" % deaths, HORIZONTAL_ALIGNMENT_LEFT, 200, 18, Color(0.7, 0.75, 0.85))

func _draw_result(w: Dictionary) -> void:
    _draw_gradient_bg(Color(0.05, 0.05, 0.12), Color(0.20, 0.15, 0.30))
    for i in range(30):
        var x = fmod(i * 173.0 + t_anim * 20.0, VIEW_W)
        var y = fmod(i * 97.0, VIEW_H * 0.6)
        draw_circle(Vector2(x, y), 1.5, Color(1, 1, 1, 0.3))
    draw_rect(Rect2(240, 100, 800, 520), Color(0.08, 0.08, 0.14, 0.95))
    draw_rect(Rect2(240, 100, 800, 520), w["accent"], false, 4.0)
    draw_string(font, Vector2(0, 180), "COURSE COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, w["accent"])
    draw_string(font, Vector2(0, 240), w["name"], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(0.85, 0.9, 1.0))
    var medal_col = Color(1.0, 0.85, 0.4)
    if medal == "SILVER":
        medal_col = Color(0.85, 0.9, 1.0)
    elif medal == "BRONZE":
        medal_col = Color(0.9, 0.6, 0.35)
    elif medal == "CLEAR":
        medal_col = Color(0.7, 0.75, 0.85)
    draw_circle(Vector2(640, 320), 50, medal_col)
    draw_circle(Vector2(640, 320), 40, medal_col.darkened(0.3))
    draw_string(font, Vector2(0, 330), medal, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(0.1, 0.1, 0.15))
    draw_string(font, Vector2(0, 420), "TIME: %.2f" % run_time, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 36, Color(1.0, 0.95, 0.7))
    draw_string(font, Vector2(0, 460), "Swings: %d   Deaths: %d" % [swings, deaths], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, Color(0.8, 0.85, 0.95))
    if best_time >= 0.0:
        draw_string(font, Vector2(0, 495), "Best: %.2f" % best_time, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.7, 0.75, 0.85))
    var pulse = 0.6 + 0.4 * sin(t_anim * 3.0)
    draw_string(font, Vector2(0, 560), "ENTER: Retry    N: Next Course    ESC: Title", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, Color(1, 1, 1, pulse))

func _draw_gradient_bg(top: Color, bot: Color) -> void:
    var steps = 24
    for i in range(steps):
        var t = float(i) / float(steps)
        var c = top.lerp(bot, t)
        draw_rect(Rect2(0, VIEW_H * t, VIEW_W, VIEW_H / steps + 1), c)