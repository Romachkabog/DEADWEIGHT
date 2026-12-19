extends Control

const Rack = preload("res://scripts/ModuleRack.gd")
const COLORS := [
	"587488",
	"5fe5ad",
	"86c9f6",
	"c19efb",
	"5fe5ad",
	"ffb348",
	"f8856e",
	"8cbcff",
	"66ddd6",
	"e9cf75",
	"63e3e6",
	"83bdf9",
	"f4ad67",
	"67e6c2",
	"88bafb",
	"ffae71",
	"6ceabf",
	"8fbaf8",
	"ffb86b",
	"6ef1c2",
	"8bbdfa",
	"ffab70",
	"66e4c2",
	"9ebff4",
	"ffac6e",
	"ffca65",
	"7bd6ff"
]
const CORE := Color("#101f2b")
var id := 0


func display(module: int) -> void:
	id = module
	queue_redraw()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func stroke(points: Array) -> void:
	draw_polyline(PackedVector2Array(points), Color(COLORS[id]).lightened(.35), 2.6, true)


func _draw() -> void:
	var color := Color(COLORS[id])
	var scale_factor := minf(size.x, size.y) / 56.
	draw_set_transform(size * .5, 0, Vector2.ONE * scale_factor)
	var teeth := PackedVector2Array()
	for i in 10:
		for j in 4:
			var radius := 26. if j in [1, 2] else 21.
			teeth.append(Vector2.UP.rotated(TAU * (i + [-.27, -.17, .17, .27][j]) / 10.) * radius)
	draw_colored_polygon(teeth, color.darkened(.13))
	teeth.append(teeth[0])
	draw_polyline(teeth, color, 1.1, true)
	draw_circle(Vector2.ZERO, 18, CORE, true, -1., true)
	draw_arc(Vector2.ZERO, 15.8, 0, TAU, 56, color.darkened(.34), 1.2, true)
	match id:
		Rack.EMPTY, Rack.PATCH:
			var w := 2. if id == Rack.EMPTY else 5.
			draw_line(Vector2(-9, 0), Vector2(9, 0), color, w)
			draw_line(Vector2(0, -9), Vector2(0, 9), color, w)
		Rack.PLATE:
			stroke(
				[
					Vector2(0, -10),
					Vector2(8, -7),
					Vector2(7, 3),
					Vector2(0, 10),
					Vector2(-7, 3),
					Vector2(-8, -7),
					Vector2(0, -10)
				]
			)
			stroke([Vector2(0, -6), Vector2(0, 5)])
		Rack.MEMORY:
			for i in 3:
				var y := -8 + 6 * i
				draw_rect(Rect2(-8, y, 16, 4), color)
				draw_rect(Rect2(3, y + 1, 3, 2), CORE)
		Rack.ECO:
			for i in 3:
				draw_arc(Vector2(0, -6).rotated(i * TAU / 3), 4., 0, TAU, 20, color, 3., true)
			draw_circle(Vector2.ZERO, 2., color)
		Rack.PUSH:
			for x in [-8, 0]:
				stroke([Vector2(x, -8), Vector2(x + 8, 0), Vector2(x, 8)])
		Rack.DAMPER:
			stroke(
				[
					Vector2(0, -11),
					Vector2(0, -8),
					Vector2(-7, -5),
					Vector2(7, -2),
					Vector2(-7, 2),
					Vector2(7, 5),
					Vector2(0, 8),
					Vector2(0, 11)
				]
			)
		Rack.STANCE:
			stroke([Vector2(-10, 7), Vector2(0, -9), Vector2(10, 7), Vector2(-10, 7)])
			draw_circle(Vector2(0, 2), 2., color)
		Rack.SPRING:
			draw_colored_polygon(
				PackedVector2Array(
					[
						Vector2(5, -12),
						Vector2(-8, 2),
						Vector2(-1, 2),
						Vector2(-4, 12),
						Vector2(8, -3),
						Vector2(2, -3)
					]
				),
				color
			)
		Rack.FUSE:
			stroke(
				[
					Vector2(-11, 0),
					Vector2(-5, 0),
					Vector2(-2, -7),
					Vector2(2, 7),
					Vector2(5, 0),
					Vector2(11, 0)
				]
			)
		Rack.COOLER:
			for i in 3:
				var v := Vector2.UP.rotated(i * PI / 3.)
				draw_line(-v * 11., v * 11., color, 2.4, true)
				for signum in [-1, 1]:
					draw_circle(v * 10. * signum, 2., color)
		Rack.READ:
			stroke(
				[Vector2(-11, 0), Vector2(0, -7), Vector2(11, 0), Vector2(0, 7), Vector2(-11, 0)]
			)
			draw_circle(Vector2.ZERO, 3.5, color)
		Rack.LINER:
			draw_arc(Vector2(0, 2), 10., PI, TAU, 20, color, 3., true)
			for y in [3, 8]:
				draw_line(Vector2(-8, y), Vector2(8, y), color, 2.6)
		Rack.CABLE:
			for i in 3:
				var v := Vector2(5 * i - 9, 8)
				stroke([v, v + Vector2(8, -16)])
		Rack.PARRY:
			for x in [-7, -1, 5]:
				stroke([Vector2(x, 9), Vector2(x + 3, -9)])
			stroke([Vector2(-10, 0), Vector2(10, 0)])
		Rack.BREAKER:
			stroke([Vector2(-9, -7), Vector2(-2, 0), Vector2(-9, 7)])
			stroke([Vector2(5, -11), Vector2(1, -2), Vector2(8, 2), Vector2(2, 10)])
		Rack.FLOW:
			for n in 2:
				draw_arc(Vector2.ZERO, 9., PI * n + .18, PI * n + 2.65, 16, color, 2.8, true)
				var v := Vector2(-8, 4) * (1 if n == 0 else -1)
				stroke([v + Vector2(1, 5).rotated(PI * n), v, v + Vector2(5, .5).rotated(PI * n)])
		Rack.PULSE:
			stroke(
				[
					Vector2(-12, 0),
					Vector2(-6, 0),
					Vector2(-2, -9),
					Vector2(2, 9),
					Vector2(6, 0),
					Vector2(12, 0)
				]
			)
		Rack.DRILL:
			stroke([Vector2(-10, 0), Vector2(9, -7), Vector2(9, 7), Vector2(-10, 0)])
			stroke([Vector2(0, -3), Vector2(4, 5)])
		Rack.QUICK:
			stroke([Vector2(4, 10), Vector2(4, -2), Vector2(-8, -2)])
			stroke([Vector2(-2, -9), Vector2(-9, -2), Vector2(-2, 5)])
		Rack.COIL:
			for y in [-6, 1, 8]:
				stroke([Vector2(-7, y + 2), Vector2(0, y - 3), Vector2(7, y + 2)])
		Rack.PISTON:
			draw_rect(Rect2(-9, -10, 18, 7), color)
			draw_rect(Rect2(-3, -3, 6, 10), color)
			stroke([Vector2(-7, 8), Vector2(7, 8)])
		Rack.GLIDE:
			for i in 3:
				stroke([Vector2(-10 + i * 2, 6 * i - 6), Vector2(6 + i * 2, 6 * i - 6)])
		Rack.PIVOT:
			draw_arc(Vector2.ZERO, 9., -.45, 4.1, 24, color, 3., true)
			stroke([Vector2(-11, -6), Vector2(-4, -8), Vector2(-5, -1)])
			draw_circle(Vector2.ZERO, 3., color)
		Rack.ANCHOR:
			draw_arc(Vector2(0, -7), 3., 0, TAU, 20, color, 2., true)
			stroke([Vector2(0, -4), Vector2(0, 10)])
			stroke([Vector2(-10, 0), Vector2(-7, 6), Vector2(0, 10), Vector2(7, 6), Vector2(10, 0)])
		Rack.RESERVE:
			for x in [-10, 2]:
				draw_rect(Rect2(x, -7, 8, 16), color, false, 2.)
				draw_rect(Rect2(x + 2, -10, 4, 3), color)
			stroke([Vector2(-6, -4), Vector2(-6, 6)])
			stroke([Vector2(6, 1), Vector2(6, 6)])
		Rack.TURBO:
			draw_arc(Vector2(0, 3), 10., PI - .4, TAU + .4, 30, color, 2.8, true)
			stroke([Vector2(-2, 5), Vector2(6, -6)])
			draw_circle(Vector2(-2, 5), 3., color)
