shader_type sky;

uniform bool evening = false;
uniform bool rain = false;
uniform bool festival = false;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031,0.11369,0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
	vec2 a = floor(p), b = fract(p);
	b = b*b*(3.0-2.0*b);
	return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),
			   mix(hash(a+vec2(0,1)),hash(a+vec2(1,1)),b.x),b.y);
}
void sky() {
	float h = max(EYEDIR.y,0.0);
	vec3 haze = vec3(1.0,0.936,0.743);
	vec3 sky_color = mix(haze,vec3(0.37,0.77,0.88),smoothstep(0.0,0.28,h));
	sky_color = mix(sky_color,vec3(0.12,0.48,0.81),smoothstep(0.24,0.95,h));
	vec2 p = EYEDIR.xz * 2.4/(0.1+h);
	float n = noise(p)*0.55 + noise(2.15*p)*0.25 + noise(4.5*p)*0.14 + noise(p*10.0)*0.06;
	vec3 cloud = mix(vec3(0.85,0.94,0.96), vec3(1.08,1.05,0.98),smoothstep(0.54,0.7,n));
	vec3 sunlight = vec3(-0.58,0.74,0.43);
	if (evening) {
		sunlight = vec3(0.81,0.49,-0.37);
		sky_color = mix(vec3(1.13,0.58,0.29),vec3(0.66,0.56,0.71),smoothstep(0.0,0.45,h));
		sky_color = mix(sky_color,vec3(0.23,0.38,0.67),smoothstep(0.33,0.85,h));
		cloud *= vec3(1.1,0.80,0.65);
	}
	float sun = max(0.0,dot(EYEDIR,normalize(sunlight)));
	COLOR = mix(sky_color,cloud,smoothstep(0.54,0.66,n)*smoothstep(0.02,0.2,h)) + vec3(1.0,0.88,0.6)*(0.33*pow(sun,24.0)+smoothstep(0.9985,0.9993,sun));
	if (rain) {
		COLOR = mix(vec3(0.79,0.87,0.86),vec3(0.26,0.36,0.46),smoothstep(0.,0.36,h)) + 0.22*(n-0.35);
	} else if (festival) {
		vec3 dusk = mix(vec3(1.00,0.46,0.37),vec3(0.32,0.25,0.55),smoothstep(0.,0.24,h));
		dusk = mix(dusk,vec3(0.04,0.10,0.29),smoothstep(0.24,0.85,h));
		vec2 star = EYEDIR.xz*245./(0.1+h);
		float glint = smoothstep(0.996,1.,hash(floor(star)))*(1.-smoothstep(0.02,0.26,length(fract(star)-0.5)));
		COLOR = dusk+0.19*smoothstep(0.56,0.75,n)*vec3(0.97,0.55,0.61)+glint*smoothstep(0.21,0.52,h);
	}
}
