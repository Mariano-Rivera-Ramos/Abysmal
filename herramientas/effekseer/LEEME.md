# Efectos de Effekseer

Los `.efkefc` de `datos/effekseer/` no se hacen a mano en el editor de Effekseer: los escribe
`GeneradorEfekseer` con la librería del propio editor (EffekseerCore, MIT), así se pueden rehacer y revisar como código.
Son blancos y grises; Godot los tiñe con el color del elemento del arma (`EfectosEffekseer.lanzar`, en
`nucleo/combate/efectos_effekseer.gd`).

| Efecto | Qué lleva | Quién lo lanza |
| --- | --- | --- |
| `explosion` | Destello en estrella, bola caliente, onda de presión, chispas que frenan, brasas y vapor (radio 1 m); las burbujas las pone Godot | `ExplosionSubmarina` (todas las recetas con pulso) |
| `fogonazo` | Destello, núcleo de fuego, lenguas hacia delante (-Z) y humo | `EfectosArmas.fogonazo` (torretas y antiproximidad) |
| `impacto` | Destello, onda pequeña, chispas y vapor (normal +Y); el metal fundido lo pone Godot | `ImpactoCasco` |
| `chispazo_roca` | Destello, chispas y polvo de roca, sin metal | `ImpactoCasco` con `contra_roca` |

La luz de cada estallido sigue siendo una `OmniLight3D` de Godot (Effekseer no ilumina la escena): ahora nace casi blanca con
un chispazo, se enfría al color del elemento y parpadea como el fuego (`EfectosArmas.energia_luz` y `color_luz`).

## Rendimiento

El coste de Effekseer es de procesador y va por **llamada de dibujo**: el plugin crea y borra una malla por cada cambio de
textura o de mezcla, en cada fotograma. Por eso:

- Todas las piezas usan el mismo atlas (`texturas/atlas.png`), cada una con su región. Una pieza con su propia textura vuelve
  a costar una llamada más por cada efecto vivo.
- Las piezas de suma (`Add`) van seguidas, sin una de mezcla normal (`Blend`) en medio. Cada efecto son 2 llamadas.
- Lo que queda fuera de la cámara o se vería de menos de 12 píxeles (`EfectosEffekseer.pixeles_minimos`) sigue su animación
  oculto, sin llamadas de dibujo. Si la cámara se acerca a tiempo, aparece por donde vaya. Se ven hasta 8 de cada efecto.

## Regenerar

1. Atlas de texturas (Python con numpy y Pillow): `python3 herramientas/effekseer/texturas.py datos/effekseer/texturas`
2. EffekseerCore de la misma versión que el plugin (1.80.7 = etiqueta `1807`), con .NET 8:

   ```
   git clone --depth 1 --branch 1807 https://github.com/effekseer/Effekseer
   # En Effekseer/Dev/Editor/EffekseerCore/EffekseerCore.csproj cambia net9.0 por net8.0 si solo tienes .NET 8
   dotnet build -c Release Effekseer/Dev/Editor/EffekseerCore
   ```

3. Efectos, desde la raíz del repo:

   ```
   dotnet run --project herramientas/effekseer/GeneradorEfekseer -p:EffekseerCore=<ruta>/Effekseer/Dev/release/EffekseerCore.dll -- datos/effekseer
   ```

Para ajustar un efecto, cambia su función en `GeneradorEfekseer/Program.cs` (tiempos en fotogramas a 60 fps) y regenera.
Los `.efkefc` también se abren en el editor de Effekseer para verlos.

Comparar con y sin Effekseer: tecla `E` en `escenas/prueba_explosiones.tscn`, o `-- --sin-effekseer` en las capturas.
