extends Control
class_name CrosshairView
## Draws a CrosshairProfile (in-game or settings preview).
##
## Valorant-style alignment using classic center-based rects:
##   right/bottom:  start = center + inner
##   left/top:      start = center - inner - length
## inner = offset + (1 if thickness odd else 0)
## thickness perpendicular start = center - floor(thickness/2)
## Outer elements draw on top of inner; center dot last.

@export var preview_mode: bool = false
@export var pixel_zoom: int = 1
@export var show_pixel_grid: bool = false
var profile: CrosshairProfile = null


func _ready() -> void:
	add_to_group("crosshair_views")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if profile == null and CrosshairManager:
		profile = CrosshairManager.profile
	queue_redraw()


func set_profile(p: CrosshairProfile) -> void:
	profile = p
	queue_redraw()


func _draw() -> void:
	if profile == null:
		if CrosshairManager:
			profile = CrosshairManager.profile
		if profile == null:
			return
	if not preview_mode and CrosshairManager and not CrosshairManager.enabled:
		return
	var zoom: int = maxi(pixel_zoom, 1)
	# Integer center pixel (top-left bias of the true midpoint).
	var center: Vector2i = Vector2i(int(floorf(size.x * 0.5)), int(floorf(size.y * 0.5)))
	if show_pixel_grid and zoom > 1:
		_draw_pixel_grid(center, zoom)
	# Inner first, then outer on top, center dot last.
	var order: Array[String] = [
		CrosshairProfile.EL_INNER_POLYGON,
		CrosshairProfile.EL_INNER_SQUARE,
		CrosshairProfile.EL_INNER_CIRCLE,
		CrosshairProfile.EL_INNER_TRI_BRACKET,
		CrosshairProfile.EL_INNER_SQUARE_BRACKET,
		CrosshairProfile.EL_INNER_BRACKET,
		CrosshairProfile.EL_INNER_LINES,
		CrosshairProfile.EL_OUTER_POLYGON,
		CrosshairProfile.EL_OUTER_SQUARE,
		CrosshairProfile.EL_OUTER_CIRCLE,
		CrosshairProfile.EL_OUTER_TRI_BRACKET,
		CrosshairProfile.EL_OUTER_SQUARE_BRACKET,
		CrosshairProfile.EL_OUTER_BRACKET,
		CrosshairProfile.EL_OUTER_LINES,
		CrosshairProfile.EL_DOT,
	]
	for key in order:
		_draw_element(center, key, zoom)


func _draw_pixel_grid(center: Vector2i, zoom: int) -> void:
	var z: int = maxi(zoom, 1)
	var logical_half: int = 20
	var origin: Vector2 = Vector2(float(center.x), float(center.y))
	var dark: Color = Color(0.12, 0.13, 0.15, 1.0)
	var light: Color = Color(0.18, 0.19, 0.22, 1.0)
	for ly in range(-logical_half, logical_half):
		for lx in range(-logical_half, logical_half):
			var cell: Color = light if ((lx + ly) % 2 == 0) else dark
			draw_rect(Rect2(
				origin.x + float(lx * z),
				origin.y + float(ly * z),
				float(z),
				float(z)
			), cell, true)
	var grid_col: Color = Color(0.05, 0.05, 0.06, 0.85)
	var total: int = logical_half * 2
	for i in range(total + 1):
		var x: float = origin.x + float((i - logical_half) * z)
		draw_line(
			Vector2(x, origin.y + float(-logical_half * z)),
			Vector2(x, origin.y + float(logical_half * z)),
			grid_col, 1.0
		)
	for i in range(total + 1):
		var y: float = origin.y + float((i - logical_half) * z)
		draw_line(
			Vector2(origin.x + float(-logical_half * z), y),
			Vector2(origin.x + float(logical_half * z), y),
			grid_col, 1.0
		)
	# 2x2 center block: pixels (-1,-1),(0,-1),(-1,0),(0,0) — absolute screen center
	var box2: Rect2 = Rect2(origin.x - float(z), origin.y - float(z), float(z) * 2.0, float(z) * 2.0)
	draw_rect(box2, Color(1.0, 1.0, 1.0, 0.08), true)
	draw_rect(box2, Color(1.0, 0.9, 0.2, 0.95), false, 2.0)
	# Guide lines through the center CORNER (origin = bottom-right corner of 2x2 / meet point for even)
	var guide: Color = Color(1.0, 0.9, 0.2, 0.95)
	var extent: float = float(logical_half * z)
	draw_line(Vector2(origin.x, origin.y - extent), Vector2(origin.x, origin.y + extent), guide, 2.0)
	draw_line(Vector2(origin.x - extent, origin.y), Vector2(origin.x + extent, origin.y), guide, 2.0)
	# Odd 1px center = TOP-LEFT of 2x2 = pixel (-1,-1), marked cyan
	draw_rect(Rect2(origin.x - float(z), origin.y - float(z), float(z), float(z)), Color(0.3, 0.85, 1.0, 0.40), true)


func _i(v: Variant, fallback: int = 0) -> int:
	if v == null:
		return fallback
	return int(round(float(v)))


## Start of the thickness span on the perpendicular axis (relative to corner 0).
## 2x2 center block = pixels {-1,0} x {-1,0}. Corner at 0 is absolute screen center.
## ODD:  1px at TOP-LEFT of 2x2 = pixel -1.  t=1 → -1; t=3 → -2; t=5 → -3
## EVEN: full block around corner 0.          t=2 → -1 (covers -1,0); t=4 → -2 (covers -2..1)
func _thick_start(thick: int) -> int:
	if thick % 2 == 1:
		return -1 - int((thick - 1) / 2)
	return -int(thick / 2)


## How far thickness extends from center toward - (for rotated strokes).
func _thick_off(thick: int) -> int:
	return -_thick_start(thick)


## Inner edge distance from corner 0 for rotated arms / brackets.
## Odd: gap sits on pixel -1, so first drawn pixel is at 0 + offset.
## Even: arms meet at corner 0.
func _inner_gap(thick: int, offset: int) -> int:
	if thick % 2 == 1:
		return offset  # drawn region starts at 0 when offset is 0 (gap at -1)
	return offset


## Logical rect → screen, scaled by zoom around center.
func _px_rect(center: Vector2i, lx: int, ly: int, lw: int, lh: int, zoom: int) -> Rect2:
	var z: int = maxi(zoom, 1)
	return Rect2(
		float(center.x + lx * z),
		float(center.y + ly * z),
		float(lw * z),
		float(lh * z)
	)


func _draw_element(center: Vector2i, key: String, zoom: int = 1) -> void:
	var e: Dictionary = profile.get_element(key)
	if not bool(e.get("enabled", false)):
		return
	var col: Color = e.get("color", Color.GREEN)
	col.a = clampf(float(e.get("opacity", 1.0)), 0.0, 1.0)
	var outline_on: bool = bool(e.get("outline_enabled", true))
	var ocol: Color = e.get("outline_color", Color.BLACK)
	ocol.a = clampf(float(e.get("outline_opacity", 1.0)), 0.0, 1.0)
	var othick: int = maxi(_i(e.get("outline_thickness", 1)), 0)
	var thick: int = maxi(_i(e.get("thickness", 2)), 1)
	var do_outline: bool = outline_on and othick > 0 and ocol.a > 0.001

	match key:
		CrosshairProfile.EL_DOT:
			var size_px: int = maxi(_i(e.get("size", 2)), 1)
			_draw_dot(center, size_px, col, do_outline, ocol, othick, zoom)

		CrosshairProfile.EL_INNER_LINES, CrosshairProfile.EL_OUTER_LINES:
			var length: int = maxi(_i(e.get("length", 4)), 0)
			var offset: int = maxi(_i(e.get("offset", e.get("gap", 2))), 0)
			var rotation_deg: float = float(e.get("rotation", 0))
			var count: int = clampi(_i(e.get("count", 4)), 1, 16)
			if length <= 0:
				return
			_draw_radial_segments(center, offset, length, thick, col, do_outline, ocol, othick, rotation_deg, count, zoom)

		CrosshairProfile.EL_INNER_CIRCLE, CrosshairProfile.EL_OUTER_CIRCLE:
			var radius2: int = maxi(_i(e.get("radius", 20)), 1)
			_draw_ring_scaled(center, radius2, thick, col, do_outline, ocol, othick, zoom)

		CrosshairProfile.EL_INNER_SQUARE, CrosshairProfile.EL_OUTER_SQUARE:
			var half: int = maxi(_i(e.get("radius", 14)), 1)
			var rot: float = deg_to_rad(float(e.get("rotation", 0)))
			var corners_only: bool = bool(e.get("corners_only", false))
			_draw_square_stroke(center, float(half), float(thick), col, rot, corners_only, zoom, do_outline, ocol, float(othick))

		CrosshairProfile.EL_INNER_POLYGON, CrosshairProfile.EL_OUTER_POLYGON:
			var radius3: int = maxi(_i(e.get("radius", 16)), 1)
			var sides: int = clampi(_i(e.get("sides", 6)), 3, 16)
			var rot2: float = deg_to_rad(float(e.get("rotation", 0)))
			_draw_polygon_stroke(center, float(radius3), sides, float(thick), col, rot2, zoom, do_outline, ocol, float(othick))

		CrosshairProfile.EL_INNER_BRACKET, CrosshairProfile.EL_OUTER_BRACKET:
			_draw_brackets(center, e, thick, col, do_outline, ocol, othick, "round", zoom)

		CrosshairProfile.EL_INNER_SQUARE_BRACKET, CrosshairProfile.EL_OUTER_SQUARE_BRACKET:
			_draw_brackets(center, e, thick, col, do_outline, ocol, othick, "square", zoom)

		CrosshairProfile.EL_INNER_TRI_BRACKET, CrosshairProfile.EL_OUTER_TRI_BRACKET:
			_draw_brackets(center, e, thick, col, do_outline, ocol, othick, "triangle", zoom)


func _draw_dot(
	center: Vector2i, size_px: int, col: Color,
	do_outline: bool, ocol: Color, othick: int, zoom: int
) -> void:
	var t0: int = _thick_start(size_px)
	var fill: Rect2 = _px_rect(center, t0, t0, size_px, size_px, zoom)
	if do_outline:
		_draw_rect_outline(fill, othick * maxi(zoom, 1), ocol)
	if col.a > 0.001:
		draw_rect(fill, col, true)


func _draw_radial_segments(
	center: Vector2i, offset: int, length: int, thick: int,
	col: Color, do_outline: bool, ocol: Color, othick: int,
	rotation_deg: float, count: int, zoom: int
) -> void:
	count = maxi(count, 1)
	var rot0: float = deg_to_rad(rotation_deg)
	for i in range(count):
		var ang: float = rot0 + TAU * float(i) / float(count)
		var dir: Vector2 = Vector2(sin(ang), -cos(ang))
		_draw_arm(center, dir, offset, length, thick, col, do_outline, ocol, othick, zoom)


func _draw_arm(
	center: Vector2i, dir: Vector2, offset: int, length: int, thick: int,
	col: Color, do_outline: bool, ocol: Color, othick: int, zoom: int
) -> void:
	var axis: Vector2 = _signed_axis(dir)
	if axis != Vector2.ZERO:
		_draw_axis_arm(center, axis, offset, length, thick, col, do_outline, ocol, othick, zoom)
		return
	var z: float = float(maxi(zoom, 1))
	var inner: int = _inner_gap(thick, offset)
	var d: Vector2 = dir.normalized()
	var c: Vector2 = _visual_center(center, thick, zoom)
	var a: Vector2 = c + d * float(inner) * z
	var b: Vector2 = c + d * float(inner + length) * z
	_stroke_segment_oriented(a, b, d, thick * maxi(zoom, 1), col, do_outline, ocol, othick * maxi(zoom, 1))


func _signed_axis(dir: Vector2) -> Vector2:
	var ax: float = absf(dir.x)
	var ay: float = absf(dir.y)
	if ax > 0.9 and ay < 0.1:
		return Vector2(1.0 if dir.x >= 0.0 else -1.0, 0.0)
	if ay > 0.9 and ax < 0.1:
		return Vector2(0.0, 1.0 if dir.y >= 0.0 else -1.0)
	return Vector2.ZERO


func _draw_axis_arm(
	center: Vector2i, axis: Vector2, offset: int, length: int, thick: int,
	col: Color, do_outline: bool, ocol: Color, othick: int, zoom: int
) -> void:
	## ========== SEPARATE ODD / EVEN LOGIC ==========
	##
	## Thickness span (perpendicular):
	##   ODD:  centered on pixel 0          e.g. t=1 → {0}, t=3 → {-1,0,1}
	##   EVEN: block starting at 0          e.g. t=2 → {0,1}, t=4 → {-1,0,1,2}
	##
	## Arm starts along the axis (offset 0):
	##   ODD:  right = +1,  left = -length     → gap at pixel 0, left includes -1
	##   EVEN: right =  0,  left = -length     → meet at 0, fill through center
	##
	## With offset > 0 both sides move out by the same amount.
	if length <= 0:
		return
	var t0: int = _thick_start(thick)
	var pos_start: int
	var neg_start: int
	if thick % 2 == 1:
		# --- ODD: 1px center at top-left of 2x2 = pixel -1 ---
		# Gap at -1: right starts at 0+offset, left ends at -1-offset (exclusive)
		# offset 0: right [0,L), left [-1-L,-1) → gap pixel -1 only, symmetric around -1
		pos_start = offset
		neg_start = -1 - offset - length
	else:
		# --- EVEN: 2x2 {-1,0}x{-1,0}, meet at corner 0 ---
		# right [offset, ...), left [-(L+offset), -offset)
		pos_start = offset
		neg_start = -(length + offset)
	var fill: Rect2
	if absf(axis.x) > 0.5:
		# Horizontal arm: thickness along Y
		var x0: int = pos_start if axis.x > 0.0 else neg_start
		fill = _px_rect(center, x0, t0, length, thick, zoom)
	else:
		# Vertical arm: thickness along X
		var y0: int = pos_start if axis.y > 0.0 else neg_start
		fill = _px_rect(center, t0, y0, thick, length, zoom)
	if do_outline:
		_draw_rect_outline(fill, othick * maxi(zoom, 1), ocol)
	if col.a > 0.001:
		draw_rect(fill, col, true)


func _draw_rect_outline(inner: Rect2, othick_px: int, ocol: Color) -> void:
	if othick_px <= 0:
		return
	var o: float = float(othick_px)
	var outer: Rect2 = inner.grow(o)
	draw_rect(Rect2(outer.position, Vector2(outer.size.x, o)), ocol, true)
	draw_rect(Rect2(Vector2(outer.position.x, outer.end.y - o), Vector2(outer.size.x, o)), ocol, true)
	draw_rect(Rect2(Vector2(outer.position.x, inner.position.y), Vector2(o, inner.size.y)), ocol, true)
	draw_rect(Rect2(Vector2(outer.end.x - o, inner.position.y), Vector2(o, inner.size.y)), ocol, true)


func _stroke_segment_oriented(
	a: Vector2, b: Vector2, dir: Vector2, thick: int,
	col: Color, do_outline: bool, ocol: Color, othick: int
) -> void:
	_stroke_segment_body(a, b, dir, thick, col, do_outline, ocol, othick, true, true)


func _stroke_segment_body(
	a: Vector2, b: Vector2, dir: Vector2, thick: int,
	col: Color, do_outline: bool, ocol: Color, othick: int,
	draw_outline_pass: bool, draw_fill_pass: bool
) -> void:
	var seg_len: float = a.distance_to(b)
	if seg_len < 0.001:
		return
	var d: Vector2 = dir.normalized()
	var perp: Vector2 = Vector2(-d.y, d.x)
	var half: float = float(thick) * 0.5
	# Outline pass: full outer width under where fill will sit.
	# Drawn first so fill covers the middle → outline only shows as a surround
	# (and stays visible alone when fill opacity is 0 = hollow outline).
	if draw_outline_pass and do_outline and othick > 0:
		var outer: float = half + float(othick)
		var o0: Vector2 = a + perp * outer
		var o1: Vector2 = b + perp * outer
		var o2: Vector2 = b - perp * outer
		var o3: Vector2 = a - perp * outer
		_draw_quad(o0, o1, o2, o3, ocol)
	# Fill pass: center strip on top of outline
	if draw_fill_pass and col.a > 0.001:
		var fi0: Vector2 = a + perp * half
		var fi1: Vector2 = b + perp * half
		var fi2: Vector2 = b - perp * half
		var fi3: Vector2 = a - perp * half
		_draw_quad(fi0, fi1, fi2, fi3, col)


func _draw_quad(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([p0, p1, p2, p3])
	var cols: PackedColorArray = PackedColorArray([col, col, col, col])
	draw_polygon(pts, cols)


func _draw_corner_pad(p: Vector2, size_px: int, col: Color) -> void:
	## Circular join so corners and round brackets stay smooth (not square/jagged).
	if size_px <= 0 or col.a <= 0.001:
		return
	var r: float = float(size_px) * 0.5
	draw_circle(p, r, col)


func _draw_brackets(
	center: Vector2i, e: Dictionary, thick: int,
	col: Color, do_outline: bool, ocol: Color, othick: int, style: String, zoom: int = 1
) -> void:
	var z: int = maxi(zoom, 1)
	var offset: int = maxi(_i(e.get("offset", e.get("gap", 8))), 0)
	var length: int = maxi(_i(e.get("length", 6)), 1)
	var arm: int = maxi(_i(e.get("bracket_arm", 4)), 1)
	var count: int = clampi(_i(e.get("count", 4)), 1, 16)
	var rot0: float = deg_to_rad(float(e.get("rotation", 0)))
	var inner_base: int = _inner_gap(thick, offset)
	var c: Vector2 = _visual_center(center, thick, zoom)
	for i in range(count):
		var ang: float = rot0 + TAU * float(i) / float(count)
		var dir: Vector2 = Vector2(sin(ang), -cos(ang))
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var inner: float = float(inner_base) * float(z)
		var outer: float = float(inner_base + arm) * float(z)
		var half_len: float = float(length) * 0.5 * float(z)
		var pts: PackedVector2Array = PackedVector2Array()
		match style:
			"triangle":
				pts.append(c + dir * inner + perp * half_len)
				pts.append(c + dir * outer)
				pts.append(c + dir * inner - perp * half_len)
			"square":
				pts.append(c + dir * inner + perp * half_len)
				pts.append(c + dir * outer + perp * half_len)
				pts.append(c + dir * outer - perp * half_len)
				pts.append(c + dir * inner - perp * half_len)
			_:
				# Round bracket: 12 segments — smooth without the old 20-seg cost.
				var segs: int = 12
				for s in range(segs + 1):
					var u: float = float(s) / float(segs)
					var theta: float = lerpf(-PI * 0.5, PI * 0.5, u)
					pts.append(
						c
						+ dir * (inner + float(arm) * float(z) * cos(theta))
						+ perp * (half_len * sin(theta))
					)
		_stroke_poly_path(pts, thick * z, col, do_outline, ocol, othick * z)


func _stroke_poly_path(
	pts: PackedVector2Array, thick: int,
	col: Color, do_outline: bool, ocol: Color, othick: int
) -> void:
	## Pass 1: outline (beneath). Pass 2: fill on top.
	## Circular corner pads keep joins smooth (rounded brackets included).
	if pts.size() < 2:
		return
	if do_outline and othick > 0:
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var d: Vector2 = (b - a).normalized()
			_stroke_segment_body(a, b, d, thick, col, true, ocol, othick, true, false)
		# Outline join radius = half of (thick + 2*othick)
		var ot: int = thick + othick * 2
		for i in range(pts.size()):
			_draw_corner_pad(pts[i], ot, ocol)
	if col.a > 0.001:
		for i in range(pts.size() - 1):
			var a2: Vector2 = pts[i]
			var b2: Vector2 = pts[i + 1]
			var d2: Vector2 = (b2 - a2).normalized()
			_stroke_segment_body(a2, b2, d2, thick, col, false, ocol, 0, false, true)
		for i in range(pts.size()):
			_draw_corner_pad(pts[i], thick, col)


func _visual_center(center: Vector2i, thick: int, zoom: int) -> Vector2:
	## Odd thickness: center of the top-left 1px (pixel -1) of the 2x2.
	## Even thickness: the corner at logical 0 (absolute screen center).
	var z: float = float(maxi(zoom, 1))
	var c: Vector2 = Vector2(float(center.x), float(center.y))
	if thick % 2 == 1:
		# Center of pixel -1: half a logical pixel up-left from corner 0
		return c - Vector2(z * 0.5, z * 0.5)
	return c


func _draw_ring_scaled(
	center: Vector2i, radius: int, thick: int, col: Color,
	do_outline: bool, ocol: Color, othick: int, zoom: int
) -> void:
	var z: float = float(maxi(zoom, 1))
	var c: Vector2 = _visual_center(center, thick, zoom)
	var r: float = float(radius) * z
	var t: float = float(thick) * z
	var ot: float = float(othick) * z
	if do_outline:
		draw_arc(c, r + t * 0.5 + ot * 0.5, 0.0, TAU, 64, ocol, ot, true)
		var inner_r: float = r - t * 0.5 - ot * 0.5
		if inner_r > 0.5:
			draw_arc(c, inner_r, 0.0, TAU, 64, ocol, ot, true)
	if col.a > 0.001:
		draw_arc(c, r, 0.0, TAU, 64, col, t, true)


func _draw_square_stroke(
	center: Vector2i, half: float, thick: float, col: Color,
	rot: float, corners_only: bool, zoom: int,
	do_outline: bool = false, ocol: Color = Color.BLACK, othick: float = 0.0
) -> void:
	var z: float = float(maxi(zoom, 1))
	var c: Vector2 = _visual_center(center, int(thick), zoom)
	var pts: PackedVector2Array = _square_points(c, half * z, rot)
	var t: int = maxi(int(thick * z), 1)
	var ot: int = maxi(int(othick * z), 0)
	if corners_only:
		var mid: float = 0.35
		for i in range(4):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % 4]
			var d: Vector2 = (b - a)
			var p1: PackedVector2Array = PackedVector2Array([a, a + d * mid])
			_stroke_poly_path(p1, t, col, do_outline, ocol, ot)
			var p2: PackedVector2Array = PackedVector2Array([b - d * mid, b])
			_stroke_poly_path(p2, t, col, do_outline, ocol, ot)
	else:
		var loop: PackedVector2Array = pts.duplicate()
		loop.append(pts[0])
		_stroke_poly_path(loop, t, col, do_outline, ocol, ot)


func _draw_square_outline(
	center: Vector2i, half: float, thick: float, othick: float, ocol: Color,
	rot: float, corners_only: bool, zoom: int
) -> void:
	# Kept for API; outline is drawn with fill via do_outline on stroke.
	_draw_square_stroke(center, half, thick, ocol, rot, corners_only, zoom, true, ocol, othick)


func _square_points(center: Vector2, half: float, rot: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var corners: Array = [
		Vector2(-half, -half),
		Vector2(half, -half),
		Vector2(half, half),
		Vector2(-half, half),
	]
	var cos_r: float = cos(rot)
	var sin_r: float = sin(rot)
	for p in corners:
		var q: Vector2 = p
		pts.append(center + Vector2(q.x * cos_r - q.y * sin_r, q.x * sin_r + q.y * cos_r))
	return pts


func _draw_polygon_stroke(
	center: Vector2i, radius: float, sides: int, thick: float, col: Color, rot: float, zoom: int,
	do_outline: bool = false, ocol: Color = Color.BLACK, othick: float = 0.0
) -> void:
	var z: float = float(maxi(zoom, 1))
	var c: Vector2 = _visual_center(center, int(thick), zoom)
	var pts: PackedVector2Array = _poly_points(c, radius * z, sides, rot)
	var t: int = maxi(int(thick * z), 1)
	var ot: int = maxi(int(othick * z), 0)
	var loop: PackedVector2Array = pts.duplicate()
	if pts.size() > 0:
		loop.append(pts[0])
	_stroke_poly_path(loop, t, col, do_outline, ocol, ot)


func _draw_polygon_outline(
	center: Vector2i, radius: float, sides: int, thick: float, othick: float,
	ocol: Color, rot: float, zoom: int
) -> void:
	_draw_polygon_stroke(center, radius, sides, thick, ocol, rot, zoom, true, ocol, othick)


func _poly_points(center: Vector2, radius: float, sides: int, rot: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(sides):
		var ang: float = rot + TAU * float(i) / float(sides) - PI * 0.5
		pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
	return pts
