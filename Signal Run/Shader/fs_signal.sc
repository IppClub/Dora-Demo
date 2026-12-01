$input v_color0, v_texcoord0
#include <bgfx_shader.sh>
SAMPLER2D(s_texColor, 0);
uniform vec4 u_signal;
uniform vec4 u_crop;
// Projection of the physical solar center in upper-left-origin texture coordinates.
uniform vec4 u_solar;

uniform vec4 u_cameraEye; // world XYZ, heading
uniform vec4 u_cameraLens; // pitch, roll, solar azimuth and elevation (radians)

const float solarRadius = 0.0898845;
const float tanHalfFov = 0.4452287;

float lightness(vec3 color) {
	return dot(color,vec3(0.2126,0.7152,0.0722));
}

vec3 viewRay(vec2 uv) {
	float sh=sin(u_cameraEye.w), ch=cos(u_cameraEye.w);
	float sp=sin(u_cameraLens.x), cp=cos(u_cameraLens.x);
	float sr=sin(u_cameraLens.y), cr=cos(u_cameraLens.y);
	vec2 film=(uv-0.5)*vec2(3.5555556,-2.0)*tanHalfFov;
	vec2 lens=vec2(cr*film.x+sr*film.y,cr*film.y-sr*film.x);
	float forward=cp-sp*lens.y;
	return normalize(vec3(ch*lens.x+sh*forward,sp+cp*lens.y,ch*forward-sh*lens.x));
}

vec3 solarDirection() {
	float ca=cos(u_cameraLens.w);
	return vec3(sin(u_cameraLens.z)*ca,sin(u_cameraLens.w),cos(u_cameraLens.z)*ca);
}

// The color attachment's alpha identifies the geometry actually visible here.
// Only the outer edge of a filtered triangle falls between two material IDs.
float isMaterial(float alpha,float id) {
	return 1.0-smoothstep(0.040,0.096,abs(alpha-id/255.0));
}
float materialAt(vec2 p) {
	return texture2D(s_texColor,clamp(u_crop.xy+p*u_crop.zw,u_crop.xy,u_crop.xy+u_crop.zw)).a;
}
vec3 exposeLight(vec3 base,vec3 radiance) {
	return base+(1.0-clamp(base,0.0,1.0))*(1.0-exp2(-radiance));
}

vec3 printGrade(vec3 base) {
	float lum=lightness(base);
	float cool=smoothstep(0.025,0.155,min(base.g-base.r,base.b-base.r));
	float shade=1.0-smoothstep(0.23,0.66,lum);
	float warm=smoothstep(0.06,0.30,base.r-base.b);
	vec3 col=(mix(vec3(lum),base,0.96)-0.42)*(1.055+0.042*shade)+0.42;
	col+=shade*mix(vec3(0.032,-0.007,0.039),vec3(-0.010,0.009,0.051),cool);
	return col+warm*vec3(0.055,0.004,-0.039)*(1.0-0.48*smoothstep(0.73,0.99,lum));
}

// Aerosol forward phase, normalized to unity along the incident direction.
float forwardPhase(float chord2,float anisotropy) {
	float k=1.0-anisotropy;
	float inv=k*k/(k*k+anisotropy*chord2);
	return inv*sqrt(inv);
}

// Uniformly illuminated area elements are integrated along two crossing sets
// of chords through the apparent solar disc. Refine only clipped intervals.
// As stone crosses a chord its *covered length* changes continuously; there
// is no global exposure switch when a fixed point falls behind a tower.
float emitsAt(vec2 pos) {
	vec2 outside=max(-pos,pos-1.0);
	if(max(outside.x,outside.y)>0.0) return 0.0;
	return step(0.5,isMaterial(materialAt(pos),80.0));
}
float litInterval(vec2 startUV,vec2 endUV,float startLit,float endLit,vec2 p,vec2 filmScale) {
	float begin=0.0,finish=1.0;
	if(startLit!=endLit) {
		float low=0.0,high=1.0;
		for(int j=0;j<3;j++){
			float middle=(low+high)*0.5;
			if(emitsAt(mix(startUV,endUV,middle))==startLit) low=middle;
			else high=middle;
		}
		float crossing=(low+high)*0.5;
		if(startLit>0.5) finish=crossing;
		else begin=crossing;
	} else if(startLit<0.5) {
		return 0.0;
	}
	vec2 center=mix(startUV,endUV,(begin+finish)*0.5);
	vec2 offset=(center-p)*filmScale;
	float den=1.0+dot(offset,offset)*176.0;
	return (finish-begin)/(den*sqrt(den));
}
float solarChord(vec2 sunUV,vec2 discUV,vec2 tangent,float offset,float halfSpan,vec2 p,vec2 filmScale) {
	vec2 center=sunUV+vec2(-tangent.y,tangent.x)*discUV*offset;
	vec2 reach=tangent*discUV*halfSpan;
	float coverage=0.0;
	vec2 a=center-reach;
	float litA=emitsAt(a);
	for(int cell=1;cell<=3;cell++){
		vec2 b=center+reach*(float(cell)*0.666667-1.0);
		float litB=emitsAt(b);
		coverage+=litInterval(a,b,litA,litB,p,filmScale);
		a=b;litA=litB;
	}
	return coverage*halfSpan;
}
float solarIrradiance(vec2 p,vec2 sunUV,vec2 discUV,float incidence) {
	vec2 scale=vec2(1.583036,0.890457)*incidence;
	float sum=0.0;
	for(int strip=0;strip<8;strip++){
		float fraction=float(strip)*0.25;
		float height=fract(fraction)*2.0-0.75;
		float radius=sqrt(1.0-height*height);
		vec2 tangent=strip<4?vec2(0.909,0.416):vec2(-0.454,0.891);
		sum+=solarChord(sunUV,discUV,tangent,height,radius,p,scale);
	}
	return sum/19.556;
}

// A short-range lens point spread at an actual emitting edge. This admits
// local light around an eclipsing contour without projecting its shape into
// the sky. The wide lobe below is integrated over the complete visible disc.
float edgeSpill(vec2 p,vec2 discUV) {
	vec2 s=discUV*0.13;
	float emission=isMaterial(materialAt(p+vec2(0.00,0.55)*s),80.0);
	emission+=isMaterial(materialAt(p+vec2(0.48,-0.24)*s),80.0);
	emission+=isMaterial(materialAt(p+vec2(-0.48,-0.24)*s),80.0);
	emission+=0.46*isMaterial(materialAt(p+vec2(-0.81,0.41)*s),80.0);
	emission+=0.46*isMaterial(materialAt(p+vec2(0.07,-0.95)*s),80.0);
	emission+=0.46*isMaterial(materialAt(p+vec2(0.80,0.51)*s),80.0);
	return emission/4.38;
}

vec3 sunset(vec3 col,vec2 p,vec3 sight,vec3 sun,float alpha) {
	float chord2=max(2.0*(1.0-dot(sight,sun)),0.0);
	float sky=isMaterial(alpha,32.0), disc=isMaterial(alpha,80.0);
	float incidence=clamp(dot(viewRay(vec2(0.5)),sun),0.35,1.0);
	vec2 discUV=vec2(0.05678,0.10093)/incidence;
	float altitude=smoothstep(-0.03,0.49,sight.y);
	float airMass=1.0/(1.0+3.8*max(sight.y,0.0));
	float daylight=0.96+0.07*u_signal.y;
	if (sky>0.0) {
		// Near masonry eclipses incoming direct light at the lens, but cannot
		// cast a duplicate silhouette into air hundreds of metres behind it.
		float indirect=forwardPhase(chord2,0.51)*airMass;
		float amber=forwardPhase(chord2,0.71)/(1.0+2.5*max(sight.y,0.0));
		vec3 skyRadiance=vec3(0.61,0.225,0.085)*indirect+vec3(0.80,0.47,0.21)*amber;
		col=exposeLight(col,daylight*sky*skyRadiance*(1.0-0.22*altitude));
	}
	if(disc>0.0) {
		float limb=sqrt(clamp(1.0-chord2/(solarRadius*solarRadius),0.0,1.0));
		float upperAir=smoothstep(-0.02,0.22,sight.y);
		vec3 photosphere=mix(vec3(1.0,0.815,0.543),vec3(1.0,0.986,0.848),0.69*limb+0.31*upperAir);
		col=mix(col,photosphere,disc*0.94);
	}
	if(chord2<0.33) {
		float irradiance=solarIrradiance(p,u_solar.xy,discUV,incidence);
		float edge=1.0-smoothstep(0.22,0.33,chord2);
		float angularEdge=max(0.0,sqrt(chord2)-solarRadius);
		float inner=exp2(-angularEdge*18.0);
		float atmosphere=sky*(0.84+0.80*inner)+0.24*disc;
		vec3 glow=vec3(2.15,1.73,1.04)*(atmosphere+0.07*incidence);
		col=exposeLight(col,glow*irradiance*edge*daylight);
		if(chord2<0.016 && disc<1.0) {
			float local=edgeSpill(p,discUV);
			col=exposeLight(col,vec3(0.34,0.24,0.12)*local*(1.0-disc));
		}
	}
	return col;
}

// Four crossing trains of gravity waves. Every phase is located on the sea
// plane in world units. Longer swells bend the shorter crests. At grazing
// angles their subpixel energy transfers into roughness, avoiding shimmer.
vec3 waveNormal(vec2 seaPos,float t,float footprint) {
	float swell=sin(dot(seaPos,vec2(0.056,0.097))-0.32*t);
	float crossSwell=sin(dot(seaPos,vec2(-0.104,0.061))+0.25*t);
	float a=cos(dot(seaPos,vec2(0.092,0.497))-1.13*t+1.12*crossSwell);
	float b=cos(dot(seaPos,vec2(-0.293,0.873))-1.64*t+1.63*swell);
	float c=cos(dot(seaPos,vec2(0.576,1.382))-2.09*t-1.48*crossSwell);
	float e=cos(dot(seaPos,vec2(-0.989,2.175))-2.49*t+1.85*swell);
	vec2 slope=vec2(-0.019,0.028)*crossSwell+vec2(0.014,0.029)*swell;
	slope+=vec2(0.018,0.098)*a*(1.0-smoothstep(1.5,6.5,footprint));
	slope+=vec2(-0.045,0.131)*b*(1.0-smoothstep(0.90,3.8,footprint));
	slope+=vec2(0.054,0.122)*c*(1.0-smoothstep(0.54,2.4,footprint));
	slope+=vec2(-0.041,0.092)*e*(1.0-smoothstep(0.32,1.5,footprint));
	return normalize(vec3(-slope.x,1.0,-slope.y));
}

vec3 seaLight(vec3 col,vec3 ray,vec3 sun,float mirror) {
	float down=max(-ray.y,0.004);
	float range=min(u_cameraEye.y/down,1600.0);
	vec2 seaPos=u_cameraEye.xz+ray.xz*range;
	// Pixel at a typical 540-line presentation, deliberately conservative.
	float footprint=0.00165*range/down;
	vec3 normal=waveNormal(seaPos,u_signal.x,footprint);
	vec3 reflected=reflect(ray,normal);
	float grazing=1.0-clamp(dot(-ray,normal),0.0,1.0);
	float fresnel=0.0204+0.9796*grazing*grazing*grazing*grazing*grazing;
	float distanceToLight=sqrt(max(2.0*(1.0-dot(reflected,sun)),0.0));
	float unresolved=smoothstep(0.8,8.0,footprint);
	float roughness=0.045+0.092*unresolved;
	float angularEdge=max(0.0,distanceToLight-solarRadius*0.76);
	float core=exp2(-angularEdge*angularEdge/(roughness*roughness));
	// Broader wind-roughened sky reflection surrounds the finite solar image.
	float halo=forwardPhase(distanceToLight*distanceToLight,0.68);
	float skyFill=clamp(reflected.y,0.0,1.0);
	vec3 radiance=vec3(0.18,0.27,0.34)*skyFill;
	radiance+=vec3(0.71,0.30,0.12)*halo;
	radiance+=mix(vec3(1.83,0.91,0.32),vec3(2.44,1.52,0.73),core)*core;
	// Reflected piers and headlands intercept the incoming sky. A small
	// capillary sheen remains on those facets; the mirrored image stays dark.
	return exposeLight(col,radiance*(0.19+0.81*fresnel)*(1.0-0.92*mirror));
}

void main() {
	vec2 uv = v_texcoord0;
	vec2 p = (uv-u_crop.xy)/u_crop.zw;
	vec2 d = p-vec2(0.5, 0.5);
	vec2 inset = u_crop.zw * vec2(0.0018,0.0030);
	vec2 lo = u_crop.xy+inset;
	vec2 hi = u_crop.xy+u_crop.zw-inset;
	vec3 col;
	if (u_signal.z > 1.5) {
		vec3 pigment=texture2D(s_texColor,uv).rgb;
		float value=lightness(pigment);
		float shadow=1.0-smoothstep(0.18,0.68,value);
		float paper=smoothstep(0.55,0.89,value);
		vec2 sheet=p*vec2(180.0,104.0);
		vec2 footprint=fwidth(sheet);
		float fibre=sin(sheet.y*6.283185+sin(sheet.x*2.1)*0.68)
			*(1.0-smoothstep(0.22,0.60,footprint.y));
		col=(pigment-0.43)*1.095+0.43;
		col+=shadow*vec3(-0.018,0.015,0.028)+paper*vec3(0.033,0.012,-0.022);
		col+=vec3(0.019,0.014,0.009)*fibre*(0.35+0.65*paper);
		col*=1.0-0.12*smoothstep(0.12,0.55,dot(d,d));
	} else if (u_signal.z > 0.5) {
		// A curved phosphor face and horizontal electron-beam profile.
		vec2 warped = d * (1.0 + 0.27*dot(d,d));
		vec2 q = u_crop.xy+(warped*vec2(1.13,1.14)+0.5)*u_crop.zw;
		float shift = (0.0006 + 0.004*dot(d,d)) * u_crop.z;
		col.g = texture2D(s_texColor,clamp(q,lo,hi)).g;
		col.r = texture2D(s_texColor,clamp(q+vec2(shift,0.0),lo,hi)).r;
		col.b = texture2D(s_texColor,clamp(q-vec2(shift,0.0),lo,hi)).b;
		float scanPhase=warped.y*136.0;
		float resolved=1.0-smoothstep(0.30,0.78,fwidth(scanPhase));
		float beam=0.93+0.235*resolved*cos(6.283185*scanPhase);
		float phosphor=lightness(col);
		float glass=exp2(-16.0*dot(d+vec2(0.25,0.33),d+vec2(0.25,0.33)));
		col+=vec3(0.21,0.10,0.07)*pow(phosphor,3.0)*0.32;
		col+=vec3(0.040,0.033,0.061)*glass;
		float rim = 1.0 - 0.48*smoothstep(0.08,0.51,dot(d,d));
		vec2 edge = abs(warped)*2.0;
		vec2 corner=max(edge-vec2(0.90,0.86),0.0);
		float rimDist=length(corner/vec2(0.10,0.14));
		float mask=1.0-smoothstep(0.96,1.04,rimDist);
		vec3 bezel=vec3(0.014,0.020,0.028)+0.018*smoothstep(1.0,1.035,max(edge.x,edge.y));
		col=mix(bezel,(col*beam*1.11+vec3(0.005,0.006,0.012))*rim,mask);

	} else {
		vec4 surface=texture2D(s_texColor,uv);
		vec3 sight=viewRay(p);
		vec3 sun=solarDirection();
		col=printGrade(surface.rgb);
		float sea=isMaterial(surface.a,128.0);
		float mirror=isMaterial(surface.a,176.0);
		if(sight.y<0.0 && sea+mirror>0.0) {
			col=mix(col,seaLight(col,sight,sun,mirror),clamp(sea+mirror,0.0,1.0));
		} else {
			col=sunset(col,p,sight,sun,surface.a);
		}
		// Split-tone print, with a soft shoulder for the optical highlights.
		float exposure=lightness(col);
		float dark=1.0-smoothstep(0.12,0.58,exposure);
		float bright=smoothstep(0.48,0.91,exposure);
		col=(col-0.43)*1.08+0.43;
		col+=dark*vec3(-0.020,0.009,0.040)+bright*vec3(0.044,0.014,-0.032);
		col=mix(col,vec3(1.0,0.95,0.84),0.10*smoothstep(0.73,1.0,exposure));
		col*=1.0-0.15*smoothstep(0.12,0.55,dot(d,d));
	}
	gl_FragColor=vec4(clamp(col,0.0,1.0),1.0)*v_color0;
}
