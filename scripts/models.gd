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
const OWN_KIT := "res://assets/models/kit/"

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
	# i nostri pezzi a blocchi (tools/models3d/blocks/kit.py) hanno lo stesso nome, la
	# stessa misura e gli stessi lati dei Kenney: se c'è il nostro si usa quello
	if path.begins_with(ROOT):
		var own := OWN_KIT + path.substr(ROOT.length())
		if ResourceLoader.exists(own):
			path = own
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
		# centra il modello sul lotto (alcuni modelli Kenney non hanno l'origine al centro)
		# e appoggia la base a terra
		var c := box.get_center()
		node.position = Vector3(-c.x * k, -box.position.y * k, -c.z * k)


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
## "branches" = indici (0..2) dei rami completati di quel tipo: scelgono il modello potenziato
static func building(type: String, level: int, pos: Vector2i, milestones: int, branches: Array = []) -> Node3D:
	var own := _own_model(type, pos, branches)
	if own != null:
		return own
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
		"campo_solare", "torre_acqua", "porto", "raffineria", "piazza", "belvedere":
			return _unique(type)
	if model == null:
		return null
	# più traguardi = edificio più grande, ma senza uscire dal lotto: oltre 0.92 cresce solo in altezza
	var size := 0.85 * (1.0 + 0.08 * milestones)
	fit(model, minf(size, 0.92))
	if size > 0.92:
		model.scale.y *= size / 0.92
		model.position.y *= size / 0.92
	root.add_child(model)
	return root


## Modelli nostri a blocchi colorati, costruiti con script Blender (tools/models3d/blocks):
## assets/models/<tipo>/vNN.glb. Se ci sono, sostituiscono i Kenney. I lotti interi
## (prato, banchina, piazza, pannelli) occupano tutto il lotto, gli edifici stanno dentro 0.92.
const OWN_DIR := "res://assets/models/"
const OWN_FULL_LOT := ["parco", "campo_solare", "porto", "piazza"]
# altezza massima in lotti: i modelli alti e stretti (torre, belvedere) altrimenti
# verrebbero giganti, perché fit() misura solo la pianta
const OWN_MAX_HEIGHT := {"casa": 1.0, "negozio": 1.2, "segheria": 1.0, "centrale": 1.0,
	"torre_acqua": 1.4, "raffineria": 1.2, "belvedere": 2.2}
# quante varianti (v01..vNN) ha ogni tipo: ogni lotto ne prende una, sempre la stessa
const OWN_VARIANTS := {"casa": 12, "negozio": 12, "segheria": 4, "centrale": 3, "parco": 3,
	"torre_acqua": 2, "raffineria": 2, "campo_solare": 1, "piazza": 2, "porto": 3, "belvedere": 3}


# scala e centro di ogni variante, calcolati una volta: [scala, centro, quota del suolo]
static var _fits := {}


## Modelli potenziati dei rami: vNN_b<maschera>.glb (maschera = somma di 1<<ramo), cioè il
## modello base con in più i pezzi dei rami completati. La scala è la stessa per tutte le
## versioni di una variante e la decide quella con tutti e 3 i rami (vNN_b7), che deve stare
## nel lotto: così l'edificio non cambia mai grandezza, il base occupa meno del lotto e i rami
## riempiono lo spazio libero intorno.
static func _variant_fit(type: String, base: String) -> Array:
	if _fits.has(base):
		return _fits[base]
	var m := instance(base + ".glb")
	var bb := _aabb(m, Transform3D.IDENTITY)
	m.free()
	var side := maxf(bb.size.x, bb.size.z)
	var c := bb.get_center()
	var k := (0.98 if OWN_FULL_LOT.has(type) else 0.92) / maxf(side, 0.001)
	var max_h: float = OWN_MAX_HEIGHT.get(type, 10.0)
	if bb.size.y * k > max_h:
		k = max_h / bb.size.y
	if ResourceLoader.exists(base + "_b7.glb"):
		var full := instance(base + "_b7.glb")
		var fb := _aabb(full, Transform3D.IDENTITY)
		full.free()
		# distanza massima dal centro del base: le aggiunte non escono dal lotto
		var ext := 2.0 * maxf(maxf(c.x - fb.position.x, fb.end.x - c.x), maxf(c.z - fb.position.z, fb.end.z - c.z))
		k = minf(k, 0.98 / maxf(ext, 0.001))
		if fb.size.y * k > max_h * 1.25:
			k = max_h * 1.25 / fb.size.y
	_fits[base] = [k, c, bb.position.y]
	return _fits[base]


static func _own_model(type: String, pos: Vector2i = Vector2i.ZERO, branches: Array = []) -> Node3D:
	if not OWN_VARIANTS.has(type):
		return null
	var n: int = OWN_VARIANTS[type]
	var base := OWN_DIR + type + "/v%02d" % (absi(pos.x * 73856093 ^ pos.y * 19349663) % n + 1)
	if not ResourceLoader.exists(base + ".glb"):
		return null
	var mask := 0
	for i in branches:
		mask |= 1 << int(i)
	var path := base + ".glb"
	if mask != 0 and ResourceLoader.exists(base + "_b%d.glb" % mask):
		path = base + "_b%d.glb" % mask
	var model := instance(path)
	if model == null:
		return null
	var fit_: Array = _variant_fit(type, base)
	var k: float = fit_[0]
	var c: Vector3 = fit_[1]
	model.scale = Vector3.ONE * k
	model.position = Vector3(-c.x * k, -float(fit_[2]) * k, -c.z * k)
	var root := Node3D.new()
	root.add_child(model)
	return root


## Modello messo a misura: "footprint" = lato più lungo in pianta, in lotti
static func sized(path: String, footprint: float) -> Node3D:
	var n := instance(ROOT + path + ".glb")
	if n == null:
		return null
	fit(n, footprint)
	var root := Node3D.new()
	root.add_child(n)
	return root


static func _top(node: Node3D) -> float:
	return _aabb(node, Transform3D.IDENTITY).end.y


## Costruzioni uniche delle specializzazioni (composte con i pezzi dei pacchetti Kenney)
static func _unique(type: String) -> Node3D:
	var root := Node3D.new()
	match type:
		"campo_solare":
			var p := sized("industrial/solar-panel-landscape-group", 0.9)
			if p == null:
				return null
			root.add_child(p)
		"torre_acqua":
			var t := sized("industrial/water-tower", 0.6)
			if t == null:
				return null
			root.add_child(t)
		"porto":
			var a := sized("industrial/shipping-container-a", 0.5)
			var b := sized("industrial/shipping-container-b", 0.5)
			var c := sized("industrial/shipping-container-c", 0.5)
			if a == null or b == null or c == null:
				return null
			a.position = Vector3(-0.2, 0, 0)
			b.position = Vector3(0.2, 0, 0)
			c.position = Vector3(-0.2, _top(a), 0)
			for n in [a, b, c]:
				root.add_child(n)
		"raffineria":
			var tank := sized("industrial/detail-tank-large", 0.55)
			var chim := sized("industrial/chimney-large", 0.3)
			if tank == null or chim == null:
				return null
			tank.position = Vector3(-0.15, 0, 0.12)
			chim.position = Vector3(0.25, 0, -0.22)
			root.add_child(tank)
			root.add_child(chim)
		"piazza":
			var base := sized("roads/road-square", 0.95)
			if base == null:
				return null
			root.add_child(base)
			var y := _top(base)
			var spots := [Vector3(-0.22, 0, -0.22), Vector3(0.22, 0, -0.22), Vector3(-0.22, 0, 0.22), Vector3(0.22, 0, 0.22)]
			for i in spots.size():
				var par := sized("commercial/detail-parasol-%s" % ("a" if i % 2 == 0 else "b"), 0.3)
				if par != null:
					par.position = spots[i] + Vector3(0, y, 0)
					root.add_child(par)
		"belvedere":
			var sk := sized("commercial/building-skyscraper-a", 0.95)
			if sk == null:
				return null
			sk.scale = Vector3(1.0, 1.3, 1.0)
			root.add_child(sk)
	return root


## Decorazioni delle specializzazioni lungo le strade: una per albero e per livello di look (0, 1, 2)
const DECOS := {
	"eco": [["suburban/planter", 0.25], ["suburban/tree-small", 0.3], ["suburban/tree-large", 0.35]],
	"industria": [["roads/electricity-pole", 0.3], ["industrial/shipping-container-b", 0.3], ["industrial/detail-tank", 0.3]],
	"turismo": [["roads/light-curved-double", 0.25], ["commercial/detail-parasol-a", 0.28], ["roads/traffic-light", 0.08]],
}
# Accanto agli edifici, agli angoli del lotto (fuori dalla sagoma dell'edificio):
# [albero, tipi di edificio, modello, misura, posizione, look minimo]
# (posizione prima della rotazione: il davanti dell'edificio guarda verso +Z)
const BUILDING_DECOS := [
	["eco", ["casa"], "suburban/tree-large", 0.32, Vector3(-0.36, 0, -0.36), 1],
	["eco", ["casa", "negozio"], "suburban/tree-small", 0.26, Vector3(0.38, 0, -0.38), 2],
	["eco", ["segheria", "centrale"], "industrial/solar-panel-landscape-group", 0.3, Vector3(0.36, 0, -0.36), 2],
	["industria", ["segheria", "centrale"], "industrial/chimney-large", 0.24, Vector3(-0.36, 0, -0.36), 1],
	["industria", ["segheria"], "industrial/detail-tank", 0.28, Vector3(0.34, 0, -0.38), 2],
	["industria", ["casa", "negozio"], "roads/electricity-pole", 0.22, Vector3(-0.42, 0, 0.42), 2],
	["turismo", ["negozio"], "commercial/detail-parasol-a", 0.22, Vector3(-0.36, 0, 0.4), 1],
	["turismo", ["negozio"], "commercial/detail-parasol-b", 0.22, Vector3(0.36, 0, 0.4), 1],
	["turismo", ["casa"], "suburban/planter", 0.22, Vector3(0.36, 0, 0.4), 2],
]
# Lotti vuoti dei tuoi quartieri: si riempiono di boschi, depositi o piazze.
# Per ogni albero: elenco di [modello, misura, posizione nel lotto]
const LOT_FILLERS := {
	"eco": [
		[["suburban/tree-large", 0.4, Vector3(-0.2, 0, -0.15)], ["suburban/tree-small", 0.3, Vector3(0.22, 0, 0.2)], ["suburban/tree-large", 0.35, Vector3(0.2, 0, -0.25)]],
		[["suburban/tree-small", 0.35, Vector3(0, 0, 0)], ["suburban/planter", 0.25, Vector3(-0.3, 0, 0.3)]],
	],
	"industria": [
		[["industrial/shipping-container-a", 0.45, Vector3(-0.15, 0, 0)], ["industrial/shipping-container-c", 0.45, Vector3(0.2, 0, 0.1)]],
		[["industrial/detail-tank-large", 0.5, Vector3(0, 0, 0)]],
	],
	"turismo": [
		[["commercial/detail-parasol-a", 0.28, Vector3(-0.2, 0, -0.2)], ["commercial/detail-parasol-b", 0.28, Vector3(0.2, 0, 0.2)], ["suburban/planter", 0.22, Vector3(0.25, 0, -0.25)]],
		[["roads/light-curved-double", 0.3, Vector3(0, 0, 0)], ["commercial/detail-parasol-b", 0.28, Vector3(-0.25, 0, 0.25)]],
	],
}
# Auto in più nel traffico dal look 3: l'industriale porta camion, la turistica taxi
const SPEC_CARS := {
	"industria": ["truck", "truck", "delivery", "garbage-truck"],
	"turismo": ["taxi", "taxi", "taxi"],
}


## Un lotto vuoto riempito secondo la specializzazione (variante scelta da "variant")
static func lot_filler(tree: String, variant: int) -> Node3D:
	var list: Array = LOT_FILLERS[tree]
	var parts: Array = list[variant % list.size()]
	var root := Node3D.new()
	for p in parts:
		var n := sized(p[0], p[1])
		if n != null:
			n.position = p[2]
			root.add_child(n)
	return root


## Fumo grigio che sale (per le ciminiere della città industriale)
static func smoke(height: float) -> Node3D:
	var pt := CPUParticles3D.new()
	pt.amount = 10
	pt.lifetime = 3.0
	pt.direction = Vector3.UP
	pt.spread = 12.0
	pt.gravity = Vector3(0.05, 0.12, 0)
	pt.initial_velocity_min = 0.15
	pt.initial_velocity_max = 0.25
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.55, 0.58, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	pt.mesh = sm
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(1, 2.5))
	pt.scale_amount_curve = curve
	pt.position = Vector3(0, height, 0)
	return pt


static func deco(tree: String, index: int) -> Node3D:
	var list: Array = DECOS[tree]
	var d: Array = list[clampi(index, 0, list.size() - 1)]
	return sized(d[0], d[1])


static func _park(pos: Vector2i) -> Node3D:
	var root := tree_cluster(absi(pos.x * 73856093 ^ pos.y * 19349663), 5, 0.25)
	return root if root.get_child_count() > 0 else null


# alberi dei boschi: [nome, varianti, misura minima, misura massima]; i tondi escono più spesso
const WOOD_TREES := [["tree_round", 3, 0.3, 0.42], ["tree_round", 3, 0.3, 0.42], ["pine", 3, 0.26, 0.34],
	["pine", 3, 0.26, 0.34], ["birch", 2, 0.2, 0.26], ["bush", 3, 0.2, 0.28]]
# piccole cose sul prato dei lotti vuoti: [nome, varianti, misura]
const GROUND_BITS := [["tufts", 2, 0.26], ["tufts", 2, 0.26], ["flowers", 2, 0.26], ["rocks", 1, 0.16], ["bush", 3, 0.2]]


## Ciuffi d'erba, fiori, sassi o un cespuglio su un lotto vuoto (sempre uguali per lo
## stesso lotto). null se il lotto resta liscio o se i modelli mancano.
static func ground_bits(pos: Vector2i) -> Node3D:
	if not ResourceLoader.exists(OWN_KIT + "nature/tufts_1.glb"):
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(pos.x * 19349663 ^ pos.y * 83492791) + 3
	if rng.randf() < 0.45:
		return null
	var root := Node3D.new()
	for i in rng.randi_range(1, 2):
		var bit: Array = GROUND_BITS[rng.randi_range(0, GROUND_BITS.size() - 1)]
		var n := sized("nature/%s_%d" % [bit[0], rng.randi_range(1, bit[1])], bit[2])
		if n == null:
			continue
		n.position = Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
		n.rotation.y = rng.randf() * TAU
		root.add_child(n)
	return root


## Gruppo di alberi messi in modo naturale in un lotto: posizioni sparse ma non
## sovrapposte, rotazione e grandezza diverse, i due alberi Kenney mescolati.
## "seed" rende il gruppo sempre uguale per lo stesso lotto.
static func tree_cluster(seed: int, count: int, min_dist := 0.2) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var root := Node3D.new()
	var spots: Array = []
	var tries := 0
	while spots.size() < count and tries < 40:
		tries += 1
		var p := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
		var ok := true
		for q in spots:
			if (q as Vector3).distance_to(p) < min_dist:
				ok = false
				break
		if ok:
			spots.append(p)
	var own_trees := ResourceLoader.exists(OWN_KIT + "nature/tree_round_1.glb")
	for p in spots:
		var tree: Node3D
		if own_trees:
			# alberi nostri (mondo.py): tondi, pini, betulle e cespugli mescolati
			var kind: Array = WOOD_TREES[rng.randi_range(0, WOOD_TREES.size() - 1)]
			tree = sized("nature/%s_%d" % [kind[0], rng.randi_range(1, kind[1])], rng.randf_range(kind[2], kind[3]))
		else:
			var big := rng.randf() < 0.55
			tree = sized("suburban/" + ("tree-large" if big else "tree-small"),
				rng.randf_range(0.26, 0.4) if big else rng.randf_range(0.2, 0.3))
		if tree == null:
			continue
		tree.position = p
		tree.rotation.y = rng.randf() * TAU
		# alcuni un po' più alti o più bassi, così le chiome non sono tutte allineate
		tree.scale.y *= rng.randf_range(0.9, 1.1)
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


## Abitanti a blocchi nostri (tools/models3d/blocks/mondo.py): 12 varianti.
## Braccia e gambe sono nodi separati col perno a spalla e anca: la camminata la fa
## walk_pose() ruotandoli. Se mancano i file si usano i personaggi Kenney animati.
const OWN_PEOPLE := 12
const WALKER_SCALE := 1.35   # i modelli sono alti 0.18 lotti: così stanno bene vicino alle auto
const LIMBS := ["gamba_s", "gamba_d", "braccio_s", "braccio_d"]


static func walker(rng: RandomNumberGenerator) -> Node3D:
	var own := scene(OWN_KIT + "people/p%02d.glb" % rng.randi_range(1, OWN_PEOPLE))
	if own != null:
		var p := own.instantiate() as Node3D
		var limbs: Array = []
		for limb_name in LIMBS:
			limbs.append(p.find_child(limb_name, true, false))
		p.scale = Vector3.ONE * WALKER_SCALE
		var holder := Node3D.new()
		holder.add_child(p)
		if not limbs.has(null):
			holder.set_meta("limbs", limbs)
		return holder
	var who: String = PEOPLE[rng.randi_range(0, PEOPLE.size() - 1)]
	var n := instance(ROOT + "characters/character-%s.glb" % who)
	if n == null:
		return null
	n.scale = Vector3.ONE * 0.2   # un po' più piccoli delle auto, come nella realtà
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

static func car(rng: RandomNumberGenerator, length: float, extra: Array = []) -> Node3D:
	var pool: Array = CARS + extra
	var n := instance(ROOT + "cars/%s.glb" % pool[rng.randi_range(0, pool.size() - 1)])
	if n == null:
		return null
	fit(n, length)   # la misura più lunga di un'auto è la lunghezza
	var root := Node3D.new()
	root.add_child(n)
	return root


## Camminata fatta dal codice: gambe e braccia oscillano in senso opposto.
## "phase" cresce col tempo (radianti); amp = ampiezza in radianti (0 = fermo).
static func walk_pose(holder: Node3D, phase: float, amp := 0.6) -> void:
	if not holder.has_meta("limbs"):
		return
	var limbs: Array = holder.get_meta("limbs")
	var a := sin(phase) * amp
	(limbs[0] as Node3D).rotation.x = a
	(limbs[1] as Node3D).rotation.x = -a
	(limbs[2] as Node3D).rotation.x = -a * 0.8
	(limbs[3] as Node3D).rotation.x = a * 0.8


## Pezzo nostro senza equivalente Kenney (tools/models3d/blocks/mondo.py), es. "signs/warning"
static func own(path: String) -> Node3D:
	var s := scene(OWN_KIT + path + ".glb")
	return s.instantiate() as Node3D if s != null else null


static func traffic_light() -> Node3D:
	return instance(ROOT + "roads/traffic-light.glb")


static func street_light() -> Node3D:
	return instance(ROOT + "roads/light-square.glb")


static func small_tree() -> Node3D:
	return instance(ROOT + "suburban/tree-small.glb")


## Prato con trama: rumore procedurale (fatto da Godot, nessun file) per il colore
## e per i rilievi della luce, in coordinate del mondo così continua da un lotto all'altro.
static var _grass_tex: NoiseTexture2D
static var _grass_normal: NoiseTexture2D


static func grass_material(color: Color, scale := 0.8) -> StandardMaterial3D:
	if _grass_tex == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.02
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = 5
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.84, 0.86, 0.80))
		ramp.set_color(1, Color(1.0, 1.0, 1.0))
		_grass_tex = NoiseTexture2D.new()
		_grass_tex.width = 512
		_grass_tex.height = 512
		_grass_tex.seamless = true
		_grass_tex.noise = noise
		_grass_tex.color_ramp = ramp
		var fine := FastNoiseLite.new()
		fine.noise_type = FastNoiseLite.TYPE_CELLULAR
		fine.frequency = 0.08
		_grass_normal = NoiseTexture2D.new()
		_grass_normal.width = 512
		_grass_normal.height = 512
		_grass_normal.seamless = true
		_grass_normal.as_normal_map = true
		_grass_normal.bump_strength = 6.0
		_grass_normal.noise = fine
	var m := StandardMaterial3D.new()
	# la trama scurisce fino al 16%: il colore di base è un po' più chiaro per compensare
	m.albedo_color = color.lightened(0.1)
	m.albedo_texture = _grass_tex
	m.normal_enabled = true
	m.normal_texture = _grass_normal
	m.normal_scale = 0.6
	m.roughness = 0.95
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m

