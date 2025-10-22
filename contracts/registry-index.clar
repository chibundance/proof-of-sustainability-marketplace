;; title: registry-index
;; version: 1.0.0
;; summary: Aggregates instruments by issuer, buyer, batch, vintage, and retirement status
;; description: Supports public proofs and compliance exports for regulatory reporting

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-invalid-input (err u402))
(define-constant err-not-authorized (err u403))

;; Status constants
(define-constant status-issued u1)
(define-constant status-available u2)
(define-constant status-retired u3)
(define-constant status-revoked u4)

;; Data Variables
(define-data-var total-indexed uint u0)
(define-data-var total-retired-indexed uint u0)

;; Data Maps - Index Structures
(define-map issuer-batches
  principal
  (list 50 uint)
)

(define-map buyer-batches
  principal
  (list 50 uint)
)

(define-map vintage-index
  uint
  (list 50 uint)
)

(define-map project-index
  (string-ascii 64)
  (list 50 uint)
)

(define-map status-index
  uint
  (list 100 uint)
)

(define-map region-index
  (string-ascii 32)
  (list 50 uint)
)

(define-map standard-index
  (string-ascii 32)
  (list 50 uint)
)

;; Aggregated Statistics
(define-map issuer-stats
  principal
  {
    total-issued: uint,
    total-quantity: uint,
    batch-count: uint
  }
)

(define-map buyer-stats
  principal
  {
    total-purchased: uint,
    total-retired: uint,
    batch-count: uint
  }
)

(define-map vintage-stats
  uint
  {
    total-quantity: uint,
    batch-count: uint,
    retired-quantity: uint
  }
)

(define-map project-stats
  (string-ascii 64)
  {
    total-quantity: uint,
    batch-count: uint,
    issuer: principal
  }
)

;; Public Proof Records
(define-map public-proofs
  uint
  {
    batch-id: uint,
    project-id: (string-ascii 64),
    vintage: uint,
    standard: (string-ascii 32),
    quantity: uint,
    metadata-hash: (buff 32),
    verifier-sig-hash: (buff 32),
    status: uint
  }
)

;; Index Batch
(define-public (index-batch
    (batch-id uint)
    (project-id (string-ascii 64))
    (vintage uint)
    (standard (string-ascii 32))
    (region (string-ascii 32))
    (quantity uint)
    (metadata-hash (buff 32))
    (verifier-sig-hash (buff 32))
    (issuer principal)
    (status uint)
  )
  (let
    (
      (issuer-list (default-to (list) (map-get? issuer-batches issuer)))
      (vintage-list (default-to (list) (map-get? vintage-index vintage)))
      (project-list (default-to (list) (map-get? project-index project-id)))
      (status-list (default-to (list) (map-get? status-index status)))
      (region-list (default-to (list) (map-get? region-index region)))
      (standard-list (default-to (list) (map-get? standard-index standard)))
      (current-issuer-stats (default-to 
        { total-issued: u0, total-quantity: u0, batch-count: u0 }
        (map-get? issuer-stats issuer)
      ))
      (current-vintage-stats (default-to
        { total-quantity: u0, batch-count: u0, retired-quantity: u0 }
        (map-get? vintage-stats vintage)
      ))
      (current-project-stats (default-to
        { total-quantity: u0, batch-count: u0, issuer: issuer }
        (map-get? project-stats project-id)
      ))
    )
    
    ;; Update indices
    (map-set issuer-batches issuer 
      (unwrap-panic (as-max-len? (append issuer-list batch-id) u50))
    )
    (map-set vintage-index vintage
      (unwrap-panic (as-max-len? (append vintage-list batch-id) u50))
    )
    (map-set project-index project-id
      (unwrap-panic (as-max-len? (append project-list batch-id) u50))
    )
    (map-set status-index status
      (unwrap-panic (as-max-len? (append status-list batch-id) u100))
    )
    (map-set region-index region
      (unwrap-panic (as-max-len? (append region-list batch-id) u50))
    )
    (map-set standard-index standard
      (unwrap-panic (as-max-len? (append standard-list batch-id) u50))
    )
    
    ;; Update statistics
    (map-set issuer-stats issuer {
      total-issued: (+ (get total-issued current-issuer-stats) u1),
      total-quantity: (+ (get total-quantity current-issuer-stats) quantity),
      batch-count: (+ (get batch-count current-issuer-stats) u1)
    })
    
    (map-set vintage-stats vintage {
      total-quantity: (+ (get total-quantity current-vintage-stats) quantity),
      batch-count: (+ (get batch-count current-vintage-stats) u1),
      retired-quantity: (get retired-quantity current-vintage-stats)
    })
    
    (map-set project-stats project-id {
      total-quantity: (+ (get total-quantity current-project-stats) quantity),
      batch-count: (+ (get batch-count current-project-stats) u1),
      issuer: issuer
    })
    
    ;; Create public proof
    (map-set public-proofs batch-id {
      batch-id: batch-id,
      project-id: project-id,
      vintage: vintage,
      standard: standard,
      quantity: quantity,
      metadata-hash: metadata-hash,
      verifier-sig-hash: verifier-sig-hash,
      status: status
    })
    
    (var-set total-indexed (+ (var-get total-indexed) u1))
    
    (print {
      event: "batch-indexed",
      batch-id: batch-id,
      project-id: project-id,
      issuer: issuer
    })
    
    (ok true)
  )
)

;; Update Retirement in Index
(define-public (index-retirement
    (batch-id uint)
    (quantity uint)
    (buyer principal)
    (vintage uint)
  )
  (let
    (
      (buyer-list (default-to (list) (map-get? buyer-batches buyer)))
      (current-buyer-stats (default-to
        { total-purchased: u0, total-retired: u0, batch-count: u0 }
        (map-get? buyer-stats buyer)
      ))
      (current-vintage-stats (unwrap! (map-get? vintage-stats vintage) err-not-found))
    )
    
    (map-set buyer-batches buyer
      (unwrap-panic (as-max-len? (append buyer-list batch-id) u50))
    )
    
    (map-set buyer-stats buyer {
      total-purchased: (get total-purchased current-buyer-stats),
      total-retired: (+ (get total-retired current-buyer-stats) quantity),
      batch-count: (+ (get batch-count current-buyer-stats) u1)
    })
    
    (map-set vintage-stats vintage (merge current-vintage-stats {
      retired-quantity: (+ (get retired-quantity current-vintage-stats) quantity)
    }))
    
    (var-set total-retired-indexed (+ (var-get total-retired-indexed) quantity))
    
    (print {
      event: "retirement-indexed",
      batch-id: batch-id,
      buyer: buyer,
      quantity: quantity
    })
    
    (ok true)
  )
)

;; Read-Only Query Functions
(define-read-only (get-issuer-batches (issuer principal))
  (ok (map-get? issuer-batches issuer))
)

(define-read-only (get-buyer-batches (buyer principal))
  (ok (map-get? buyer-batches buyer))
)

(define-read-only (get-vintage-batches (vintage uint))
  (ok (map-get? vintage-index vintage))
)

(define-read-only (get-project-batches (project-id (string-ascii 64)))
  (ok (map-get? project-index project-id))
)

(define-read-only (get-status-batches (status uint))
  (ok (map-get? status-index status))
)

(define-read-only (get-region-batches (region (string-ascii 32)))
  (ok (map-get? region-index region))
)

(define-read-only (get-standard-batches (standard (string-ascii 32)))
  (ok (map-get? standard-index standard))
)

;; Statistics Queries
(define-read-only (get-issuer-stats (issuer principal))
  (ok (map-get? issuer-stats issuer))
)

(define-read-only (get-buyer-stats (buyer principal))
  (ok (map-get? buyer-stats buyer))
)

(define-read-only (get-vintage-stats (vintage uint))
  (ok (map-get? vintage-stats vintage))
)

(define-read-only (get-project-stats (project-id (string-ascii 64)))
  (ok (map-get? project-stats project-id))
)

(define-read-only (get-public-proof (batch-id uint))
  (ok (map-get? public-proofs batch-id))
)

(define-read-only (get-total-indexed)
  (ok (var-get total-indexed))
)

(define-read-only (get-total-retired-indexed)
  (ok (var-get total-retired-indexed))
)

