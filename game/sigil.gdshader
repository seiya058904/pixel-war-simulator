shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec3 accent : source_color = vec3(1.0,0.75,0.26);
uniform float charge;
uniform float pulse;
uniform float clock;
uniform float visibility = 1.0;
float stroke(float d,float w) {return 1.0-smoothstep(w,w+max(fwidth(d),0.004),abs(d));}
void fragment(){
	vec2 p = (UV-vec2(0.5))*9.;
	float r = length(p);
	float a = atan(p.x,p.y)+3.14159;
	float tick = abs(fract(16.*a/6.28318)-0.5);
	float diamond = stroke(abs(r-3.91)+tick*1.22-.165,.038);
	float ring = stroke(r-4.16,.038)+stroke(r-3.65,.02)+diamond;
	float arc = step(a/6.28318,charge)*stroke(r-3.90,.18);
	// When a side rings, a short succession of waves runs outward along
	// the ground. A dark rim keeps the signal legible even on snow and ice.
	float beat = fract((r-.92)*.48-clock*.98);
	float wave = pulse*stroke(beat-.5,.028)*step(1.5,r)*step(r,3.6);
	float bead = pulse*stroke(tick-.1,.041)*stroke(r-3.45,.11);
	float center=stroke(r-1.42,.043)+stroke(r-1.28,.018);
	vec2 q=vec2(abs(p.x),p.y);
	float cap=stroke(length(q-vec2(0,-.51))-.22,.064)*step(q.y,-.48);
	float bell=stroke(length(q-vec2(0,-.08))-.46,.063)*step(q.y,-.08);
	bell+=stroke(q.x-.46-max(q.y+.08,0.)*.18,.06)*step(-.08,q.y)*step(q.y,.43);
	bell+=stroke(q.y-.43,.07)*step(q.x,.7)+stroke(q.y+.08,.035)*step(q.x,.47)+stroke(length(q-vec2(.0,.63)),.13);
	center+=bell+cap;
	float shade=.22*step(r,1.4)+.055*step(r,4.13)+.27*stroke(r-4.16,.085)+.16*stroke(r-3.65,.07);
	ALBEDO=mix(vec3(.031,.022,.045),accent*(1.12+.25*pulse),clamp(center+ring+arc*1.3+wave+bead,.0,1.));
	ALPHA=clamp(shade+center*.77+ring*.69+arc*(.9+.1*sin(clock*5.))+.63*wave+.77*bead,0.,1.)*visibility;
}
