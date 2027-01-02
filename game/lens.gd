extends Camera3D
const B=preload("res://sim/battle.gd")
var at:=Vector3.ZERO
var aim:=Vector3.ZERO
var az:=0.
var pitch:=.73
var zoom:=49.
var yaw:=0.
var tilt:=.73
var distance:=49.
var shake:=0.
var dof:=CameraAttributesPractical.new()
var t:=0.
var director_cut:=-1
var freeze_controls:=false
var subject:=-1
var next_search:=0.
var extra_height:=0.
var impact:=Vector2.ZERO
var last_sample:=-10
var midpoint:=Vector2.ZERO
var extreme_a:=Vector2.ZERO
var extreme_b:=Vector2.ZERO
var filming:=false
var duet:Array=[]
var duet_end:=-1
var rest_until:=-1
var anchor:=Vector2.ZERO
var anchor_tick:=-1
var action_yaw:=0.
var action_tilt:=.39
var close_cut:=false
var handoff_start:=-1.
var handoff_from:=Vector3.ZERO
var handoff_pose:=Vector3.ZERO
var handoff_span:=0.

func unhook()->void:
	handoff_start=-1.
	duet=[]
	duet_end=-1
	rest_until=-1
	close_cut=false
	anchor_tick=-1

func catch_action(sim,e:Dictionary)->void:
	if sim.tick<rest_until or e.actor<0 or e.victim<0 or e.actor>=sim.units.size() or e.victim>=sim.units.size() or sim.alive[0]+sim.alive[1]>120:return
	handoff_start=-1.
	duet=[e.actor,e.victim]
	duet_end=sim.tick+57
	rest_until=sim.tick+157
	var a=sim.units[e.actor]
	var obstacles:Array[Vector3]=[]
	for u:B.Unit in sim.units:
		if u.hp>0. and u.uid not in duet and u.pos.distance_squared_to(a.pos)<83.:
			obstacles.append(Vector3(u.pos.x,u.pos.y,u.lift+(2.65 if u.kind in [7,14] else 1.82)))
	var path:=[]
	for k in 3:
		var t0:float=[.38,.75,1.06][k]
		var landing:Vector2=a.pos-a.dir*[1.55,3.65,5.4][k]
		var bodies:Array[Vector3]=[]
		for u:B.Unit in sim.units:
			if u.uid in duet or u.hp<=0. or u.pos.distance_squared_to(landing)>100.:continue
			var loc:=u.pos+u.vel.limit_length(3.2)*t0
			bodies.append(Vector3(loc.x,loc.y,u.lift+(2.75 if u.kind in [7,14] else 1.83)))
		path.append({"spot":landing,"eye":[2.65,1.94,.86][k],"actors":bodies})
	distance=6.9
	vantage(obstacles,sim,a.pos,a.dir,1.24,path)
	if obstacles.size()>10:tilt=maxf(tilt,.44)
	follow_pair(sim,duet)
	if at.distance_to(aim)>3. or absf(angle_difference(az,yaw))>.84:snap()

func follow_pair(sim,ids:Array)->void:
	if ids.size()<2 or ids[0]<0 or ids[1]<0 or ids[0]>=sim.units.size() or ids[1]>=sim.units.size():return
	var a=sim.units[ids[0]]
	var b=sim.units[ids[1]]
	var arc:float=maxf(b.lift,a.lift)
	var span:float=a.pos.distance_to(b.pos)
	var release:=smoothstep(2.2,6.4,span)
	var landing:=release*(1.-smoothstep(.1,1.34,arc))
	var mid:Vector2=a.pos.lerp(b.pos,.51+release*.26+landing*.16)
	distance=clampf(4.6+span*(.52-.35*release)+arc*.57+smoothstep(25.,203.,sim.units.size())*2.-landing*.64,4.9,16.)
	extra_height=.07+arc*.51-.32*landing
	aim=Vector3(mid.x,1.+extra_height,mid.y)
	clear_path(sim,mid)

func punch(at_pos:Vector2,force:float)->void:
	if force>shake:
		shake=force
		impact=(Vector2(at.x,at.z)-at_pos).normalized()


func _ready()->void:
	current=true
	near=.085
	far=280.
	attributes=dof

func reset(deploy:bool,immediate:=false)->void:
	unhook()
	yaw=0.
	tilt=.84 if deploy else .64
	distance=42. if deploy else 41.
	aim=Vector3(0,.22,2.5 if deploy else 0.)
	shake=0.
	subject=-1
	director_cut=-1
	next_search=0.
	last_sample=-10
	extra_height=0.
	if immediate:snap()

func snap() -> void:
	az=yaw
	pitch=tilt
	zoom=distance
	at=aim

func stage(mode:String,clock:float,kind:int,ground:Callable,_spin:float) -> void:
	shake=0.
	if mode=="home":
		yaw=-.075+sin(clock*.15)*.14
		tilt=.177+sin(clock*.21)*.019
		distance=3.6+.15*cos(clock*.22)
		aim=Vector3(-11.09,ground.call(-9.1,6.)+.95,6.)
	else:
		yaw=0.
		tilt=.17
		distance=4.38 if kind in [7,14] else (3.65 if kind in [3,9,10,11,15] else 3.16)
		aim=Vector3(-10.+.49*distance,ground.call(-10.,6.)+(1.09 if kind in [7,14] else .9),6.)

	snap()

func wheel(inward:bool,point:Vector2)->void:
	var desired:=clampf(distance*(.863 if inward else 1.16),3.3,71.)
	if inward and point.is_finite():
		var gap:=(1.-desired/distance)*.9
		aim.x=lerpf(aim.x,point.x,gap)
		aim.z=lerpf(aim.z,point.y,gap)
	distance=desired

func pan(v:Vector2)->void:
	aim+=Vector3(v.x,0,v.y).rotated(Vector3.UP,yaw)
	aim.x=clampf(aim.x,-24.,24.)
	aim.z=clampf(aim.z,-14.,14.)
func rotate_by(delta:Vector2)->void:
	yaw-=delta.x*.0055
	tilt=clampf(tilt+delta.y*.004,.095,1.52)

func controls(dt:float)->bool:
	var dir:=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	var turn:=float(Input.is_key_pressed(KEY_Q))-float(Input.is_key_pressed(KEY_E))
	if freeze_controls or (dir.length_squared()==0 and turn==0):return false
	yaw+=turn*dt*1.55
	pan(dir.normalized()*maxf(distance*.56,5.)*dt*(2. if Input.is_key_pressed(KEY_SHIFT) else 1.))
	return true

func clear_path(sim,spot:Vector2)->void:
	var view:=Vector2(sin(yaw),cos(yaw))
	for stone in sim.rocks(sim.map_id):
		var v:Vector2=stone-spot
		if view.dot(v)>0. and view.dot(v)<distance and absf(view.cross(v))<2.87:
			tilt=maxf(.53,tilt)
	if absf(spot.y)>10. or absf(spot.x)>20.:tilt=maxf(.39,tilt)

# For replay, inspect both sides of the action at the actual hit frame.
# A large foreground helmet is worse than a steeper camera, a rock worse still.
func vantage(actors:Array,sim,center:Vector2,direction:Vector2,height_goal:float,travel:Array=[])->void:
	var price:=INF
	var angle:=yaw
	var inclination:=tilt
	for m in 12:
		var turn:=TAU*m/12.
		var view:=Vector2(sin(turn),cos(turn))
		var across:=absf(view.dot(direction))
		if not travel.is_empty() and across>.76:continue
		var base_cost:=across*(.91 if travel.is_empty() else 3.1)+(1.-cos(turn))*.32
		if absf(center.x+view.x*distance)>26.:base_cost+=1.2
		if absf(center.y+view.y*distance)>15.5:base_cost+=1.2
		for j in 3:
			var lift:=clampf(.225+j*.185+smoothstep(120.,385.,sim.units.size())*.13,.19,.82)
			if not travel.is_empty() and actors.size()>12:lift=maxf(lift,.42)
			var cost:=base_cost+.32*j
			for p in sim.rocks(sim.map_id):
				var delta:Vector2=p-center
				var z:=view.dot(delta)
				if z>0. and z<distance+1. and absf(view.cross(delta))<2.1 and z*tan(lift)+height_goal<3.2:cost+=3.8
			for actor in actors:
				var dir:=Vector2(actor.x,actor.y)-center
				var d:=view.dot(dir)
				if d<=.89 or d>distance:continue
				var clearance:float=actor.z-height_goal-d*tan(lift)
				if clearance<-.19:continue
				var side:=absf(view.cross(dir))
				if side>1.68:continue
				cost+=(1.68-side)*(.44+clearance)
			# A clear line at release may run into a helmet by the landing.
			for frame in travel:
				for body in frame.actors:
					var delta:=Vector2(body.x,body.y)-Vector2(frame.spot)
					var z:=view.dot(delta)
					if z<=.69 or z>distance or absf(view.cross(delta))>1.05:continue
					if body.z>frame.eye+z*tan(lift)-.1:cost+=.79
			if cost<price:
				price=cost
				angle=turn
				inclination=lift
	yaw=angle
	tilt=inclination

func acquire(sim,center:Vector2,close:=false)->int:
	var best:=-1.e6
	var found:=-1
	for u:B.Unit in sim.units:
		if u.hp<=0. or u.target<0 or u.target>=sim.units.size():continue
		var enemy:B.Unit=sim.units[u.target]
		if enemy.team==u.team or enemy.hp<=0.:continue
		var gap:float=u.pos.distance_to(enemy.pos)
		var score:float=14.-absf(gap-u.reach)*.9
		if u.reach>7. and gap>8.:score-=2.
		if absf(u.pos.y)>11.6 or absf(u.pos.x)>20.:score-=4.6
		score-=u.pos.distance_to(center)*.33
		if u.kind in [7,14,10,3,13,8]:score+=4.
		if u.charging or u.lift>.3:score+=5.
		if u.action>.32:score+=4.
		if u.cooldown<.35:score+=2.
		# Favor a readable outer edge instead of filming from inside the ranks.
		score+=clampf(u.pos.y*.19,-1.,1.4)
		if close:
			# Pick the leading edge where both opponents can be read side by side.
			score-=absf(u.pos.y-6.4)*1.02+maxf(.0,gap-2.65)*1.8
			if u.reach>5.:score-=4.
			if u.kind==7:score+=2.
			if gap<3.1:score+=4.
			if anchor_tick>=0:score-=u.pos.distance_to(anchor)*2.6
		if u.uid==subject:score+=4.8
		if score>best:
			best=score
			found=u.uid
	return found

func automatic(sim,clock:float)->void:
	var leaving_pair:=false
	if not duet.is_empty():
		if sim.tick<=duet_end and sim.tick>=duet_end-57 and maxi(duet[0],duet[1])<sim.units.size():
			follow_pair(sim,duet)
			return
		leaving_pair=sim.tick>duet_end
		duet=[]
		director_cut=-1
		anchor_tick=-1
	var key:=int(clock/5.65)
	var cut:=key!=director_cut
	var n:int=sim.alive[0]+sim.alive[1]
	var density:=smoothstep(85.,390.,float(n))
	var arc:=fmod(clock,5.65)/5.65
	if n<=0:return
	# Army envelopes change on the fixed-step clock. Reuse them on the
	# intervening rendered frames, including slow motion and pause.
	if cut or sim.tick<last_sample or sim.tick-last_sample>=3:
		last_sample=sim.tick
		if sim.has_summary:
			midpoint=sim.live_center
			extreme_a=sim.live_min
			extreme_b=sim.live_max
		else:
			midpoint=Vector2.ZERO
			extreme_a=Vector2(30,18)
			extreme_b=-extreme_a
			for u:B.Unit in sim.units:
				if u.hp<=0.:continue
				midpoint+=u.pos
				extreme_a=extreme_a.min(u.pos)
				extreme_b=extreme_b.max(u.pos)
			midpoint/=n
	var center:=midpoint
	var radius:=clampf((extreme_b-extreme_a).length()*.54,3.,30.)
	close_cut=key%2==1 and n>=20
	if cut:anchor_tick=-1
	if cut or clock>=next_search or subject>=sim.units.size():
		subject=acquire(sim,center,close_cut)
		next_search=clock+(2.47 if close_cut else 1.95)
	var spot:=center
	var offset:=.0
	if subject>=0:
		var a=sim.units[subject]
		spot=a.pos
		offset=clampf(a.lift*.51,.0,1.45)
		if a.target>=0 and a.target<sim.units.size():
			var target=sim.units[a.target]
			spot+=(target.pos-a.pos).limit_length(4.)*.45
			offset=maxf(offset,clampf(target.lift*.45,.0,1.3))
	var span:=1.-smoothstep(3.,16.,radius)
	match key%4:
		0:
			spot=center.lerp(spot,smoothstep(.45,1.,arc)*.73)
			yaw=-.51+arc*.71
			tilt=.63-.31*arc
			distance=lerpf(maxf(23.,radius*1.34),11.8,arc)-span*3.
		1:
			yaw=.38-arc*.75
			tilt=.245+arc*.14
			distance=8.9+arc*1.55
		2:
			spot=extreme_a.lerp(extreme_b,.5).lerp(center,.37)
			yaw=-.72+arc*.71
			tilt=.76+.18*sin(PI*arc)
			distance=maxf(13.,radius*1.46)+arc*4.
		3:
			tilt=.34-.134*arc
			distance=11.4-arc*4.4
			yaw=.155+arc*.71
	if n<8:
		distance=minf(distance,7.8+radius*.73)
		tilt=minf(tilt,.57)
	distance=maxf(distance,lerpf(6.8,19.8,density))
	tilt=maxf(tilt,lerpf(.2,.54,density))
	extra_height=offset if key%2==1 else 0.
	if close_cut and subject>=0:
		if anchor_tick<0:
			anchor=spot
			anchor_tick=sim.tick
			var flank:B.Unit=sim.units[subject]
			# Cross the line only at a cut. Do not orbit the inside of a crowd.
			action_yaw=clampf(-flank.dir.y*.53,-.42,.42)
			if absf(anchor.y)>6.:action_yaw*=.58
			action_tilt=lerpf(.31,.59,smoothstep(35.,460.,n))
			if not sim.rocks(sim.map_id).is_empty():action_tilt=maxf(action_tilt,.49)
		elif sim.tick>anchor_tick:
			anchor+=(spot-anchor).limit_length((sim.tick-anchor_tick)*.103)
			anchor_tick=sim.tick
		spot=anchor
		yaw=action_yaw+.22*(.5-arc)
		tilt=action_tilt+.08*arc
		distance=lerpf(7.15,12.2,density)+1.28*absf(arc-.51)
	var edge:=maxf(smoothstep(7.6,13.2,absf(spot.y)),smoothstep(17.,23.,absf(spot.x)))
	if edge>.0:
		spot=spot.lerp(center,edge*.28)
		tilt=maxf(tilt,.24+.38*edge)
		if spot.y>7.8 and not close_cut:distance=maxf(distance,11.4)
	clear_path(sim,spot)
	aim=Vector3(spot.x,1.+extra_height,spot.y)
	# Keep the landing in view, then pull back through a shared wide shot.
	# Director time stops on pause and is independent of the speed preset.
	var cross_field:=cut and director_cut>=0 and (handoff_start>=0. or at.distance_to(aim)>6.)
	if cross_field or (leaving_pair and at.distance_to(aim)>3.):
		handoff_from=at
		handoff_pose=Vector3(az,pitch,zoom)
		handoff_span=at.distance_to(aim)
		handoff_start=clock
	if handoff_start>=0.:
		var phase:=(clock-handoff_start)/clampf(.64+handoff_span*.047,.86,1.6)
		if phase>=0. and phase<1.:
			var travel:=smoothstep(.12,.91,phase)
			var rise:=sin(PI*phase)
			rise*=rise
			aim=handoff_from.lerp(aim,travel)
			yaw=lerp_angle(handoff_pose.x,yaw,travel)
			tilt=lerpf(handoff_pose.y,tilt,travel)+.22*rise
			distance=lerpf(handoff_pose.z,distance,travel)+minf(handoff_span*.79,17.)*rise
			extra_height*=travel
			director_cut=key
			return
		handoff_start=-1.
	if cut:
		director_cut=key
		if absf(angle_difference(az,yaw))>.88 or at.distance_to(aim)>6. or absf(zoom-distance)>14.:
			snap()

func update(dt:float,ground:Callable,on_stage:bool,quality:int)->void:
	t+=dt
	var rate:=1.-exp(-dt*9.)
	if not on_stage: aim.y=ground.call(aim.x,aim.z)+lerpf(1.03,.18,smoothstep(6.,31.,distance))+extra_height
	at=at.lerp(aim,rate)
	az=lerp_angle(az,yaw,rate)
	pitch=lerpf(pitch,tilt,rate)
	zoom=lerpf(zoom,distance,rate)
	var v:=Vector3(0.,sin(pitch),cos(pitch)).rotated(Vector3.UP,az)
	var bump:=(Vector3(sin(t*72.)*.5,cos(t*61.)*.76,0.)+Vector3(impact.x,0,impact.y)*.6)*shake
	shake=move_toward(shake,0.,dt*.92)
	position=at+v*zoom+bump
	look_at(at,Vector3.UP)
	dof.dof_blur_far_enabled=zoom<15. and quality>0
	dof.dof_blur_far_distance=zoom*1.3
	dof.dof_blur_far_transition=zoom*1.5
	dof.dof_blur_amount=(.083 if on_stage else (.021 if filming else .038))*(1.-smoothstep(9.,15.,zoom))

func pick(mouse:Vector2,ground:Callable)->Vector2:
	var ray:=project_ray_normal(mouse)
	if ray.y>=-.014: return Vector2.INF
	var start:=project_ray_origin(mouse)
	var p:=start-start.y*ray/ray.y
	for i in 3:
		if absf(p.x)>45. or absf(p.z)>46.:return Vector2.INF
		p=start+(ground.call(p.x,p.z)-start.y)*ray/ray.y
	return Vector2(p.x,p.z)
