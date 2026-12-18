# Peer Grid

Peer Grid is an offline-first decentralized networking and application platform for devices that must exchange data and coordinate work when cloud services, DNS, public relays or continuous connectivity are unavailable.

## First implementation milestone: Proof-Carrying Custody Mesh (PCCM)

PCCM distinguishes transport receipt, provisional cache, strict custody and destination delivery. A provisional cache receipt never transfers an exclusive replication right. Strict custody requires a durable receiver commit and a namespace-scoped 3-of-4 witness certificate for a generation-bound voucher move.

The reference core implements signed content-addressed capsules, a checksummed append-only journal, fsync-before-receipt, torn-tail recovery, dead-local-PID lock recovery, witness-authorized voucher transitions, idempotent retries and a separate partition-cache lane. A signature proves acceptance, not future honest storage or continuous availability.

## Run the reference implementation

Requires Node.js >= 22.16:

```bash
./scripts/unpack-reference.sh
cd reference
npm test
npm run demo
```

The script materializes the compressed TypeScript source, chaos tests and demo into readable files under `reference/`.

## Repository contents

- `SPEC.md` — architecture, DTN routing, storage/consistency, compute, wire schemas, attacks and v2 mutation.
- `artifacts/` — compressed TypeScript engine, tests and demo.
- `scripts/unpack-reference.sh` — deterministic extraction.
- `package.json` — Node.js runtime/test commands.

The chaos suite contains four tests, including a simulated process crash with a torn journal tail and stale writer lock. It verifies recovery and safe subsequent writes.

## Scope boundary

This is a tested custody-protocol reference core, not a complete deployed mesh product. BLE/Wi-Fi/LoRa drivers, production namespace provisioning, canonical CBOR, complete CRDT/Merkle sync, erasure-coded storage and deterministic WASM execution remain explicit follow-on work; see `SPEC.md`.
