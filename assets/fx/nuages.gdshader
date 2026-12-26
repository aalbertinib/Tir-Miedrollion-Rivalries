shader_type canvas_item;
// Title screen (MapOnTable), drawn on the tilted map. Ground: the map, glints on its water, the
// shadow of the clouds. Aloft: the same clouds, above the figures. t stops with « Animations ».

uniform bool aloft = false;
uniform bool bake = false;      // phone: draws the clouds once into `field`, small; the two layers read it
uniform bool use_field = false;
uniform sampler2D field : filter_linear, repeat_disable;
uniform float t = 0.0;
uniform vec4 lit : source_color = vec4(1.0);
uniform vec4 shade : source_color = vec4(0.5, 0.55, 0.62, 1.0);
uniform float thick = 0.62;     // opacity of the heart of a cloud
uniform float dark = 0.36;      // strength of the shadows
uniform float grown = 0.0;      // how far the mesh goes past the map, in map widths
uniform vec2 clear_x = vec2(0.3, 0.5);   // no cloud left of x, all of it right of y (screen)

const float RATIO = 0.7;        // map height / width, near enough for a cloud
const float FIELD_MIN = -0.15;  // map point at the corner of `field`
const float FIELD_SIZE = 1.3;   // its width, in map widths
const vec2 SUN = vec2(0.045, 0.035);     // from a cloud to its shadow

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = r * p * 2.03;
		a *= 0.5;
	}
	return v;
}

// Cloud over point p of the map, 0..1; the shape changes slowly as it drifts.
float cloud(vec2 p) {
	vec2 q = p * vec2(1.0, RATIO) * 4.2 + vec2(-t * 0.035, t * 0.008);
	return smoothstep(0.52, 0.78, fbm(q + 0.35 * fbm(q * 1.7 + t * 0.02)));
}

float cloud_at(vec2 p) {
	if (use_field) {
		return texture(field, (p - FIELD_MIN) / FIELD_SIZE).r;
	}
	return cloud(p);
}

void fragment() {
	if (bake) {
		COLOR = vec4(vec3(cloud(FIELD_MIN + UV * FIELD_SIZE)), 1.0);
	} else if (aloft) {
		if (SCREEN_UV.x <= clear_x.x) {
			discard;   // alpha is 0 there: skip the clouds
		}
		vec2 p = (UV - 0.5) * (1.0 + grown * 2.0) + 0.5;
		float d = cloud_at(p);
		if (d <= 0.0) {
			COLOR = vec4(0.0);   // clear sky: no colour to work out
		} else {
		float relief = clamp(0.75 + (d - cloud_at(p - SUN * 0.5)) * 0.9, 0.0, 1.0);
		vec2 rim = smoothstep(vec2(0.0), vec2(0.16), UV) * smoothstep(vec2(0.0), vec2(0.16), 1.0 - UV);
		COLOR = vec4(mix(shade.rgb, lit.rgb, relief), d * thick * rim.x * rim.y * smoothstep(clear_x.x, clear_x.y, SCREEN_UV.x));
		}
	} else {
		vec4 c = COLOR;
		float water = smoothstep(0.08, 0.15, c.b - c.r);
		vec2 w = UV * vec2(45.0, 110.0);
		float glint = noise(w + vec2(t * 0.5, 0.0)) * noise(w * 1.3 - vec2(t * 0.4, t * 0.15));
		c.rgb += water * smoothstep(0.35, 0.8, glint) * 0.16;
		c.rgb *= 1.0 - dark * cloud_at(UV - SUN);
		COLOR = c;
	}
}
