shader_type spatial;
render_mode cull_disabled, specular_disabled;
varying vec3 point;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031,0.11369,0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x+q.y)*q.z);
}
float grain(vec2 p) {
	vec2 a = floor(p), b = smoothstep(0.,1.,fract(p));
	return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),
			   mix(hash(a+vec2(0,1)),hash(a+vec2(1,1)),b.x),b.y);
}
void vertex(){ point=VERTEX; }
void fragment(){
	// Two projections keep grain continuous around the trunk.
	float y = point.y;
	vec2 side = point.xz-vec2(0.38*pow(y/10.0,2.)-0.22*sin(y*0.48),0.12*sin(y*0.53));
	float arc = atan(side.x,side.y)/6.2831853;
	float u = (arc + 0.5)*1.38;
	vec2 uv = vec2(u,y);
	float fibre = grain(uv*vec2(110.,9.))*0.52 + grain(uv*vec2(250.,33.))*0.28 + grain(uv*vec2(36.,9.))*0.2;
	float scars = grain(uv*vec2(8.,4.))*0.65 + grain(uv*vec2(32.,17.))*0.35;
	float h = fract(y/0.158 + 0.108*sin(arc*18.85+y*3.) + 0.08*(scars-0.5) + 0.041*fibre);
	float raised = smoothstep(0.62,0.94,h) - smoothstep(0.94,1.,h);
	float crease = 1.-smoothstep(0.024,0.12,h);
	float lichen = smoothstep(0.61,0.77,scars+0.12*(fibre-0.5));
	vec3 base = mix(vec3(0.305,0.17,0.12),vec3(0.845,0.66,0.45),fibre);
	base = mix(base,vec3(0.60,0.62,0.295),lichen*0.58);
	base *= (1.-0.16*floor(h*3.)/3.)*(0.8+0.35*scars);
	base += vec3(0.148,0.136,0.097)*raised;
	base *= (1.-0.46*crease);
	base = mix(base,vec3(0.43,0.504,0.185),0.45*smoothstep(8.87,9.94,y));
	ALBEDO=base;
	ROUGHNESS=1.0;
}
