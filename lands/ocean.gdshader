shader_type spatial;
render_mode diffuse_lambert_wrap, blend_mix, depth_draw_never;
uniform vec3 deep : source_color;
uniform vec3 tide : source_color;
uniform vec3 glint : source_color;
varying vec3 p;
uniform int biome;

float seed(vec2 a){
	vec3 k=fract(vec3(a.xyx)*vec3(.1031,.1030,.0973));
	k+=dot(k,k.zyx+31.32);
	return fract((k.x+k.y)*k.z);
}
void vertex(){
	p=VERTEX;
}
void fragment(){
	vec2 q=p.xz;
	// Fade the outer sea into its sky instead of drawing a hard square horizon.
	float fall=smoothstep(109.,173.,length(q));
	ALPHA=1.-fall;
	vec2 dist=abs(q)-vec2(26.7,17.15);
	dist.y-=sign(q.y)*(.36*sin(q.x*.91)+.32*sin(q.x*.49));
	dist.x-=sign(q.x)*(.26*sin(q.y*1.07)+.21*cos(q.y*1.4));
	float shore=max(dist.x,dist.y);
	float t=TIME*.62;
	float crest=sin(q.x*.62 + .62*t+sin(q.y*.92+.7*t));
	float crosswave=sin(q.y*1.19 - t +sin(q.x*1.26+.5*t));
	float swash=.5+.25*crest+.25*crosswave;
	float rim=1.-smoothstep(0.,1.,abs((shore+crest*.3+crosswave*.22)*.67-.54));
	// Stepped depth contours, followed by a slow band of backwash.
	float beach=1.-smoothstep(.5,12.,shore+swash*2.);
	float bank=.45*beach+.55*floor(beach*5.)*.2;
	vec3 sea=mix(deep,tide,.07+.18*swash+.42*bank+.32*rim);
	vec2 tile=q*vec2(.91,4.3)+vec2(t*.4, .62*crest);
	float g=seed(floor(tile));
	float glimmer=max(0.,(sin(t*2.5+g*19.07)*.55+.45));
	float fleck=step(.70,g)*step(.18,fract(tile.y))*step(.35,fract(tile.x));
	float shade=seed(floor(tile*vec2(.42,.48)));
	sea*=.925+.14*shade;
	float sparkle=fleck*glimmer*glimmer*swash*swash;
	float lace=step(.94,rim+(g-.6)*.24)*smoothstep(.25,.68,swash);
	float foam=1.-smoothstep(.045,.26,abs(shore-2.1+.32*crest+.2*crosswave));
	float broken=step(.44,seed(floor(q*2.8+vec2(0.,t*.91))));
	float stripe=foam*(.25+.56*broken);
	float eddy=fract(.27*shore-.16*swash+t*.17);
	stripe+=bank*(1.-smoothstep(.025,.091,abs(eddy-.33)))*(.38+.31*broken);
	float wave=step(.94,crosswave)*step(.78,crest)*step(.5,g);
	if(biome==5) sea+=vec3(.01,.1,.088)*smoothstep(3.,18.,shore)*(.6+.4*sin(.19*q.x+swash+.14*t));
	// Parhelion breaking into horizontal flashes along the sun's heading.
	vec2 ray=normalize(q-CAMERA_POSITION_WORLD.xz+vec2(.0001));
	float heading=abs(ray.x+.065*ray.y+crosswave*.033);
	float reflected=step(ray.y,0.)*(1.-smoothstep(.01,.18,heading));
	float glitter=reflected*(.12+.56*step(.69,swash+.24*g)+.23*step(.83,g));
	vec3 sun=biome==2 ? vec3(1.,.32,.07) : (biome==5 ? vec3(.23,.7,1.) : vec3(1.,.88,.51));
	sea=mix(sea,sun,.21*glitter);
	sea*=.88+.12*smoothstep(-.4,.64,shore);
	ALBEDO=mix(sea,glint,clamp(.61*lace+.44*sparkle+.62*stripe+.27*wave,0.,1.));
	EMISSION=.18*sea+glint*(sparkle*.75+.12*lace)+sun*glitter*.61;
	SPECULAR=.0;
	ROUGHNESS=.8;
}
