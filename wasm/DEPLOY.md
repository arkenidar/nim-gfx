# Deploying the WASM demos

## URLs (maintainer's deployment)

- <https://arkenidar.com/web/wasm/>        — hub
- <https://arkenidar.com/web/wasm/gfx/>    — nim-gfx shapes + text demo
- <https://arkenidar.com/web/wasm/rememe/> — memory game

## Build & assemble (local)

    ./wasm/deploy.sh     # -> web/wasm/ staging tree (gfx/ + rememe/ + hub)

Each folder is **3 files** — `index.html` + `<name>.js` + `<name>.wasm` — the
font is embedded in the `.wasm` (no separate `.ttf`).

## Deploy (optional)

Publishing is opt-in. Set `DEPLOY_HOST` to an rsync destination and the deploy
script pushes; otherwise it only stages locally:

    DEPLOY_HOST='user@host:/var/www/you/web/wasm/' ./wasm/deploy.sh

Or run the rsync directly:

    rsync -av web/wasm/ user@host:/var/www/you/web/wasm/

## IMPORTANT: `.wasm` MIME type

The server MUST serve `.wasm` as `application/wasm`, or the browser refuses to
instantiate the module.

- Nginx:  `types { application/wasm wasm; }`
- Apache: `AddType application/wasm .wasm`
