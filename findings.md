# Findings

Unless stated otherwise: `Scenario02ProcessJobsInDynamicQueues`, 2,000,000 jobs, c7i.xlarge nodes with 64 workers,
placement group, Postgres 18.6 on EC2 m6id.4xlarge (16 vCPUs on 8 physical cores).

1. **Rollercoaster throughput**: dead tuples piling up. Fixed by `pg_aggressive_autovacuum=true`.
2. **Network latency**: the round trip is on each node's serialized fetch path (3 round trips per fetch, 2 more for
   the job that triggers the next one). Placement group: round trip 0.44 → 0.07 ms, 1 node 5,059 → 7,097 jobs/s.
3. **1 node**: the limit is the node's one-at-a-time fetch loop (about workers / 2 jobs per fetch), not the database.
   4xlarge and 8xlarge give the same ~7.2k jobs/s. 128 workers: +25%.
4. **Scenario01 from 2-3 nodes**: the fetch reads 270 → 726 blocks per call from 1 → 3 nodes for the same ~32.6
   jobs, while the database is ~54% busy. Scenario02 stays at 66-89 blocks from 1 to 8 nodes.
5. **Postgres settings at 6-8 nodes**:
   - rate-limiting the stats monitor: +31% at 8 nodes;
   - `shared_buffers=16GB`: +5-10%;
   - default `max_wal_size`: checkpoint every 5-8 s, WAL 2.65 → 4.8 kB per update, ~-20% at 6 nodes.
6. **Database size**: 4xlarge plateaus at ~25k jobs/s from 6 nodes, 8xlarge reaches ~37k at 8 nodes (same on RDS).
   The gain is CPU, not memory: `shared_buffers` is 16 GB on both and backends read ~0 blocks from disk.
7. **Connections, not CPU %, track lock waits**: per second within a run, busy connections correlate with
   `BufferContent` waits (r 0.4-0.87), DB CPU % doesn't (r 0.0-0.3).
8. **Fewer connections, same work, less CPU**: at 6 nodes (`max_wal_size=16GB shared_buffers=16GB`), pool 10 vs
   the default pool:
   - same blocks and context switches per job;
   - DB CPU per job 447 → 342 µs, lower in almost every code path, only ~13 µs of it lock code;
   - run queue 26.6 → 11.7 on 16 vCPUs;
   - `BufferContent` 12.25 → 1.70 connections;
   - throughput 25.4k → 26.3k jobs/s.
9. **Pool 10 at 8 nodes** (`shared_buffers=16GB`, default `max_wal_size`): 26.2k jobs/s, the best 4xlarge 8-node
   result. DB CPU 64% (median second 76%), run queue 17. `WALWrite` is now 40% of busy connections.
10. **RDS**: with the default pool, the WAL flush to EBS dominates. io2 beats gp3; a dedicated log volume is noise.
