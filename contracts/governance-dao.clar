;; title: governance-dao
;; version: 1.0.0
;; summary: Controls allowlists, methodology policies, and accepted standards
;; description: Manages governance for issuers, verifiers, standards, and disclosure rules

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u500))
(define-constant err-not-authorized (err u501))
(define-constant err-invalid-proposal (err u502))
(define-constant err-already-voted (err u503))
(define-constant err-proposal-not-active (err u504))
(define-constant err-not-found (err u505))
(define-constant err-already-executed (err u506))

;; Proposal status constants
(define-constant proposal-status-active u1)
(define-constant proposal-status-passed u2)
(define-constant proposal-status-rejected u3)
(define-constant proposal-status-executed u4)

;; Proposal type constants
(define-constant type-add-issuer u1)
(define-constant type-add-verifier u2)
(define-constant type-remove-issuer u3)
(define-constant type-remove-verifier u4)
(define-constant type-update-standard u5)
(define-constant type-update-fee u6)
(define-constant type-update-policy u7)

;; Data Variables
(define-data-var next-proposal-id uint u1)
(define-data-var total-proposals uint u0)
(define-data-var quorum-threshold uint u51) ;; 51% required
(define-data-var voting-period uint u144) ;; ~1 day in blocks
(define-data-var total-members uint u1)

;; Data Maps
(define-map proposals
  uint
  {
    proposal-id: uint,
    proposer: principal,
    proposal-type: uint,
    target: principal,
    parameter: (string-ascii 128),
    value: uint,
    description: (string-ascii 256),
    yes-votes: uint,
    no-votes: uint,
    status: uint,
    created-at: uint,
    end-block: uint
  }
)

(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool, weight: uint }
)

(define-map dao-members principal bool)
(define-map member-weights principal uint)

;; Allowlists
(define-map authorized-issuers principal bool)
(define-map authorized-verifiers principal bool)
(define-map authorized-operators principal bool)

;; Standards and Policies
(define-map accepted-standards
  (string-ascii 32)
  {
    is-accepted: bool,
    version: (string-ascii 16),
    updated-at: uint
  }
)

(define-map methodology-policies
  (string-ascii 64)
  {
    is-approved: bool,
    version: (string-ascii 16),
    min-verification-threshold: uint,
    updated-at: uint
  }
)

(define-map fee-schedules
  (string-ascii 32)
  {
    fee-type: (string-ascii 32),
    fee-amount: uint,
    updated-at: uint
  }
)

;; Initialize contract owner as first member
(map-set dao-members contract-owner true)
(map-set member-weights contract-owner u100)

;; DAO Membership Functions
(define-public (add-member (member principal) (weight uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set dao-members member true)
    (map-set member-weights member weight)
    (var-set total-members (+ (var-get total-members) u1))
    (ok true)
  )
)

(define-public (remove-member (member principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete dao-members member)
    (map-delete member-weights member)
    (var-set total-members (- (var-get total-members) u1))
    (ok true)
  )
)

;; Proposal Functions
(define-public (create-proposal
    (proposal-type uint)
    (target principal)
    (parameter (string-ascii 128))
    (value uint)
    (description (string-ascii 256))
  )
  (let
    (
      (proposal-id (var-get next-proposal-id))
    )
    (asserts! (default-to false (map-get? dao-members tx-sender)) err-not-authorized)
    
    (map-set proposals proposal-id {
      proposal-id: proposal-id,
      proposer: tx-sender,
      proposal-type: proposal-type,
      target: target,
      parameter: parameter,
      value: value,
      description: description,
      yes-votes: u0,
      no-votes: u0,
      status: proposal-status-active,
      created-at: stacks-block-height,
      end-block: (+ stacks-block-height (var-get voting-period))
    })
    
    (var-set next-proposal-id (+ proposal-id u1))
    (var-set total-proposals (+ (var-get total-proposals) u1))
    
    (print {
      event: "proposal-created",
      proposal-id: proposal-id,
      proposer: tx-sender,
      type: proposal-type
    })
    
    (ok proposal-id)
  )
)

;; Vote on Proposal
(define-public (vote (proposal-id uint) (support bool))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
      (voter-weight (default-to u0 (map-get? member-weights tx-sender)))
      (existing-vote (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
    )
    (asserts! (default-to false (map-get? dao-members tx-sender)) err-not-authorized)
    (asserts! (is-none existing-vote) err-already-voted)
    (asserts! (is-eq (get status proposal) proposal-status-active) err-proposal-not-active)
    (asserts! (<= stacks-block-height (get end-block proposal)) err-proposal-not-active)
    
    (map-set votes { proposal-id: proposal-id, voter: tx-sender } 
      { vote: support, weight: voter-weight }
    )
    
    (if support
      (map-set proposals proposal-id (merge proposal { 
        yes-votes: (+ (get yes-votes proposal) voter-weight) 
      }))
      (map-set proposals proposal-id (merge proposal { 
        no-votes: (+ (get no-votes proposal) voter-weight) 
      }))
    )
    
    (print {
      event: "vote-cast",
      proposal-id: proposal-id,
      voter: tx-sender,
      support: support,
      weight: voter-weight
    })
    
    (ok true)
  )
)

;; Execute Proposal
(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
      (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
    )
    (asserts! (> stacks-block-height (get end-block proposal)) err-proposal-not-active)
    (asserts! (is-eq (get status proposal) proposal-status-active) err-already-executed)
    
    (if (>= (get yes-votes proposal) (/ (* total-votes (var-get quorum-threshold)) u100))
      (begin
        (map-set proposals proposal-id (merge proposal { status: proposal-status-passed }))
        (unwrap-panic (execute-proposal-action proposal))
        (map-set proposals proposal-id (merge proposal { status: proposal-status-executed }))
        (print { event: "proposal-executed", proposal-id: proposal-id })
        (ok true)
      )
      (begin
        (map-set proposals proposal-id (merge proposal { status: proposal-status-rejected }))
        (print { event: "proposal-rejected", proposal-id: proposal-id })
        (ok false)
      )
    )
  )
)

;; Execute Proposal Actions
(define-private (execute-proposal-action (proposal {proposal-id: uint, proposer: principal, proposal-type: uint, target: principal, parameter: (string-ascii 128), value: uint, description: (string-ascii 256), yes-votes: uint, no-votes: uint, status: uint, created-at: uint, end-block: uint}))
  (let
    (
      (prop-type (get proposal-type proposal))
      (target-principal (get target proposal))
    )
    (if (is-eq prop-type type-add-issuer)
      (begin
        (map-set authorized-issuers target-principal true)
        (ok true)
      )
      (if (is-eq prop-type type-add-verifier)
        (begin
          (map-set authorized-verifiers target-principal true)
          (ok true)
        )
        (if (is-eq prop-type type-remove-issuer)
          (begin
            (map-delete authorized-issuers target-principal)
            (ok true)
          )
          (ok true)
        )
      )
    )
  )
)

;; Standard and Policy Management
(define-public (accept-standard (standard (string-ascii 32)) (version (string-ascii 16)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set accepted-standards standard {
      is-accepted: true,
      version: version,
      updated-at: stacks-block-height
    })
    (ok true)
  )
)

(define-public (update-methodology-policy
    (methodology (string-ascii 64))
    (version (string-ascii 16))
    (min-threshold uint)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set methodology-policies methodology {
      is-approved: true,
      version: version,
      min-verification-threshold: min-threshold,
      updated-at: stacks-block-height
    })
    (ok true)
  )
)

(define-public (set-fee-schedule (fee-type (string-ascii 32)) (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set fee-schedules fee-type {
      fee-type: fee-type,
      fee-amount: amount,
      updated-at: stacks-block-height
    })
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (is-dao-member (member principal))
  (default-to false (map-get? dao-members member))
)

(define-read-only (get-member-weight (member principal))
  (ok (default-to u0 (map-get? member-weights member)))
)

(define-read-only (is-authorized-issuer (issuer principal))
  (default-to false (map-get? authorized-issuers issuer))
)

(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false (map-get? authorized-verifiers verifier))
)

(define-read-only (is-standard-accepted (standard (string-ascii 32)))
  (match (map-get? accepted-standards standard)
    standard-data (ok (get is-accepted standard-data))
    (ok false)
  )
)

(define-read-only (get-methodology-policy (methodology (string-ascii 64)))
  (map-get? methodology-policies methodology)
)

(define-read-only (get-fee-schedule (fee-type (string-ascii 32)))
  (map-get? fee-schedules fee-type)
)

(define-read-only (get-total-proposals)
  (ok (var-get total-proposals))
)

(define-read-only (get-quorum-threshold)
  (ok (var-get quorum-threshold))
)

