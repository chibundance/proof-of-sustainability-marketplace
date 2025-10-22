;; title: emissions-oracle
;; version: 1.0.0
;; summary: Anchors hashed MRV data with verifier attestations
;; description: Validates claimed emissions and offsets through measurement, reporting, and verification

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-authorized (err u301))
(define-constant err-invalid-claim (err u302))
(define-constant err-already-exists (err u303))
(define-constant err-not-found (err u304))
(define-constant err-claim-locked (err u305))
(define-constant err-invalid-verifier (err u306))

;; Claim status constants
(define-constant status-submitted u1)
(define-constant status-verified u2)
(define-constant status-locked u3)
(define-constant status-disputed u4)

;; Data Variables
(define-data-var next-claim-id uint u1)
(define-data-var next-attestation-id uint u1)
(define-data-var total-claims uint u0)
(define-data-var total-attestations uint u0)

;; Data Maps
(define-map emissions-claims
  uint
  {
    claim-id: uint,
    operator-id: principal,
    period-start: uint,
    period-end: uint,
    fuel-type: (string-ascii 32),
    fuel-mass: uint,
    distance: uint,
    emission-factor: uint,
    calculated-emissions: uint,
    mrv-data-hash: (buff 32),
    methodology-version: (string-ascii 16),
    status: uint,
    submitted-at: uint
  }
)

(define-map verifier-attestations
  uint
  {
    attestation-id: uint,
    claim-id: uint,
    verifier: principal,
    attestation-hash: (buff 32),
    signature-hash: (buff 32),
    is-approved: bool,
    comments: (string-ascii 256),
    attested-at: uint
  }
)

(define-map claim-verifications
  uint
  (list 5 uint)
)

(define-map authorized-verifiers principal bool)
(define-map authorized-operators principal bool)

;; Authorization Functions
(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-verifiers verifier true))
  )
)

(define-public (add-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-operators operator true))
  )
)

(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-verifiers verifier))
  )
)

;; Submit Emissions Claim
(define-public (submit-claim
    (period-start uint)
    (period-end uint)
    (fuel-type (string-ascii 32))
    (fuel-mass uint)
    (distance uint)
    (emission-factor uint)
    (calculated-emissions uint)
    (mrv-data-hash (buff 32))
    (methodology-version (string-ascii 16))
  )
  (let
    (
      (new-claim-id (var-get next-claim-id))
    )
    (asserts! (default-to false (map-get? authorized-operators tx-sender)) err-not-authorized)
    (asserts! (< period-start period-end) err-invalid-claim)
    (asserts! (> calculated-emissions u0) err-invalid-claim)
    
    (map-set emissions-claims new-claim-id {
      claim-id: new-claim-id,
      operator-id: tx-sender,
      period-start: period-start,
      period-end: period-end,
      fuel-type: fuel-type,
      fuel-mass: fuel-mass,
      distance: distance,
      emission-factor: emission-factor,
      calculated-emissions: calculated-emissions,
      mrv-data-hash: mrv-data-hash,
      methodology-version: methodology-version,
      status: status-submitted,
      submitted-at: stacks-block-height
    })
    
    (var-set next-claim-id (+ new-claim-id u1))
    (var-set total-claims (+ (var-get total-claims) u1))
    
    (print {
      event: "claim-submitted",
      claim-id: new-claim-id,
      operator: tx-sender,
      emissions: calculated-emissions,
      period-start: period-start,
      period-end: period-end
    })
    
    (ok new-claim-id)
  )
)

;; Submit Verifier Attestation
(define-public (submit-attestation
    (claim-id uint)
    (attestation-hash (buff 32))
    (signature-hash (buff 32))
    (is-approved bool)
    (comments (string-ascii 256))
  )
  (let
    (
      (attestation-id (var-get next-attestation-id))
      (claim-data (unwrap! (map-get? emissions-claims claim-id) err-not-found))
      (existing-attestations (default-to (list) (map-get? claim-verifications claim-id)))
    )
    (asserts! (default-to false (map-get? authorized-verifiers tx-sender)) err-invalid-verifier)
    (asserts! (not (is-eq (get status claim-data) status-locked)) err-claim-locked)
    
    (map-set verifier-attestations attestation-id {
      attestation-id: attestation-id,
      claim-id: claim-id,
      verifier: tx-sender,
      attestation-hash: attestation-hash,
      signature-hash: signature-hash,
      is-approved: is-approved,
      comments: comments,
      attested-at: stacks-block-height
    })
    
    (map-set claim-verifications claim-id 
      (unwrap-panic (as-max-len? (append existing-attestations attestation-id) u5))
    )
    
    (if is-approved
      (map-set emissions-claims claim-id (merge claim-data { status: status-verified }))
      (map-set emissions-claims claim-id (merge claim-data { status: status-disputed }))
    )
    
    (var-set next-attestation-id (+ attestation-id u1))
    (var-set total-attestations (+ (var-get total-attestations) u1))
    
    (print {
      event: "attestation-submitted",
      attestation-id: attestation-id,
      claim-id: claim-id,
      verifier: tx-sender,
      approved: is-approved
    })
    
    (ok attestation-id)
  )
)

;; Lock Claim (when matched to retirement)
(define-public (lock-claim (claim-id uint))
  (let
    (
      (claim-data (unwrap! (map-get? emissions-claims claim-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-eq (get status claim-data) status-locked)) err-claim-locked)
    
    (map-set emissions-claims claim-id (merge claim-data { status: status-locked }))
    
    (print {
      event: "claim-locked",
      claim-id: claim-id
    })
    
    (ok true)
  )
)

;; Update Methodology Factor
(define-map methodology-factors
  (string-ascii 32)
  {
    factor-value: uint,
    version: (string-ascii 16),
    updated-at: uint
  }
)

(define-public (update-methodology-factor
    (fuel-type (string-ascii 32))
    (factor-value uint)
    (version (string-ascii 16))
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set methodology-factors fuel-type {
      factor-value: factor-value,
      version: version,
      updated-at: stacks-block-height
    })
    
    (print {
      event: "factor-updated",
      fuel-type: fuel-type,
      factor: factor-value,
      version: version
    })
    
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-claim (claim-id uint))
  (map-get? emissions-claims claim-id)
)

(define-read-only (get-attestation (attestation-id uint))
  (map-get? verifier-attestations attestation-id)
)

(define-read-only (get-claim-attestations (claim-id uint))
  (map-get? claim-verifications claim-id)
)

(define-read-only (get-methodology-factor (fuel-type (string-ascii 32)))
  (map-get? methodology-factors fuel-type)
)

(define-read-only (is-claim-verified (claim-id uint))
  (match (map-get? emissions-claims claim-id)
    claim-data (ok (is-eq (get status claim-data) status-verified))
    (ok false)
  )
)

(define-read-only (is-claim-locked (claim-id uint))
  (match (map-get? emissions-claims claim-id)
    claim-data (ok (is-eq (get status claim-data) status-locked))
    (ok false)
  )
)

(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false (map-get? authorized-verifiers verifier))
)

(define-read-only (is-authorized-operator (operator principal))
  (default-to false (map-get? authorized-operators operator))
)

(define-read-only (get-total-claims)
  (ok (var-get total-claims))
)

(define-read-only (get-total-attestations)
  (ok (var-get total-attestations))
)

