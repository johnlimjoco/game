extends CompositorEffect
## Finds where one thing stands in front of another, for the last pass of the picture to draw as a
## hairline (shaders/finish.gdshader): a line drawn here could be no thinner than a big pixel. Each
## pixel of `found` says whether there is an edge on its left (1) and along its top (4), and
## whether it is itself the nearer of the two (2 and 8).

const CODE := """
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D depth_tex;
layout(r8, set = 0, binding = 1) uniform restrict writeonly image2D found;
layout(push_constant, std430) uniform Params { float near; float far; float threshold; float scale; float furthest; float a; float b; float c; } p;

float away(ivec2 at) {
	at = clamp(at, ivec2(0), textureSize(depth_tex, 0) - 1);
	float d = texelFetch(depth_tex, at, 0).r;
	return p.near * p.far / (p.near + d * (p.far - p.near));
}

// How much the depth jumps, less how much it was already changing on the nearer side.
int edge(ivec2 at, ivec2 way) {
	float here = away(at);
	float before = away(at - way);
	float close = min(here, before);
	float beyond = here < before ? away(at + way) : away(at - 2 * way);
	float jump = abs(here - before) - max(close - beyond, 0.0);
	return jump > p.threshold + close * p.scale && close < p.furthest ? (here < before ? 3 : 1) : 0;
}

void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(at, imageSize(found)))) {
		return;
	}
	int bits = (at.x > 0 ? edge(at, ivec2(1, 0)) : 0) + 4 * (at.y > 0 ? edge(at, ivec2(0, 1)) : 0);
	imageStore(found, at, vec4(float(bits) / 255.0));
}
"""

var found := Texture2DRD.new()
var near := 0.1  # The camera's. (The projection handed to an effect is changed for the graphics card and gives nonsense.)
var far := 1000.0
var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID
var _sampler: RID
var _image: RID
var _size := Vector2i.ZERO


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	RenderingServer.call_on_render_thread(_prepare)


func _prepare() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return  # Headless.
	var source := RDShaderSource.new()
	source.source_compute = CODE
	var spirv := _rd.shader_compile_spirv_from_source(source)
	if spirv.compile_error_compute != "":
		push_error(spirv.compile_error_compute)
		return
	_shader = _rd.shader_create_from_spirv(spirv)
	_pipeline = _rd.compute_pipeline_create(_shader)
	_sampler = _rd.sampler_create(RDSamplerState.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd:
		found.texture_rd_rid = RID()
		for it: RID in [_image, _sampler, _shader]:
			if it.is_valid():
				_rd.free_rid(it)


func _render_callback(_type: int, data: RenderData) -> void:
	var buffers: RenderSceneBuffersRD = data.get_render_scene_buffers()
	if not _pipeline.is_valid() or buffers == null:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	if size != _size:
		if _image.is_valid():
			found.texture_rd_rid = RID()
			_rd.free_rid(_image)
		var how := RDTextureFormat.new()
		how.width = size.x
		how.height = size.y
		how.format = RenderingDevice.DATA_FORMAT_R8_UNORM
		how.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		_image = _rd.texture_create(how, RDTextureView.new())
		found.texture_rd_rid = _image
		_size = size
	var depth := RDUniform.new()
	depth.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	depth.binding = 0
	depth.add_id(_sampler)
	depth.add_id(buffers.get_depth_layer(0))
	var out := RDUniform.new()
	out.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	out.binding = 1
	out.add_id(_image)
	var push := PackedFloat32Array([near, far, 0.35, 0.05, 45.0, 0.0, 0.0, 0.0]).to_byte_array()
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipeline)
	_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_shader, 0, [depth, out]), 0)
	_rd.compute_list_set_push_constant(list, push, push.size())
	_rd.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	_rd.compute_list_end()
