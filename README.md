# Buffy Ultra

Paquete de shaders **pesado** para Minecraft. La version fuerte de Buffy Lite.

## Aviso

Este paquete usa bastante tarjeta grafica. Es normal que los FPS bajen.
Si tu PC no es buena, usa **Buffy Lite**.

## Para qué versiones es

- **Minecraft 1.17 a 1.21** con **Iris** u **OptiFine**.
- Hecho para **1.20.6** con Iris.
- Necesita una tarjeta con OpenGL 3.3 o más nuevo (casi todas desde 2012).

## Qué hace (contra Buffy Lite)

1. **Sombras suaves** del sol y la luna. Shadow map de 2048 con 5 lecturas por pixel.
2. **Agua nueva**: 4 capas de olas moviéndose, ondas de lluvia, reflejo del cielo, brillo del sol, brillo de la luna y transparencia por ángulo.
3. **Cielo nuevo**: sol y luna con disco, degradado mas profundo, estrellas de noche.
4. **Niebla** del color del cielo, más densa en la distancia.
5. **Bajo el agua**: la pantalla se ve azul y la niebla llega cerca.
6. **Viento** en plantas, cultivos y hojas de los arboles (las hojas se mueven poco, en rachas).
7. **Color** con un poco más de contraste y viñeta suave.

## Qué NO hace

- No tiene reflejos de espejo en el agua.
- No tiene oclusión ambiental (SSAO) ni bloom.
- No tiene Distant Horizons ni LOD.

## Instalación

1. Instala **Iris** (con Fabric) u **OptiFine** para tu versión.
2. Abre la carpeta `shaderpacks` (dentro de `.minecraft`).
3. Copia ahí `Buffy-Ultra.zip`. No lo descomprimas.
4. En el juego: Opciones → Gráficos → Shaders → elige **Buffy Ultra**.
5. Si ya habia otra version cargada, borra la vieja y pulsa **F3 + R** o reabre el juego.

## Si va muy lento

- Baja el render distance a 8 chunks.
- Cambia `const int shadowMapResolution = 2048;` en `shaders/shadow.fsh` a `1024`.
- Baja `const float shadowDistance = 192.0;` a `96.0` (menos zona con sombras).

## Ajustes rapidos

- `shaders/shadow.fsh`: `shadowMapResolution` y `shadowDistance`.
- `shaders/gbuffers_terrain.vsh`: en `if (leaf)` el `float amp = 0.030;` cambia cuanto se mueven las hojas. Mas grande = mas viento.
- `shaders/gbuffers_water.fsh`: la funcion `waveNormal` cambia el tamaño de las olas; el `320.0` del brillo del sol lo hace mas o menos fino.
- `shaders/final.fsh`: `AMBIENT = 0.84` cambia cuan oscura es la sombra (1.0 = sin sombra).
- `shaders/final.fsh`: `color *= 1.06` cambia el brillo general.
