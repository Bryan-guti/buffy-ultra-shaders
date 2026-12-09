# Buffy Ultra

Paquete de shaders **pesado** para Minecraft. La version fuerte de Buffy Lite.

## Aviso

Este paquete usa mucha tarjeta grafica. Es normal que los FPS bajen mucho.
Si tu PC no es buena, usa **Buffy Lite**.

## Para qué versiones es

- **Minecraft 1.17 a 1.21** con **Iris** u **OptiFine**.
- Hecho para **1.20.6** con Iris.
- Necesita una tarjeta con OpenGL 3.3 o más nuevo (casi todas desde 2012).

## Qué hace de más (contra Buffy Lite)

1. **Sombras reales** del sol y la luna. Shadow map de 2048, con borde suave.
2. **Reflejos en el agua**: el agua refleja lo que hay en pantalla, no solo el cielo.
3. **Agua nueva**: 4 capas de olas moviéndose, ondas de lluvia, brillo del sol, brillo de la luna y transparencia por ángulo.
4. **Oclusión ambiental (SSAO)**: las esquinas y rincones se ven más oscuros.
5. **Bloom** pequeno y suave: la luz se derrama un poco (24 lecturas por pixel).
6. **Brillo suave** alrededor de las zonas muy claras (sin rayos largos).
7. **Cielo nuevo**: sol y luna con disco, estrellas de noche, niebla del color del cielo.
8. **Bajo el agua**: la pantalla se ve azul y la niebla llega cerca.
9. **Viento** más fuerte en plantas y cultivos.

## Qué NO hace

- No tiene agua con refracción ni reflejos de espejo perfectos.
- No tiene nubes con sombra propia.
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
- Baja el bloom: en `final.fsh` cambia 16 por 8 en el bucle de afuera.

## Ajustes rapidos

- `shaders/shadow.fsh`: `shadowMapResolution` y `shadowDistance`.
- `shaders/gbuffers_water.fsh`: la funcion `waveNormal` cambia el tamaño de las olas; el `320.0` del brillo del sol lo hace mas o menos fino.
- `shaders/final.fsh`: `AMBIENT = 0.84` cambia cuan oscura es la sombra (1.0 = sin sombra).
- `shaders/final.fsh`: `bloom * 0.80` cambia la cantidad de brillo.
