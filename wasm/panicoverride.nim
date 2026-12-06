# panicoverride.nim — required by `--os:standalone`.
#
# `--os:standalone` includes `$projectpath/panicoverride` and requires these two
# procs. Placeholder (no-op) handlers for now; replace with emscripten console
# logging when panic output matters.

proc rawoutput(msg: string) {.nimcall.} =
  discard

proc panic(msg: string) {.nimcall.} =
  discard
