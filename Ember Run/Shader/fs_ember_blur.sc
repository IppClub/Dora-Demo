$input v_color0, v_texcoord0

#include <bgfx_shader.sh>

SAMPLER2D(s_texColor, 0);
uniform vec4 u_filter;

vec3 tap(vec2 uv)
{
	vec2 inset = u_filter.xy * 0.5;
	vec3 c = texture2D(s_texColor, clamp(uv, inset, vec2_splat(1.0) - inset)).rgb;
	if (u_filter.z < 0.5) c *= c;
	return c;
}

void main()
{
	vec2 uv = v_texcoord0;
	// Five taps, stretched horizontally. The quarter-res input is bilinear.
	vec2 x = vec2(2.8 * u_filter.x, 0.0);
	vec2 y = vec2(0.0, 1.25 * u_filter.y);
	vec3 c = 0.30 * tap(uv) + 0.23 * (tap(uv + x) + tap(uv - x))
		+ 0.12 * (tap(uv + y) + tap(uv - y));
	if (u_filter.z < 0.5) c = sqrt(max(c, vec3_splat(0.0)));
	gl_FragColor = vec4(c, 1.0) * v_color0;
}
