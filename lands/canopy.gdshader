shader_type sky;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 clouds : source_color;
uniform vec3 setting : source_color;
uniform float eclipse=0.;
uniform int biome;

float hash(vec2 p){
	vec3 s=fract(vec3(p.xyx)*vec3(.1031,.1037,.0989));
	s+=dot(s,s.zyx+31.32);
	return fract((s.x+s.y)*s.z);
}
float bank(vec2 p){
	vec2 q=floor(p);
	vec2 r=fract(p);
	r=r*r*(3.-2.*r);
	return mix(mix(hash(q),hash(q+vec2(1.,0.)),r.x),mix(hash(q+vec2(0.,1.)),hash(q+1.),r.x),r.y);
}

void sky() {
	vec3 ray=EYEDIR;
	float y=max(0.,ray.y);
	float light=sqrt(clamp(y*1.62,0.,1.));
	vec3 band=mix(horizon,zenith,light);
	vec3 az=normalize(vec3(.065,.195,-1.));
	float d=length(ray-az);
	float halo=1.-smoothstep(.0,.56,d);
	band=mix(band,setting,halo*halo*(.14+.64*eclipse));
	float disk=1.-smoothstep(.107,.11,d);
	float moon=1.-smoothstep(.092,.095,length(ray-az-vec3(-.024,.031,0.)));
	band+=setting*disk*(1.29+eclipse*.54);
	band=mix(band,zenith*.65,moon*eclipse*disk);
	band+=setting*(1.-smoothstep(.0005,.003,abs(d-.134)))*(.06+.37*eclipse);
	vec2 q=ray.xz/(y+.070);
	vec2 drift=vec2(TIME*.008,0.);
	float cloud=bank(q*1.52+drift)+.29*bank(q*3.95+drift)+.12*bank(q*9.1+drift);
	float overcast=.24*step(.76,cloud)+.46*step(.84,cloud)+.21*step(.93,cloud);
	overcast*=smoothstep(.01,.15,y)*(.96-.66*eclipse);
	band=mix(band,clouds,overcast);
	float glowline=step(.74,cloud)*(1.-step(.802,cloud))*smoothstep(.018,.14,y);
	band+=setting*glowline*(.043+halo*.21);
	float mist=bank(vec2(q.x*.82-TIME*.029,q.y*2.41+TIME*.016));
	band=mix(band,clouds,.21*step(.65,mist)*smoothstep(.0,.05,y)*(1.-smoothstep(.075,.2,y)));
	if(biome==5){
		// Moonlit, pixel-cut curtains of light, moving independently from clouds.
		vec2 u=floor(ray.xy*280.)/280.;
		float ribbon=sin(u.x*7.+TIME*.11+ray.z*2.93)*.09;
		float stripe=bank(vec2(u.x*118.,TIME*.33));
		float h=(u.y-.185-ribbon-.057*sin(u.x*16.+TIME*.25));
		float glow=exp(-abs(h)*15.)*(.23+.28*stripe)+.17*step(.01,h)*exp(-abs(h)*4.)*stripe;
		band+=mix(vec3(.25,.033,.36),vec3(.07,.82,.67),.56+.45*cos(u.x*6.-TIME*.18))*glow*smoothstep(.0,.16,y);
		float star=hash(floor(ray.xy*149.));
		band+=vec3(.78,.97,1.)*step(.994,star)*smoothstep(.04,.24,y)*(.77+.23*sin(TIME*1.27+star*4801.));
	}
	COLOR=band;
}
