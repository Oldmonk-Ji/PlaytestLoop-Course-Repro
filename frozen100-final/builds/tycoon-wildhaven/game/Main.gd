extends Node2D

const FONT_SIZE = 24
const TITLE_SIZE = 64
const HUD_SIZE = 26

const COL_BG = Color("#1a1410")
const COL_PANEL = Color("#2e2418")
const COL_PANEL_LIGHT = Color("#4a3a24")
const COL_BORDER = Color("#c9a86a")
const COL_TEXT = Color("#f6e2b3")
const COL_TEXT_DIM = Color("#b8a888")
const COL_ACCENT = Color("#e8a83a")
const COL_GOOD = Color("#7fbf5a")
const COL_BAD = Color("#c96a3a")
const COL_LAKE = Color("#4f8fa8")
const COL_FOREST = Color("#3f6b3a")
const COL_CLEARING = Color("#c9a86a")

const MAP_SVG = preload("res://assets/authored/wildhaven_map.svg")
const SHACK_SVG = preload("res://assets/authored/wildhaven_shack.svg")
const ICONS_SVG = preload("res://assets/authored/wildhaven_icons.svg")
const SEASONS_SVG = preload("res://assets/authored/wildhaven_seasons.svg")

enum Screen { TITLE, PLAY, RESULT }
enum Season { SPRING, SUMMER, AUTUMN, WINTER }

const SEASON_NAMES = ["Spring", "Summer", "Autumn", "Winter"]
const SEASON_COLORS = [Color("#7fbf5a"), Color("#e8a83a"), Color("#c96a3a"), Color("#8fb8d8")]

var screen = Screen.TITLE
var season = Season.SPRING
var season_turn = 0
var cash = 40
var day = 0
var day_timer = 0.0
var day_length = 2.0

var timber = 0
var crops = 0
var fish = 0
var goods = 0

var forest_health = 100.0
var soil_health = 100.0
var lake_health = 100.0

var tools_level = 1
var market_level = 1
var storage_level = 1

var disruption = ""
var disruption_timer = 0.0
var disruption_cooldown = 8.0

var log_lines = []
var flash_text = ""
var flash_timer = 0.0
var flash_color = COL_TEXT

var buttons = []
var hover_button = -1
var rng = RandomNumberGenerator.new()
var t = 0.0
var game_over = false
var final_score = 0

var scenario = ""

func _ready():
    rng.seed = 12345
    var args = OS.get_cmdline_user_args()
    for i in range(args.size()):
        if args[i] == "--scenario" and i + 1 < args.size():
            scenario = args[i + 1]
    if scenario != "":
        _setup_scenario(scenario)
    else:
        screen = Screen.TITLE
    _build_buttons()
    queue_redraw()

func _setup_scenario(id):
    screen = Screen.PLAY
    if id == "midgame":
        cash = 180
        timber = 12
        crops = 8
        fish = 6
        goods = 4
        season = Season.SUMMER
        season_turn = 1
        tools_level = 2
        market_level = 2
        storage_level = 2
        day = 12
        _log("Loaded midgame camp.")
    elif id == "storm":
        cash = 120
        timber = 6
        crops = 4
        fish = 3
        goods = 2
        season = Season.AUTUMN
        season_turn = 2
        tools_level = 2
        market_level = 1
        storage_level = 1
        day = 20
        disruption = "Storm"
        disruption_timer = 6.0
        _log("A storm is rolling in!")
    else:
        _log("Fresh camp started.")

func _build_buttons():
    buttons = [
        {"id": "timber", "rect": Rect2(60, 520, 340, 90), "label": "Fell Timber", "key": "1"},
        {"id": "crops", "rect": Rect2(470, 520, 340, 90), "label": "Plant Crops", "key": "2"},
        {"id": "fish", "rect": Rect2(880, 520, 340, 90), "label": "Cast Line", "key": "3"},
        {"id": "sell", "rect": Rect2(60, 620, 340, 70), "label": "Sell Goods", "key": "4"},
        {"id": "upgrade", "rect": Rect2(470, 620, 340, 70), "label": "Upgrade", "key": "5"},
        {"id": "endturn", "rect": Rect2(880, 620, 340, 70), "label": "End Day", "key": "SPACE"},
    ]

func _log(msg):
    log_lines.append(msg)
    if log_lines.size() > 5:
        log_lines.pop_front()

func _flash(msg, color):
    flash_text = msg
    flash_timer = 1.6
    flash_color = color

func _process(delta):
    t += delta
    if flash_timer > 0:
        flash_timer -= delta
    if screen == Screen.PLAY and not game_over:
        day_timer += delta
        if day_timer >= day_length:
            day_timer = 0.0
            _advance_day()
        if disruption != "":
            disruption_timer -= delta
            if disruption_timer <= 0:
                _resolve_disruption()
        else:
            disruption_cooldown -= delta
            if disruption_cooldown <= 0:
                _trigger_disruption()
    queue_redraw()

func _advance_day():
    day += 1
    if day % 10 == 0:
        season_turn += 1
        if season_turn > 3:
            season_turn = 0
        season = season_turn
        _log("Season turns to " + SEASON_NAMES[season] + ".")
        _flash(SEASON_NAMES[season] + " arrives", SEASON_COLORS[season])
    if day >= 40:
        _end_game()

func _trigger_disruption():
    var roll = rng.randi_range(0, 2)
    if roll == 0:
        disruption = "Storm"
        _log("Storm clouds gather...")
    elif roll == 1:
        disruption = "Raid"
        _log("Animals raid the stores!")
    else:
        disruption = "Frost"
        _log("A frost creeps in.")
    disruption_timer = 5.0
    disruption_cooldown = 14.0

func _resolve_disruption():
    if disruption == "Storm":
        var loss = mini(timber, 4)
        timber -= loss
        _flash("Storm! Lost " + str(loss) + " timber", COL_BAD)
    elif disruption == "Raid":
        var loss = mini(crops, 4)
        crops -= loss
        _flash("Raid! Lost " + str(loss) + " crops", COL_BAD)
    elif disruption == "Frost":
        lake_health = maxf(0.0, lake_health - 10.0)
        _flash("Frost! Lake chilled", COL_BAD)
    disruption = ""

func _end_game():
    game_over = true
    final_score = cash + timber * 3 + crops * 3 + fish * 3 + goods * 5
    screen = Screen.RESULT

func _input(event):
    if event is InputEventKey and event.pressed and not event.echo:
        var kc = event.keycode
        if screen == Screen.TITLE:
            if kc == KEY_ENTER or kc == KEY_SPACE:
                _start_game()
        elif screen == Screen.PLAY:
            if kc == KEY_1:
                _do_action("timber")
            elif kc == KEY_2:
                _do_action("crops")
            elif kc == KEY_3:
                _do_action("fish")
            elif kc == KEY_4:
                _do_action("sell")
            elif kc == KEY_5:
                _do_action("upgrade")
            elif kc == KEY_SPACE:
                _do_action("endturn")
        elif screen == Screen.RESULT:
            if kc == KEY_ENTER or kc == KEY_SPACE:
                _restart()
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _handle_click(event.position)
    elif event is InputEventMouseMotion:
        _update_hover(event.position)

func _update_hover(pos):
    hover_button = -1
    if screen == Screen.PLAY:
        for i in range(buttons.size()):
            if buttons[i].rect.has_point(pos):
                hover_button = i
                break

func _handle_click(pos):
    if screen == Screen.TITLE:
        if Rect2(490, 440, 300, 80).has_point(pos):
            _start_game()
    elif screen == Screen.PLAY:
        for b in buttons:
            if b.rect.has_point(pos):
                _do_action(b.id)
                return
    elif screen == Screen.RESULT:
        if Rect2(490, 560, 300, 80).has_point(pos):
            _restart()

func _start_game():
    screen = Screen.PLAY
    _log("Camp founded at Wildhaven.")

func _restart():
    screen = Screen.TITLE
    season = Season.SPRING
    season_turn = 0
    cash = 40
    day = 0
    day_timer = 0.0
    timber = 0
    crops = 0
    fish = 0
    goods = 0
    forest_health = 100.0
    soil_health = 100.0
    lake_health = 100.0
    tools_level = 1
    market_level = 1
    storage_level = 1
    disruption = ""
    disruption_timer = 0.0
    disruption_cooldown = 8.0
    log_lines = []
    flash_text = ""
    flash_timer = 0.0
    game_over = false
    final_score = 0

func _do_action(id):
    if game_over:
        return
    if id == "timber":
        var amt = tools_level
        if season == Season.WINTER:
            amt = maxi(1, amt - 1)
        timber += amt
        forest_health = maxf(0.0, forest_health - 3.0)
        _flash("+" + str(amt) + " timber", COL_GOOD)
    elif id == "crops":
        var amt = tools_level
        if season == Season.WINTER:
            amt = 0
            _flash("Too cold to plant", COL_BAD)
        elif season == Season.AUTUMN:
            amt = maxi(1, amt - 1)
        if amt > 0:
            crops += amt
            soil_health = maxf(0.0, soil_health - 3.0)
            _flash("+" + str(amt) + " crops", COL_GOOD)
    elif id == "fish":
        var amt = tools_level
        if season == Season.WINTER:
            amt = 0
            _flash("Lake is frozen", COL_BAD)
        elif season == Season.SPRING:
            amt = maxi(1, amt - 1)
        if amt > 0:
            fish += amt
            lake_health = maxf(0.0, lake_health - 3.0)
            _flash("+" + str(amt) + " fish", COL_GOOD)
    elif id == "sell":
        var total = 0
        var mult = 1.0 + (market_level - 1) * 0.25
        if season == Season.SUMMER:
            mult += 0.2
        total += int(timber * 2 * mult)
        total += int(crops * 3 * mult)
        total += int(fish * 4 * mult)
        total += int(goods * 6 * mult)
        if total > 0:
            cash += total
            timber = 0
            crops = 0
            fish = 0
            goods = 0
            _flash("+" + str(total) + " cash", COL_ACCENT)
        else:
            _flash("Nothing to sell", COL_TEXT_DIM)
    elif id == "upgrade":
        var cost = 60 + (tools_level + market_level + storage_level) * 20
        if cash >= cost:
            cash -= cost
            if tools_level <= market_level and tools_level <= storage_level:
                tools_level += 1
                _flash("Tools upgraded!", COL_ACCENT)
            elif market_level <= storage_level:
                market_level += 1
                _flash("Market upgraded!", COL_ACCENT)
            else:
                storage_level += 1
                _flash("Storage upgraded!", COL_ACCENT)
        else:
            _flash("Need " + str(cost) + " cash", COL_BAD)
    elif id == "endturn":
        day_timer = 0.0
        _advance_day()
        if forest_health < 30:
            _log("Forest is thinning...")
        if soil_health < 30:
            _log("Soil is exhausted...")
        if lake_health < 30:
            _log("Lake is overfished...")

func _draw():
    var font = ThemeDB.fallback_font
    if screen == Screen.TITLE:
        _draw_title(font)
    elif screen == Screen.PLAY:
        _draw_play(font)
    elif screen == Screen.RESULT:
        _draw_result(font)

func _draw_title(font):
    draw_texture_rect(MAP_SVG, Rect2(0, 0, 1280, 720), false)
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.08, 0.05, 0.55))
    draw_rect(Rect2(340, 120, 600, 200), COL_PANEL)
    draw_rect(Rect2(340, 120, 600, 200), COL_BORDER, false, 4)
    draw_string(font, Vector2(640, 200), "WILDHAVEN", HORIZONTAL_ALIGNMENT_CENTER, 600, TITLE_SIZE, COL_TEXT)
    draw_string(font, Vector2(640, 260), "Lakeside Ledger", HORIZONTAL_ALIGNMENT_CENTER, 600, 32, COL_ACCENT)
    draw_string(font, Vector2(640, 300), "A frontier tycoon", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, COL_TEXT_DIM)
    var btn = Rect2(490, 440, 300, 80)
    draw_rect(btn, COL_PANEL_LIGHT)
    draw_rect(btn, COL_BORDER, false, 4)
    draw_string(font, Vector2(640, 490), "Begin Camp", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, COL_TEXT)
    draw_texture_rect(SEASONS_SVG, Rect2(400, 560, 480, 120), false)
    draw_string(font, Vector2(640, 700), "Press ENTER or click to start", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, COL_TEXT_DIM)

func _draw_play(font):
    draw_texture_rect(MAP_SVG, Rect2(0, 0, 1280, 720), false)
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.08, 0.05, 0.35))
    draw_texture_rect(SHACK_SVG, Rect2(340, 380, 220, 200), false)
    draw_texture_rect(ICONS_SVG, Rect2(60, 60, 360, 120), false)
    _draw_hud(font)
    _draw_buttons(font)
    _draw_log(font)
    if flash_timer > 0:
        draw_rect(Rect2(440, 300, 400, 60), COL_PANEL)
        draw_rect(Rect2(440, 300, 400, 60), flash_color, false, 3)
        draw_string(font, Vector2(640, 340), flash_text, HORIZONTAL_ALIGNMENT_CENTER, 400, 28, flash_color)
    if disruption != "":
        draw_rect(Rect2(440, 200, 400, 60), COL_BAD)
        draw_rect(Rect2(440, 200, 400, 60), COL_TEXT, false, 3)
        draw_string(font, Vector2(640, 240), disruption + " incoming!", HORIZONTAL_ALIGNMENT_CENTER, 400, 28, COL_TEXT)

func _draw_hud(font):
    draw_rect(Rect2(0, 0, 1280, 50), COL_PANEL)
    draw_rect(Rect2(0, 50, 1280, 4), COL_BORDER)
    draw_string(font, Vector2(20, 34), "Cash: $" + str(cash), HORIZONTAL_ALIGNMENT_LEFT, 200, HUD_SIZE, COL_ACCENT)
    draw_string(font, Vector2(240, 34), "Day " + str(day) + "/40", HORIZONTAL_ALIGNMENT_LEFT, 160, HUD_SIZE, COL_TEXT)
    draw_string(font, Vector2(420, 34), SEASON_NAMES[season], HORIZONTAL_ALIGNMENT_LEFT, 160, HUD_SIZE, SEASON_COLORS[season])
    draw_string(font, Vector2(600, 34), "Timber:" + str(timber), HORIZONTAL_ALIGNMENT_LEFT, 140, HUD_SIZE, COL_TEXT)
    draw_string(font, Vector2(740, 34), "Crops:" + str(crops), HORIZONTAL_ALIGNMENT_LEFT, 140, HUD_SIZE, COL_TEXT)
    draw_string(font, Vector2(880, 34), "Fish:" + str(fish), HORIZONTAL_ALIGNMENT_LEFT, 140, HUD_SIZE, COL_TEXT)
    draw_string(font, Vector2(1020, 34), "Goods:" + str(goods), HORIZONTAL_ALIGNMENT_LEFT, 140, HUD_SIZE, COL_TEXT)
    draw_rect(Rect2(20, 70, 200, 20), COL_PANEL)
    draw_rect(Rect2(20, 70, 200 * forest_health / 100.0, 20), COL_FOREST)
    draw_string(font, Vector2(230, 88), "Forest", HORIZONTAL_ALIGNMENT_LEFT, 100, 20, COL_TEXT_DIM)
    draw_rect(Rect2(20, 100, 200, 20), COL_PANEL)
    draw_rect(Rect2(20, 100, 200 * soil_health / 100.0, 20), COL_CLEARING)
    draw_string(font, Vector2(230, 118), "Soil", HORIZONTAL_ALIGNMENT_LEFT, 100, 20, COL_TEXT_DIM)
    draw_rect(Rect2(20, 130, 200, 20), COL_PANEL)
    draw_rect(Rect2(20, 130, 200 * lake_health / 100.0, 20), COL_LAKE)
    draw_string(font, Vector2(230, 148), "Lake", HORIZONTAL_ALIGNMENT_LEFT, 100, 20, COL_TEXT_DIM)

func _draw_buttons(font):
    for i in range(buttons.size()):
        var b = buttons[i]
        var active = hover_button == i
        var col = COL_PANEL_LIGHT if active else COL_PANEL
        draw_rect(b.rect, col)
        draw_rect(b.rect, COL_BORDER, false, 3)
        draw_string(font, Vector2(b.rect.position.x + b.rect.size.x / 2, b.rect.position.y + b.rect.size.y / 2 + 10), b.label, HORIZONTAL_ALIGNMENT_CENTER, b.rect.size.x, 26, COL_TEXT)
        draw_string(font, Vector2(b.rect.position.x + 10, b.rect.position.y + 24), "[" + b.key + "]", HORIZONTAL_ALIGNMENT_LEFT, 60, 18, COL_TEXT_DIM)

func _draw_log(font):
    draw_rect(Rect2(900, 60, 360, 200), COL_PANEL)
    draw_rect(Rect2(900, 60, 360, 200), COL_BORDER, false, 3)
    draw_string(font, Vector2(920, 90), "Camp Log", HORIZONTAL_ALIGNMENT_LEFT, 320, 22, COL_ACCENT)
    for i in range(log_lines.size()):
        draw_string(font, Vector2(920, 120 + i * 28), log_lines[i], HORIZONTAL_ALIGNMENT_LEFT, 320, 18, COL_TEXT_DIM)

func _draw_result(font):
    draw_texture_rect(MAP_SVG, Rect2(0, 0, 1280, 720), false)
    draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.08, 0.05, 0.7))
    draw_rect(Rect2(340, 120, 600, 400), COL_PANEL)
    draw_rect(Rect2(340, 120, 600, 400), COL_BORDER, false, 4)
    draw_string(font, Vector2(640, 200), "Season's End", HORIZONTAL_ALIGNMENT_CENTER, 600, 48, COL_ACCENT)
    draw_string(font, Vector2(640, 280), "Final Score: " + str(final_score), HORIZONTAL_ALIGNMENT_CENTER, 600, 36, COL_TEXT)
    draw_string(font, Vector2(640, 340), "Cash: $" + str(cash), HORIZONTAL_ALIGNMENT_CENTER, 600, 26, COL_TEXT_DIM)
    draw_string(font, Vector2(640, 380), "Days survived: " + str(day), HORIZONTAL_ALIGNMENT_CENTER, 600, 26, COL_TEXT_DIM)
    draw_string(font, Vector2(640, 420), "Tools Lv" + str(tools_level) + "  Market Lv" + str(market_level) + "  Storage Lv" + str(storage_level), HORIZONTAL_ALIGNMENT_CENTER, 600, 22, COL_TEXT_DIM)
    var btn = Rect2(490, 560, 300, 80)
    draw_rect(btn, COL_PANEL_LIGHT)
    draw_rect(btn, COL_BORDER, false, 4)
    draw_string(font, Vector2(640, 610), "New Camp", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, COL_TEXT)
    draw_texture_rect(SEASONS_SVG, Rect2(400, 660, 480, 60), false)