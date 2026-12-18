# Peer Grid — Proof-Carrying Custody Mesh (PCCM)

**Architecture:** v0.2 reference design. **Implementation scope:** custody state machine, durable journal, vouchers, witness validation, provisional cache lane. **Primary deployment:** emergency, industrial, maritime and rural edge networks that may be disconnected for hours or days.

## 1. Failure model and guarantees

The system assumes intermittent links, asymmetric bandwidth, node churn, limited battery/storage, NAT/firewall hostility, untrusted peers and long partitions. There may be no DNS, cloud identity, bootstrap server or public relay. It does not promise delivery without a surviving copy and a temporal path to the destination.

PCCM separates four facts:

1. **Transport receipt:** bytes arrived at a next hop.
2. **Provisional cache:** an admitted peer durably cached bytes under local quota/expiry, without assuming exclusive responsibility.
3. **Strict custody:** an admitted peer durably stored the capsule and obtained a unique replication voucher through namespace witness authorization.
4. **Delivery:** the destination durably accepted the capsule and signed a delivery receipt.

A signature proves a key made an acceptance statement; it does not prove future availability, honesty, or preservation of bytes. Conditional delivery requires an unexpired surviving copy, a temporal contact path, sufficient transfer capacity, and a routing policy that does not starve the destination.

## 2. Architecture and discovery

### Symmetric peers and per-object roles

Every node may originate, carry, cache, store, execute or consume objects. Roles are capabilities scoped to an object:

- Origin: signs immutable capsule content and creates initial replication vouchers.
- Transit cache: stores a provisional copy under local quota, expiry and hop policy.
- Custodian: owns a strict voucher and retention obligation.
- Destination: verifies and durably accepts the capsule.
- Witness: one of four namespace authorities that signs voucher-generation transitions.
- Executor: optional worker for deterministic sandboxed tasks.

No global supernode is required. Four witnesses are configured by an offline signed namespace manifest. A strict transfer requires three distinct witness signatures. Under durable compare-and-move behavior and at most one Byzantine witness, any two 3-of-4 quorums intersect in at least two witnesses, including one honest witness. If fewer than three cooperate, strict transfer blocks by design.

### DNS-free bootstrap

1. QR, NFC, USB, removable media or deployment images carry signed peer cards and namespace trust roots.
2. mDNS/multicast, BLE advertisements/GATT, Wi-Fi Direct/Aware and IPv6 link-local discover nearby peers.
3. Peers exchange signed contact cards containing observed endpoints, capabilities, transport and expiry.
4. LoRa carries compact rendezvous hints, urgency, peer fingerprints and summaries only; payloads move over a later higher-capacity contact.
5. UDP hole punching is attempted only when peers already have candidate endpoints and a path to exchange them.

A symmetric NAT or a physically disconnected network may have no direct route. Without STUN, public relays or prior encounters, arbitrary strangers cannot be discovered through unrelated NATs. The fallback is an encountered carrier, locally provisioned relay or physical data exchange.

### Identity and security

- Node identity: Ed25519; NodeID = SHA-256(public-key encoding).
- Session agreement: X25519; traffic keys via HKDF-SHA-256.
- Production transport encryption: ChaCha20-Poly1305 with unique nonces using a reviewed crypto library.
- Namespace admission: signed membership manifest or offline authority credential; open networks cannot be Sybil-free without a scarce admission resource.
- Payloads are encrypted before chunking; epoch keys are wrapped for admitted members.
- Revocation is only known after it propagates. Rotate namespace epochs for future content; copied plaintext cannot be remotely erased.

### Transport adapters

| Adapter | Purpose | Constraint |
|---|---|---|
| LAN/Ethernet | bulk sync | local-only reachability |
| Wi-Fi Direct/Aware | nearby high-rate transfer | platform/group-owner asymmetry |
| QUIC/UDP | multiplexed streams, congestion control, resumable bulk | blocked by some NATs/firewalls |
| UDP hole punch | direct-path attempt | best effort |
| BLE GATT/L2CAP | discovery and small/medium chunks | MTU and background limits |
| LoRa bridge | beacons and compact summaries | airtime/duty-cycle; no bulk |
| USB/removable media | offline ferry and bulk sync | physical custody |

Each adapter provides discover/authenticate/control/chunk/pause/resume/link-cost/max-frame/contact-end operations. An adapter never issues application delivery acknowledgements.

## 3. DTN routing and replication

Each node maintains a bounded local encounter graph: authenticated peer, first/last contact, duration, bytes, directionality, failure domain and transport cost. Direct encounter predictability may update as:

`P(a,b) := P(a,b) + (1-P(a,b))P_init`

Transitive hints:

`P(a,d) := P(a,d) + (1-P(a,d))P(a,b)P(b,d)beta`

Decay:

`P := P * gamma^elapsed_periods`

Only locally observed authenticated encounters update trusted estimates. Candidate next-hop utility:

`U = w1*P(peer,dest) + w2*encounter_rate + w3*failure_domain_novelty - w4*queue_delay - w5*energy_cost - w6*transfer_cost`

Weights are measured deployment parameters, not universal constants. Peer-advertised scores are untrusted. Retain multiple candidates across independent transports/failure domains; preserve the last strict source copy until valid strict custody or destination delivery is confirmed.

Small critical objects receive multiple full copies across independent failure domains. Large payloads may use Reed–Solomon 6 data + 4 parity shards: any six of ten reconstruct; four missing holders are survivable only if failures are sufficiently independent. Send metadata/manifests before bulk payloads; use bounded retries, per-contact byte budgets and resumable content-addressed chunks. Never unrestricted-flood.

## 4. Capsule, voucher and durable custody protocol

A capsule is immutable:

`capsule_id = SHA-256(canonical(CapsuleContent))`

`CapsuleContent = {origin_id, namespace_id, destination_id, created_at, expires_at, priority, hop_limit, payload_root, payload_length, encryption_epoch, schema_id}`

The signed origin envelope binds the content and capsule ID. A manifest binds chunk index/hash/length and coding parameters. Chunks are independently hash-verified, staged, fsynced and atomically promoted.

A strict voucher is:

`Voucher = {voucher_id, capsule_id, owner_id, generation}`

A transfer move is:

`Move = {transfer_id, capsule_id, voucher_id, from_id, to_id, from_generation, to_generation, prepared_receipt_digest}`

Protocol:

1. Sender offers a specific voucher and capsule.
2. Receiver verifies the origin envelope and payload, writes the capsule plus pending transfer, fsyncs, and signs PREPARED.
3. Three of four configured witnesses sign the exact Move. Witnesses durably compare-and-move the voucher from generation g to g+1 and refuse conflicting moves.
4. Receiver atomically journals capsule, new voucher owner and signed CUSTODY_RECEIPT, then fsyncs.
5. Sender verifies the receipt and only then removes its voucher.
6. Retries use the same transfer_id; duplicate messages are idempotent. Following crash after witness authorization, retry that exact transition. A stranded voucher may reduce availability but must not permit a second owner.

A strict receipt proves durable acceptance at that time, not future retention. Later random read-back challenges and replica diversity can detect loss but cannot force an untrusted device to preserve bytes.

## 5. Storage, consistency and sync

Actor-signed application operation:

`Op = {namespace, epoch, actor_id, actor_seq, prev_hash, deps, hlc, kind, payload_hash, payload, signature}`

Actor sequence is monotonic; prev_hash creates an actor chain; deps are dotted vector-clock frontiers. HLC is a hint, not a global ordering authority. A repeated actor/sequence with a different predecessor is a fork: preserve both signed branches, quarantine later writes from that actor, and apply namespace/human resolution.

Use type-specific CRDTs: OR-set for labels, multi-value register for concurrent fields, PN-counter for appropriate counts, escrow/bounded-counter rights for scarce inventory, append-only events for attribution. No universal last-write-wins for safety-critical fields.

Anti-entropy is HELLO (versions/epochs/resources), SUMMARY (actor heads/Merkle roots/frontiers), Merkle range proof, WANT, CHUNK, ACK_RECEIVED, then separate durable CUSTODY_RECEIPT. Narrow links send epoch/critical actor heads first. Transport ACK never implies custody. Resume by chunk ID and byte range.

GC requires every active member in a membership epoch to acknowledge a dominating snapshot frontier, or a signed administrative retirement policy. Retain tombstones until stable frontier passes. Evict expired provisional cache first, then regenerable cache, then low-priority unpinned shards. Never silently discard pinned critical records; emit signed storage-loss events. Namespace quotas prevent resource starvation. Peer clocks are untrusted: local monotonic acceptance and bounded lifetime clamps govern local retention.

## 6. Fault-tolerant computation

`WorkID = H(module_hash || runtime_profile || input_hashes || canonical_parameters || ABI_version)`

Use deterministic WASM with clocks, ambient randomness, filesystem, network and arbitrary host calls disabled. Fix floating-point semantics or use integer/fixed-point arithmetic. Enforce fuel, memory, output-size and wall-budget limits. Tasks form an immutable DAG with deterministic partition boundaries and idempotent output keys.

For critical tasks, assign nine independent workers across distinct failure domains and require three matching result hashes. Under at most two Byzantine workers and at most four crash/dropout workers among those nine, at least three honest replicas remain. If quorum is absent, do not commit. This is redundant deterministic execution, not a succinct proof; worst-case execution cost is 9x.

Checkpoint at deterministic boundaries and bind module/runtime, input cursor, DAG frontier and snapshot hash. Store 6-of-10 erasure-coded checkpoint shards across failure domains. Four missing shard holders leave six reconstructable shards, assuming no correlated outage. Each result binds WorkID, runtime, input root, lease epoch, output root and checkpoint parent.

## 7. Wire protocol

All multi-byte integers are network byte order. Fixed header is 128 bytes:

| Field | Bytes |
|---|---:|
| magic PGRD | 4 |
| version, type | 1, 1 |
| flags | 2 |
| header_len | 2 |
| payload_len | 4 |
| message_id | 16 |
| source_node_id | 32 |
| destination_node_id | 32 |
| session_nonce | 16 |
| hop_limit, priority | 1, 1 |
| lifetime_hint_ms | 8 |
| sender_sequence | 8 |

LoRa uses a compact microframe, never the full header or bulk body. Message codes: HELLO 0x01, AUTH 0x02, CONTACT_CARD 0x03; SUMMARY 0x10, WANT 0x11, CHUNK 0x12, ACK_RECEIVED 0x13; CUSTODY_OFFER 0x20, PREPARED 0x21, VOUCHER_MOVE 0x22, COMMIT 0x23, CUSTODY_RECEIPT 0x24, TRANSIT_CACHE 0x25, TRANSIT_RECEIPT 0x26, DELIVERY_RECEIPT 0x27; APP_OP 0x30, MERKLE_PROOF 0x31; TASK_OFFER 0x40, TASK_RESULT 0x41, CHECKPOINT 0x42; FLOW_PAUSE 0x50.

Wire body encoding is deterministic CBOR with definite lengths. The code reference uses sorted-key JSON for dependency-free signing examples; it is not the production wire encoding.

Peer contact state: COLD → DISCOVERED → AUTHENTICATED → SESSION → SUMMARY_SYNC → TRANSFERRING → QUIESCENT → CONTACT_LOST (or REJECTED). Strict custody: CREATED → OFFERED → PREPARED → WITNESS_AUTHORIZED → COMMITTED → IN_TRANSIT → DELIVERED. Provisional cache: OFFERED → LOCAL_QUOTA_CHECK → CACHE_FSYNC → PROVISIONAL_RECEIPT → EXPIRE_OR_PROMOTE.

## 8. Red-team findings and v2 patch

1. **Sybil flood:** generated keys are not unique people. Require namespace credentials/physical introduction, quotas per credential and failure domain, bounded unknown-peer handshakes and per-radio airtime budgets. Open mesh Sybil resistance requires an explicit scarce resource.
2. **Eclipse capture:** attacker fills neighbor view and withholds paths. Use authenticated observed encounters, diverse transports/domains, exploration dials and multiple next-hop candidates; never trust peer-advertised route scores.
3. **Voucher double-spend / false custody:** sender signs conflicting local transfers or receiver deletes bytes after receipt. Fixed voucher IDs, monotonic generations and 3-of-4 witness compare-and-move prevent conflicting authorized ownership under the stated Byzantine assumption. Audits can detect retention failures, not prevent them.
4. **Compute result forgery:** bind output to WorkID/runtime/input/lease/checkpoint, require three matching of nine distinct workers and do not commit without quorum.

**Fatal flaw in strict-only v1:** requiring three witnesses for every new replica blocks custody transfer when a partition isolates the quorum.

**v2 mutation — dual lanes:** retain the strict 3-of-4 voucher lane, but allow an admitted peer to fsync bounded provisional cache copies during a partition. A TRANSIT_RECEIPT says PROVISIONAL_CACHE, never CUSTODY; it creates no voucher, cannot release the last strict source and is subject to local quota, expiry, hop and eviction policy. When quorum returns, the source may promote a cached peer using the normal strict transfer.

Trade-off: partition availability and low-latency opportunistic carrying improve, but global replica count is not bounded for provisional copies; duplicate storage and eviction pressure increase. Strict ownership still requires quorum latency.

## 9. Implementation status and production gates

Implemented in the reference: Ed25519 identity/signatures, SHA-256 capsule IDs, checksummed append-only journal with fsync-before-receipt, crash replay, voucher genesis, prepare/commit transfer, 3-of-4 witness moves, sender finalization, idempotent retry and provisional cache quota/hop/expiry handling. Chaos tests cover partition, 40% participant attrition, restart, final delivery, stale voucher double-spend and cache-lane semantics.

Not implemented yet: production BLE/Wi-Fi/LoRa adapters, namespace key provisioning/rotation, deterministic CBOR, encrypted-at-rest chunk store, complete Merkle/CRDT codecs, Reed–Solomon object pipeline, deterministic WASM runtime, task scheduler, hardware monotonic counters and model-checked witness state. Before safety-critical deployment: cross-language test vectors, fuzzing, crash injection, model checking, real-radio energy/airtime benchmarks and independent cryptographic review are required.
