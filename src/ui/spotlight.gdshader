shader_type canvas_item;

// Darkens everything but a lit hole (see Spotlight.gd): a box of half size `half_size`
// round `centre` with its corners rounded by `radius`, or a circle of `radius` when the box
// is empty. Sizes are in the rect's pixels; the edge is stepped on a grid of `pixel` so it
// matches the chunky art.
uniform vec2 rect_size = vec2(1.0);
uniform vec2 centre = vec2(0.0);
uniform vec2 half_size = vec2(0.0);
uniform float radius = 40.0;
uniform float pixel = 5.0;
uniform vec4 shade : source_color = vec4(0.0, 0.0, 0.0, 0.75);

void fragment() {
	vec2 at = floor(UV * rect_size / pixel) * pixel + pixel * 0.5;
	vec2 outside = max(abs(at - centre) - half_size, vec2(0.0));
	COLOR = length(outside) > radius ? shade : vec4(0.0);
}
