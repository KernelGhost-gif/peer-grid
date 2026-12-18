#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
OUT="$ROOT/reference"
mkdir -p "$OUT"
gzip -dc "$ROOT/artifacts/peer-grid.ts.gz" > "$OUT/peer-grid.ts"
gzip -dc "$ROOT/artifacts/peer-grid.test.ts.gz" > "$OUT/peer-grid.test.ts"
gzip -dc "$ROOT/artifacts/demo.ts.gz" > "$OUT/demo.ts"
cat "$ROOT"/artifacts/SPEC.md.gz.part* | gzip -dc > "$OUT/SPEC.md"
cp "$ROOT/package.json" "$OUT/package.json"
cat > "$OUT/README.md" <<'EOF'
# Peer Grid PCCM reference core

Run `npm test` and `npm run demo` with Node.js >= 22.16.
See `SPEC.md` for the full protocol, state machine, security assumptions and red-team patch.
EOF
printf 'Materialized PCCM reference into %s\n' "$OUT"
