
;; title: ResearchChoice
;; version: 1.0.0
;; summary: A peer-driven system for scientific funding decisions and investigation priorities
;; description: This contract enables researchers to propose projects, stake tokens for voting,
;;              and collectively decide on funding allocation for scientific research

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-voting-closed (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-unauthorized (err u107))

;; data vars
(define-data-var next-proposal-id uint u1)
(define-data-var min-stake-amount uint u1000000) ;; 1 STX in micro-STX
(define-data-var voting-period uint u144) ;; blocks (~24 hours)

;; data maps
(define-map proposals
  { proposal-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-requested: uint,
    proposer: principal,
    total-votes: uint,
    yes-votes: uint,
    no-votes: uint,
    created-at: uint,
    voting-ends-at: uint,
    status: (string-ascii 20), ;; "active", "approved", "rejected", "funded"
    funded-amount: uint
  }
)

(define-map votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool, ;; true = yes, false = no
    stake-amount: uint,
    voted-at: uint
  }
)

(define-map user-stakes
  { user: principal }
  { total-staked: uint }
)

(define-map proposal-stakes
  { proposal-id: uint }
  { total-staked: uint }
)

;; public functions

;; Submit a new research proposal
(define-public (submit-proposal (title (string-ascii 100))
                               (description (string-ascii 500))
                               (funding-requested uint))
  (let
    (
      (proposal-id (var-get next-proposal-id))
      (current-block block-height)
      (voting-ends (+ current-block (var-get voting-period)))
    )
    (try! (stx-transfer? (var-get min-stake-amount) tx-sender (as-contract tx-sender)))
    (map-set proposals
      { proposal-id: proposal-id }
      {
        title: title,
        description: description,
        funding-requested: funding-requested,
        proposer: tx-sender,
        total-votes: u0,
        yes-votes: u0,
        no-votes: u0,
        created-at: current-block,
        voting-ends-at: voting-ends,
        status: "active",
        funded-amount: u0
      }
    )
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

;; Vote on a proposal with stake
(define-public (vote-on-proposal (proposal-id uint) (vote bool) (stake-amount uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
      (current-block block-height)
      (existing-vote (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
    )
    ;; Check if voting is still open
    (asserts! (< current-block (get voting-ends-at proposal)) err-voting-closed)
    ;; Check if user hasn't voted already
    (asserts! (is-none existing-vote) err-already-voted)
    ;; Check minimum stake amount
    (asserts! (>= stake-amount (var-get min-stake-amount)) err-invalid-amount)

    ;; Transfer stake to contract
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))

    ;; Record the vote
    (map-set votes
      { proposal-id: proposal-id, voter: tx-sender }
      {
        vote: vote,
        stake-amount: stake-amount,
        voted-at: current-block
      }
    )

    ;; Update proposal vote counts
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal {
        total-votes: (+ (get total-votes proposal) u1),
        yes-votes: (if vote (+ (get yes-votes proposal) u1) (get yes-votes proposal)),
        no-votes: (if vote (get no-votes proposal) (+ (get no-votes proposal) u1))
      })
    )

    ;; Update user stakes
    (let
      (
        (current-user-stake (default-to { total-staked: u0 }
                                       (map-get? user-stakes { user: tx-sender })))
      )
      (map-set user-stakes
        { user: tx-sender }
        { total-staked: (+ (get total-staked current-user-stake) stake-amount) }
      )
    )

    ;; Update proposal stakes
    (let
      (
        (current-proposal-stake (default-to { total-staked: u0 }
                                           (map-get? proposal-stakes { proposal-id: proposal-id })))
      )
      (map-set proposal-stakes
        { proposal-id: proposal-id }
        { total-staked: (+ (get total-staked current-proposal-stake) stake-amount) }
      )
    )

    (ok true)
  )
)

;; Finalize voting and determine outcome
(define-public (finalize-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
      (current-block block-height)
    )
    ;; Check if voting period has ended
    (asserts! (>= current-block (get voting-ends-at proposal)) err-voting-closed)
    ;; Check if proposal is still active
    (asserts! (is-eq (get status proposal) "active") err-already-exists)

    ;; Determine outcome based on votes
    (let
      (
        (yes-votes (get yes-votes proposal))
        (no-votes (get no-votes proposal))
        (new-status (if (> yes-votes no-votes) "approved" "rejected"))
      )
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { status: new-status })
      )
      (ok new-status)
    )
  )
)

;; Fund an approved proposal (only contract owner)
(define-public (fund-proposal (proposal-id uint) (amount uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
    )
    ;; Only contract owner can fund
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    ;; Check if proposal is approved
    (asserts! (is-eq (get status proposal) "approved") err-unauthorized)
    ;; Check if amount doesn't exceed requested funding
    (asserts! (<= amount (get funding-requested proposal)) err-invalid-amount)

    ;; Transfer funds to proposer
    (try! (as-contract (stx-transfer? amount tx-sender (get proposer proposal))))

    ;; Update proposal status and funded amount
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal {
        status: "funded",
        funded-amount: amount
      })
    )

    (ok true)
  )
)

;; Withdraw stake after voting ends (for voters)
(define-public (withdraw-stake (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
      (vote-data (unwrap! (map-get? votes { proposal-id: proposal-id, voter: tx-sender }) err-not-found))
      (current-block block-height)
    )
    ;; Check if voting period has ended
    (asserts! (>= current-block (get voting-ends-at proposal)) err-voting-closed)

    ;; Return stake to voter
    (try! (as-contract (stx-transfer? (get stake-amount vote-data) tx-sender tx-sender)))

    ;; Remove vote record
    (map-delete votes { proposal-id: proposal-id, voter: tx-sender })

    ;; Update user stakes
    (let
      (
        (current-user-stake (unwrap! (map-get? user-stakes { user: tx-sender }) err-not-found))
      )
      (map-set user-stakes
        { user: tx-sender }
        { total-staked: (- (get total-staked current-user-stake) (get stake-amount vote-data)) }
      )
    )

    (ok true)
  )
)

;; read only functions

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get user's total staked amount
(define-read-only (get-user-stakes (user principal))
  (default-to { total-staked: u0 } (map-get? user-stakes { user: user }))
)

;; Get total stakes for a proposal
(define-read-only (get-proposal-stakes (proposal-id uint))
  (default-to { total-staked: u0 } (map-get? proposal-stakes { proposal-id: proposal-id }))
)

;; Get current proposal ID counter
(define-read-only (get-next-proposal-id)
  (var-get next-proposal-id)
)

;; Get minimum stake amount
(define-read-only (get-min-stake-amount)
  (var-get min-stake-amount)
)

;; Get voting period
(define-read-only (get-voting-period)
  (var-get voting-period)
)

;; Check if a proposal is active (voting period not ended)
(define-read-only (is-proposal-active (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal (< block-height (get voting-ends-at proposal))
    false
  )
)

;; private functions

;; Set minimum stake amount (only owner)
(define-public (set-min-stake-amount (new-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set min-stake-amount new-amount)
    (ok true)
  )
)

;; Set voting period (only owner)
(define-public (set-voting-period (new-period uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set voting-period new-period)
    (ok true)
  )
)
