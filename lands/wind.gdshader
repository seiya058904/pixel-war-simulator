shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
uniform int biome;
varying float luminance;

void vertex(){
	// UV.x is the per-shape phase, UV.y its motion class. Each quad in a
	// particle must share the same phase to preserve attached facets.
	float seed = UV.x;
	float t = TIME;
	float f = seed*123.584;
	luminance=1.;
	if (UV.y<.5) {
		float y=fract(seed+t*(.042+.031*fract(seed*35.821)));
		float turn=cos(f+t*1.45);
		float calm=smoothstep(.01,.07,y)*(1.-smoothstep(.87,.995,y));
		float h=biome==2 ? y : 1.-y;
		VERTEX.y+=h*11.-.22;
		VERTEX.x+=y*(biome==2 ? 2.3:8.2)+turn*.55;
		VERTEX.z+=cos(f+t*.832)*.41;
		luminance=calm*(biome==2 ? 1.5+.42*sin(f+t*2.75):.63+turn*.2);
		if(biome==3){
			VERTEX.y+=sin(f+t*1.71)*.41;
			luminance=calm*(1.19+.8*cos(t*1.75+f));
		}
		if(biome==4) VERTEX.x+=y*9.1;
		if(biome==5) luminance=calm*(.97+.5*sin(t*1.46+f));
		if(calm<.12) {
			VERTEX.y-=200.;
		}
	} else if (UV.y<1.5){
		// Snow paper lights rise beyond the quay.
		float y=fract(seed+t*.022);
		VERTEX.y+=y*20.-3.;
		VERTEX.x+=2.2*sin(f+t*.21);
		VERTEX.z+=cos(f+t*.32);
		luminance=1.73+.18*sin(f+t*2.42);
	} else if (UV.y<3.5) {
		// The wing tips and body follow a common path.
		float angle = seed+t*.069;
		vec3 flight=vec3(cos(angle)*32., (biome==1 ? 15. : 10.)+1.64*sin(angle*4.),sin(angle)*5.-27.);
		if (UV.y>2.5) VERTEX.y+=.47*sin(t*4.4+seed*73.);
		VERTEX+=flight;
		luminance=.62;
	} else {
		float y=fract(seed+t*.678);
		VERTEX.x+=.33*sin(y*3.14+f);
		VERTEX.y+=y*(3.62+sin(f)-4.84*y);
		VERTEX.z+=.79*y;
		luminance=.74+.29*sin(y*3.14);
	}
}
void fragment(){
	// Clipping an individual corner in vertex() used to stretch a nearby
	// snowflake all the way down the screen. Clip its pixels in view space.
	if (VERTEX.z> -1.52) discard;
	vec3 c=COLOR.rgb;
	ALBEDO=c*c*luminance;
}
