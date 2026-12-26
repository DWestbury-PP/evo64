#!/bin/bash
# Build the EVO64 demo cartridge. Needs python3, Java and KickAssembler.
#   KICKASS=/path/to/KickAss.jar ./build.sh
set -euo pipefail
cd "$(dirname "$0")"
JAVA="${JAVA:-java}"
if ! "$JAVA" -version >/dev/null 2>&1; then JAVA="$(brew --prefix openjdk)/bin/java"; fi
if [ -z "${KICKASS:-}" ] || [ ! -f "$KICKASS" ]; then
  echo "Set KICKASS to your KickAss.jar (http://theweb.dk/KickAssembler)" >&2; exit 1
fi
mkdir -p build
python3 tools/mklogo.py src/logo.txt build
python3 tools/mktube.py build/tube.bin
assemble() {
  if ! "$JAVA" -jar "$KICKASS" "$@" > build/assemble.log; then cat build/assemble.log >&2; exit 1; fi
  grep 'bytes' build/assemble.log || true
}
assemble src/main.asm -odir ../build -o build/demo.prg -symbolfile "$@"
python3 tools/pack.py build/demo.prg build/demo.pack
assemble src/cart.asm -odir ../build -binfile -o build/evo64-demo.bin
[ "$(wc -c < build/evo64-demo.bin)" -eq 16384 ] || { echo "cartridge image is not 16384 bytes" >&2; exit 1; }
echo "built build/evo64-demo.bin"
