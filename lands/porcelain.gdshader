shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform vec3 ford : source_color;
uniform vec3 stream_rim : source_color;
uniform vec3 moss : source_color;
uniform vec3 fire : source_color;
uniform float wetness;
uniform float surge;
uniform float focus_depth;
uniform vec4 boulders;
uniform vec4 extra_rocks;
uniform int biome;
uniform vec4 bounds;
uniform float shear;
uniform vec2 drive;
uniform vec2 rink;
varying vec3 place;

float salt(vec2 p){
	vec3 a = fract(vec3(p.xyx)*vec3(.1031,.1077,.1013));
	a += dot(a, a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

void vertex(){
	place=VERTEX;
	vec3 c=COLOR.rgb;
	COLOR.rgb=c*(c*(c*.305306+.682171)+.012523);
	float leaf_wind=sin(.82*place.x + .7*place.z + TIME*1.96);
	float swell=sin(.38*place.z - .85*place.x + TIME*1.32);
	float gust=.68+.54*smoothstep(.23,.93,sin(place.x*.31-place.z*.26+TIME*.97));
	if(UV.y>9.5 && UV.y<10.5){
		VERTEX.y+=.31*sin(TIME*.89)+(.038*place.x)*sin(TIME*1.11);
		VERTEX.x+=.26*cos(TIME*.67);
		VERTEX.z+=UV.x*.15*sin(TIME*2.07+place.x*.86);
	}else if(UV.y>10.5 && UV.y<11.5){
		// Each boat moves as one, including its mast and the mooring light.
		VERTEX.y+=.11*sin(TIME*1.31+UV.x);
		VERTEX.z+=.19*cos(TIME*.82+UV.x);
	}else if(UV.y>11.5 && UV.y<12.5){
		VERTEX.y+=.065*sin(TIME*1.96+UV.x)+.061*swell;
	}else if(UV.y>12.5 && UV.y<13.5){
		float twist=sin(TIME*3.3-place.x*2.74);
		VERTEX.z+=UV.x*twist;
		VERTEX.y+=UV.x*(.54*swell+.26*twist-.43);
	}else if(UV.y>1.8 && UV.y<2.2){
		VERTEX.xz += vec2(.061+gust*(.075*leaf_wind+.056*swell), .036*leaf_wind)*UV.x;
		COLOR.rgb *= .63+.56*UV.x;
	}else if (UV.x!=0.0) {
		VERTEX.xz += gust*UV.x*vec2(leaf_wind*.44+swell*.89,leaf_wind*.38);
		VERTEX.y += UV.x*.29*leaf_wind;
	}
}

void fragment(){
	// Preserve the real shadow caster. In a photograph, cut through nearby
	// props and through the edge canopy if it hides the playable rectangle.
	if (((UV.y<.5 || UV.y>2.5) && place.y>.37) || UV.y>4.5) {
		vec3 eye=CAMERA_POSITION_WORLD;
		if (PROJECTION_MATRIX[3][3]<.5 && eye.y<18.) {
			vec3 ray=place-eye;
			float dist=length(ray);
			float reveal=smoothstep(2.65,3.23,dist);
			if (UV.y>4.5 && UV.y<8.5){
				vec2 root=UV.y<5.5 ? boulders.xy : boulders.zw;
				if(UV.y>6.5) root=UV.y<7.5 ? extra_rocks.xy : extra_rocks.zw;
				vec3 to_rock=vec3(root.x,.87,root.y)-eye;
				vec3 gaze=-INV_VIEW_MATRIX[2].xyz;
				float depth=dot(to_rock,gaze);
				float angle=depth/max(length(to_rock),.001);
				reveal=smoothstep(2.7,3.5,length(to_rock));
				reveal*=1.-smoothstep(.88,.946,angle)*(1.-smoothstep(4.65,5.8,length(to_rock)));
				// Fade a whole altar only if it crosses the sightline in FRONT of
				// the tracked pair. Keep its foot and its actual cast shadow.
				if (focus_depth>0.0){
					float offset=length(to_rock-depth*gaze);
					float front=smoothstep(.38,1.24,focus_depth-depth);
					float crossing=front*(1.-smoothstep(1.19,2.1,offset));
					float close=1.-smoothstep(13.,19.,focus_depth);
					reveal*=1.-crossing*close*smoothstep(.13,.47,place.y);
				}
			} else if (abs(place.x)>21.3 || abs(place.z)>11.9) {
				float slope=max(-ray.y,.12*dist);
				vec2 behind=place.xz+ray.xz*(place.y-.45)/slope;
				float inside=max(abs(behind.x)-24.,abs(behind.y)-14.);
				vec2 screen=(SCREEN_UV-.5)*vec2(2.51,2.24);
				float center=1.-smoothstep(.73,.92,length(screen));
				float target=(1.-smoothstep(.23,1.47,inside))*smoothstep(.34,.83,place.y);
				float forward=1.-smoothstep(-.15,.19,ray.y/dist);
				reveal*=1.-center*target*forward;
				reveal*=smoothstep(5.2,7.,dist);
			}
			reveal=mix(reveal,1.,smoothstep(11.7,15.,eye.y));
			reveal=smoothstep(.23,.8,reveal);
			if (reveal<.999 && reveal<=fract(dot(floor(FRAGCOORD.xy),vec2(.754877,.56984)))) discard;
		}
	}
	vec3 col=COLOR.rgb;
	float r=.87;
	if(UV.y>.5 && UV.y<1.5){
		vec2 q=place.xz;
		// Quantize material marks in terrain metres, independent of the camera.
		vec2 grid=floor(q*7.)/7.;
		float a=salt(floor(q*3.3));
		float b=salt(floor(q*1.55));
		float c=salt(floor(q*9.));
		float patch=sin(q.x*.67+sin(q.y*2.3))*.16+sin(q.y*1.7+q.x*.67)*.19;
		col=mix(col,moss,smoothstep(.75,1.25,a*.45+b*.4+patch+c*.17)*.30);
		col*=.936+.072*a+.044*b+.039*c;
		vec2 uv=abs(q);
		vec2 sample_p=abs(vec2(q.x-shear*q.y,q.y));
		vec2 test=max(bounds.xz-sample_p,sample_p-bounds.yw);
		float m=max(test.x,test.y)+.11*(a-.5);
		if(biome==4 && all(lessThan(uv, drive))){
			vec2 cell=vec2(grid.x*1.38,grid.y*2.);
			cell.x+=.5*mod(floor(cell.y),2.);
			float v=salt(floor(cell));
			float chisel=step(.12,fract(cell.x))*step(.12,fract(cell.y));
			float band=1.-step(.06,abs(uv.y-drive.y+.22));
			vec3 tile=mix(vec3(.34,.11,.042),vec3(.96,.43,.053),.33+chisel*(.38+.21*v));
			float arrow=abs(fract((uv.x-uv.y*.8)*.5)-.5);
			float racing=step(4.5,uv.x)*step(uv.x,14.)*step(uv.y,1.7)*step(arrow,.078);
			col=mix(tile,vec3(1.,.76,.2),max(band,racing*.67));
			EMISSION=vec3(.68,.28,.042)*(.55*band+racing*step(.74,sin(uv.x*1.6+TIME*5.))*.66);
		}
		if(biome==5 && all(lessThan(uv,rink))){
			vec2 trace=grid*vec2(1.,.57);
			// Splintered plates. The narrow silver lip still marks the true
			// boundary, with several metres of rough ice inside that line.
			float vein=abs(fract(trace.x*.17+trace.y*.49+.37*sin(trace.x*.76))-.5);
			float seam=abs(fract((trace.x-.84*trace.y)*.41+.3*sin(trace.y*.73))-.5);
			float scratch=(1.-step(.025,vein))*step(.28,b)+(1.-step(.026,seam))*step(vein,.17);
			float rim_dist=min(rink.y-uv.y,rink.x-uv.x);
			float rim=1.-step(.064,rim_dist);
			float frost=1.-smoothstep(.0,1.31,rim_dist+.5*(a-.68)-vein);
			float light=sin(trace.y*.71+TIME*.76)*.5+.5;
			vec3 tint=mix(vec3(.104,.278,.46),vec3(.257,.569,.726),.52*light+.27*b+.12*a+.13*vein);
			tint*=.895+.13*step(seam,vein)+.084*c;
			col=mix(tint,vec3(.72,.955,1.),max(.74*rim,.38*scratch+.25*frost));
			EMISSION=vec3(.23,.72,.96)*(.38*rim+.175*scratch+.064*light);
			r=.35;
		}
		if(m<.6){
		float d=1.-smoothstep(-.14,.15,m);
		float run=TIME*(1.24+surge*1.26);
		float lateral=grid.x-shear*grid.y;
		float streak=sin(grid.y*3.41+run+sin(3.45*lateral+.62*TIME)+lateral*1.28);
		float lace=abs(streak-.38*cos(lateral*6.7-grid.y*1.38+TIME*1.14));
		vec3 pool=mix(ford,stream_rim,.083+.088*streak+.082*c+.19*smoothstep(-1.,0.,m));
		float caustic=1.-smoothstep(.024,.125,lace);
		pool+=stream_rim*(.21*caustic+.33*smoothstep(.88,.95,streak)*step(.5,a));
		float lip=1.-smoothstep(.0,.25,abs(m+.19));
		float foam=step(.43,a+streak*.17)*step(.72,lip);
		pool*=.76+.11*b+.092*step(.5,c);
		pool=mix(pool,stream_rim,.24*lip+.31*foam);
		float damp=(1.-smoothstep(.04,.39,m+.12*(b-.5)))*step(.0,m);
		col*=1.-damp*.23;
		col=mix(col,pool*d+.46*col*(1.-d),wetness*d*(.92+.08*surge));
		float ripple=smoothstep(.43,.88,streak+c*.24);
		EMISSION+=stream_rim*(ripple*.22+lip*.4)*d*surge;
		r=mix(r,.38,wetness*d);
		}
	}else if (UV.y>3.5 && UV.y<4.5){
		float n=salt(floor(place.xz*4.5)+floor(place.y*7.));
		col*=.81+.15*n+step(.73,n)*.26;
		col+=col*vec3(.14,.1,.037)*max(0.,NORMAL.y);
	}else if (UV.y>2.5 && UV.y<3.5){
		float flutter=.93+.052*sin(place.x*3.12+TIME*4.53)+.045*sin(place.z*1.9+TIME*2.68);
		EMISSION=fire*col*2.4*flutter;
	}else if(UV.y>8.5 && UV.y<9.5){
		vec2 curtain=floor(place.xy*vec2(5.,4.));
		float height=curtain.y*.23+TIME*5.;
		float gloss=step(.64,salt(vec2(curtain.x,floor(height))))*step(.44,sin(height*2.4+curtain.x));
		col=mix(col,vec3(.82,.98,.93),.46*gloss);
		EMISSION=vec3(.16,.35,.28)*(.51+gloss);
		r=.37;
	}else{
		vec3 brick=floor(place*5.8);
		float grain=salt(brick.xz+brick.y*vec2(31.,51.));
		col*=.94+step(.43,grain)*.046+step(.83,grain)*.086;
	}
	// Broad, moving cloud shadows leave the tactical field evenly legible.
	vec2 sh=place.xz+vec2(-.55*TIME,.13*TIME);
	float shadow=smoothstep(.75,1.82,sin(sh.x*.24+sh.y*.21)+sin(sh.y*.41-sh.x*.105));
	col*=mix(vec3(1.),vec3(.79,.85,.94),shadow*(biome==5?.38:1.));
	ROUGHNESS=r;
	SPECULAR=.19;
	ALBEDO=col;
}






