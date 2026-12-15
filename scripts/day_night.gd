extends Node
## Ciclo giorno/notte, sempre attivo: il sole gira, il cielo passa dall'azzurro al
## tramonto e a una notte blu "leggera" (la città resta leggibile).
## L'ora viene da Game.time_of_day(); i colori di giorno li decide city_view
## (_apply_atmosphere, con le specializzazioni) e qui si modulano.

var env: Environment
var sun: DirectionalLight3D

const NIGHT_TOP := Color(0.05, 0.08, 0.2)
const NIGHT_HORIZON := Color(0.16, 0.21, 0.38)
const SUNSET_HORIZON := Color(1.0, 0.58, 0.36)
const MOON_COLOR := Color(0.62, 0.72, 1.0)
const SUNSET_COLOR := Color(1.0, 0.66, 0.42)
const NIGHT_LIGHT := 0.45        # luce della notte rispetto al giorno
const NIGHT_AMBIENT := 2.2       # di notte il cielo è scuro: si alza la luce ambiente per leggere la città


func _process(_delta: float) -> void:
	if env == null or sun == null:
		return
	var tod := Game.time_of_day()
	var elev := sin(TAU * (tod - 0.25))            # -1 mezzanotte, 1 mezzogiorno
	var day := smoothstep(-0.25, 0.2, elev)        # 0 notte, 1 giorno
	var dusk := clampf(1.0 - absf(elev) / 0.35, 0.0, 1.0)   # alba e tramonto
	# sole (di notte fa da luna): alto a mezzogiorno, si sposta da est a ovest e ritorno
	sun.rotation_degrees = Vector3(-lerpf(30.0, 62.0, maxf(elev, 0.0)), -30.0 + 60.0 * cos(TAU * tod), 0.0)
	var base_c: Color = sun.get_meta("day_color", Color.WHITE)
	var base_e: float = sun.get_meta("day_energy", 1.1)
	sun.light_color = MOON_COLOR.lerp(base_c, day).lerp(SUNSET_COLOR, dusk * 0.55)
	sun.light_energy = base_e * lerpf(NIGHT_LIGHT, 1.0, day)
	env.ambient_light_energy = lerpf(NIGHT_AMBIENT, 1.0, day)
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	if sky_mat != null:
		var top: Color = sky_mat.get_meta("day_top", Color(0.35, 0.6, 0.95))
		var hor: Color = sky_mat.get_meta("day_horizon", Color(0.75, 0.85, 0.95))
		sky_mat.sky_top_color = NIGHT_TOP.lerp(top, day)
		var h := NIGHT_HORIZON.lerp(hor, day).lerp(SUNSET_HORIZON, dusk * 0.5)
		sky_mat.sky_horizon_color = h
		sky_mat.ground_horizon_color = h
