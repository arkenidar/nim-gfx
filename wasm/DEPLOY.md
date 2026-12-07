# Deploying the WASM demos

## URLs

- <https://arkenidar.com/web/wasm/>        — hub
- <https://arkenidar.com/web/wasm/gfx/>    — nim-gfx shapes + text demo
- <https://arkenidar.com/web/wasm/rememe/> — memory game

## Build & assemble (local)

    ./wasm/deploy.sh     # -> web/wasm/ staging tree (gfx/ + rememe/ + hub)

Each folder is **3 files** — `index.html` + `<name>.js` + `<name>.wasm` — the
font is embedded in the `.wasm` (no separate `.ttf`).

## Deploy to arkenidar.com (Contabo)

    rsync -av web/wasm/ USER@contabo2:/var/www/arkenidar.com/web/wasm/   # adjust path/user

## IMPORTANT: `.wasm` MIME type

The server MUST serve `.wasm` as `application/wasm`, or the browser refuses to
instantiate the module.

- Nginx:  `types { application/wasm wasm; }`
- Apache: `AddType application/wasm .wasm`
