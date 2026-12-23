shader_type spatial;
render_mode specular_disabled, cull_disabled;
varying vec2 ground;
uniform vec2 roots[4];
uniform bool rain = false;
float hash(vec2 a){
	vec3 v = fract(a.xyx*vec3(0.123,0.154,0.198));
	v += dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
float sand(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = smoothstep(0.,1.,f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void vertex(){ ground = VERTEX.xz; }
void fragment(){
	vec2 p = ground;
	float dirt = sand(p*0.55)*0.6 + sand(p*3.)*0.3 + sand(p*18.)*0.1;
	float base = length(p);
	for (int i=0; i<4; i++) base = min(base, length(p-roots[i]));
	float edge = (base-3.0)*0.14;
	float grass = smoothstep(0.53,0.7,sand(p*0.88)*0.45+sand(p*5.)*0.22+edge);
	float path = abs(p.x+0.27*p.y + 0.4);
	grass *= smoothstep(0.65,1.5,path+dirt*0.5);
	vec3 earth = mix(vec3(0.64,0.337,0.185),vec3(1.0,0.794,0.51),dirt);
	vec3 turf = mix(vec3(0.285,0.5,0.19),vec3(0.77,0.81,0.28),dirt);
	ALBEDO = mix(earth,turf,grass) * (0.62+0.38*smoothstep(0.2,1.1,base));
	if (rain) {
		float puddle = smoothstep(0.60,0.645,dirt)*(1.-grass);
		float ripple = 0.04*sin(TIME*6.+sand(3.*p)*22.+9.*p.y);
		ALBEDO = mix(ALBEDO*vec3(0.69,0.72,0.77),vec3(0.42,0.56,0.60)+ripple,puddle*0.78);
	}
	ROUGHNESS=1.;
}
