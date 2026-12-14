$input v_color0, v_texcoord0

#include <bgfx_shader.sh>

SAMPLER2D(s_texColor, 0);
SAMPLER2D(s_lampSpill, 1);
SAMPLER2D(s_sceneMirror, 2);
uniform vec4 u_eye;
uniform vec4 u_wetTime;
uniform vec4 u_craft;
uniform vec4 u_mirrorEye;
uniform vec4 u_mirrorRight;
uniform vec4 u_mirrorUp;
uniform vec4 u_mirrorForward;
uniform vec4 u_mirrorPlane;
uniform vec4 u_mirrorTexel;

// Same centreline, deck extent and fixture positions as the Ember Run facility generator.
#define TRACK_START -120.0
#define TRACK_END 2220.0
#define TRACK_WIDTH 30.8
#define RAIL_X 15.54
#define RAIL_Y 0.43
#define LAMP_GAP 8.0

float stationUv(float station)
{
	return (station - TRACK_START) / (TRACK_END - TRACK_START);
}

vec4 route(float station)
{
	float turn = station / 215.0;
	float bend = station / 121.0;
	float rise = 1.0 / (1.0 + exp(clamp((1180.0 - station) / 58.0, -32.0, 32.0)));
	return vec4(
		70.0 * (1.0 - cos(turn)) + 30.0 * sin(bend),
		1.8 * sin(station / 123.0) + 9.0 * rise,
		(70.0 / 215.0) * sin(turn) + (30.0 / 121.0) * cos(bend),
		(1.8 / 123.0) * cos(station / 123.0) + (9.0 / 58.0) * rise * (1.0 - rise));
}

vec3 deckPoint(float station, float offset, vec4 frame)
{
	float scale = inversesqrt(1.0 + frame.z * frame.z);
	return vec3(frame.x + offset * scale, frame.y, -station + offset * frame.z * scale);
}

vec3 linearColor(vec3 rgb)
{
	return mix(rgb / 12.92, pow((rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), rgb));
}

vec3 displayColor(vec3 rgb)
{
	return mix(rgb * 12.92, 1.055 * pow(rgb, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), rgb));
}

vec3 fixture(float station, float side, vec3 surface, vec3 normal, vec3 across, vec3 along,
	vec3 tangentView, float elevation, vec2 spread)
{
	if (station < TRACK_START || station >= TRACK_END)
	{
		return vec3(0.0);
	}
	vec3 lamp = deckPoint(station, side * RAIL_X, route(station)) + vec3(0.0, RAIL_Y, 0.0);
	vec3 lampVector = lamp - surface;
	float lampHeight = dot(lampVector, normal);
	// A point reflects the fixture when their vectors agree after mirroring about the deck normal.
	vec3 error = lampVector - normal * lampHeight + tangentView * (lampHeight / elevation);
	vec2 delta = vec2(dot(error, across), dot(error, along)) / spread;
	float energy = exp(-dot(delta, delta));
	// Read the light's colour from the same atlas as the fixed illumination.
	float railUv = 0.5 + side * (RAIL_X - 1.0) / TRACK_WIDTH;
	vec3 color = linearColor(texture2D(s_lampSpill, vec2(railUv, stationUv(station))).rgb);
	return color * energy * smoothstep(0.02, 0.28, lampHeight);
}

vec3 scenery(vec3 surface, float standing, float coverage, float fresnel, float distanceToEye, vec2 ripple)
{
	vec3 ray = surface - u_mirrorEye.xyz;
	float depth = dot(ray, u_mirrorForward.xyz);
	if (coverage <= 0.0 || u_mirrorEye.w < 0.5 || depth < 0.35 || distanceToEye > u_mirrorForward.w)
	{
		return vec3(0.0);
	}
	vec2 uv = vec2(0.5 + u_mirrorRight.w * dot(ray, u_mirrorRight.xyz) / depth,
		0.5 - u_mirrorUp.w * dot(ray, u_mirrorUp.xyz) / depth);
	uv += ripple * vec2(0.0027, 0.0020);
	vec2 space = min(uv, vec2(1.0) - uv);
	float crop = smoothstep(0.005, 0.05, min(space.x, space.y));
	float departure = abs(dot(surface, u_mirrorPlane.xyz) - u_mirrorPlane.w);
	float agreement = 1.0 - smoothstep(0.18, 1.6, departure);
	float reach = 1.0 - smoothstep(82.0, u_mirrorForward.w, distanceToEye);
	float weight = coverage * (0.43 + 0.71 * fresnel) * crop * agreement * reach;
	if (weight < 0.002)
	{
		return vec3(0.0);
	}
	// The smooth pool centre retains the scene. The rougher margin and distant
	// road broaden the same sample footprint before the reflection fades out.
	float blur = mix(4.6, 1.15, smoothstep(0.10, 0.90, standing));
	vec2 texel = u_mirrorTexel.xy * blur * (1.0 + distanceToEye / 115.0);
	vec3 reflected = linearColor(texture2D(s_sceneMirror, uv).rgb) * 0.45;
	reflected += (linearColor(texture2D(s_sceneMirror, uv + texel).rgb)
		+ linearColor(texture2D(s_sceneMirror, uv - texel).rgb)
		+ linearColor(texture2D(s_sceneMirror, uv + vec2(texel.x, -texel.y)).rgb)
		+ linearColor(texture2D(s_sceneMirror, uv + vec2(-texel.x, texel.y)).rgb)) * 0.1375;
	return weight * reflected;
}

float hash12(vec2 p)
{
	vec3 q = fract(vec3(p.x, p.y, p.x) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec2 rainRings(vec2 track, float scale, float rate)
{
	vec2 cell = floor(track * scale);
	float seed = hash12(cell);
	vec2 origin = vec2(0.35, 0.35) + 0.3 * vec2(seed, hash12(cell + 17.0));
	vec2 delta = fract(track * scale) - origin;
	float radius = length(delta);
	float phase = fract(u_wetTime.x * rate + seed * 13.0);
	float front = radius - (0.028 + 0.29 * phase);
	float envelope = smoothstep(0.0, 0.13, phase) * (1.0 - smoothstep(0.54, 1.0, phase));
	float ring = sin(front * 104.0) * (1.0 - smoothstep(0.008, 0.043, abs(front)));
	return delta * (ring * envelope / max(0.017, radius));
}

vec3 kestrelLight(float station, float offset, vec3 tangentView, vec3 across, vec3 along,
	float elevation, float fresnel, float wetness)
{
	float longitudinal = station - u_craft.x;
	if (abs(offset - u_craft.y) > 5.5 || longitudinal < -24.0 || longitudinal > 44.0 || wetness < 0.001)
		return vec3_splat(0.0);
	float height = max(0.20, u_craft.z - 0.12);
	vec2 reflectedPoint = vec2(offset, longitudinal) - vec2(dot(tangentView, across), dot(tangentView, along))
		* min(0.50, height / elevation);
	float dx = reflectedPoint.x - u_craft.y;
	float jetWidth = mix(0.24, 0.46, fresnel);
	float nozzle = (abs(dx) - 1.42) / jetWidth;
	float tail = reflectedPoint.y + 2.6;
	float profile = tail / mix(1.9 + 1.5 * u_wetTime.z, 4.7 + 3.9 * u_wetTime.z, fresnel);
	float jets = exp(-nozzle * nozzle - profile * profile) * (1.0 - smoothstep(-0.6, 1.8, tail));
	float beamWidth = 1.0 + max(0.0, longitudinal) * 0.086;
	float beamX = (abs(offset - u_craft.y) - 0.75) / beamWidth;
	// Headlights still bounce outdoors (including calm mode), strongest in the hall.
	float hall = smoothstep(587.0, 632.0, u_craft.x) * (1.0 - smoothstep(1158.0, 1202.0, u_craft.x));
	float beams = exp(-2.4 * beamX * beamX) * smoothstep(4.0, 13.0, longitudinal)
		* (1.0 - smoothstep(20.0, 43.0, longitudinal)) * (0.055 + 0.58 * hall);
	return wetness * u_craft.w * (vec3(0.034, 0.49, 0.94) * jets * (0.17 + 0.61 * fresnel)
		+ vec3(0.80, 0.69, 0.48) * beams);
}

void main()
{
	vec2 uv = v_texcoord0;
	float station = mix(TRACK_START, TRACK_END, uv.y);
	float span = abs(station + u_eye.z);
	vec3 spill = linearColor(texture2D(s_lampSpill, uv).rgb);
	if (span > 105.0)
	{
		// Average one lamp interval where the individual pools approach subpixel height.
		vec2 stepUv = vec2(0.0, 0.25 * LAMP_GAP / (TRACK_END - TRACK_START));
		vec3 meanSpill = (spill + linearColor(texture2D(s_lampSpill, uv - stepUv).rgb)
			+ linearColor(texture2D(s_lampSpill, uv + stepUv).rgb)
			+ linearColor(texture2D(s_lampSpill, uv + 2.0 * stepUv).rgb)) * 0.25;
		spill = mix(spill, meanSpill, smoothstep(105.0, 215.0, span));
	}
	vec3 wetMap = texture2D(s_texColor, uv).rgb;
	// Macro G stores the material roughness directly. Only Macro B standing
	// water can admit the scene mirror. Thin film leaves a soft rail sheen.
	float roughness = wetMap.g;
	float standing = wetMap.b;
	float pool = smoothstep(0.055, 0.76, standing);
	float film = 1.0 - smoothstep(0.47, 0.62, roughness);
	float offset = (uv.x - 0.5) * TRACK_WIDTH;
	float filmAtRail = 1.0 - smoothstep(1.8, 4.0, RAIL_X - abs(offset));
	float railCoverage = mix(0.17 * film * filmAtRail, 1.0, pool) * u_eye.w;
	float mirrorCoverage = standing * smoothstep(0.025, 0.24, standing) * u_eye.w;
	float craftCoverage = (0.18 * film + 0.78 * pool) * u_eye.w
		* (step(-24.0, station - u_craft.x) * (1.0 - step(44.0, station - u_craft.x)))
		* (1.0 - step(5.5, abs(offset - u_craft.y))) * step(0.001, u_craft.w);
	if (max(max(railCoverage, mirrorCoverage), craftCoverage) < 0.002 || span > 640.0)
	{
		gl_FragColor = vec4(displayColor(spill), 1.0);
		return;
	}

	vec4 frame = route(station);
	vec3 across = normalize(vec3(1.0, 0.0, frame.z));
	vec3 along = normalize(vec3(frame.z, frame.w, -1.0));
	vec3 normal = cross(across, along);
	vec3 surface = deckPoint(station, offset, frame);
	vec3 viewRay = u_eye.xyz - surface;
	float elevation = dot(viewRay, normal);
	if (elevation < 0.18)
	{
		gl_FragColor = vec4(displayColor(spill), 1.0);
		return;
	}

	float distanceToEye = length(viewRay);
	float fresnel = pow(1.0 - clamp(elevation / distanceToEye, 0.0, 1.0), 3.0);
	vec2 ripple = vec2_splat(0.0);
	if (standing > 0.08 && u_wetTime.y > 0.01 && distanceToEye < 145.0)
	{
		vec2 track = vec2(offset, station);
		ripple = (rainRings(track, 2.75, 1.58) + 0.61 * rainRings(track + vec2(7.7, 11.3), 4.15, 2.07))
			* u_wetTime.y * smoothstep(0.08, 0.52, standing) * (1.0 - smoothstep(48.0, 145.0, distanceToEye));
	}
	vec3 tangentView = viewRay - normal * elevation;
	float distanceFilter = smoothstep(24.0, 250.0, distanceToEye);
	float roughSpread = smoothstep(0.22, 0.60, roughness);
	vec3 reflected = vec3_splat(0.0);
	if (railCoverage > 0.002)
	{
		vec3 disturbed = surface + across * ripple.x * 0.21 + along * ripple.y * 0.44;
		vec3 rayAtRailHeight = surface - tangentView * (RAIL_Y / elevation) + normal * RAIL_Y;
		float side = uv.x < 0.5 ? -1.0 : 1.0;
		float guess = side * RAIL_X * across.z - rayAtRailHeight.z;
		float first = floor((guess - TRACK_START) / LAMP_GAP) * LAMP_GAP + TRACK_START;
		// Broaden the highlight as it minifies, avoiding thin repeating bands.
		vec2 spread = mix(vec2(0.28, 1.25), vec2(0.63, 3.05), roughSpread)
			+ vec2(0.56, 3.00) * distanceFilter;
		reflected = fixture(first - LAMP_GAP, side, disturbed, normal, across, along, tangentView, elevation, spread)
			+ fixture(first, side, disturbed, normal, across, along, tangentView, elevation, spread)
			+ fixture(first + LAMP_GAP, side, disturbed, normal, across, along, tangentView, elevation, spread)
			+ fixture(first + 2.0 * LAMP_GAP, side, disturbed, normal, across, along, tangentView, elevation, spread);
	}
	float strength = 7.5 * railCoverage * (0.25 + 0.75 * fresnel)
		* (1.0 - 0.74 * distanceFilter) * (1.0 - smoothstep(320.0, 610.0, distanceToEye));
	float grain = hash12(floor(vec2(offset * 29.0, station * 9.0))) - 0.5;
	float sparkle = grain * roughSpread * (1.0 - pool) * (1.0 - smoothstep(18.0, 80.0, distanceToEye));
	vec3 craft = kestrelLight(station, offset, tangentView, across, along, elevation, fresnel, craftCoverage);
	vec3 color = spill * (1.0 + 0.20 * sparkle) + reflected * strength * (1.0 + 0.32 * sparkle)
		+ scenery(surface, standing, mirrorCoverage, fresnel, distanceToEye, ripple) + craft;
	gl_FragColor = vec4(displayColor(clamp(color, 0.0, 1.0)), 1.0);
}
