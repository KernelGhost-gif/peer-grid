# Peer Grid — Proof-Carrying Custody Mesh (PCCM)

**Architecture:** v0.3 reference design. **Implementation scope:** custody state machine, durable journal, vouchers, witness validation, provisional cache lane, crash recovery. **Primary deployment:** emergency, industrial, maritime and rural edge networks that may be disconnected for hours or days.

## 1. Failure model and guarantees

The system assumes intermittent links, asymmetric bandwidth, node churn, limited battery/storage, NAT/firewall hostility, untrusted peers and long partitions. There may be no DNS, cloud identity, bootstrap server or public relay. It does not promise delivery without a surviving copy and a temporal path to the destination.

PCCM separates four facts: transport receipt, provisional cache, strict custody and destination delivery. A provisional cache receipt never transfers an exclusive replication right. Strict custody is a durable receiver acceptance plus a namespace-scoped 3-of-4 witness certificate for a generation-bound voucher move. A signature proves a key made an acceptance statement, not future retention, honesty or availability.

## 2. Architecture and discovery

### Symmetric peer roles

Any device may originate, carry, cache, store or consume. Roles are object-scoped capabilities:

- Origin signs capsule content and creates replication vouchers.
- Transit cache stores a best-effort copy under local quota, expiry and hop limits.
- Custodian owns a strict voucher and retention obligation.
- Destination durably accepts the capsule.
- Witness is one of four namespace authorities.
- Executor is an optional deterministic workload worker.

No always-on supernode is needed. Four witnesses are configured by an offline signed namespace manifest. A strict transfer requires three distinct witness signatures. Any two 3-of-4 quorums intersect in at least two witnesses; with at most one Byzantine witness, at least one honest witness is shared. If fewer than three cooperate, strict transfer blocks by design.

### DNS-free bootstrap

Signed peer cards arrive via QR/NFC/USB/removable media. Nearby discovery uses mDNS/multicast, BLE advertisements/GATT, Wi-Fi Direct/Aware and IPv6 link-local. Peers exchange signed contact cards with observed endpoints, capabilities, transport and expiry. LoRa carries small rendezvous hints and summaries, not bulk objects. UDP hole punching is attempted only when candidate endpoints can be exchanged.

No design can make arbitrary strangers discover one another through unrelated symmetric NATs without an encounter, a pre-known endpoint, or a relay. Peer Grid does not hide this dependency.

### Identity and transports

Node identity: Ed25519; NodeID = SHA-256(public-key encoding). Session agreement: X25519; HKDF-SHA-256. Production payload encryption: ChaCha20-Poly1305 with unique nonces and reviewed crypto libraries. Membership and witness keys come from an offline namespace manifest. Open networks cannot be Sybil-free without an explicit scarce admission resource.

| Adapter | Intended use | Limitation |
|---|---|---|
| LAN/Ethernet | bulk synchronization | local-only reachability |
| Wi-Fi Direct/Aware | nearby high-rate transfer | platform and group-owner asymmetry |
| QUIC/UDP | multiplexed bulk transfer, congestion control, resume | can be blocked by NAT/firewalls |
| UDP hole punch | direct-path attempt | best effort only |
| BLE GATT/L2CAP | discovery and small chunks | MTU/background limits |
| LoRa bridge | beacon and compact summary | airtime/duty-cycle; no bulk |
| USB/removable media | offline ferry | physical transfer |

Adapters expose discover/authenticate/control/chunk/pause/resume/link-cost/max-frame/contact-end operations. An adapter never issues application delivery receipts.

## 3. DTN routing and replication

Each node maintains a bounded local encounter graph: authenticated peer, first/last contact, duration, bytes, directionality, failure domain and transport cost. Direct encounter predictability:

`P(a,b) := P(a,b) + (1-P(a,b))P_init`

Transitive hint:

`P(a,d) := P(a,d) + (1-P(a,d))P(a,b)P(b,d)beta`

Decay:

`P := P * gamma^elapsed_periods`

Only locally observed authenticated encounters update trusted estimates. Candidate utility:

`U = w1*P(peer,dest) + w2*encounter_rate + w3*failure_domain_novelty - w4*queue_delay - w5*energy_cost - w6*transfer_cost`

Weights must be measured per deployment. Peer-advertised scores are untrusted. Preserve multiple next hops across independent transports/failure domains; retain the last strict source copy until valid strict custody or destination delivery.

Small critical objects receive independent full copies. Large objects may use Reed–Solomon 6 data + 4 parity shards: any six of ten reconstruct, subject to failure independence. Send metadata before payload, respect per-contact byte budgets, and resume content-addressed chunks.

## 4. Capsule, voucher and durable transfer

Immutable capsule:

`capsule_id = SHA-256(canonical(CapsuleContent))`

`CapsuleContent = {origin_id, namespace_id, destination_id, created_at, expires_at, priority, hop_limit, payload_root, payload_length, encryption_epoch, schema_id}`

An origin signature binds the content and ID. A manifest binds chunk index/hash/length and coding parameters. Chunks are staged, hash-verified, fsynced and atomically promoted.

Voucher:

`Voucher = {voucher_id, capsule_id, owner_id, generation}`

Move transcript:

`Move = {transfer_id, capsule_id, voucher_id, from_id, to_id, from_generation, to_generation, prepared_receipt_digest}`

Transfer sequence:

1. Sender offers a specific voucher and capsule.
2. Receiver verifies content, stages the payload, journals a pending transfer and fsyncs before signing PREPARED.
3. Three witnesses sign the exact move. Each witness durably compares the current owner/generation and records one accepted transition before its signature leaves the process.
4. Receiver atomically journals capsule, new voucher owner and signed CUSTODY_RECEIPT, then fsyncs.
5. Sender verifies the receipt and only then releases its voucher.
6. Retries use the same transfer ID and transcript. A crash after witness authorization retries that exact move; conflicting moves are rejected.

A strict receipt proves durable acceptance at that time, not future retention. Random read-back challenges and replica diversity can detect loss but cannot force an untrusted peer to preserve data.

## 5. Storage, consistency and anti-entropy

Actor-signed application operation:

`Op = {namespace, epoch, actor_id, actor_seq, prev_hash, deps, hlc, kind, payload_hash, payload, signature}`

Actor sequence is monotonic; prev_hash creates an actor chain; deps are dotted causal frontiers. HLC is a hint, not a global ordering authority. Same actor/sequence with different predecessor is a fork: preserve signed branches and quarantine later writes from that actor pending resolution.

Use type-specific CRDTs: OR-set for labels, multi-value register for concurrent fields, PN-counter for appropriate counts, escrow/bounded-counter rights for scarce inventory, append-only events for attribution. Do not use universal last-write-wins for safety-critical fields.

Anti-entropy: HELLO (versions/epochs/resources), SUMMARY (actor heads/Merkle roots/frontiers), Merkle range proof, WANT, CHUNK, ACK_RECEIVED, then separate durable CUSTODY_RECEIPT. Narrow links exchange metadata and critical actor heads first. Resume by chunk ID/range. Transport ACK never implies custody.

GC requires active members in a membership epoch to acknowledge a dominating snapshot frontier or a signed administrative retirement policy. Retain tombstones until stable frontier passes. Evict expired provisional cache first, then regenerable cache, then low-priority unpinned shards. Never silently discard pinned critical records; emit signed storage-loss events. Local monotonic acceptance and TTL clamps govern retention because peer clocks are untrusted.

## 6. Fault-tolerant compute

`WorkID = H(module_hash || runtime_profile || input_hashes || canonical_parameters || ABI_version)`

Use deterministic WASM with clocks, ambient randomness, filesystem, network and arbitrary host calls disabled. Fix floating-point semantics or use integer/fixed-point arithmetic. Enforce fuel, memory and output-size limits. Tasks form immutable DAGs with deterministic partition boundaries and idempotent output keys.

For critical tasks, assign nine workers across distinct failure domains and require three matching result hashes. Under at most two Byzantine workers and at most four crash/dropout workers, at least three honest replicas remain. If quorum is absent, do not commit. This is redundant execution, not a succinct proof; worst-case compute cost is 9x. Checkpoints bind module/runtime, input cursor, DAG frontier and snapshot hash; 6-of-10 checkpoint shards allow reconstruction after four missing holders if failures are independent.

## 7. Wire protocol

Fixed header is 128 bytes, network byte order:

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

LoRa uses a compact microframe only. Message codes: HELLO 0x01, AUTH 0x02, CONTACT_CARD 0x03; SUMMARY 0x10, WANT 0x11, CHUNK 0x12, ACK_RECEIVED 0x13; CUSTODY_OFFER 0x20, PREPARED 0x21, VOUCHER_MOVE 0x22, COMMIT 0x23, CUSTODY_RECEIPT 0x24, TRANSIT_CACHE 0x25, TRANSIT_RECEIPT 0x26, DELIVERY_RECEIPT 0x27; APP_OP 0x30, MERKLE_PROOF 0x31; TASK_OFFER 0x40, TASK_RESULT 0x41, CHECKPOINT 0x42; FLOW_PAUSE 0x50.

Production wire bodies use deterministic CBOR with definite lengths. The TypeScript reference uses sorted-key JSON to keep signing examples dependency-free; it is not the production wire encoding.

State machines: peer COLD→DISCOVERED→AUTHENTICATED→SESSION→SUMMARY_SYNC→TRANSFERRING→QUIESCENT→CONTACT_LOST (or REJECTED). Strict custody CREATED→OFFERED→PREPARED→WITNESS_AUTHORIZED→COMMITTED→IN_TRANSIT→DELIVERED. Provisional cache OFFERED→QUOTA_CHECK→CACHE_FSYNC→PROVISIONAL_RECEIPT→EXPIRE_OR_PROMOTE.

## 8. Red-team and v2 mutation

1. **Sybil flood:** key possession is not uniqueness. Require namespace credentials/physical introduction, quota per credential/failure domain, bounded unknown-peer handshakes and radio airtime budgets. Open mesh Sybil resistance needs a scarce admission resource.
2. **Eclipse capture:** use locally observed authenticated encounters, diverse transports/domains, exploration dials and multiple next hops. Never trust peer-advertised route scores.
3. **Voucher double-spend / false custody:** fixed voucher IDs, monotonic generations and 3-of-4 compare-and-move prevent conflicting authorized ownership under at most one Byzantine witness. Audits can detect retention failures, not prevent them.
4. **Compute forgery:** bind output to WorkID/runtime/input/lease/checkpoint; require three matching results from nine distinct workers; do not commit without quorum.

### Architectural fatal flaw and v2 patch

Strict-only v1 requires three witnesses for every new replica. A partition leaving only two reachable witnesses prevents new strict custody exactly when disconnected operation needs more carrying capacity.

V2 adds a separate **provisional transit-cache lane**. An admitted peer can fsync a bounded cache copy and sign a receipt explicitly marked `PROVISIONAL_CACHE`. It gains no voucher, cannot release the last strict source, and is governed by local quota, expiry, hop and eviction policies. It can be promoted to strict custody after quorum returns.

**Trade-off:** better partition availability and lower latency for opportunistic carrying; more duplicate bytes and local storage pressure; global provisional replica count is not guaranteed. Strict ownership still requires quorum latency.

### Critical implementation flaw found and patched

The initial journal replay ignored a partial final record but left its bytes on disk. The next append could concatenate valid JSON to the fragment and poison the next restart. V2 scans the journal as bytes, truncates to the last complete newline-terminated frame using `ftruncate`, and `fsync`s before accepting new writes. Complete checksum-invalid frames still fail closed.

The original stale lock required manual cleanup after process death. V2 writes PID plus a random lock token and reclaims only after local `process.kill(pid, 0)` returns `ESRCH`. Malformed locks, symlinks, live PIDs, `EPERM`, PID reuse ambiguity and other errors fail closed. Stale rename is atomic; lock release checks the owner token. This is a same-host lock, not a distributed lock for shared network filesystems.

The v2 chaos suite has four tests: partition plus 40% participant loss and final delivery; stale-voucher double-spend rejection; provisional caching without mislabeling custody; and torn-tail plus stale-lock crash recovery.

## 9. Production blockers

Not yet implemented: production BLE/Wi-Fi/LoRa adapters, namespace provisioning and witness rotation, deterministic CBOR test vectors, encrypted-at-rest chunk store, complete CRDT/Merkle sync, Reed–Solomon object pipeline, deterministic WASM runtime/task scheduler, hardware monotonic counters, fuzzing, model checking and independent cryptographic review. The current code is a tested custody protocol core, not a production-certified life-safety system.
