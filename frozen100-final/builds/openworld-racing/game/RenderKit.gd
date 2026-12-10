extends RefCounted

# Authored-vector render kit. Pure drawing: no file, network, reflection or state.

static func nine(node: CanvasItem, texture: Texture2D, source: Rect2, target: Rect2, margin: float) -> void:
    if target.size.x <= 1.0 or target.size.y <= 1.0:
        return
    var outer = min(margin, min(target.size.x, target.size.y) * 0.45)
    var sx = source.size.x
    var sy = source.size.y
    var cols = [0.0, margin, sx - margin, sx]
    var rows = [0.0, margin, sy - margin, sy]
    var dcols = [0.0, outer, target.size.x - outer, target.size.x]
    var drows = [0.0, outer, target.size.y - outer, target.size.y]
    for i in range(3):
        for j in range(3):
            var sw = cols[i + 1] - cols[i]
            var sh = rows[j + 1] - rows[j]
            if sw <= 0.0 or sh <= 0.0:
                continue
            var src = Rect2(source.position + Vector2(cols[i], rows[j]), Vector2(sw, sh))
            var dst = Rect2(target.position + Vector2(dcols[i], drows[j]),
                            Vector2(dcols[i + 1] - dcols[i], drows[j + 1] - drows[j]))
            node.draw_texture_rect_region(texture, dst, src)


static func region(node: CanvasItem, texture: Texture2D, source: Rect2, target: Rect2,
                   tint: Color = Color.WHITE) -> void:
    node.draw_texture_rect_region(texture, target, source, tint)


static func shadow_ellipse(node: CanvasItem, center: Vector2, radius: Vector2, alpha: float = 0.28) -> void:
    node.draw_set_transform(center, 0.0, Vector2(1.0, radius.y / max(radius.x, 1.0)))
    node.draw_circle(Vector2.ZERO, radius.x, Color(0.02, 0.08, 0.1, alpha))
    node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func fluid_color(code: String) -> Color:
    if code == "R":
        return Color("#ef5d45")
    if code == "B":
        return Color("#4f9df0")
    return Color("#efc75e")
const TEX_MAP = preload("res://assets/authored/rt_harbor_map.svg")
const TEX_PROPS = preload("res://assets/authored/rt_harbor_props.svg")
const TEX_UI = preload("res://assets/authored/rt_harbor_ui.svg")

const R_BOAT = Rect2(0, 0, 128, 128)
const R_CRATE = Rect2(128, 0, 128, 128)
const R_GUEST = Rect2(256, 0, 128, 128)
const R_BUOY = Rect2(384, 0, 128, 128)
const R_PANEL = Rect2(0, 0, 256, 128)
const R_BUTTON = Rect2(0, 128, 256, 64)
const R_METER = Rect2(0, 192, 256, 32)
const R_BADGE = Rect2(256, 128, 128, 128)


static func draw_map(node: CanvasItem, t: float) -> void:
    node.draw_texture_rect(TEX_MAP, Rect2(0, 0, 1280, 720), false)
    for i in range(9):
        var x = fmod(t * 26.0 + i * 173.0, 1520.0) - 120.0
        var y = 118.0 + float(i) * 71.0
        node.draw_line(Vector2(x, y), Vector2(x + 52.0, y), Color(1, 1, 1, 0.10), 2.0)
        node.draw_circle(Vector2(x + 58.0, y), 2.0, Color(1, 1, 1, 0.14))
    for i in range(3):
        var gx = fmod(t * 11.0 + i * 360.0, 1500.0) - 100.0
        var gy = 96.0 + float(i) * 42.0
        node.draw_line(Vector2(gx, gy), Vector2(gx + 10.0, gy - 5.0), Color(1, 1, 1, 0.4), 2.0)
        node.draw_line(Vector2(gx + 10.0, gy - 5.0), Vector2(gx + 20.0, gy), Color(1, 1, 1, 0.4), 2.0)


static func draw_boat(node: CanvasItem, pos: Vector2, angle: float, t: float) -> void:
    var bob = pos + Vector2(0.0, sin(t * 2.4) * 1.4)
    shadow_ellipse(node, pos + Vector2(2.0, 8.0), Vector2(34.0, 16.0), 0.3)
    node.draw_set_transform(bob, angle, Vector2.ONE)
    region(node, TEX_PROPS, R_BOAT, Rect2(-64, -64, 128, 128))
    node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    var back = pos - Vector2(cos(angle), sin(angle)) * 38.0
    for i in range(3):
        var wake = back - Vector2(cos(angle), sin(angle)) * float(i * 12)
        node.draw_arc(wake, 18.0 + float(i) * 9.0, 0.2, 2.94, 16,
                      Color(0.9, 0.98, 1.0, 0.22 - float(i) * 0.05), 2.0)


static func draw_crate(node: CanvasItem, pos: Vector2, t: float) -> void:
    var lift = sin(t * 3.0 + pos.x * 0.02) * 1.5
    shadow_ellipse(node, pos + Vector2(0, 18), Vector2(20.0, 7.0), 0.3)
    region(node, TEX_PROPS, R_CRATE, Rect2(pos.x - 24.0, pos.y - 26.0 + lift, 48.0, 48.0))


static func draw_customer(node: CanvasItem, pos: Vector2, carried: bool, t: float) -> void:
    var lift = sin(t * 2.2 + pos.x * 0.03) * 2.0
    shadow_ellipse(node, pos + Vector2(0, 34), Vector2(24.0, 8.0), 0.32)
    region(node, TEX_PROPS, R_GUEST, Rect2(pos.x - 38.0, pos.y - 62.0 + lift, 76.0, 76.0))
    if carried:
        node.draw_arc(pos + Vector2(0, 2), 40.0 + sin(t * 4.0) * 2.0, 0.0, TAU, 32,
                      Color(0.55, 0.95, 0.6, 0.65), 3.0)
    else:
        node.draw_circle(pos + Vector2(0, -64), 5.0, Color(1.0, 0.88, 0.35, 0.9))


static func draw_buoy(node: CanvasItem, pos: Vector2, t: float) -> void:
    var bob = pos + Vector2(0, sin(t * 2.8 + pos.x) * 2.0)
    shadow_ellipse(node, pos + Vector2(0, 16), Vector2(16.0, 6.0), 0.24)
    region(node, TEX_PROPS, R_BUOY, Rect2(bob.x - 22.0, bob.y - 34.0, 44.0, 44.0))


static func draw_top_bar(node: CanvasItem) -> void:
    nine(node, TEX_UI, R_PANEL, Rect2(0, 0, 1280, 76), 24.0)
    node.draw_rect(Rect2(0, 70, 1280, 5), Color(0.92, 0.71, 0.30, 0.9))
    node.draw_line(Vector2(0, 78), Vector2(1280, 78), Color(0.02, 0.08, 0.1, 0.65), 2.0)


static func draw_panel(node: CanvasItem, rect: Rect2) -> void:
    nine(node, TEX_UI, R_PANEL, rect, 24.0)


static func draw_button(node: CanvasItem, rect: Rect2, active: bool = true) -> void:
    var tint = Color.WHITE if active else Color(0.65, 0.7, 0.72, 0.85)
    nine(node, TEX_UI, R_BUTTON, rect, 20.0)
    if not active:
        node.draw_rect(rect, Color(0.05, 0.12, 0.15, 0.35))


static func draw_meter(node: CanvasItem, rect: Rect2, ratio: float, danger: bool) -> void:
    nine(node, TEX_UI, R_METER, rect, 10.0)
    var inner = Rect2(rect.position + Vector2(8, 8), Vector2(max(0.0, rect.size.x - 16.0) * clamp(ratio, 0.0, 1.0),
                                                         rect.size.y - 16.0))
    var fill = Color(0.62, 0.16, 0.14) if danger else Color(0.34, 0.78, 0.52)
    node.draw_rect(inner, fill)
    node.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 4.0)), Color(1, 1, 1, 0.35))
    for i in range(1, 5):
        var x = rect.position.x + rect.size.x * float(i) / 5.0
        node.draw_line(Vector2(x, rect.position.y + 6), Vector2(x, rect.position.y + rect.size.y - 6),
                       Color(0, 0, 0, 0.28), 2.0)


static func draw_title(node: CanvasItem, t: float) -> void:
    draw_map(node, t)
    node.draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.09, 0.13, 0.48))
    draw_panel(node, Rect2(250, 96, 780, 210))
    draw_panel(node, Rect2(370, 556, 540, 80))
    draw_boat(node, Vector2(640, 400), -0.08, t)
    draw_buoy(node, Vector2(842, 468), t)


static func draw_result_backdrop(node: CanvasItem, t: float) -> void:
    draw_map(node, t)
    node.draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.08, 0.12, 0.62))
    draw_panel(node, Rect2(220, 100, 840, 520))


static func draw_upgrade_card(node: CanvasItem, rect: Rect2, icon: String, active: bool) -> void:
    draw_panel(node, rect)
    if active:
        node.draw_rect(rect, Color(0.98, 0.78, 0.32, 0.12))
        node.draw_rect(rect, Color(0.98, 0.78, 0.32, 0.85), false, 3.0)
    var source = R_BOAT
    if icon == "crate":
        source = R_CRATE
    elif icon == "buoy":
        source = R_BUOY
    region(node, TEX_PROPS, source, Rect2(rect.position.x + rect.size.x * 0.5 - 42.0,
                                         rect.position.y + 24.0, 84.0, 84.0))


static func draw_badge(node: CanvasItem, center: Vector2, size: float, kind: String = "star") -> void:
    region(node, TEX_UI, R_BADGE, Rect2(center.x - size * 0.5, center.y - size * 0.5, size, size))
    if kind == "rating":
        node.draw_arc(center, size * 0.56, 0.0, TAU, 48, Color(0.99, 0.86, 0.45, 0.8), 3.0)


