# Axiom Hive Maintainers

## Current Maintainers

| Name | GitHub | Domain | Term Started | Term Ends | Focus Areas |
|------|--------|--------|--------------|-----------|-------------|
| Alex Chen | @alexchen | Pipeline | 2024-01-15 | 2025-01-15 | Flink, Iceberg, enrichment |
| Maya Patel | @mayapatel | Connectors | 2024-01-15 | 2025-01-15 | CDC, NFC, SFTP, API polling |
| Jordan Kim | @jordankim | Serving API | 2024-01-15 | 2025-01-15 | GraphQL, REST, stream, export |
| Sam Rivera | @samrivera | Platform | 2024-01-15 | 2025-01-15 | Config, secrets, logging, metrics |
| Taylor Wong | @taylorwong | Infrastructure | 2024-03-01 | 2025-03-01 | K8s, Terraform, local dev, CI/CD |

## Domain Stewards

| Domain | Steward | Term Started | Term Ends | Backup |
|--------|---------|--------------|-----------|--------|
| Connectors | Maya Patel | 2024-01-15 | 2026-01-15 | Alex Chen |
| Pipeline | Alex Chen | 2024-01-15 | 2026-01-15 | Maya Patel |
| Serving API | Jordan Kim | 2024-01-15 | 2026-01-15 | Sam Rivera |
| Domain Models | Sam Rivera | 2024-01-15 | 2026-01-15 | Jordan Kim |
| Platform | Sam Rivera | 2024-01-15 | 2026-01-15 | Taylor Wong |
| Infrastructure | Taylor Wong | 2024-03-01 | 2026-03-01 | Alex Chen |

## Security Lead

| Name | GitHub | Term Started | Term Ends |
|------|--------|--------------|-----------|
| Casey Johnson | @caseyjohnson | 2024-01-15 | 2025-01-15 |

## Community Facilitator

| Name | GitHub | Term Started | Term Ends |
|------|--------|--------------|-----------|
| Riley Brooks | @rileybrooks | 2024-01-15 | 2025-01-15 |

---

## Role Descriptions

### Maintainer
- **Merge rights**: Approve and merge PRs (with domain reviewer)
- **Triage**: Label, route, prioritize issues
- **Releases**: Cut releases; publish artifacts; update changelog
- **Standards**: Enforce code quality, testing, observability, security
- **Mentorship**: Pair with new contributors; review first PRs

**Time commitment**: ~5 hrs/week minimum  
**Selection**: Peer nomination → lazy consensus (7 days) → 1-year term  
**Renewal**: Self-nomination + peer support; max 2 consecutive terms

### Domain Steward
- **Architecture ownership**: RFC review, ADR authorship, technical direction
- **Code review**: Deep review for domain PRs (required approver)
- **Knowledge stewardship**: Ensure docs, tutorials, runbooks current
- **Succession**: Mentor backup; document implicit knowledge

**Time commitment**: ~3 hrs/week minimum  
**Selection**: Volunteer + maintainer approval → 2-year term  
**Renewal**: No limit; based on engagement and domain health

### Security Lead
- **Vulnerability response**: Triage, coordinate, disclose (per `SECURITY.md`)
- **Rotation**: Quarterly key/cert rotation; verify automation
- **Audits**: Annual third-party; continuous dependency scanning
- **Incident command**: Lead security incidents; postmortem author

**Time commitment**: On-call rotation + ~2 hrs/week  
**Selection**: Maintainer appointment → 1-year term

### Community Facilitator
- **Onboarding**: Welcome new contributors; assign mentors
- **Code of Conduct**: Enforce; mediate; escalate per `CODE_OF_CONDUCT.md`
- **Meetings**: Schedule, facilitate, summarize monthly sync
- **Recognition**: Manage CONTRIBUTORS.md, Hive Hero nominations

**Time commitment**: ~2 hrs/week  
**Selection**: Volunteer election (ranked choice) → 1-year term

---

## Rotation & Succession

### Scheduled Rotation

| Month | Activity |
|-------|----------|
| January | Maintainer terms renew; security lead rotates |
| March | Infrastructure steward rotates |
| July | Mid-year health check: burnout survey, workload balance |
| October | Domain steward check-ins; backup readiness review |

### Emergency Succession

If a role becomes vacant unexpectedly:

1. **Maintainer**: Remaining maintainers appoint interim (max 90 days)
2. **Domain Steward**: Backup assumes role; maintainers confirm
3. **Security Lead**: Maintainer panel appoints from security-trained pool
4. **Community Facilitator**: Maintainers appoint interim; election within 30 days

### Knowledge Transfer

- **Pairing**: All critical-path work done in pairs (rotate pairs quarterly)
- **Documentation**: "Bus factor" docs for each domain (`docs/guides/bus-factor-<domain>.md`)
- **Shadowing**: Outgoing role holder shadows incoming for 2 weeks
- **Retrospective**: Departing member writes "what I wish I knew" guide

---

## Contact

- **Maintainers collectively**: `maintainers@axiomhive.io`
- **Security**: `security@axiomhive.io` (PGP key in `SECURITY.md`)
- **Conduct**: `conduct@axiomhive.io` (confidential)
- **General**: GitHub Discussions or Discord #maintainers

---

*Last updated: 2024-12-02 | Next review: 2025-01-15*