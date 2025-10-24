;; Decentralized Identity (DID) System
;; A comprehensive DID management system with credentials and verification

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-expired (err u105))
(define-constant err-revoked (err u106))
(define-constant err-not-active (err u107))

;; Data Variables
(define-data-var did-counter uint u0)
(define-data-var credential-counter uint u0)
(define-data-var trusted-issuers-count uint u0)

;; Data Maps
(define-map dids 
  principal 
  {
    did-id: uint,
    document-hash: (string-ascii 64),
    public-key: (string-ascii 66),
    created-at: uint,
    updated-at: uint,
    is-active: bool,
    recovery-address: (optional principal)
  }
)

(define-map did-by-id uint principal)

(define-map credentials
  uint
  {
    holder: principal,
    issuer: principal,
    credential-type: (string-ascii 50),
    claim-hash: (string-ascii 64),
    issued-at: uint,
    expires-at: uint,
    is-revoked: bool,
    metadata: (string-ascii 256)
  }
)

(define-map holder-credentials principal (list 50 uint))

(define-map trusted-issuers principal bool)

(define-map verification-requests
  uint
  {
    requester: principal,
    subject: principal,
    credential-id: uint,
    status: (string-ascii 20),
    requested-at: uint
  }
)

(define-map delegations
  {delegator: principal, delegate: principal}
  {
    permissions: (list 10 (string-ascii 30)),
    granted-at: uint,
    expires-at: uint,
    is-active: bool
  }
)

;; Read-only functions
(define-read-only (get-did (address principal))
  (ok (map-get? dids address))
)

(define-read-only (get-did-by-id (did-id uint))
  (match (map-get? did-by-id did-id)
    owner (ok (map-get? dids owner))
    (err err-not-found)
  )
)

(define-read-only (get-credential (cred-id uint))
  (ok (map-get? credentials cred-id))
)

(define-read-only (get-holder-credentials (holder principal))
  (ok (default-to (list) (map-get? holder-credentials holder)))
)

(define-read-only (is-trusted-issuer (issuer principal))
  (ok (default-to false (map-get? trusted-issuers issuer)))
)

(define-read-only (get-delegation (delegator principal) (delegate principal))
  (ok (map-get? delegations {delegator: delegator, delegate: delegate}))
)

(define-read-only (is-credential-valid (cred-id uint))
  (match (map-get? credentials cred-id)
    credential (ok (and 
      (not (get is-revoked credential))
      (< block-height (get expires-at credential))
    ))
    (err err-not-found)
  )
)

(define-read-only (get-did-count)
  (ok (var-get did-counter))
)

;; Public functions
(define-public (register-did (document-hash (string-ascii 64)) (public-key (string-ascii 66)) (recovery-address (optional principal)))
  (let
    (
      (caller tx-sender)
      (new-did-id (+ (var-get did-counter) u1))
    )
    (asserts! (is-none (map-get? dids caller)) err-already-exists)
    (asserts! (> (len document-hash) u0) err-invalid-input)
    (asserts! (> (len public-key) u0) err-invalid-input)
    
    (map-set dids caller {
      did-id: new-did-id,
      document-hash: document-hash,
      public-key: public-key,
      created-at: block-height,
      updated-at: block-height,
      is-active: true,
      recovery-address: recovery-address
    })
    
    (map-set did-by-id new-did-id caller)
    (var-set did-counter new-did-id)
    (ok new-did-id)
  )
)

(define-public (update-did (document-hash (string-ascii 64)) (public-key (string-ascii 66)))
  (let
    (
      (caller tx-sender)
      (existing-did (unwrap! (map-get? dids caller) err-not-found))
    )
    (asserts! (get is-active existing-did) err-not-active)
    (asserts! (> (len document-hash) u0) err-invalid-input)
    
    (map-set dids caller (merge existing-did {
      document-hash: document-hash,
      public-key: public-key,
      updated-at: block-height
    }))
    (ok true)
  )
)

(define-public (deactivate-did)
  (let
    (
      (caller tx-sender)
      (existing-did (unwrap! (map-get? dids caller) err-not-found))
    )
    (map-set dids caller (merge existing-did {
      is-active: false,
      updated-at: block-height
    }))
    (ok true)
  )
)

(define-public (recover-did (owner principal) (new-document-hash (string-ascii 64)) (new-public-key (string-ascii 66)))
  (let
    (
      (caller tx-sender)
      (existing-did (unwrap! (map-get? dids owner) err-not-found))
      (recovery-addr (unwrap! (get recovery-address existing-did) err-unauthorized))
    )
    (asserts! (is-eq caller recovery-addr) err-unauthorized)
    
    (map-set dids owner (merge existing-did {
      document-hash: new-document-hash,
      public-key: new-public-key,
      updated-at: block-height,
      is-active: true
    }))
    (ok true)
  )
)

(define-public (issue-credential 
  (holder principal) 
  (credential-type (string-ascii 50))
  (claim-hash (string-ascii 64))
  (duration uint)
  (metadata (string-ascii 256))
)
  (let
    (
      (caller tx-sender)
      (new-cred-id (+ (var-get credential-counter) u1))
      (holder-creds (default-to (list) (map-get? holder-credentials holder)))
    )
    (asserts! (is-some (map-get? dids holder)) err-not-found)
    (asserts! (default-to false (map-get? trusted-issuers caller)) err-unauthorized)
    (asserts! (> (len claim-hash) u0) err-invalid-input)
    (asserts! (> duration u0) err-invalid-input)
    
    (map-set credentials new-cred-id {
      holder: holder,
      issuer: caller,
      credential-type: credential-type,
      claim-hash: claim-hash,
      issued-at: block-height,
      expires-at: (+ block-height duration),
      is-revoked: false,
      metadata: metadata
    })
    
    (map-set holder-credentials holder (unwrap-panic (as-max-len? (append holder-creds new-cred-id) u50)))
    (var-set credential-counter new-cred-id)
    (ok new-cred-id)
  )
)

(define-public (revoke-credential (cred-id uint))
  (let
    (
      (caller tx-sender)
      (credential (unwrap! (map-get? credentials cred-id) err-not-found))
    )
    (asserts! (is-eq caller (get issuer credential)) err-unauthorized)
    (asserts! (not (get is-revoked credential)) err-revoked)
    
    (map-set credentials cred-id (merge credential {
      is-revoked: true
    }))
    (ok true)
  )
)

(define-public (verify-credential (cred-id uint))
  (let
    (
      (credential (unwrap! (map-get? credentials cred-id) err-not-found))
    )
    (asserts! (not (get is-revoked credential)) err-revoked)
    (asserts! (< block-height (get expires-at credential)) err-expired)
    (ok true)
  )
)

(define-public (grant-delegation 
  (delegate principal)
  (permissions (list 10 (string-ascii 30)))
  (duration uint)
)
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-some (map-get? dids caller)) err-not-found)
    (asserts! (is-some (map-get? dids delegate)) err-not-found)
    (asserts! (> duration u0) err-invalid-input)
    
    (map-set delegations {delegator: caller, delegate: delegate} {
      permissions: permissions,
      granted-at: block-height,
      expires-at: (+ block-height duration),
      is-active: true
    })
    (ok true)
  )
)

(define-public (revoke-delegation (delegate principal))
  (let
    (
      (caller tx-sender)
      (delegation (unwrap! (map-get? delegations {delegator: caller, delegate: delegate}) err-not-found))
    )
    (map-set delegations {delegator: caller, delegate: delegate} (merge delegation {
      is-active: false
    }))
    (ok true)
  )
)

;; Admin functions
(define-public (add-trusted-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set trusted-issuers issuer true)
    (var-set trusted-issuers-count (+ (var-get trusted-issuers-count) u1))
    (ok true)
  )
)

(define-public (remove-trusted-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set trusted-issuers issuer false)
    (ok true)
  )
)