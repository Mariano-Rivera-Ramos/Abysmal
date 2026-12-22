# Efectos de Effekseer

Los `.efkefc` de `datos/effekseer/` no se hacen a mano en el editor de Effekseer: los escribe
`GeneradorEfekseer` con la librería del propio editor (EffekseerCore, MIT), así se pueden rehacer y revisar como código.
Son blancos y grises; Godot los tiñe con el color del elemento del arma (`EfectosEffekseer.lanzar`, en
`nucleo/combate/efectos_effekseer.gd`).

| Efecto | Qué lleva | Quién lo lanza |
| --- | --- | --- |
| `explosion` | Destello en estrella, bola caliente, onda de presión, chispas que frenan, brasas, vapor y burbujas (radio 1 m) | `ExplosionSubmarina` (todas las recetas con pulso) |
| `fogonazo` | Destello, núcleo de fuego, lenguas hacia delante (-Z) y humo | `EfectosArmas.fogonazo` (torretas; la antiproximidad no lo lleva, dispara demasiado seguido) |
| `impacto` | Destello, onda pequeña, chispas, metal fundido y vapor (normal +Y) | `ImpactoCasco` |
| `chispazo_roca` | Destello, chispas y polvo de roca, sin metal | `ImpactoCasco` con `contra_roca` |

La luz de cada estallido sigue siendo una `OmniLight3D` de Godot (Effekseer no ilumina la escena): ahora nace casi blanca con
un chispazo, se enfría al color del elemento y parpadea como el fuego (`EfectosArmas.energia_luz` y `color_luz`).

## Regenerar

1. Texturas (Python con numpy y Pillow): `python3 herramientas/effekseer/texturas.py datos/effekseer/texturas`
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
