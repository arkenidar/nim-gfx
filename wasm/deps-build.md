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

`wasm/emscripten.cross` is **generated** from the template `wasm/emscripten.cross.in`
(binaries `emcc`/`em++`/`emar`/`emranlib`/`emstrip`, host `system=emscripten`,
`cpu=wasm32`). Generate it for your machine — the commands below install to
`$HOME/wasm-deps/prefix`:

    WASM_DEPS="${WASM_DEPS:-$HOME/wasm-deps/prefix}"
    sed "s|@WASM_DEPS@|$WASM_DEPS|" wasm/emscripten.cross.in > wasm/emscripten.cross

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

## Text stack: freetype + harfbuzz + cairo-ft (Milestone D)

### Cross-file fix (required)
Add `pkgconfig = 'pkg-config'` to `[binaries]` — otherwise meson logs
"Pkg-config binary missing" and cannot find prefix libs (pixman/freetype).

### freetype 2.13.3

    wget https://download.savannah.gnu.org/releases/freetype/freetype-2.13.3.tar.xz && tar xf freetype-2.13.3.tar.xz
    cd freetype-2.13.3
    meson setup build --cross-file ../wasm/emscripten.cross -Ddefault_library=static \
      -Dbrotli=disabled -Dbzip2=disabled -Dharfbuzz=disabled -Dpng=disabled \
      -Dtests=disabled -Dzlib=disabled -Dmmap=disabled --prefix=$HOME/wasm-deps/prefix
    ninja -C build && ninja -C build install

### harfbuzz 10.2.0 (core only: no freetype/glib/icu integration)

    wget https://github.com/harfbuzz/harfbuzz/releases/download/10.2.0/harfbuzz-10.2.0.tar.xz && tar xf harfbuzz-10.2.0.tar.xz
    cd harfbuzz-10.2.0
    sed -i "s/thread_dep = dependency('threads', required: false)/thread_dep = dependency('threads-disabled-for-wasm', required: false)/" meson.build
    meson setup build --cross-file ../wasm/emscripten.cross -Ddefault_library=static \
      -Dglib=disabled -Dgobject=disabled -Dcairo=disabled -Dchafa=disabled -Dicu=disabled \
      -Dgraphite=disabled -Dgraphite2=disabled -Dfreetype=disabled -Dgdi=disabled \
      -Ddirectwrite=disabled -Dcoretext=disabled -Dwasm=disabled -Dtests=disabled \
      -Dintrospection=disabled -Ddocs=disabled -Ddoc_tests=false -Dutilities=disabled \
      -Dbenchmark=disabled -Dwith_libstdcxx=false -Dexperimental_api=false \
      --prefix=$HOME/wasm-deps/prefix
    ninja -C build && ninja -C build install

### pixman: also needs PIXMAN_NO_TLS (no pthread *and* no TLS)
Add `-Dc_args=-DPIXMAN_NO_TLS=1` to the pixman build above (otherwise
`pixman-compiler.h` errors: "Unknown thread local support").

### cairo: rebuild with the freetype backend enabled

    cd cairo-1.18.6
    meson setup build --cross-file ../wasm/emscripten.cross -Ddefault_library=static \
      -Ddwrite=disabled -Dfontconfig=disabled -Dfreetype=enabled -Dpng=disabled \
      -Dquartz=disabled -Dtee=disabled -Dxcb=disabled -Dxlib=disabled -Dxlib-xcb=disabled \
      -Dzlib=disabled -Dtests=disabled -Dlzo=disabled -Dgtk2-utils=disabled -Dglib=disabled \
      -Dspectre=disabled -Dsymbol-lookup=disabled -Dc_args=-DCAIRO_NO_MUTEX=1 \
      --prefix=$HOME/wasm-deps/prefix
    ninja -C build && ninja -C build install

## App build (deps prefix)

The Nim sources resolve the deps prefix at **compile time** (see
`src/wasmdeps.nim`): default `$HOME/wasm-deps/prefix`, overridable via
`WASM_DEPS=/custom/prefix`. No source edit is needed to build on a new machine.

### Text test link order
`libcairo.a libpixman-1.a libfreetype.a libharfbuzz.a -lm -lc++` (harfbuzz has
C++ objects, so `-lc++` is required). The test font is copied into `wasm/` and
embedded: `cp /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf wasm/` + passL
`--embed-file=wasm/DejaVuSans.ttf` (embedded at `/wasm/DejaVuSans.ttf`).
