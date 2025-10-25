;; title: TaxDAO
;; version: 1.0.0
;; summary: Property assessment dispute resolution via citizen consensus
;; description: A decentralized system where property owners can dispute tax assessments
;; and registered citizens can vote to resolve disputes through consensus

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_DISPUTE_CLOSED (err u104))
(define-constant ERR_ALREADY_VOTED (err u105))
(define-constant ERR_NOT_CITIZEN (err u106))
(define-constant ERR_INVALID_STATUS (err u107))
(define-constant ERR_VOTING_PERIOD_ACTIVE (err u108))

;; Voting thresholds and periods
(define-constant VOTING_PERIOD u144) ;; ~24 hours in blocks (assuming 10 min blocks)
(define-constant MIN_QUORUM u3) ;; Minimum number of votes needed
(define-constant APPROVAL_THRESHOLD u60) ;; 60% approval needed

;; Data Variables
(define-data-var dispute-nonce uint u0)
(define-data-var citizen-count uint u0)

;; Data Maps

;; Track registered citizens who can vote
(define-map citizens principal bool)

;; Property assessments
(define-map property-assessments
    { property-id: (string-ascii 64) }
    {
        owner: principal,
        assessed-value: uint,
        last-update: uint
    }
)

;; Disputes submitted by property owners
(define-map disputes
    { dispute-id: uint }
    {
        property-id: (string-ascii 64),
        owner: principal,
        current-assessment: uint,
        proposed-assessment: uint,
        reason: (string-utf8 500),
        created-at: uint,
        voting-ends-at: uint,
        status: (string-ascii 20), ;; "active", "approved", "rejected"
        votes-for: uint,
        votes-against: uint,
        total-voters: uint
    }
)

;; Track votes for each dispute
(define-map dispute-votes
    { dispute-id: uint, voter: principal }
    { vote: bool, voted-at: uint }
)

;; Public Functions

;; Register a new citizen voter (for demo, anyone can register)
;; In production, this would be restricted to verified citizens
(define-public (register-citizen)
    (let ((caller tx-sender))
        (asserts! (is-none (map-get? citizens caller)) ERR_ALREADY_EXISTS)
        (map-set citizens caller true)
        (var-set citizen-count (+ (var-get citizen-count) u1))
        (ok true)
    )
)

;; Admin function to register a property assessment
(define-public (register-property (property-id (string-ascii 64)) (owner principal) (assessed-value uint))
    (let ((current-height stacks-block-height))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> assessed-value u0) ERR_INVALID_AMOUNT)
        (ok (map-set property-assessments
            { property-id: property-id }
            {
                owner: owner,
                assessed-value: assessed-value,
                last-update: current-height
            }
        ))
    )
)

;; Property owner submits a dispute
(define-public (submit-dispute
    (property-id (string-ascii 64))
    (proposed-assessment uint)
    (reason (string-utf8 500)))
    (let
        (
            (property (unwrap! (map-get? property-assessments { property-id: property-id }) ERR_NOT_FOUND))
            (dispute-id (var-get dispute-nonce))
            (current-height stacks-block-height)
        )
        (asserts! (is-eq tx-sender (get owner property)) ERR_UNAUTHORIZED)
        (asserts! (> proposed-assessment u0) ERR_INVALID_AMOUNT)
        (asserts! (not (is-eq proposed-assessment (get assessed-value property))) ERR_INVALID_AMOUNT)

        (map-set disputes
            { dispute-id: dispute-id }
            {
                property-id: property-id,
                owner: tx-sender,
                current-assessment: (get assessed-value property),
                proposed-assessment: proposed-assessment,
                reason: reason,
                created-at: current-height,
                voting-ends-at: (+ current-height VOTING_PERIOD),
                status: "active",
                votes-for: u0,
                votes-against: u0,
                total-voters: u0
            }
        )
        (var-set dispute-nonce (+ dispute-id u1))
        (ok dispute-id)
    )
)

;; Citizens vote on a dispute
(define-public (vote-on-dispute (dispute-id uint) (vote-for bool))
    (let
        (
            (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR_NOT_FOUND))
            (voter tx-sender)
            (current-height stacks-block-height)
        )
        (asserts! (default-to false (map-get? citizens voter)) ERR_NOT_CITIZEN)
        (asserts! (is-eq (get status dispute) "active") ERR_DISPUTE_CLOSED)
        (asserts! (<= current-height (get voting-ends-at dispute)) ERR_DISPUTE_CLOSED)
        (asserts! (is-none (map-get? dispute-votes { dispute-id: dispute-id, voter: voter })) ERR_ALREADY_VOTED)

        ;; Record the vote
        (map-set dispute-votes
            { dispute-id: dispute-id, voter: voter }
            { vote: vote-for, voted-at: current-height }
        )

        ;; Update dispute vote counts
        (map-set disputes
            { dispute-id: dispute-id }
            (merge dispute {
                votes-for: (if vote-for (+ (get votes-for dispute) u1) (get votes-for dispute)),
                votes-against: (if vote-for (get votes-against dispute) (+ (get votes-against dispute) u1)),
                total-voters: (+ (get total-voters dispute) u1)
            })
        )
        (ok true)
    )
)

;; Finalize a dispute after voting period ends
(define-public (finalize-dispute (dispute-id uint))
    (let
        (
            (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR_NOT_FOUND))
            (property-id (get property-id dispute))
            (property (unwrap! (map-get? property-assessments { property-id: property-id }) ERR_NOT_FOUND))
            (current-height stacks-block-height)
        )
        (asserts! (is-eq (get status dispute) "active") ERR_INVALID_STATUS)
        (asserts! (> current-height (get voting-ends-at dispute)) ERR_VOTING_PERIOD_ACTIVE)
        (asserts! (>= (get total-voters dispute) MIN_QUORUM) ERR_INVALID_STATUS)

        (let
            (
                (approval-rate (/ (* (get votes-for dispute) u100) (get total-voters dispute)))
                (approved (>= approval-rate APPROVAL_THRESHOLD))
            )
            ;; Update dispute status
            (map-set disputes
                { dispute-id: dispute-id }
                (merge dispute { status: (if approved "approved" "rejected") })
            )

            ;; If approved, update property assessment
            (if approved
                (map-set property-assessments
                    { property-id: property-id }
                    (merge property {
                        assessed-value: (get proposed-assessment dispute),
                        last-update: current-height
                    })
                )
                true
            )
            (ok approved)
        )
    )
)

;; Read-only Functions

;; Check if an address is a registered citizen
(define-read-only (is-citizen (address principal))
    (ok (default-to false (map-get? citizens address)))
)

;; Get property assessment details
(define-read-only (get-property-assessment (property-id (string-ascii 64)))
    (ok (map-get? property-assessments { property-id: property-id }))
)

;; Get dispute details
(define-read-only (get-dispute (dispute-id uint))
    (ok (map-get? disputes { dispute-id: dispute-id }))
)

;; Get vote details for a specific voter on a dispute
(define-read-only (get-vote (dispute-id uint) (voter principal))
    (ok (map-get? dispute-votes { dispute-id: dispute-id, voter: voter }))
)

;; Check if voting period is still active
(define-read-only (is-voting-active (dispute-id uint))
    (match (map-get? disputes { dispute-id: dispute-id })
        dispute (ok (and
            (is-eq (get status dispute) "active")
            (<= stacks-block-height (get voting-ends-at dispute))
        ))
        ERR_NOT_FOUND
    )
)

;; Get current dispute nonce (total disputes created)
(define-read-only (get-dispute-count)
    (ok (var-get dispute-nonce))
)

;; Get total registered citizens
(define-read-only (get-citizen-count)
    (ok (var-get citizen-count))
)

;; Calculate approval percentage for a dispute
(define-read-only (get-approval-rate (dispute-id uint))
    (match (map-get? disputes { dispute-id: dispute-id })
        dispute
            (if (> (get total-voters dispute) u0)
                (ok (/ (* (get votes-for dispute) u100) (get total-voters dispute)))
                (ok u0)
            )
        ERR_NOT_FOUND
    )
)
