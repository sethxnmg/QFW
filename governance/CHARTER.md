# Axiom Hive Charter

## Purpose

Axiom Hive exists to build **supportive utility layers** that amplify the capabilities of existing payment and financial systems without displacing, replacing, or controlling them. We measure success by the resilience, observability, and intelligence we add to the ecosystems we touch.

## Scope

**In scope:**
- Read-only observability connectors (CDC, API, SFTP, NFC)
- Data normalization, enrichment, and reconciliation pipelines
- Query, stream, and export APIs for derived insights
- Operational tooling (scripts, dashboards, alerts) — all dry-run by default
- Educational resources that teach domain concepts through use

**Out of scope:**
- Any write path to systems of record (ledgers, gateways, processors)
- Fund movement, settlement, or custody
- Key management or cryptographic signing for transactions
- Direct terminal or POS control
- Replacement of core banking or payment infrastructure

## Values (Our Axioms)

| Axiom | Meaning | How We Verify |
|-------|---------|---------------|
| **Additive Only** | We never remove capabilities; we only add | PR checklist: "No writes to external systems of record" |
| **Transparent by Default** | Structured logs, audit trails, signed exports | Every component emits JSON logs + Prometheus metrics |
| **Educational Interfaces** | APIs and CLIs teach domain concepts | Tutorials for every new component; type-safe domain models |
| **Fail-Open, Fail-Safe** | Degrade gracefully; never block critical paths | Circuit breakers, timeouts, health endpoints on every service |
| **Community-Aligned** | Governance favors long-term stewardship | Rotating maintainers; lazy consensus; documented succession |

## Decision Rights

| Domain | Authority | Escalation |
|--------|-----------|------------|
| Code quality, testing, observability | Maintainers (lazy consensus) | Domain steward |
| Architecture, new components, protocols | RFC → 7-day discussion → lazy consensus | Maintainer panel (3) |
| Governance, charter, roles, license | Proposal → 14-day discussion → 2/3 maintainer vote | Project charter appeal |
| Security response, key rotation | Security lead (immediate) | Maintainers informed within 1h |

## Resource Stewardship

- **Infrastructure**: Provisioned via Terraform; state in remote backend; PR-plan-apply
- **Secrets**: HashiCorp Vault; dynamic credentials; 90-day rotation; break-glass audit
- **Data**: Iceberg on object storage; partitioned by account_id + event_date; 7-year retention
- **Costs**: Monthly review; capacity planning via `scripts/ops/capacity_plan.py`

## Succession & Continuity

- No single person holds critical knowledge (pair on everything)
- Maintainer terms: 1 year, renewable; max 2 consecutive terms
- Domain steward terms: 2 years, renewable
- Emergency succession: Security lead + 2 maintainers can appoint interim

## Amendments

This charter may be amended by the governance process (Proposal → 14-day discussion → 2/3 maintainer vote). All amendments recorded in `governance/CHARTER_HISTORY.md`.

---

*Adopted: 2024-01-15 | Version: 1.0 | Next review: 2025-01-15*