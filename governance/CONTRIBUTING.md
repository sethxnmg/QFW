# Contributing to Axiom Hive

Welcome! This guide helps you contribute effectively — whether code, docs, design, operations, or community.

## Ways to Contribute

| Type | First Step | Good First Issues |
|------|------------|-------------------|
| **Code** | Pick up a `good first issue` label | `connector: add health endpoint`, `pipeline: add MCC enrichment test` |
| **Documentation** | Fix a typo, add an example, write a tutorial | `docs: clarify dry-run behavior`, `tutorial: 01-hello-connector` |
| **Design** | Comment on an RFC or propose one | `rfc: new processor statement format`, `adr: schema evolution strategy` |
| **Operations** | Improve a runbook, add a dashboard panel | `runbook: nfc listener OOM`, `dashboard: reconciliation variance` |
| **Community** | Welcome newcomers, triage issues, share knowledge | `mentor: pair on first PR`, `triage: label and route new issues` |

## Getting Started

### 1. Environment Setup

```bash
# Prerequisites: Python 3.11+, Docker, make, git
git clone https://github.com/axiom-hive/axiom-hive.git
cd axiom-hive

# Install pre-commit hooks (lint, format, security)
pip install pre-commit && pre-commit install

# Start local stack
make local-up

# Verify
make test
```

### 2. Find Work

- **Good first issues**: `label:"good first issue"` — scoped, mentored, clear acceptance criteria
- **Help wanted**: `label:"help wanted"` — broader scope, community impact
- **RFCs**: `label:"rfc"` — design discussions; comment to participate
- **Triage**: `label:"needs triage"` — help categorize and route

### 3. Development Flow

```
1. Fork → Branch: feat/fix/docs/rfc/<short-kebab-case>
2. Develop: 
   - Write tests first (TDD encouraged)
   - Run `make lint` and `make test` locally
   - Update docs if behavior changes
3. Commit: Conventional Commits (see below)
4. Push → Open PR: Template auto-populates checklist
5. CI runs: unit → integration → contract → security → docs
6. Review: 1 maintainer + 1 domain reviewer
7. Merge: Squash + conventional commit message
```

## Commit Convention (Conventional Commits)

```
<type>(<scope>): <imperative summary>

[body: motivation, context, educational note]

[footer: Breaking-change, Closes #123, Co-authored-by: ...]
```

**Types**: `feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `chore`, `rfc`  
**Scopes**: `connector`, `pipeline`, `api`, `domain`, `platform`, `infra`, `docs`, `governance`

**Examples:**

```bash
# Feature
git commit -m "feat(connector): add Verifone NFC listener for JSONL logs

Parses terminal output into standardized EMV tag events.
Includes dry-run mode for safe testing.

Closes #456"

# Documentation
git commit -m "docs(adr): record PII masking decision at ingestion boundary

Educational note: Left-shift privacy reduces downstream compliance scope.
Tokenization via HashiCorp Vault transit (~2ms latency).

See ADR-005"

# Refactor
git commit -m "refactor(pipeline): extract enrichment stage into separate module

Improves testability; MCC/BIN/Geo enrichment now independently testable.
No behavior change."
```

## Pull Request Checklist

Every PR must satisfy:

- [ ] **Related issue linked** (or "No issue: <reason>")
- [ ] **Tests added/updated** (unit + integration for new code)
- [ ] **Docs updated** (or "No docs needed: <justification>")
- [ ] **Non-disruption verified**:
  - [ ] Read-only: no writes to external systems of record
  - [ ] Dry-run default: new scripts default to `--dry-run=true`
  - [ ] Fail-open: circuit breakers, timeouts, graceful degradation
- [ ] **Observability**: structured logs, Prometheus metrics, health endpoint
- [ ] **Security**: no secrets in code; PII masked; `make security-scan` passes
- [ ] **Educational value**: Does this teach something about the domain?

## Code Standards

### Python (Primary)

```bash
# Format
make format        # black + isort
make lint          # ruff + mypy
make typecheck     # mypy --strict

# Test
make test          # pytest -xvs
make test-cov      # with coverage report
```

**Style**: Black (line-length 100), Ruff (strict), MyPy (strict)  
**Patterns**: Protocol-based interfaces, pure functions, Result types for errors

### SQL (Analytic Layer)

- **Dialect**: Trino/Presto (Iceberg)
- **Formatting**: `sqlfluff` with dbt style
- **Patterns**: CTEs for readability; partitioned writes; no `SELECT *`

### Infrastructure

- **Terraform**: `terraform fmt` + `terraform validate` + `tflint`
- **Kubernetes**: `kustomize build` + `kubeconform` + `helm lint`
- **Helm**: Charts in `infrastructure/kubernetes/charts/`

## Testing Philosophy

| Layer | Tool | Scope | Non-Disruption Assertion |
|-------|------|-------|--------------------------|
| Unit | pytest + hypothesis | Pure functions, domain logic | No DB/network; deterministic |
| Integration | Testcontainers | Pipeline components | Read-only DB fixtures; no external calls |
| Contract | Pact | API consumer/provider | Provider mock only |
| Chaos | Litmus | K8s failures | Core system write latency unchanged |
| Load | k6 | Query/Stream/Export APIs | P99 < 200ms at 2x peak |
| Security | Trivy + OWASP ZAP | Container + API | No critical findings |

**Run all**: `make test-all` (CI does this)

## Documentation Standards

- **Audience-aware**: Tutorials for newcomers; reference for experts; ADRs for decisions
- **Executable**: Code examples runnable (`make tutorial-01`)
- **Current**: Updated in same PR as code change
- **Educational**: Explain *why*, not just *what* — include "Educational Note" sections

**Structure:**
```
docs/
├── architecture/     # ADRs, component specs, data flows
├── guides/           # How-to: contribute, deploy, debug, extend
├── reference/        # API specs, schemas, CLI reference
└── tutorials/        # Progressive: hello-world → advanced
```

## Design Process (RFCs)

For architectural changes:

1. **Open RFC** — `docs/architecture/rfc/<short-name>.md` (template in `templates/RFC.md`)
2. **Discuss** — 7 days minimum; weekly sync if needed
3. **Decide** — Lazy consensus (silence = agreement); objections trigger discussion
4. **Record** — Accepted → ADR in `docs/architecture/adr/NNNN-<title>.md`
5. **Implement** — PR references ADR

## Community Expectations

### Code of Conduct

We follow the **Contributor Covenant v2.1** — see `governance/CODE_OF_CONDUCT.md`.  
Report violations to `conduct@axiomhive.io` (confidential).

### Communication Channels

| Channel | Purpose | Etiquette |
|---------|---------|-----------|
| GitHub Issues | Bugs, features, questions | Search first; use templates |
| GitHub Discussions | RFCs, design, general Q&A | Threaded; link related issues |
| Discord (axiom-hive) | Real-time chat, pairing, social | Respect time zones; use threads |
| Monthly Sync | Architecture workshops, demos | Optional; recorded; async summary |

### Mentorship

- **First PR**: Assigned mentor (volunteer maintainer)
- **Pairing**: `make pair` opens shared tmux/IDE session
- **Office hours**: Weekly; announced in Discord #general

## Recognition

Contributors recognized in:
- `CONTRIBUTORS.md` (auto-generated from commits)
- Release notes (callouts for significant contributions)
- Quarterly "Hive Hero" — peer-nominated, community-voted
- Conference speaking opportunities (travel budget available)

## Questions?

- **Technical**: Open a Discussion or ask in Discord #dev
- **Process**: Check `governance/` docs or ask a maintainer
- **Security**: `security@axiomhive.io` (PGP in `SECURITY.md`)
- **Conduct**: `conduct@axiomhive.io` (confidential)

---

*Thank you for contributing to Axiom Hive. Every contribution — code, docs, design, ops, community — makes the hive stronger.*