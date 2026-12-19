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
	"e9cf75"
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
