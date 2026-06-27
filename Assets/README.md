# Assets de WrathBags (iconos/texturas propias)

Pon aquí tus iconos/texturas para que el addon los use en vez de los dibujados a
mano. El cliente 3.3.5a **solo carga `.tga` o `.blp`** (NO `.png`).

## Formato de cada icono
- **Formato:** TGA 32-bit (con canal alfa) o BLP. Si exportas PNG, conviértelo a
  TGA antes (p.ej. con GIMP/Photoshop: "Export As… .tga", 32 bits).
- **Tamaño:** potencia de dos. Recomendado **64×64** (también vale 32×32).
- **Fondo:** transparente (alfa). El glifo dorado centrado; el fondo rojo del
  botón lo pinta el addon, así que el icono puede ser solo el glifo.

## Nombres de fichero esperados (uno por icono)
Coloca cada uno en esta carpeta con EXACTAMENTE este nombre:

| Fichero            | Icono (tu esquema)        | Dónde se usa                    |
|--------------------|---------------------------|---------------------------------|
| `sort.tga`         | flechas/orden             | botón Ordenar                   |
| `categories.tga`   | rejilla / lista           | botón Vista (modo)              |
| `edit.tga`         | + / lápiz                 | botón Categorías (editor)       |
| `search.tga`       | lupa                      | botón Buscar en todos           |
| `help.tga`         | ?                         | botón Ayuda                     |
| `transfer.tga`     | doble flecha (Transferir) | (futuro) transferencias         |
| `options.tga`      | engranaje (Opciones)      | (futuro) opciones               |
| `close.tga`        | X (Cerrar)                | (futuro) cerrar                 |
| `favorite.tga`     | estrella (Favorito)       | (futuro) búsquedas guardadas    |
| `log.tga`          | pergamino (Registro)      | (futuro) registro de hermandad  |
| `deposit.tga`      | lingote (Depósitos)       | (futuro) depósito               |
| `withdraw.tga`     | monedas (Retiradas)       | (futuro) retirada               |

Cuando dejes los ficheros aquí, avísame y cambio el código para cargarlos
(`Interface\AddOns\WrathBags\Assets\<nombre>`) en lugar de los glifos dibujados.
Mientras no estén, el addon sigue funcionando con los iconos dibujados a mano.
