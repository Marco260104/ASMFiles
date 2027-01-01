# Iconos del explorador oscuro

**Assets de diseño no usados aún por la aplicación.** Este directorio contiene únicamente propuestas SVG y esta guía. No hay integración, carga, asignación de recursos ni compilación en el ejecutable de Windows.

## Catálogo

| Archivo | Uso previsto | Elemento principal |
| --- | --- | --- |
| `home.svg` | Inicio | Casa con techo a dos aguas |
| `star-favorites.svg` | Favoritos | Estrella de cinco puntas |
| `desktop.svg` | Escritorio | Monitor con soporte centrado |
| `downloads.svg` | Descargas | Flecha hacia una bandeja |
| `documents.svg` | Documentos | Hoja con esquina doblada y dos líneas |
| `pictures.svg` | Imágenes | Marco con sol y montañas |
| `music.svg` | Música | Pareja de corcheas |
| `videos.svg` | Vídeos | Pantalla con símbolo de reproducción |
| `disk-drive.svg` | Discos y unidades | Unidad con indicadores y cuerpo inferior |
| `network.svg` | Red | Tres nodos enlazados |
| `back.svg` | Atrás | Flecha hacia la izquierda |
| `forward.svg` | Adelante | Flecha hacia la derecha |
| `up.svg` | Subir | Flecha hacia arriba |
| `refresh.svg` | Actualizar | Flecha circular casi cerrada |
| `new.svg` | Nuevo | Signo más |
| `view-grid.svg` | Vista de cuadrícula | Cuatro celdas con esquinas redondeadas |
| `view-list.svg` | Vista de lista | Tres líneas con viñetas |
| `preview.svg` | Vista previa | Ojo con iris centrado |
| `settings.svg` | Configuración | Engranaje con seis zonas de dientes y eje central |
| `search.svg` | Búsqueda | Lupa con mango diagonal |

## Estilo y trazado

- **Rejilla:** `viewBox="0 0 24 24"` con tamaño nativo de `24 × 24`; ningún SVG depende de otro archivo. Los ejes principales de trazos rectos usan medios píxeles para bordes nítidos. Los extremos y empalmes redondeados suavizan los giros y las esquinas.
- **Color:** un solo tono por archivo, `#D4D4D8`, de la familia neutra *zinc 300*. Los trazos usan `fill="none"` para que el color del escritorio oscuro se vea a través de los contornos. Hay un `stroke` heredado en el elemento raíz; cada icono usa un único contorno, sin degradados ni rellenos.
- **Grosor:** `1.7` unidades en el espacio de la rejilla, es decir, `1.7 px` a tamaño nativo y proporcionalmente más al ampliar. La excepción es `view-list.svg`, cuyos tres puntos usan `2.25` para conservar un diámetro visible próximo al ancho del contorno adyacente.
- **Legibilidad:** siluetas reconocibles a `24 px`; las piezas pequeñas se distancian lo suficiente para no depender únicamente del color. Para elegir un estado activo o deshabilitado, conviene cambiar el color del trazo de forma explícita al integrar los recursos en la UI.

Ejemplo para una muestra de hoja suelta: `background-color: #18181b;` (zinc oscuro de la misma familia; no está incrustado en los SVG).

## Procedencia y alcance

Geometría original, dibujada con marcos, círculos, líneas, curvas y polígonos SVG simples. No se descargaron iconos, bibliotecas ni fuentes de terceros. Este directorio es solo el paquete de entrega; no modifica ni declara compatibilidad con el código nativo existente.
