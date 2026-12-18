# Peer Grid

Peer Grid is an offline-first, decentralized networking and application platform for devices that must continue exchanging data and coordinating work when cloud services, DNS, public relays, or continuous connectivity are unavailable.

## First implementation milestone: Proof-Carrying Custody Mesh (PCCM)

The first engineering milestone is a custody substrate that distinguishes:

- **Transport receipt:** bytes reached a peer.
- **Provisional cache:** a peer fsynced a best-effort copy without acquiring exclusive custody rights.
- **Strict custody:** a peer fsynced the capsule and acquired a unique replication voucher through a namespace-scoped 3-of-4 witness certificate.
- **Delivery receipt:** the destination durably accepted the capsule.

PCCM uses signed content-addressed capsules, durable journals, generation-bound voucher transitions, retry-safe transfer IDs, causal application operations, and a separate partition-cache lane. It does not claim that signatures can prove a device will remain powered or honest.

## Reference bundle

The complete Phase 1–5 architecture, protocol schemas, implementation, chaos tests and red-team mutation are in [artifacts/peer-grid-reference.zip](artifacts/peer-grid-reference.zip). The bundle contains:

- `SPEC.md` — failure mining, scored selection, architecture, storage/consistency, compute, wire protocol and red-team report.
- `peer-grid.ts` — executable TypeScript custody engine.
- `peer-grid.test.ts` — partition, 40% attrition, restart, double-spend and provisional-cache tests.
- `demo.ts` and `package.json`.

## Run the reference tests

Requires Node.js >= 22.16:

```bash
unzip artifacts/peer-grid-reference.zip
cd peer-grid-reference
npm test
npm run demo
```

The reference implementation is a protocol-core milestone, not yet a full radio mesh product. BLE/Wi-Fi/LoRa adapters, production namespace provisioning, encrypted chunk storage, CRDT codecs, erasure coding and deterministic WASM execution remain separate implementation layers. See `SPEC.md` for explicit guarantees and limitations.
