# Peer Grid

Peer Grid is an offline-first decentralized networking and application platform for devices that must exchange data and coordinate work when cloud services, DNS, public relays, or continuous connectivity are unavailable.

## First implementation milestone: Proof-Carrying Custody Mesh (PCCM)

PCCM distinguishes four events that must never be conflated:

- **Transport receipt:** bytes reached a peer.
- **Provisional cache:** a peer fsynced a best-effort copy without acquiring exclusive custody rights.
- **Strict custody:** a peer fsynced a capsule and acquired a unique replication voucher through a namespace-scoped 3-of-4 witness certificate.
- **Delivery receipt:** the destination durably accepted the capsule.

The core implements signed content-addressed capsules, a checksummed append-only durable journal, generation-bound voucher transitions, retry-safe transfer IDs, witness certificates, and a separate partition-cache lane. A signature proves acceptance, not future honest storage or continuous availability.

## Run the reference implementation

Requires Node.js >= 22.16. Clone the repository, then run:

```bash
./scripts/unpack-reference.sh
cd reference
npm test
npm run demo
```

The extraction script materializes the compressed source, chaos tests, demo and full specification under `reference/`. The project has no third-party runtime dependencies.

## Repository layout

- `artifacts/` — compressed TypeScript sources and full protocol specification.
- `scripts/unpack-reference.sh` — deterministic extraction into readable files.
- `reference/SPEC.md` — architecture, discovery/routing, storage/consistency, compute model, wire schemas, red-team attacks and v2 mutation.
- `reference/peer-grid.ts` — executable PCCM custody state machine.
- `reference/peer-grid.test.ts` — chaos, double-spend and provisional-cache tests.

## Scope boundary

This is a tested custody-protocol reference core, not yet a complete deployed mesh platform. BLE/Wi-Fi/LoRa radio adapters, encrypted chunk storage, canonical CBOR framing, full CRDT codecs, erasure coding, namespace provisioning and deterministic WASM execution are specified or identified as follow-on layers, not claimed as implemented.
