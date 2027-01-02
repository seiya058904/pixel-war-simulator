#ifndef SHADOW_ONLY
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
#endif
uniform float clock = 0.0;
uniform int kind = 0;
uniform vec3 stance = vec3(0.);
#ifdef NEAR_CAMERA
uniform vec4 subject_a = vec4(0.);
uniform vec4 subject_b = vec4(0.);
varying flat float reveal;
#else
uniform float strike_rate = 1.;
uniform float sample_offset = 0.;
#endif

#ifndef SHADOW_ONLY
varying vec3 pigment;
varying vec3 params;
varying float flash;
varying vec3 rest;
varying vec3 channels;
varying vec2 allegiance;
#endif

void rot(inout vec2 position, inout vec2 normal, vec2 pivot, float angle) {
	float s = sin(angle), c = cos(angle);
	mat2 m = mat2(vec2(c, s), vec2(-s, c));
	position = pivot + m * (position - pivot);
	normal = m * normal;
}

// Negative phase on a wrestler carries a local two-palm grip centre.
// The four fields (6, 8, 8, 2 bits) fit exactly in a float32.
vec4 grip_point(float code) {
	int bits = int(-code-1.);
	return vec4(float((bits & 63)-32)*.016, float((bits >> 6)&255)*.01,
			float(((bits >> 14)&255)-185)*.01, .37+float(bits >> 22)*.04);
}

float stride_z(float cycle) {
	return cycle<1. ? cycle*2.-1. : 1.-2.*smoothstep(1.,2.,cycle);
}

#ifdef NEAR_CAMERA
// Fade an actual foreground helmet as a whole before a sightline cuts a
// hole through its face. Test the projected mass at the actor's own depth.
float obstruct(vec3 p,vec4 subject,float width) {
	if(subject.w==0. || p.z<-.6 || subject.z-p.z<.48)return 0.;
	float depth=max(.0,p.z)/subject.z;
	vec2 miss=p.xy-subject.xy*depth;
	miss.y*=.69;
	float gap=length(miss)/(width+subject.w*depth);
	return smoothstep(.48,.965,subject.z-p.z)*(1.-smoothstep(.512,1.093,gap));
}
#endif

void vertex() {
#ifdef SHADOW_ONLY
	vec3 rest = VERTEX;
#else
	rest = VERTEX;
#endif
	int joint = int(UV.x + .5);
	bool petard = joint==29 || joint==26;
	if (joint == 29) joint=2;
	bool trace = joint==27 || joint==28;
	if (trace) joint = joint==27 ? 2 : 3;
	float dye = UV.y;
	float team=COLOR.r;
	float variation = COLOR.a;
	float phase = max(0.,INSTANCE_CUSTOM.x);
	float attack = INSTANCE_CUSTOM.z;
	float down = COLOR.g;
	vec2 anchor=vec2(0.);
	float side_hit=0.;
	float prepare=0.;
	float alternate=0.;
#ifdef NEAR_CAMERA
	int note=int(team);
	team=float(note&1);
	anchor=vec2(float(((note>>1)&127)-64),float(((note>>8)&127)-64))/256.;
	side_hit=float(((note>>15)&15)-8)/7.;
	prepare=float((note>>19)&15)/15.;
	alternate=float((note>>23)&1);
	// Keep the focused pair intact. A local camera cut-out never touches the
	// sun's image, so foreground equipment still casts its proper shadow.
	reveal=-1.;
	if (down>=0. && (subject_a.w>0. || subject_b.w>0.) && dot(INV_VIEW_MATRIX[2].xyz,MAIN_CAM_INV_VIEW_MATRIX[2].xyz)>.99999) {
		float scale=length(MODEL_MATRIX[0].xyz);
		vec3 center=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz+vec3(0.,scale*mix(.89,.32,down),0.),1.)).xyz;
		center.z*=-1.;
		float radius=scale*(kind==7 || kind==14 || kind==9 ? .741 : .621);
		reveal=max(obstruct(center,subject_a,radius),obstruct(center,subject_b,radius));
	}
	if(down < 0.) down=-1.-down;
	float age=0.;
#else
	float age=0.;
	vec3 delta=vec3(0.);
	if(team<0.) {
		int velocity=int(-team-1.);
		int cadence=int(variation);
		team=float((velocity>>22)&1);
		variation=float(cadence>>16)/255.;
		age=sample_offset;
		vec3 drift=vec3(float((velocity&2047)-1024)/48.,float(((cadence>>8)&255)-128)/8.,float(((velocity>>11)&2047)-1024)/48.);
		// Transform the world displacement back to local pose space. At
		// touchdown the artist's squash scale is slightly nonuniform.
		mat3 frame=mat3(MODEL_MATRIX);
		delta=(drift*frame)*age/max(.001,dot(frame[0],frame[0]));
		if(INSTANCE_CUSTOM.x>=0.) phase+=age*float((cadence&255)-128)*.2;
		attack=max(0.,attack-age*((velocity>>23)>0 ? 4.166667:strike_rate));
	}
#endif
#ifndef SHADOW_ONLY
	vec2 sample_xy = vec2((dye + .5) / 48., .25 + team * .5);
	vec3 lacquer = textureLod(palette, sample_xy, 0.).rgb;
	float metal = (dye == 3. || dye == 4. || dye == 5. || dye == 9. || dye == 10. || dye == 11.) ? .51 : .03;
	float rough = dye < 3. || dye == 8. || dye == 30. || dye == 31. || (dye >= 20. && dye < 24.) ? .81 : (metal > .2 ? .36 : .44);
	float glow = dye == 18. || dye == 19. ? 1.6 : (dye == 24. || dye == 25. || dye == 28. ? .78 : .0);
	if (dye == 43.) glow = 1.7;
	if (dye == 37. || dye == 35.) glow = .38;
	params = vec3(metal, rough, glow);
#endif
	float pace = INSTANCE_CUSTOM.y;
	bool horse = kind == 3;
	int support = pace<0. ? int(-pace-1.) : -1;
	if (support>=0) pace = horse ? float(support>>20)/15. : float(support>>16)/255.;
	// The three physical envelopes arrive in the same fixed-step sample
	// as the strike and the launch, including when slow motion is used.
	float cues = INSTANCE_CUSTOM.w;
#ifdef SHADOW_ONLY
	float flash = max(.0,mod(cues,32.) / 31.-age*4.6);
#else
	flash = max(.0,mod(cues,32.) / 31.-age*4.6);
#endif
	float guard = max(.0,mod(floor(cues / 32.),32.) / 31.-age*4.);
	float land = max(.0,mod(floor(cues / 1024.),32.) / 31.-age*3.4);
	float armed = mod(floor(cues/131072.),2.);
	float stagger = mod(floor(cues/262144.),32.)/31.;
	float held = step(8388608.,cues);
	float fall = smoothstep(.0, .98, down);
#ifndef SHADOW_ONLY
	float chilled = mod(floor(cues/32768.),2.);
	float inspired = mod(floor(cues/65536.),2.);
	channels = vec3(chilled, inspired, armed*(.54+.46*cos(44.*clock)));
	allegiance=vec2(team,fall);
#endif
	float air = max(0.,COLOR.b);
	float folded = air * (.5-.5*normalize(MODEL_MATRIX[1].xyz).y);
	bool opposing = joint==3 && (kind==0 || kind==9) && COLOR.b<0.;
	vec3 boss = kind==0 ? vec3(.496,.646,-.653) : vec3(.491,.565,-.735);
	vec2 spare = vec2(0.);
	vec2 bank = vec2(0.);
	if(variation<0.) {
		int tilt = int(-variation-1.);
		bank = vec2(float((tilt&255)-128),float(((tilt>>8)&255)-128))/256.;
		variation = float(tilt>>16)/255.;
	}
	float t = clock + variation * 26.;
	if (petard) VERTEX=mix(VERTEX,vec3(-.464,.716,-.418),smoothstep(.0,.128,down));
	float action = 1. - attack;
	float lag = trace ? UV2.x : .0;
	float window = 0.;
	float ready = 1.;
	float impact = 1.;
	float recover = 1.;
	float windup = 0.;
	float swing = 0.;
	float arc = 0.;
	float drive = 0.;
	float trail = 0.;
	float brake = 0.;
	float approach = 0.;
	float rebound = 0.;
	float load = 0.;
	float heave = 0.;
	bool linked = kind==14 && INSTANCE_CUSTOM.x<=-1.;
	bool released = kind==14 && INSTANCE_CUSTOM.x<0. && !linked;
	if (attack > 0.0) {
		window = smoothstep(.318,.376,action)-smoothstep(.478,.61,action);
		if(trace) {
			window *= 1.-smoothstep(12.,19.,length(MODEL_MATRIX[3].xyz-CAMERA_POSITION_WORLD));
			action -= lag * window * (kind==7 ? .064 : .089);
		}
		ready = smoothstep(0.,.255,action);
		impact = smoothstep(.316,.457,action);
		recover = smoothstep(.598,.998,action);
		windup = ready - impact;
		swing = impact - recover;
		arc = sin(action * 3.14159);
		drive = smoothstep(.337,.446,action)-smoothstep(.471,.665,action);
		trail = smoothstep(.433,.573,action)-smoothstep(.573,.808,action);
		brake = smoothstep(.69,.838,action)-smoothstep(.838,1.,action);
		approach = smoothstep(.04,.281,action)-smoothstep(.319,.448,action);
		rebound = smoothstep(.458,.568,action)-smoothstep(.602,.801,action);
		load = smoothstep(.13,.342,action)-smoothstep(.389,.56,action);
		if (linked || released || (kind==14 && action>.344 && action<.39)) {
			heave = smoothstep(.371,.64,action)-smoothstep(.708,.969,action);
		}
	}
	float brace = max(max(guard,.74*prepare), smoothstep(.0,.9,flash)*.28);
	// Wind up across the centre on every second cut. The striking edge
	// reaches the front at 45% for both hands, just as the simulation hits.
	float cross_cut=(kind==0 || kind==8 || kind==7) ? alternate : 0.;
	float deflect=(kind==0 && COLOR.b<0.) ? (1.-smoothstep(.76,1.28,-COLOR.b)) : 0.;
	float reply=guard*(1.-smoothstep(.55,1.,guard));
	float flinch=side_hit*(.6*flash+.55*stagger)*(1.-fall);
	float arrest=smoothstep(.19,.793,land)-smoothstep(.793,1.,land);
	float rise=smoothstep(.0,.22,land)-smoothstep(.22,.657,land);
	flash *= (1.-guard*.74) * (.36+.64*flash);
	float tick = sin(land*6.2831)*land;
	float mass = (kind==7 || kind==14) ? 1. : 0.;
	bool paw = kind==14 && (joint==2 || joint==3 || joint==30 || joint==31);
	float stride = cos(phase);
	float tempo = kind==8 || kind==13 ? 4.31 : (mass>.5 ? 2.76 : 3.55);
	float breath = sin(tempo*t) * (1.-fall);
	float bob = (1.-cos(2.*phase))*.5*pace;
	float walk = pace * stride;
	float weight = sin(phase)*pace;
	float settle = .67*land+.48*arrest-.19*rise+.34*stagger;
	float stoop = -.092*settle-.054*guard-.033*windup-.042*prepare;
	float surge = .032*bob+.012*breath;
	float saddle = horse ? .48 : 0.;
	float shoulder = .8 + saddle;
	float arm_raise = (kind == 7 ? 1.17 : .0) * windup;
	float aim = ready-recover;
	float shield = (kind==0 || kind==9) ? brace : 0.;
	float recoil = kind == 5 && attack > 0.0 ? (smoothstep(.42,.51,action)-smoothstep(.51,.84,action)) : 0.;

	float burst = 0.;
	if (kind==15 && attack > 0.0) {
		for (int i=0;i<3;i++){
			float start = .45 + .13158*float(i);
			burst += smoothstep(start-.019,start+.028,action)-smoothstep(start+.028,start+.104,action);
		}
	}
	// Face animation and the shell crest ride on the same neck.
	if (joint == 1 || joint == 19 || joint==23) {
		if (joint == 23) {
			float side = sign(VERTEX.x);
			rot(VERTEX.xy,NORMAL.xy,vec2(.14*side,1.39),side*(.06*sin(t*5.)+.092*walk+.16*drive+.186*flash));
		}
		if (joint == 19) {
			float blink = max(max(fall,.94*arrest),max(.66*flash,smoothstep(.991, 1., sin(t * 2.13))));
			VERTEX.y = mix(VERTEX.y, 1.104 + saddle, blink * .80);
		}
		rot(VERTEX.xz, NORMAL.xz, vec2(0), .074*sin(t*2.11)*(1.-aim) - .09*walk + .25*windup - .24*swing+.24*flinch-.127*prepare-.14*cross_cut*approach);
		float nod = -.046*breath - .17*windup + .12*swing + .19*flash + .12*settle-.071*guard-.66*stance.z-.182*arrest+.145*rise;
		if(kind==14) nod += .219*load+.122*drive;
		rot(VERTEX.yz, NORMAL.yz, vec2(.95 + saddle,0), nod-.258*folded-.12*fall);
		rot(VERTEX.xy, NORMAL.xy, vec2(0.,.943+saddle), .041*sin(t*1.83)*(1.-aim)+.08*stagger-.049*weight-.213*flinch+.19*fall*(variation-.5));
		VERTEX.y += .009*breath-.028*settle;
	}
	if (paw) {
		// Evaluate the shoulder through the actual spine, including the
		// catcher's flinch and footwork, before solving the arms below.
		VERTEX=vec3((joint==2 || joint==30) ? -.391:.391,.805,0.);
	} else if (joint == 2 || joint == 3 || joint == 20 || joint == 22 || joint == 26) {
		bool right = joint == 2 || joint == 22 || joint == 26;
		if(joint == 26){
			VERTEX.y += .009*sin(t*23.);
			VERTEX.x += .012*sin(t*31.);
		}
		float side = right ? -1. : 1.;
		float draw = -.268*walk*side + .047*breath;
		float cut = .0;
		float roll = -.07*side;
		float pierce = .0;
		vec2 reach = vec2(0.);
		if (kind == 1) {
			// A braced spear may also be in its thrust phase. Blend the
			// two poses so the parry cannot drive the point into the ground.
			draw += right ? (-.31*windup - .841*swing - .262*pace - .731*guard*(1.-aim)) : (.33*windup+.42*swing+.54*guard*(1.-aim));
			roll += right ? (-.13*swing-.19*windup) : (.45*swing);
			pierce = right ? .465*swing-.211*windup + .087*drive + .197*guard*(1.-aim) : .26*arc+.26*guard;
			cut = right ? -.16*swing : -.94*swing - .82*guard*(1.-aim);
			reach.y = right ? .42*swing+.12*windup+.361*guard*(1.-aim) : .13*aim;
			reach.x = right ? .042*swing : -.52*swing-.42*guard*(1.-aim);
			draw-=right ? .423*prepare*(1.-aim) : -.37*prepare*(1.-aim);
			reach.y+=right ? .204*prepare*(1.-aim) : 0.;
		} else if (kind == 2) {
			if (joint == 20) {
				float taut = 1.-smoothstep(.05,.21,abs(VERTEX.y-.699));
				VERTEX += taut * windup * vec3(-.22,.0,.139);
			}
			draw += right ? .74*windup + .51*swing : .18*aim;
			cut = right ? .95*windup+.52*swing : -.77*aim;
			roll += right ? .34*windup : .34*aim;
			pierce = right ? .1*windup-.11*swing : .41*aim;
			reach = right ? vec2(.09*windup-.08*swing,.033*aim) : vec2(-.186*aim,.139*aim);
		} else if (horse) {
			draw += .09*windup-.15*swing+.18*pace;
			roll += .18*side*arc;
		} else if (kind == 4) {
			if (joint == 22) {
				rot(VERTEX.xy, NORMAL.xy, vec2(-.649,1.83), .24*breath + 1.08*sin(18.*action)*aim);
			}
			draw += right ? .44*windup-.43*swing : .68*windup+.43*swing;
			roll += right ? -.44*windup+.21*swing : -.59*aim;
			reach.y = .26*aim;
			pierce = .16*swing;
		} else if (kind == 5) {
			draw += right ? .22*windup + .24*swing + .54*recoil : .33*aim;
			cut = right ? .22*aim : -.58*aim;
			pierce = right ? .072*windup-.097*recoil : .09*aim;
			reach.y = right ? .069*recoil : 0.;
		} else if (kind == 6) {
			draw += 1.65*windup + .41*swing;
			roll -= side*(.81*windup+.31*swing);
			pierce = .28*swing;
			reach = vec2(side*(.24*windup-.21*swing), .17*windup+.126*swing);
		} else if (kind == 7) {
			draw += right ? arm_raise-1.12*swing-.08*drive+.116*brake : .86*windup-.21*swing;
			roll += right ? -.88*windup-.83*swing : -.44*windup;
			pierce = right ? .425*swing+.12*drive : .21*aim;
			reach.y = right ? .36*windup + .131*swing + .134*trail : .11*aim;
			cut += right ? -.26*windup + .22*swing : -.83*swing;
			if(right) {
				draw+=.17*approach+.159*rebound-.14*trail+.08*brake;
				cut+=cross_cut*(.46*approach-.358*rebound);
				reach.y+=.106*rebound-.078*drive;
				// Crowd pressure shortens the hammer's reach. A close strike
				// comes down at the wielder's toe, not behind the opponent.
				float short_arm=COLOR.b<0. ? (1.-smoothstep(.89,1.53,-COLOR.b)) : 0.;
				pierce-=short_arm*(.271*swing+.089*drive);
				draw-=.156*short_arm*drive;
			}
		} else if (kind == 8) {
			// Cross-cut. The two blades converge in sequence rather than
			// meeting edge to edge, then uncross during the back-step.
			float sweep = right ? swing : smoothstep(.393,.535,action)-smoothstep(.64,.95,action);
			draw += 1.22*windup-.812*sweep+.25*side*aim;
			roll += side*(-.37*windup+.631*sweep);
			cut += side*(.66*windup-.91*sweep);
			pierce = .483*sweep+.12*drive;
			reach += vec2(side*(.178*windup-.247*sweep),.22*aim+.12*side*sweep);
		} else if (kind == 9) {
			draw = right ? .11*walk+.611*windup-.22*swing : .055*walk+.179*shield-.042*drive;
			cut = right ? -.35*windup+.21*swing : -.33*aim-.298*shield;
			roll = right ? .19*windup : .09*windup-.028*shield;
			pierce = right ? .06*aim : .147*shield*(1.-aim)+.311*swing+.119*drive-.103*windup;
			reach += right ? vec2(.0,.137*aim) : vec2(-.17*shield-.126*aim,.09*shield+.096*aim);
		} else if (kind == 10) {
			draw += right ? 1.38*windup-.396*drive+.38*trail : .36*windup+.323*swing;
			cut = right ? -.76*windup+.121*swing : -.716*windup;
			roll += right ? -.48*windup + .72*trail : -.34*arc;
			pierce = right ? .541*drive - .237*trail : .242*arc;
			reach.y = .141*aim+.221*drive;
		} else if (kind == 11) {
			float beat = (right ? drive : trail);
			draw = .08*walk*side + .98*windup - .56*beat + .56*brake;
			cut = -.26*side*beat;
			roll = -.23*side*windup;
			reach = vec2(-side*.071*beat,.183*windup+.04*beat);
			pierce = .232*beat;
		} else if (kind == 12) {
			draw += right ? .712*windup-.12*swing : .75*arc;
			cut += right ? -.69*windup + 1.44*swing : -.45*windup+.177*swing;
			roll += right ? .289*windup-.969*swing : -.54*arc;
			reach = right ? vec2(.26*swing,.228*aim) : vec2(.127*swing,.121*arc);
			pierce = right ? .327*swing : .11*aim;
		} else if (kind == 13) {
			draw = .19*walk*side + (right ? -.17*windup+.41*drive : .513*windup+.07*drive);
			cut += right ? .14*aim : -1.638*aim;
			roll += right ? -.316*aim : .57*aim;
			reach.x = right ? -.142*aim : -.31*aim;
			pierce = right ? .128*arc : .179*arc;
		} else if (kind == 15) {
			draw = .116*walk*side + .211*aim+.148*burst;
			cut = right ? .119*aim : -.889*aim;
			roll = side*.024*windup;
			reach = right ? vec2(.209*aim,.122*aim) : vec2(-.451*aim,.112*aim);
			pierce = (right ? .083 : .213)*aim-.119*burst;
		} else if (right) {
			draw += 1.31*windup - .76*swing - .14*trail + .081*brake;
			cut = -.59*windup + .47*swing - .37*drive + .35*trail;
			roll += .29*windup - .41*swing;
			pierce = .48*swing + .11*drive;
			reach.y = .225*aim;
			draw+=cross_cut*(-.593*approach+.142*swing);
			roll+=cross_cut*(-.631*approach+.421*swing);
			cut+=cross_cut*(-.64*approach+.514*swing);
			// A shield stops the slash high, kicking the wrist back up
			// instead of tracing the entire unopposed follow-through.
			draw+=deflect*(.624*drive+.738*rebound+.388*swing);
			cut-=deflect*(.399*rebound+.232*swing);
			pierce-=deflect*(.351*drive+.202*swing+.08*rebound);
			reach.y+=deflect*.083*rebound;
		} else {
			draw += .21*windup + .16*swing + .56*shield;
			roll += .11*swing-.083*shield;
			cut = .44*swing-.36*shield;
			reach.x = .18*swing-.278*shield;
			pierce = .249*shield-.154*swing;
		}
		// A second hinge at the wrist lets each glove and weapon lag
		// the leading forearm while keeping a solid grip at contact.
		float wrist = (.166*windup-.156*trail-.108*flash+.17*land-.23*air)*UV2.y;
		if (kind == 2 || kind == 5 || kind == 15) wrist *= .18;
		rot(VERTEX.yz, NORMAL.yz, vec2(.677+saddle,-.28), wrist);
		draw += .33*air - .21*land + .16*flash*(1.-guard);
		roll += side*(.55*fall+.39*air-.13*land);
		cut += side*(.4*fall+.45*air);
		draw += .18*stagger*side-.12*settle+folded*(.389+.137*side);
		if(right && kind!=1 && kind!=5 && kind!=7) {
			draw -= .271*settle;
			reach.y -= .086*settle;
		}
		reach.x += side*.087*folded;
		if(!right && (kind==0 || kind==9)) {
			// Absorb the blow with the elbow, lift the rim, then press
			// back out as the guard envelope decays.
			float check = guard*guard;
			pierce -= .17*check+.089*shield*swing-.085*reply;
			reach.y += .102*shield+.037*reply;
			roll += .073*shield;
		}
		roll-=.156*flinch+.137*side*arrest;
		draw+=.127*side*flinch-.15*arrest+.107*rise;
		cut+=.143*flinch;
		reach.y-=.072*arrest;
		if(right && kind==0) {
			draw+=.394*arrest+.087*settle;
			reach.y+=.141*arrest;
		}
		if(!right && (kind==0 || kind==9))reach.y+=.153*arrest+.079*settle;
		// A restrained opponent recoils with both forearms open. Leave
		// room on the sides of the breastplate for the incoming paws.
		roll += side*.48*held;
		draw += .34*held;
		reach.x += side*.146*held;
		pierce -= .104*held;
		rot(VERTEX.xy, NORMAL.xy, vec2(.31*side,shoulder), roll);
		rot(VERTEX.yz, NORMAL.yz, vec2(shoulder,0), draw + .32*fall);
		rot(VERTEX.xz, NORMAL.xz, vec2(.31*side,0), cut);
		VERTEX += vec3(reach, -pierce) * UV2.y;
		if (opposing) {
			rot(boss.yz,spare,vec2(.677,-.28),wrist);
			rot(boss.xy,spare,vec2(.31,shoulder),roll);
			rot(boss.yz,spare,vec2(shoulder,0.),draw);
			rot(boss.xz,spare,vec2(.31,0.),cut);
			boss += vec3(reach,-pierce);
		}
	}
	if (joint == 24 || joint == 25) {
		float side = joint==24 ? -1. : 1.;
		float wingbeat = .079*sin(4.4*t)+.061*walk+.261*windup-.176*burst;
		rot(VERTEX.xy,NORMAL.xy,vec2(0.,1.28),wingbeat*side);
		rot(VERTEX.xz,NORMAL.xz,vec2(0.,.24),side*(.21*pace+.14*guard+.29*air));
	}
	if (joint == 21) {
		float nock = smoothstep(.09,.23,action)-smoothstep(.43,.46,action);
		VERTEX = vec3(0.,.856,-.336) + (VERTEX - vec3(0.,.856,-.336))*nock;
	}
	if (joint >= 16 && joint <= 18) {
		if (joint < 18) {
			float wing = joint == 16 ? -1. : 1.;
			rot(VERTEX.xy,NORMAL.xy,vec2(wing*.146,1.69),wing*(.35*sin(t*6.6)-.5*windup+.73*swing));
		}
		VERTEX.y += .11 + .09*breath + .34*windup+.15*swing;
		VERTEX.z -= .53*swing;
		rot(VERTEX.xz,NORMAL.xz,vec2(0),.21*sin(3.*t));
	}
	if (joint == 8 || joint == 9) {
		float weight = UV2.y;
		VERTEX.y += (.052*sin(8.4*t - VERTEX.z*6.) + pace*.15 + .18*windup) * weight;
		VERTEX.x += (.11*cos(5.2*t - VERTEX.z*5.) - .25*swing + .16*walk) * weight;
	}
	if(joint==32) {
		float side=sign(rest.x);
		float swing_knot=.14*sin(t*4.86+side)+.49*side*walk+.33*air-.68*trail+.28*rise;
		rot(VERTEX.yz,NORMAL.yz,vec2(.602+saddle,-.132),swing_knot);
		rot(VERTEX.xy,NORMAL.xy,vec2(.299*side,.602+saddle),side*(.15*breath+.25*drive+.63*arrest));
	}
	bool contact = false;
	if (horse && joint >= 10 && joint <= 15) {
		if (joint >= 11 && joint <= 14) {
			contact = true;
			float cycle = mod(phase/3.14159265 + (joint == 11 || joint == 14 ? .0 : 1.),2.);
			float hip_z = joint <= 12 ? .427 : -.316;
			float height = support>=0 ? float(((support>>((14-joint)*5))&31)-16)*.009 : 0.;
			float hoof = 1.-smoothstep(.139,.498,rest.y);
			float fly = sin(3.14159*max(0.,cycle-1.))*pace;
			rot(VERTEX.yz, NORMAL.yz, vec2(.456, hip_z), (joint <= 12 ? .31 : -.41)*air);
			rot(VERTEX.xy,NORMAL.xy,vec2(joint==11 || joint==13 ? -.214:.214,.012),bank.x*hoof);
			rot(VERTEX.yz,NORMAL.yz,vec2(.012,hip_z-.036),bank.y*hoof);
			VERTEX.z += hoof*.432*pace*stride_z(cycle);
			if(cycle<1.)VERTEX.xz+=anchor*hoof;
			VERTEX.y += hoof*(height-.011+.163*fly)+(1.-hoof)*(surge+stoop);
		}
		if (joint == 15) {
			rot(VERTEX.yz, NORMAL.yz, vec2(.73, -.391), .05*breath - .296*windup + .437*swing - .171*pace);
		}
		if(!contact) {
			rot(VERTEX.yz, NORMAL.yz, vec2(.646,0), .064*walk + .047*windup+.097*drive);
			VERTEX.y += stoop;
		}
	} else if (!horse && joint >= 4 && joint <= 7) {
		float side = joint == 4 || joint == 6 ? -1. : 1.;
		float cycle = mod(phase/3.14159265+(side>0. ? 1.:0.),2.);
		float swing_time = max(0.,cycle-1.);
		float lift = sin(3.14159*swing_time)*pace;
		float spread = stance.x*(1.-.72*pace)+.042*aim+.048*guard;
		float lead = stance.y*(1.-pace)+(stance.y>0. ? .087 : -.087)*aim-.062*guard;
		float step_z = .316*pace*stride_z(cycle)+side*lead;
		float tuck = (.31+.24*side+(.43*variation-.215)*side)*fall+(.583+.28*side)*air+(.538-.12*side)*folded;
		rot(VERTEX.yz, NORMAL.yz, vec2(.455,0.),tuck);
		if(joint<=5){
			contact=true;
			float height = support>=0 ? float(((support>>(joint==4 ? 8 : 0))&255)-128)*.0015 : 0.;
			float sole = 1.-smoothstep(.155,.448,rest.y);
			float knee = 1.-smoothstep(.0,.18,abs(rest.y-.29));
			float heel = bank.y-.29*sin(6.28318*swing_time)*lift;
			rot(VERTEX.xz,NORMAL.xz,vec2(.177*side,-.037), -(.11+stance.x)*side);
			rot(VERTEX.xy,NORMAL.xy,vec2(.177*side,.016),bank.x*sole);
			rot(VERTEX.yz,NORMAL.yz,vec2(.016,-.037),heel*sole);
			VERTEX.x += side*spread*sole-.036*weight*(1.-sole);
			VERTEX.z += step_z*sole-knee*(.095*lift+.069*settle+.059*aim);
			if(cycle<1.)VERTEX.xz+=anchor*sole;
			VERTEX.y += (height-.015+.168*lift)*sole+(surge+stoop)*(1.-sole);
		} else {
			rot(VERTEX.yz,NORMAL.yz,vec2(.486,0.),-.69*step_z+.19*lift);
			VERTEX.x += side*spread*.41;
			VERTEX.y += stoop+.032*lift;
		}
	} else {
		float twist = (kind == 2 || kind == 5) ? .09*aim : -.27*windup + .36*swing;
		float lean = .155*windup - .29*swing + .096*brake;
		if (kind == 7) lean = .265*windup-.295*swing-.076*trail;
		if (kind == 1) lean = .088*windup-.19*swing-.082*guard;
		if (kind == 2 || kind == 5) lean = -.068*aim+.21*recoil;
		if (kind == 8) lean = -.141*windup-.296*swing+.107*brake;
		if (kind == 9) {lean=.081*windup-.141*drive; twist=.13*windup-.322*swing;}
		if (kind == 10) lean = .242*windup-.421*drive+.263*trail;
		if (kind == 11) {lean=.133*windup-.083*drive-.093*trail; twist=.077*arc;}
		if (kind == 13) {lean=-.079*aim+.096*armed; twist=.16*walk;}
		if (kind == 14) {
			lean = -.272*load-.098*drive+.464*heave+.104*brake;
			twist = -.077*load+.154*heave;
			VERTEX.y += -.097*load+.115*heave;
			VERTEX.z += -.086*load+.112*heave;
		}
		if (kind == 15) {lean=-.014*aim+.08*burst; twist=-.08*aim;}
		if (kind == 15 || kind == 11 || kind == 9) VERTEX.z += .122*drive+.03*trail;
		float yaw = -.147*walk + twist + .11*trail + .12*guard + .13*prepare-.134*reply-.164*flinch+.25*cross_cut*(approach-rebound);
		float pitch = stance.z*(1.-aim)-.144*pace + lean + .155*flash - (kind==1 ? .09 : .178)*guard - .244*settle + .061*tick-.153*arrest+.126*rise;
		rot(VERTEX.xz, NORMAL.xz, vec2(0), yaw);
		rot(VERTEX.yz, NORMAL.yz, vec2(.48+saddle,0), pitch);
		rot(VERTEX.xy,NORMAL.xy,vec2(0.,.48+saddle),.037*weight+.049*stagger-.123*flinch+.09*arrest*(variation-.5));
		VERTEX.y += kind == 7 ? .12*windup-.083*swing : -.044*windup+.026*swing;
		VERTEX.y += stoop - mass*(.055*drive+.048*trail);
		VERTEX.z += .091*windup - .15*drive - .05*trail;
		if(opposing) {
			// Translate shield and grip together. Limit the boss, without
			// flattening its ornament or shearing the face of a tilted shield.
			if(kind==9) boss.z+=.122*drive+.03*trail;
			rot(boss.xz,spare,vec2(0.),yaw);
			rot(boss.yz,spare,vec2(.48,0.),pitch);
			boss.z+=.091*windup-.15*drive-.05*trail;
			VERTEX.z += clamp(COLOR.b-boss.z,0.,.56)*UV2.y;
		}
		if(horse) VERTEX.y += .039*walk;
	}
	if (!contact) {
		VERTEX.y += surge;
		VERTEX.x -= .036*weight;
	}
	if ((joint==8 || joint==9) && fall>0.) {
		// Let loose ties settle under world gravity after a sideways fall.
		vec3 up = normalize(vec3(MODEL_MATRIX[0].y,MODEL_MATRIX[1].y,MODEL_MATRIX[2].y));
		float clearance = max(0.,dot(VERTEX,up)+.303);
		VERTEX -= up*min(clearance,.49*UV2.y)*fall*(1.-air);
	}
	if (paw) {
		float side = (joint==2 || joint==30) ? -1.:1.;
		vec3 socket = VERTEX;
		float clamp_in = smoothstep(.138,.34,action);
		float release = smoothstep(.64,.74,action)-smoothstep(.74,.977,action);
		vec3 palm = socket + vec3(side*(.118+.06*air+.103*fall),
			-.137+.047*breath-.061*side*walk+.137*air-.123*stagger,
			-.307+.097*side*walk-.111*air+.1*fall);
		float close = 0.;
		if (linked) {
			vec4 target = grip_point(INSTANCE_CUSTOM.x);
			palm=mix(palm,target.xyz+vec3(side*target.w,0.,0.),clamp_in);
			close=clamp_in;
		} else if (released) {
			palm=mix(palm,vec3(side*(.399+.202*release),1.81-.423*release,-.104+.417*release),heave);
			close = 1.-smoothstep(.64,.728,action);
		} else {
			// A resisted throw becomes a low two-handed shove. Compendium
			// actors have no opponent and rehearse this same short action.
			palm += vec3(side*(.062*load-.091*drive),-.065*load+.113*drive,-.38*load-.508*drive-.23*trail);
		}
		if (joint==30 || joint==31) {
			float f = clamp(-rest.z/.55,0.,1.);
			vec3 axis = normalize(palm-socket);
			vec3 vertical = normalize(cross(vec3(1.,0.,0.),axis));
			mat3 sleeve = mat3(cross(axis,vertical),vertical,-axis);
			vec3 elbow = vec3(.115*side,-.083,.052)*sin(f*3.14159);
			VERTEX = mix(socket,palm,f) + sleeve*vec3(rest.xy,0.) + elbow;
			NORMAL = sleeve*NORMAL;
		} else {
			VERTEX = rest - vec3(.509*side,.655,-.294);
			rot(VERTEX.yz,NORMAL.yz,vec2(0.),.077*breath+.74*heave+.21*air-.153*load);
			rot(VERTEX.xz,NORMAL.xz,vec2(0.),-side*(.104+.618*close-.298*release));
			VERTEX += palm;
		}
	}
#ifndef SHADOW_ONLY
	pigment = lacquer * UV2.x * clamp(.69 + VERTEX.y*.34, .66, 1.14) * (1. - .23*fall);
	if (trace) {
		if (window<.001) VERTEX = vec3(0.,.71,0.);
		pigment = lacquer * mix(.83,.24,lag);
		params = vec3(.0,.61,1.39-.926*lag);
	}
#else
	if (trace && window<.001) VERTEX = vec3(0.,.71,0.);
#endif
#ifndef NEAR_CAMERA
	VERTEX+=delta;
#endif
}

#ifndef SHADOW_ONLY
#ifdef NEAR_CAMERA
// A perspective cone rather than a distance test around the camera.
// An arm crossing one head never erases the rest of its owner.
float through(vec3 p,vec4 subject) {
	if(subject.w==0. || p.z<.01 || subject.z-p.z<.49)return 0.;
	vec2 ray=(p.xy*(subject.z/p.z)-subject.xy)/subject.w;
	ray.y*=.74;
	return (1.-smoothstep(.43,1.39,dot(ray,ray)))*smoothstep(.49,1.06,subject.z-p.z);
}
#endif

void fragment() {
#ifdef NEAR_CAMERA
	if(reveal>=0.) {
		vec3 p=vec3(VERTEX.xy,-VERTEX.z);
		float peel=max(reveal,max(through(p,subject_a),through(p,subject_b)));
		// Stationary 4x4 ordered coverage avoids alpha sorting and stipple
		// movement during slow, continuous camera pans.
		ivec2 cell=ivec2(FRAGCOORD.xy);
		int low=((cell.x^cell.y)&1)*2+(cell.y&1);
		int hi=(((cell.x^cell.y)>>1)&1)*2+((cell.y>>1)&1);
		if(peel>(float(low*4+hi)+.5)/16.)discard;
	}
#endif
	// The texel grid belongs to the rigid rest pose. Pixel glints stay
	// on individual lacquer scales when the arm or the helmet moves.
	float fade = 1.-smoothstep(4.5,13.,-VERTEX.z);
	float hash = 0.0;
	vec3 enamel = pigment;
	if (fade > 0.0 || channels.x > 0.0) {
		vec3 cell = floor(rest*25.);
		hash = fract(dot(cell, vec3(.431,.756,.341)));
		if (fade > 0.0) {
			float fleck = step(.89,hash)*.184 - step(hash,.13)*.187;
			float rows = step(2.9,mod(cell.y,4.)) * .094;
			enamel = pigment * (1.+fade*(fleck-rows));
			enamel += fade * params.x * step(.95,hash) * vec3(.281,.219,.124);
		}
	}
	// Keep black faceplates and the two regimental colours visible under
	// simultaneous hits and rime. The glints pick out grazing facets, and
	// colour at the centre follows the local lacquer instead of bleaching it.
	float rim = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
	float edge = rim*rim;
	float value = max(enamel.r,max(enamel.g,enamel.b));
	float mask = smoothstep(.012,.16,value);
	// A fine gold lip and irregular brushwork respond to the actual facet
	// angle. Attenuate at distance to keep a marching formation readable.
	float polished = params.x>.2 ? 1. : 0.;
	float grain = fade*mask;
	enamel += grain*polished*edge*vec3(.119,.085,.043);
	enamel *= 1.+grain*edge*.19;
	float frost = channels.x*mask*(.042+.32*edge+.153*step(.943,hash));
	vec3 cold = enamel * vec3(.67,1.,1.21) + vec3(.034,.382,.78)*value;
	ALBEDO = mix(enamel, cold, frost);
	METALLIC = params.x;
	ROUGHNESS = params.y+grain*(hash-.5)*(.132+.094*polished);
	EMISSION = pigment * params.z + enamel * flash * vec3(.35,.24,.21);
	EMISSION += grain*edge*enamel*(.104+.185*polished);
	EMISSION += vec3(.177,.073,.021)*flash*mask*(.083+edge);
	EMISSION += frost * vec3(.093,.338,.51) + channels.z * vec3(.22,.073,.009)*mask;
	EMISSION += channels.y * params.x * vec3(.48,.25,.062);
	// Colour on grazing bevels remains legible after a fall on obsidian
	// and in the blue half of the ice arena. Keep the mask itself dark.
	vec3 rim_tint=mix(vec3(.91,.256,.061),vec3(.076,.692,1.),allegiance.x);
	EMISSION+=rim_tint*(edge*.22+.026)*allegiance.y*(.28+.72*mask);
}
#else
void fragment() {}
#endif







