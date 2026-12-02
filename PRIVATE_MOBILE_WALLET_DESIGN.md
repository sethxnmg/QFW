# Private Mobile Wallet with Tap-to-Pay — Technical Design

> **Scope and review status:** This document is an illustrative architecture proposal, not a
> production implementation or a certification claim. It is not part of Axiom Hive's in-scope
> supportive utility implementation. The repository charter excludes fund movement, settlement,
> custody, transaction cryptographic signing, and direct terminal/POS control. Any implementation
> would require a separately approved RFC, licensed issuer/acquirer or payment sponsor, and
> platform- and scheme-specific compliance certification.

> **Platform constraints:** iOS CoreNFC does not provide general-purpose card emulation from a
> third-party app for tap-to-pay at a POS terminal. Android HCE can present an applet, but card
> emulation and cryptogram generation are subject to issuer, secure-element, Play, and terminal
> requirements. Contactless support must not be inferred from this pseudocode alone.

## 1. Ledger Design

### 1.1 Data Model

```typescript
interface Account {
  id: string;                    // UUID v4
  ownerId: string;               // User identifier
  currency: CurrencyCode;        // ISO 4217 (e.g., "USD", "EUR")
  balance: BigInt;               // Minor units (cents), immutable append-only
  version: number;               // Optimistic locking
  createdAt: Timestamp;
  updatedAt: Timestamp;
}

interface Transaction {
  id: string;                    // UUID v4
  accountId: string;
  type: TransactionType;         // CREDIT | DEBIT | TRANSFER_IN | TRANSFER_OUT | FEE
  amount: BigInt;                // Minor units, always positive
  balanceAfter: BigInt;          // Snapshot for audit
  counterparty?: Counterparty;   // For transfers/tap-to-pay
  metadata: TransactionMetadata; // NFC terminal ID, merchant category, etc.
  status: TransactionStatus;     // PENDING | SETTLED | FAILED | REVERSED
  idempotencyKey: string;        // Client-generated, prevents double-spend
  createdAt: Timestamp;
  settledAt?: Timestamp;
}

interface Counterparty {
  type: 'MERCHANT' | 'PEER' | 'SYSTEM';
  identifier: string;            // Merchant ID, peer wallet ID, or system code
  name?: string;
  terminalId?: string;           // For tap-to-pay
}

interface TransactionMetadata {
  nfcTerminalId?: string;
  merchantCategoryCode?: string; // MCC
  entryMode: 'NFC_CONTACTLESS' | 'NFC_EMV' | 'MANUAL';
  authMethod: 'PIN' | 'BIOMETRIC' | 'DEVICE_PASSCODE' | 'NONE';
  cryptogram?: string;           // EMV ARQC/TC
  cvmResults?: string;           // Cardholder Verification Method results
}
```

### 1.2 Storage Strategy

| Layer | Technology | Purpose |
|-------|------------|---------|
| Hot | SQLite (WAL mode) / Realm | Local-first, offline-capable, sub-ms reads |
| Warm | Encrypted backup (SQLCipher) | Device migration, disaster recovery |
| Cold | Cloud sync (end-to-end encrypted) | Multi-device, audit trail |

**Invariants:**
- Balance = Σ(credits) − Σ(debits) for settled transactions only
- No in-place mutation — append-only transaction log
- Idempotency key uniqueness enforced at write path

### 1.3 Concurrency Control

```typescript
async function applyTransaction(tx: Transaction): Promise<Result<Account, LedgerError>> {
  return db.transaction('exclusive', async () => {
    const account = await db.accounts.get(tx.accountId);
    if (account.version !== tx.expectedVersion) {
      return Err(new OptimisticLockError());
    }
    if (tx.type === 'DEBIT' && account.balance < tx.amount) {
      return Err(new InsufficientFundsError());
    }
    const newBalance = tx.type.startsWith('CREDIT') || tx.type === 'TRANSFER_IN'
      ? account.balance + tx.amount
      : account.balance - tx.amount;
    
    await db.transactions.put({ ...tx, balanceAfter: newBalance, status: 'SETTLED' });
    await db.accounts.put({ ...account, balance: newBalance, version: account.version + 1 });
    return Ok({ ...account, balance: newBalance });
  });
}
```

---

## 2. Mobile Wallet Architecture

### 2.1 Component Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                      Mobile Application                      │
├─────────────┬─────────────┬─────────────┬───────────────────┤
│   UI Layer  │  Wallet     │  Secure     │  NFC/Platform     │
│  (React     │  Core       │  Enclave    │  Interface        │
│   Native)   │  (TypeScript│  (Keychain/ │  (CoreNFC /       │
│             │   + WASM)   │   Keystore) │   Android NFC)    │
└──────┬──────┴──────┬───────┴──────┬──────┴────────┬─────────┘
       │             │              │               │
       ▼             ▼              ▼               ▼
┌─────────────────────────────────────────────────────────────┐
│                    Platform Security Layer                     │
│  iOS: Secure Enclave + Keychain + LocalAuthentication         │
│  Android: StrongBox/TEE + Keystore + BiometricPrompt          │
└─────────────────────────────────────────────────────────────┘
```

### 2.2 Key Management

| Key Purpose | Algorithm | Storage | Rotation |
|-------------|-----------|---------|----------|
| Wallet master seed | BIP-39 mnemonic → BIP-32 HD | Secure Enclave / StrongBox | User-initiated only |
| Transaction signing | ECDSA secp256k1 / Ed25519 | Non-extractable hardware key | Per-derivation-path |
| NFC session keys | AES-256-GCM (ephemeral) | Memory only (session) | Per-tap |
| Backup encryption | Argon2id + AES-256-GCM | User password → key | On backup creation |

**Derivation Path (BIP-44):**
```
m / 44' / 60' / 0' / 0 / {account_index}
/ 44' / coin_type' / account' / change / address_index
```

### 2.3 Offline-First Sync Protocol

```
Client                                    Server
  │                                         │
  ├── PUT /sync (since: v123) ────────────►│
  │                    ◄──── 200 OK {       │
  │                      transactions: [...],│
  │                      accounts: [...],   │
  │                      serverVersion: 456 │
  │                    }                     │
  │                                         │
  ├── POST /transactions (batch) ─────────►│
  │                    ◄──── 201 Accepted  │
  │                    ◄──── 200 OK {       │
  │                      settled: [...],    │
  │                      conflicts: []      │
  │                    }                     │
```

Conflict resolution: **Server-authoritative settlement and replay-safe idempotency** are required.
Last-writer-wins is not safe for balances or offline spending, because it can hide a
double-spend or overwrite authoritative account state. Version vectors may help detect
conflicts, but manual review and issuer/acquirer settlement rules must resolve discrepancies.

---

## 3. Tap-to-Pay Integration (NFC)

### 3.1 EMV Contactless Flow

```
┌─────────┐     1. SELECT PPSE          ┌──────────────┐
│ Terminal│ ───────────────────────────► │  Mobile App  │
└─────────┘     2. SELECT AID           └──────┬───────┘
       ▲                   ◄─────────────────────┘
       │ 3. GET PROCESSING OPTIONS
       │ 4. READ RECORD (card data)
       │ 5. GENERATE AC (ARQC)
       │    ◄────────────────────────
       │ 6. VERIFY (PIN/biometric)
       │ 7. GENERATE AC (TC/ARQC)
       │    ──────────────────────►
       │ 8. ISSUER SCRIPT (if any)
       ▼
  Result: APPROVED / DECLINED
```

### 3.2 NFC Implementation (iOS CoreNFC)

```swift
import CoreNFC

class TapToPaySession: NSObject, NFCTagReaderSessionDelegate {
    private var session: NFCTagReaderSession?
    private let walletCore: WalletCore
    
    func start() {
        session = NFCTagReaderSession(pollingOption: .iso14443, delegate: self)
        session?.alertMessage = "Hold near terminal to pay"
        session?.begin()
    }
    
    func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        guard let tag = tags.first, case .iso7816(let isoTag) = tag else { return }
        session.connect(to: tag) { error in
            self.handleEMVExchange(session, isoTag: isoTag)
        }
    }
    
    private func handleEMVExchange(_ session: NFCTagReaderSession, isoTag: NFCISO7816Tag) {
        // 1. SELECT PPSE (2PAY.SYS.DDF01)
        let ppse = Data([0x00, 0xA4, 0x04, 0x00, 0x0E, 0x32, 0x50, 0x41, 0x59, 0x2E, 0x53, 0x59, 0x53, 0x2E, 0x44, 0x44, 0x46, 0x30, 0x31, 0x00])
        sendAPDU(isoTag, ppse) { response in
            // 2. Parse AID from PPSE response, SELECT AID
            // 3. GPO → READ RECORD → GENERATE AC
            // 4. Present CVM (biometric) if required
            // 5. Final GENERATE AC (TC)
            // 6. Update local ledger with transaction
        }
    }
}
```

### 3.3 NFC Implementation (Android)

```kotlin
class TapToPayService : HostApduService() {
    private val walletCore = WalletCore.getInstance()
    
    override fun processCommandApdu(commandApdu: ByteArray, extras: Bundle?): ByteArray {
        return when (commandApdu[1]) {
            0xA4 -> handleSelect(commandApdu)      // SELECT
            0x80 -> handleGPO(commandApdu)         // GET PROCESSING OPTIONS
            0xB2 -> handleReadRecord(commandApdu)  // READ RECORD
           0xAE -> handleGenAC(commandApdu)       // GENERATE AC; illustrative only
            else -> byteArrayOf(0x6D.toByte(), 0x00) // INS not supported
        }
    }
    private fun handleGenAC(apdu: ByteArray): ByteArray {
        val p1 = apdu[2]  // AC type: 0x40=ARQC, 0x00=TC, 0x80=AAC
        val transaction = buildTransactionFromApdu(apdu)

       // This method is synchronous and cannot safely defer an ARQC/TC response behind an
       // asynchronous biometric callback. A production implementation must use the platform,
       // secure element, issuer, and payment-scheme approved authentication flow.
        if (p1 == 0x40) {
           return walletCore.generateApprovedArqc(transaction) // sponsor/secure-element API
        }
       return walletCore.generateApprovedTc(transaction)
    }
}
```

### 3.4 Terminal Compatibility Matrix

| Terminal Type | Kernel | Supported | Notes |
|---------------|--------|-----------|-------|
| Visa payWave | VCPS 3.x | Requires certification | qVSDC, qVSDC+ |
| Mastercard PayPass | M/Chip 4 | Requires certification | Contactless Magstripe, EMV |
| Amex ExpressPay | AEIPS 4.x | Requires certification | |
| Discover D-PAS | D-PAS 2.0 | Requires certification | |
| Interac Flash | Interac 3.x | Requires certification | Canada |
| Generic EMV | EMVCo 2.6+ | Kernel-dependent | No fallback is guaranteed |

---

## 4. Configuration Design

### 4.1 Wallet Configuration Schema

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "type": "object",
  "properties": {
    "wallet": {
      "type": "object",
      "properties": {
        "name": { "type": "string", "maxLength": 50 },
        "defaultCurrency": { "type": "string", "pattern": "^[A-Z]{3}$" },
        "supportedCurrencies": { "type": "array", "items": { "type": "string", "pattern": "^[A-Z]{3}$" } },
        "language": { "type": "string", "pattern": "^[a-z]{2}(-[A-Z]{2})?$" }
      },
      "required": ["name", "defaultCurrency"]
    },
    "security": {
      "type": "object",
      "properties": {
        "biometricRequired": { "type": "boolean", "default": true },
        "devicePasscodeFallback": { "type": "boolean", "default": true },
        "autoLockTimeoutSeconds": { "type": "integer", "minimum": 15, "maximum": 300, "default": 60 },
        "transactionLimitMinorUnits": { "type": "integer", "minimum": 0 },
        "dailySpendLimitMinorUnits": { "type": "integer", "minimum": 0 },
        "requirePinForAmountMinorUnits": { "type": "integer", "minimum": 0 }
      }
    },
    "tapToPay": {
      "type": "object",
      "properties": {
        "enabled": { "type": "boolean", "default": true },
        "preferredAids": { "type": "array", "items": { "type": "string", "pattern": "^[A-F0-9]{10,32}$" } },
        "defaultAid": { "type": "string", "pattern": "^[A-F0-9]{10,32}$" },
        "requireAuthForAmountMinorUnits": { "type": "integer", "minimum": 0, "default": 5000 },
        "allowOfflineTransactions": { "type": "boolean", "default": true },
        "maxOfflineTransactionMinorUnits": { "type": "integer", "minimum": 0, "default": 20000 }
      }
    },
    "backup": {
      "type": "object",
      "properties": {
        "autoBackupEnabled": { "type": "boolean", "default": false },
        "backupFrequencyHours": { "type": "integer", "minimum": 1, "maximum": 168 },
        "cloudProvider": { "type": "string", "enum": ["icloud", "google-drive", "none"] },
        "encryptWithPassword": { "type": "boolean", "default": true }
      }
    },
    "network": {
      "type": "object",
      "properties": {
        "apiBaseUrl": { "type": "string", "format": "uri" },
        "certificatePinningEnabled": { "type": "boolean", "default": true },
        "timeoutSeconds": { "type": "integer", "minimum": 5, "maximum": 60, "default": 30 },
        "retryPolicy": {
          "type": "object",
          "properties": {
            "maxAttempts": { "type": "integer", "default": 3 },
            "baseDelayMs": { "type": "integer", "default": 1000 },
            "maxDelayMs": { "type": "integer", "default": 10000 }
          }
        }
      }
    }
  },
  "required": ["wallet", "security", "tapToPay", "backup", "network"]
}
```

### 4.2 Runtime Configuration Loader

```typescript
class WalletConfig {
  private static instance: WalletConfig;
  private config: WalletConfigSchema;
  private listeners: Set<(config: WalletConfigSchema) => void> = new Set();
  
  static getInstance(): WalletConfig {
    if (!WalletConfig.instance) {
      WalletConfig.instance = new WalletConfig();
    }
    return WalletConfig.instance;
  }
  
  async load(): Promise<void> {
    const stored = await SecureStorage.getItem('wallet_config');
    const defaults = getDefaultConfig();
    this.config = stored ? mergeDeep(defaults, JSON.parse(stored)) : defaults;
    await this.validateAndPersist();
  }
  
  get<T>(path: string): T {
    return path.split('.').reduce((obj, key) => obj?.[key], this.config) as T;
  }
  
  async update(partial: Partial<WalletConfigSchema>): Promise<void> {
    const merged = mergeDeep(this.config, partial);
    const validated = await validateConfig(merged);
    this.config = validated;
    await SecureStorage.setItem('wallet_config', JSON.stringify(validated));
    this.listeners.forEach(cb => cb(validated));
  }
  
  subscribe(cb: (config: WalletConfigSchema) => void): () => void {
    this.listeners.add(cb);
    return () => this.listeners.delete(cb);
  }
}
```

---

## 5. Security Considerations

### 5.1 Threat Model (STRIDE)

| Threat | Mitigation |
|--------|------------|
| **Spoofing** | Mutual TLS + certificate pinning; device attestation (App Attest / Play Integrity) |
| **Tampering** | Signed transactions; hardware-backed keystore; immutable ledger |
| **Repudiation** | Non-repudiable signatures (ECDSA); audit log with Merkle proofs |
| **Information Disclosure** | E2E encryption; keys never leave Secure Enclave/StrongBox; NFC session keys ephemeral |
| **DoS** | Rate limiting; offline mode; local-first architecture |
| **Elevation of Privilege** | Biometric gating; per-transaction auth; no root/jailbreak detection bypass |

### 5.2 Data Protection Classes (iOS) / Key Protection (Android)

| Data | iOS Protection | Android Protection |
|------|----------------|---------------------|
| Master seed | `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly` + `kSecAttrAccessControlPrivateKeyUsage` | `KeyProperties.AUTH_DEVICE_CREDENTIAL` + `KeyProperties.AUTH_BIOMETRIC_STRONG` |
| Transaction keys | Ephemeral, memory-only | Ephemeral, memory-only |
| Backup ciphertext | `kSecAttrAccessibleAfterFirstUnlock` | `ENCRYPTED` storage |
| Config | `kSecAttrAccessibleWhenUnlocked` | Default shared prefs (encrypted filesystem) |

---

## 6. API Contracts

### 6.1 Wallet Core (TypeScript/WASM)

```typescript
interface WalletCore {
  // Account management
  createAccount(currency: CurrencyCode): Promise<Account>;
  getAccount(id: string): Promise<Account | null>;
  listAccounts(): Promise<Account[]>;
  
  // Transactions
  createTransaction(params: CreateTransactionParams): Promise<Transaction>;
  signTransaction(tx: Transaction, auth: AuthContext): Promise<SignedTransaction>;
  submitTransaction(signed: SignedTransaction): Promise<TransactionResult>;
  
  // Tap-to-pay
  prepareTapToPay(amount: BigInt, currency: CurrencyCode): Promise<TapToPaySession>;
  completeTapToPay(session: TapToPaySession, auth: AuthContext): Promise<Transaction>;
  
  // Sync
  sync(): Promise<SyncResult>;
  
  // Backup/Restore
  exportBackup(password: string): Promise<BackupData>;
  importBackup(data: BackupData, password: string): Promise<void>;
}

interface AuthContext {
  type: 'BIOMETRIC' | 'DEVICE_PASSCODE' | 'PIN';
  credential: string; // Biometric token, PIN hash, etc.
}
```

### 6.2 Server API (REST + Webhooks)

```
POST   /api/v1/accounts              # Create account
GET    /api/v1/accounts/:id          # Get account
GET    /api/v1/accounts/:id/transactions?since=:version
POST   /api/v1/transactions          # Submit transaction batch
POST   /api/v1/transactions/:id/reverse
GET    /api/v1/sync?since=:version   # Incremental sync
POST   /api/v1/webhooks              # Register webhook (settlement, reversal)
```

---

## 7. Testing Strategy

| Layer | Tool | Coverage Target |
|-------|------|-----------------|
| Unit (ledger, crypto) | Vitest / cargo test | 95% |
| Integration (NFC, sync) | Detox / Espresso | 80% |
| Contract (API) | Pact | 100% consumer-driven |
| Security | Mobile Security Framework (MobSF) | All OWASP MASVS L2 |
| Chaos | Custom fault injection | Network partitions, power loss |

---

## 8. Deployment Checklist

- [ ] App Store / Play Store review guidelines compliance (NFC entitlements, privacy manifest)
- [ ] EMVCo L1/L2 certification for contactless kernel
- [ ] PCI DSS SAQ-A compliance (if handling PAN)
- [ ] GDPR/CCPA data processing addendum
- [ ] Certificate pinning pins rotated annually
- [ ] Incident response plan for key compromise
- [ ] Automated dependency scanning (Dependabot + OSV)
- [ ] SBOM generation (CycloneDX)

---

*This proposal describes a private, user-sovereign wallet concept with an offline-first ledger,
hardware-backed key-management requirements, and tap-to-pay integration opportunities. It does
not establish that the system is private, EMV-compliant, certified, or production-ready. In
particular, cryptographic material may exist outside a secure element in backup workflows and
runtime memory. A production design must preserve the repository's non-disruption principles,
use an authorized payment network component, meet scheme and platform approval requirements,
and keep custody, settlement, and signing out of any supportive utility role.*