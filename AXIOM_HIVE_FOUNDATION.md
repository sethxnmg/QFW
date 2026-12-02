# Axiom Hive Technology — Repository Foundation

## 1. Mission & Design Philosophy

**Axiom Hive** builds **supportive utility layers** that amplify existing systems without displacement. Every component answers:

| Question | Our Answer |
|----------|------------|
| Does this replace something? | No — it adds observability, enrichment, reconciliation, diagnostics |
| Does it require migration? | No — read-only connectors, zero schema changes, dry-run defaults |
| What happens if it fails? | Core operations continue unaffected; circuit breakers isolate |
| Who benefits? | Operators, compliance, support, product — all read-only consumers |

**Core Axioms:**
1. **Additive only** — No write paths to systems of record
2. **Transparent by default** — Structured logs, audit trails, signed exports
3. **Educational interfaces** — APIs and CLIs teach domain concepts through use
4. **Fail-open, fail-safe** — Degrade gracefully; never block critical paths
5. **Community-aligned** — Governance favors long-term stewardship over velocity

---

## 2. Repository Structure

```
axiom-hive/
├── .github/
│   ├── workflows/              # CI/CD: lint, test, contract, security, docs
│   ├── ISSUE_TEMPLATE/         # Structured: bug, feature, docs, question
│   └── PULL_REQUEST_TEMPLATE.md
├── docs/
│   ├── architecture/           # ADRs, component specs, data flows
│   ├── guides/                 # How-to: contribute, deploy, debug, extend
│   ├── reference/              # API specs, schemas, CLI reference
│   └── tutorials/              # Progressive: hello-world → advanced
├── scripts/                    # Operational utilities (read-only, dry-run default)
│   ├── ingestion/
│   ├── enrichment/
│   ├── reconciliation/
│   ├── diagnostics/
│   ├── export/
│   └── ops/
├── src/
│   ├── connectors/             # CDC, API, SFTP, NFC listeners
│   ├── pipeline/               # Flink/Spark normalization jobs
│   ├── serving/                # Query API, Stream API, Export API
│   ├── domain/                 # Shared types, enrichment models
│   └── platform/               # Config, secrets, logging, metrics
├── tests/
│   ├── unit/
│   ├── integration/
│   ├── contract/
│   ├── chaos/
│   └── fixtures/               # Realistic test data (synthetic)
├── infrastructure/
│   ├── kubernetes/             # Helm charts, Kustomize overlays
│   ├── terraform/              # Cloud resources (state in backend)
│   └── local/                  # Docker Compose for dev
├── governance/
│   ├── CHARTER.md              # Project scope, values, decision rights
│   ├── MAINTAINERS.md          # Roles, rotation, succession
│   ├── CONTRIBUTING.md         # How to contribute (code, docs, ideas)
│   ├── CODE_OF_CONDUCT.md      # Contributor Covenant v2.1
│   └── SECURITY.md             # Vulnerability disclosure, rotation policy
├── .editorconfig
├── .gitignore
├── .pre-commit-config.yaml
├── LICENSE                     # Apache-2.0
├── Makefile                    # Common tasks: test, lint, build, deploy
├── pyproject.toml / Cargo.toml / package.json
└── README.md
```

---

## 3. Architecture Decision Records (ADRs)

Each ADR follows: **Context → Decision → Consequences → Alternatives Considered → Educational Note**

### ADR-001: Read-Only Connectors Only
**Context**: Multiple source systems (ledger, gateway, processor, terminals) must be observed without risk.
**Decision**: All connectors implement `SELECT`/`GET` only. No `INSERT`/`UPDATE`/`DELETE`/`POST`/`PUT` to source systems.
**Consequences**: 
- ✅ Zero risk of data corruption or double-spend
- ✅ No coordination needed with source system owners
- ⚠️ Cannot auto-remediate; produces reconciliation reports instead
**Educational Note**: This pattern is called "sidecar observability" — like a flight recorder that never touches flight controls.

### ADR-002: Dry-Run by Default for All Scripts
**Context**: Operational scripts run in production-adjacent environments.
**Decision**: Every script defaults to `--dry-run=true`. Explicit `--execute` required for writes.
**Consequences**:
- ✅ Safe experimentation; "what would happen" visible before commit
- ✅ Audit log captures intent even in dry-run
- ⚠️ Slight friction for automation (wrapper scripts handle `--execute`)
**Educational Note**: Mirrors `terraform plan` vs `terraform apply` — learn before you leap.

### ADR-003: Append-Only Analytic Storage (Iceberg/Parquet)
**Context**: Need historical queries, time-travel, schema evolution without breaking consumers.
**Decision**: Normalized events written to partitioned Iceberg tables on object storage.
**Consequences**:
- ✅ ACID transactions, partition pruning, snapshot isolation
- ✅ Schema evolution: `ADD COLUMN`, `RENAME`, `TYPE WIDENING` supported
- ⚠️ Requires catalog (Glue, Hive, Nessie) — operational complexity
**Educational Note**: Think of it as Git for data — every write is a commit you can `checkout`.

### ADR-004: GraphQL + REST Dual Serving
**Context**: Consumers range from dashboards (flexible queries) to legacy systems (fixed contracts).
**Decision**: GraphQL for ad-hoc exploration; REST for stable, versioned contracts.
**Consequences**:
- ✅ Dashboard teams self-serve; integration teams get stability
- ⚠️ Two APIs to maintain; shared resolver layer mitigates drift
**Educational Note**: GraphQL = "ask for what you need"; REST = "here's what we promised."

### ADR-005: PII Masking at Ingestion Boundary
**Context**: PAN, CVV, PII enter via connectors; must never reach analytics or logs.
**Decision**: Masking/tokenization applied in normalization pipeline before any write.
**Consequences**:
- ✅ Downstream systems never see raw PII — reduced compliance scope
- ✅ Consistent policy: `pan → token`, `cvv → redact`, `name → hash`
- ⚠️ Tokenization requires secure vault; adds latency (~2ms)
**Educational Note**: "Left-shift" privacy — handle it once, early, so everyone downstream is safe.

---

## 4. Component Specifications (Educational Format)

### 4.1 Connector Interface — "The Listener Pattern"

```python
# Every connector implements this protocol
class SourceConnector(Protocol):
    """A read-only listener that emits normalized events."""
    
    def start(self) -> None:
        """Begin listening. Non-blocking; runs in background."""
    
    def stop(self, grace_period: float = 30.0) -> None:
        """Stop gracefully. Flushes buffers, closes connections."""
    
    def health_check(self) -> HealthStatus:
        """Returns {healthy: bool, lag_seconds: float, last_event: datetime}."""
    
    def metrics(self) -> ConnectorMetrics:
        """Prometheus-compatible metrics: events_total, errors_total, lag."""
```

**Why this design?**
- **Uniformity**: All 4 connectors (CDC, API, SFTP, NFC) share this shape
- **Observability**: Health + metrics built-in, not bolted on
- **Testability**: Swap real connector for `FakeConnector` in tests
- **Learning**: New contributors understand one, understand all

### 4.2 Normalization Pipeline — "The Assembly Line"

```
Raw Event → Validate → Mask PII → Enrich → Dedupe → Partition → Write
                ↓           ↓         ↓         ↓          ↓
            Schema      Tokenize   MCC/BIN/  EventID+   account_id+
            Registry    (vault)    GeoIP     partition  event_date
```

**Each stage is a pure function**: `Event → Event` (or `Result<Event, Error>`)
- **Composable**: Reorder, skip, or replace stages via config
- **Observable**: Each stage emits metrics, structured logs
- **Recoverable**: Failed events → dead-letter queue with replay tool

### 4.3 Enrichment Models — "Teaching Through Types"

```python
# Instead of raw strings, domain models encode knowledge
class MerchantCategory(Enum):
    GROCERY = "5411"
    RESTAURANT = "5812"
    GAS_STATION = "5541"
    # ... 500+ MCC codes with human-readable names
    
    @property
    def category_group(self) -> str:
        """Maps to high-level: FOOD, TRANSPORT, RETAIL, etc."""
        return MCC_TO_GROUP[self.value]

class BINRange:
    """First 6-8 digits of PAN → issuer, card type, country"""
    def __init__(self, prefix: str, issuer: str, card_type: CardType, 
                 country: CountryCode, brand: CardBrand):
        ...
    
    def describe(self) -> str:
        return f"{self.brand} {self.card_type} issued by {self.issuer} ({self.country})"
```

**Why?**
- IDE autocomplete teaches domain concepts
- Invalid states unrepresentable (e.g., no `MerchantCategory("9999")`)
- Documentation lives in code, stays current

---

## 5. Contributor Guidelines — "How We Build Together"

### 5.1 Contribution Types Welcome

| Type | Example | Review Focus |
|------|---------|--------------|
| **Code** | New connector, pipeline stage, API resolver | Correctness, tests, observability |
| **Documentation** | Tutorial, ADR, API example, diagram | Clarity, accuracy, educational value |
| **Design** | RFC for new capability, schema proposal | Alignment with axioms, non-disruption |
| **Operations** | Runbook, dashboard, alert rule, capacity plan | Actionability, non-disruption gates |
| **Community** | Mentoring, issue triage, meeting notes | Inclusivity, knowledge sharing |

### 5.2 Pull Request Flow

```
1. Fork → Branch (feat/fix/docs/rfc/<short-desc>)
2. Develop with: tests passing, lint clean, docs updated
3. Open PR → Template auto-checks: 
   - [ ] Related issue linked
   - [ ] Tests added/updated
   - [ ] Docs updated (or "no docs needed" justified)
   - [ ] Non-disruption verified (read-only? dry-run? fail-open?)
4. CI runs: unit → integration → contract → security → docs
5. Review: 1 maintainer + 1 domain reviewer (assigned by CODEOWNERS)
6. Merge: Squash + conventional commit message
7. Deploy: Auto to staging → Canary to prod (if code)
```

### 5.3 Commit Message Convention (Conventional Commits)

```
<type>(<scope>): <imperative summary>

[body: motivation, context, educational note]

[footer: Breaking-change, Closes #123, Co-authored-by: ...]

Types: feat, fix, docs, refactor, perf, test, chore, rfc
Scopes: connector, pipeline, api, domain, platform, infra, docs
```

**Examples:**
```
feat(connector): add NFC listener for Verifone terminal logs

Parses JSONL format from Verifone VX series. Emits standardized
EMV tag events. Includes dry-run mode for safe testing.

Closes #456
```

```
docs(adr): record decision on PII masking at ingestion boundary

Educational note: Left-shift privacy reduces downstream compliance
scope. Tokenization via HashiCorp Vault transit engine (~2ms latency).

See ADR-005
```

---

## 6. Governance Model — "Stewardship Over Control"

### 6.1 Roles & Rotation

| Role | Responsibility | Term | Selection |
|------|----------------|------|-----------|
| **Maintainer** | Merge rights, release, triage | 1 year, renewable | Peer nomination + lazy consensus |
| **Domain Steward** | Architecture ownership (connector, pipeline, api, domain) | 2 years | Volunteer + maintainer approval |
| **Security Lead** | Vulnerability response, rotation, audits | 1 year | Maintainer appointment |
| **Community Facilitator** | Onboarding, CoC, meetings, recognition | 1 year | Volunteer election |

**Rotation principle**: No single person holds critical knowledge. Pair on everything.

### 6.2 Decision Making

| Decision Type | Process | Timeline |
|---------------|---------|----------|
| **Routine** (bug, small feat) | PR review + maintainer approve | < 3 days |
| **Architectural** (new component, protocol) | RFC → Discussion (7 days) → Lazy consensus | 14 days |
| **Governance** (charter, roles, license) | Proposal → Discussion (14 days) → 2/3 maintainer vote | 28 days |
| **Security** (vuln, rotation) | Security lead decides; maintainers informed | Immediate |

**Lazy consensus**: Silence = agreement. Explicit objection triggers discussion.

### 6.3 Conflict Resolution

1. **Direct conversation** — Assume good intent; seek to understand
2. **Mediated discussion** — Community facilitator helps find common ground
3. **Maintainer panel** — 3 maintainers hear both sides; decide by majority
4. **Project charter appeal** — Final arbiter: does this align with axioms?

---

## 7. Support Use Alignment — "Built for Proper Build"

### 7.1 What "Support Use" Means Here

| Dimension | Implementation |
|-----------|----------------|
| **Operational support** | Scripts diagnose, reconcile, export — never mutate |
| **Developer support** | Tutorials, type-safe APIs, rich error messages teach domain |
| **Compliance support** | Signed audit bundles, tamper-evident logs, data residency |
| **Product support** | Enrichment APIs power features without touching core |
| **Community support** | Mentorship, clear contribution paths, recognition |

### 7.2 Proper Build Checklist (Every PR)

- [ ] **Read-only verification**: No writes to external systems of record
- [ ] **Dry-run default**: New scripts default to `--dry-run=true`
- [ ] **Fail-open design**: Circuit breakers, timeouts, graceful degradation
- [ ] **Observability**: Structured logs, metrics, health endpoint
- [ ] **Documentation**: Updated or "N/A" justified in PR
- [ ] **Tests**: Unit + integration (Testcontainers) + contract (Pact)
- [ ] **Security**: No secrets in code; PII masked; deps scanned
- [ ] **Educational value**: Does this teach something about the domain?

### 7.3 Anti-Patterns We Reject

| Anti-Pattern | Why Rejected | Alternative |
|--------------|--------------|-------------|
| "Auto-fix" reconciliation | Mutates source of record | Generate report → human review → source system fix |
| Direct DB writes from utility | Bypasses source system invariants | Use source system's API (even if slower) |
| Hidden control plane | Operators can't see/debug | All state in API; CLI is thin wrapper |
| "Just this once" schema change | Couples utility to source internals | Create view / materialized view in utility schema |
| Silent failures | Undetected drift | Alert on error rate; dead-letter queue with replay |

---

## 8. Educational Resources — "Learn by Building"

### 8.1 Progressive Tutorials

| Tutorial | Concepts Taught | Time |
|----------|-----------------|------|
| `01-hello-connector` | Connector interface, health, metrics | 30 min |
| `02-pipeline-stage` | Pure functions, enrichment, testing | 45 min |
| `03-graphql-resolver` | Query API, dataloaders, auth | 60 min |
| `04-reconciliation-script` | Dry-run, audit, idempotency | 45 min |
| `05-chaos-experiment` | Litmus, failure injection, observation | 90 min |

### 8.2 Domain Concept Guides (Non-Technical Friendly)

- **What is an EMV cryptogram?** → ARQC vs TC vs AAC, visualized
- **Why MCC codes matter** → Interchange, risk, categorization
- **How reconciliation works** → Three-way match: internal, processor, network
- **What "dry-run" really means** → Plan vs apply, confidence without risk

### 8.3 Architecture Decision Workshops (Monthly)

- Open to all contributors
- Present RFC → Discuss → Document as ADR
- Recorded + summarized for async participation

---

## 9. Security & Compliance Posture

### 9.1 Vulnerability Management

- **Reporting**: `security@axiomhive.io` (PGP key in `SECURITY.md`)
- **SLA**: Critical 24h, High 72h, Medium 14d, Low 30d
- **Rotation**: Quarterly key rotation (automated + manual verification)
- **Dependencies**: `pip-audit` / `cargo audit` / `npm audit` in CI; Dependabot PRs auto-merged for patch

### 9.2 Data Protection

| Control | Implementation |
|---------|----------------|
| Encryption at rest | AES-256-GCM (cloud KMS) for all storage |
| Encryption in transit | mTLS 1.3 everywhere; cert pinning for external APIs |
| PII handling | Mask at ingestion boundary; tokenization via Vault |
| Access control | RBAC + ABAC (OPA); least privilege; break-glass audit |
| Audit logging | Immutable (WORM); signed; 7-year retention |

---

## 10. Getting Started

```bash
# 1. Clone
git clone https://github.com/axiom-hive/axiom-hive.git
cd axiom-hive

# 2. Install pre-commit hooks
pip install pre-commit && pre-commit install

# 3. Start local stack (Kafka, Postgres, MinIO, Flink)
make local-up

# 4. Run tests
make test

# 5. Try a tutorial
cd tutorials/01-hello-connector && make run

# 6. Read the charter
cat governance/CHARTER.md
```

---

## 11. License & Attribution

**Apache-2.0** — Free to use, modify, distribute.  
**Attribution**: "Built with Axiom Hive Technology" appreciated but not required.

---

*This foundation embodies our axioms: additive, transparent, educational, fail-open, community-aligned. Every design choice traces back to "support use for proper build" — we succeed when the systems we observe succeed.*