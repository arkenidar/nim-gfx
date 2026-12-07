# Building Cairo + pixman for WASM

Milestone C needs pixman + Cairo cross-compiled to `wasm32-emscripten` (they are
not Emscripten ports; both use Meson). One-time result:
`build/src/libcairo.a` + `build/subprojects/pixman-0.44.2/pixman/libpixman-1.a`.

## One-time setup

    sudo apt install meson ninja-build
    # Debian emscripten: un-freeze the cache so ports can be fetched
    sudo chmod -R a+rwX /usr/share/emscripten/cache
    sudo sed -i 's/FROZEN_CACHE = True/FROZEN_CACHE = False/' /usr/share/emscripten/.emscripten

## Cross file

`wasm/emscripten.cross` (binaries `emcc`/`em++`/`emar`/`emranlib`/`emstrip`,
host `system=emscripten`, `cpu=wasm32`).

## pixman 0.44.2

    wget https://www.cairographics.org/releases/pixman-0.44.2.tar.gz && tar xf pixman-0.44.2.tar.gz
    cd pixman-0.44.2
    # emscripten auto-detects pthread; disable it:
    sed -i "s/dep_threads = dependency('threads')/dep_threads = dependency('threads-disabled-for-wasm', required: false)/" meson.build
    meson setup build --cross-file ../wasm/emscripten.cross -Ddefault_library=static \
      -Dgtk=disabled -Dlibpng=disabled -Dtests=disabled -Ddemos=disabled \
      -Dmmx=disabled -Dsse2=disabled -Dssse3=disabled -Dvmx=disabled \
      -Darm-simd=disabled -Dneon=disabled -Da64-neon=disabled -Dmips-dspr2=disabled \
      -Drvv=disabled -Dloongson-mmi=disabled -Dgnu-inline-asm=disabled -Dtls=disabled \
      --prefix=$HOME/wasm-deps/prefix
    ninja -C build && ninja -C build install

## cairo 1.18.6 (image backend only; freetype off until Milestone D)

    wget https://www.cairographics.org/releases/cairo-1.18.6.tar.xz && tar xf cairo-1.18.6.tar.xz
    cd cairo-1.18.6
    # 1) disable pthread detection (single-threaded WASM):
    sed -i "s/    if cc.links(files('meson-cc-tests\/pthread.c'), args: cflags + lflags, name: 'pthreads')/    if false \/\/ pthread disabled (single-threaded WASM)/" meson.build
    # 2) disable pthread in the bundled pixman subproject:
    sed -i "s/dep_threads = dependency('threads')/dep_threads = dependency('threads-disabled-for-wasm', required: false)/" subprojects/pixman-0.44.2/meson.build
    meson setup build --cross-file ../wasm/emscripten.cross -Ddefault_library=static \
      -Ddwrite=disabled -Dfontconfig=disabled -Dfreetype=disabled -Dpng=disabled \
      -Dquartz=disabled -Dtee=disabled -Dxcb=disabled -Dxlib=disabled -Dxlib-xcb=disabled \
      -Dzlib=disabled -Dtests=disabled -Dlzo=disabled -Dgtk2-utils=disabled -Dglib=disabled \
      -Dspectre=disabled -Dsymbol-lookup=disabled -Dc_args=-DCAIRO_NO_MUTEX=1 \
      -Dpixman:tests=disabled -Dpixman:demos=disabled -Dpixman:gtk=disabled -Dpixman:libpng=disabled \
      --prefix=$HOME/wasm-deps/prefix
    ninja -C build

Produces `build/src/libcairo.a` and
`build/subprojects/pixman-0.44.2/pixman/libpixman-1.a`.
