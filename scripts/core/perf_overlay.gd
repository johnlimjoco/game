extends CanvasLayer
## Development performance readout in the top-right corner. F3 toggles it.
## Updates a few times a second so the numbers are readable.

const UPDATE_EVERY := 0.25

var _label: Label
var _since := 0.0
var _worst_ms := 0.0
# Benchmark mode (--bench): average render times over a stretch of frames, print, quit.
var _bench := false
var _bench_frames := 0
var _bench_gpu := 0.0
var _bench_cpu := 0.0


func _ready() -> void:
	layer = 3  # Above the color grade and the controls hint.
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_label.position.x -= 8
	_label.position.y = 6
	_label.add_theme_font_size_override("font_size", 10)
	_label.add_theme_color_override("font_color", Color(0.85, 0.95, 0.85, 0.85))
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	add_child(_label)
	# The GPU time reading only works once measuring is switched on.
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_bench = "--bench" in OS.get_cmdline_user_args()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		visible = not visible


func _process(delta: float) -> void:
	if _bench:
		_bench_step()
	# Track the worst frame between updates: hitches matter more than averages.
	_worst_ms = maxf(_worst_ms, delta * 1000.0)
	_since += delta
	if _since < UPDATE_EVERY or not visible:
		return
	_since = 0.0
	var rid := get_viewport().get_viewport_rid()
	var cpu_ms := RenderingServer.viewport_get_measured_render_time_cpu(rid) \
		+ RenderingServer.get_frame_setup_time_cpu()
	var gpu_ms := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var p := Performance
	_label.text = "%d FPS   %.1f ms (worst %.1f)\nCPU render %.2f ms   GPU %.2f ms\nphysics %.2f ms\ndraw calls %d   objects %d   tris %dk\nVRAM %d MB   RAM %d MB   nodes %d" % [
		p.get_monitor(Performance.TIME_FPS),
		1000.0 / maxf(p.get_monitor(Performance.TIME_FPS), 1.0),
		_worst_ms,
		cpu_ms,
		gpu_ms,
		p.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		p.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		p.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		p.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0,
		p.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		p.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		p.get_monitor(Performance.OBJECT_NODE_COUNT),
	]
	_worst_ms = 0.0


func _bench_step() -> void:
	_bench_frames += 1
	if _bench_frames < 120:
		return  # Let shaders compile and the scene settle first.
	var rid := get_viewport().get_viewport_rid()
	_bench_gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	_bench_cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	if _bench_frames == 720:
		var n := 600.0
		print("BENCH gpu %.2f ms  cpu %.2f ms  draw calls %d  tris %dk  render size %s" % [
			_bench_gpu / n, _bench_cpu / n,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0,
			get_viewport().get_visible_rect().size * get_viewport().scaling_3d_scale])
		get_tree().quit()
