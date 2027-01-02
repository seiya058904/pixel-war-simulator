extends RefCounted
## A bounded in-memory ring of seek points. A snapshot contains values only,
## including the PRNG stream. Restoring never shares a unit with the verdict.
const B=preload("res://sim/battle.gd")
const Rows=preload("res://game/frame_rows.gd")
const STATS=["alive","damage","healing","kills","rings","charge","launches","collisions","guards","rescues","spent","presence","_arrow_screen","_turtles","_marks","phases","order_points","_orders_state"]
const MAX_FRAMES:=240
var restored_events:Array=[]
var frames:Array[Dictionary]=[]
var recent:Array=[]
var next:=0
var rows:=0
var hits:=0
var worst:=0
var ticks_loaded:=0

# Immutable per-uid static properties (stored once per match, grown on summons).
var _static_n:=0
var _st_i:=PackedInt32Array()
var _st_f:=PackedFloat64Array()
var _st_v:=PackedVector2Array()

# Resting corpses (hp <= 0 and dead_time > 2.5) are packed once and shared across all later checkpoints.
var _fr_slot:=PackedInt32Array()
var _fr_tick:=PackedInt32Array()
var _fr_count:=0
var _fr_i:=PackedInt32Array()
var _fr_f:=PackedFloat64Array()
var _fr_v:=PackedVector2Array()
var _active_scratch:=PackedInt32Array()

func clear()->void:
	frames.clear()
	recent.clear()
	restored_events.clear()
	_static_n=0
	_st_i.clear()
	_st_f.clear()
	_st_v.clear()
	_fr_slot.clear()
	_fr_tick.clear()
	_fr_count=0
	_fr_i.clear()
	_fr_f.clear()
	_fr_v.clear()
	next=0
	rows=0
	hits=0
	worst=0
	ticks_loaded=0

func fork_prefix(dst,before_tick:int)->void:
	dst.clear()
	var max_u:=0
	for f in frames:
		if f.tick>=before_tick:break
		dst.frames.append(f)
		var uc:int=f.u_count
		if uc>max_u:max_u=uc
	if max_u>0:
		var sn:=mini(max_u,_static_n)
		dst._static_n=sn
		dst._st_i=_st_i.slice(0,sn*Rows.STATIC_I)
		dst._st_f=_st_f.slice(0,sn*Rows.STATIC_F)
		dst._st_v=_st_v.slice(0,sn*Rows.STATIC_V)
		dst._fr_slot.resize(sn)
		dst._fr_slot.fill(-1)
		dst._fr_tick.resize(sn)
		dst._fr_tick.fill(0)
		var fr_uids:Array[int]=[]
		for uid in sn:
			var sl:=_fr_slot[uid]
			if sl>=0 and _fr_tick[uid]<before_tick:
				fr_uids.append(uid)
		var fc:=fr_uids.size()
		if fc>0:
			dst._fr_count=fc
			dst._fr_i.resize(fc*Rows.DYN_I)
			dst._fr_f.resize(fc*Rows.DYN_F)
			dst._fr_v.resize(fc*Rows.DYN_V)
			for k in fc:
				var uid:=fr_uids[k]
				var old_sl:=_fr_slot[uid]
				dst._fr_slot[uid]=k
				dst._fr_tick[uid]=_fr_tick[uid]
				var src_i:=old_sl*Rows.DYN_I; var dst_i:=k*Rows.DYN_I
				for j in Rows.DYN_I:dst._fr_i[dst_i+j]=_fr_i[src_i+j]
				var src_f:=old_sl*Rows.DYN_F; var dst_f:=k*Rows.DYN_F
				for j in Rows.DYN_F:dst._fr_f[dst_f+j]=_fr_f[src_f+j]
				var src_v:=old_sl*Rows.DYN_V; var dst_v:=k*Rows.DYN_V
				for j in Rows.DYN_V:dst._fr_v[dst_v+j]=_fr_v[src_v+j]

func ids(list:Array)->PackedInt32Array:
	var n:=list.size()
	var result:=PackedInt32Array()
	result.resize(n)
	for i in n:result[i]=list[i].uid
	return result

func capture(s:B)->void:
	if not s.events.is_empty():recent.append([s.tick,s.events.duplicate()])
	while not recent.is_empty() and recent[0][0]+52<s.tick:recent.pop_front()
	if s.tick<next or s.winner>=0:return
	var start:=Time.get_ticks_usec()
	# Dense checkpoints keep seek latency low; packed arrays cut footprint ~5x.
	var live_n:=s._live.size()
	next=s.tick+(8 if live_n>1500 else (6 if live_n>325 else (12 if live_n>95 else 30)))
	var all_units:=s.units
	var u_count:=all_units.size()
	if u_count>_static_n:
		_st_i.resize(u_count*Rows.STATIC_I)
		_st_f.resize(u_count*Rows.STATIC_F)
		_st_v.resize(u_count*Rows.STATIC_V)
		Rows.pack_static_range(all_units,_static_n,_st_i,_st_f,_st_v)
		_fr_slot.resize(u_count)
		_fr_tick.resize(u_count)
		for uid in range(_static_n,u_count):
			_fr_slot[uid]=-1
			_fr_tick[uid]=0
		_static_n=u_count
	if _active_scratch.size()<u_count:
		_active_scratch.resize(u_count)
	var an:=0
	var cur_tick:=s.tick
	var fr_slot:=_fr_slot
	for uid in u_count:
		if fr_slot[uid]>=0:
			continue
		var u:B.Unit=all_units[uid]
		if u.hp<=0.0 and u.dead_time>2.5:
			var sl:=_fr_count
			_fr_count=sl+1
			if _fr_count*Rows.DYN_I>_fr_i.size():
				var grow:=maxi(_fr_count+32,_fr_count*2)
				_fr_i.resize(grow*Rows.DYN_I)
				_fr_f.resize(grow*Rows.DYN_F)
				_fr_v.resize(grow*Rows.DYN_V)
			Rows.pack_dyn_one(u,sl,_fr_i,_fr_f,_fr_v)
			fr_slot[uid]=sl
			_fr_tick[uid]=cur_tick
			rows+=1
		else:
			_active_scratch[an]=uid
			an+=1
	var active_uids:=_active_scratch.slice(0,an)
	var di:=PackedInt32Array()
	var df:=PackedFloat64Array()
	var dv:=PackedVector2Array()
	if an>0:
		di.resize(an*Rows.DYN_I)
		df.resize(an*Rows.DYN_F)
		dv.resize(an*Rows.DYN_V)
		Rows.pack_dyn_batch(all_units,active_uids,di,df,dv)
		rows+=an
	var sh_n:=s.shots.size()
	var sh_i:=PackedInt32Array()
	var sh_f:=PackedFloat64Array()
	var sh_v:=PackedVector2Array()
	if sh_n>0:
		sh_i.resize(sh_n*Rows.SHOT_I)
		sh_f.resize(sh_n*Rows.SHOT_F)
		sh_v.resize(sh_n*Rows.SHOT_V)
		Rows.pack_shots(s.shots,sh_i,sh_f,sh_v)
	var point:={
		"tick":cur_tick,"time":s.time,"tide":s.high_tide,"state":s._random.state,
		"u_count":u_count,"active":active_uids,"di":di,"df":df,"dv":dv,
		"sh_n":sh_n,"sh_i":sh_i,"sh_f":sh_f,"sh_v":sh_v,"events":recent.duplicate(),
		"live":ids(s._live),"dying":ids(s._dying),"fallen":[ids(s._fallen[0]),ids(s._fallen[1])],"wardens":ids(s._wardens)
	}
	for key in STATS:point[key]=s.get(key).duplicate(true)
	frames.append(point)
	if frames.size()>MAX_FRAMES:
		var compact:Array[Dictionary]=[]
		for i in range(0,frames.size(),2):compact.append(frames[i])
		frames=compact
	worst=maxi(worst,Time.get_ticks_usec()-start)

func fill(dst:Array,pool:Array,source:PackedInt32Array)->void:
	dst.clear()
	for id in source:dst.append(pool[id])

func restore(s:B,goal:int,fx=null)->bool:
	# Caller already initialized the world with this battle's map, seed, rules and plans.
	var lo:=0
	var hi:=frames.size()-1
	var best_idx:=-1
	while lo<=hi:
		var mid:=(lo+hi)>>1
		if frames[mid].tick<=goal:
			best_idx=mid
			lo=mid+1
		else:
			hi=mid-1
	if best_idx<0:return false
	var f:=frames[best_idx]
	if s.tick<=goal and s.tick>=f.tick:return false
	restored_events=f.events.duplicate()
	s._clear_grid()
	s.has_summary=false
	s.trail_uids.clear()
	s.r_tick=-1
	s.r_count=0
	s.tick=f.tick
	s.time=f.time
	s.winner=-1
	s._random.state=f.state
	s.high_tide=f.tide
	for name in STATS:s.set(name,f[name].duplicate(true))
	var u_count:int=f.u_count
	var old_u:=s.units.size()
	s.units.resize(u_count)
	for i in u_count:
		if i>=old_u or not s.units[i]:s.units[i]=B.Unit.new()
	Rows.unpack_static_all(u_count,_st_i,_st_f,_st_v,s.units)
	var f_tick:int=f.tick
	var fr_n:=mini(u_count,_fr_slot.size())
	var fr_slot:=_fr_slot
	var fr_tick:=_fr_tick
	for uid in fr_n:
		var sl:=fr_slot[uid]
		if sl>=0 and fr_tick[uid]<=f_tick:
			Rows.unpack_dyn_one(sl,_fr_i,_fr_f,_fr_v,s.units[uid])
	var active_uids:PackedInt32Array=f.active
	if not active_uids.is_empty():
		Rows.unpack_dyn_batch(active_uids,f.di,f.df,f.dv,s.units)
	s.sync_unit_tables()
	fill(s._live,s.units,f.live)
	fill(s._dying,s.units,f.dying)
	fill(s._wardens,s.units,f.wardens)
	for team in 2:fill(s._fallen[team],s.units,f.fallen[team])
	var sh_n:int=f.sh_n
	if sh_n>0:
		Rows.unpack_shots(sh_n,f.sh_i,f.sh_f,f.sh_v,s.units,s.shots)
	else:
		s.shots.clear()
	s.events.clear()
	if fx:
		fx.clear()
		for step in f.events:
			for e in step[1]:
				if e.type!="order":fx.add_event(e,step[0]*B.STEP)
	hits+=1
	ticks_loaded+=s.tick
	return true
