# Security Policy

## Supported Versions

| Version | Supported | End of Life |
|---------|-----------|-------------|
| 1.x (current) | ✅ Yes | 2025-12-31 |
| 0.x (legacy) | ❌ No | 2024-06-30 |

Only the latest minor release of the current major version receives security updates.

## Reporting a Vulnerability

**Email**: `security@axiomhive.io`  
**PGP Key**: 
```
-----BEGIN PGP PUBLIC KEY BLOCK-----
mDMEZxxxxx... (full key in repo root: SECURITY.pgp)
-----END PGP PUBLIC KEY BLOCK-----
```

**Encrypt your report** using the PGP key above. If unable, plain email accepted but encryption preferred.

### What to Include

- Description of the vulnerability
- Steps to reproduce (or proof-of-concept)
- Affected component(s) and version(s)
- Potential impact assessment
- Suggested fix (if any)
- Your contact information for follow-up

### Response Timeline

| Severity | Acknowledgment | Assessment | Fix Target | Disclosure |
|----------|----------------|------------|------------|------------|
| **Critical** (CVSS ≥ 9.0) | 4 hours | 24 hours | 72 hours | Coordinated, 7 days after fix |
| **High** (CVSS 7.0-8.9) | 8 hours | 48 hours | 7 days | Coordinated, 14 days after fix |
| **Medium** (CVSS 4.0-6.9) | 24 hours | 7 days | 30 days | Coordinated, 30 days after fix |
| **Low** (CVSS < 4.0) | 48 hours | 14 days | 90 days | Next release notes |

**Coordinated disclosure**: We work with reporters on timeline; credit given (or anonymity respected).

## Security Architecture

### Defense in Depth

```
┌─────────────────────────────────────────────────────────────┐
│                    NETWORK PERIMETER                         │
│  WAF → mTLS 1.3 → Certificate Pinning → Rate Limiting       │
└─────────────────────────┬───────────────────────────────────┘
                          │
┌─────────────────────────▼───────────────────────────────────┐
│                    APPLICATION LAYER                         │
│  OAuth2 + OPA (RBAC/ABAC) → Input Validation → Output Enc.  │
└─────────────────────────┬───────────────────────────────────┘
                          │
┌─────────────────────────▼───────────────────────────────────┐
│                      DATA LAYER                              │
│  AES-256-GCM (KMS) → Tokenization (Vault) → WORM Audit      │
└─────────────────────────┬───────────────────────────────────┘
                          │
┌─────────────────────────▼───────────────────────────────────┐
│                    INFRASTRUCTURE                            │
│  CIS Benchmarks → Immutable Images → Signed Artifacts       │
└─────────────────────────────────────────────────────────────┘
```

### Key Controls

| Control | Implementation | Verification |
|---------|----------------|--------------|
| **Encryption at rest** | AES-256-GCM via cloud KMS (auto-rotation 90 days) | Annual KMS audit; `make security-scan` |
| **Encryption in transit** | mTLS 1.3 everywhere; cert pinning for external APIs | `test:tls` in CI; cert expiry alerts |
| **Secrets management** | HashiCorp Vault; dynamic creds; no static secrets in code | `trufflehog` in CI; quarterly rotation drill |
| **PII protection** | Mask at ingestion boundary; tokenization via Vault transit | ADR-005; DLP scans in pipeline |
| **Access control** | RBAC + ABAC (OPA); least privilege; break-glass audit | Quarterly access review; `opa eval` tests |
| **Supply chain** | Signed artifacts (cosign); SBOM (CycloneDX); Dependabot | `slsa-verifier` in CI; `pip-audit`/`cargo audit` |
| **Runtime security** | Falco (K8s); distroless images; non-root containers | `kubesec` in CI; admission controller policies |

## Vulnerability Management

### Dependency Scanning

```bash
# Run locally
make security-scan

# CI runs on every PR:
# - pip-audit (Python)
# - cargo audit (Rust)
# - npm audit (Node)
# - trivy fs (container images)
# - trivy sbom (CycloneDX generation)
```

### Container Security

- **Base images**: Distroless (gcr.io/distroless/*) or Chainguard
- **User**: Non-root (UID 65532); read-only root filesystem
- **Capabilities**: Dropped all; no `CAP_SYS_ADMIN`, `CAP_NET_RAW`
- **Scanning**: Trivy + Grype in CI; fail on CRITICAL/HIGH

### Infrastructure as Code

```hcl
# Terraform: all resources tagged with security metadata
resource "aws_s3_bucket" "analytics" {
  bucket = "axiom-hive-analytics"
  server_side_encryption_configuration {
    rule { apply_server_side_encryption_by_default { sse_algorithm = "AES256" } }
  }
  versioning { enabled = true }
  lifecycle { prevent_destroy = true }
  
  tags = {
    SecurityClassification = "Internal"
    DataRetentionYears     = "7"
    EncryptionRequired     = "true"
  }
}
```

## Incident Response

### Phases

| Phase | Actions | Owner | Timeline |
|-------|---------|-------|----------|
| **Detect** | Alert (Falco, Prometheus, user report) → Triage | Security Lead | < 15 min |
| **Analyze** | Scope, impact, evidence collection | Security Lead + Domain Steward | < 2 hours |
| **Contain** | Isolate affected components; preserve evidence | Security Lead + Maintainer | < 4 hours |
| **Eradicate** | Root cause fix; rotate compromised credentials | Domain Steward + Maintainer | Per severity SLA |
| **Recover** | Deploy fix; verify; restore service | Maintainer + Infra Steward | Per severity SLA |
| **Postmortem** | Blameless retrospective; action items | Security Lead (facilitator) | Within 5 business days |

### Communication

- **Internal**: `#security-incident` Slack (encrypted); maintainers + domain stewards
- **External**: Status page updates (hourly during active incident)
- **Customers**: Only if data exposure confirmed; coordinated with legal
- **Regulators**: Per GDPR/CCPA/PCI requirements (72h where applicable)

## Secure Development Practices

### Code Review Requirements

- **All PRs**: 1 maintainer + 1 domain reviewer
- **Security-sensitive**: + Security Lead (crypto, auth, PII, secrets)
- **Threat model**: New components require `docs/architecture/threat-model-<component>.md`

### Secure Defaults

```python
# Example: Connector base class enforces read-only
class BaseConnector:
    def __init__(self, config: ConnectorConfig):
        self.config = config
        self._verify_read_only()
    
    def _verify_read_only(self):
        # Fails if config allows write operations
        if self.config.allow_write:
            raise ConfigurationError("Connectors must be read-only")
```

### Testing Security

| Test | Tool | Frequency |
|------|------|-----------|
| SAST | Semgrep (custom rules) | Every PR |
| DAST | OWASP ZAP (API) | Nightly |
| SCA | Trivy + Dependabot | Every PR + daily |
| Container | Trivy + Grype | Every image build |
| IaC | Checkov + tfsec | Every PR |
| Secrets | TruffleHog | Every commit |

## Compliance

| Standard | Scope | Evidence |
|----------|-------|----------|
| **SOC 2 Type II** | Security, Availability, Confidentiality | Annual audit; reports on request |
| **PCI DSS SAQ-A** | Card data never stored/processed | Attestation; tokenization proof |
| **GDPR** | Data subject rights; DPIA for new processing | DPIA register; DPO contact |
| **CCPA** | Consumer rights; data inventory | Annual review; opt-out mechanism |

## Security Training

- **All contributors**: Annual secure coding (OWASP Top 10 + domain-specific)
- **Maintainers**: Incident response drill (quarterly); threat modeling workshop (bi-annual)
- **Security Lead**: Advanced cert (e.g., OSCP, AWS Security Specialty) — budget provided

## Contact

- **Vulnerability reports**: `security@axiomhive.io` (PGP encouraged)
- **Security questions**: GitHub Discussions #security or Discord #security
- **Compliance requests**: `compliance@axiomhive.io`

---

*Last updated: 2024-12-02 | Next review: 2025-03-02*