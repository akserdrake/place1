# Portales (nombre provisional)

Juego de Roblox: conjura, viaja por portales hacia mundos cada vez más raros y colecciona criaturas que generan dinero en tu torre.
Código sincronizado con Roblox Studio mediante [Rojo](https://rojo.space).

## Mecánicas (versión básica)
- **Conjurar**: el botón principal (o la tecla E). Cuesta 1 de maná. Entras en el portal de tu torre y cruzas mundos: en cada portal la suerte decide si pasas al siguiente. La criatura sale del mundo donde te quedas.
- **Mundos**: Bosque Encantado → Cueva de Cristal → Volcán → Abismo → Reino Celestial → Vacío → Origen. Cuanto más lejos, más rara la criatura. Tu récord se marca con 🏁.
- **Maná (AFK)**: se carga solo mientras estás en el servidor.
- **Racha**: tirar seguido sube la suerte (×1.25 → ×3). Se pierde a los 20 s sin tirar.
- **Torre**: tus mejores criaturas, en pedestales, generan dinero por segundo.
- **Tienda**: Varita (+suerte), Pozo de maná (más maná, carga más rápida), Torre (más pedestales).
- **Ruleta**: una tirada gratis cada 15 min (×2 de rápido si estás conjurando).

Ideas guardadas para más adelante: familiares con habilidades, invasión de todo el servidor, expediciones y renacer.

## Estructura

| Carpeta       | Destino en Roblox                              |
|---------------|------------------------------------------------|
| `src/server`  | `ServerScriptService.Server`                   |
| `src/client`  | `StarterPlayer.StarterPlayerScripts.Client`    |
| `src/shared`  | `ReplicatedStorage.Shared`                     |

- `src/shared/Config.luau`: todo el balance (criaturas, mundos y probabilidades, maná, racha, ruleta, mejoras).
- El mapa se genera en tiempo de ejecución (`src/server/MapBuilder.luau`). La tirada la decide `src/server/PortalService.luau` y el viaje se anima en `src/client/PortalController.luau`.
- Modelos y geometría son provisionales.

## Uso
1. `rojo serve` en esta carpeta.
2. En Studio, plugin de Rojo → Connect.
3. Para guardar datos en Studio: Game Settings → Security → *Enable Studio Access to API Services*.
