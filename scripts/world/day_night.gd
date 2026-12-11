class_name DayNight
extends Node
## Ciclo de día y noche: mueve el sol, cambia el color del cielo, la luz
## ambiente y la niebla; de noche aparecen la luna y las estrellas y se
## encienden las luces del exterior (las que estén en el grupo "night_light").
## 'time' va de 0 a 24 (horas). Un día dura DAY_SECONDS segundos reales.

const DAY_SECONDS := 480.0
const START_HOUR := 9.0

# colores del cielo [cenit, horizonte] por momento del día
const NIGHT := [Color(0.03, 0.05, 0.14), Color(0.1, 0.13, 0.28)]
const DAWN := [Color(0.35, 0.45, 0.75), Color(1.0, 0.6, 0.4)]
const DAY := [Color(0.22, 0.48, 0.9), Color(0.72, 0.82, 0.92)]
const DUSK := [Color(0.3, 0.3, 0.6), Color(1.0, 0.5, 0.45)]

var time := START_HOUR
var sun: DirectionalLight3D
var env: Environment
var sky: ProceduralSkyMaterial
var _moon: DirectionalLight3D
var _stars: MeshInstance3D
var _sun_energy := 1.5
var _ambient := 0.75


func setup(sun_light: DirectionalLight3D, environment: Environment) -> void:
	sun = sun_light
	env = environment
	sky = env.sky.sky_material as ProceduralSkyMaterial
	_sun_energy = sun.light_energy
	_ambient = env.ambient_light_energy
	_moon = DirectionalLight3D.new()
	_moon.name = "Moon"
	_moon.light_color = Color(0.6, 0.7, 1.0)
	_moon.shadow_enabled = true
	sun.get_parent().add_child.call_deferred(_moon)
	_stars = _make_stars()
	sun.get_parent().add_child.call_deferred(_stars)


func _process(delta: float) -> void:
	if sun == null:
		return
	time = fmod(time + delta * 24.0 / DAY_SECONDS, 24.0)
	_apply()


## Cuánto es de día: 0 de noche, 1 a pleno día (con transición al amanecer y atardecer).
func daylight() -> float:
	return clampf(smoothstep(5.0, 8.0, time) - smoothstep(17.5, 20.5, time), 0.0, 1.0)


func is_night() -> bool:
	return daylight() < 0.25


func _apply() -> void:
	var d := daylight()
	# sol: sale por el este (6 h), arriba a mediodía, se pone por el oeste (18 h)
	var angle := (time - 6.0) / 12.0 * PI
	sun.rotation = Vector3(-sin(angle) * 1.2 - 0.05, deg_to_rad(-30.0) + angle * 0.3, 0)
	sun.light_energy = _sun_energy * d
	var warm := 1.0 - absf(d * 2.0 - 1.0)  # máximo en el amanecer y el atardecer
	sun.light_color = Color(1, 0.96, 0.88).lerp(Color(1.0, 0.62, 0.38), warm)
	_moon.rotation = Vector3(-0.9, deg_to_rad(150.0), 0)
	_moon.light_energy = 0.35 * (1.0 - d)
	sun.shadow_enabled = d > 0.05
	# cielo
	var cols: Array = DAY
	if d < 0.999:
		var edge: Array = DAWN if time < 12.0 else DUSK
		cols = [edge[0].lerp(DAY[0], d), edge[1].lerp(DAY[1], d)] if d > 0.5 else \
				[NIGHT[0].lerp(edge[0], d * 2.0), NIGHT[1].lerp(edge[1], d * 2.0)]
	sky.sky_top_color = cols[0]
	sky.sky_horizon_color = cols[1]
	sky.ground_horizon_color = cols[1]
	sky.ground_bottom_color = cols[1].darkened(0.5)
	env.ambient_light_energy = lerpf(0.06, _ambient, d)
	env.ambient_light_sky_contribution = lerpf(0.1, 0.35, d)
	env.tonemap_exposure = lerpf(0.55, 0.85, d)  # de noche todo más oscuro
	env.fog_enabled = true
	env.fog_light_color = cols[1].darkened(0.2)
	env.fog_density = 0.0012  # bruma ligera a lo lejos, sin blanquear de día
	env.fog_sky_affect = 0.0
	for cloud in get_tree().get_nodes_in_group("cloud"):  # nubes grises de noche
		((cloud as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = \
				Color(0.25, 0.28, 0.4).lerp(Color(1, 1, 1), d).lerp(Color(1, 0.75, 0.65), warm * 0.6)
	# estrellas y luces de noche
	var night := 1.0 - d
	(_stars.material_override as StandardMaterial3D).albedo_color.a = night
	_stars.visible = night > 0.02
	for l in get_tree().get_nodes_in_group("night_light"):
		if l is Light3D:
			(l as Light3D).visible = night > 0.4
		elif l is GeometryInstance3D:
			(l as GeometryInstance3D).visible = night > 0.4


func _make_stars() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 700:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.08, 1), rng.randf_range(-1, 1)).normalized()
		var c := dir * 380.0
		var s := rng.randf_range(0.5, 1.3)
		var a := dir.cross(Vector3.UP).normalized() * s
		var b := dir.cross(a).normalized() * s
		for v in [c - a - b, c + a - b, c + a + b, c - a - b, c + a + b, c - a + b]:
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "Stars"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 0.92, 0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
