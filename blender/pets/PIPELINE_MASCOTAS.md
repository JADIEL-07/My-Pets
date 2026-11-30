# Cómo crear una mascota 3D para My Pets

Configuración aprobada con la gatita (noviembre 2026). Seguir estos pasos para
cada mascota nueva.

## 1. Imagen de referencia
- Personaje de frente, de pie, sin accesorios (collar, ropa) que no se quieran en el modelo.
- Patas visibles y separadas del cuerpo, ojos grandes pintados.
- Guardar en `blender/pets/<mascota>_reference.png`.

## 2. Forma 3D (Hunyuan3D, `C:\Users\JADIEL\IA\Hunyuan3D-2`)
```
.venv\Scripts\python.exe gen_kitten.py <referencia.png> <forma.glb>
```
- Modelo de forma completo (`hunyuan3d-dit-v2-0`).
- En Blender: escalar a 1 m de alto, pies en z=0, mirando a -Y.
- Quitar bigotes/láminas finas generadas (se rehacen como tubos), remallar y
  reducir a ~25 000 caras. Copiar la forma de las patas de la malla original si
  los dedos se pierden al reducir.

## 3. Esqueleto y pesos
- Esqueleto anatómico (ver `cat.blend`): columna, cuello en 3 tramos, cabeza
  rígida (100 % hueso Head), orejas en 3 tramos, patas con dedos, cola de 16
  vértebras, huesos de cara (Jaw, Mouth, Cheek, Brow, Nose).
- Huesos de ojos que NO deforman: `Eye.X`, `Lid.X` (ojo cerrado), `LidLow.X`
  (ojo entrecerrado).

## 4. Textura (Hunyuan3D)
```
.venv\Scripts\python.exe gen_texture.py <referencia.png> <malla_rigueada.glb> <salida.glb>
```
- Por defecto usa el modelo de pintura **completo** (`hunyuan3d-paint-v2-0`):
  ~76 s y 7,1 GB de VRAM en la RTX 4060. Añadir `turbo` al final para el ligero.
- El modelo completo está en `C:\Users\JADIEL\.cache\hy3dgen\tencent\Hunyuan3D-2`
  (descargado sin enlaces simbólicos: Windows no los permite sin admin).
- En Blender: UV con Smart Project y **proyectar (bake)** la textura generada a
  4096×4096 sobre la malla rigueada (Cycles, Diffuse solo Color, Selected to Active,
  **Extrusion 0.015 y Max Ray Distance 0.04**: con distancia 0 los rayos cruzan
  de brazo a costado y dejan manchas).
- Antes del bake, **comprobar que no hay UV solapadas** (Smart Project solapa
  caras de patas y costados): re-desplegar esas caras y `Pack Islands`.
- Poner `Metallic = 0` en los materiales (Hunyuan los exporta metálicos).

## 5. Ojos y parpadeo (estilo Talking Tom)
Script: `blender/pets/eye_blink_pipeline.py` (ver instrucciones dentro).
1. Alisar la cuenca alrededor de cada ojo en la malla.
2. Imagen frontal de la piel de cada ojo.
3. Láminas `EyeClosedX` / `EyeHalfX` pegadas a la cara (6 mm delante, para que
   Godot no las confunda con la cara a distancia), en los huesos `Lid` / `LidLow`.
4. Pintar los dibujos (OpenCV): pelaje difuminado sobre TODO el ojo y la línea
   de pestañas siguiendo el **borde inferior del ojo real** (medirlo en la
   imagen frontal: iris + blanco + contorno).
5. Asignar las imágenes.
6. Claves: abierto → medio (3 f) → cerrado (5 f) → medio (4 f) → abierto,
   interpolación constante. Sleep/Lie/Pet: cerrado; Happy: cerrado con medio al
   entrar y salir.

## 6. Exportar y probar
- Exportar `Armature`, malla, bigotes y las 4 láminas de ojos a
  `assets/models/pets/<mascota>.glb` (acciones como animaciones).
- Godot: `--headless --import`, capturas de las salas y del parpadeo
  (abierto, medio, cerrado) antes de dar por bueno.
