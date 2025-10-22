;; title: offset-transaction
;; version: 1.0.0
;; summary: Records purchases, transfers, and retirements of sustainability tokens
;; description: Links offsets to emissions claims for complete traceability and audit trail

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-authorized (err u201))
(define-constant err-invalid-amount (err u202))
(define-constant err-not-found (err u203))
(define-constant err-already-retired (err u204))
(define-constant err-invalid-claim (err u205))
(define-constant err-insufficient-coverage (err u206))

;; Transaction type constants
(define-constant tx-type-purchase u1)
(define-constant tx-type-transfer u2)
(define-constant tx-type-retirement u3)

;; Data Variables
(define-data-var next-retirement-id uint u1)
(define-data-var next-transaction-id uint u1)
(define-data-var total-transactions uint u0)
(define-data-var total-retirements uint u0)

;; Data Maps
(define-map transaction-records
  uint
  {
    tx-type: uint,
    batch-id: uint,
    from: principal,
    to: principal,
    amount: uint,
    timestamp: uint,
    block: uint
  }
)

(define-map retirement-records
  uint
  {
    retirement-id: uint,
    operator-id: principal,
    claim-id: uint,
    batch-ids: (list 10 uint),
    quantities: (list 10 uint),
    total-quantity: uint,
    reason: (string-ascii 128),
    timestamp: uint,
    block: uint
  }
)

(define-map claim-coverage
  uint
  { 
    total-required: uint,
    total-retired: uint,
    is-locked: bool
  }
)

(define-map operator-retirements
  { operator: principal, claim-id: uint }
  (list 20 uint)
)

(define-map authorized-operators principal bool)

;; Authorization Functions
(define-public (add-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-operators operator true))
  )
)

(define-public (remove-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-operators operator))
  )
)

;; Record Purchase Transaction
(define-public (record-purchase
    (batch-id uint)
    (buyer principal)
    (amount uint)
  )
  (let
    (
      (tx-id (var-get next-transaction-id))
    )
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set transaction-records tx-id {
      tx-type: tx-type-purchase,
      batch-id: batch-id,
      from: tx-sender,
      to: buyer,
      amount: amount,
      timestamp: stacks-block-height,
      block: stacks-block-height
    })
    
    (var-set next-transaction-id (+ tx-id u1))
    (var-set total-transactions (+ (var-get total-transactions) u1))
    
    (print {
      event: "purchase-recorded",
      tx-id: tx-id,
      batch-id: batch-id,
      buyer: buyer,
      amount: amount
    })
    
    (ok tx-id)
  )
)

;; Record Transfer Transaction
(define-public (record-transfer
    (batch-id uint)
    (from principal)
    (to principal)
    (amount uint)
  )
  (let
    (
      (tx-id (var-get next-transaction-id))
    )
    (asserts! (is-eq tx-sender from) err-not-authorized)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set transaction-records tx-id {
      tx-type: tx-type-transfer,
      batch-id: batch-id,
      from: from,
      to: to,
      amount: amount,
      timestamp: stacks-block-height,
      block: stacks-block-height
    })
    
    (var-set next-transaction-id (+ tx-id u1))
    (var-set total-transactions (+ (var-get total-transactions) u1))
    
    (print {
      event: "transfer-recorded",
      tx-id: tx-id,
      batch-id: batch-id,
      from: from,
      to: to,
      amount: amount
    })
    
    (ok tx-id)
  )
)

;; Retire Credits Against Claim
(define-public (retire-against-claim
    (claim-id uint)
    (batch-ids (list 10 uint))
    (quantities (list 10 uint))
    (reason (string-ascii 128))
  )
  (let
    (
      (retirement-id (var-get next-retirement-id))
      (total-qty (fold + quantities u0))
      (claim-info (default-to 
        { total-required: u0, total-retired: u0, is-locked: false }
        (map-get? claim-coverage claim-id)
      ))
    )
    (asserts! (> total-qty u0) err-invalid-amount)
    (asserts! (not (get is-locked claim-info)) err-already-retired)
    
    (map-set retirement-records retirement-id {
      retirement-id: retirement-id,
      operator-id: tx-sender,
      claim-id: claim-id,
      batch-ids: batch-ids,
      quantities: quantities,
      total-quantity: total-qty,
      reason: reason,
      timestamp: stacks-block-height,
      block: stacks-block-height
    })
    
    ;; Update claim coverage
    (map-set claim-coverage claim-id {
      total-required: (get total-required claim-info),
      total-retired: (+ (get total-retired claim-info) total-qty),
      is-locked: (>= (+ (get total-retired claim-info) total-qty) (get total-required claim-info))
    })
    
    (var-set next-retirement-id (+ retirement-id u1))
    (var-set total-retirements (+ (var-get total-retirements) u1))
    
    (print {
      event: "credits-retired",
      retirement-id: retirement-id,
      operator: tx-sender,
      claim-id: claim-id,
      total-quantity: total-qty
    })
    
    (ok retirement-id)
  )
)

;; Initialize Claim Coverage Requirement
(define-public (initialize-claim (claim-id uint) (required-amount uint))
  (begin
    (asserts! (default-to false (map-get? authorized-operators tx-sender)) err-not-authorized)
    (asserts! (> required-amount u0) err-invalid-amount)
    
    (map-set claim-coverage claim-id {
      total-required: required-amount,
      total-retired: u0,
      is-locked: false
    })
    
    (print {
      event: "claim-initialized",
      claim-id: claim-id,
      required-amount: required-amount
    })
    
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-transaction (tx-id uint))
  (map-get? transaction-records tx-id)
)

(define-read-only (get-retirement (retirement-id uint))
  (map-get? retirement-records retirement-id)
)

(define-read-only (get-claim-coverage (claim-id uint))
  (map-get? claim-coverage claim-id)
)

(define-read-only (is-claim-fully-covered (claim-id uint))
  (match (map-get? claim-coverage claim-id)
    claim-data (ok (get is-locked claim-data))
    (ok false)
  )
)

(define-read-only (get-total-transactions)
  (ok (var-get total-transactions))
)

(define-read-only (get-total-retirements)
  (ok (var-get total-retirements))
)

(define-read-only (is-authorized-operator (operator principal))
  (default-to false (map-get? authorized-operators operator))
)

(define-read-only (get-next-retirement-id)
  (ok (var-get next-retirement-id))
)

