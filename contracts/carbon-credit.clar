;; title: carbon-credit
;; version: 1.0.0
;; summary: Manages fungible and non-fungible sustainability tokens (tCO2e, SAF certificates, RECs)
;; description: Mints sustainability instruments with batch metadata, verifier signatures, and vintage info

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-invalid-batch (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-not-found (err u104))
(define-constant err-insufficient-balance (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-revoked (err u107))

;; Status constants
(define-constant status-issued u1)
(define-constant status-available u2)
(define-constant status-retired u3)
(define-constant status-revoked u4)

;; Data Variables
(define-data-var next-batch-id uint u1)
(define-data-var next-token-id uint u1)
(define-data-var total-minted uint u0)
(define-data-var total-retired uint u0)

;; Data Maps
(define-map batch-registry
  uint
  {
    project-id: (string-ascii 64),
    batch-id: (string-ascii 64),
    vintage: uint,
    standard: (string-ascii 32),
    methodology: (string-ascii 64),
    region: (string-ascii 32),
    quantity: uint,
    metadata-hash: (buff 32),
    verifier-sig-hash: (buff 32),
    issuer: principal,
    status: uint,
    issued-at: uint
  }
)

(define-map batch-balances
  { batch-id: uint, owner: principal }
  uint
)

(define-map nft-tokens
  uint
  {
    batch-ref: uint,
    token-serial: uint,
    owner: principal,
    status: uint
  }
)

(define-map authorized-issuers principal bool)
(define-map authorized-verifiers principal bool)

;; Authorization Functions
(define-public (add-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-issuers issuer true))
  )
)

(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-verifiers verifier true))
  )
)

(define-public (remove-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-issuers issuer))
  )
)

;; Mint Batch (Fungible Mode)
(define-public (mint-batch
    (project-id (string-ascii 64))
    (batch-id (string-ascii 64))
    (vintage uint)
    (standard (string-ascii 32))
    (methodology (string-ascii 64))
    (region (string-ascii 32))
    (quantity uint)
    (metadata-hash (buff 32))
    (verifier-sig-hash (buff 32))
  )
  (let
    (
      (new-batch-id (var-get next-batch-id))
    )
    (asserts! (default-to false (map-get? authorized-issuers tx-sender)) err-not-authorized)
    (asserts! (> quantity u0) err-invalid-batch)
    
    (map-set batch-registry new-batch-id {
      project-id: project-id,
      batch-id: batch-id,
      vintage: vintage,
      standard: standard,
      methodology: methodology,
      region: region,
      quantity: quantity,
      metadata-hash: metadata-hash,
      verifier-sig-hash: verifier-sig-hash,
      issuer: tx-sender,
      status: status-issued,
      issued-at: stacks-block-height
    })
    
    (map-set batch-balances { batch-id: new-batch-id, owner: tx-sender } quantity)
    (var-set next-batch-id (+ new-batch-id u1))
    (var-set total-minted (+ (var-get total-minted) quantity))
    
    (print {
      event: "batch-minted",
      batch-id: new-batch-id,
      project-id: project-id,
      quantity: quantity,
      issuer: tx-sender
    })
    
    (ok new-batch-id)
  )
)

;; Transfer Fungible Credits
(define-public (transfer-credits (batch-id uint) (amount uint) (recipient principal))
  (let
    (
      (sender-balance (default-to u0 (map-get? batch-balances { batch-id: batch-id, owner: tx-sender })))
      (recipient-balance (default-to u0 (map-get? batch-balances { batch-id: batch-id, owner: recipient })))
      (batch-info (unwrap! (map-get? batch-registry batch-id) err-not-found))
    )
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    (asserts! (not (is-eq (get status batch-info) status-revoked)) err-revoked)
    
    (map-set batch-balances { batch-id: batch-id, owner: tx-sender } (- sender-balance amount))
    (map-set batch-balances { batch-id: batch-id, owner: recipient } (+ recipient-balance amount))
    
    (print {
      event: "credits-transferred",
      batch-id: batch-id,
      from: tx-sender,
      to: recipient,
      amount: amount
    })
    
    (ok true)
  )
)

;; Mint NFT Token
(define-public (mint-nft-token (batch-ref uint) (token-serial uint) (recipient principal))
  (let
    (
      (new-token-id (var-get next-token-id))
      (batch-info (unwrap! (map-get? batch-registry batch-ref) err-not-found))
    )
    (asserts! (default-to false (map-get? authorized-issuers tx-sender)) err-not-authorized)
    (asserts! (not (is-eq (get status batch-info) status-revoked)) err-revoked)
    
    (map-set nft-tokens new-token-id {
      batch-ref: batch-ref,
      token-serial: token-serial,
      owner: recipient,
      status: status-issued
    })
    
    (var-set next-token-id (+ new-token-id u1))
    
    (print {
      event: "nft-minted",
      token-id: new-token-id,
      batch-ref: batch-ref,
      recipient: recipient
    })
    
    (ok new-token-id)
  )
)

;; Revoke Batch
(define-public (revoke-batch (batch-id uint) (reason (string-ascii 128)))
  (let
    (
      (batch-info (unwrap! (map-get? batch-registry batch-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-eq (get status batch-info) status-revoked)) err-invalid-status)
    
    (map-set batch-registry batch-id (merge batch-info { status: status-revoked }))
    
    (print {
      event: "batch-revoked",
      batch-id: batch-id,
      reason: reason
    })
    
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-batch-info (batch-id uint))
  (map-get? batch-registry batch-id)
)

(define-read-only (get-batch-balance (batch-id uint) (owner principal))
  (ok (default-to u0 (map-get? batch-balances { batch-id: batch-id, owner: owner })))
)

(define-read-only (get-nft-token (token-id uint))
  (map-get? nft-tokens token-id)
)

(define-read-only (is-authorized-issuer (issuer principal))
  (default-to false (map-get? authorized-issuers issuer))
)

(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false (map-get? authorized-verifiers verifier))
)

(define-read-only (get-total-minted)
  (ok (var-get total-minted))
)

(define-read-only (get-total-retired)
  (ok (var-get total-retired))
)

(define-read-only (get-next-batch-id)
  (ok (var-get next-batch-id))
)

