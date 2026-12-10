extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const TURRET_SVG = preload("res://assets/authored/turret.svg")
const ENEMY_SVG = preload("res://assets/authored/enemy.svg")
const BOSS_SVG = preload("res://assets/authored/boss.svg")
const ARENA_SVG = preload("res://assets/authored/arena.svg")
const PANEL_SVG = preload("res://assets/authored/panel.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const ARENA_CENTER = Vector2(640, 360)
const ARENA_RADIUS = 300.0

enum State { TITLE, DIFFICULTY, PLAYING, SHOP, RESULT }

var state: int = State.TITLE
var difficulty: int = 1
var difficulty_names: Array = ["RECRUIT", "VETERAN", "COMMANDER"]
var difficulty_mult: Array = [0.8, 1.0, 1.3]

var wave: int = 1
var max_waves: int = 20
var currency: int = 0
var enemies_destroyed: int = 0
var upgrades_purchased: int = 0
var player_hp: float = 100.0
var player_max_hp: float = 100.0
var player_pos: Vector2 = ARENA_CENTER
var player_vel: Vector2 = Vector2.ZERO
var aim_angle: float = 0.0
var fire_cooldown: float = 0.0
var fire_rate: float = 0.35
var bullet_damage: float = 12.0
var bullet_spread: int = 1
var bullet_speed: float = 900.0
var shield: float = 0.0
var mines: int = 0
var airstrikes: int = 0

var bullets: Array = []
var enemy_bullets: Array = []
var enemies: Array = []
var particles: Array = []
var mines_active: Array = []
var floaters: Array = []

var wave_active: bool = false
var wave_spawn_timer: float = 0.0
var wave_spawn_queue: Array = []
var wave_clear_timer: float = 0.0
var boss_active: bool = false
var boss_ref: Dictionary = {}

var shop_cards: Array = []
var shop_hover: int = -1
var shop_rects: Array = []

var time: float = 0.0
var rng = RandomNumberGenerator.new()
var scenario: String = ""
var mouse_pos: Vector2 = Vector2(640, 360)
var mouse_down: bool = false
var keys: Dictionary = {}

var title_btn: Rect2 = Rect2(490, 440, 300, 70)
var diff_btns: Array = []
var result_btn: Rect2 = Rect2(490, 560, 300, 70)

func _ready() -> void:
    rng.seed = 12345
    var args = OS.get_cmdline_user_args()
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scenario = args[i + 1]
    _setup_scenario()
    set_process(true)

func _setup_scenario() -> void:
    if scenario == "title_flow":
        state = State.TITLE
    elif scenario == "battle":
        state = State.PLAYING
        wave = 1
        currency = 40
        _start_wave()
    elif scenario == "boss":
        state = State.PLAYING
        wave = 5
        currency = 120
        bullet_damage = 20.0
        fire_rate = 0.22
        _start_wave()
    elif scenario == "shop":
        state = State.SHOP
        wave = 3
        currency = 150
        _open_shop()
    elif scenario == "result":
        state = State.RESULT
        wave = 12
        enemies_destroyed = 87
        upgrades_purchased = 9
    else:
        state = State.TITLE

func _start_wave() -> void:
    wave_active = true
    wave_spawn_timer = 0.0
    wave_spawn_queue.clear()
    boss_active = false
    boss_ref = {}
    var count = 4 + wave * 2
    var is_boss = (wave % 5 == 0)
    if is_boss:
        count = 3 + wave / 2
    for i in range(count):
        var angle = rng.randf() * TAU
        var dist = ARENA_RADIUS + 40.0
        var pos = ARENA_CENTER + Vector2(cos(angle), sin(angle)) * dist
        var kind = "grunt"
        var r = rng.randf()
        if wave >= 3 and r < 0.25:
            kind = "rusher"
        elif wave >= 4 and r < 0.45:
            kind = "tank"
        elif wave >= 6 and r < 0.55:
            kind = "shielded"
        wave_spawn_queue.append({"pos": pos, "kind": kind, "delay": i * 0.35})
    if is_boss:
        boss_active = true
        var bpos = ARENA_CENTER + Vector2(0, -ARENA_RADIUS - 60)
        boss_ref = _make_enemy(bpos, "boss")
        enemies.append(boss_ref)

func _make_enemy(pos: Vector2, kind: String) -> Dictionary:
    var hp = 30.0
    var speed = 60.0
    var dmg = 8.0
    var radius = 18.0
    var color = Color(1, 0.4, 0.4)
    var score = 5
    if kind == "rusher":
        hp = 18.0; speed = 140.0; dmg = 6.0; radius = 14.0; color = Color(1, 0.7, 0.2); score = 6
    elif kind == "tank":
        hp = 90.0; speed = 35.0; dmg = 14.0; radius = 26.0; color = Color(0.6, 0.4, 0.9); score = 12
    elif kind == "shielded":
        hp = 60.0; speed = 50.0; dmg = 10.0; radius = 22.0; color = Color(0.3, 0.8, 1.0); score = 10
    elif kind == "boss":
        hp = 600.0 * difficulty_mult[difficulty]; speed = 25.0; dmg = 25.0; radius = 50.0; color = Color(1, 0.5, 0.1); score = 100
    hp *= difficulty_mult[difficulty]
    return {
        "pos": pos, "hp": hp, "max_hp": hp, "speed": speed, "dmg": dmg,
        "radius": radius, "color": color, "score": score, "kind": kind,
        "fire_timer": rng.randf() * 2.0, "hit_flash": 0.0, "angle": 0.0
    }

func _process(delta: float) -> void:
    time += delta
    if state == State.PLAYING:
        _update_playing(delta)
    elif state == State.SHOP:
        _update_shop(delta)
    queue_redraw()

func _update_playing(delta: float) -> void:
    var move = Vector2.ZERO
    if keys.get("W", false): move.y -= 1
    if keys.get("S", false): move.y += 1
    if keys.get("A", false): move.x -= 1
    if keys.get("D", false): move.x += 1
    if move.length() > 0:
        move = move.normalized()
    player_vel = move * 260.0
    player_pos += player_vel * delta
    var to_center = player_pos - ARENA_CENTER
    if to_center.length() > ARENA_RADIUS - 20:
        player_pos = ARENA_CENTER + to_center.normalized() * (ARENA_RADIUS - 20)
    aim_angle = (mouse_pos - player_pos).angle()
    fire_cooldown -= delta
    if mouse_down and fire_cooldown <= 0:
        _fire()
        fire_cooldown = fire_rate
    for b in bullets:
        b.pos += b.vel * delta
        b.life -= delta
    bullets = bullets.filter(func(b): return b.life > 0 and b.pos.distance_to(ARENA_CENTER) < ARENA_RADIUS + 100)
    for b in enemy_bullets:
        b.pos += b.vel * delta
        b.life -= delta
        if b.pos.distance_to(player_pos) < 18:
            _damage_player(b.dmg)
            b.life = 0
    enemy_bullets = enemy_bullets.filter(func(b): return b.life > 0)
    for e in enemies:
        var to_p = player_pos - e.pos
        var dist = to_p.length()
        if dist > 1:
            e.angle = to_p.angle()
            if dist > 60:
                e.pos += to_p.normalized() * e.speed * delta
        e.fire_timer -= delta
        if e.fire_timer <= 0 and dist < 500:
            e.fire_timer = 1.8 + rng.randf() * 1.2
            var eb = {"pos": e.pos, "vel": to_p.normalized() * 220.0, "dmg": e.dmg, "life": 3.0}
            enemy_bullets.append(eb)
        if e.hit_flash > 0:
            e.hit_flash -= delta
    for m in mines_active:
        m.timer -= delta
        for e in enemies:
            if e.hp > 0 and m.pos.distance_to(e.pos) < 50:
                _explode_mine(m)
                break
    mines_active = mines_active.filter(func(m): return m.timer > 0 and not m.exploded)
    for p in particles:
        p.pos += p.vel * delta
        p.vel *= 0.94
        p.life -= delta
    particles = particles.filter(func(p): return p.life > 0)
    for f in floaters:
        f.pos.y -= 40 * delta
        f.life -= delta
    floaters = floaters.filter(func(f): return f.life > 0)
    _check_bullet_hits()
    enemies = enemies.filter(func(e): return e.hp > 0)
    if wave_active:
        wave_spawn_timer += delta
        for item in wave_spawn_queue:
            if not item.get("spawned", false) and wave_spawn_timer >= item.delay:
                item.spawned = true
                enemies.append(_make_enemy(item.pos, item.kind))
        if enemies.size() == 0 and wave_spawn_timer > 1.0:
            wave_active = false
            wave_clear_timer = 1.5
    if not wave_active and wave_clear_timer > 0:
        wave_clear_timer -= delta
        if wave_clear_timer <= 0:
            _end_wave()
    if player_hp <= 0:
        state = State.RESULT

func _fire() -> void:
    var spread = bullet_spread
    for i in range(spread):
        var off = 0.0
        if spread > 1:
            off = (i - (spread - 1) / 2.0) * 0.12
        var ang = aim_angle + off
        var b = {"pos": player_pos + Vector2(cos(ang), sin(ang)) * 24, "vel": Vector2(cos(ang), sin(ang)) * bullet_speed, "dmg": bullet_damage, "life": 1.2}
        bullets.append(b)
    for i in range(4):
        var a = aim_angle + rng.randf_range(-0.3, 0.3)
        particles.append({"pos": player_pos + Vector2(cos(aim_angle), sin(aim_angle)) * 26, "vel": Vector2(cos(a), sin(a)) * 120, "life": 0.2, "color": Color(1, 0.9, 0.4)})

func _check_bullet_hits() -> void:
    for b in bullets:
        if b.life <= 0: continue
        for e in enemies:
            if e.hp <= 0: continue
            if b.pos.distance_to(e.pos) < e.radius + 6:
                e.hp -= b.dmg
                e.hit_flash = 0.15
                b.life = 0
                for i in range(5):
                    particles.append({"pos": b.pos, "vel": Vector2(rng.randf_range(-100, 100), rng.randf_range(-100, 100)), "life": 0.3, "color": e.color})
                if e.hp <= 0:
                    enemies_destroyed += 1
                    currency += e.score
                    floaters.append({"pos": e.pos, "text": "+" + str(e.score), "life": 0.8, "color": Color(1, 0.9, 0.3)})
                    for i in range(10):
                        particles.append({"pos": e.pos, "vel": Vector2(rng.randf_range(-200, 200), rng.randf_range(-200, 200)), "life": 0.5, "color": e.color})
                break

func _damage_player(dmg: float) -> void:
    if shield > 0:
        shield -= dmg
        if shield < 0:
            player_hp += shield
            shield = 0
    else:
        player_hp -= dmg
    for i in range(6):
        particles.append({"pos": player_pos, "vel": Vector2(rng.randf_range(-150, 150), rng.randf_range(-150, 150)), "life": 0.4, "color": Color(1, 0.3, 0.3)})

func _explode_mine(m: Dictionary) -> void:
    m.exploded = true
    for e in enemies:
        if m.pos.distance_to(e.pos) < 90:
            e.hp -= 40
            e.hit_flash = 0.2
    for i in range(20):
        particles.append({"pos": m.pos, "vel": Vector2(rng.randf_range(-300, 300), rng.randf_range(-300, 300)), "life": 0.6, "color": Color(1, 0.6, 0.2)})

func _end_wave() -> void:
    if wave >= max_waves:
        state = State.RESULT
        return
    wave += 1
    state = State.SHOP
    _open_shop()

func _open_shop() -> void:
    shop_cards = [
        {"name": "FIRE RATE", "desc": "Faster shots", "cost": 30, "icon": "rate"},
        {"name": "DAMAGE", "desc": "+6 damage", "cost": 40, "icon": "dmg"},
        {"name": "SPREAD", "desc": "+1 bullet", "cost": 60, "icon": "spread"},
        {"name": "SHIELD", "desc": "+40 shield", "cost": 35, "icon": "shield"},
        {"name": "MINES", "desc": "+2 mines", "cost": 25, "icon": "mine"},
        {"name": "AIRSTRIKE", "desc": "+1 strike", "cost": 50, "icon": "air"}
    ]
    shop_rects.clear()
    for i in range(shop_cards.size()):
        var col = i % 3
        var row = i / 3
        var r = Rect2(240 + col * 280, 220 + row * 180, 240, 150)
        shop_rects.append(r)

func _update_shop(delta: float) -> void:
    shop_hover = -1
    for i in range(shop_rects.size()):
        if shop_rects[i].has_point(mouse_pos):
            shop_hover = i

func _buy(i: int) -> void:
    if i < 0 or i >= shop_cards.size(): return
    var c = shop_cards[i]
    if currency < c.cost: return
    currency -= c.cost
    upgrades_purchased += 1
    match c.icon:
        "rate": fire_rate = max(0.08, fire_rate - 0.04)
        "dmg": bullet_damage += 6
        "spread": bullet_spread = min(5, bullet_spread + 1)
        "shield": shield += 40
        "mine": mines += 2
        "air": airstrikes += 1

func _deploy() -> void:
    state = State.PLAYING
    wave = 1
    player_hp = player_max_hp
    currency = 20
    enemies_destroyed = 0
    upgrades_purchased = 0
    fire_rate = 0.35
    bullet_damage = 12.0
    bullet_spread = 1
    shield = 0
    mines = 0
    airstrikes = 0
    enemies.clear()
    bullets.clear()
    enemy_bullets.clear()
    particles.clear()
    mines_active.clear()
    floaters.clear()
    player_pos = ARENA_CENTER
    _start_wave()

func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion:
        mouse_pos = event.position
    elif event is InputEventMouseButton:
        mouse_pos = event.position
        if event.button_index == MOUSE_BUTTON_LEFT:
            mouse_down = event.pressed
            if event.pressed:
                _handle_click(event.position)
    elif event is InputEventKey:
        var kc = event.keycode
        var name = ""
        match kc:
            KEY_W: name = "W"
            KEY_A: name = "A"
            KEY_S: name = "S"
            KEY_D: name = "D"
            KEY_SPACE: name = "SPACE"
            KEY_ESCAPE: name = "ESC"
            KEY_ENTER: name = "ENTER"
        if name != "":
            keys[name] = event.pressed
        if event.pressed:
            _handle_key(name)

func _handle_key(name: String) -> void:
    if state == State.PLAYING:
        if name == "SPACE":
            if airstrikes > 0:
                airstrikes -= 1
                for e in enemies:
                    e.hp -= 80
                    e.hit_flash = 0.3
                for i in range(40):
                    particles.append({"pos": ARENA_CENTER + Vector2(rng.randf_range(-300, 300), rng.randf_range(-300, 300)), "vel": Vector2(rng.randf_range(-100, 100), rng.randf_range(-100, 100)), "life": 0.8, "color": Color(1, 0.8, 0.2)})
        elif name == "ESC":
            state = State.TITLE
    elif state == State.SHOP:
        if name == "ENTER":
            state = State.PLAYING
            _start_wave()
    elif state == State.TITLE:
        if name == "ENTER":
            state = State.DIFFICULTY
    elif state == State.DIFFICULTY:
        if name == "1": difficulty = 0; _deploy()
        elif name == "2": difficulty = 1; _deploy()
        elif name == "3": difficulty = 2; _deploy()
    elif state == State.RESULT:
        if name == "ENTER":
            state = State.TITLE

func _handle_click(pos: Vector2) -> void:
    if state == State.TITLE:
        if title_btn.has_point(pos):
            state = State.DIFFICULTY
    elif state == State.DIFFICULTY:
        for i in range(diff_btns.size()):
            if diff_btns[i].has_point(pos):
                difficulty = i
                _deploy()
    elif state == State.SHOP:
        for i in range(shop_rects.size()):
            if shop_rects[i].has_point(pos):
                _buy(i)
        if Rect2(490, 560, 300, 70).has_point(pos):
            state = State.PLAYING
            _start_wave()
    elif state == State.RESULT:
        if result_btn.has_point(pos):
            state = State.TITLE

func _draw() -> void:
    var font = ThemeDB.fallback_font
    if state == State.TITLE:
        _draw_title(font)
    elif state == State.DIFFICULTY:
        _draw_difficulty(font)
    elif state == State.PLAYING:
        _draw_play(font)
    elif state == State.SHOP:
        _draw_shop(font)
    elif state == State.RESULT:
        _draw_result(font)

func _draw_title(font: Font) -> void:
    RenderKit.draw_title_backdrop(self, time)
    draw_texture_rect(ARENA_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false, Color(1, 1, 1, 0.4))
    draw_texture_rect(TURRET_SVG, Rect2(560, 180, 160, 160), false)
    draw_string(font, Vector2(0, 140), "WAVE COMMANDER", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, Color(0.9, 0.95, 1.0))
    draw_string(font, Vector2(0, 200), "Hold the line. Survive 20 waves.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, Color(0.6, 0.8, 1.0))
    RenderKit.draw_button(self, title_btn, title_btn.has_point(mouse_pos))
    draw_string(font, Vector2(title_btn.position.x, title_btn.position.y + 46), "DEPLOY", HORIZONTAL_ALIGNMENT_CENTER, title_btn.size.x, 32, Color(1, 1, 1))
    draw_string(font, Vector2(0, 660), "WASD move  |  Mouse aim  |  Click fire  |  SPACE airstrike", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.5, 0.7, 0.9))

func _draw_difficulty(font: Font) -> void:
    RenderKit.draw_title_backdrop(self, time)
    draw_string(font, Vector2(0, 120), "SELECT DIFFICULTY", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 56, Color(0.9, 0.95, 1.0))
    diff_btns.clear()
    for i in range(3):
        var r = Rect2(340 + i * 220, 300, 180, 120)
        diff_btns.append(r)
        RenderKit.draw_button(self, r, r.has_point(mouse_pos))
        draw_string(font, Vector2(r.position.x, r.position.y + 50), difficulty_names[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, Color(1, 1, 1))
        draw_string(font, Vector2(r.position.x, r.position.y + 90), "x" + str(difficulty_mult[i]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Color(0.7, 0.85, 1.0))
    draw_string(font, Vector2(0, 560), "Press 1, 2, or 3  |  or click a card", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, Color(0.6, 0.8, 1.0))

func _draw_play(font: Font) -> void:
    draw_texture_rect(ARENA_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
    RenderKit.draw_facility(self, time, true)
    for m in mines_active:
        draw_circle(m.pos, 14, Color(1, 0.6, 0.2))
        draw_circle(m.pos, 6, Color(1, 1, 0.4))
    for e in enemies:
        var col = e.color
        if e.hit_flash > 0:
            col = Color(1, 1, 1)
        if e.kind == "boss":
            draw_texture_rect(BOSS_SVG, Rect2(e.pos.x - 60, e.pos.y - 60, 120, 120), false, col)
        else:
            draw_texture_rect(ENEMY_SVG, Rect2(e.pos.x - e.radius, e.pos.y - e.radius, e.radius * 2, e.radius * 2), false, col)
        var hp_ratio = e.hp / e.max_hp
        if hp_ratio < 1.0:
            draw_rect(Rect2(e.pos.x - e.radius, e.pos.y - e.radius - 10, e.radius * 2, 5), Color(0.2, 0.1, 0.1))
            draw_rect(Rect2(e.pos.x - e.radius, e.pos.y - e.radius - 10, e.radius * 2 * hp_ratio, 5), Color(1, 0.3, 0.3))
    for b in bullets:
        draw_circle(b.pos, 5, Color(1, 0.95, 0.4))
        draw_circle(b.pos, 3, Color(1, 1, 1))
    for b in enemy_bullets:
        draw_circle(b.pos, 6, Color(1, 0.3, 0.3))
        draw_circle(b.pos, 3, Color(1, 0.7, 0.7))
    for p in particles:
        var a = p.life / 0.6
        draw_circle(p.pos, 4, Color(p.color.r, p.color.g, p.color.b, a))
    for f in floaters:
        draw_string(font, f.pos, f.text, HORIZONTAL_ALIGNMENT_CENTER, 60, 22, f.color)
    var turret_rect = Rect2(player_pos.x - 32, player_pos.y - 32, 64, 64)
    draw_set_transform(player_pos, aim_angle, Vector2.ONE)
    draw_texture_rect(TURRET_SVG, Rect2(-32, -32, 64, 64), false)
    draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
    if shield > 0:
        draw_arc(player_pos, 40, 0, TAU, 32, Color(0.3, 0.8, 1.0, 0.6), 4)
    _draw_hud(font)

func _draw_hud(font: Font) -> void:
    RenderKit.draw_top_bar(self)
    draw_string(font, Vector2(20, 40), "WAVE " + str(wave) + "/" + str(max_waves), HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(1, 1, 1))
    draw_string(font, Vector2(20, 72), "HP", HORIZONTAL_ALIGNMENT_LEFT, 60, 22, Color(0.8, 0.9, 1.0))
    RenderKit.draw_meter(self, Rect2(70, 52, 240, 24), player_hp / player_max_hp, player_hp < 30)
    if shield > 0:
        draw_string(font, Vector2(20, 100), "SHIELD " + str(int(shield)), HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color(0.4, 0.8, 1.0))
    draw_string(font, Vector2(VIEW_W - 320, 40), "CREDITS: " + str(currency), HORIZONTAL_ALIGNMENT_RIGHT, 300, 28, Color(1, 0.9, 0.3))
    draw_string(font, Vector2(VIEW_W - 320, 72), "KILLS: " + str(enemies_destroyed), HORIZONTAL_ALIGNMENT_RIGHT, 300, 22, Color(0.8, 0.9, 1.0))
    draw_string(font, Vector2(VIEW_W - 320, 100), "AIRSTRIKES: " + str(airstrikes) + "  [SPACE]", HORIZONTAL_ALIGNMENT_RIGHT, 300, 20, Color(1, 0.7, 0.3))
    if not wave_active and wave_clear_timer > 0:
        draw_string(font, Vector2(0, 360), "WAVE CLEARED", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 56, Color(1, 0.9, 0.3))

func _draw_shop(font: Font) -> void:
    RenderKit.draw_title_backdrop(self, time)
    draw_string(font, Vector2(0, 100), "ARMORY - WAVE " + str(wave), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, Color(0.9, 0.95, 1.0))
    draw_string(font, Vector2(0, 150), "CREDITS: " + str(currency), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(1, 0.9, 0.3))
    for i in range(shop_cards.size()):
        var r = shop_rects[i]
        var c = shop_cards[i]
        var active = shop_hover == i and currency >= c.cost
        RenderKit.draw_upgrade_card(self, r, c.icon, active)
        draw_string(font, Vector2(r.position.x, r.position.y + 40), c.name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, Color(1, 1, 1))
        draw_string(font, Vector2(r.position.x, r.position.y + 80), c.desc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, Color(0.7, 0.85, 1.0))
        var cost_col = Color(1, 0.9, 0.3) if currency >= c.cost else Color(0.6, 0.3, 0.3)
        draw_string(font, Vector2(r.position.x, r.position.y + 125), str(c.cost) + " CR", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, cost_col)
    var next_btn = Rect2(490, 560, 300, 70)
    RenderKit.draw_button(self, next_btn, next_btn.has_point(mouse_pos))
    draw_string(font, Vector2(next_btn.position.x, next_btn.position.y + 46), "NEXT WAVE", HORIZONTAL_ALIGNMENT_CENTER, next_btn.size.x, 30, Color(1, 1, 1))

func _draw_result(font: Font) -> void:
    RenderKit.draw_result_backdrop(self, time)
    var won = wave >= max_waves
    draw_string(font, Vector2(0, 140), "VICTORY" if won else "DEFEATED", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, Color(1, 0.9, 0.3) if won else Color(1, 0.4, 0.4))
    draw_string(font, Vector2(0, 240), "Waves Survived: " + str(wave), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(0.9, 0.95, 1.0))
    draw_string(font, Vector2(0, 290), "Enemies Destroyed: " + str(enemies_destroyed), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(0.9, 0.95, 1.0))
    draw_string(font, Vector2(0, 340), "Upgrades Purchased: " + str(upgrades_purchased), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(0.9, 0.95, 1.0))
    RenderKit.draw_button(self, result_btn, result_btn.has_point(mouse_pos))
    draw_string(font, Vector2(result_btn.position.x, result_btn.position.y + 46), "RETURN TO TITLE", HORIZONTAL_ALIGNMENT_CENTER, result_btn.size.x, 28, Color(1, 1, 1))