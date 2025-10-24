# Decentralized Identity (DID) Smart Contract

A comprehensive Clarity smart contract for managing decentralized identities, verifiable credentials, and delegated access control on the Stacks blockchain.

## Overview

This smart contract provides a complete DID system that enables users to:
- Create and manage their decentralized identities
- Issue and verify credentials through trusted authorities
- Delegate permissions to other identities
- Recover compromised identities through recovery addresses

## Features

### 1. DID Registration & Management
- **Register DID**: Create a unique decentralized identity with document hash and public key
- **Update DID**: Modify identity information (document hash, public key)
- **Deactivate DID**: Disable an identity permanently
- **Recovery System**: Restore access using a pre-designated recovery address

### 2. Verifiable Credentials
- **Issue Credentials**: Trusted issuers can create time-bound credentials for holders
- **Credential Types**: Support for multiple credential types (education, employment, certification, etc.)
- **Revocation**: Issuers can revoke credentials at any time
- **Verification**: Anyone can verify if a credential is valid (not revoked and not expired)
- **Credential Tracking**: Each holder maintains a list of all their credentials

### 3. Delegation System
- **Grant Permissions**: Delegate specific permissions to other identities
- **Time-Bound**: Delegations automatically expire after specified duration
- **Revocable**: Delegators can revoke permissions at any time
- **Flexible Permissions**: Support up to 10 different permission types per delegation

### 4. Trust Framework
- **Trusted Issuers**: Only authorized entities can issue credentials
- **Admin Controls**: Contract owner manages the trusted issuer registry

## Data Structures

### DID Record
```clarity
{
  did-id: uint,                    // Unique identifier
  document-hash: string-ascii 64,  // IPFS/hash of DID document
  public-key: string-ascii 66,     // Public key for verification
  created-at: uint,                // Block height of creation
  updated-at: uint,                // Last update block height
  is-active: bool,                 // Active status
  recovery-address: optional principal  // Recovery address
}
```

### Credential Record
```clarity
{
  holder: principal,               // Credential holder
  issuer: principal,               // Issuing authority
  credential-type: string-ascii 50,// Type of credential
  claim-hash: string-ascii 64,     // Hash of claims
  issued-at: uint,                 // Issuance block height
  expires-at: uint,                // Expiration block height
  is-revoked: bool,                // Revocation status
  metadata: string-ascii 256       // Additional information
}
```

## Usage Examples

### Register a DID
```clarity
(contract-call? .did-system register-did 
  "QmX...abc123"  ;; document-hash
  "0x02a3b4c5..."  ;; public-key
  (some 'ST2RECOVERY...)  ;; optional recovery address
)
;; Returns: (ok u1) - DID ID
```

### Issue a Credential
```clarity
;; Must be called by a trusted issuer
(contract-call? .did-system issue-credential
  'ST1HOLDER...      ;; holder address
  "university-degree" ;; credential type
  "QmY...def456"     ;; claim hash
  u52560             ;; duration (blocks ~1 year)
  "Bachelor of Science in Computer Science"  ;; metadata
)
;; Returns: (ok u1) - Credential ID
```

### Verify a Credential
```clarity
(contract-call? .did-system verify-credential u1)
;; Returns: (ok true) if valid, or error if revoked/expired
```

### Grant Delegation
```clarity
(contract-call? .did-system grant-delegation
  'ST1DELEGATE...
  (list "read-profile" "update-settings")
  u10000  ;; duration in blocks
)
;; Returns: (ok true)
```

### Update DID Information
```clarity
(contract-call? .did-system update-did
  "QmZ...ghi789"   ;; new document hash
  "0x03c6d7e8..."  ;; new public key
)
;; Returns: (ok true)
```

## Read-Only Functions

- `get-did`: Retrieve DID information by principal
- `get-did-by-id`: Retrieve DID information by ID
- `get-credential`: Get credential details by ID
- `get-holder-credentials`: List all credential IDs for a holder
- `is-trusted-issuer`: Check if an address is a trusted issuer
- `get-delegation`: Retrieve delegation details
- `is-credential-valid`: Check credential validity
- `get-did-count`: Get total number of registered DIDs

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Only contract owner can perform this action |
| u101 | err-not-found | Resource not found |
| u102 | err-already-exists | DID already registered |
| u103 | err-unauthorized | Caller not authorized |
| u104 | err-invalid-input | Invalid input parameters |
| u105 | err-expired | Credential has expired |
| u106 | err-revoked | Credential has been revoked |
| u107 | err-not-active | DID is not active |

## Security Considerations

1. **Recovery Address**: Set a recovery address during DID registration to prevent permanent loss of access
2. **Credential Expiration**: All credentials have expiration dates; set appropriate durations
3. **Trusted Issuers**: Only add verified entities as trusted issuers
4. **Delegation Duration**: Use reasonable time limits for delegations
5. **Regular Updates**: Keep DID documents and public keys up to date

## Deployment

1. Deploy the contract to Stacks blockchain
2. Add initial trusted issuers using `add-trusted-issuer`
3. Users can begin registering DIDs
4. Trusted issuers can issue credentials

## Limitations

- Maximum 50 credentials per holder (can be adjusted)
- Maximum 10 permissions per delegation
- String length limits: document-hash (64), public-key (66), credential-type (50), metadata (256)

## Contract Constants

- **Contract Owner**: The deployer address with admin privileges
- **DID Counter**: Tracks total DIDs registered
- **Credential Counter**: Tracks total credentials issued

## Future Enhancements

- Support for credential schemas
- Multi-signature recovery mechanisms
- Credential transfer capabilities
- On-chain credential proofs (zero-knowledge)
- DID resolution services
