extends RefCounted
## Modelli 3D veri (Kenney, licenza CC0) al posto dei blocchi segnaposto.
## I file sono in assets/kenney/<pacchetto>/. Se un modello non si carica
## la città usa di nuovo i blocchi colorati, quindi il gioco non si blocca.
##
## Strade: Kenney "City Kit Roads". Nei file originali i pezzi hanno questi lati aperti:
##   road-straight: +X e -X      road-end: +X
##   road-bend: -X e +Z          road-intersection: +X, -X, +Z
##   road-crossroad: tutti       road-square: nessuno
## Per ogni lotto si sceglie il pezzo e lo si ruota per collegarlo alle strade vicine.

const ROOT := "res://assets/kenney/"

const HOUSES := ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t", "u"]
const SHOPS := ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n"]
const TOWERS := ["a", "b", "c", "d", "e"]
const FACTORIES := ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t"]
const PEOPLE := ["male-a", "male-b", "male-c", "male-d", "male-e", "male-f", "male-g",
	"female-a", "female-b", "female-c", "female-d", "female-e", "female-f"]

# lati: E = +X, W = -X, S = +Z, N = -Z (sulla griglia: x verso est, y verso sud)
const ROAD_PIECES := {
	"road-straight": ["E", "W"],
	"road-end": ["E"],
	"road-bend": ["W", "S"],
	"road-intersection": ["E", "W", "S"],
	"road-crossroad": ["E", "W", "S", "N"],
	"road-square": [],
}
# una rotazione di 90 gradi attorno all'asse verticale in Godot porta +X in -Z
const ROT90 := {"E": "N", "N": "W", "W": "S", "S": "E"}

static var _cache := {}


static func scene(path: String) -> PackedScene:
	if _cache.has(path):
		return _cache[path]
	var res: PackedScene = null
	if ResourceLoader.exists(path):
		res = load(path) as PackedScene
	_cache[path] = res
	return res


static func instance(path: String) -> Node3D:
	var s := scene(path)
	if s == null:
		return null
	return s.instantiate() as Node3D


## Numero stabile per un lotto: lo stesso lotto ha sempre lo stesso modello
static func pick(list: Array, pos: Vector2i, salt: int = 0) -> String:
	var h := absi(pos.x * 73856093 ^ pos.y * 19349663 ^ salt * 83492791)
	return list[h % list.size()]


## Grandezza dei modelli: ingrandisce o rimpicciolisce per stare in "target" lotti
static func fit(node: Node3D, target: float) -> void:
	var box := _aabb(node, Transform3D.IDENTITY)
	var side := maxf(box.size.x, box.size.z)
	if side > 0.001:
		var k := target / side
		node.scale = Vector3.ONE * k
		node.position.y = -box.position.y * k   # appoggia la base a terra


static func _aabb(node: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	if node is MeshInstance3D:
		out = t * (node as MeshInstance3D).get_aabb()
		first = false
	for c in node.get_children():
		var b := _aabb(c, t)
		if b.size == Vector3.ZERO:
			continue
		out = b if first else out.merge(b)
		first = false
	return out


## Edificio: restituisce null se il modello manca
static func building(type: String, level: int, pos: Vector2i, milestones: int) -> Node3D:
	var root := Node3D.new()
	var model: Node3D = null
	match type:
		"casa":
			model = instance(ROOT + "suburban/building-type-%s.glb" % pick(HOUSES, pos))
		"negozio":
			if milestones >= 2:
				model = instance(ROOT + "commercial/building-skyscraper-%s.glb" % pick(TOWERS, pos))
			else:
				model = instance(ROOT + "commercial/building-%s.glb" % pick(SHOPS, pos))
		"segheria":
			model = instance(ROOT + "industrial/building-%s.glb" % pick(FACTORIES, pos))
		"centrale":
			model = instance(ROOT + "industrial/windmill.glb")
		"parco":
			return _park(pos)
	if model == null:
		return null
	fit(model, 0.85 * (1.0 + 0.08 * milestones))
	root.add_child(model)
	return root


static func _park(pos: Vector2i) -> Node3D:
	var root := Node3D.new()
	var spots := [Vector3(-0.25, 0, -0.25), Vector3(0.25, 0, -0.2), Vector3(-0.2, 0, 0.25), Vector3(0.22, 0, 0.22)]
	for i in spots.size():
		var tree := instance(ROOT + "suburban/%s.glb" % ("tree-large" if (i + pos.x) % 2 == 0 else "tree-small"))
		if tree == null:
			return null
		tree.position = spots[i]
		tree.scale = Vector3.ONE * 0.9
		root.add_child(tree)
	return root


## Pezzo di strada adatto ai lati aperti ("E", "W", "S", "N"), già ruotato
static func road(open: Array) -> Node3D:
	for piece in ROAD_PIECES:
		var sides: Array = ROAD_PIECES[piece]
		if sides.size() != open.size():
			continue
		var cur := sides.duplicate()
		for k in 4:
			if _same(cur, open):
				var n := instance(ROOT + "roads/%s.glb" % piece)
				if n == null:
					return null
				n.rotation.y = k * PI / 2.0
				return n
			var next: Array = []
			for s in cur:
				next.append(ROT90[s])
			cur = next
	return null


static func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for x in a:
		if not b.has(x):
			return false
	return true


## Abitante che cammina (con l'animazione "walk" del pacchetto Mini Characters)
static func walker(rng: RandomNumberGenerator) -> Node3D:
	var who: String = PEOPLE[rng.randi_range(0, PEOPLE.size() - 1)]
	var n := instance(ROOT + "characters/character-%s.glb" % who)
	if n == null:
		return null
	n.scale = Vector3.ONE * 0.35
	var players := n.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var ap := players[0] as AnimationPlayer
		if ap.has_animation("walk"):
			ap.get_animation("walk").loop_mode = Animation.LOOP_LINEAR
			ap.play("walk")
			ap.seek(rng.randf() * 0.5)
	var root := Node3D.new()
	root.add_child(n)
	return root


## Auto (Kenney "Car Kit"): nei file originali il davanti guarda verso +Z.
## Le auto normali escono più spesso, quelle speciali di rado.
const CARS := ["sedan", "sedan", "sedan-sports", "hatchback-sports", "hatchback-sports", "suv", "suv",
	"suv-luxury", "van", "taxi", "delivery", "truck", "police", "ambulance", "firetruck", "garbage-truck"]

static func car(rng: RandomNumberGenerator, length: float) -> Node3D:
	var n := instance(ROOT + "cars/%s.glb" % CARS[rng.randi_range(0, CARS.size() - 1)])
	if n == null:
		return null
	fit(n, length)   # la misura più lunga di un'auto è la lunghezza
	var root := Node3D.new()
	root.add_child(n)
	return root


static func street_light() -> Node3D:
	return instance(ROOT + "roads/light-square.glb")


static func small_tree() -> Node3D:
	return instance(ROOT + "suburban/tree-small.glb")
