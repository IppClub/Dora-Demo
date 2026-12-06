$input v_color0, v_texcoord0

#include <bgfx_shader.sh>

SAMPLER2D(s_texColor, 0);
// Source pixel size, HDR storage flag.
uniform vec4 u_filter;

vec3 sanitizeHdr(vec3 c)
{
	return vec3(
		(c.r >= 0.0 && c.r <= 64.0) ? c.r : (c.r > 64.0 ? 64.0 : 0.0),
		(c.g >= 0.0 && c.g <= 64.0) ? c.g : (c.g > 64.0 ? 64.0 : 0.0),
		(c.b >= 0.0 && c.b <= 64.0) ? c.b : (c.b > 64.0 ? 64.0 : 0.0)
	);
}

vec3 bright(vec2 uv)
{
	vec2 inset = u_filter.xy * 0.5;
	vec3 c = sanitizeHdr(texture2D(s_texColor, clamp(uv, inset, vec2_splat(1.0) - inset)).rgb);
	if (u_filter.z < 0.5) c *= c;
	c = min(c, vec3_splat(6.0));
	float threshold = mix(0.50, 1.10, u_filter.z);
	float knee = mix(0.16, 0.38, u_filter.z);
	float peak = max(c.r, max(c.g, c.b));
	float soft = clamp(peak - threshold + knee, 0.0, 2.0 * knee);
	float energy = max(peak - threshold, soft * soft / (4.0 * knee));
	return c * (energy / max(peak, 0.001));
}

void main()
{
	vec2 uv = v_texcoord0;
	vec2 d = u_filter.xy * 1.15;
	vec3 c = (bright(uv + d) + bright(uv - d)
		+ bright(uv + vec2(d.x, -d.y)) + bright(uv + vec2(-d.x, d.y))) * 0.205;
	vec2 streak = vec2(2.55 * u_filter.x, 0.0);
	c += (bright(uv + streak) + bright(uv - streak)) * 0.09;
	if (u_filter.z < 0.5) c = sqrt(max(c, vec3_splat(0.0)));
	gl_FragColor = vec4(c, 1.0) * v_color0;
}
