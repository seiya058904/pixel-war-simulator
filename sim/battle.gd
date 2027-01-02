extends RefCounted

## Deterministic, scene-independent simulation. Call step(1.0 / 30.0) and consume
## events before the next call. Positions are always world (x,z), in metres.
## Stable unit IDs remain valid for the whole match, even after a death or summon.

const Field := preload("res://lands/field.gd")
const Command := preload("res://sim/command.gd")

const ORDER_NAMES := ["自由交锋", "双翼合围", "诱敌反击", "留兵应变"]
const ORDER_HINTS := [
	"各队按布阵时的指令独立迎战。",
	"中军牵制，两翼绕至敌后，再向内夹击。",
	"前队引敌后撤，后队掩护，等追兵靠近再反冲。",
	"后阵留兵，待交锋后增援吃紧的一路。"
]
const ORDER_PHASES := [
	["各自迎战"],
	["待命", "两翼展开", "夹击后阵", "合兵围攻"],
	["待命", "前队诱敌", "掩护后撤", "全军反击"],
	["待命", "后阵待命", "驰援缺口", "合兵追击"]
]

# The model/atlas ID stays on the unit for presentation. Combat looks
# up an ability key on spawn. A variant can reuse an existing skill.
enum Skill {
	SHIELD, PIKE, LONGBOW, CHARGE, RESTORE, MORTAR, LIGHTNING, SLAM,
	DASH, BULWARK, HOOK, DRUM, FROST, FUSE, TOSS, BURST
}
const SPIRIT_KIND := 0
const TYPES := [
	{"ability":Skill.SHIELD, "name":"蟹盾武士", "cost":80, "hp":178, "damage":21, "speed":2.30, "reach":1.52, "interval":1.15,
	 "skill":"合甲", "desc":"正面减伤、挡箭。坚守或护阵时，能用盾弹回落向自己的敌兵。"},
	{"ability":Skill.PIKE, "name":"鹭枪卫", "cost":90, "hp":121, "damage":30, "speed":2.48, "reach":2.85, "interval":1.32,
	 "skill":"拒马", "desc":"长枪隔排刺击，迎面截停冲骑。对骑兵伤害提高 75%。"},
	{"ability":Skill.LONGBOW, "name":"狐弓手", "cost":100, "hp":78, "damage":29, "speed":2.85, "reach":13.5, "interval":1.32,
	 "skill":"追风矢", "desc":"预判走位，边退边射。每第三箭伤害提高 50%。"},
	{"ability":Skill.CHARGE, "name":"獠猪骑", "cost":175, "hp":204, "damage":35, "speed":4.45, "reach":1.95, "interval":1.18,
	 "skill":"破浪突", "desc":"助跑五米，冲飞敌人并撞散邻近阵形。适合绕至后排。"},
	{"ability":Skill.RESTORE, "name":"铃巫", "cost":135, "hp":98, "damage":13, "speed":2.44, "reach":8.6, "interval":1.48,
	 "skill":"引魂铃", "desc":"回复伤兵至多 38 生命，反复受疗效果递减。可借阵亡者唤来一名蟹盾英灵。"},
	{"ability":Skill.MORTAR, "name":"焰筒炮手", "cost":185, "hp":83, "damage":57, "speed":1.92, "reach":16.6, "interval":3.20,
	 "skill":"落星火", "desc":"曲射火弹，轰飞成群敌人。落点固定，难以命中移动的快骑。"},
	{"ability":Skill.LIGHTNING, "name":"雷鳐术士", "cost":200, "hp":107, "damage":36, "speed":2.25, "reach":10.5, "interval":2.06,
	 "skill":"逐潮雷", "desc":"闪电麻痹首敌，最多传导三人。涨潮时击中涉水敌军可传至五人。"},
	{"ability":Skill.SLAM, "name":"巨鲸锤灵", "cost":360, "hp":470, "damage":72, "speed":1.86, "reach":2.45, "interval":2.48,
	 "skill":"撼海", "desc":"重锤砸飞周围敌军，重重落下时还会撞乱后排。抗击退，怕远射。"},
	{"ability":Skill.DASH, "name":"螳刃刺客", "cost":145, "hp":117, "damage":31, "speed":3.68, "reach":1.48, "interval":1.04,
	 "skill":"穿叶", "desc":"突穿战线斩向远程兵。侧后方出手伤害更高，守位时不突袭。"},
	{"ability":Skill.BULWARK, "name":"龟甲卫", "cost":155, "hp":266, "damage":19, "speed":1.97, "reach":1.70, "interval":1.53,
	 "skill":"壁垒", "desc":"正面抗冲锋、钩索，弹回落下的敌兵。为身旁友军分担正面伤害。"},
	{"ability":Skill.HOOK, "name":"蛙钩手", "cost":150, "hp":132, "damage":26, "speed":2.32, "reach":8.0, "interval":2.36,
	 "skill":"回溪钩", "desc":"钩回远敌，近身攻速翻倍。钩到举盾龟卫或巨鲸会反拉自己。"},
	{"ability":Skill.DRUM, "name":"鹿鼓师", "cost":175, "hp":115, "damage":17, "speed":2.46, "reach":8.8, "interval":2.24,
	 "skill":"奔雷鼓", "desc":"鼓声伤敌，同时使身边至多六名同伴加快移动与攻击，减轻控制。"},
	{"ability":Skill.FROST, "name":"冰鹤", "cost":185, "hp":105, "damage":24, "speed":2.48, "reach":7.0, "interval":2.18,
	 "skill":"霜翎", "desc":"扇形寒潮降低敌军移速和攻速。涉水敌人受冻更久，冲锋也会中断。"},
	{"ability":Skill.FUSE, "name":"燧鼠", "cost":105, "hp":61, "damage":91, "speed":3.85, "reach":2.2, "interval":0.52,
	 "skill":"引火", "desc":"近身点燃火药，半秒后自爆。点火后被击败会立刻引爆，远处消灭最稳妥。"},
	{"ability":Skill.TOSS, "name":"熊相扑", "cost":265, "hp":328, "damage":52, "speed":2.28, "reach":1.97, "interval":2.56,
	 "skill":"倒海摔", "desc":"把对手抛到身后，配合盾手反弹。遇到巨鲸只能推开。"},
	{"ability":Skill.BURST, "name":"风鸢弩", "cost":195, "hp":96, "damage":21, "speed":2.88, "reach":11.7, "interval":1.68,
	 "skill":"三连弩", "desc":"短时间连射三弩，可转向新目标。远处怕炮火，正面怕重盾。"},
]

const STEP := 1.0 / 30.0
const BELL_RADIUS := 4.2
const SURGE_RADIUS := 5.6
const ROCK_RADIUS := 1.65
const HALF_SIZE := Vector2(24, 14)
const RADIUS := [0.48, 0.44, 0.41, 0.62, 0.44, 0.49, 0.47, 0.82, 0.41, 0.62, 0.48, 0.50, 0.48, 0.42, 0.73, 0.46]
const SWING := [0.63, 0.57, 0.50, 0.50, 0.63, 0.85, 0.59, 1.00, 0.48, 0.71, 0.73, 0.78, 0.74, 0.96, 0.94, 0.76]
const MASS := [1.10, 1.0, 0.91, 1.39, 0.94, 1.05, 0.97, 2.42, 0.89, 1.76, 1.0, 1.02, 0.93, 0.82, 1.65, 0.94]
const VOLLEY_DELAY := 3

# One cell is wider than any pair of bodies. Padding lets the contact pass
# sample four neighbours without clamping or wrapping across map edges.
const CELL := 2.4
const HALF_CELL := CELL * 0.5
const WIDTH := 24
const HEIGHT := 16
const ORIGIN := Vector2(WIDTH * 0.5, HEIGHT * 0.5)
const NEIGHBOURS := [-WIDTH - 1, -WIDTH, -WIDTH + 1, -1, 0, 1, WIDTH - 1, WIDTH, WIDTH + 1]
const NEIGHBOURS_8 := [-WIDTH, -1, 1, WIDTH, -WIDTH - 1, -WIDTH + 1, WIDTH - 1, WIDTH + 1]
const BELL_R2 := BELL_RADIUS * BELL_RADIUS
const SMALL_R := 0.501
const SMALL_CELL := 1.02
const SMALL_INV := 1.0 / SMALL_CELL
const SMALL_W := 52
const SMALL_H := 32
const SMALL_OX := 26.0
const SMALL_OY := 16.0
const SMALL_TOTAL := SMALL_W * SMALL_H
const LARGE_CELL := 1.66
const LARGE_INV := 1.0 / LARGE_CELL
const LARGE_W := 34
const LARGE_H := 22
const LARGE_OX := 17.0
const LARGE_OY := 11.0
const LARGE_TOTAL := LARGE_W * LARGE_H
const PARALLEL_CONTACTS_THRESHOLD := 450

static var _dmg_table := PackedFloat32Array()
static var _itv_table := PackedFloat32Array()

class Unit:
	var uid: int
	var ability: int
	var kind: int
	var team: int
	var pos: Vector2
	var dir: Vector2
	var vel: Vector2
	var hp: float
	var max_hp: float
	var action: float
	var hit: float
	var lift: float
	var dead_time: float
	var damage: float
	var healing: float
	var kills: int
	var stun: float
	var buff: float
	var stance: int
	var summoned: bool
	var speed: float
	var radius: float
	var reach: float
	var origin: Vector2
	var flank: float
	var bypass: bool
	var target := -1
	var next_look: int
	var cooldown: float
	var walk: Vector2
	var shove: Vector2
	var rise: float
	var separate: Vector2
	var momentum: float
	var charging: bool
	var has_summoned: bool
	var cures: int
	var attacks: int
	var cell: int
	var swing: float
	var sidestep: float
	# Physical response is authoritative, sampled by the animation shader.
	var mass: float
	var guard := 0.0
	var impact_dir := Vector2.ZERO
	var land := 0.0
	var tumble := 0.0
	var frost := 0.0
	var rally := 0.0
	var armed := 0.0
	var spin_rate := 0.0
	var bounced := false
	var cascade := 0
	var cause := -1
	var owner := -1
	var recover := 0.0
	var protector := -1
	var dash_cd := 0.0
	var bolts := 0
	var next_bolt := 0
	# A grip is a reversible pair of stable IDs. No pointers are retained in
	# saved frames, including during an interrupted lift.
	var grip := -1
	var held_by := -1
	var grip_origin := Vector2.ZERO
	var hoist := 0.0
	var threw := false
	var sway := 0.0
	var squad := 0

class Shot:
	var team: int
	var kind: int
	var pos: Vector2
	var dir: Vector2
	var height: float
	var vy: float
	var source: Unit
	var start: Vector2
	var end: Vector2
	var elapsed: float
	var duration: float
	var arc: float
	var damage: float

const GRID_TOTAL := WIDTH * HEIGHT
const SUB_TOTAL := GRID_TOTAL * 4
const PARALLEL_ACQUIRE_THRESHOLD := 300

var units: Array[Unit] = []
var shots: Array[Shot] = []
var events: Array[Dictionary] = []
var time := 0.0
var winner := -1
var alive: Array[int] = [0, 0]
var damage: Array[float] = [0.0, 0.0]
var healing: Array[float] = [0.0, 0.0]
var kills: Array[int] = [0, 0]
var rings: Array[int] = [0, 0]
var charge: Array[float] = [0.0, 0.0]
var launches: Array[int] = [0, 0]
var collisions: Array[int] = [0, 0]
var guards: Array[int] = [0, 0]
var rescues: Array[int] = [0, 0]
var spent: Array[float] = [0.0, 0.0]
var presence: Array[int] = [0, 0]
# Composable sandbox modifiers. Default zero preserves the trial rules.
const PERMANENT_TIDE := 1
const HEAVY_IMPACT := 2
const DOUBLE_HEALTH := 4
const SILENT_BELL := 8
var rules := 0
var high_tide := false
var tick := 0
var map_id := 0
var seed_value := 0
var orders: Array[int] = [0, 0]
var phases: Array[int] = [0, 0]
var order_points: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _orders_state: Array[Dictionary] = [{}, {}]

# One millimetre of slack covers the precision of cell-centre arithmetic.
var _max_radius := 0.0
var _shear: float
var _ford: Vector4
var _stones: Array[Vector2]
var _random := RandomNumberGenerator.new()
var _live: Array[Unit] = []
var _dying: Array[Unit] = []
var _fallen: Array[Array] = [[], []]
var _new_spirits: Array[Unit] = []
var _near: Array[Unit] = []

# Flat CSR 4-quadrant coarse grid (384 cells x 4 sub-quadrants = 1536 sub-cells).
# Pure PackedArrays enable lock-free parallel WorkerThreadPool target acquisition.
var _g_centre := PackedVector2Array()
var _g_cx := PackedFloat32Array()
var _g_cy := PackedFloat32Array()
var _g_rc := PackedInt32Array()
var _g_bc := PackedInt32Array()
var _g_wounded := PackedByteArray()
var _g_near_mask := PackedByteArray()
var _g_nred := PackedInt32Array()
var _g_nblue := PackedInt32Array()
var _g_has_rocks := PackedByteArray()
var _g_rocks: Array[Array] = []
var _sq_r_cnt := PackedInt32Array()
var _sq_b_cnt := PackedInt32Array()
var _sq_r_off := PackedInt32Array()
var _sq_b_off := PackedInt32Array()
var _sq_r_cur := PackedInt32Array()
var _sq_b_cur := PackedInt32Array()
var _sq_rids := PackedInt32Array()
var _sq_bids := PackedInt32Array()
var _used_cells := PackedInt32Array()
var _red_cells := PackedInt32Array()
var _blue_cells := PackedInt32Array()
var _live_uid := PackedInt32Array()
var _live_sub := PackedInt32Array()

# Read-only per-tick summary produced during _rebuild() for O(1) camera & VFX queries.
var has_summary := false
var live_center := Vector2.ZERO
var live_min := Vector2.ZERO
var live_max := Vector2.ZERO
var trail_uids := PackedInt32Array()

# Pre-packed pure-PackedArray render snapshot (populated on BattleQueue view slots for lock-free WorkerThreadPool Army.sync).
var r_tick := -1
var r_count := 0
var r_pos := PackedVector2Array()
var r_dir := PackedVector2Array()
var r_vel := PackedVector2Array()
var r_shove := PackedVector2Array()
var r_impact := PackedVector2Array()
var r_grip_origin := PackedVector2Array()
var r_hp := PackedFloat32Array()
var r_dead := PackedFloat32Array()
var r_lift := PackedFloat32Array()
var r_rise := PackedFloat32Array()
var r_action := PackedFloat32Array()
var r_swing := PackedFloat32Array()
var r_hit := PackedFloat32Array()
var r_guard := PackedFloat32Array()
var r_land := PackedFloat32Array()
var r_sway := PackedFloat32Array()
var r_tumble := PackedFloat32Array()
var r_spin := PackedFloat32Array()
var r_hoist := PackedFloat32Array()
var r_held_by := PackedInt32Array()
var r_grip := PackedInt32Array()
var r_target := PackedInt32Array()
var r_attacks := PackedInt32Array()
var r_kind := PackedByteArray()
var r_team := PackedByteArray()
var r_flags := PackedByteArray()
var _u_fx_active := PackedByteArray()
var _slot_fx_dirty := PackedByteArray()

# Static & hot per-uid SoA tables (indexed by uid, refreshed on spawn / _rebuild / _hurt).
var _u_radius := PackedFloat32Array()
var _u_mass := PackedFloat32Array()
var _u_ability := PackedInt32Array()
var _u_team := PackedInt32Array()
var _u_reach := PackedFloat32Array()
var _u_inv_max_hp := PackedFloat32Array()
var _u_wound_hp := PackedFloat32Array()
var _u_is_large := PackedByteArray()
var _u_alive := PackedByteArray()
var _u_hp_ratio := PackedFloat32Array()
var _u_pos := PackedVector2Array()
var _u_stance := PackedInt32Array()
var _u_origin_y := PackedFloat32Array()
var _u_cell := PackedInt32Array()
var _u_squad := PackedInt32Array()

# Parallel pre-acquire buffers (pure PackedArrays; zero Unit object access on workers).
var _acq_uids := PackedInt32Array()
var _acq_dash := PackedByteArray()
var _acq_out := PackedInt32Array()
var _acq_stamp := PackedInt32Array()
var _acq_n := 0
var _acq_chunks := 1
var _acq_tick := -1

# Two-tier spatial hash for O(N) pairwise separation & cascade contacts (uid-indexed):
# Small tier (r <= 0.501) uses 1.02m cells with 1-ring neighbours & Red-Black row striping.
# Large tier (r > 0.501) uses 1.66m cells for large-large and tight AABB queries into small tier.
var _c_cell := SMALL_CELL
var _c_head := PackedInt32Array()
var _c_used := PackedInt32Array()
var _c_next := PackedInt32Array()
var _s_row_cells: Array[PackedInt32Array] = []
var _s_row_counts := PackedInt32Array()
var _s_row_cas: Array[Array] = []
var _l_head := PackedInt32Array()
var _l_used := PackedInt32Array()
var _l_row_cells: Array[PackedInt32Array] = []
var _l_row_counts := PackedInt32Array()
var _l_row_units: Array[PackedInt32Array] = []
var _l_row_ucounts := PackedInt32Array()
var _l_row_cas: Array[Array] = []
var _l_count := 0
var _ls_phase := 0
var _cx := PackedFloat32Array()
var _cy := PackedFloat32Array()
var _cl := PackedFloat32Array()
var _sx := PackedFloat32Array()
var _sy := PackedFloat32Array()
var _cc := PackedInt32Array()
var _c_count := 0
var _any_cascade := false
var _rock_min_x := INF
var _rock_max_x := -INF
var _rock_min_y := INF
var _rock_max_y := -INF
var _lim_x := 23.1
var _lim_y := 13.1

var _ignited: Array[Unit] = []
var _grips: Array[Unit] = []
var _landed: Array[Unit] = []
var _speeds: Array[float] = []
var _wardens: Array[Unit] = []
var _turtles: Array[int] = [0, 0]
var _marks: Array[int] = [0, 0]
var _arrow_screen: Array[int] = [0, 0]

static func rocks(which: int) -> Array[Vector2]:
	return Field.rocks(which)

static func wet(pos: Vector2, which: int = 0) -> bool:
	return Field.wet(which, pos)

func setup(roster: Array, which: int, random_seed: int, modifiers: int = 0, plans: Array = []) -> void:
	if _dmg_table.is_empty():
		var tcount := TYPES.size()
		_dmg_table.resize(tcount)
		_itv_table.resize(tcount)
		for ti in tcount:
			_dmg_table[ti] = float(TYPES[ti].damage)
			_itv_table[ti] = float(TYPES[ti].interval)
	rules = modifiers & 15
	map_id = which
	seed_value = random_seed
	_stones = rocks(which)
	_ford = Field.FORDS[which]
	_shear = Field.SHEAR[which]
	_random.seed = random_seed
	time = 0.0
	tick = 0
	high_tide = (rules & PERMANENT_TIDE) != 0
	winner = -1
	for stat: Array in [alive, damage, healing, kills, rings, charge, presence, launches, collisions, guards, rescues, spent, _arrow_screen, _turtles, _marks]:
		stat.fill(0)
	units.clear()
	_live.clear()
	_dying.clear()
	_fallen = [[], []]
	_new_spirits.clear()
	events.clear()
	shots.clear()
	_ignited.clear()
	_grips.clear()
	_landed.clear()
	_speeds.clear()
	_wardens.clear()
	_near.clear()
	_clear_grid()
	if _g_cx.size() != GRID_TOTAL:
		_g_centre.resize(GRID_TOTAL)
		_g_cx.resize(GRID_TOTAL)
		_g_cy.resize(GRID_TOTAL)
		_g_rc.resize(GRID_TOTAL)
		_g_bc.resize(GRID_TOTAL)
		_g_wounded.resize(GRID_TOTAL)
		_g_near_mask.resize(GRID_TOTAL)
		_g_nred.resize(GRID_TOTAL)
		_g_nblue.resize(GRID_TOTAL)
		_g_has_rocks.resize(GRID_TOTAL)
		_g_rocks.resize(GRID_TOTAL)
		_sq_r_cnt.resize(SUB_TOTAL)
		_sq_b_cnt.resize(SUB_TOTAL)
		_sq_r_off.resize(SUB_TOTAL)
		_sq_b_off.resize(SUB_TOTAL)
		_sq_r_cur.resize(SUB_TOTAL)
		_sq_b_cur.resize(SUB_TOTAL)
		_g_rc.fill(0)
		_g_bc.fill(0)
		_g_wounded.fill(0)
		_g_near_mask.fill(0)
		_g_nred.fill(-1)
		_g_nblue.fill(-1)
		_sq_r_cnt.fill(0)
		_sq_b_cnt.fill(0)
		for j in HEIGHT:
			for i in WIDTH:
				var idx := i + j * WIDTH
				var cvec := (Vector2(i + 0.5, j + 0.5) - ORIGIN) * CELL
				_g_centre[idx] = cvec
				_g_cx[idx] = cvec.x
				_g_cy[idx] = cvec.y
				_g_rocks[idx] = []
	# Rocks within route range (sqrt(32)) plus the cell half-diagonal.
	for idx in GRID_TOTAL:
		var pr: Array = _g_rocks[idx]
		pr.clear()
		var cpos := Vector2(_g_cx[idx], _g_cy[idx])
		for rock: Vector2 in _stones:
			if cpos.distance_squared_to(rock) < 54.3:
				pr.append(rock)
		_g_has_rocks[idx] = 0 if pr.is_empty() else 1
	_max_radius = RADIUS[SPIRIT_KIND] + 0.001
	for entry: Dictionary in roster:
		var er: float = RADIUS[entry.kind] + 0.001
		if er > _max_radius:
			_max_radius = er
	_lim_x = HALF_SIZE.x - _max_radius - 0.05
	_lim_y = HALF_SIZE.y - _max_radius - 0.05
	_rock_min_x = INF
	_rock_max_x = -INF
	_rock_min_y = INF
	_rock_max_y = -INF
	var rpad := ROCK_RADIUS + _max_radius + 0.05
	for rock: Vector2 in _stones:
		_rock_min_x = minf(_rock_min_x, rock.x - rpad)
		_rock_max_x = maxf(_rock_max_x, rock.x + rpad)
		_rock_min_y = minf(_rock_min_y, rock.y - rpad)
		_rock_max_y = maxf(_rock_max_y, rock.y + rpad)
	trail_uids.clear()
	has_summary = false
	r_tick = -1
	r_count = 0
	live_center = Vector2.ZERO
	live_min = Vector2.ZERO
	live_max = Vector2.ZERO
	_acq_tick = -1
	var rcount := maxi(16, roster.size())
	_ensure_unit_capacity(rcount)
	_acq_stamp.fill(-1)
	_u_fx_active.fill(0)
	for entry: Dictionary in roster:
		_spawn(entry.team, entry.kind, Vector2(entry.x, entry.z), entry.get("stance", 0), false)
	_init_contact_grid()
	for team in 2:
		var plan := int(plans[team]) if team < plans.size() and (plans[team] is int or plans[team] is float) else 0
		orders[team] = plan if plan >= 0 and plan < ORDER_NAMES.size() else 0
		phases[team] = 0
		order_points[team] = Vector2.ZERO
		_orders_state[team] = {}
		if orders[team] != 0 and (orders[team] != Command.RESERVE or alive[team] > 1):
			_orders_state[team] = Command.deploy(units, team, orders[team])
	for i in units.size():
		_u_squad[i] = units[i].squad

func _ensure_unit_capacity(cap: int) -> void:
	if _u_radius.size() >= cap:
		return
	var grow := maxi(cap, maxi(32, _u_radius.size() * 2))
	var old_sz := _u_radius.size()
	_u_radius.resize(grow)
	_u_mass.resize(grow)
	_u_ability.resize(grow)
	_u_team.resize(grow)
	_u_reach.resize(grow)
	_u_inv_max_hp.resize(grow)
	_u_wound_hp.resize(grow)
	_u_is_large.resize(grow)
	_u_alive.resize(grow)
	_u_hp_ratio.resize(grow)
	_u_pos.resize(grow)
	_u_stance.resize(grow)
	_u_origin_y.resize(grow)
	_u_cell.resize(grow)
	_u_squad.resize(grow)
	_sq_rids.resize(grow)
	_sq_bids.resize(grow)
	_live_uid.resize(grow)
	_live_sub.resize(grow)
	_c_next.resize(grow)
	_cx.resize(grow)
	_cy.resize(grow)
	_cl.resize(grow)
	_sx.resize(grow)
	_sy.resize(grow)
	_cc.resize(grow)
	_acq_uids.resize(grow)
	_acq_dash.resize(grow)
	_acq_out.resize(grow)
	_acq_stamp.resize(grow)
	_u_fx_active.resize(grow)
	for i in range(old_sz, grow):
		_acq_stamp[i] = -1
		_u_fx_active[i] = 0

func _init_contact_grid() -> void:
	_c_cell = SMALL_CELL
	if _c_head.size() != SMALL_TOTAL:
		_c_head.resize(SMALL_TOTAL)
		_c_head.fill(-1)
	elif not _c_used.is_empty():
		for ci in _c_used:
			_c_head[ci] = -1
	_c_used.clear()
	if _s_row_cells.is_empty():
		_s_row_cells.resize(SMALL_H)
		_s_row_counts.resize(SMALL_H)
		_s_row_cas.resize(SMALL_H)
		for r in SMALL_H:
			var rc := PackedInt32Array()
			rc.resize(SMALL_W)
			_s_row_cells[r] = rc
			_s_row_cas[r] = []
	_s_row_counts.fill(0)
	if _l_head.size() != LARGE_TOTAL:
		_l_head.resize(LARGE_TOTAL)
		_l_head.fill(-1)
	elif not _l_used.is_empty():
		for ci in _l_used:
			_l_head[ci] = -1
	_l_used.clear()
	if _l_row_cells.is_empty():
		_l_row_cells.resize(LARGE_H)
		_l_row_counts.resize(LARGE_H)
		_l_row_units.resize(LARGE_H)
		_l_row_ucounts.resize(LARGE_H)
		_l_row_cas.resize(LARGE_H)
		for r in LARGE_H:
			var lrc := PackedInt32Array()
			lrc.resize(LARGE_W)
			_l_row_cells[r] = lrc
			var lru := PackedInt32Array()
			lru.resize(32)
			_l_row_units[r] = lru
			_l_row_cas[r] = []
	_l_row_counts.fill(0)
	_l_row_ucounts.fill(0)
	_l_count = 0

func sync_unit_tables() -> void:
	var n := units.size()
	_ensure_unit_capacity(n)
	_acq_tick = -1
	_acq_stamp.fill(-1)
	_u_fx_active.fill(1)
	for i in n:
		var u := units[i]
		var r := u.radius
		_u_radius[i] = r
		_u_mass[i] = u.mass
		_u_ability[i] = u.ability
		_u_team[i] = u.team
		_u_reach[i] = u.reach
		var inv_m := 1.0 / u.max_hp if u.max_hp > 0.0 else 0.0
		_u_inv_max_hp[i] = inv_m
		_u_wound_hp[i] = u.max_hp - 8.0
		_u_is_large[i] = 1 if r > SMALL_R else 0
		_u_alive[i] = 1 if u.hp > 0.0 else 0
		_u_hp_ratio[i] = u.hp * inv_m
		_u_pos[i] = u.pos
		_u_stance[i] = u.stance
		_u_origin_y[i] = u.origin.y
		_u_cell[i] = u.cell
		_u_squad[i] = u.squad

func _spawn(team: int, kind: int, point: Vector2, stance: int, spirit: bool) -> void:
	var u := Unit.new()
	var data: Dictionary = TYPES[kind]
	u.team = team
	u.kind = kind
	u.ability = data.ability
	var uid := units.size()
	u.uid = uid
	u.radius = RADIUS[kind]
	_max_radius = maxf(u.radius + 0.001, _max_radius)
	u.mass = MASS[kind]
	u.pos = _inside(point, u.radius)
	u.origin = u.pos
	u.stance = stance
	u.dir = Vector2.RIGHT if team == 0 else Vector2.LEFT
	u.max_hp = float(data.hp) * (0.55 if spirit else 1.0)
	if rules & DOUBLE_HEALTH:
		u.max_hp *= 2.0
	u.hp = u.max_hp
	u.reach = data.reach
	u.speed = float(data.speed) * _random.randf_range(0.92, 1.08)
	u.cooldown = _random.randf_range(0.0, 0.65)
	u.sidestep = _random.randf_range(-1.0, 1.0)
	u.flank = signf(point.y if absf(point.y) > 0.3 else u.sidestep) * _random.randf_range(9.5, 12.8)
	u.bypass = (stance == 2)
	u.summoned = spirit
	u.buff = 4.0 if spirit else 0.0
	u.swing = SWING[kind]
	if u.reach > 5.0:
		_marks[team] += 1
	if u.ability == Skill.BULWARK:
		_turtles[team] += 1
		_wardens.append(u)
	if u.ability == Skill.SHIELD or u.ability == Skill.BULWARK:
		_arrow_screen[team] += 1
	units.append(u)
	_live.append(u)
	alive[team] += 1
	if uid >= _u_radius.size():
		_ensure_unit_capacity(uid + 16)
	_u_radius[uid] = u.radius
	_u_mass[uid] = u.mass
	_u_ability[uid] = u.ability
	_u_team[uid] = team
	_u_reach[uid] = u.reach
	_u_inv_max_hp[uid] = 1.0 / u.max_hp
	_u_wound_hp[uid] = u.max_hp - 8.0
	_u_is_large[uid] = 1 if u.radius > SMALL_R else 0
	_u_alive[uid] = 1
	_u_hp_ratio[uid] = 1.0
	_u_pos[uid] = u.pos
	_u_stance[uid] = stance
	_u_origin_y[uid] = u.origin.y
	_u_cell[uid] = 0
	_u_squad[uid] = 0
	_acq_stamp[uid] = -1
	_u_fx_active[uid] = 0

## A neutral, one-shot displacement between ticks. The branch owner is used
## for colour only. Do not give either army free damage or collision credit.
func surge(center: Vector2, sign_: int, team: int) -> void:
	if winner >= 0 or absi(sign_) != 1 or not center.is_finite():
		return
	_event("surge", team, -1, center, center, float(sign_))
	for u: Unit in _live:
		if u.hp <= 0.0:
			continue
		var delta := u.pos - center
		var distance := delta.length()
		if distance >= SURGE_RADIUS:
			continue
		var weight := 1.0 - distance / SURGE_RADIUS
		var force := (1.8 + 11.2 * weight) / u.mass
		var normal := delta.normalized() if distance > 0.0001 else u.dir
		if normal.is_zero_approx():
			normal = Vector2.RIGHT if u.team == 0 else Vector2.LEFT
		normal *= sign_
		if u.grip >= 0:
			_drop(u)
		elif u.held_by >= 0:
			_drop(units[u.held_by])
		u.shove = (u.shove * 0.32 + normal * force).limit_length(15.0)
		u.impact_dir = normal
		u.owner = -1
		u.cause = -1
		u.cascade = 0
		u.sway = maxf(u.sway, minf(1.0, force * 0.10))
		u.charging = false
		u.momentum = 0.0
		u.walk = Vector2.ZERO
		u.bolts = 0
		if force > 3.8:
			u.rise = maxf(u.rise, minf(5.8, force * 0.43))
			u.bounced = false
		u.stun = maxf(u.stun, minf(0.43, force * 0.034))
		u.recover = maxf(u.recover, u.stun + 0.32)
		if u.armed <= 0.0:
			u.action = 0.0
			u.threw = false
		if u.uid < _u_fx_active.size():
			_u_fx_active[u.uid] = 1

func step(dt: float = STEP) -> void:
	events.clear()
	if winner >= 0 or dt <= 0.0:
		return
	tick += 1
	time = tick * dt
	if tick % 300 == 0 and not (rules & PERMANENT_TIDE):
		high_tide = not high_tide
		_event("tide", -1, -1, Vector2.ZERO, Vector2.ZERO, float(high_tide))
	_update_fallen(dt)
	_rebuild()
	if (orders[0] != 0 or orders[1] != 0) and tick % Command.PERIOD == 1 and mini(alive[0], alive[1]) > 0:
		_command()
	if (0 < _turtles[0] and _turtles[0] < alive[0]) or (0 < _turtles[1] and _turtles[1] < alive[1]):
		_cover()
	if not (rules & SILENT_BELL):
		_bell(dt)
	_contacts()
	_projectiles(dt)
	var count := _live.size()
	if count >= PARALLEL_ACQUIRE_THRESHOLD and alive[0] > 0 and alive[1] > 0:
		_pre_acquire(dt)
	# Reverse priority every other step. This avoids always resolving one
	# faction's simultaneous strikes first when the roster is grouped by team.
	var reverse := (tick & 1) == 1
	var sudden_death := tick > 3600 and tick % 15 == 0
	# Hoist per-tick / per-map constants for the fused action & movement pass.
	var is_map4 := map_id == 4
	var is_map5 := map_id == 5
	var ford_x := _ford.x
	var ford_y := _ford.y
	var ford_z := _ford.z
	var ford_w := _ford.w
	var shear := _shear
	var wet_mult := 0.49 if high_tide else 0.84
	var drive_x := Field.DRIVE.x
	var drive_y := Field.DRIVE.y
	var rink_x := Field.RINK.x
	var rink_y := Field.RINK.y
	var rmin_x := _rock_min_x
	var rmax_x := _rock_max_x
	var rmin_y := _rock_min_y
	var rmax_y := _rock_max_y
	var lim_x := _lim_x
	var lim_y := _lim_y
	var dt_hit := dt * 4.6
	var dt_land := dt * 3.4
	var dt_guard := dt * 4.0
	var dt_sway_dry := dt * 2.3
	var dt_sway_ice := dt * 1.4
	var dt_acc_dry := dt * 17.0
	var dt_acc_ice := dt * 4.8
	var dt_air_vel := maxf(0.0, 1.0 - dt * 2.4)
	var dt_grav := dt * 16.8
	var drag_air := maxf(0.0, 1.0 - dt * 1.38)
	var drag_ice := maxf(0.0, 1.0 - dt * 1.76)
	var drag_dry := maxf(0.0, 1.0 - dt * 4.9)
	var u_pos := _u_pos
	var u_rad := _u_radius
	var u_ability := _u_ability
	var u_team := _u_team
	var u_reach := _u_reach
	var u_alive := _u_alive
	var g_has_rocks := _g_has_rocks
	var sx_arr := _sx
	var sy_arr := _sy
	var acq_out := _acq_out
	var acq_stamp := _acq_stamp
	var u_fx := _u_fx_active
	var has_pre_acq := _acq_tick == tick
	var live := _live
	var cur_tick := tick
	var ph0 := phases[0]
	var ph1 := phases[1]
	for i in count:
		var u := live[count - i - 1 if reverse else i]
		if u.hp <= 0.0:
			continue
		if sudden_death:
			_hurt(null, u, u.max_hp * 0.035, Vector2.ZERO, 0.0, 0.0, true)
			if u.hp <= 0.0:
				continue
		var uid := u.uid
		var team := u_team[uid]
		var ability := u_ability[uid]
		var buff: float
		var frost: float
		var rally: float
		var lift: float
		var rise: float
		var held_by: int
		var old: Vector2
		if u_fx[uid] == 0 and u.action <= 0.0 and u.bolts <= 0:
			if u.cooldown > 0.0:
				u.cooldown = maxf(u.cooldown - dt, 0.0)
			buff = u.buff
			if buff > 0.0:
				buff = maxf(buff - dt, 0.0)
				u.buff = buff
			if u.dash_cd > 0.0:
				u.dash_cd = maxf(u.dash_cd - dt, 0.0)
			if u.recover > 0.0:
				u.recover = maxf(u.recover - dt, 0.0)
			old = u.pos
			var fast_march := false
			if alive[1 - team] <= 0:
				u.walk = Vector2.ZERO
				fast_march = true
			else:
				if ability == Skill.RESTORE and not u.has_summoned and not _fallen[team].is_empty() and time >= 3.0 and time <= 120.0:
					u.has_summoned = true
					_new_spirits.append(_fallen[team].pop_back())
				var tgt_c := u.target
				if cur_tick >= u.next_look or tgt_c < 0 or u_alive[tgt_c] == 0:
					if has_pre_acq and acq_stamp[uid] == cur_tick:
						var pre_c := acq_out[uid]
						if pre_c >= 0 and u_alive[pre_c] != 0:
							tgt_c = pre_c
						elif pre_c == -1:
							tgt_c = -1
						else:
							tgt_c = _acquire(u)
					else:
						tgt_c = _acquire(u)
					u.target = tgt_c
					u.next_look = cur_tick + (uid % 5 + 1 if cur_tick == 1 else 7 + uid % 6)
				if tgt_c < 0:
					u.walk = Vector2.ZERO
					fast_march = true
				else:
					var vc := u_pos[tgt_c] - old
					var d2c := vc.length_squared()
					var reach_c := u_reach[uid] + maxf(u_rad[tgt_c] - 0.48, 0.0)
					if ability == Skill.TOSS and u_ability[tgt_c] != Skill.SLAM:
						reach_c = 1.78
					var directed_c := (ph0 if team == 0 else ph1) > 0
					if d2c > reach_c * reach_c and not directed_c and u.stance == 0 and ability != Skill.DASH:
						var toward_c := vc / sqrt(d2c)
						var dir_c := toward_c if g_has_rocks[u.cell] == 0 else _route(u, toward_c)
						u.dir = dir_c
						u.walk = dir_c * u.speed
						fast_march = true
					else:
						_act_engage(u, dt, tgt_c, vc, d2c, reach_c, directed_c)
			if fast_march:
				var desired_c := u.walk
				var icy_c := false
				var az_c := absf(old.y)
				var ax_c := absf(old.x - old.y * shear)
				if ax_c >= ford_x and ax_c <= ford_y and az_c <= ford_w and (az_c > ford_z or (is_map4 and az_c == ford_z)):
					desired_c *= wet_mult
				elif is_map4 and ax_c <= drive_x and az_c < drive_y:
					desired_c *= 1.35
				elif is_map5 and absf(old.x) <= rink_x and az_c <= rink_y:
					icy_c = true
				if buff > 0.0:
					desired_c *= 1.17
				u.vel = u.vel.move_toward(desired_c, dt_acc_ice if icy_c else dt_acc_dry)
				var cand_c := old + u.vel * dt
				var six_c := sx_arr[uid]
				var siy_c := sy_arr[uid]
				if six_c != 0.0 or siy_c != 0.0:
					var sep_c := Vector2(six_c, siy_c)
					u.separate = sep_c
					cand_c += sep_c.limit_length(0.29)
				var ccx := cand_c.x
				var ccy := cand_c.y
				if (ccx >= rmin_x and ccx <= rmax_x and ccy >= rmin_y and ccy <= rmax_y) or ccx > lim_x or ccx < -lim_x or ccy > lim_y or ccy < -lim_y:
					u.pos = _inside(cand_c, u_rad[uid])
				else:
					u.pos = cand_c
				u_pos[uid] = u.pos
				if ability == Skill.CHARGE:
					if u.vel.length_squared() > 3.0:
						u.momentum += old.distance_to(u.pos)
					else:
						u.momentum = 0.0
				continue
			old = u.pos
			frost = u.frost
			rally = u.rally
			lift = u.lift
			rise = u.rise
			held_by = u.held_by
		else:
			if u.hit > 0.0:
				u.hit = maxf(u.hit - dt_hit, 0.0)
			rally = u.rally
			frost = u.frost
			if u.cooldown > 0.0:
				var cd_rate := dt
				if rally > 0.0:
					cd_rate *= 1.22
				if frost > 0.0:
					cd_rate *= 0.63
				u.cooldown = maxf(u.cooldown - cd_rate, 0.0)
			buff = u.buff
			if buff > 0.0:
				buff = maxf(buff - dt, 0.0)
				u.buff = buff
			if u.dash_cd > 0.0:
				u.dash_cd = maxf(u.dash_cd - dt, 0.0)
			if frost > 0.0:
				frost = maxf(frost - dt, 0.0)
				u.frost = frost
			if rally > 0.0:
				rally = maxf(rally - dt, 0.0)
				u.rally = rally
			if u.recover > 0.0:
				u.recover = maxf(u.recover - dt, 0.0)
			lift = u.lift
			rise = u.rise
			held_by = u.held_by
			old = u.pos
			if u.armed <= 0.0 and u.stun <= 0.0 and lift <= 0.16 and rise <= 2.7 and held_by < 0 and u.bolts <= 0 and u.action <= 0.0:
				if alive[1 - team] <= 0:
					u.walk = Vector2.ZERO
				else:
					if ability == Skill.RESTORE and not u.has_summoned and not _fallen[team].is_empty() and time >= 3.0 and time <= 120.0:
						u.has_summoned = true
						_new_spirits.append(_fallen[team].pop_back())
					var tgt := u.target
					if cur_tick >= u.next_look or tgt < 0 or u_alive[tgt] == 0:
						if has_pre_acq and acq_stamp[uid] == cur_tick:
							var pre := acq_out[uid]
							if pre >= 0 and u_alive[pre] != 0:
								tgt = pre
							elif pre == -1:
								tgt = -1
							else:
								tgt = _acquire(u)
						else:
							tgt = _acquire(u)
						u.target = tgt
						u.next_look = cur_tick + (uid % 5 + 1 if cur_tick == 1 else 7 + uid % 6)
					if tgt < 0:
						u.walk = Vector2.ZERO
					else:
						var v := u_pos[tgt] - old
						var d2 := v.length_squared()
						var reach := u_reach[uid] + maxf(u_rad[tgt] - 0.48, 0.0)
						if ability == Skill.TOSS and u_ability[tgt] != Skill.SLAM:
							reach = 1.78
						var directed := (ph0 if team == 0 else ph1) > 0
						if d2 > reach * reach and not directed and u.stance == 0 and ability != Skill.DASH:
							var toward_fast := v / sqrt(d2)
							var dir_fast := toward_fast if g_has_rocks[u.cell] == 0 else _route(u, toward_fast)
							u.dir = dir_fast
							u.walk = dir_fast * u.speed
						else:
							_act_engage(u, dt, tgt, v, d2, reach, directed)
							old = u.pos
			else:
				_act_busy(u, dt)
				old = u.pos
				held_by = u.held_by
				lift = u.lift
				rise = u.rise
		if held_by >= 0:
			u_fx[uid] = 1
			continue
		# Fused movement & physics step (reusing local timers & direct contact impulse).
		var desired := u.walk if u.hp > 0.0 else Vector2.ZERO
		var icy := false
		var az := absf(old.y)
		var ax := absf(old.x - old.y * shear)
		if ax >= ford_x and ax <= ford_y and az <= ford_w and (az > ford_z or (is_map4 and az == ford_z)):
			desired *= wet_mult
		elif is_map4 and ax <= drive_x and az < drive_y:
			desired *= 1.35
		elif is_map5 and absf(old.x) <= rink_x and az <= rink_y:
			icy = true
		if buff > 0.0:
			desired *= 1.17
		if frost > 0.0:
			desired *= 0.43
		if rally > 0.0:
			desired *= 1.18
		if u.land > 0.0:
			u.land = maxf(0.0, u.land - dt_land)
		if u.guard > 0.0:
			u.guard = maxf(0.0, u.guard - dt_guard)
		if u.sway > 0.0:
			desired *= 1.0 - 0.55 * u.sway
			u.sway = maxf(0.0, u.sway - (dt_sway_ice if icy else dt_sway_dry))
		var airborne := lift > 0.0 or rise > 0.0
		if airborne:
			u.vel *= dt_air_vel
		else:
			u.vel = u.vel.move_toward(desired, dt_acc_ice if icy else dt_acc_dry)
		var candidate := old + (u.vel + u.shove) * dt
		var six := sx_arr[uid]
		var siy := sy_arr[uid]
		if six != 0.0 or siy != 0.0:
			var sep := Vector2(six, siy)
			u.separate = sep
			candidate += sep.limit_length(0.29)
		var cx := candidate.x
		var cy := candidate.y
		if (cx >= rmin_x and cx <= rmax_x and cy >= rmin_y and cy <= rmax_y) or cx > lim_x or cx < -lim_x or cy > lim_y or cy < -lim_y:
			u.pos = _inside(candidate, u_rad[uid])
		else:
			u.pos = candidate
		u_pos[uid] = u.pos
		if ability == Skill.CHARGE and u.action <= 0.0:
			if u.vel.length_squared() > 3.0 and frost <= 0.0:
				u.momentum += old.distance_to(u.pos)
			else:
				u.momentum = 0.0
		if airborne or u.shove != Vector2.ZERO or u.tumble != 0.0 or u.cascade != 0:
			if u.pos != candidate and u.shove.length_squared() > 3.0:
				var normal := (u.pos - candidate).normalized()
				var speed := -u.shove.dot(normal)
				if speed > 0.0:
					u.shove += normal * speed * 1.24
					if speed >= 4.2 and u.owner >= 0 and winner < 0:
						collisions[u.owner] += 1
						_event("crash", u.owner, u.kind, u.pos, u.pos + normal, speed, u.cause, uid)
						u.land = 0.8
						u.sway = minf(1.0, speed * 0.11)
						u.cascade = 0
			u.shove *= drag_air if airborne else (drag_ice if icy else drag_dry)
			if u.cascade > 0 and not airborne and u.shove.length_squared() < 12.25:
				u.cascade = 0
			if airborne:
				u.rise -= dt_grav
				u.lift = maxf(0.0, u.lift + dt * u.rise)
				if u.spin_rate > 0.0:
					u.tumble = minf(1.0, u.tumble + dt * u.spin_rate)
				if u.lift <= 0.0:
					var landing := -u.rise
					u.rise = 0.0
					if u.spin_rate > 0.0:
						u.spin_rate = 0.0
						u.tumble = 1.0
					if landing > 3.2 and not u.bounced:
						u.land = minf(1.0, landing / 6.1)
						if winner < 0:
							_event("land", team, u.kind, u.pos, u.pos - u.impact_dir, landing, u.cause, uid)
						u.sway = maxf(u.sway, u.land * 0.85)
						if landing >= 5.25 and winner < 0 and u.cascade > 0 and u.cause >= 0:
							var ca := u_ability[u.cause]
							if ca == Skill.TOSS or ca == Skill.SLAM:
								_landed.append(u)
								_speeds.append(landing)
						if landing > 4.5:
							u.bounced = true
							u.rise = landing * (0.30 if icy else 0.24)
							u.shove *= 0.87 if icy else 0.62
					if u.hp > 0.0 and landing > 3.5:
						u.recover = maxf(u.recover, 0.68)
						u.stun = maxf(u.stun, 0.16 * u.land)
			elif u.tumble == 1.0:
				u.tumble = 0.0
			u_fx[uid] = 1
		elif u.hit > 0.0 or u.guard > 0.0 or u.land > 0.0 or u.sway > 0.0 or u.stun > 0.0 or frost > 0.0 or rally > 0.0 or u.armed > 0.0 or u.grip >= 0 or u.charging or u.threw:
			u_fx[uid] = 1
		else:
			u_fx[uid] = 0
		if u.grip >= 0:
			_grips.append(u)
	# Solve each held pair after movement. Reversing combat priority on odd
	# ticks must not give a thrown fighter an extra integration step.
	for bear: Unit in _grips:
		if bear.grip >= 0:
			_lift(bear)
	_grips.clear()
	# Resolve impacts after all movement, never while a bucket is being
	# queried, and before detonating powder that may have been hit here.
	for i in _landed.size():
		_touchdown(_landed[i], _speeds[i])
	_landed.clear()
	_speeds.clear()
	# A fuse may ignite another fuse. Resolve the worklist after all spatial
	# queries so overlapping explosions never invalidate the caller's bucket.
	var bomb := 0
	while bomb < _ignited.size():
		var rat := _ignited[bomb]
		var explosion := _dmg_table[rat.kind] * (1.18 if rat.buff > 0.0 else 1.0)
		_area(rat, rat.pos, 3.56, explosion, "blast", 10.7)
		bomb += 1
	_ignited.clear()
	for fallen: Unit in _new_spirits:
		_spawn(fallen.team, SPIRIT_KIND, fallen.pos, 0, true)
		_event("summon", fallen.team, SPIRIT_KIND, fallen.pos, fallen.pos, 0.0)
	_new_spirits.clear()
	if shots.is_empty() and (alive[0] == 0 or alive[1] == 0):
		winner = 2 if alive[0] == alive[1] else (0 if alive[0] > 0 else 1)

## Let the last casualty fall and the surviving fighters finish their swings
## during the result transition. The match clock, verdict, and scores are frozen.
func settle(dt: float) -> void:
	if winner < 0 or dt <= 0.0:
		return
	var remaining := minf(dt, 0.25)
	while remaining > 0.0:
		var part := minf(remaining, STEP)
		_update_fallen(part)
		for u: Unit in _live:
			if u.hp <= 0.0:
				continue
			u.hit = maxf(0.0, u.hit - part * 4.6)
			u.armed = 0.0
			u.action = maxf(0.0, u.action - part / u.swing)
			if u.action <= 0.0:
				u.threw = false
			u.walk = Vector2.ZERO
			u.separate = Vector2.ZERO
			_move(u, part)
		remaining -= part

func _clear_grid() -> void:
	if _g_rc.size() == GRID_TOTAL:
		var g_rc := _g_rc
		var g_bc := _g_bc
		var g_w := _g_wounded
		var g_nm := _g_near_mask
		var g_nr := _g_nred
		var g_nb := _g_nblue
		var sq_rc := _sq_r_cnt
		var sq_bc := _sq_b_cnt
		for idx in _used_cells:
			g_rc[idx] = 0
			g_bc[idx] = 0
			g_w[idx] = 0
			g_nm[idx] = 0
			g_nr[idx] = -1
			g_nb[idx] = -1
			var sb := idx << 2
			sq_rc[sb] = 0
			sq_rc[sb + 1] = 0
			sq_rc[sb + 2] = 0
			sq_rc[sb + 3] = 0
			sq_bc[sb] = 0
			sq_bc[sb + 1] = 0
			sq_bc[sb + 2] = 0
			sq_bc[sb + 3] = 0
	_used_cells.clear()
	_red_cells.clear()
	_blue_cells.clear()
	for ci in _c_used:
		_c_head[ci] = -1
	_c_used.clear()
	if not _s_row_counts.is_empty():
		_s_row_counts.fill(0)
	for ci in _l_used:
		_l_head[ci] = -1
	_l_used.clear()
	if not _l_row_counts.is_empty():
		_l_row_counts.fill(0)
		_l_row_ucounts.fill(0)
	_l_count = 0

func _rebuild() -> void:
	_clear_grid()
	if _u_radius.size() < units.size():
		sync_unit_tables()
	presence[0] = 0
	presence[1] = 0
	_sx.fill(0.0)
	_sy.fill(0.0)
	trail_uids.clear()
	var n := 0
	var ck := 0
	var lk := 0
	var any_cas := false
	var c_head := _c_head
	var c_next := _c_next
	var c_used := _c_used
	var l_head := _l_head
	var l_used := _l_used
	var s_row_cells := _s_row_cells
	var s_row_counts := _s_row_counts
	var l_row_cells := _l_row_cells
	var l_row_counts := _l_row_counts
	var l_row_units := _l_row_units
	var l_row_ucounts := _l_row_ucounts
	var cx_arr := _cx
	var cy_arr := _cy
	var cl_arr := _cl
	var cc_arr := _cc
	var u_team := _u_team
	var u_wound_hp := _u_wound_hp
	var u_large := _u_is_large
	var u_alive := _u_alive
	var u_pos := _u_pos
	var u_cell := _u_cell
	var g_cx := _g_cx
	var g_cy := _g_cy
	var g_rc := _g_rc
	var g_bc := _g_bc
	var g_w := _g_wounded
	var sq_r_cnt := _sq_r_cnt
	var sq_b_cnt := _sq_b_cnt
	var used_cells := _used_cells
	var live_uid := _live_uid
	var live_sub := _live_sub
	var sum_x := 0.0
	var sum_y := 0.0
	var min_x := 30.0
	var max_x := -30.0
	var min_y := 18.0
	var max_y := -18.0
	for u: Unit in _live:
		var uid := u.uid
		var hp := u.hp
		if hp <= 0.0:
			u_alive[uid] = 0
			continue
		_live[n] = u
		u.separate = Vector2.ZERO
		var point := u.pos
		var px := point.x
		var py := point.y
		u_pos[uid] = point
		sum_x += px
		sum_y += py
		if px < min_x: min_x = px
		if px > max_x: max_x = px
		if py < min_y: min_y = py
		if py > max_y: max_y = py
		var lift := u.lift
		if lift > 0.24 or u.charging:
			trail_uids.append(uid)
		var team := u_team[uid]
		if px * px + py * py <= BELL_R2:
			presence[team] += 1
		var xy := point / CELL + ORIGIN
		var cell_idx := int(xy.x) + int(xy.y) * WIDTH
		u.cell = cell_idx
		u_cell[uid] = cell_idx
		var qi := (1 if px >= g_cx[cell_idx] else 0) | (2 if py >= g_cy[cell_idx] else 0)
		var sub := (cell_idx << 2) | qi
		live_uid[n] = uid
		live_sub[n] = sub
		n += 1
		if g_rc[cell_idx] == 0 and g_bc[cell_idx] == 0:
			used_cells.append(cell_idx)
		if u.held_by < 0:
			cx_arr[uid] = px
			cy_arr[uid] = py
			cl_arr[uid] = lift
			var cas := u.cascade
			cc_arr[uid] = cas
			if cas > 0:
				any_cas = true
			if u_large[uid] == 0:
				var scol := int(px * SMALL_INV + SMALL_OX)
				var srow := int(py * SMALL_INV + SMALL_OY)
				var ci := scol + srow * SMALL_W
				var h := c_head[ci]
				if h < 0:
					c_used.append(ci)
					var rc_row := s_row_counts[srow]
					s_row_cells[srow][rc_row] = ci
					s_row_counts[srow] = rc_row + 1
				c_next[uid] = h
				c_head[ci] = uid
			else:
				lk += 1
				var lcol := int(px * LARGE_INV + LARGE_OX)
				var lrow := int(py * LARGE_INV + LARGE_OY)
				var lci := lcol + lrow * LARGE_W
				var lh := l_head[lci]
				if lh < 0:
					l_used.append(lci)
					var lrc_row := l_row_counts[lrow]
					l_row_cells[lrow][lrc_row] = lci
					l_row_counts[lrow] = lrc_row + 1
				c_next[uid] = lh
				l_head[lci] = uid
				var luc := l_row_ucounts[lrow]
				var lu_arr := l_row_units[lrow]
				if luc >= lu_arr.size():
					lu_arr.resize(luc * 2)
					l_row_units[lrow] = lu_arr
				lu_arr[luc] = uid
				l_row_ucounts[lrow] = luc + 1
			ck += 1
		if hp <= u_wound_hp[uid]:
			g_w[cell_idx] |= 1 << team
		if team == 0:
			g_rc[cell_idx] += 1
			sq_r_cnt[sub] += 1
		else:
			g_bc[cell_idx] += 1
			sq_b_cnt[sub] += 1
	_live.resize(n)
	for d: Unit in _dying:
		if d.dead_time <= 1.0 and d.lift > 0.24:
			trail_uids.append(d.uid)
	has_summary = true
	if n > 0:
		var inv_n := 1.0 / float(n)
		live_center = Vector2(sum_x * inv_n, sum_y * inv_n)
		live_min = Vector2(min_x, min_y)
		live_max = Vector2(max_x, max_y)
	else:
		live_center = Vector2.ZERO
		live_min = Vector2.ZERO
		live_max = Vector2.ZERO
	_c_count = ck
	_l_count = lk
	_any_cascade = any_cas
	# Prefix-sum & scatter live units into contiguous 4-quadrant CSR slices.
	var sq_r_off := _sq_r_off
	var sq_b_off := _sq_b_off
	var sq_r_cur := _sq_r_cur
	var sq_b_cur := _sq_b_cur
	var red_cells := _red_cells
	var blue_cells := _blue_cells
	var r_cur := 0
	var b_cur := 0
	for idx in used_cells:
		var sb := idx << 2
		if g_rc[idx] > 0:
			red_cells.append(idx)
			sq_r_off[sb] = r_cur; sq_r_cur[sb] = r_cur; r_cur += sq_r_cnt[sb]
			sq_r_off[sb + 1] = r_cur; sq_r_cur[sb + 1] = r_cur; r_cur += sq_r_cnt[sb + 1]
			sq_r_off[sb + 2] = r_cur; sq_r_cur[sb + 2] = r_cur; r_cur += sq_r_cnt[sb + 2]
			sq_r_off[sb + 3] = r_cur; sq_r_cur[sb + 3] = r_cur; r_cur += sq_r_cnt[sb + 3]
		if g_bc[idx] > 0:
			blue_cells.append(idx)
			sq_b_off[sb] = b_cur; sq_b_cur[sb] = b_cur; b_cur += sq_b_cnt[sb]
			sq_b_off[sb + 1] = b_cur; sq_b_cur[sb + 1] = b_cur; b_cur += sq_b_cnt[sb + 1]
			sq_b_off[sb + 2] = b_cur; sq_b_cur[sb + 2] = b_cur; b_cur += sq_b_cnt[sb + 2]
			sq_b_off[sb + 3] = b_cur; sq_b_cur[sb + 3] = b_cur; b_cur += sq_b_cnt[sb + 3]
	var sq_rids := _sq_rids
	var sq_bids := _sq_bids
	for k in n:
		var uid := live_uid[k]
		var sub := live_sub[k]
		if u_team[uid] == 0:
			var p := sq_r_cur[sub]
			sq_rids[p] = uid
			sq_r_cur[sub] = p + 1
		else:
			var p := sq_b_cur[sub]
			sq_bids[p] = uid
			sq_b_cur[sub] = p + 1

func _gather(point: Vector2, radius: float, team: int, wound_mask: int = 0) -> void:
	# Caller owns _near until the next gather; no nested queries.
	_near.clear()
	var xy := point / CELL + ORIGIN
	var pad := (radius + 0.4) / CELL
	var x0 := maxi(0, int(xy.x - pad))
	var x1 := mini(WIDTH, int(xy.x + pad) + 1)
	var y0 := maxi(0, int(xy.y - pad))
	var y1 := mini(HEIGHT, int(xy.y + pad) + 1)
	var all_units := units
	var is_red := team == 0
	var g_cnt := _g_rc if is_red else _g_bc
	var g_w := _g_wounded
	var sq_off := _sq_r_off if is_red else _sq_b_off
	var sq_ids := _sq_rids if is_red else _sq_bids
	for j in range(y0, y1):
		var row := j * WIDTH
		for i in range(x0, x1):
			var ci := i + row
			if wound_mask and (g_w[ci] & wound_mask) == 0:
				continue
			var cnt := g_cnt[ci]
			if cnt > 0:
				var off := sq_off[ci << 2]
				for k in range(off, off + cnt):
					_near.append(all_units[sq_ids[k]])

func _cover() -> void:
	# A guard looks for allies once every five ticks. Damage re-checks distance
	# and facing, so leaving cover or flanking immediately breaks the bond.
	var wn := 0
	var all_units := units
	var u_pos := _u_pos
	var u_ability := _u_ability
	var u_alive := _u_alive
	var g_cx := _g_cx
	var g_cy := _g_cy
	var g_rc := _g_rc
	var g_bc := _g_bc
	var sq_r_off := _sq_r_off
	var sq_b_off := _sq_b_off
	var sq_rids := _sq_rids
	var sq_bids := _sq_bids
	var pad := (2.65 + 0.4) / CELL
	for u: Unit in _wardens:
		if u.hp <= 0.0:
			continue
		_wardens[wn] = u
		wn += 1
		var team := u.team
		var uid := u.uid
		if u.stun > 0.0 or u.held_by >= 0 or _turtles[team] == alive[team] or (tick != 1 and (tick + uid) % 5 != 0):
			continue
		var upos := u.pos
		var ux := upos.x
		var uy := upos.y
		var xy := upos / CELL + ORIGIN
		var x0 := maxi(0, int(xy.x - pad))
		var x1 := mini(WIDTH, int(xy.x + pad) + 1)
		var y0 := maxi(0, int(xy.y - pad))
		var y1 := mini(HEIGHT, int(xy.y + pad) + 1)
		var is_red := team == 0
		var g_cnt := g_rc if is_red else g_bc
		var sq_off := sq_r_off if is_red else sq_b_off
		var sq_ids := sq_rids if is_red else sq_bids
		for j in range(y0, y1):
			var row := j * WIDTH
			for i in range(x0, x1):
				var ci := i + row
				var cnt := g_cnt[ci]
				if cnt == 0:
					continue
				var bdx := absf(ux - g_cx[ci]) - HALF_CELL
				var bdy := absf(uy - g_cy[ci]) - HALF_CELL
				if (bdx * bdx if bdx > 0.0 else 0.0) + (bdy * bdy if bdy > 0.0 else 0.0) > 7.0225:
					continue
				var off := sq_off[ci << 2]
				for k in range(off, off + cnt):
					var fid := sq_ids[k]
					if u_alive[fid] == 0 or u_ability[fid] == Skill.BULWARK:
						continue
					var fpos := u_pos[fid]
					var dist2 := fpos.distance_squared_to(upos)
					if dist2 > 7.0225:
						continue
					var friend := all_units[fid]
					var prot := friend.protector
					if prot == uid:
						continue
					if prot >= 0:
						var current := all_units[prot]
						if current.hp > 0.0 and current.held_by < 0 and current.stun <= 0.0 and u_pos[prot].distance_squared_to(fpos) <= dist2:
							continue
					friend.protector = uid
	_wardens.resize(wn)

func _contact_small_row_even(task_idx: int) -> void:
	_contact_small_row(task_idx * 2)

func _contact_small_row_odd(task_idx: int) -> void:
	_contact_small_row(task_idx * 2 + 1)

func _contact_small_row(row: int) -> void:
	var cell_count := _s_row_counts[row]
	if cell_count == 0:
		return
	var row_cells := _s_row_cells[row]
	var c_head := _c_head
	var c_next := _c_next
	var cx_arr := _cx
	var cy_arr := _cy
	var cr_arr := _u_radius
	var cl_arr := _cl
	var cm_arr := _u_mass
	var sx_arr := _sx
	var sy_arr := _sy
	var cc_arr := _cc
	var ct_arr := _u_team
	var any_cas := _any_cascade
	var cas_out: Array = _s_row_cas[row]
	var bot_cut := (float(row + 1) - SMALL_OY) * SMALL_CELL - SMALL_R
	var f0 := 1
	var f1 := SMALL_W - 1
	var f2 := SMALL_W
	var f3 := SMALL_W + 1
	for idx_c in cell_count:
		var ci := row_cells[idx_c]
		var head := c_head[ci]
		var col := ci - row * SMALL_W
		var right_cut := (float(col + 1) - SMALL_OX) * SMALL_CELL - SMALL_R
		var left_cut := (float(col) - SMALL_OX) * SMALL_CELL + SMALL_R
		# 1. Same-cell pairs
		var a := head
		while a >= 0:
			var b := c_next[a]
			if b >= 0:
				var ax := cx_arr[a]
				var ay := cy_arr[a]
				var ar := cr_arr[a]
				var al := cl_arr[a]
				var am := cm_arr[a]
				var asx := sx_arr[a]
				var asy := sy_arr[a]
				while b >= 0:
					var dx := ax - cx_arr[b]
					var dy := ay - cy_arr[b]
					var gap := ar + cr_arr[b]
					var s := dx * dx + dy * dy
					if s < gap * gap and absf(al - cl_arr[b]) <= 1.22:
						if s < 0.000001:
							var ang := 2.4 * (a + b)
							dx = cos(ang) * 0.001
							dy = sin(ang) * 0.001
							s = 0.000001
						var dist := sqrt(s)
						var bm := cm_arr[b]
						var k := (gap / dist - 1.0) * 0.82 / (am + bm)
						var ix := dx * k
						var iy := dy * k
						asx += ix * bm
						asy += iy * bm
						sx_arr[b] -= ix * am
						sy_arr[b] -= iy * am
						if any_cas and (cc_arr[a] > 0 or cc_arr[b] > 0) and ct_arr[a] == ct_arr[b]:
							cas_out.append([a, b, dx, dy, dist])
					b = c_next[b]
				sx_arr[a] = asx
				sy_arr[a] = asy
			a = c_next[a]
		# 2. Right neighbour (ci + 1)
		var hb := c_head[ci + f0]
		if hb >= 0:
			a = head
			while a >= 0:
				var ax := cx_arr[a]
				var ar := cr_arr[a]
				if ax + ar > right_cut:
					var ay := cy_arr[a]
					var al := cl_arr[a]
					var am := cm_arr[a]
					var asx := sx_arr[a]
					var asy := sy_arr[a]
					var b := hb
					while b >= 0:
						var dx := ax - cx_arr[b]
						var gap := ar + cr_arr[b]
						if -dx < gap:
							var dy := ay - cy_arr[b]
							var s := dx * dx + dy * dy
							if s < gap * gap and absf(al - cl_arr[b]) <= 1.22:
								if s < 0.000001:
									var ang := 2.4 * (a + b)
									dx = cos(ang) * 0.001
									dy = sin(ang) * 0.001
									s = 0.000001
								var dist := sqrt(s)
								var bm := cm_arr[b]
								var k := (gap / dist - 1.0) * 0.82 / (am + bm)
								var ix := dx * k
								var iy := dy * k
								asx += ix * bm
								asy += iy * bm
								sx_arr[b] -= ix * am
								sy_arr[b] -= iy * am
								if any_cas and (cc_arr[a] > 0 or cc_arr[b] > 0) and ct_arr[a] == ct_arr[b]:
									cas_out.append([a, b, dx, dy, dist])
						b = c_next[b]
					sx_arr[a] = asx
					sy_arr[a] = asy
				a = c_next[a]
		# 3. Bottom row neighbours (SW, S, SE)
		var h1 := c_head[ci + f1]
		var h2 := c_head[ci + f2]
		var h3 := c_head[ci + f3]
		if h1 >= 0 or h2 >= 0 or h3 >= 0:
			a = head
			while a >= 0:
				var ay := cy_arr[a]
				var ar := cr_arr[a]
				if ay + ar > bot_cut:
					var ax := cx_arr[a]
					var al := cl_arr[a]
					var am := cm_arr[a]
					var asx := sx_arr[a]
					var asy := sy_arr[a]
					if h2 >= 0:
						var b := h2
						while b >= 0:
							var dy := ay - cy_arr[b]
							var gap := ar + cr_arr[b]
							if -dy < gap:
								var dx := ax - cx_arr[b]
								var s := dx * dx + dy * dy
								if s < gap * gap and absf(al - cl_arr[b]) <= 1.22:
									if s < 0.000001:
										var ang := 2.4 * (a + b)
										dx = cos(ang) * 0.001
										dy = sin(ang) * 0.001
										s = 0.000001
									var dist := sqrt(s)
									var bm := cm_arr[b]
									var k := (gap / dist - 1.0) * 0.82 / (am + bm)
									var ix := dx * k
									var iy := dy * k
									asx += ix * bm
									asy += iy * bm
									sx_arr[b] -= ix * am
									sy_arr[b] -= iy * am
									if any_cas and (cc_arr[a] > 0 or cc_arr[b] > 0) and ct_arr[a] == ct_arr[b]:
										cas_out.append([a, b, dx, dy, dist])
							b = c_next[b]
					if h1 >= 0 and ax - ar < left_cut:
						var b := h1
						while b >= 0:
							var dx := ax - cx_arr[b]
							var gap := ar + cr_arr[b]
							if dx < gap:
								var dy := ay - cy_arr[b]
								var s := dx * dx + dy * dy
								if s < gap * gap and absf(al - cl_arr[b]) <= 1.22:
									if s < 0.000001:
										var ang := 2.4 * (a + b)
										dx = cos(ang) * 0.001
										dy = sin(ang) * 0.001
										s = 0.000001
									var dist := sqrt(s)
									var bm := cm_arr[b]
									var k := (gap / dist - 1.0) * 0.82 / (am + bm)
									var ix := dx * k
									var iy := dy * k
									asx += ix * bm
									asy += iy * bm
									sx_arr[b] -= ix * am
									sy_arr[b] -= iy * am
									if any_cas and (cc_arr[a] > 0 or cc_arr[b] > 0) and ct_arr[a] == ct_arr[b]:
										cas_out.append([a, b, dx, dy, dist])
							b = c_next[b]
					if h3 >= 0 and ax + ar > right_cut:
						var b := h3
						while b >= 0:
							var dx := ax - cx_arr[b]
							var gap := ar + cr_arr[b]
							if -dx < gap:
								var dy := ay - cy_arr[b]
								var s := dx * dx + dy * dy
								if s < gap * gap and absf(al - cl_arr[b]) <= 1.22:
									if s < 0.000001:
										var ang := 2.4 * (a + b)
										dx = cos(ang) * 0.001
										dy = sin(ang) * 0.001
										s = 0.000001
									var dist := sqrt(s)
									var bm := cm_arr[b]
									var k := (gap / dist - 1.0) * 0.82 / (am + bm)
									var ix := dx * k
									var iy := dy * k
									asx += ix * bm
									asy += iy * bm
									sx_arr[b] -= ix * am
									sy_arr[b] -= iy * am
									if any_cas and (cc_arr[a] > 0 or cc_arr[b] > 0) and ct_arr[a] == ct_arr[b]:
										cas_out.append([a, b, dx, dy, dist])
							b = c_next[b]
					sx_arr[a] = asx
					sy_arr[a] = asy
				a = c_next[a]

func _contact_large_row_even(task_idx: int) -> void:
	_contact_large_row(task_idx * 2)

func _contact_large_row_odd(task_idx: int) -> void:
	_contact_large_row(task_idx * 2 + 1)

func _contact_large_row(row: int) -> void:
	var cell_count := _l_row_counts[row]
	if cell_count == 0:
		return
	var row_cells := _l_row_cells[row]
	var l_head := _l_head
	var c_next := _c_next
	var cx_arr := _cx
	var cy_arr := _cy
	var cr_arr := _u_radius
	var cl_arr := _cl
	var cm_arr := _u_mass
	var sx_arr := _sx
	var sy_arr := _sy
	var cc_arr := _cc
	var ct_arr := _u_team
	var any_cas := _any_cascade
	var cas_out: Array = _l_row_cas[row]
	var max_r := _max_radius
	var bot_cut := (float(row + 1) - LARGE_OY) * LARGE_CELL - max_r
	var lf0 := 1
	var lf1 := LARGE_W - 1
	var lf2 := LARGE_W
	var lf3 := LARGE_W + 1
	for idx_c in cell_count:
		var ci := row_cells[idx_c]
		var head := l_head[ci]
		var col := ci - row * LARGE_W
		var right_cut := (float(col + 1) - LARGE_OX) * LARGE_CELL - max_r
		var left_cut := (float(col) - LARGE_OX) * LARGE_CELL + max_r
		var a := head
		while a >= 0:
			var b := c_next[a]
			if b >= 0:
				var ax := cx_arr[a]
				var ay := cy_arr[a]
				var ar := cr_arr[a]
				var al := cl_arr[a]
				var am := cm_arr[a]
				var asx := sx_arr[a]
				var asy := sy_arr[a]
				while b >= 0:
					var dx := ax - cx_arr[b]
					var dy := ay - cy_arr[b]
					var gap := ar + cr_arr[b]
					var s := dx * dx + dy * dy
					if s < gap * gap and absf(al - cl_arr[b]) <= 1.22:
						if s < 0.000001:
							var ang := 2.4 * (a + b)
							dx = cos(ang) * 0.001
							dy = sin(ang) * 0.001
							s = 0.000001
						var dist := sqrt(s)
						var bm := cm_arr[b]
						var k := (gap / dist - 1.0) * 0.82 / (am + bm)
						var ix := dx * k
						var iy := dy * k
						asx += ix * bm
						asy += iy * bm
						sx_arr[b] -= ix * am
						sy_arr[b] -= iy * am
						if any_cas and (cc_arr[a] > 0 or cc_arr[b] > 0) and ct_arr[a] == ct_arr[b]:
							cas_out.append([a, b, dx, dy, dist])
					b = c_next[b]
				sx_arr[a] = asx
				sy_arr[a] = asy
			a = c_next[a]
		var hb := l_head[ci + lf0]
		if hb >= 0:
			a = head
			while a >= 0:
				var ax := cx_arr[a]
				var ar := cr_arr[a]
				if ax + ar > right_cut:
					var ay := cy_arr[a]
					var al := cl_arr[a]
					var am := cm_arr[a]
					var asx := sx_arr[a]
					var asy := sy_arr[a]
					var b := hb
					while b >= 0:
						var dx := ax - cx_arr[b]
						var gap := ar + cr_arr[b]
						if -dx < gap:
							var dy := ay - cy_arr[b]
							var s := dx * dx + dy * dy
							if s < gap * gap and absf(al - cl_arr[b]) <= 1.22:
								if s < 0.000001:
									var ang := 2.4 * (a + b)
									dx = cos(ang) * 0.001
									dy = sin(ang) * 0.001
									s = 0.000001
								var dist := sqrt(s)
								var bm := cm_arr[b]
								var k := (gap / dist - 1.0) * 0.82 / (am + bm)
								var ix := dx * k
								var iy := dy * k
								asx += ix * bm
								asy += iy * bm
								sx_arr[b] -= ix * am
								sy_arr[b] -= iy * am
								if any_cas and (cc_arr[a] > 0 or cc_arr[b] > 0) and ct_arr[a] == ct_arr[b]:
									cas_out.append([a, b, dx, dy, dist])
						b = c_next[b]
					sx_arr[a] = asx
					sy_arr[a] = asy
				a = c_next[a]
		var h1 := l_head[ci + lf1]
		var h2 := l_head[ci + lf2]
		var h3 := l_head[ci + lf3]
		if h1 >= 0 or h2 >= 0 or h3 >= 0:
			a = head
			while a >= 0:
				var ay := cy_arr[a]
				var ar := cr_arr[a]
				if ay + ar > bot_cut:
					var ax := cx_arr[a]
					var al := cl_arr[a]
					var am := cm_arr[a]
					var asx := sx_arr[a]
					var asy := sy_arr[a]
					if h2 >= 0:
						var b := h2
						while b >= 0:
							var dy := ay - cy_arr[b]
							var gap := ar + cr_arr[b]
							if -dy < gap:
								var dx := ax - cx_arr[b]
								var s := dx * dx + dy * dy
								if s < gap * gap and absf(al - cl_arr[b]) <= 1.22:
									if s < 0.000001:
										var ang := 2.4 * (a + b)
										dx = cos(ang) * 0.001
										dy = sin(ang) * 0.001
										s = 0.000001
									var dist := sqrt(s)
									var bm := cm_arr[b]
									var k := (gap / dist - 1.0) * 0.82 / (am + bm)
									var ix := dx * k
									var iy := dy * k
									asx += ix * bm
									asy += iy * bm
									sx_arr[b] -= ix * am
									sy_arr[b] -= iy * am
									if any_cas and (cc_arr[a] > 0 or cc_arr[b] > 0) and ct_arr[a] == ct_arr[b]:
										cas_out.append([a, b, dx, dy, dist])
							b = c_next[b]
					if h1 >= 0 and ax - ar < left_cut:
						var b := h1
						while b >= 0:
							var dx := ax - cx_arr[b]
							var gap := ar + cr_arr[b]
							if dx < gap:
								var dy := ay - cy_arr[b]
								var s := dx * dx + dy * dy
								if s < gap * gap and absf(al - cl_arr[b]) <= 1.22:
									if s < 0.000001:
										var ang := 2.4 * (a + b)
										dx = cos(ang) * 0.001
										dy = sin(ang) * 0.001
										s = 0.000001
									var dist := sqrt(s)
									var bm := cm_arr[b]
									var k := (gap / dist - 1.0) * 0.82 / (am + bm)
									var ix := dx * k
									var iy := dy * k
									asx += ix * bm
									asy += iy * bm
									sx_arr[b] -= ix * am
									sy_arr[b] -= iy * am
									if any_cas and (cc_arr[a] > 0 or cc_arr[b] > 0) and ct_arr[a] == ct_arr[b]:
										cas_out.append([a, b, dx, dy, dist])
							b = c_next[b]
					if h3 >= 0 and ax + ar > right_cut:
						var b := h3
						while b >= 0:
							var dx := ax - cx_arr[b]
							var gap := ar + cr_arr[b]
							if -dx < gap:
								var dy := ay - cy_arr[b]
								var s := dx * dx + dy * dy
								if s < gap * gap and absf(al - cl_arr[b]) <= 1.22:
									if s < 0.000001:
										var ang := 2.4 * (a + b)
										dx = cos(ang) * 0.001
										dy = sin(ang) * 0.001
										s = 0.000001
									var dist := sqrt(s)
									var bm := cm_arr[b]
									var k := (gap / dist - 1.0) * 0.82 / (am + bm)
									var ix := dx * k
									var iy := dy * k
									asx += ix * bm
									asy += iy * bm
									sx_arr[b] -= ix * am
									sy_arr[b] -= iy * am
									if any_cas and (cc_arr[a] > 0 or cc_arr[b] > 0) and ct_arr[a] == ct_arr[b]:
										cas_out.append([a, b, dx, dy, dist])
							b = c_next[b]
					sx_arr[a] = asx
					sy_arr[a] = asy
				a = c_next[a]

func _contact_ls_stripe(task_idx: int) -> void:
	var row := task_idx * 4 + _ls_phase
	if row >= LARGE_H:
		return
	var ucnt := _l_row_ucounts[row]
	if ucnt == 0:
		return
	var row_u := _l_row_units[row]
	var c_head := _c_head
	var c_next := _c_next
	var cx_arr := _cx
	var cy_arr := _cy
	var cr_arr := _u_radius
	var cl_arr := _cl
	var cm_arr := _u_mass
	var sx_arr := _sx
	var sy_arr := _sy
	var cc_arr := _cc
	var ct_arr := _u_team
	var any_cas := _any_cascade
	var cas_out: Array = _l_row_cas[row]
	for li in ucnt:
		var a := row_u[li]
		var ax := cx_arr[a]
		var ay := cy_arr[a]
		var ar := cr_arr[a]
		var al := cl_arr[a]
		var am := cm_arr[a]
		var asx := sx_arr[a]
		var asy := sy_arr[a]
		var span := ar + SMALL_R
		var x0 := maxi(0, int((ax - span) * SMALL_INV + SMALL_OX))
		var x1 := mini(SMALL_W - 1, int((ax + span) * SMALL_INV + SMALL_OX))
		var y0 := maxi(0, int((ay - span) * SMALL_INV + SMALL_OY))
		var y1 := mini(SMALL_H - 1, int((ay + span) * SMALL_INV + SMALL_OY))
		for sy_row in range(y0, y1 + 1):
			var base := sy_row * SMALL_W
			for sx_col in range(x0, x1 + 1):
				var b := c_head[base + sx_col]
				while b >= 0:
					var dx := ax - cx_arr[b]
					var dy := ay - cy_arr[b]
					var gap := ar + cr_arr[b]
					var s := dx * dx + dy * dy
					if s < gap * gap and absf(al - cl_arr[b]) <= 1.22:
						if s < 0.000001:
							var ang := 2.4 * (a + b)
							dx = cos(ang) * 0.001
							dy = sin(ang) * 0.001
							s = 0.000001
						var dist := sqrt(s)
						var bm := cm_arr[b]
						var k := (gap / dist - 1.0) * 0.82 / (am + bm)
						var ix := dx * k
						var iy := dy * k
						asx += ix * bm
						asy += iy * bm
						sx_arr[b] -= ix * am
						sy_arr[b] -= iy * am
						if any_cas and (cc_arr[a] > 0 or cc_arr[b] > 0) and ct_arr[a] == ct_arr[b]:
							cas_out.append([a, b, dx, dy, dist])
					b = c_next[b]
		sx_arr[a] = asx
		sy_arr[a] = asy

func _drain_cas(cas_rows: Array[Array]) -> void:
	var all_units := units
	var cc_arr := _cc
	for r in cas_rows.size():
		var row_cas: Array = cas_rows[r]
		if row_cas.is_empty():
			continue
		for item: Array in row_cas:
			var a: int = item[0]
			var b: int = item[1]
			var u := all_units[a]
			var other := all_units[b]
			if u.cascade > 0:
				var inv_len := 1.0 / float(item[4])
				_transfer(u, other, Vector2(-float(item[2]) * inv_len, -float(item[3]) * inv_len))
				cc_arr[a] = u.cascade
				cc_arr[b] = other.cascade
			elif other.cascade > 0:
				var inv_len := 1.0 / float(item[4])
				_transfer(other, u, Vector2(float(item[2]) * inv_len, float(item[3]) * inv_len))
				cc_arr[a] = u.cascade
				cc_arr[b] = other.cascade
		row_cas.clear()

func _contacts() -> void:
	var any_cas := _any_cascade
	var use_parallel := _c_count >= PARALLEL_CONTACTS_THRESHOLD
	# 1. Small-Small contacts: 1.02m fine grid with deterministic Red-Black row striping.
	var half_rows := SMALL_H >> 1
	if use_parallel:
		var g0 := WorkerThreadPool.add_group_task(_contact_small_row_even, half_rows, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(g0)
		var g1 := WorkerThreadPool.add_group_task(_contact_small_row_odd, half_rows, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(g1)
	else:
		for r in half_rows:
			_contact_small_row(r * 2)
		for r in half_rows:
			_contact_small_row(r * 2 + 1)
	if any_cas:
		_drain_cas(_s_row_cas)
	# 2. Large-Large (Red-Black) & Large-Small (4-stripe guaranteed disjoint) contacts.
	if _l_count > 0:
		var l_half := LARGE_H >> 1
		var l_parallel := use_parallel and _l_count >= 120
		if l_parallel:
			var lg0 := WorkerThreadPool.add_group_task(_contact_large_row_even, l_half, -1, true)
			WorkerThreadPool.wait_for_group_task_completion(lg0)
			var lg1 := WorkerThreadPool.add_group_task(_contact_large_row_odd, l_half, -1, true)
			WorkerThreadPool.wait_for_group_task_completion(lg1)
		else:
			for r in l_half:
				_contact_large_row(r * 2)
			for r in l_half:
				_contact_large_row(r * 2 + 1)
		if any_cas:
			_drain_cas(_l_row_cas)
		var ls_groups := (LARGE_H + 3) >> 2
		for phase in 4:
			_ls_phase = phase
			if l_parallel:
				var lsg := WorkerThreadPool.add_group_task(_contact_ls_stripe, ls_groups, -1, true)
				WorkerThreadPool.wait_for_group_task_completion(lsg)
			else:
				for t in ls_groups:
					_contact_ls_stripe(t)
		if any_cas:
			_drain_cas(_l_row_cas)
	# Fallen bodies disappear from the grid, but a fresh casualty still carries
	# momentum briefly. No resting corpses participate in the contact pass.
	for i in _dying.size():
		var body := _dying[i]
		if body.cascade <= 0 or body.lift > 1.2 or body.dead_time > 0.8:
			continue
		_gather(body.pos, body.radius + 0.82, body.team)
		for other: Unit in _near:
			var delta := other.pos - body.pos
			var gap := body.radius + other.radius
			if delta.length_squared() < gap * gap:
				_transfer(body, other, delta.normalized())
				if body.cascade <= 0:
					break

## A high fall spends its remaining collision budget once. The descending
## body's deflection follows the landing normal, independent of render rate.
## Shieldmen can swat a falling enemy back at its own line before it rolls.
func _touchdown(body: Unit, speed: float) -> void:
	if body.cascade <= 0 or body.owner < 0 or body.cause < 0:
		return
	var incoming := body.impact_dir
	if incoming.is_zero_approx():
		return
	var shield: Unit
	var distance := INF
	var normal := Vector2.ZERO
	if _arrow_screen[body.owner] > 0:
		_gather(body.pos, 2.20, body.owner)
		for ally: Unit in _near:
			if ally.ability != Skill.BULWARK and (ally.ability != Skill.SHIELD or (ally.stance != 1 and ally.stance != 3)):
				continue
			if ally.hp <= 0.0 or ally.lift > 0.1 or ally.stun > 0.0 or ally.held_by >= 0 or ally.recover > 0.0:
				continue
			var gap := body.pos - ally.pos
			var d := gap.length_squared()
			var reach := body.radius + ally.radius + 0.64
			if d >= distance or d > reach * reach:
				continue
			var face := gap.normalized()
			if face.dot(ally.dir) < 0.14 or ally.dir.dot(-incoming) < 0.26:
				continue
			if _solid(body.pos, ally.pos, 0.0):
				continue
			shield = ally
			normal = face
			distance = d
	if shield:
		var kick := minf(11.5, speed * 1.94 * shield.mass / (body.mass + shield.mass))
		shield.guard = 1.0
		shield.shove -= normal * (kick * 0.16 * body.mass / shield.mass)
		_u_fx_active[shield.uid] = 1
		guards[shield.team] += 1
		collisions[shield.team] += 1
		_event("repel", shield.team, shield.kind, body.pos, shield.pos, speed, shield.uid, body.uid)
		body.impact_dir = normal
		body.shove = normal * kick
		body.rise = minf(5.75, 0.64 * speed)
		body.cause = shield.uid
		body.cascade = 1
		body.bounced = true
		_u_fx_active[body.uid] = 1
		if body.hp > 0.0:
			_hurt(shield, body, minf(15.0, kick * 1.35), normal, 0.0, 0.0, true, -1, true)
		return
	_gather(body.pos, 2.2, body.team)
	var best: Unit
	for other: Unit in _near:
		if other == body or other.hp <= 0.0 or other.lift > 0.28 or other.recover > 0.0 or other.held_by >= 0:
			continue
		var gap := other.pos - body.pos
		var d := gap.length_squared()
		var reach := body.radius + other.radius + 0.44
		if d >= distance or d > reach * reach:
			continue
		var face := gap.normalized()
		if face.dot(incoming) <= 0.24 or _solid(body.pos, other.pos, 0.0):
			continue
		normal = face
		distance = d
		best = other
	if best:
		_transfer(body, best, normal, speed)
	body.cascade = 0

func _transfer(body: Unit, other: Unit, normal: Vector2, drop := 0.0) -> void:
	if other.hp <= 0.0 or other.held_by >= 0 or other.lift > 0.28 or other.recover > 0.0 or body.owner < 0:
		return
	var closing := (body.shove - other.shove).dot(normal) + 0.79 * drop
	if closing < 4.15:
		return
	var recoil := minf(8.8, closing * 1.38 * body.mass / (body.mass + other.mass))
	var budget := body.cascade
	body.cascade = 0
	body.shove -= normal * recoil * (other.mass / body.mass)
	_u_fx_active[body.uid] = 1
	var attacker: Unit = units[body.cause] if body.cause >= 0 else null
	_hurt(attacker, other, minf(closing * 1.35, 16.0), normal, recoil * other.mass, 0.19, true, body.owner, true)
	other.cascade = budget - 1 if other.shove.length_squared() > 18.0 else 0
	collisions[body.owner] += 1
	_event("crash", body.owner, body.kind, other.pos, body.pos, closing, body.uid, other.uid)

func _bell(dt: float) -> void:
	if presence[0] == presence[1] or mini(alive[0], alive[1]) == 0:
		return
	var side := 0 if presence[0] > presence[1] else 1
	var other := 1 - side
	var advantage := float(presence[side] - presence[other]) / float(presence[side])
	var rush := 1.30 if alive[side] * 3 < alive[other] * 2 else 1.0
	charge[side] += dt * (0.052 + 0.067 * advantage) * rush
	if charge[side] < 1.0:
		return
	charge[side] = 0.0
	rings[side] += 1
	_event("bell", side, -1, Vector2.ZERO, Vector2.ZERO, BELL_RADIUS)
	for u: Unit in _live:
		if u.team == side:
			u.buff = 4.0
		else:
			var radial := u.pos.normalized()
			_hurt(null, u, 15.0 + u.max_hp * 0.04, radial, 6.7, 0.42, true, side)

func _nearest_cell_idx(cell_idx: int, enemy_blue: bool) -> int:
	# During approach, every fighter in a sector shares the distant search.
	var best := _g_nblue[cell_idx] if enemy_blue else _g_nred[cell_idx]
	if best >= 0:
		return best
	var nearest := INF
	var g_centre := _g_centre
	var from := g_centre[cell_idx]
	var sides := _blue_cells if enemy_blue else _red_cells
	for ci in sides:
		var d := from.distance_squared_to(g_centre[ci])
		if d < nearest:
			best = ci
			nearest = d
	if enemy_blue:
		_g_nblue[cell_idx] = best
	else:
		_g_nred[cell_idx] = best
	return best

func _command() -> void:
	for team in 2:
		var state := _orders_state[team]
		if state.is_empty() or phases[team] == 3:
			continue
		var point := Command.survey(_live, team, orders[team], phases[team], state, tick)
		if not point.is_finite():
			continue
		var source: Vector2 = state.home if phases[team] == 0 else order_points[team]
		phases[team] = 3 if state.get("regroup", false) else phases[team] + 1
		order_points[team] = point
		state.since = tick
		_event("order", team, -1, point, source, phases[team])

func _toward_slot(u: Unit, point: Vector2, facing := Vector2.ZERO, pace := 1.0) -> void:
	var delta := point - u.pos
	if delta.length_squared() > 0.16:
		var path := _route(u, delta.normalized())
		u.dir = path if facing.is_zero_approx() else facing
		u.walk = path * (u.speed * pace)
	else:
		u.walk = Vector2.ZERO
		if not facing.is_zero_approx():
			u.dir = facing

## Route an uncommitted fighter. A swing, stun, dash, fuse or held opponent
## always completes first. Returning false lets normal targeting/attacks run.
func _manoeuvre(u: Unit, toward: Vector2, d2: float, reach: float, forward: float) -> bool:
	var team := u.team
	var plan := orders[team]
	var phase := phases[team]
	var state := _orders_state[team]
	var close := d2 <= reach * reach
	if phase == 3:
		# Attack together, keeping the spread of the original files. Release
		# to individual pursuit once close or if the original objective fell.
		if close or d2 <= 13.0 or tick - int(state.since) > 165:
			return false
		var attack := order_points[team]
		attack.y = lerpf(attack.y, u.origin.y, 0.32)
		if u.pos.x * forward < attack.x * forward - 1.0:
			_toward_slot(u, attack)
			return true
		return false
	if plan == Command.PINCER:
		if u.squad == 0:
			if phase == 2 or close or d2 < 10.0:
				return false
			_toward_slot(u, Vector2(-0.72 * forward, u.origin.y * 0.70), toward, minf(1.0, 2.15 / u.speed))
			return true
		if d2 < 2.56 or (phase == 2 and close and u.reach > 5.0):
			return false
		var flank: Vector2 = state.goals[int(u.squad > 0)]
		if phase == 1:
			flank.y = clampf(flank.y + u.origin.y * 0.13, -12.7, 12.7)
		elif close or u.pos.distance_squared_to(flank) < 6.25:
			return false
		_toward_slot(u, flank)
		return true
	if plan == Command.FEINT:
		if u.squad == Command.BAIT:
			if phase == 1:
				if d2 <= 3.5:
					return false
				_toward_slot(u, Vector2(2.0 * forward, u.origin.y * 0.80))
			else:
				# Peel to either side of the advancing screen. Facing remains
				# on the enemy, so a retreating shield can still stop arrows.
				var side := signf(u.origin.y) if absf(u.origin.y) > 0.15 else signf(u.sidestep)
				var escape := clampf(u.origin.y * 1.15 + side * 1.4, -12.6, 12.6)
				_toward_slot(u, Vector2(forward * state.line, escape), toward)
			return true
		if close:
			return false
		# Let the second rank intercept the pursuit. Archers and artillery
		# keep a clear shooting lane behind them instead of sharing one row.
		var offset := -3.4 if u.reach > 5.0 else (2.8 if phase == 1 else 2.1)
		var cover := Vector2(forward * clampf(state.line + offset, -22.5, -1.5), u.origin.y)
		_toward_slot(u, cover, toward)
		return true
	if plan == Command.RESERVE and u.squad == Command.REAR:
		if d2 <= 9.0:
			return false
		if phase == 1:
			_toward_slot(u, u.origin, toward)
		else:
			var relief := order_points[team]
			relief.y = clampf(relief.y + 0.22 * u.origin.y, -12.75, 12.75)
			if u.pos.distance_squared_to(relief) < 10.0:
				return false
			_toward_slot(u, relief)
		return true
	return false

func _pre_acquire(dt: float) -> void:
	var live := _live
	var count := live.size()
	var u_alive := _u_alive
	var u_ability := _u_ability
	var acq_uids := _acq_uids
	var acq_dash := _acq_dash
	var u_team := _u_team
	var cur_tick := tick
	var nr := 0
	var nb := count
	for i in count:
		var u := live[i]
		if u.hp <= 0.0 or u.armed > 0.0 or u.stun > 0.0 or u.lift > 0.16 or u.rise > 2.7 or u.held_by >= 0:
			continue
		if u.action > 0.0 and u.bolts <= 0 and u.action > dt / u.swing:
			continue
		var uid := u.uid
		var ab := u_ability[uid]
		if ab == Skill.RESTORE:
			continue
		var tgt := u.target
		if cur_tick >= u.next_look or tgt < 0 or u_alive[tgt] == 0:
			var dflag := 1 if (ab == Skill.DASH and u.dash_cd <= dt) else 0
			if u_team[uid] == 0:
				acq_uids[nr] = uid
				acq_dash[nr] = dflag
				nr += 1
			else:
				nb -= 1
				acq_uids[nb] = uid
				acq_dash[nb] = dflag
	var nb_cnt := count - nb
	var n := nr + nb_cnt
	if n < 48:
		_acq_tick = -1
		return
	if nb > nr and nb_cnt > 0:
		for k in nb_cnt:
			acq_uids[nr + k] = acq_uids[nb + k]
			acq_dash[nr + k] = acq_dash[nb + k]
	# Pre-populate cell neighbour masks and distant cell caches on main thread so workers are read-only.
	var g_rc := _g_rc
	var g_bc := _g_bc
	var g_nm := _g_near_mask
	var g_centre := _g_centre
	var g_nred := _g_nred
	var g_nblue := _g_nblue
	var red_cells := _red_cells
	var blue_cells := _blue_cells
	for cell_id in _used_cells:
		var m := g_nm[cell_id]
		if g_rc[cell_id] > 0 and (m & 4) == 0:
			var has_b := g_bc[cell_id] > 0
			if not has_b:
				for off: int in NEIGHBOURS_8:
					if g_bc[cell_id + off] > 0:
						has_b = true
						break
			m |= 4 | (8 if has_b else 0)
			if not has_b and g_nblue[cell_id] < 0:
				var from := g_centre[cell_id]
				var best_b := -1
				var near_b := INF
				for ci in blue_cells:
					var d := from.distance_squared_to(g_centre[ci])
					if d < near_b:
						near_b = d
						best_b = ci
				g_nblue[cell_id] = best_b
		if g_bc[cell_id] > 0 and (m & 1) == 0:
			var has_r := g_rc[cell_id] > 0
			if not has_r:
				for off: int in NEIGHBOURS_8:
					if g_rc[cell_id + off] > 0:
						has_r = true
						break
			m |= 1 | (2 if has_r else 0)
			if not has_r and g_nred[cell_id] < 0:
				var from := g_centre[cell_id]
				var best_r := -1
				var near_r := INF
				for ci in red_cells:
					var d := from.distance_squared_to(g_centre[ci])
					if d < near_r:
						near_r = d
						best_r = ci
				g_nred[cell_id] = best_r
		g_nm[cell_id] = m
	_acq_n = n
	_acq_tick = cur_tick
	_acq_chunks = mini(8, (n + 15) >> 4)
	var grp := WorkerThreadPool.add_group_task(_acquire_worker, _acq_chunks, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(grp)

func _acquire_worker(chunk_idx: int) -> void:
	var n := _acq_n
	var chunks := _acq_chunks
	var start := (n * chunk_idx) / chunks
	var stop := (n * (chunk_idx + 1)) / chunks
	if start >= stop:
		return
	var acq_uids := _acq_uids
	var acq_dash := _acq_dash
	var acq_out := _acq_out
	var acq_stamp := _acq_stamp
	var cur_tick := _acq_tick
	var u_pos := _u_pos
	var u_team := _u_team
	var u_ability := _u_ability
	var u_stance := _u_stance
	var u_origin_y := _u_origin_y
	var u_cell := _u_cell
	var u_squad := _u_squad
	var u_alive := _u_alive
	var u_reach := _u_reach
	var u_hpr := _u_hp_ratio
	var g_rc := _g_rc
	var g_bc := _g_bc
	var g_cx := _g_cx
	var g_cy := _g_cy
	var g_nm := _g_near_mask
	var g_nred := _g_nred
	var g_nblue := _g_nblue
	var sq_r_off := _sq_r_off
	var sq_r_cnt := _sq_r_cnt
	var sq_rids := _sq_rids
	var sq_b_off := _sq_b_off
	var sq_b_cnt := _sq_b_cnt
	var sq_bids := _sq_bids
	var marks0 := _marks[0]
	var marks1 := _marks[1]
	var ord0 := orders[0]
	var ord1 := orders[1]
	var ph0 := phases[0]
	var ph1 := phases[1]
	var dmg0 := damage[0]
	var dmg1 := damage[1]
	var early_line := time < 12.0
	var nb_offs := PackedInt32Array([-WIDTH, -1, 1, WIDTH, -WIDTH - 1, -WIDTH + 1, WIDTH - 1, WIDTH + 1])
	var cur_team := -1
	var e_cnt_arr: PackedInt32Array
	var sq_off: PackedInt32Array
	var sq_cnt: PackedInt32Array
	var sq_ids: PackedInt32Array
	var opp_marks := 0
	var team_ord := 0
	var team_ph := 0
	var opp_dmg := 0.0
	var has_bit := 2
	for idx_a in range(start, stop):
		var uid := acq_uids[idx_a]
		var team := u_team[uid]
		var enemy_blue := team == 0
		if team != cur_team:
			cur_team = team
			e_cnt_arr = g_bc if enemy_blue else g_rc
			sq_off = sq_b_off if enemy_blue else sq_r_off
			sq_cnt = sq_b_cnt if enemy_blue else sq_r_cnt
			sq_ids = sq_bids if enemy_blue else sq_rids
			opp_marks = marks1 if enemy_blue else marks0
			team_ord = ord0 if enemy_blue else ord1
			team_ph = ph0 if enemy_blue else ph1
			opp_dmg = dmg1 if enemy_blue else dmg0
			has_bit = 8 if enemy_blue else 2
		var ability := u_ability[uid]
		var stance := u_stance[uid]
		var pos := u_pos[uid]
		var px := pos.x
		var py := pos.y
		var score := INF
		var choice := -1
		var hunt := opp_marks > 0 and (acq_dash[idx_a] != 0 or (u_squad[uid] != 0 and team_ord == Command.PINCER and team_ph == 2))
		if hunt:
			var xy_h := pos / CELL + ORIGIN
			var pad := (6.65 + 0.4) / CELL
			var x0 := maxi(0, int(xy_h.x - pad))
			var x1 := mini(WIDTH, int(xy_h.x + pad) + 1)
			var y0 := maxi(0, int(xy_h.y - pad))
			var y1 := mini(HEIGHT, int(xy_h.y + pad) + 1)
			var is_pike_h := ability == Skill.PIKE
			var is_flank_h := stance == 2 or stance == 4
			var is_line_h := stance == 3 and early_line
			var is_bow_h := ability == Skill.LONGBOW
			var is_mortar_h := ability == Skill.MORTAR
			var orig_y_h := u_origin_y[uid]
			var found_any := false
			for j in range(y0, y1):
				var row := j * WIDTH
				for i in range(x0, x1):
					var ci := i + row
					var cnt := e_cnt_arr[ci]
					if cnt == 0:
						continue
					found_any = true
					var m_div := 1.0 / (1.0 + 0.15 * float(g_rc[ci] + g_bc[ci])) if is_mortar_h else 1.0
					var off := sq_off[ci << 2]
					for k in range(off, off + cnt):
						var cid := sq_ids[k]
						if u_alive[cid] == 0:
							continue
						var cp := u_pos[cid]
						var s := pos.distance_squared_to(cp)
						if u_reach[cid] > 5.0 and s <= 44.2225:
							s *= 0.012
						elif is_pike_h and u_ability[cid] == Skill.CHARGE:
							s *= 0.54
						elif is_flank_h and u_reach[cid] > 5.0:
							s *= 0.51
						elif is_line_h:
							s += 1.55 * absf(cp.y - orig_y_h)
						elif is_bow_h:
							s *= 0.7 + 0.3 * u_hpr[cid]
						elif is_mortar_h:
							s *= m_div
						if s < score:
							choice = cid
							score = s
			if not found_any:
				var idx_h := g_nblue[u_cell[uid]] if enemy_blue else g_nred[u_cell[uid]]
				if idx_h >= 0:
					var fcnt := e_cnt_arr[idx_h]
					var fm_div := 1.0 / (1.0 + 0.15 * float(g_rc[idx_h] + g_bc[idx_h])) if is_mortar_h else 1.0
					var foff := sq_off[idx_h << 2]
					for k in range(foff, foff + fcnt):
						var cid := sq_ids[k]
						if u_alive[cid] == 0:
							continue
						var cp := u_pos[cid]
						var s := pos.distance_squared_to(cp)
						if u_reach[cid] > 5.0 and s <= 44.2225:
							s *= 0.012
						elif is_pike_h and u_ability[cid] == Skill.CHARGE:
							s *= 0.54
						elif is_flank_h and u_reach[cid] > 5.0:
							s *= 0.51
						elif is_line_h:
							s += 1.55 * absf(cp.y - orig_y_h)
						elif is_bow_h:
							s *= 0.7 + 0.3 * u_hpr[cid]
						elif is_mortar_h:
							s *= fm_div
						if s < score:
							choice = cid
							score = s
			acq_out[uid] = choice
			acq_stamp[uid] = cur_tick
			continue
		var cell_id := u_cell[uid]
		var simple := ability != Skill.PIKE and ability != Skill.LONGBOW and ability != Skill.MORTAR and stance != 2 and stance != 4 and not (stance == 3 and early_line)
		if (g_nm[cell_id] & has_bit) != 0:
			if simple:
				var hcnt := e_cnt_arr[cell_id]
				if hcnt > 0:
					var hsb := cell_id << 2
					if hcnt >= 10:
						var hbx := g_cx[cell_id]
						var hby := g_cy[cell_id]
						var pref := (1 if px >= hbx else 0) | (2 if py >= hby else 0)
						for step_q in 4:
							var qi := pref ^ step_q
							var qn := sq_cnt[hsb | qi]
							if qn == 0:
								continue
							if score < INF:
								var qcx := hbx + (0.6 if (qi & 1) != 0 else -0.6)
								var qcy := hby + (0.6 if (qi & 2) != 0 else -0.6)
								var qdx := absf(px - qcx) - 0.6
								var qdy := absf(py - qcy) - 0.6
								if (qdx * qdx if qdx > 0.0 else 0.0) + (qdy * qdy if qdy > 0.0 else 0.0) >= score:
									continue
							var qoff := sq_off[hsb | qi]
							for k in range(qoff, qoff + qn):
								var cid := sq_ids[k]
								if u_alive[cid] == 0:
									continue
								var s := pos.distance_squared_to(u_pos[cid])
								if s < score:
									score = s
									choice = cid
					else:
						var hoff := sq_off[hsb]
						for k in range(hoff, hoff + hcnt):
							var cid := sq_ids[k]
							if u_alive[cid] == 0:
								continue
							var s := pos.distance_squared_to(u_pos[cid])
							if s < score:
								score = s
								choice = cid
				for ni in 8:
					var nb := cell_id + nb_offs[ni]
					var ncnt := e_cnt_arr[nb]
					if ncnt == 0:
						continue
					var nbx := g_cx[nb]
					var nby := g_cy[nb]
					if score < INF:
						var cdx := absf(px - nbx) - HALF_CELL
						var cdy := absf(py - nby) - HALF_CELL
						if (cdx * cdx if cdx > 0.0 else 0.0) + (cdy * cdy if cdy > 0.0 else 0.0) >= score:
							continue
					var nsb := nb << 2
					if ncnt >= 10:
						var pref := (1 if px >= nbx else 0) | (2 if py >= nby else 0)
						for step_q in 4:
							var qi := pref ^ step_q
							var qn := sq_cnt[nsb | qi]
							if qn == 0:
								continue
							if score < INF:
								var qcx := nbx + (0.6 if (qi & 1) != 0 else -0.6)
								var qcy := nby + (0.6 if (qi & 2) != 0 else -0.6)
								var qdx := absf(px - qcx) - 0.6
								var qdy := absf(py - qcy) - 0.6
								if (qdx * qdx if qdx > 0.0 else 0.0) + (qdy * qdy if qdy > 0.0 else 0.0) >= score:
									continue
							var qoff := sq_off[nsb | qi]
							for k in range(qoff, qoff + qn):
								var cid := sq_ids[k]
								if u_alive[cid] == 0:
									continue
								var s := pos.distance_squared_to(u_pos[cid])
								if s < score:
									score = s
									choice = cid
					else:
						var noff := sq_off[nsb]
						for k in range(noff, noff + ncnt):
							var cid := sq_ids[k]
							if u_alive[cid] == 0:
								continue
							var s := pos.distance_squared_to(u_pos[cid])
							if s < score:
								score = s
								choice = cid
				if choice >= 0:
					acq_out[uid] = choice
					acq_stamp[uid] = cur_tick
					continue
			else:
				var is_pike := ability == Skill.PIKE
				var is_flank := stance == 2 or stance == 4
				var is_line := stance == 3 and early_line
				var is_bow := ability == Skill.LONGBOW
				var is_mortar := ability == Skill.MORTAR
				var base_mult := 0.54 if is_pike else (0.51 if is_flank else (0.7 if is_bow else 1.0))
				var orig_y := u_origin_y[uid]
				var hcnt := e_cnt_arr[cell_id]
				if hcnt > 0:
					var m_div := 1.0 / (1.0 + 0.15 * float(g_rc[cell_id] + g_bc[cell_id])) if is_mortar else 1.0
					var hoff := sq_off[cell_id << 2]
					for k in range(hoff, hoff + hcnt):
						var cid := sq_ids[k]
						if u_alive[cid] == 0:
							continue
						var cp := u_pos[cid]
						var s := pos.distance_squared_to(cp)
						if is_pike and u_ability[cid] == Skill.CHARGE:
							s *= 0.54
						elif is_flank and u_reach[cid] > 5.0:
							s *= 0.51
						elif is_line:
							s += 1.55 * absf(cp.y - orig_y)
						elif is_bow:
							s *= 0.7 + 0.3 * u_hpr[cid]
						elif is_mortar:
							s *= m_div
						if s < score:
							score = s
							choice = cid
				for ni in 8:
					var nb := cell_id + nb_offs[ni]
					var ncnt := e_cnt_arr[nb]
					if ncnt == 0:
						continue
					var m_div := 1.0 / (1.0 + 0.15 * float(g_rc[nb] + g_bc[nb])) if is_mortar else 1.0
					if score < INF:
						var cdx := absf(px - g_cx[nb]) - HALF_CELL
						var cdy := absf(py - g_cy[nb]) - HALF_CELL
						if ((cdx * cdx if cdx > 0.0 else 0.0) + (cdy * cdy if cdy > 0.0 else 0.0)) * (m_div if is_mortar else base_mult) >= score:
							continue
					var noff := sq_off[nb << 2]
					for k in range(noff, noff + ncnt):
						var cid := sq_ids[k]
						if u_alive[cid] == 0:
							continue
						var cp := u_pos[cid]
						var s := pos.distance_squared_to(cp)
						if is_pike and u_ability[cid] == Skill.CHARGE:
							s *= 0.54
						elif is_flank and u_reach[cid] > 5.0:
							s *= 0.51
						elif is_line:
							s += 1.55 * absf(cp.y - orig_y)
						elif is_bow:
							s *= 0.7 + 0.3 * u_hpr[cid]
						elif is_mortar:
							s *= m_div
						if s < score:
							score = s
							choice = cid
				if choice >= 0:
					acq_out[uid] = choice
					acq_stamp[uid] = cur_tick
					continue
		var far_idx := g_nblue[cell_id] if enemy_blue else g_nred[cell_id]
		if far_idx < 0:
			acq_out[uid] = -1
			acq_stamp[uid] = cur_tick
			continue
		var fcnt := e_cnt_arr[far_idx]
		var fsb := far_idx << 2
		if simple or (ability == Skill.LONGBOW and opp_dmg == 0.0 and stance != 2 and stance != 4 and not (stance == 3 and early_line)) or (ability == Skill.MORTAR and stance != 2 and stance != 4 and not (stance == 3 and early_line)):
			if fcnt >= 10:
				var bx := g_cx[far_idx]
				var by := g_cy[far_idx]
				var pref := (1 if px >= bx else 0) | (2 if py >= by else 0)
				for step_q in 4:
					var qi := pref ^ step_q
					var qn := sq_cnt[fsb | qi]
					if qn == 0:
						continue
					if score < INF:
						var qcx := bx + (0.6 if (qi & 1) != 0 else -0.6)
						var qcy := by + (0.6 if (qi & 2) != 0 else -0.6)
						var qdx := absf(px - qcx) - 0.6
						var qdy := absf(py - qcy) - 0.6
						if (qdx * qdx if qdx > 0.0 else 0.0) + (qdy * qdy if qdy > 0.0 else 0.0) >= score:
							continue
					var qoff := sq_off[fsb | qi]
					for k in range(qoff, qoff + qn):
						var cid := sq_ids[k]
						if u_alive[cid] == 0:
							continue
						var s := pos.distance_squared_to(u_pos[cid])
						if s < score:
							score = s
							choice = cid
			else:
				var foff := sq_off[fsb]
				for k in range(foff, foff + fcnt):
					var cid := sq_ids[k]
					if u_alive[cid] == 0:
						continue
					var s := pos.distance_squared_to(u_pos[cid])
					if s < score:
						score = s
						choice = cid
			acq_out[uid] = choice
			acq_stamp[uid] = cur_tick
			continue
		var is_pike2 := ability == Skill.PIKE
		var is_flank2 := stance == 2 or stance == 4
		var is_line2 := stance == 3 and early_line
		var is_bow2 := ability == Skill.LONGBOW
		var is_mortar2 := ability == Skill.MORTAR
		var orig_y2 := u_origin_y[uid]
		if is_bow2 and not is_flank2 and not is_line2:
			if fcnt >= 10:
				var bx := g_cx[far_idx]
				var by := g_cy[far_idx]
				var pref := (1 if px >= bx else 0) | (2 if py >= by else 0)
				for step_q in 4:
					var qi := pref ^ step_q
					var qn := sq_cnt[fsb | qi]
					if qn == 0:
						continue
					if score < INF:
						var qcx := bx + (0.6 if (qi & 1) != 0 else -0.6)
						var qcy := by + (0.6 if (qi & 2) != 0 else -0.6)
						var qdx := absf(px - qcx) - 0.6
						var qdy := absf(py - qcy) - 0.6
						if ((qdx * qdx if qdx > 0.0 else 0.0) + (qdy * qdy if qdy > 0.0 else 0.0)) * 0.7 >= score:
							continue
					var qoff := sq_off[fsb | qi]
					for k in range(qoff, qoff + qn):
						var cid := sq_ids[k]
						if u_alive[cid] == 0:
							continue
						var s := pos.distance_squared_to(u_pos[cid]) * (0.7 + 0.3 * u_hpr[cid])
						if s < score:
							score = s
							choice = cid
			else:
				var foff_b := sq_off[fsb]
				for k in range(foff_b, foff_b + fcnt):
					var cid := sq_ids[k]
					if u_alive[cid] == 0:
						continue
					var s := pos.distance_squared_to(u_pos[cid]) * (0.7 + 0.3 * u_hpr[cid])
					if s < score:
						score = s
						choice = cid
			acq_out[uid] = choice
			acq_stamp[uid] = cur_tick
			continue
		var far_m_div := 1.0 / (1.0 + 0.15 * float(g_rc[far_idx] + g_bc[far_idx])) if is_mortar2 else 1.0
		var foff_g := sq_off[fsb]
		for k in range(foff_g, foff_g + fcnt):
			var cid := sq_ids[k]
			if u_alive[cid] == 0:
				continue
			var cp := u_pos[cid]
			var s := pos.distance_squared_to(cp)
			if is_pike2 and u_ability[cid] == Skill.CHARGE:
				s *= 0.54
			elif is_flank2 and u_reach[cid] > 5.0:
				s *= 0.51
			elif is_line2:
				s += 1.55 * absf(cp.y - orig_y2)
			elif is_bow2:
				s *= 0.7 + 0.3 * u_hpr[cid]
			elif is_mortar2:
				s *= far_m_div
			if s < score:
				score = s
				choice = cid
		acq_out[uid] = choice
		acq_stamp[uid] = cur_tick

func _acquire(u: Unit) -> int:
	var score := INF
	var choice := -1
	var pos := u.pos
	var px := pos.x
	var py := pos.y
	var team := u.team
	var ability := u.ability
	var u_pos := _u_pos
	var u_alive := _u_alive
	var u_ability := _u_ability
	var u_reach := _u_reach
	var u_hpr := _u_hp_ratio
	var g_rc := _g_rc
	var g_bc := _g_bc
	var g_cx := _g_cx
	var g_cy := _g_cy
	# Skip the large friendly search before first blood. A wound bit in the
	# current grid keeps the cost bounded for large priest formations.
	if ability == Skill.RESTORE and time <= 120.0 and damage[1 - team] > 0.0:
		var reach := u.reach
		var r2 := reach * reach
		var xy := pos / CELL + ORIGIN
		var pad := (reach + 0.4) / CELL
		var x0 := maxi(0, int(xy.x - pad))
		var x1 := mini(WIDTH, int(xy.x + pad) + 1)
		var y0 := maxi(0, int(xy.y - pad))
		var y1 := mini(HEIGHT, int(xy.y + pad) + 1)
		var wmask := 1 << team
		var uid_self := u.uid
		var all_units := units
		var is_red := team == 0
		var g_w := _g_wounded
		var f_cnt_arr := g_rc if is_red else g_bc
		var f_off := _sq_r_off if is_red else _sq_b_off
		var f_ids := _sq_rids if is_red else _sq_bids
		for j in range(y0, y1):
			var row := j * WIDTH
			for i in range(x0, x1):
				var ci := i + row
				if (g_w[ci] & wmask) == 0:
					continue
				var cnt := f_cnt_arr[ci]
				if cnt == 0:
					continue
				var off := f_off[ci << 2]
				for k in range(off, off + cnt):
					var fid := f_ids[k]
					if fid == uid_self or u_alive[fid] == 0:
						continue
					var ds := pos.distance_squared_to(u_pos[fid])
					if ds <= r2:
						var friend := all_units[fid]
						if friend.hp <= friend.max_hp - 8.0:
							var weight := u_hpr[fid] + ds * 0.0015
							if weight < score:
								score = weight
								choice = fid
		if choice >= 0:
			return choice
	var stance := u.stance
	var enemy_blue := team == 0
	var e_cnt_arr := g_bc if enemy_blue else g_rc
	var sq_off := _sq_b_off if enemy_blue else _sq_r_off
	var sq_cnt := _sq_b_cnt if enemy_blue else _sq_r_cnt
	var sq_ids := _sq_bids if enemy_blue else _sq_rids
	var hunt := _marks[1 - team] > 0 and ((ability == Skill.DASH and u.dash_cd <= 0.0) or (u.squad != 0 and orders[team] == Command.PINCER and phases[team] == 2))
	if hunt:
		var xy_h := pos / CELL + ORIGIN
		var pad := (6.65 + 0.4) / CELL
		var x0 := maxi(0, int(xy_h.x - pad))
		var x1 := mini(WIDTH, int(xy_h.x + pad) + 1)
		var y0 := maxi(0, int(xy_h.y - pad))
		var y1 := mini(HEIGHT, int(xy_h.y + pad) + 1)
		var is_pike_h := ability == Skill.PIKE
		var is_flank_h := stance == 2 or stance == 4
		var is_line_h := stance == 3 and time < 12.0
		var is_bow_h := ability == Skill.LONGBOW
		var is_mortar_h := ability == Skill.MORTAR
		var orig_y_h := u.origin.y
		var found_any := false
		for j in range(y0, y1):
			var row := j * WIDTH
			for i in range(x0, x1):
				var ci := i + row
				var cnt := e_cnt_arr[ci]
				if cnt == 0:
					continue
				found_any = true
				var m_div := 1.0 / (1.0 + 0.15 * float(g_rc[ci] + g_bc[ci])) if is_mortar_h else 1.0
				var off := sq_off[ci << 2]
				for k in range(off, off + cnt):
					var cid := sq_ids[k]
					if u_alive[cid] == 0:
						continue
					var cp := u_pos[cid]
					var s := pos.distance_squared_to(cp)
					if u_reach[cid] > 5.0 and s <= 44.2225:
						s *= 0.012
					elif is_pike_h and u_ability[cid] == Skill.CHARGE:
						s *= 0.54
					elif is_flank_h and u_reach[cid] > 5.0:
						s *= 0.51
					elif is_line_h:
						s += 1.55 * absf(cp.y - orig_y_h)
					elif is_bow_h:
						s *= 0.7 + 0.3 * u_hpr[cid]
					elif is_mortar_h:
						s *= m_div
					if s < score:
						choice = cid
						score = s
		if not found_any:
			var idx_h := _nearest_cell_idx(u.cell, enemy_blue)
			if idx_h < 0:
				return -1
			var fcnt := e_cnt_arr[idx_h]
			var fm_div := 1.0 / (1.0 + 0.15 * float(g_rc[idx_h] + g_bc[idx_h])) if is_mortar_h else 1.0
			var foff := sq_off[idx_h << 2]
			for k in range(foff, foff + fcnt):
				var cid := sq_ids[k]
				if u_alive[cid] == 0:
					continue
				var cp := u_pos[cid]
				var s := pos.distance_squared_to(cp)
				if u_reach[cid] > 5.0 and s <= 44.2225:
					s *= 0.012
				elif is_pike_h and u_ability[cid] == Skill.CHARGE:
					s *= 0.54
				elif is_flank_h and u_reach[cid] > 5.0:
					s *= 0.51
				elif is_line_h:
					s += 1.55 * absf(cp.y - orig_y_h)
				elif is_bow_h:
					s *= 0.7 + 0.3 * u_hpr[cid]
				elif is_mortar_h:
					s *= fm_div
				if s < score:
					choice = cid
					score = s
		return choice
	# Branch-and-bound over the 3x3 local neighbourhood using flat CSR 4-quadrant slices.
	var cell_id := u.cell
	var g_nm := _g_near_mask
	var check_bit := 4 if enemy_blue else 1
	var has_bit := 8 if enemy_blue else 2
	if (g_nm[cell_id] & check_bit) == 0:
		var found_near := e_cnt_arr[cell_id] > 0
		if not found_near:
			for off_n: int in NEIGHBOURS_8:
				if e_cnt_arr[cell_id + off_n] > 0:
					found_near = true
					break
		g_nm[cell_id] |= check_bit | (has_bit if found_near else 0)
	var simple := ability != Skill.PIKE and ability != Skill.LONGBOW and ability != Skill.MORTAR and stance != 2 and stance != 4 and not (stance == 3 and time < 12.0)
	if (g_nm[cell_id] & has_bit) != 0:
		if simple:
			var hcnt := e_cnt_arr[cell_id]
			if hcnt > 0:
				var hsb := cell_id << 2
				if hcnt >= 10:
					var hbx := g_cx[cell_id]
					var hby := g_cy[cell_id]
					var pref := (1 if px >= hbx else 0) | (2 if py >= hby else 0)
					for step_q in 4:
						var qi := pref ^ step_q
						var qn := sq_cnt[hsb | qi]
						if qn == 0:
							continue
						if score < INF:
							var qcx := hbx + (0.6 if (qi & 1) != 0 else -0.6)
							var qcy := hby + (0.6 if (qi & 2) != 0 else -0.6)
							var qdx := absf(px - qcx) - 0.6
							var qdy := absf(py - qcy) - 0.6
							if (qdx * qdx if qdx > 0.0 else 0.0) + (qdy * qdy if qdy > 0.0 else 0.0) >= score:
								continue
						var qoff := sq_off[hsb | qi]
						for k in range(qoff, qoff + qn):
							var cid := sq_ids[k]
							if u_alive[cid] == 0:
								continue
							var s := pos.distance_squared_to(u_pos[cid])
							if s < score:
								score = s
								choice = cid
				else:
					var hoff := sq_off[hsb]
					for k in range(hoff, hoff + hcnt):
						var cid := sq_ids[k]
						if u_alive[cid] == 0:
							continue
						var s := pos.distance_squared_to(u_pos[cid])
						if s < score:
							score = s
							choice = cid
			for off_n: int in NEIGHBOURS_8:
				var nb := cell_id + off_n
				var ncnt := e_cnt_arr[nb]
				if ncnt == 0:
					continue
				var nbx := g_cx[nb]
				var nby := g_cy[nb]
				if score < INF:
					var cdx := absf(px - nbx) - HALF_CELL
					var cdy := absf(py - nby) - HALF_CELL
					if (cdx * cdx if cdx > 0.0 else 0.0) + (cdy * cdy if cdy > 0.0 else 0.0) >= score:
						continue
				var nsb := nb << 2
				if ncnt >= 10:
					var pref := (1 if px >= nbx else 0) | (2 if py >= nby else 0)
					for step_q in 4:
						var qi := pref ^ step_q
						var qn := sq_cnt[nsb | qi]
						if qn == 0:
							continue
						if score < INF:
							var qcx := nbx + (0.6 if (qi & 1) != 0 else -0.6)
							var qcy := nby + (0.6 if (qi & 2) != 0 else -0.6)
							var qdx := absf(px - qcx) - 0.6
							var qdy := absf(py - qcy) - 0.6
							if (qdx * qdx if qdx > 0.0 else 0.0) + (qdy * qdy if qdy > 0.0 else 0.0) >= score:
								continue
						var qoff := sq_off[nsb | qi]
						for k in range(qoff, qoff + qn):
							var cid := sq_ids[k]
							if u_alive[cid] == 0:
								continue
							var s := pos.distance_squared_to(u_pos[cid])
							if s < score:
								score = s
								choice = cid
				else:
					var noff := sq_off[nsb]
					for k in range(noff, noff + ncnt):
						var cid := sq_ids[k]
						if u_alive[cid] == 0:
							continue
						var s := pos.distance_squared_to(u_pos[cid])
						if s < score:
							score = s
							choice = cid
			if choice >= 0:
				return choice
		else:
			var is_pike := ability == Skill.PIKE
			var is_flank := stance == 2 or stance == 4
			var is_line := stance == 3 and time < 12.0
			var is_bow := ability == Skill.LONGBOW
			var is_mortar := ability == Skill.MORTAR
			var base_mult := 0.54 if is_pike else (0.51 if is_flank else (0.7 if is_bow else 1.0))
			var orig_y := u.origin.y
			var hcnt := e_cnt_arr[cell_id]
			if hcnt > 0:
				var m_div := 1.0 / (1.0 + 0.15 * float(g_rc[cell_id] + g_bc[cell_id])) if is_mortar else 1.0
				var hoff := sq_off[cell_id << 2]
				for k in range(hoff, hoff + hcnt):
					var cid := sq_ids[k]
					if u_alive[cid] == 0:
						continue
					var cp := u_pos[cid]
					var s := pos.distance_squared_to(cp)
					if is_pike and u_ability[cid] == Skill.CHARGE:
						s *= 0.54
					elif is_flank and u_reach[cid] > 5.0:
						s *= 0.51
					elif is_line:
						s += 1.55 * absf(cp.y - orig_y)
					elif is_bow:
						s *= 0.7 + 0.3 * u_hpr[cid]
					elif is_mortar:
						s *= m_div
					if s < score:
						score = s
						choice = cid
			for off_n: int in NEIGHBOURS_8:
				var nb := cell_id + off_n
				var ncnt := e_cnt_arr[nb]
				if ncnt == 0:
					continue
				var m_div := 1.0 / (1.0 + 0.15 * float(g_rc[nb] + g_bc[nb])) if is_mortar else 1.0
				if score < INF:
					var cdx := absf(px - g_cx[nb]) - HALF_CELL
					var cdy := absf(py - g_cy[nb]) - HALF_CELL
					if ((cdx * cdx if cdx > 0.0 else 0.0) + (cdy * cdy if cdy > 0.0 else 0.0)) * (m_div if is_mortar else base_mult) >= score:
						continue
				var noff := sq_off[nb << 2]
				for k in range(noff, noff + ncnt):
					var cid := sq_ids[k]
					if u_alive[cid] == 0:
						continue
					var cp := u_pos[cid]
					var s := pos.distance_squared_to(cp)
					if is_pike and u_ability[cid] == Skill.CHARGE:
						s *= 0.54
					elif is_flank and u_reach[cid] > 5.0:
						s *= 0.51
					elif is_line:
						s += 1.55 * absf(cp.y - orig_y)
					elif is_bow:
						s *= 0.7 + 0.3 * u_hpr[cid]
					elif is_mortar:
						s *= m_div
					if s < score:
						score = s
						choice = cid
			if choice >= 0:
				return choice
	var idx := _nearest_cell_idx(cell_id, enemy_blue)
	if idx < 0:
		return -1
	var fcnt := e_cnt_arr[idx]
	var fsb := idx << 2
	if simple or (ability == Skill.LONGBOW and damage[1 - team] == 0.0 and stance != 2 and stance != 4 and not (stance == 3 and time < 12.0)) or (ability == Skill.MORTAR and stance != 2 and stance != 4 and not (stance == 3 and time < 12.0)):
		if fcnt >= 10:
			var bx := g_cx[idx]
			var by := g_cy[idx]
			var pref := (1 if px >= bx else 0) | (2 if py >= by else 0)
			for step_q in 4:
				var qi := pref ^ step_q
				var qn := sq_cnt[fsb | qi]
				if qn == 0:
					continue
				if score < INF:
					var qcx := bx + (0.6 if (qi & 1) != 0 else -0.6)
					var qcy := by + (0.6 if (qi & 2) != 0 else -0.6)
					var qdx := absf(px - qcx) - 0.6
					var qdy := absf(py - qcy) - 0.6
					if (qdx * qdx if qdx > 0.0 else 0.0) + (qdy * qdy if qdy > 0.0 else 0.0) >= score:
						continue
				var qoff := sq_off[fsb | qi]
				for k in range(qoff, qoff + qn):
					var cid := sq_ids[k]
					if u_alive[cid] == 0:
						continue
					var s := pos.distance_squared_to(u_pos[cid])
					if s < score:
						score = s
						choice = cid
			return choice
		var foff := sq_off[fsb]
		for k in range(foff, foff + fcnt):
			var cid := sq_ids[k]
			if u_alive[cid] == 0:
				continue
			var s := pos.distance_squared_to(u_pos[cid])
			if s < score:
				score = s
				choice = cid
		return choice
	var is_pike2 := ability == Skill.PIKE
	var is_flank2 := stance == 2 or stance == 4
	var is_line2 := stance == 3 and time < 12.0
	var is_bow2 := ability == Skill.LONGBOW
	var is_mortar2 := ability == Skill.MORTAR
	var orig_y2 := u.origin.y
	if is_bow2 and not is_flank2 and not is_line2:
		if fcnt >= 10:
			var bx := g_cx[idx]
			var by := g_cy[idx]
			var pref := (1 if px >= bx else 0) | (2 if py >= by else 0)
			for step_q in 4:
				var qi := pref ^ step_q
				var qn := sq_cnt[fsb | qi]
				if qn == 0:
					continue
				if score < INF:
					var qcx := bx + (0.6 if (qi & 1) != 0 else -0.6)
					var qcy := by + (0.6 if (qi & 2) != 0 else -0.6)
					var qdx := absf(px - qcx) - 0.6
					var qdy := absf(py - qcy) - 0.6
					if ((qdx * qdx if qdx > 0.0 else 0.0) + (qdy * qdy if qdy > 0.0 else 0.0)) * 0.7 >= score:
						continue
				var qoff := sq_off[fsb | qi]
				for k in range(qoff, qoff + qn):
					var cid := sq_ids[k]
					if u_alive[cid] == 0:
						continue
					var s := pos.distance_squared_to(u_pos[cid]) * (0.7 + 0.3 * u_hpr[cid])
					if s < score:
						score = s
						choice = cid
			return choice
		var foff_b := sq_off[fsb]
		for k in range(foff_b, foff_b + fcnt):
			var cid := sq_ids[k]
			if u_alive[cid] == 0:
				continue
			var s := pos.distance_squared_to(u_pos[cid]) * (0.7 + 0.3 * u_hpr[cid])
			if s < score:
				score = s
				choice = cid
		return choice
	var far_m_div := 1.0 / (1.0 + 0.15 * float(g_rc[idx] + g_bc[idx])) if is_mortar2 else 1.0
	var foff_g := sq_off[fsb]
	for k in range(foff_g, foff_g + fcnt):
		var cid := sq_ids[k]
		if u_alive[cid] == 0:
			continue
		var cp := u_pos[cid]
		var s := pos.distance_squared_to(cp)
		if is_pike2 and u_ability[cid] == Skill.CHARGE:
			s *= 0.54
		elif is_flank2 and u_reach[cid] > 5.0:
			s *= 0.51
		elif is_line2:
			s += 1.55 * absf(cp.y - orig_y2)
		elif is_bow2:
			s *= 0.7 + 0.3 * u_hpr[cid]
		elif is_mortar2:
			s *= far_m_div
		if s < score:
			score = s
			choice = cid
	return choice

func _act_busy(u: Unit, dt: float) -> void:
	if u.armed > 0.0:
		u.armed = maxf(u.armed - dt, 0.0)
		u.action = u.armed / 0.52
		if u.armed == 0.0:
			_ignited.append(u)
			spent[u.team] += u.hp
			_hurt(null, u, u.hp, Vector2.ZERO, 0.0, 0.0, true)
			return
		if u.target >= 0 and u.target < units.size():
			var prey := units[u.target]
			u.walk = (prey.pos - u.pos).normalized() * u.speed if prey.hp > 0.0 and u.stun <= 0.0 else Vector2.ZERO
		else:
			u.walk = Vector2.ZERO
		return
	if u.stun > 0.0 or u.lift > 0.16 or u.rise > 2.7 or u.held_by >= 0:
		u.bolts = 0
		u.stun = maxf(0.0, u.stun - dt)
		u.walk = Vector2.ZERO
		u.momentum = 0.0
		return
	if u.bolts > 0 and tick >= u.next_bolt and alive[1 - u.team] > 0:
		if u.target < 0 or _u_alive[u.target] == 0:
			var pre_b := _acq_out[u.uid] if (_acq_tick == tick and _acq_stamp[u.uid] == tick) else -2
			if pre_b >= 0 and _u_alive[pre_b] != 0:
				u.target = pre_b
			elif pre_b == -1:
				u.target = -1
			else:
				u.target = _acquire(u)
		if u.target >= 0 and units[u.target].pos.distance_squared_to(u.pos) <= 156.25:
			var mark := units[u.target]
			u.dir = (mark.pos - u.pos).normalized()
			_fire(u, mark, _dmg_table[u.kind] * (1.18 if u.buff > 0.0 else 1.0))
		u.next_bolt += VOLLEY_DELAY
		u.bolts -= 1
	if u.action > 0.0:
		var old := u.action
		u.action = maxf(0.0, old - dt / u.swing)
		if u.ability == Skill.TOSS and old > 0.66 and u.action <= 0.66 and u.target >= 0:
			_grab(u, units[u.target])
		if old > 0.55 and u.action <= 0.55 and u.target >= 0 and u.grip < 0:
			_strike(u, units[u.target])
		if u.action > 0.0:
			return
		u.threw = false
	if alive[1 - u.team] <= 0:
		u.walk = Vector2.ZERO
		return
	if u.ability == Skill.RESTORE and not u.has_summoned and not _fallen[u.team].is_empty() and time >= 3.0 and time <= 120.0:
		u.has_summoned = true
		_new_spirits.append(_fallen[u.team].pop_back())
	if tick >= u.next_look or u.target < 0 or _u_alive[u.target] == 0:
		var pre := _acq_out[u.uid] if (_acq_tick == tick and _acq_stamp[u.uid] == tick) else -2
		if pre >= 0 and _u_alive[pre] != 0:
			u.target = pre
		elif pre == -1:
			u.target = -1
		else:
			u.target = _acquire(u)
		u.next_look = tick + (u.uid % 5 + 1 if tick == 1 else 7 + u.uid % 6)
	if u.target < 0:
		u.walk = Vector2.ZERO
		return
	var tgt := u.target
	var v := _u_pos[tgt] - u.pos
	var d2 := v.length_squared()
	var reach := u.reach + maxf(_u_radius[tgt] - 0.48, 0.0)
	if u.ability == Skill.TOSS and _u_ability[tgt] != Skill.SLAM:
		reach = 1.78
	_act_engage(u, dt, tgt, v, d2, reach, phases[u.team] > 0)

func _act_engage(u: Unit, _dt: float, tgt: int, v: Vector2, d2: float, reach: float, directed: bool) -> void:
	var foe := units[tgt]
	var toward := v.normalized()
	var march := Vector2.RIGHT if u.team == 0 else Vector2.LEFT
	if directed and foe.team != u.team and _manoeuvre(u, toward, d2, reach, march.x):
		return
	if u.bypass and not directed:
		var waypoint := Vector2(march.x * 4.7, u.flank)
		if time > 12.0 or u.pos.distance_squared_to(waypoint) < 2.2 or d2 < 2.7 or u.pos.x * march.x >= 4.5:
			u.bypass = false
		else:
			u.dir = _route(u, (waypoint - u.pos).normalized())
			u.walk = u.dir * u.speed
			return
	var holding := not directed and u.stance == 1 and time < 30.0
	if u.ability == Skill.DASH and u.dash_cd <= 0.0 and foe.reach > 5.0 and d2 > 3.3 and d2 <= 44.2225 and not holding and not _solid(u.pos, foe.pos, u.radius):
		# Pass the target, then cut back with the second blade. Against the
		# edge of the island or a crag, stop on the approach side instead.
		var start := u.pos
		var end := foe.pos + toward * (u.radius + foe.radius + 0.14)
		if _solid(foe.pos, end, u.radius) or _inside(end, u.radius) != end:
			end = foe.pos - toward * (u.radius + foe.radius + 0.14)
		u.pos = _inside(end, u.radius)
		_u_pos[u.uid] = u.pos
		u.dir = (foe.pos - u.pos).normalized()
		u.dash_cd = 3.85
		u.cooldown = 0.0
		u.vel = Vector2.ZERO
		u.walk = Vector2.ZERO
		var cut := _dmg_table[u.kind] * 0.67
		_event("dash", u.team, u.kind, u.pos, start, cut, u.uid, foe.uid)
		_hurt(u, foe, cut, toward, 0.4, 0.21, false)
		# The next tick rebuilds spatial membership before the returning cut.
		return
	if d2 <= reach * reach:
		# Bowmen, hook users and frost casters flank blocking stones.
		# Guard orders still allow this short sidestep.
		if ((u.ability == Skill.LONGBOW or u.ability == Skill.BURST) and _obstructed(u.pos, foe.pos)) or ((u.ability == Skill.HOOK or u.ability == Skill.FROST) and _solid(u.pos, foe.pos, 0.04)):
			u.dir = _route(u, toward)
			u.walk = u.dir * u.speed
			return
		u.dir = toward if d2 > 0.0001 else march
		u.walk = Vector2.ZERO
		if u.cooldown <= 0.0:
			u.action = 1.0
			if u.ability == Skill.FUSE:
				u.armed = 0.52
				u.walk = u.dir * u.speed
				_event("fuse", u.team, u.kind, u.pos, foe.pos, u.armed, u.uid, foe.uid)
				return
			u.charging = u.ability == Skill.CHARGE and u.momentum >= 5.0 and u.vel.length_squared() > 3.0
			u.swing = 0.24 if u.charging else SWING[u.kind]
			u.cooldown = _itv_table[u.kind] * _random.randf_range(0.95, 1.05)
			if u.ability == Skill.HOOK and d2 < 4.84:
				u.cooldown *= 0.50
			if u.buff > 0.0:
				u.cooldown *= 0.78
			if u.charging:
				u.walk = u.dir * u.speed
			if u.ability == Skill.CHARGE:
				u.momentum = 0.0
		elif (u.ability == Skill.LONGBOW or u.ability == Skill.BURST) and d2 < 12.0 and not holding and time < 65.0:
			u.walk = _route(u, -u.dir) * u.speed * 0.7
		return
	if holding and (d2 > (reach + 2.3) * (reach + 2.3) or u.pos.distance_squared_to(u.origin) > 4.0):
		var home := u.origin - u.pos
		u.walk = _route(u, home.normalized()) * u.speed if home.length_squared() > 0.5 else Vector2.ZERO
		u.dir = toward
		return
	if not directed and u.stance == 3 and time < 12.0 and d2 > 12.25 and u.pos.x * march.x < 2.0:
		# A shared pace and lateral correction preserve shield files on approach.
		# Frontline units can pull back into line; ranged units keep firing.
		var line := march * 2.0
		line.y = clampf((u.origin.y - u.pos.y) * 0.8, -0.95, 0.95)
		u.dir = _route(u, line.normalized())
		u.walk = u.dir * minf(u.speed, 1.96)
		return
	if not directed and u.stance == 4 and time < 10.0 and d2 > 9.0 and u.pos.x * march.x < 1.75:
		var rally_point := Vector2(march.x * 3.4, u.origin.y * 0.23)
		u.dir = _route(u, (rally_point - u.pos).normalized())
		u.walk = u.dir * u.speed * 1.14
		return
	if _g_has_rocks[u.cell] == 0:
		u.dir = toward
	else:
		u.dir = _route(u, toward)
	u.walk = u.dir * u.speed

func _act(u: Unit, dt: float) -> void:
	if u.hit > 0.0:
		u.hit = maxf(u.hit - dt * 4.6, 0.0)
	if u.cooldown > 0.0:
		u.cooldown = maxf(u.cooldown - dt * (1.22 if u.rally > 0.0 else 1.0) * (0.63 if u.frost > 0.0 else 1.0), 0.0)
	if u.buff > 0.0:
		u.buff = maxf(u.buff - dt, 0.0)
	if u.dash_cd > 0.0:
		u.dash_cd = maxf(u.dash_cd - dt, 0.0)
	if u.frost > 0.0:
		u.frost = maxf(u.frost - dt, 0.0)
	if u.rally > 0.0:
		u.rally = maxf(u.rally - dt, 0.0)
	if u.recover > 0.0:
		u.recover = maxf(u.recover - dt, 0.0)
	_act_busy(u, dt)

func _solid(start: Vector2, end: Vector2, radius: float) -> bool:
	var line := end - start
	var size := line.length_squared()
	if size <= 0.0001:
		return false
	for rock: Vector2 in _stones:
		var closest := start + line * clampf((rock - start).dot(line) / size, 0.0, 1.0)
		if closest.distance_squared_to(rock) < (ROCK_RADIUS + radius) * (ROCK_RADIUS + radius):
			return true
	return false

func _obstructed(start: Vector2, end: Vector2) -> bool:
	var delta := end - start
	var d2 := delta.length_squared()
	if d2 < 0.0001:
		return false
	for rock: Vector2 in _stones:
		var projection := (rock - start).dot(delta) / d2
		if projection <= 0.0 or projection >= 1.0:
			continue
		if rock.distance_squared_to(start + delta * projection) < ROCK_RADIUS * ROCK_RADIUS:
			# Same parabola as the in-flight arrows, including clearance for
			# their downward slope at the far edge of a stone.
			var far := minf(1.0, projection + ROCK_RADIUS / sqrt(d2))
			var near := maxf(0.0, projection - ROCK_RADIUS / sqrt(d2))
			var arc := 0.4 * sqrt(d2)
			if 1.25 - 0.45 * near + arc * near * (1.0 - near) < 1.75 or 1.25 - 0.45 * far + arc * far * (1.0 - far) < 1.75:
				return true
	return false

func _route(u: Unit, wanted: Vector2) -> Vector2:
	var rocks_near: Array = _g_rocks[u.cell]
	if rocks_near.is_empty():
		return wanted
	for rock: Vector2 in rocks_near:
		var v := rock - u.pos
		var d2 := v.length_squared()
		if d2 > 32.0 or v.dot(wanted) <= 0.0:
			continue
		var avoidance := ROCK_RADIUS + u.radius + 0.14
		var side := wanted.cross(v)
		if absf(side) >= avoidance:
			continue
		var sine := minf(1.0, avoidance / sqrt(d2))
		if absf(side) < 0.001:
			side = u.sidestep
		var axis := v.normalized()
		return axis * sqrt(1.0 - sine * sine) + axis.orthogonal() * sine * signf(side)
	return wanted

func _inside(point: Vector2, radius: float) -> Vector2:
	var limit := HALF_SIZE - Vector2.ONE * radius
	point = point.clamp(-limit, limit)
	if point.x >= _rock_min_x and point.x <= _rock_max_x and point.y >= _rock_min_y and point.y <= _rock_max_y:
		var rr := ROCK_RADIUS + radius
		var rr2 := rr * rr
		for rock: Vector2 in _stones:
			var v := point - rock
			if v.length_squared() < rr2:
				point = rock + (v.normalized() if not v.is_zero_approx() else Vector2.UP) * rr
	return point

func _move(u: Unit, dt: float) -> void:
	var desired := u.walk if u.hp > 0.0 else Vector2.ZERO
	# Inline the shared Field rectangle sample on this per-body hot path.
	var old := u.pos
	var icy := false
	var z := absf(old.y)
	var x := absf(old.x - old.y * _shear)
	if x >= _ford.x and x <= _ford.y and z <= _ford.w and (z > _ford.z or (map_id == 4 and z == _ford.z)):
		desired *= 0.49 if high_tide else 0.84
	elif map_id == 4 and x <= Field.DRIVE.x and z < Field.DRIVE.y:
		desired *= 1.35
	elif map_id == 5 and absf(old.x) <= Field.RINK.x and z <= Field.RINK.y:
		icy = true
	if u.buff > 0.0:
		desired *= 1.17
	if u.frost > 0.0:
		desired *= 0.43
	if u.rally > 0.0:
		desired *= 1.18
	if u.land > 0.0:
		u.land = maxf(0.0, u.land - dt * 3.4)
	if u.guard > 0.0:
		u.guard = maxf(0.0, u.guard - dt * 4.0)
	if u.sway > 0.0:
		# A stagger costs traction until the fighter regains balance.
		desired *= 1.0 - 0.55 * u.sway
		u.sway = maxf(0.0, u.sway - dt * (1.4 if icy else 2.3))
	var airborne := u.lift > 0.0 or u.rise > 0.0
	if airborne:
		u.vel *= maxf(0.0, 1.0 - dt * 2.4)
	else:
		u.vel = u.vel.move_toward(desired, dt * (4.8 if icy else 17.0))
	var candidate := old + (u.vel + u.shove) * dt
	if u.separate != Vector2.ZERO:
		candidate += u.separate.limit_length(0.29)
	var cx := candidate.x
	var cy := candidate.y
	if (cx >= _rock_min_x and cx <= _rock_max_x and cy >= _rock_min_y and cy <= _rock_max_y) or cx > _lim_x or cx < -_lim_x or cy > _lim_y or cy < -_lim_y:
		u.pos = _inside(candidate, u.radius)
	else:
		u.pos = candidate
	if u.ability == Skill.CHARGE and u.action <= 0.0:
		if u.vel.length_squared() > 3.0 and u.frost <= 0.0:
			u.momentum += old.distance_to(u.pos)
		else:
			u.momentum = 0.0
	# Resolve against the normal of the actual constrained position, including
	# rock faces and the island boundary. Conserve tangential motion.
	if not airborne and u.shove == Vector2.ZERO and u.tumble == 0.0 and u.cascade == 0:
		return
	if u.pos != candidate and u.shove.length_squared() > 3.0:
		var normal := (u.pos - candidate).normalized()
		var speed := -u.shove.dot(normal)
		if speed > 0.0:
			u.shove += normal * speed * 1.24
			if speed >= 4.2 and u.owner >= 0 and winner < 0:
				collisions[u.owner] += 1
				_event("crash", u.owner, u.kind, u.pos, u.pos + normal, speed, u.cause, u.uid)
				u.land = 0.8
				u.sway = minf(1.0, speed * 0.11)
				u.cascade = 0
	var drag := 1.38 if airborne else (1.76 if icy else 4.9)
	u.shove *= maxf(0.0, 1.0 - dt * drag)
	if u.cascade > 0 and not airborne and u.shove.length_squared() < 12.25:
		u.cascade = 0
	if airborne:
		u.rise -= dt * 16.8
		u.lift = maxf(0.0, u.lift + dt * u.rise)
		if u.spin_rate > 0.0:
			u.tumble = minf(1.0, u.tumble + dt * u.spin_rate)
		if u.lift <= 0.0:
			var landing := -u.rise
			u.rise = 0.0
			if u.spin_rate > 0.0:
				u.spin_rate = 0.0
				u.tumble = 1.0
			if landing > 3.2 and not u.bounced:
				u.land = minf(1.0, landing / 6.1)
				if winner < 0:
					_event("land", u.team, u.kind, u.pos, u.pos - u.impact_dir, landing, u.cause, u.uid)
				u.sway = maxf(u.sway, u.land * 0.85)
				# At most one attenuated rebound, even on ice.
				if landing >= 5.25 and winner < 0 and u.cascade > 0 and u.cause >= 0:
					var ability := units[u.cause].ability
					if ability == Skill.TOSS or ability == Skill.SLAM:
						_landed.append(u)
						_speeds.append(landing)
				if landing > 4.5:
					u.bounced = true
					u.rise = landing * (0.30 if icy else 0.24)
					u.shove *= 0.87 if icy else 0.62
			if u.hp > 0.0 and landing > 3.5:
				u.recover = maxf(u.recover, 0.68)
				u.stun = maxf(u.stun, 0.16 * u.land)
	elif u.tumble == 1.0:
		u.tumble = 0.0

func _update_fallen(dt: float) -> void:
	var n := 0
	for u: Unit in _dying:
		u.dead_time += dt
		if u.dead_time < 2.5:
			if u.lift > 0.0 or u.rise != 0.0 or u.shove != Vector2.ZERO or u.vel != Vector2.ZERO or u.tumble != 0.0 or u.land > 0.0 or u.guard > 0.0 or u.sway > 0.0 or u.cascade != 0:
				_move(u, dt)
			_dying[n] = u
			n += 1
	_dying.resize(n)

## The renderer samples the same shoulder arc between fixed simulation steps.
## Raise first, then pull in over the shoulder once the victim clears the chest.
static func grip_offset(start: Vector2, facing: Vector2, progress: float) -> Vector3:
	var front := start.lerp(facing * 1.1, smoothstep(0.0, 0.45, progress))
	front = front.lerp(facing * 0.14, smoothstep(0.48, 1.0, progress))
	return Vector3(front.x, 1.76 * smoothstep(0.0, 1.0, progress), front.y)

func _grab(u: Unit, foe: Unit) -> void:
	if foe.hp <= 0.0 or foe.ability == Skill.SLAM or foe.recover > 0.0 or foe.lift > 0.1 or foe.rise > 0.0:
		return
	if foe.grip >= 0 or foe.held_by >= 0 or foe.armed > 0.0:
		return
	var gap := foe.pos - u.pos
	if gap.length_squared() > 3.24 or gap.length_squared() < 0.0001 or _solid(u.pos, foe.pos, 0.04):
		return
	u.dir = gap.normalized()
	u.grip_origin = gap
	u.grip = foe.uid
	foe.held_by = u.uid
	foe.action = 0.0
	foe.threw = false
	foe.bolts = 0
	foe.charging = false
	foe.momentum = 0.0
	foe.walk = Vector2.ZERO
	foe.vel = Vector2.ZERO
	foe.rise = 0.0
	foe.shove = Vector2.ZERO
	foe.separate = Vector2.ZERO
	_sx[foe.uid] = 0.0
	_sy[foe.uid] = 0.0
	foe.cascade = 0
	foe.bounced = false
	foe.spin_rate = 0.0
	foe.impact_dir = -u.dir
	foe.guard = 0.0
	_u_fx_active[u.uid] = 1
	_u_fx_active[foe.uid] = 1
	_event("grab", u.team, u.kind, foe.pos, u.pos, u.swing * 0.30, u.uid, foe.uid)

func _unhook(u: Unit, foe: Unit) -> void:
	u.grip = -1
	u.hoist = 0.0
	foe.held_by = -1
	foe.hoist = 0.0

func _drop(u: Unit) -> void:
	# A stun or a casualty cancels the committed swing. Never fall back to
	# the ordinary palm strike if a hold was already made and interrupted.
	var foe := units[u.grip]
	_unhook(u, foe)
	u.action = 0.0
	foe.tumble = 0.0
	foe.sway = maxf(foe.sway, 0.5)
	foe.recover = maxf(foe.recover, 0.50)
	_u_fx_active[u.uid] = 1
	_u_fx_active[foe.uid] = 1

func _lift(u: Unit) -> void:
	var foe := units[u.grip]
	u.hoist = clampf((0.66 - u.action) / 0.30, 0.0, 1.0)
	foe.hoist = u.hoist
	var offset := grip_offset(u.grip_origin, u.dir, u.hoist)
	foe.pos = _inside(u.pos + Vector2(offset.x, offset.z), foe.radius)
	foe.lift = offset.y
	foe.tumble = 0.20 * smoothstep(0.35, 1.0, u.hoist)
	_u_fx_active[u.uid] = 1
	_u_fx_active[foe.uid] = 1
	if u.hoist < 1.0:
		return
	_unhook(u, foe)
	u.threw = true
	u.attacks += 1
	var power := _dmg_table[u.kind] * _random.randf_range(0.92, 1.08) * (1.18 if u.buff > 0.0 else 1.0)
	_event("throw", u.team, u.kind, foe.pos, u.pos, power, u.uid, foe.uid)
	_hurt(u, foe, power, -u.dir, 12.3 * minf(foe.mass, 1.40), 0.58, true, u.team, false, true)

func _strike(u: Unit, foe: Unit) -> void:
	if foe.hp <= 0.0:
		return
	var v := foe.pos - u.pos
	if v.length() > u.reach + 0.95:
		return
	if v.length_squared() > 0.00001:
		u.dir = v.normalized()
	u.attacks += 1
	var power := _dmg_table[u.kind] * _random.randf_range(0.92, 1.08)
	if u.buff > 0.0:
		power *= 1.18
	match u.ability:
		Skill.LONGBOW, Skill.MORTAR, Skill.BURST:
			if u.ability == Skill.LONGBOW and u.attacks % 3 == 0:
				power *= 1.5
			if u.ability == Skill.BURST:
				u.bolts = 2
				u.next_bolt = tick + VOLLEY_DELAY
			_fire(u, foe, power)
		Skill.RESTORE:
			if foe.team == u.team:
				# A patient can only absorb three full-strength chimes. Repeated
				# healing on the same fighter cannot sustain a perpetual stalemate.
				var amount := maxf(7.0, 38.0 - 6.0 * maxi(0, foe.cures - 2))
				var restored := minf(foe.max_hp - foe.hp, amount)
				if restored <= 0.0:
					return
				foe.hp += restored
				_u_hp_ratio[foe.uid] = foe.hp * _u_inv_max_hp[foe.uid]
				foe.cures += 1
				u.healing += restored
				healing[u.team] += restored
				_event("heal", u.team, u.kind, foe.pos, u.pos, restored, u.uid, foe.uid)
			else:
				_hurt(u, foe, power, u.dir, 0.5, 0.0, true)
				_event("bolt", u.team, u.kind, foe.pos, u.pos, power, u.uid, foe.uid)
		Skill.LIGHTNING:
			_lightning(u, foe, power)
		Skill.SLAM:
			_area(u, foe.pos, 2.85, power, "smash", 9.5)
		Skill.CHARGE:
			if u.charging:
				if (foe.ability == Skill.PIKE or foe.ability == Skill.BULWARK) and foe.dir.dot(-u.dir) > 0.3 and foe.stun <= 0.0 and foe.held_by < 0:
					_parry(foe, u.pos, 0.0)
					_hurt(foe, u, 41.0 if foe.ability == Skill.PIKE else 26.0, -u.dir, 9.7, 0.65, false)
					return
				_area(u, foe.pos, 1.96, power * 2.2, "charge", 10.5)
			else:
				_melee(u, foe, power)
		Skill.DASH:
			_melee(u, foe, power * (1.74 if foe.dir.dot(u.dir) > -0.16 else 1.0))
		Skill.BULWARK:
			_event("slash", u.team, u.kind, foe.pos, u.pos, power, u.uid, foe.uid)
			_hurt(u, foe, power, u.dir, 3.65, 0.12, false)
		Skill.HOOK:
			if v.length_squared() < 4.84:
				_melee(u, foe, power * 1.45)
			elif not _solid(u.pos, foe.pos, 0.04):
				_event("hook", u.team, u.kind, foe.pos, u.pos, power, u.uid, foe.uid)
				if foe.ability == Skill.SLAM or (foe.ability == Skill.BULWARK and foe.dir.dot(-u.dir) > 0.26 and foe.stun <= 0.0 and foe.held_by < 0):
					_parry(foe, u.pos, 0.0)
					_hurt(foe, u, 8.0, u.dir, 7.0, 0.23, true)
				else:
					_hurt(u, foe, power, -u.dir, clampf(v.length() * 1.47, 3.4, 10.8), 0.41, true)
		Skill.DRUM:
			_drum(u)
			_hurt(u, foe, power, u.dir, 0.85, 0.0, true)
			_event("bolt", u.team, u.kind, foe.pos, u.pos, power, u.uid, foe.uid)
		Skill.FROST:
			_ice_fan(u, power)
		Skill.TOSS:
			if not _solid(u.pos, foe.pos, 0.04):
				_event("slash", u.team, u.kind, foe.pos, u.pos, power, u.uid, foe.uid)
				_hurt(u, foe, power, u.dir, 5.5, 0.20, false)
		_:
			if u.ability == Skill.PIKE and foe.ability == Skill.CHARGE:
				power *= 1.75
			_melee(u, foe, power)

func _parry(u: Unit, origin: Vector2, strength: float) -> void:
	u.guard = 1.0
	_u_fx_active[u.uid] = 1
	guards[u.team] += 1
	_event("block", u.team, u.kind, u.pos, origin, strength, -1, u.uid)

func _drum(u: Unit) -> void:
	_event("drum", u.team, u.kind, u.pos, u.pos, 4.7, u.uid)
	_gather(u.pos, 4.7, u.team)
	var count := 0
	for ally: Unit in _near:
		if ally == u or ally.hp <= 0.0 or ally.rally > 0.5 or ally.pos.distance_squared_to(u.pos) > 22.09:
			continue
		ally.rally = 2.65
		ally.stun *= 0.45
		ally.frost *= 0.52
		_u_fx_active[ally.uid] = 1
		count += 1
		if count == 6:
			break

func _ice_fan(u: Unit, power: float) -> void:
	var reach := u.reach + 0.7
	_event("frost", u.team, u.kind, u.pos + u.dir * reach, u.pos, reach, u.uid)
	_gather(u.pos, reach, 1 - u.team)
	for foe: Unit in _near:
		var delta := foe.pos - u.pos
		if foe.hp <= 0.0 or delta.length_squared() > reach * reach or delta.normalized().dot(u.dir) < 0.82:
			continue
		if _solid(u.pos, foe.pos, 0.0):
			continue
		foe.frost = 2.4 if Field.wet(map_id, foe.pos) else 1.45
		foe.momentum = 0.0
		foe.charging = false
		_hurt(u, foe, power, u.dir, 0.62, 0.0, true)

func _melee(u: Unit, foe: Unit, power: float) -> void:
	_event("slash", u.team, u.kind, foe.pos, u.pos, power, u.uid, foe.uid)
	_hurt(u, foe, power, u.dir, 1.1, 0.0, false)

func _area(u: Unit, point: Vector2, radius: float, power: float, effect: String, force: float) -> void:
	var event_id := events.size()
	_event(effect, u.team, u.kind, point, u.pos, radius, u.uid)
	_gather(point, radius, 1 - u.team)
	var nearest := INF
	for enemy: Unit in _near:
		var delta := enemy.pos - point
		var d := delta.length()
		if d > radius or enemy.hp <= 0.0:
			continue
		if d < nearest:
			events[event_id].victim = enemy.uid
			nearest = d
		var ratio := 1.0 - 0.54 * d / radius
		var push := (delta.normalized() + u.dir * 0.6).normalized() if d > 0.1 else u.dir
		_hurt(u, enemy, power * ratio, push, force * ratio, 0.47 * ratio, (u.ability == Skill.MORTAR or u.ability == Skill.FUSE))

func _lightning(u: Unit, foe: Unit, power: float) -> void:
	var conducting := high_tide and Field.wet(map_id, foe.pos)
	var previous := u.pos
	var chain: Array[int] = []
	for i in (5 if conducting else 3):
		chain.append(foe.uid)
		_event("bolt", u.team, u.kind, foe.pos, previous, power, u.uid, foe.uid)
		_hurt(u, foe, power, (foe.pos - previous).normalized(), 1.0, 0.28 if i == 0 else 0.0, true)
		previous = foe.pos
		var reach := 4.0 if conducting else 3.1
		_gather(previous, reach, foe.team)
		var score := reach * reach
		var next: Unit
		for other: Unit in _near:
			if other.hp <= 0.0 or chain.has(other.uid):
				continue
			var s := previous.distance_squared_to(other.pos)
			if s < score:
				score = s
				next = other
		if next == null:
			break
		foe = next
		power *= 0.80

func _fire(u: Unit, foe: Unit, power: float) -> void:
	var s := Shot.new()
	s.team = u.team
	s.kind = u.kind
	s.source = u
	s.start = u.pos
	s.pos = u.pos
	s.damage = power
	s.height = 1.25
	var d := u.pos.distance_to(foe.pos)
	var arrow := u.ability == Skill.LONGBOW or u.ability == Skill.BURST
	s.duration = (0.07 + d / 19.0) if arrow else (0.48 + d / 13.8)
	s.arc = (d * 0.1) if arrow else (2.25 + d * 0.15)
	var drift := Vector2.from_angle(_random.randf_range(0.0, TAU)) * _random.randf_range(0.0, 0.26 if arrow else 0.70)
	s.end = foe.pos + foe.vel * s.duration * (0.93 if arrow else 0.56) + drift
	s.end = s.end.clamp(-HALF_SIZE, HALF_SIZE)
	s.dir = (s.end - s.start).normalized()
	if s.dir.is_zero_approx():
		s.dir = u.dir
	s.vy = (4.0 * s.arc - 0.45) / s.duration
	shots.append(s)
	_event("shoot", s.team, s.kind, s.start, s.end, 0.0, u.uid, foe.uid)

func _projectiles(dt: float) -> void:
	var n := 0
	for s: Shot in shots:
		s.elapsed += dt
		var t := minf(1.0, s.elapsed / s.duration)
		s.pos = s.start.lerp(s.end, t)
		s.height = 1.25 - 0.45 * t + 4.0 * s.arc * t * (1.0 - t)
		s.vy = (4.0 * s.arc * (1.0 - 2.0 * t) - 0.45) / s.duration
		if s.source.ability != Skill.MORTAR and s.height < 1.75 and t > 0.12:
			if _intercept(s, t >= 1.0):
				continue
		if t < 1.0:
			shots[n] = s
			n += 1
		elif s.source.ability == Skill.MORTAR:
			_area(s.source, s.pos, 3.05, s.damage, "blast", 7.4)
	shots.resize(n)

func _intercept(s: Shot, landed: bool) -> bool:
	var sp := s.pos
	var spx := sp.x
	var spy := sp.y
	if spx >= _rock_min_x and spx <= _rock_max_x and spy >= _rock_min_y and spy <= _rock_max_y:
		var rr2 := ROCK_RADIUS * ROCK_RADIUS
		for rock: Vector2 in _stones:
			var rdx := spx - rock.x
			var rdy := spy - rock.y
			if rdx * rdx + rdy * rdy < rr2:
				_event("block", s.team, s.kind, sp, s.start, 0.0, s.source.uid)
				return true
	var opp := 1 - s.team
	if not landed and _arrow_screen[opp] <= 0:
		return false
	var xy := sp / CELL + ORIGIN
	var pad := (1.42 + 0.4) / CELL
	var x0 := maxi(0, int(xy.x - pad))
	var x1 := mini(WIDTH, int(xy.x + pad) + 1)
	var y0 := maxi(0, int(xy.y - pad))
	var y1 := mini(HEIGHT, int(xy.y + pad) + 1)
	var g_cx := _g_cx
	var g_cy := _g_cy
	var u_pos := _u_pos
	var u_alive := _u_alive
	var u_ability := _u_ability
	var u_radius := _u_radius
	var all_units := units
	var sdx := -s.dir.x
	var sdy := -s.dir.y
	var max_h := s.height + 0.2
	var opp_blue := opp == 1
	var g_cnt := _g_bc if opp_blue else _g_rc
	var sq_off := _sq_b_off if opp_blue else _sq_r_off
	var sq_ids := _sq_bids if opp_blue else _sq_rids
	var nearest := INF
	var victim: Unit
	for j in range(y0, y1):
		var row := j * WIDTH
		for i in range(x0, x1):
			var ci := i + row
			var cnt := g_cnt[ci]
			if cnt == 0:
				continue
			var bdx := absf(spx - g_cx[ci]) - HALF_CELL
			var bdy := absf(spy - g_cy[ci]) - HALF_CELL
			if (bdx * bdx if bdx > 0.0 else 0.0) + (bdy * bdy if bdy > 0.0 else 0.0) > 2.6:
				continue
			var off := sq_off[ci << 2]
			for k in range(off, off + cnt):
				var cid := sq_ids[k]
				if u_alive[cid] == 0:
					continue
				var d := sp.distance_squared_to(u_pos[cid])
				if d >= nearest or d > 2.6:
					continue
				var ab := u_ability[cid]
				var can_guard := ab == Skill.SHIELD or ab == Skill.BULWARK
				if not can_guard and not landed:
					continue
				var u := all_units[cid]
				if u.lift > max_h:
					continue
				var guard := can_guard and (u.dir.x * sdx + u.dir.y * sdy) > 0.26 and u.stun <= 0.0 and u.held_by < 0
				if not guard and not landed:
					continue
				var reach := u_radius[cid] + ((0.79 if ab == Skill.BULWARK else 0.54) if guard else 0.35)
				if d <= reach * reach:
					victim = u
					nearest = d
	if victim == null:
		return false
	_hurt(s.source, victim, s.damage, s.dir, 0.8, 0.0, false)
	_event("slash", s.team, s.kind, victim.pos, s.start, s.damage, s.source.uid, victim.uid)
	return true

func _hurt(source: Unit, victim: Unit, power: float, direction: Vector2, force: float, stagger: float, piercing: bool, owner: int = -1, secondary: bool = false, thrown: bool = false) -> void:
	if victim.hp <= 0.0:
		return
	if source != null:
		owner = source.team
	if source != null and not piercing and victim.stun <= 0.0 and victim.held_by < 0 and victim.dir.dot(-direction) > 0.26:
		if victim.ability == Skill.SHIELD or victim.ability == Skill.BULWARK:
			var arrow := source.ability == Skill.LONGBOW or source.ability == Skill.BURST
			power *= (0.17 if arrow else 0.53) if victim.ability == Skill.BULWARK else (0.32 if arrow else 0.67)
			force *= 0.35 if victim.ability == Skill.BULWARK else 0.52
			stagger *= 0.38
			_parry(victim, source.pos, power)
			if not arrow:
				source.shove -= direction * (1.4 if victim.ability == Skill.BULWARK else 0.65)
				_u_fx_active[source.uid] = 1
	if source != null and victim.protector >= 0 and not piercing:
		var wall := units[victim.protector]
		if wall.hp > 0.0 and wall.stun <= 0.0 and wall.held_by < 0 and wall.dir.dot(-direction) > 0.20 and wall.pos.distance_squared_to(victim.pos) <= 7.0225:
			# Protection never chains: only tortoises project the bond and
			# tortoises never receive a protector of their own.
			rescues[victim.team] += 1
			wall.guard = 1.0
			_u_fx_active[wall.uid] = 1
			var absorbed := minf(wall.hp, power * 0.30)
			_event("brace", wall.team, wall.kind, victim.pos, wall.pos, absorbed, wall.uid, victim.uid)
			_hurt(source, wall, absorbed, direction, 0.50, 0.0, true)
			power -= minf(power * 0.60, absorbed * 2.0)
			force *= 0.62
	power = minf(power, victim.hp)
	victim.hp -= power
	var vid := victim.uid
	if vid < _u_hp_ratio.size():
		_u_hp_ratio[vid] = victim.hp * _u_inv_max_hp[vid]
		_u_fx_active[vid] = 1
	if victim.hp <= _u_wound_hp[vid]:
		_g_wounded[victim.cell] |= 1 << victim.team
	victim.hit = 1.0
	if rules & HEAVY_IMPACT and force >= 2.0 and not secondary:
		force *= 1.75
		stagger *= 1.3
	force = minf(force / victim.mass, 15.0)
	stagger /= maxf(victim.mass, 1.0)
	if victim.rally > 0.0:
		stagger *= 0.58
	# Fire and lightning still deal damage during recovery; a single volley
	# cannot repeatedly restart an airborne animation or stunlock its target.
	if victim.held_by >= 0:
		if victim.hp <= 0.0:
			_drop(units[victim.held_by])
		else:
			force = 0.0
			stagger = 0.0
	if not thrown and victim.hp > 0.0 and (victim.recover > 0.0 or victim.lift > 0.12):
		stagger = 0.0
		force *= 0.28
	if owner >= 0:
		damage[owner] += power
	if source != null:
		source.damage += power
	if force > 0.0:
		victim.shove = (victim.shove + direction * force).limit_length(16.0)
		if force >= 2.6 or victim.lift < 0.15:
			victim.impact_dir = direction
			victim.owner = owner
			victim.cause = source.uid if source else -1
	if force >= 2.5:
		victim.sway = maxf(victim.sway, minf(1.0, force * 0.12))
	if force >= 4.3 and not direction.is_zero_approx() and (victim.lift <= 0.12 or thrown):
		if owner >= 0:
			launches[owner] += 1
		victim.rise = maxf(victim.rise, force * (0.46 if thrown else 0.70))
		victim.bounced = false
		victim.cascade = 2 if force >= 7.25 else 1
		if thrown:
			# Finish the remaining 80% of a turn at contact with the ground.
			var vertical := victim.rise - 8.4 * STEP
			var flight := (vertical + sqrt(vertical * vertical + 33.6 * victim.lift)) / 16.8
			victim.spin_rate = (1.0 - victim.tumble) / flight
		else:
			victim.spin_rate = 16.8 / (2.0 * victim.rise - 0.56) if victim.rise > 7.35 else 0.0
			victim.tumble = 0.0
		stagger = maxf(stagger, 0.17)
	if victim.grip >= 0 and (stagger > 0.0 or victim.hp <= 0.0):
		_drop(victim)
	if stagger > 0.0:
		victim.stun = maxf(victim.stun, stagger)
		victim.recover = victim.stun + 0.56
		victim.action = 0.0
		victim.threw = false
		victim.bolts = 0
		victim.walk = Vector2.ZERO
	if victim.hp > 0.0:
		return
	if vid < _u_alive.size():
		_u_alive[vid] = 0
	alive[victim.team] -= 1
	if owner >= 0:
		kills[owner] += 1
	if source != null:
		source.kills += 1
	if victim.reach > 5.0:
		_marks[victim.team] -= 1
	if victim.ability == Skill.BULWARK:
		_turtles[victim.team] -= 1
	if victim.ability == Skill.SHIELD or victim.ability == Skill.BULWARK:
		_arrow_screen[victim.team] -= 1
	if victim.armed > 0.0:
		victim.armed = 0.0
		_ignited.append(victim)
	victim.action = 0.0
	victim.threw = false
	victim.separate = Vector2.ZERO
	_sx[vid] = 0.0
	_sy[vid] = 0.0
	victim.shove = (victim.shove + direction * 2.8).limit_length(16.0)
	victim.rise = maxf(2.6, victim.rise)
	_dying.append(victim)
	if not victim.summoned:
		_fallen[victim.team].append(victim)
	_event("death", victim.team, victim.kind, victim.pos, victim.pos - direction, power, source.uid if source else -1, victim.uid)

func _event(type: String, team: int, kind: int, pos: Vector2, from_pos: Vector2, value: float, actor: int = -1, victim: int = -1) -> void:
	events.append({"type":type, "team":team, "kind":kind, "pos":pos, "from_pos":from_pos, "value":value, "actor":actor, "victim":victim})
