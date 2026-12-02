# Axiom Hive

**Supportive utility layers for payment and financial systems** — observability, enrichment, reconciliation, and diagnostics that amplify without displacing.

[![Build](https://github.com/axiom-hive/axiom-hive/workflows/CI/badge.svg)](https://github.com/axiom-hive/axiom-hive/actions)
[![Security](https://github.com/axiom-hive/axiom-hive/workflows/Security/badge.svg)](https://github.com/axiom-hive/axiom-hive/actions/workflows/security.yml)
[![Docs](https://github.com/axiom-hive/axiom-hive/workflows/Docs/badge.svg)](https://axiom-hive.io/docs)
[![License](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)
[![Contributor Covenant](https://img.shields.io/badge/Contributor%20Covenant-v2.1-ff69b4.svg)](governance/CODE_OF_CONDUCT.md)

---

## What Is Axiom Hive?

Axiom Hive builds **read-only utility layers** that sit alongside your existing payment infrastructure — core ledgers, gateways, processors, terminals — and provide:

| Capability | Description | Non-Disruption Guarantee |
|------------|-------------|--------------------------|
| **Unified Observability** | Single pane across ledger, gateway, processor, NFC | CDC/API/SFTP listeners — `SELECT`/`GET` only |
| **Transaction Enrichment** | MCC categorization, BIN intelligence, geo-tagging | Post-process; source records untouched |
| **Reconciliation Assist** | Match internal ↔ processor ↔ network; variance reports | Generates reports; no auto-adjustment |
| **Tap-to-Pay Diagnostics** | EMV tag parsing, CVM analysis, APDU flow visualization | Passive listener; cannot inject/block |
| **Compliance Exports** | Signed, tamper-evident audit bundles | Append-only; WORM storage |

**We never**: move funds, settle transactions, manage keys, control terminals, or write to your systems of record.

---

## Quick Start

### For Operators (Run the Utility)

```bash
# 1. Clone and configure
git clone https://github.com/axiom-hive/axiom-hive.git
cd axiom-hive
cp .env.example .env.local  # Edit with your read-only credentials

# 2. Start local stack (Kafka, Postgres, MinIO, Flink)
make local-up

# 3. Run a reconciliation (dry-run by default)
./scripts/reconciliation/daily_recon.py --account-id ACC_123 --date 2024-01-15

# 4. Actually write the report
./scripts/reconciliation/daily_recon.py --account-id ACC_123 --date 2024-01-15 --execute
```

### For Developers (Extend the Platform)

```bash
# 1. Setup dev environment
make dev-setup  # Installs pre-commit, local stack, test fixtures

# 2. Run tests
make test

# 3. Try a tutorial
cd tutorials/01-hello-connector && make run

# 4. Read the architecture
cat docs/architecture/adr/0001-read-only-connectors.md
```

### For Contributors (Join the Hive)

```bash
# 1. Read the guides
cat governance/CONTRIBUTING.md
cat governance/CHARTER.md

# 2. Find a "good first issue"
# https://github.com/axiom-hive/axiom-hive/labels/good%20first%20issue

# 3. Join Discord for pairing/mentoring
# https://discord.gg/axiom-hive
```

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        EXISTING SYSTEMS (UNTOUCHED)                          │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
│  │ Core Ledger  │  │ Payment      │  │ Processor    │  │ NFC Terminal │   │
│  │ (Source of   │  │ Gateway      │  │ Statements   │  │ Logs         │   │
│  │  Truth)      │  │              │  │ (SFTP/API)   │  │ (PCAP/JSON)  │   │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘   │
└─────────┼─────────────────┼─────────────────┼─────────────────┼────────────┘
          │                 │                 │                 │
          ▼                 ▼                 ▼                 ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                      AXIOM HIVE UTILITY LAYER                                │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  CONNECTORS (Read-Only)                                              │   │
│  │  ┌─────────────┐ ┌─────────────┐ ┌─────────────┐ ┌─────────────┐   │   │
│  │  │ CDC Reader  │ │ API Poller  │ │ SFTP Watcher│ │ NFC Listener│   │   │
│  │  │ (Debezium)  │ │ (REST/Graph)│ │ (Processor) │ │ (PCAP/JSON) │   │   │
│  │  └─────────────┘ └─────────────┘ └─────────────┘ └─────────────┘   │   │
│  └────────────────────────────────┬────────────────────────────────────┘   │
│                                   │                                        │
│                                   ▼                                        │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  NORMALIZATION PIPELINE (Flink)                                      │   │
│  │  Validate → Mask PII → Enrich (MCC/BIN/Geo) → Dedupe → Partition    │   │
│  └────────────────────────────────┬────────────────────────────────────┘   │
│                                   │                                        │
│                                   ▼                                        │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │  SERVING LAYER                                                       │   │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐              │   │
│  │  │ Query API    │  │ Stream API   │  │ Export API   │              │   │
│  │  │ (GraphQL/    │  │ (WebSocket/  │  │ (Signed      │              │   │
│  │  │  REST)       │  │  SSE)        │  │  Bundles)    │              │   │
│  │  └──────────────┘  └──────────────┘  └──────────────┘              │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
                                   │
                                   ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                      CONSUMERS (READ-ONLY)                                   │
│  Dashboards • Compliance • Support Tools • Mobile Diagnostics               │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Key Design Principles

| Principle | How It's Enforced |
|-----------|-------------------|
| **Additive Only** | PR checklist: "No writes to external systems of record" |
| **Dry-Run Default** | All scripts default `--dry-run=true`; explicit `--execute` required |
| **Fail-Open** | Circuit breakers auto-disable utility; core systems unaffected |
| **Transparent** | Structured JSON logs + Prometheus metrics on every component |
| **Educational** | Tutorials for every component; type-safe domain models teach concepts |
| **Community-Aligned** | Rotating maintainers; lazy consensus; documented succession |

---

## Repository Structure

```
axiom-hive/
├── .github/workflows/       # CI/CD: lint, test, contract, security, docs
├── docs/
│   ├── architecture/        # ADRs, component specs, data flows
│   ├── guides/              # How-to: contribute, deploy, debug, extend
│   ├── reference/           # API specs, schemas, CLI reference
│   └── tutorials/           # Progressive: hello-world → advanced
├── scripts/                 # Operational utilities (read-only, dry-run default)
│   ├── ingestion/
│   ├── enrichment/
│   ├── reconciliation/
│   ├── diagnostics/
│   ├── export/
│   └── ops/
├── src/
│   ├── connectors/          # CDC, API, SFTP, NFC listeners
│   ├── pipeline/            # Flink normalization jobs
│   ├── serving/             # Query API, Stream API, Export API
│   ├── domain/              # Shared types, enrichment models
│   └── platform/            # Config, secrets, logging, metrics
├── tests/                   # Unit, integration, contract, chaos, fixtures
├── infrastructure/          # Kubernetes, Terraform, local Docker Compose
├── governance/              # CHARTER, MAINTAINERS, CONTRIBUTING, CoC, SECURITY
├── Makefile                 # Common tasks: test, lint, build, deploy
├── pyproject.toml           # Python project config
└── README.md                # This file
```

---

## Documentation

| Document | Purpose |
|----------|---------|
| [Architecture Decision Records](docs/architecture/adr/) | Why we built it this way |
| [Component Specifications](docs/architecture/components/) | How each piece works |
| [Contributing Guide](governance/CONTRIBUTING.md) | How to contribute effectively |
| [Project Charter](governance/CHARTER.md) | Mission, values, decision rights |
| [Maintainers](governance/MAINTAINERS.md) | Who does what, rotation, succession |
| [Security Policy](governance/SECURITY.md) | Vulnerability reporting, architecture, compliance |
| [Code of Conduct](governance/CODE_OF_CONDUCT.md) | Community standards |
| [Tutorials](docs/tutorials/) | Learn by building (01-hello-connector → 05-chaos) |

---

## Scripts Reference

All scripts follow conventions: **read-only**, **dry-run default**, **audit-logged**, **structured output**.

| Category | Scripts | Example |
|----------|---------|---------|
| **Ingestion** | `cdc_verify.py`, `api_health.py`, `sftp_fetch.py`, `nfc_capture.py` | Verify CDC lag, poll gateway health, fetch statements, parse NFC |
| **Enrichment** | `mcc_update.py`, `bin_update.py`, `geo_refresh.py` | Refresh reference data (diff-only dry-run) |
| **Reconciliation** | `daily_recon.py`, `mismatch_drill.py`, `processor_compare.py` | Variance reports, deep-dive, side-by-side |
| **Diagnostics** | `tap_session_analyze.py`, `cvm_trace.py`, `emv_tag_dump.py` | EMV flow analysis, CVM results, TLV pretty-print |
| **Export** | `audit_bundle.py`, `compliance_report.py` | Signed bundles, SOX/PCI/GDPR packages |
| **Operations** | `lag_monitor.py`, `schema_drift.py`, `capacity_plan.py` | Alert on lag, detect schema changes, project growth |

```bash
# All scripts support:
--dry-run          # Default: true (safe preview)
--execute          # Actually write output
--log-level DEBUG  # Structured JSON logs
--output FILE      # Write to file (default: stdout)
```

---

## Governance

Axiom Hive is governed by its **community** through documented processes:

- **Maintainers**: Merge rights, releases, standards (1-year rotating terms)
- **Domain Stewards**: Architecture ownership per area (2-year terms)
- **Security Lead**: Vulnerability response, rotation (1-year term)
- **Community Facilitator**: Onboarding, CoC, recognition (1-year elected)

**Decision making**: RFC → Discussion → Lazy consensus (silence = agreement)  
**Conflict resolution**: Direct → Mediated → Maintainer panel → Charter appeal

See [GOVERNANCE.md](governance/) for full details.

---

## Security

- **Report vulnerabilities**: `security@axiomhive.io` (PGP key in `SECURITY.md`)
- **Response SLA**: Critical 4h → 72h fix; High 8h → 7d; Medium 24h → 30d
- **Architecture**: mTLS everywhere, AES-256-GCM at rest, Vault tokenization, OPA RBAC/ABAC
- **Compliance**: SOC 2 Type II, PCI DSS SAQ-A, GDPR, CCPA

See [SECURITY.md](governance/SECURITY.md) for full policy.

---

## License

**Apache-2.0** — Free to use, modify, distribute.  
See [LICENSE](LICENSE) for full text.

Attribution appreciated: "Built with Axiom Hive Technology"

---

## Community

- **GitHub Discussions**: Design, RFCs, questions
- **Discord**: `https://discord.gg/axiom-hive` — real-time chat, pairing, social
- **Monthly Sync**: Architecture workshops, demos (recorded, async-friendly)
- **Office Hours**: Weekly; announced in Discord #general

---

## Acknowledgments

Built by contributors who believe **observability should amplify, not replace**.  
Special thanks to early adopters who shaped the axioms through real-world use.

---

*Questions? Open a [Discussion](https://github.com/axiom-hive/axiom-hive/discussions) or join [Discord](https://discord.gg/axiom-hive).*