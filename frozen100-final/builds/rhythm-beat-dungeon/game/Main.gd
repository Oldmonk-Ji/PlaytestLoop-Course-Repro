extends Node2D

const HERO = preload("res://assets/authored/hero.svg")
const SKELETON = preload("res://assets/authored/skeleton.svg")
const SLIME = preload("res://assets/authored/slime.svg")
const WRAITH = preload("res://assets/authored/wraith.svg")
const BOSS = preload("res://assets/authored/boss.svg")
const TITLE_BG = preload("res://assets/authored/title_dungeon.svg")

const GRID_W = 11
const GRID_H = 9
const TILE = 64
const GRID_OX = 128
const GRID_OY = 96
const BPM = 120.0
const BEAT_SEC = 60.0 / BPM
const PERFECT_WINDOW = 0.11
const GOOD_WINDOW = 0.22

enum State { TITLE, PLAY, SHOP, RESULT, VICTORY }

var state: int = State.TITLE
var t: float = 0.0
var beat_phase: float = 0.0
var beat_count: int = 0
var last_beat_time: float = -1.0

var player_pos: Vector2i = Vector2i(5, 7)
var player_hp: int = 10
var player_max_hp: int = 10
var player_gold: int = 0
var player_weapon: String = "sword"
var player_armor: int = 0
var floor_num: int = 1
var score: int = 0
var combo: int = 0
var best_combo: int = 0

var enemies: Array = []
var loot: Array = []
var particles: Array = []
var floaters: Array = []
var walls: Dictionary = {}

var feedback_text: String = ""
var feedback_color: Color = Color.WHITE
var feedback_timer: float = 0.0
var shake: float = 0.0
var flash: float = 0.0
var hit_flash: float = 0.0

var shop_buttons: Array = []
var title_play_rect: Rect2 = Rect2(490, 470, 300, 80)
var shop_continue_rect: Rect2 = Rect2(490, 600, 300, 70)
var result_rect: Rect2 = Rect2(490, 520, 300, 80)

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var scenario: String = ""

func _ready() -> void:
    var args = OS.get_cmdline_user_args()
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scenario = args[i + 1]
    rng.seed = 12345
    if scenario == "battle":
        _start_game()
        _setup_floor(1)
    elif scenario == "boss":
        _start_game()
        floor_num = 3
        _setup_floor(3)
    elif scenario == "shop":
        _start_game()
        player_gold = 120
        state = State.SHOP
        _build_shop()
    elif scenario == "victory":
        _start_game()
        state = State.VICTORY
    elif scenario == "title_flow":
        state = State.TITLE
    else:
        state = State.TITLE

func _start_game() -> void:
    player_hp = 10
    player_max_hp = 10
    player_gold = 0
    player_weapon = "sword"
    player_armor = 0
    floor_num = 1
    score = 0
    combo = 0
    best_combo = 0
    player_pos = Vector2i(5, 7)
    state = State.PLAY
    _setup_floor(1)

func _setup_floor(f: int) -> void:
    enemies.clear()
    loot.clear()
    particles.clear()
    floaters.clear()
    walls.clear()
    player_pos = Vector2i(5, 7)
    for x in range(GRID_W):
        walls[Vector2i(x, 0)] = true
        walls[Vector2i(x, GRID_H - 1)] = true
    for y in range(GRID_H):
        walls[Vector2i(0, y)] = true
        walls[Vector2i(GRID_W - 1, y)] = true
    walls[Vector2i(3, 3)] = true
    walls[Vector2i(7, 3)] = true
    walls[Vector2i(5, 4)] = true
    if f == 1:
        _spawn_enemy("skeleton", Vector2i(3, 2))
        _spawn_enemy("slime", Vector2i(7, 2))
        _spawn_enemy("skeleton", Vector2i(5, 1))
    elif f == 2:
        _spawn_enemy("wraith", Vector2i(3, 2))
        _spawn_enemy("skeleton", Vector2i(7, 2))
        _spawn_enemy("slime", Vector2i(5, 1))
        _spawn_enemy("wraith", Vector2i(8, 4))
    else:
        _spawn_enemy("boss", Vector2i(5, 2))
        _spawn_enemy("skeleton", Vector2i(2, 3))
        _spawn_enemy("slime", Vector2i(8, 3))

func _spawn_enemy(kind: String, pos: Vector2i) -> void:
    var e = {
        "kind": kind,
        "pos": pos,
        "hp": 3,
        "max_hp": 3,
        "pattern": 2,
        "timer": 0,
        "telegraph": 0.0,
        "flash": 0.0,
        "alive": true,
    }
    if kind == "skeleton":
        e.hp = 3; e.max_hp = 3; e.pattern = 2
    elif kind == "slime":
        e.hp = 2; e.max_hp = 2; e.pattern = 1
    elif kind == "wraith":
        e.hp = 4; e.max_hp = 4; e.pattern = 4
    elif kind == "boss":
        e.hp = 12; e.max_hp = 12; e.pattern = 3
    enemies.append(e)

func _process(delta: float) -> void:
    t += delta
    beat_phase += delta
    if beat_phase >= BEAT_SEC:
        beat_phase -= BEAT_SEC
        beat_count += 1
        last_beat_time = t
        _on_beat()
    if feedback_timer > 0:
        feedback_timer -= delta
    if shake > 0:
        shake = max(0.0, shake - delta * 30.0)
    if flash > 0:
        flash = max(0.0, flash - delta * 3.0)
    if hit_flash > 0:
        hit_flash = max(0.0, hit_flash - delta * 4.0)
    for p in particles:
        p.pos += p.vel * delta
        p.vel.y += 400 * delta
        p.life -= delta
    particles = particles.filter(func(p): return p.life > 0)
    for f in floaters:
        f.pos.y -= 40 * delta
        f.life -= delta
    floaters = floaters.filter(func(f): return f.life > 0)
    for e in enemies:
        if e.flash > 0:
            e.flash = max(0.0, e.flash - delta * 4.0)
        if e.telegraph > 0:
            e.telegraph = max(0.0, e.telegraph - delta)
    queue_redraw()

func _on_beat() -> void:
    if state != State.PLAY:
        return
    for e in enemies:
        if not e.alive:
            continue
        e.timer += 1
        if e.timer >= e.pattern:
            e.timer = 0
            e.telegraph = 0.5
            _enemy_attack(e)

func _enemy_attack(e) -> void:
    var dist = abs(e.pos.x - player_pos.x) + abs(e.pos.y - player_pos.y)
    if e.kind == "skeleton" and dist <= 1:
        _damage_player(1)
    elif e.kind == "slime":
        var dirs = [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]
        var d = dirs[rng.randi() % 4]
        var np = e.pos + d
        if _is_walkable(np) and np != player_pos:
            e.pos = np
    elif e.kind == "wraith":
        var spots = [Vector2i(2,2), Vector2i(8,2), Vector2i(2,6), Vector2i(8,6)]
        e.pos = spots[rng.randi() % 4]
        if dist <= 2:
            _damage_player(1)
    elif e.kind == "boss":
        if dist <= 2:
            _damage_player(2)
        else:
            var dirs = [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]
            var d = dirs[rng.randi() % 4]
            var np = e.pos + d
            if _is_walkable(np) and np != player_pos:
                e.pos = np

func _damage_player(amt: int) -> void:
    var reduced = max(1, amt - player_armor)
    player_hp -= reduced
    shake = 8.0
    hit_flash = 1.0
    _add_floater("-" + str(reduced), _tile_center(player_pos) + Vector2(0, -30), Color(1, 0.3, 0.3))
    if player_hp <= 0:
        player_hp = 0
        state = State.RESULT

func _is_walkable(p: Vector2i) -> bool:
    if p.x < 0 or p.y < 0 or p.x >= GRID_W or p.y >= GRID_H:
        return false
    if walls.has(p):
        return false
    for e in enemies:
        if e.alive and e.pos == p:
            return false
    return true

func _tile_center(p: Vector2i) -> Vector2:
    return Vector2(GRID_OX + p.x * TILE + TILE / 2, GRID_OY + p.y * TILE + TILE / 2)

func _timing_quality() -> String:
    var phase = beat_phase
    var dist = min(phase, BEAT_SEC - phase)
    if dist <= PERFECT_WINDOW:
        return "perfect"
    elif dist <= GOOD_WINDOW:
        return "good"
    return "miss"

func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        var kc = event.keycode
        if state == State.TITLE:
            if kc == KEY_ENTER or kc == KEY_SPACE:
                _start_game()
                _setup_floor(1)
            return
        if state == State.RESULT:
            if kc == KEY_ENTER or kc == KEY_SPACE:
                state = State.TITLE
            return
        if state == State.VICTORY:
            if kc == KEY_ENTER or kc == KEY_SPACE:
                state = State.TITLE
            return
        if state == State.SHOP:
            if kc == KEY_ENTER or kc == KEY_SPACE:
                _leave_shop()
            return
        if state == State.PLAY:
            if kc == KEY_UP or kc == KEY_W:
                _try_move(Vector2i(0, -1))
            elif kc == KEY_DOWN or kc == KEY_S:
                _try_move(Vector2i(0, 1))
            elif kc == KEY_LEFT or kc == KEY_A:
                _try_move(Vector2i(-1, 0))
            elif kc == KEY_RIGHT or kc == KEY_D:
                _try_move(Vector2i(1, 0))
            elif kc == KEY_SPACE or kc == KEY_J:
                _try_attack()
            elif kc == KEY_ESCAPE:
                state = State.TITLE
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        var mp = event.position
        if state == State.TITLE:
            if title_play_rect.has_point(mp):
                _start_game()
                _setup_floor(1)
        elif state == State.RESULT or state == State.VICTORY:
            if result_rect.has_point(mp):
                state = State.TITLE
        elif state == State.SHOP:
            if shop_continue_rect.has_point(mp):
                _leave_shop()
            else:
                for b in shop_buttons:
                    if b.rect.has_point(mp):
                        _buy(b.id)
                        break

func _try_move(dir: Vector2i) -> void:
    var q = _timing_quality()
    if q == "miss":
        _show_feedback("STUMBLE!", Color(0.7, 0.7, 0.7))
        combo = 0
        return
    var np = player_pos + dir
    if not _is_walkable(np):
        _show_feedback("BLOCKED", Color(0.8, 0.6, 0.4))
        return
    player_pos = np
    if q == "perfect":
        combo += 1
        best_combo = max(best_combo, combo)
        _show_feedback("PERFECT x" + str(combo), Color(1, 0.85, 0.3))
        _spawn_particles(_tile_center(np), Color(1, 0.85, 0.3), 8)
    else:
        combo = 0
        _show_feedback("GOOD", Color(0.5, 0.9, 1.0))
    _check_pickup()

func _try_attack() -> void:
    var q = _timing_quality()
    var dmg = 1
    if q == "perfect":
        dmg = 2
        combo += 1
        best_combo = max(best_combo, combo)
        _show_feedback("PERFECT STRIKE!", Color(1, 0.85, 0.3))
    elif q == "good":
        _show_feedback("HIT", Color(0.5, 0.9, 1.0))
        combo = 0
    else:
        _show_feedback("MISS", Color(0.7, 0.7, 0.7))
        combo = 0
        return
    var range_tiles = 1
    if player_weapon == "spear":
        range_tiles = 2
    var hit_any = false
    for e in enemies:
        if not e.alive:
            continue
        var dist = abs(e.pos.x - player_pos.x) + abs(e.pos.y - player_pos.y)
        if dist <= range_tiles:
            e.hp -= dmg
            e.flash = 1.0
            hit_any = true
            _spawn_particles(_tile_center(e.pos), Color(1, 0.4, 0.3), 10)
            _add_floater("-" + str(dmg), _tile_center(e.pos) + Vector2(0, -20), Color(1, 0.9, 0.4))
            if e.hp <= 0:
                e.alive = false
                _on_enemy_killed(e)
    if not hit_any:
        _show_feedback("WHIFF", Color(0.7, 0.7, 0.7))

func _on_enemy_killed(e) -> void:
    var gold = 5
    if e.kind == "skeleton": gold = 8
    elif e.kind == "slime": gold = 5
    elif e.kind == "wraith": gold = 12
    elif e.kind == "boss": gold = 50
    player_gold += gold
    score += gold * 10
    _add_floater("+" + str(gold) + "g", _tile_center(e.pos) + Vector2(0, -40), Color(1, 0.85, 0.3))
    _spawn_particles(_tile_center(e.pos), Color(1, 0.85, 0.3), 16)
    if e.kind == "boss":
        state = State.VICTORY
        return
    if rng.randf() < 0.3:
        loot.append({"pos": e.pos, "kind": "potion"})
    var alive_count = 0
    for en in enemies:
        if en.alive:
            alive_count += 1
    if alive_count == 0:
        _floor_clear()

func _floor_clear() -> void:
    _show_feedback("FLOOR CLEAR!", Color(1, 0.85, 0.3))
    state = State.SHOP
    _build_shop()

func _check_pickup() -> void:
    for l in loot:
        if l.pos == player_pos:
            if l.kind == "potion":
                player_hp = min(player_max_hp, player_hp + 3)
                _add_floater("+3 HP", _tile_center(player_pos) + Vector2(0, -40), Color(0.4, 1, 0.4))
            loot.erase(l)
            break

func _build_shop() -> void:
    shop_buttons = [
        {"id": "potion", "rect": Rect2(200, 260, 260, 120), "label": "Potion", "cost": 20, "desc": "+3 HP"},
        {"id": "spear", "rect": Rect2(510, 260, 260, 120), "label": "Spear", "cost": 40, "desc": "Range 2"},
        {"id": "dagger", "rect": Rect2(820, 260, 260, 120), "label": "Dagger", "cost": 40, "desc": "Fast"},
        {"id": "armor", "rect": Rect2(200, 420, 260, 120), "label": "Armor", "cost": 50, "desc": "-1 dmg"},
        {"id": "heal", "rect": Rect2(510, 420, 260, 120), "label": "Full Heal", "cost": 30, "desc": "Max HP"},
    ]

func _buy(id: String) -> void:
    for b in shop_buttons:
        if b.id == id:
            if player_gold < b.cost:
                _show_feedback("NOT ENOUGH GOLD", Color(1, 0.4, 0.4))
                return
            player_gold -= b.cost
            if id == "potion":
                player_hp = min(player_max_hp, player_hp + 3)
            elif id == "spear":
                player_weapon = "spear"
            elif id == "dagger":
                player_weapon = "dagger"
            elif id == "armor":
                player_armor = min(2, player_armor + 1)
            elif id == "heal":
                player_hp = player_max_hp
            _show_feedback("PURCHASED!", Color(0.4, 1, 0.4))
            return

func _leave_shop() -> void:
    floor_num += 1
    if floor_num > 3:
        state = State.VICTORY
        return
    _setup_floor(floor_num)
    state = State.PLAY

func _show_feedback(txt: String, col: Color) -> void:
    feedback_text = txt
    feedback_color = col
    feedback_timer = 0.8

func _add_floater(txt: String, pos: Vector2, col: Color) -> void:
    floaters.append({"text": txt, "pos": pos, "color": col, "life": 1.0})

func _spawn_particles(pos: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        var ang = rng.randf() * TAU
        var spd = 80 + rng.randf() * 160
        particles.append({
            "pos": pos,
            "vel": Vector2(cos(ang), sin(ang)) * spd,
            "color": col,
            "life": 0.5 + rng.randf() * 0.3,
        })

func _draw() -> void:
    var font = ThemeDB.fallback_font
    if state == State.TITLE:
        _draw_title(font)
    elif state == State.PLAY:
        _draw_play(font)
    elif state == State.SHOP:
        _draw_shop(font)
    elif state == State.RESULT:
        _draw_result(font, false)
    elif state == State.VICTORY:
        _draw_result(font, true)

func _draw_title(font: Font) -> void:
    draw_texture_rect(TITLE_BG, Rect2(0, 0, 1280, 720), false)
    var pulse = 1.0 + sin(t * TAU / BEAT_SEC) * 0.06
    var title = "RHYTHM BEAT DUNGEON"
    var fs = int(64 * pulse)
    var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
    draw_string(font, Vector2(640 - tw / 2, 200), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.85, 0.3))
    var sub = "Dance through the dark. Strike on the beat."
    var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
    draw_string(font, Vector2(640 - sw / 2, 260), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.8, 0.75, 0.95))
    var btn_col = Color(0.35, 0.2, 0.5) if not title_play_rect.has_point(get_local_mouse_position()) else Color(0.5, 0.3, 0.7)
    draw_rect(title_play_rect, btn_col)
    draw_rect(title_play_rect, Color(1, 0.85, 0.3), false, 4)
    var ptxt = "PLAY"
    var pw = font.get_string_size(ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
    draw_string(font, Vector2(title_play_rect.position.x + title_play_rect.size.x / 2 - pw / 2, title_play_rect.position.y + 54), ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 0.95, 0.8))
    var hint = "ENTER / SPACE to begin"
    var hw = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
    draw_string(font, Vector2(640 - hw / 2, 600), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 0.65, 0.85))
    var ctrl = "Arrows/WASD move  •  SPACE attack  •  Hit the beat!"
    var cw = font.get_string_size(ctrl, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
    draw_string(font, Vector2(640 - cw / 2, 650), ctrl, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.6, 0.55, 0.75))

func _draw_play(font: Font) -> void:
    var shake_off = Vector2(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake))
    draw_set_transform(shake_off)
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.04, 0.12))
    for x in range(GRID_W):
        for y in range(GRID_H):
            var r = Rect2(GRID_OX + x * TILE, GRID_OY + y * TILE, TILE, TILE)
            var p = Vector2i(x, y)
            if walls.has(p):
                draw_rect(r, Color(0.15, 0.1, 0.22))
                draw_rect(r.grow(-4), Color(0.22, 0.16, 0.3))
            else:
                var shade = 0.10 + ((x + y) % 2) * 0.03
                draw_rect(r, Color(shade, shade * 0.7, shade * 1.4))
                draw_rect(r, Color(0.25, 0.18, 0.35), false, 2)
    for l in loot:
        var c = _tile_center(l.pos)
        draw_circle(c, 18, Color(0.4, 1, 0.4))
        draw_circle(c, 12, Color(0.8, 1, 0.8))
    for e in enemies:
        if not e.alive:
            continue
        var c = _tile_center(e.pos)
        var tex = SKELETON
        if e.kind == "slime": tex = SLIME
        elif e.kind == "wraith": tex = WRAITH
        elif e.kind == "boss": tex = BOSS
        var sz = Vector2(56, 64)
        if e.kind == "boss": sz = Vector2(96, 108)
        if e.telegraph > 0:
            var tp = e.telegraph / 0.5
            draw_circle(c, 40 + (1 - tp) * 20, Color(1, 0.3, 0.3, 0.3 * tp))
        var tint = Color.WHITE
        if e.flash > 0:
            tint = Color(1, 0.5, 0.5)
        draw_texture_rect(tex, Rect2(c - sz / 2, sz), false, tint)
        var hpw = 50
        var hpr = float(e.hp) / float(e.max_hp)
        draw_rect(Rect2(c.x - hpw / 2, c.y - sz.y / 2 - 14, hpw, 8), Color(0.2, 0.1, 0.1))
        draw_rect(Rect2(c.x - hpw / 2, c.y - sz.y / 2 - 14, hpw * hpr, 8), Color(1, 0.3, 0.3))
    var pc = _tile_center(player_pos)
    var ptint = Color.WHITE
    if hit_flash > 0:
        ptint = Color(1, 0.4, 0.4)
    draw_texture_rect(HERO, Rect2(pc - Vector2(30, 36), Vector2(60, 70)), false, ptint)
    for p in particles:
        var a = clamp(p.life * 2, 0, 1)
        draw_circle(p.pos, 5, Color(p.color.r, p.color.g, p.color.b, a))
    for f in floaters:
        var a = clamp(f.life, 0, 1)
        var fw = font.get_string_size(f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
        draw_string(font, f.pos - Vector2(fw / 2, 0), f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(f.color.r, f.color.g, f.color.b, a))
    draw_set_transform(Vector2.ZERO)
    _draw_hud(font)
    _draw_beat_bar(font)
    if feedback_timer > 0:
        var a = clamp(feedback_timer * 2, 0, 1)
        var fw = font.get_string_size(feedback_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
        draw_string(font, Vector2(640 - fw / 2, 660), feedback_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(feedback_color.r, feedback_color.g, feedback_color.b, a))
    if hit_flash > 0:
        draw_rect(Rect2(0, 0, 1280, 720), Color(1, 0, 0, hit_flash * 0.25))

func _draw_hud(font: Font) -> void:
    draw_rect(Rect2(0, 0, 1280, 80), Color(0.1, 0.06, 0.18, 0.95))
    draw_rect(Rect2(0, 78, 1280, 4), Color(1, 0.85, 0.3))
    draw_string(font, Vector2(30, 50), "FLOOR " + str(floor_num), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 0.85, 0.3))
    draw_string(font, Vector2(240, 50), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.9, 0.9, 1))
    for i in range(player_max_hp):
        var col = Color(1, 0.3, 0.3) if i < player_hp else Color(0.25, 0.15, 0.2)
        draw_rect(Rect2(290 + i * 26, 26, 22, 28), col)
        draw_rect(Rect2(290 + i * 26, 26, 22, 28), Color(0.5, 0.2, 0.3), false, 2)
    draw_string(font, Vector2(620, 50), "GOLD: " + str(player_gold), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 0.85, 0.3))
    draw_string(font, Vector2(880, 50), "COMBO: " + str(combo), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.5, 0.9, 1))
    draw_string(font, Vector2(1120, 50), "WPN: " + player_weapon.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.8, 1))

func _draw_beat_bar(font: Font) -> void:
    var bar_rect = Rect2(340, 690, 600, 24)
    draw_rect(bar_rect, Color(0.1, 0.06, 0.18))
    draw_rect(bar_rect, Color(0.4, 0.3, 0.5), false, 3)
    var phase = beat_phase / BEAT_SEC
    var marker_x = bar_rect.position.x + phase * bar_rect.size.x
    var perfect_zone = PERFECT_WINDOW / BEAT_SEC * bar_rect.size.x
    draw_rect(Rect2(bar_rect.position.x, bar_rect.position.y, perfect_zone, bar_rect.size.y), Color(1, 0.85, 0.3, 0.4))
    draw_rect(Rect2(bar_rect.position.x + bar_rect.size.x - perfect_zone, bar_rect.position.y, perfect_zone, bar_rect.size.y), Color(1, 0.85, 0.3, 0.4))
    draw_circle(Vector2(marker_x, bar_rect.position.y + 12), 14, Color(1, 0.85, 0.3))
    draw_circle(Vector2(marker_x, bar_rect.position.y + 12), 8, Color(1, 1, 0.9))
    var lbl = "BEAT"
    draw_string(font, Vector2(280, 712), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.85, 0.3))
    var bpm_lbl = str(int(BPM)) + " BPM"
    draw_string(font, Vector2(960, 712), bpm_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 0.65, 0.85))

func _draw_shop(font: Font) -> void:
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.05, 0.14))
    draw_rect(Rect2(0, 0, 1280, 100), Color(0.15, 0.08, 0.22))
    draw_rect(Rect2(0, 98, 1280, 4), Color(1, 0.85, 0.3))
    var title = "THE WANDERING MERCHANT"
    var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
    draw_string(font, Vector2(640 - tw / 2, 66), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 0.85, 0.3))
    draw_string(font, Vector2(40, 160), "GOLD: " + str(player_gold), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 0.85, 0.3))
    draw_string(font, Vector2(40, 200), "HP: " + str(player_hp) + "/" + str(player_max_hp), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 0.5, 0.5))
    draw_string(font, Vector2(40, 240), "Weapon: " + player_weapon, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.7, 0.9, 1))
    for b in shop_buttons:
        var r = b.rect
        var hover = r.has_point(get_local_mouse_position())
        var col = Color(0.25, 0.15, 0.35) if not hover else Color(0.35, 0.22, 0.48)
        draw_rect(r, col)
        draw_rect(r, Color(1, 0.85, 0.3), false, 3)
        draw_string(font, r.position + Vector2(20, 44), b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 0.95, 0.8))
        draw_string(font, r.position + Vector2(20, 82), b.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.8, 1))
        draw_string(font, r.position + Vector2(20, 110), str(b.cost) + "g", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.85, 0.3))
    var cr = shop_continue_rect
    var chover = cr.has_point(get_local_mouse_position())
    draw_rect(cr, Color(0.3, 0.5, 0.3) if not chover else Color(0.4, 0.65, 0.4))
    draw_rect(cr, Color(1, 0.85, 0.3), false, 3)
    var ct = "DESCEND"
    var cw = font.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
    draw_string(font, Vector2(cr.position.x + cr.size.x / 2 - cw / 2, cr.position.y + 48), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 1, 0.9))
    if feedback_timer > 0:
        var a = clamp(feedback_timer * 2, 0, 1)
        var fw = font.get_string_size(feedback_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
        draw_string(font, Vector2(640 - fw / 2, 580), feedback_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(feedback_color.r, feedback_color.g, feedback_color.b, a))

func _draw_result(font: Font, win: bool) -> void:
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.03, 0.1))
    var title = "VICTORY!" if win else "YOU FELL"
    var col = Color(1, 0.85, 0.3) if win else Color(1, 0.3, 0.3)
    var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 80).x
    draw_string(font, Vector2(640 - tw / 2, 200), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 80, col)
    var sub = "The dungeon's rhythm falls silent." if win else "The beat goes on without you."
    var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
    draw_string(font, Vector2(640 - sw / 2, 260), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.8, 0.75, 0.95))
    draw_string(font, Vector2(440, 340), "Score: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 0.9, 0.6))
    draw_string(font, Vector2(440, 390), "Best Combo: " + str(best_combo), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.5, 0.9, 1))
    draw_string(font, Vector2(440, 440), "Floor Reached: " + str(floor_num), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.8, 0.8, 1))
    var r = result_rect
    var hover = r.has_point(get_local_mouse_position())
    draw_rect(r, Color(0.35, 0.2, 0.5) if not hover else Color(0.5, 0.3, 0.7))
    draw_rect(r, Color(1, 0.85, 0.3), false, 4)
    var bt = "RETURN TO TITLE"
    var bw = font.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
    draw_string(font, Vector2(r.position.x + r.size.x / 2 - bw / 2, r.position.y + 52), bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 0.95, 0.8))