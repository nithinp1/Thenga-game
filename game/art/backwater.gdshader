shader_type spatial;
render_mode unshaded,cull_disabled;
varying vec2 p;
void vertex() {
	p = VERTEX.xz;
	VERTEX.y += 0.029*sin(TIME*1.2+p.y*1.6+p.x) + 0.014*cos(TIME*2.8+p.x*4.1);
}
void fragment(){
	float waves = sin(9.3*p.x+sin(p.y*4.+TIME)*0.61-TIME*2.7);
	waves += 0.49*sin(24.*p.x+1.35*sin(7.*p.y+TIME*2.1)+TIME*2.2);
	vec3 deep = mix(vec3(0.095,0.40,0.42),vec3(0.41,0.66,0.66),smoothstep(-1.,1.4,waves));
	float path = 1.0-smoothstep(0.,3.1,abs(p.y+0.46*p.x-2.5+0.34*waves));
	vec3 light = mix(vec3(0.95,0.67,0.53),vec3(1.,0.93,0.68),smoothstep(0.63,1.36,waves));
	ALBEDO = mix(deep,light,path*(0.49+0.45*smoothstep(0.27,1.1,waves)))+0.24*smoothstep(1.29,1.46,waves);
}
