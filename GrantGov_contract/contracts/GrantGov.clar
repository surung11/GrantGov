;; title: GrantGov
;; version: 1.0.0
;; summary: Community-driven governance platform for decentralized fund management
;; description: A comprehensive governance system for grant applications, community voting,
;;              scoring mechanisms, and batched fund distribution

;; ==================== TRAITS ====================

;; ==================== TOKEN DEFINITIONS ====================

;; ==================== CONSTANTS ====================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-INITIALIZED (err u101))
(define-constant ERR-NOT-INITIALIZED (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-APPLICATION-NOT-FOUND (err u105))
(define-constant ERR-INVALID-STATUS (err u106))
(define-constant ERR-ALREADY-VOTED (err u107))
(define-constant ERR-VOTING-CLOSED (err u108))
(define-constant ERR-VOTING-OPEN (err u109))
(define-constant ERR-INVALID-SCORE (err u110))
(define-constant ERR-NOT-REVIEWER (err u111))
(define-constant ERR-BATCH-NOT-FOUND (err u112))
(define-constant ERR-BATCH-ALREADY-DISTRIBUTED (err u113))
(define-constant ERR-APPLICATION-NOT-APPROVED (err u114))
(define-constant ERR-ALREADY-CLAIMED (err u115))
(define-constant ERR-INVALID-BATCH (err u116))

;; Application status constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-UNDER-REVIEW u1)
(define-constant STATUS-APPROVED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-FUNDED u4)

;; Governance parameters
(define-constant MIN-VOTING-PERIOD u144)  ;; ~1 day in blocks
(define-constant MAX-VOTING-PERIOD u4320) ;; ~30 days in blocks
(define-constant MIN-SCORE u0)
(define-constant MAX-SCORE u100)
(define-constant APPROVAL-THRESHOLD u60)  ;; 60% score needed for approval

;; ==================== DATA VARIABLES ====================

;; Contract initialization state
(define-data-var contract-owner principal tx-sender)
(define-data-var is-initialized bool false)

;; Treasury and fund management
(define-data-var treasury-balance uint u0)
(define-data-var total-distributed uint u0)

;; Application tracking
(define-data-var application-nonce uint u0)

;; Batch tracking
(define-data-var batch-nonce uint u0)
(define-data-var current-batch-id uint u0)

;; Governance parameters
(define-data-var voting-period uint u1008) ;; ~7 days default

;; ==================== DATA MAPS ====================

;; Grant applications
(define-map applications
    { application-id: uint }
    {
        applicant: principal,
        title: (string-utf8 100),
        description: (string-utf8 500),
        requested-amount: uint,
        status: uint,
        created-at: uint,
        voting-ends-at: uint,
        total-score: uint,
        review-count: uint,
        batch-id: uint
    }
)

;; Reviewer registry
(define-map reviewers
    { reviewer: principal }
    { is-active: bool, reviews-completed: uint }
)

;; Application scores by reviewer
(define-map application-scores
    { application-id: uint, reviewer: principal }
    { score: uint, comment: (string-utf8 200) }
)

;; Community votes on applications
(define-map votes
    { application-id: uint, voter: principal }
    { support: bool, voting-power: uint }
)

;; Vote tallies for applications
(define-map vote-tallies
    { application-id: uint }
    { votes-for: uint, votes-against: uint, total-voters: uint }
)

;; Distribution batches
(define-map distribution-batches
    { batch-id: uint }
    {
        created-at: uint,
        total-amount: uint,
        applications-count: uint,
        is-distributed: bool,
        distributed-at: uint
    }
)

;; Batch application assignments
(define-map batch-applications
    { batch-id: uint, application-id: uint }
    { allocated-amount: uint, is-claimed: bool }
)

;; ==================== PRIVATE FUNCTIONS ====================

;; Check if caller is contract owner
(define-private (is-owner)
    (is-eq tx-sender (var-get contract-owner))
)

;; Check if caller is an active reviewer
(define-private (is-active-reviewer (reviewer principal))
    (default-to false (get is-active (map-get? reviewers { reviewer: reviewer })))
)

;; Calculate average score for an application
(define-private (calculate-average-score (total-score uint) (review-count uint))
    (if (is-eq review-count u0)
        u0
        (/ total-score review-count)
    )
)

;; ==================== PUBLIC FUNCTIONS ====================

;; Initialize the contract
(define-public (initialize)
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (not (var-get is-initialized)) ERR-ALREADY-INITIALIZED)
        (var-set is-initialized true)
        (var-set current-batch-id u1)
        (map-set distribution-batches
            { batch-id: u1 }
            {
                created-at: stacks-block-height,
                total-amount: u0,
                applications-count: u0,
                is-distributed: false,
                distributed-at: u0
            }
        )
        (var-set batch-nonce u1)
        (ok true)
    )
)

;; Deposit funds to treasury
(define-public (deposit-funds (amount uint))
    (begin
        (asserts! (var-get is-initialized) ERR-NOT-INITIALIZED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (ok amount)
    )
)

;; Add a reviewer
(define-public (add-reviewer (reviewer principal))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (var-get is-initialized) ERR-NOT-INITIALIZED)
        (map-set reviewers
            { reviewer: reviewer }
            { is-active: true, reviews-completed: u0 }
        )
        (ok true)
    )
)

;; Remove a reviewer
(define-public (remove-reviewer (reviewer principal))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (map-set reviewers
            { reviewer: reviewer }
            { is-active: false, reviews-completed: u0 }
        )
        (ok true)
    )
)

;; Submit a grant application
(define-public (submit-application
    (title (string-utf8 100))
    (description (string-utf8 500))
    (requested-amount uint))
    (let
        (
            (new-id (+ (var-get application-nonce) u1))
            (voting-end (+ stacks-block-height (var-get voting-period)))
        )
        (asserts! (var-get is-initialized) ERR-NOT-INITIALIZED)
        (asserts! (> requested-amount u0) ERR-INVALID-AMOUNT)

        (map-set applications
            { application-id: new-id }
            {
                applicant: tx-sender,
                title: title,
                description: description,
                requested-amount: requested-amount,
                status: STATUS-PENDING,
                created-at: stacks-block-height,
                voting-ends-at: voting-end,
                total-score: u0,
                review-count: u0,
                batch-id: u0
            }
        )

        (map-set vote-tallies
            { application-id: new-id }
            { votes-for: u0, votes-against: u0, total-voters: u0 }
        )

        (var-set application-nonce new-id)
        (ok new-id)
    )
)

;; Score an application (reviewer only)
(define-public (score-application (application-id uint) (score uint) (comment (string-utf8 200)))
    (let
        (
            (application (unwrap! (map-get? applications { application-id: application-id }) ERR-APPLICATION-NOT-FOUND))
            (reviewer-data (unwrap! (map-get? reviewers { reviewer: tx-sender }) ERR-NOT-REVIEWER))
        )
        (asserts! (get is-active reviewer-data) ERR-NOT-REVIEWER)
        (asserts! (and (>= score MIN-SCORE) (<= score MAX-SCORE)) ERR-INVALID-SCORE)
        (asserts! (is-eq (get status application) STATUS-PENDING) ERR-INVALID-STATUS)
        (asserts! (< stacks-block-height (get voting-ends-at application)) ERR-VOTING-CLOSED)

        ;; Check if already scored
        (asserts! (is-none (map-get? application-scores { application-id: application-id, reviewer: tx-sender })) ERR-ALREADY-VOTED)

        ;; Record score
        (map-set application-scores
            { application-id: application-id, reviewer: tx-sender }
            { score: score, comment: comment }
        )

        ;; Update application with new score
        (map-set applications
            { application-id: application-id }
            (merge application {
                total-score: (+ (get total-score application) score),
                review-count: (+ (get review-count application) u1),
                status: STATUS-UNDER-REVIEW
            })
        )

        ;; Update reviewer stats
        (map-set reviewers
            { reviewer: tx-sender }
            (merge reviewer-data {
                reviews-completed: (+ (get reviews-completed reviewer-data) u1)
            })
        )

        (ok true)
    )
)

;; Community vote on application
(define-public (vote-on-application (application-id uint) (support bool))
    (let
        (
            (application (unwrap! (map-get? applications { application-id: application-id }) ERR-APPLICATION-NOT-FOUND))
            (current-tally (unwrap! (map-get? vote-tallies { application-id: application-id }) ERR-APPLICATION-NOT-FOUND))
            (voting-power u1) ;; Simplified: 1 vote per person
        )
        (asserts! (< stacks-block-height (get voting-ends-at application)) ERR-VOTING-CLOSED)
        (asserts! (is-none (map-get? votes { application-id: application-id, voter: tx-sender })) ERR-ALREADY-VOTED)

        ;; Record vote
        (map-set votes
            { application-id: application-id, voter: tx-sender }
            { support: support, voting-power: voting-power }
        )

        ;; Update tally
        (map-set vote-tallies
            { application-id: application-id }
            {
                votes-for: (if support (+ (get votes-for current-tally) voting-power) (get votes-for current-tally)),
                votes-against: (if support (get votes-against current-tally) (+ (get votes-against current-tally) voting-power)),
                total-voters: (+ (get total-voters current-tally) u1)
            }
        )

        (ok true)
    )
)

;; Finalize application review and determine approval
(define-public (finalize-application (application-id uint))
    (let
        (
            (application (unwrap! (map-get? applications { application-id: application-id }) ERR-APPLICATION-NOT-FOUND))
            (tally (unwrap! (map-get? vote-tallies { application-id: application-id }) ERR-APPLICATION-NOT-FOUND))
            (avg-score (calculate-average-score (get total-score application) (get review-count application)))
            (total-votes (+ (get votes-for tally) (get votes-against tally)))
            (approval-percentage (if (> total-votes u0)
                (/ (* (get votes-for tally) u100) total-votes)
                u0))
        )
        (asserts! (>= stacks-block-height (get voting-ends-at application)) ERR-VOTING-OPEN)
        (asserts! (or (is-eq (get status application) STATUS-PENDING)
                      (is-eq (get status application) STATUS-UNDER-REVIEW)) ERR-INVALID-STATUS)

        ;; Determine if approved based on score and vote
        (if (and (>= avg-score APPROVAL-THRESHOLD) (>= approval-percentage u50))
            (begin
                (map-set applications
                    { application-id: application-id }
                    (merge application {
                        status: STATUS-APPROVED,
                        batch-id: (var-get current-batch-id)
                    })
                )
                ;; Add to current batch
                (map-set batch-applications
                    { batch-id: (var-get current-batch-id), application-id: application-id }
                    { allocated-amount: (get requested-amount application), is-claimed: false }
                )
                ;; Update batch info
                (match (map-get? distribution-batches { batch-id: (var-get current-batch-id) })
                    batch-data
                    (map-set distribution-batches
                        { batch-id: (var-get current-batch-id) }
                        (merge batch-data {
                            total-amount: (+ (get total-amount batch-data) (get requested-amount application)),
                            applications-count: (+ (get applications-count batch-data) u1)
                        })
                    )
                    false
                )
                (ok STATUS-APPROVED)
            )
            (begin
                (map-set applications
                    { application-id: application-id }
                    (merge application { status: STATUS-REJECTED })
                )
                (ok STATUS-REJECTED)
            )
        )
    )
)

;; Create a new distribution batch
(define-public (create-new-batch)
    (let
        (
            (new-batch-id (+ (var-get batch-nonce) u1))
        )
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)

        (map-set distribution-batches
            { batch-id: new-batch-id }
            {
                created-at: stacks-block-height,
                total-amount: u0,
                applications-count: u0,
                is-distributed: false,
                distributed-at: u0
            }
        )

        (var-set batch-nonce new-batch-id)
        (var-set current-batch-id new-batch-id)
        (ok new-batch-id)
    )
)

;; Distribute funds for a batch (marks batch as distributed)
(define-public (distribute-batch (batch-id uint))
    (let
        (
            (batch (unwrap! (map-get? distribution-batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
        )
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (not (get is-distributed batch)) ERR-BATCH-ALREADY-DISTRIBUTED)
        (asserts! (<= (get total-amount batch) (var-get treasury-balance)) ERR-INSUFFICIENT-FUNDS)

        ;; Mark batch as distributed
        (map-set distribution-batches
            { batch-id: batch-id }
            (merge batch {
                is-distributed: true,
                distributed-at: stacks-block-height
            })
        )

        (ok true)
    )
)

;; Claim funds for an approved application
(define-public (claim-grant (application-id uint))
    (let
        (
            (application (unwrap! (map-get? applications { application-id: application-id }) ERR-APPLICATION-NOT-FOUND))
            (batch-id (get batch-id application))
            (batch (unwrap! (map-get? distribution-batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
            (batch-app (unwrap! (map-get? batch-applications { batch-id: batch-id, application-id: application-id }) ERR-APPLICATION-NOT-FOUND))
            (claim-amount (get allocated-amount batch-app))
        )
        (asserts! (is-eq tx-sender (get applicant application)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status application) STATUS-APPROVED) ERR-APPLICATION-NOT-APPROVED)
        (asserts! (get is-distributed batch) ERR-INVALID-BATCH)
        (asserts! (not (get is-claimed batch-app)) ERR-ALREADY-CLAIMED)
        (asserts! (<= claim-amount (var-get treasury-balance)) ERR-INSUFFICIENT-FUNDS)

        ;; Transfer funds
        (try! (as-contract (stx-transfer? claim-amount tx-sender (get applicant application))))

        ;; Update state
        (map-set batch-applications
            { batch-id: batch-id, application-id: application-id }
            (merge batch-app { is-claimed: true })
        )

        (map-set applications
            { application-id: application-id }
            (merge application { status: STATUS-FUNDED })
        )

        (var-set treasury-balance (- (var-get treasury-balance) claim-amount))
        (var-set total-distributed (+ (var-get total-distributed) claim-amount))

        (ok claim-amount)
    )
)

;; Update voting period (owner only)
(define-public (set-voting-period (new-period uint))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (and (>= new-period MIN-VOTING-PERIOD) (<= new-period MAX-VOTING-PERIOD)) ERR-INVALID-AMOUNT)
        (var-set voting-period new-period)
        (ok true)
    )
)

;; Transfer ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

;; ==================== READ-ONLY FUNCTIONS ====================

;; Get application details
(define-read-only (get-application (application-id uint))
    (map-get? applications { application-id: application-id })
)

;; Get application score by reviewer
(define-read-only (get-application-score (application-id uint) (reviewer principal))
    (map-get? application-scores { application-id: application-id, reviewer: reviewer })
)

;; Get vote tally for application
(define-read-only (get-vote-tally (application-id uint))
    (map-get? vote-tallies { application-id: application-id })
)

;; Get user vote on application
(define-read-only (get-user-vote (application-id uint) (voter principal))
    (map-get? votes { application-id: application-id, voter: voter })
)

;; Get batch details
(define-read-only (get-batch (batch-id uint))
    (map-get? distribution-batches { batch-id: batch-id })
)

;; Get batch application details
(define-read-only (get-batch-application (batch-id uint) (application-id uint))
    (map-get? batch-applications { batch-id: batch-id, application-id: application-id })
)

;; Get reviewer details
(define-read-only (get-reviewer (reviewer principal))
    (map-get? reviewers { reviewer: reviewer })
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
    (var-get treasury-balance)
)

;; Get total distributed
(define-read-only (get-total-distributed)
    (var-get total-distributed)
)

;; Get application count
(define-read-only (get-application-count)
    (var-get application-nonce)
)

;; Get current batch ID
(define-read-only (get-current-batch-id)
    (var-get current-batch-id)
)

;; Get voting period
(define-read-only (get-voting-period)
    (var-get voting-period)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Check if contract is initialized
(define-read-only (is-contract-initialized)
    (var-get is-initialized)
)

;; Calculate application average score
(define-read-only (get-application-average-score (application-id uint))
    (match (map-get? applications { application-id: application-id })
        app (ok (calculate-average-score (get total-score app) (get review-count app)))
        ERR-APPLICATION-NOT-FOUND
    )
)

;; Check if voting is open for application
(define-read-only (is-voting-open (application-id uint))
    (match (map-get? applications { application-id: application-id })
        app (ok (< stacks-block-height (get voting-ends-at app)))
        ERR-APPLICATION-NOT-FOUND
    )
)
