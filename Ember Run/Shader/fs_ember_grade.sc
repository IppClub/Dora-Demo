$input v_color0, v_texcoord0

#include <bgfx_shader.sh>

SAMPLER2D(s_texColor, 0);
SAMPLER2D(s_bloomTight, 1);
SAMPLER2D(s_bloomWide, 2);

uniform vec4 u_frame; // scene pixel size, HDR flag, AA strength
uniform vec4 u_levels; // tight and wide availability
uniform vec4 u_look; // exposure, bloom, vignette, warm/cool balance
uniform vec4 u_fx; // boost blur, reserved, reserved, damage

vec3 sanitizeHdr(vec3 c)
{
	return vec3(
		(c.r >= 0.0 && c.r <= 64.0) ? c.r : (c.r > 64.0 ? 64.0 : 0.0),
		(c.g >= 0.0 && c.g <= 64.0) ? c.g : (c.g > 64.0 ? 64.0 : 0.0),
		(c.b >= 0.0 && c.b <= 64.0) ? c.b : (c.b > 64.0 ? 64.0 : 0.0)
	);
}

vec3 decodeScene(vec3 c)
{
	c = sanitizeHdr(c);
	if (u_frame.z < 0.5) c *= c;
	return c;
}

vec3 scene(vec2 uv)
{
	vec2 inset = 0.5 * u_frame.xy;
	return decodeScene(texture2D(s_texColor, clamp(uv, inset, vec2_splat(1.0) - inset)).rgb);
}

float luminance(vec3 c)
{
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

vec3 aaScene(vec2 uv, vec3 center)
{
	vec2 x = vec2(u_frame.x, 0.0);
	vec2 y = vec2(0.0, u_frame.y);
	vec3 left = scene(uv - x);
	vec3 right = scene(uv + x);
	vec3 top = scene(uv - y);
	vec3 bottom = scene(uv + y);
	float l = luminance(left);
	float r = luminance(right);
	float t = luminance(top);
	float b = luminance(bottom);
	float mid = luminance(center);
	float nbrMaxL = max(max(l, r), max(t, b));
	vec3 nbrMax = max(max(left, right), max(top, bottom));
	float fireflyThreshold = nbrMaxL * 1.35 + 0.15;
	if (mid > fireflyThreshold)
	{
		float suppress = smoothstep(fireflyThreshold, nbrMaxL * 2.2 + 0.35, mid);
		center = mix(center, min(center, nbrMax * 1.25), suppress);
		mid = luminance(center);
	}
	float sx = abs(l - mid) + abs(r - mid);
	float sy = abs(t - mid) + abs(b - mid);
	float hi = max(mid, nbrMaxL);
	float lo = min(mid, min(min(l, r), min(t, b)));
	// Normalize HDR contrast without tonemapping any neighboring taps.
	float edge = smoothstep(0.04, 0.23, (hi - lo) / (0.20 + hi));
	vec3 across = mix(left + right, top + bottom, sy / max(0.001, sx + sy));
	// Reuse the AA taps. Bound the boost to the local range to avoid halos.
	vec3 minNeighbor = min(center, min(min(left, right), min(top, bottom)));
	vec3 maxNeighbor = max(center, nbrMax);
	vec3 average = (left + right + top + bottom) * 0.25;
	float calm = 1.0 - smoothstep(0.02, 0.12, (hi - lo) / (0.18 + hi));
	vec3 sharpened = clamp(center + (center - average) * (0.07 * calm * (1.0 - edge)), minNeighbor, maxNeighbor);
	return mix(sharpened, across * 0.5, u_frame.w * edge);
}

vec3 display(vec3 c)
{
	c = max(vec3_splat(0.0), c);
	if (u_frame.z > 0.5)
	{
		// ACES fit with a small peak-preserving shoulder for saturated LEDs.
		vec3 fit = (c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14);
		float k = max(c.r, max(c.g, c.b));
		float peak = (k * (2.51 * k + 0.03)) / (k * (2.43 * k + 0.59) + 0.14);
		c = clamp(mix(fit, c * (peak / max(k, 0.001)), 0.22 * smoothstep(0.7, 2.4, k)), 0.0, 1.0);
		return mix(12.92 * c, 1.055 * pow(c, vec3_splat(1.0 / 2.4)) - 0.055,
			step(vec3_splat(0.0031308), c));
	}
	c /= 1.0 + max(c - 0.81, vec3_splat(0.0)) * 0.48;
	return sqrt(clamp(c, 0.0, 1.0));
}

void main()
{
	vec2 uv = v_texcoord0;
	vec2 radial = uv - vec2_splat(0.5);
	float radius = length(radial * vec2(1.0, 0.83));
	vec3 raw = scene(uv);
	vec3 color = raw;
	float motion = smoothstep(0.30, 0.58, radius) * u_fx.x;
	if (motion > 0.025)
	{
		// Three extra taps only at the periphery during boost. Keep the ship and aim clear.
		vec2 shift = radial * (0.026 * motion);
		color = raw * 0.55 + scene(uv + shift * 0.33) * 0.22
			+ scene(uv + shift * 0.66) * 0.14 + scene(uv + shift) * 0.09;
	}
	else if (u_frame.w > 0.01) color = aaScene(uv, raw);

	vec3 bloom = vec3_splat(0.0);
	if (u_levels.x > 0.5) bloom += decodeScene(texture2D(s_bloomTight, uv).rgb) * 0.76;
	if (u_levels.y > 0.5) bloom += decodeScene(texture2D(s_bloomWide, uv).rgb) * 0.36;
	color = (color + u_look.y * bloom) * u_look.x;
	float warm = u_look.w;
	float level = luminance(color);
	vec3 shadows = mix(vec3(0.84, 0.96, 1.09), vec3(0.95, 0.98, 1.02), warm);
	vec3 highlights = mix(vec3(0.995, 1.01, 1.047), vec3(1.115, 1.022, 0.885), warm);
	color *= mix(shadows * 0.87, highlights, smoothstep(0.035, 0.72, level));
	vec3 outputColor = display(color);
	outputColor *= 1.0 - u_look.z * smoothstep(0.23, 0.65, radius);
	outputColor += vec3(0.24, 0.032, -0.018) * smoothstep(0.26, 0.62, radius) * u_fx.w;
	gl_FragColor = vec4(clamp(outputColor, 0.0, 1.0), 1.0) * v_color0;
}
