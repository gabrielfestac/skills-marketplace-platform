;; Skills Marketplace Platform - Job Matching Contract
;; Match service requests with qualified local providers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u800))
(define-constant err-not-found (err u801))
(define-constant err-already-exists (err u802))
(define-constant err-unauthorized (err u803))
(define-constant err-invalid-input (err u804))
(define-constant err-insufficient-funds (err u805))
(define-constant err-job-not-available (err u806))
(define-constant err-deadline-passed (err u807))
(define-constant err-invalid-status (err u808))
(define-constant err-escrow-locked (err u809))

;; Job matching parameters
(define-constant platform-fee-rate u25000) ;; 2.5%
(define-constant escrow-release-delay u86400) ;; 24 hours
(define-constant max-proposals-per-job u20)
(define-constant min-job-budget u1000000) ;; 1 STX minimum
(define-constant dispute-resolution-fee u500000) ;; 0.5 STX

;; Data Variables
(define-data-var next-job-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var next-contract-id uint u1)
(define-data-var next-dispute-id uint u1)
(define-data-var total-jobs-posted uint u0)
(define-data-var total-value-transacted uint u0)

;; Job Postings
(define-map job-postings
  { job-id: uint }
  {
    client: principal,
    title: (string-ascii 200),
    description: (string-ascii 1000),
    category: (string-ascii 50),
    required-skills: (list 10 (string-ascii 100)),
    budget-min: uint,
    budget-max: uint,
    budget-type: (string-ascii 20), ;; "fixed", "hourly", "negotiable"
    location: (string-ascii 100),
    remote-allowed: bool,
    urgency-level: (string-ascii 20), ;; "low", "medium", "high", "urgent"
    estimated-duration: uint, ;; in hours
    application-deadline: uint,
    start-date: (optional uint),
    completion-deadline: uint,
    special-requirements: (optional (string-ascii 500)),
    status: (string-ascii 20), ;; "open", "in-progress", "completed", "cancelled", "disputed"
    created-date: uint,
    proposals-count: uint,
    selected-provider: (optional uint),
    escrow-amount: uint
  }
)

;; Provider Proposals
(define-map job-proposals
  { proposal-id: uint }
  {
    job-id: uint,
    provider-id: uint,
    provider-principal: principal,
    proposal-title: (string-ascii 200),
    proposal-description: (string-ascii 1000),
    proposed-budget: uint,
    proposed-timeline: uint, ;; in hours
    delivery-date: uint,
    terms: (optional (string-ascii 500)),
    portfolio-references: (list 5 uint),
    status: (string-ascii 20), ;; "submitted", "accepted", "rejected", "withdrawn"
    submitted-date: uint,
    cover-letter: (optional (string-ascii 800)),
    questions-answers: (optional (string-ascii 500))
  }
)

;; Work Contracts
(define-map work-contracts
  { contract-id: uint }
  {
    job-id: uint,
    client: principal,
    provider-id: uint,
    provider-principal: principal,
    agreed-budget: uint,
    agreed-timeline: uint,
    start-date: uint,
    completion-deadline: uint,
    contract-status: (string-ascii 20), ;; "active", "completed", "terminated", "disputed"
    escrow-locked: bool,
    escrow-amount: uint,
    milestones: (list 10 (string-ascii 200)),
    completed-milestones: uint,
    total-milestones: uint,
    payment-released: uint,
    created-date: uint,
    completion-date: (optional uint)
  }
)

;; Work Progress Updates
(define-map work-progress
  { contract-id: uint, update-id: uint }
  {
    update-type: (string-ascii 20), ;; "milestone", "progress", "issue", "completion"
    title: (string-ascii 200),
    description: (string-ascii 500),
    milestone-completed: (optional uint),
    percentage-complete: uint,
    hours-worked: uint,
    submitted-by: principal,
    submission-date: uint,
    attachments: (optional (string-ascii 300)),
    client-approved: bool,
    client-feedback: (optional (string-ascii 400))
  }
)

;; Payment Escrows
(define-map payment-escrows
  { contract-id: uint }
  {
    total-amount: uint,
    amount-locked: uint,
    amount-released: uint,
    platform-fee: uint,
    client-deposit: uint,
    release-schedule: (list 10 uint), ;; Milestone release amounts
    automatic-release: bool,
    release-delay: uint,
    last-activity: uint,
    dispute-raised: bool
  }
)

;; Dispute Resolution
(define-map work-disputes
  { dispute-id: uint }
  {
    contract-id: uint,
    raised-by: principal,
    dispute-type: (string-ascii 50), ;; "quality", "payment", "timeline", "scope", "communication"
    dispute-reason: (string-ascii 500),
    evidence-urls: (optional (string-ascii 300)),
    dispute-date: uint,
    resolution-status: (string-ascii 20), ;; "open", "investigating", "resolved", "escalated"
    arbitrator: (optional principal),
    resolution: (optional (string-ascii 500)),
    resolution-date: (optional uint),
    resolution-amount: uint
  }
)

;; Job Search and Matching
(define-map job-searches
  { search-id: uint }
  {
    searcher: principal,
    search-query: (string-ascii 200),
    category-filters: (list 5 (string-ascii 50)),
    skill-filters: (list 10 (string-ascii 100)),
    budget-min: uint,
    budget-max: uint,
    location-filter: (optional (string-ascii 100)),
    remote-only: bool,
    urgency-filter: (string-ascii 20),
    created-date: uint,
    results-count: uint
  }
)

;; Data variables for IDs
(define-data-var next-update-id uint u1)
(define-data-var next-search-id uint u1)

;; Public Functions

;; Post a new job
(define-public (post-job
    (title (string-ascii 200))
    (description (string-ascii 1000))
    (category (string-ascii 50))
    (required-skills (list 10 (string-ascii 100)))
    (budget-min uint)
    (budget-max uint)
    (budget-type (string-ascii 20))
    (location (string-ascii 100))
    (remote-allowed bool)
    (estimated-duration uint)
    (completion-deadline uint))
  (let
    (
      (job-id (var-get next-job-id))
      (current-time u1640995200)
      (application-deadline (+ current-time u604800)) ;; 7 days
    )
    (asserts! (>= budget-min min-job-budget) err-invalid-input)
    (asserts! (>= budget-max budget-min) err-invalid-input)
    (asserts! (> completion-deadline current-time) err-invalid-input)
    (asserts! (or (is-eq budget-type "fixed")
                  (or (is-eq budget-type "hourly")
                      (is-eq budget-type "negotiable"))) err-invalid-input)
    
    ;; Create job posting
    (map-set job-postings
      {job-id: job-id}
      {
        client: tx-sender,
        title: title,
        description: description,
        category: category,
        required-skills: required-skills,
        budget-min: budget-min,
        budget-max: budget-max,
        budget-type: budget-type,
        location: location,
        remote-allowed: remote-allowed,
        urgency-level: "medium",
        estimated-duration: estimated-duration,
        application-deadline: application-deadline,
        start-date: none,
        completion-deadline: completion-deadline,
        special-requirements: none,
        status: "open",
        created-date: current-time,
        proposals-count: u0,
        selected-provider: none,
        escrow-amount: u0
      }
    )
    
    ;; Update counters
    (var-set next-job-id (+ job-id u1))
    (var-set total-jobs-posted (+ (var-get total-jobs-posted) u1))
    
    (ok job-id)
  )
)

;; Submit proposal for job
(define-public (submit-proposal
    (job-id uint)
    (provider-id uint)
    (proposal-title (string-ascii 200))
    (proposal-description (string-ascii 1000))
    (proposed-budget uint)
    (proposed-timeline uint)
    (delivery-date uint))
  (let
    (
      (proposal-id (var-get next-proposal-id))
      (current-time u1640995200)
      (job (unwrap! (map-get? job-postings {job-id: job-id}) err-not-found))
    )
    (asserts! (is-eq (get status job) "open") err-job-not-available)
    (asserts! (< current-time (get application-deadline job)) err-deadline-passed)
    (asserts! (< (get proposals-count job) max-proposals-per-job) err-invalid-input)
    (asserts! (and (>= proposed-budget (get budget-min job))
                   (<= proposed-budget (get budget-max job))) err-invalid-input)
    (asserts! (> delivery-date current-time) err-invalid-input)
    
    ;; Create proposal
    (map-set job-proposals
      {proposal-id: proposal-id}
      {
        job-id: job-id,
        provider-id: provider-id,
        provider-principal: tx-sender,
        proposal-title: proposal-title,
        proposal-description: proposal-description,
        proposed-budget: proposed-budget,
        proposed-timeline: proposed-timeline,
        delivery-date: delivery-date,
        terms: none,
        portfolio-references: (list),
        status: "submitted",
        submitted-date: current-time,
        cover-letter: none,
        questions-answers: none
      }
    )
    
    ;; Update job proposal count
    (map-set job-postings
      {job-id: job-id}
      (merge job {
        proposals-count: (+ (get proposals-count job) u1)
      })
    )
    
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

;; Accept proposal and create work contract
(define-public (accept-proposal (proposal-id uint) (escrow-amount uint))
  (let
    (
      (proposal (unwrap! (map-get? job-proposals {proposal-id: proposal-id}) err-not-found))
      (job (unwrap! (map-get? job-postings {job-id: (get job-id proposal)}) err-not-found))
      (contract-id (var-get next-contract-id))
      (current-time u1640995200)
    )
    ;; Verify client owns the job and proposal is valid
    (asserts! (is-eq tx-sender (get client job)) err-unauthorized)
    (asserts! (is-eq (get status proposal) "submitted") err-invalid-status)
    (asserts! (>= escrow-amount (get proposed-budget proposal)) err-insufficient-funds)
    
    ;; Update proposal status
    (map-set job-proposals
      {proposal-id: proposal-id}
      (merge proposal {status: "accepted"})
    )
    
    ;; Update job status
    (map-set job-postings
      {job-id: (get job-id proposal)}
      (merge job {
        status: "in-progress",
        selected-provider: (some (get provider-id proposal)),
        escrow-amount: escrow-amount,
        start-date: (some current-time)
      })
    )
    
    ;; Create work contract
    (map-set work-contracts
      {contract-id: contract-id}
      {
        job-id: (get job-id proposal),
        client: (get client job),
        provider-id: (get provider-id proposal),
        provider-principal: (get provider-principal proposal),
        agreed-budget: (get proposed-budget proposal),
        agreed-timeline: (get proposed-timeline proposal),
        start-date: current-time,
        completion-deadline: (get delivery-date proposal),
        contract-status: "active",
        escrow-locked: true,
        escrow-amount: escrow-amount,
        milestones: (list),
        completed-milestones: u0,
        total-milestones: u1,
        payment-released: u0,
        created-date: current-time,
        completion-date: none
      }
    )
    
    ;; Setup payment escrow
    (unwrap-panic (setup-payment-escrow contract-id escrow-amount))
    
    (var-set next-contract-id (+ contract-id u1))
    (ok contract-id)
  )
)

;; Submit work progress update
(define-public (submit-work-progress
    (contract-id uint)
    (update-type (string-ascii 20))
    (title (string-ascii 200))
    (description (string-ascii 500))
    (percentage-complete uint)
    (hours-worked uint))
  (let
    (
      (contract (unwrap! (map-get? work-contracts {contract-id: contract-id}) err-not-found))
      (update-id (var-get next-update-id))
      (current-time u1640995200)
    )
    ;; Only the assigned provider can submit updates
    (asserts! (is-eq tx-sender (get provider-principal contract)) err-unauthorized)
    (asserts! (is-eq (get contract-status contract) "active") err-invalid-status)
    (asserts! (<= percentage-complete u100) err-invalid-input)
    
    ;; Create progress update
    (map-set work-progress
      {contract-id: contract-id, update-id: update-id}
      {
        update-type: update-type,
        title: title,
        description: description,
        milestone-completed: none,
        percentage-complete: percentage-complete,
        hours-worked: hours-worked,
        submitted-by: tx-sender,
        submission-date: current-time,
        attachments: none,
        client-approved: false,
        client-feedback: none
      }
    )
    
    (var-set next-update-id (+ update-id u1))
    (ok update-id)
  )
)

;; Complete work and request payment
(define-public (complete-work (contract-id uint) (completion-description (string-ascii 500)))
  (let
    (
      (contract (unwrap! (map-get? work-contracts {contract-id: contract-id}) err-not-found))
      (current-time u1640995200)
    )
    (asserts! (is-eq tx-sender (get provider-principal contract)) err-unauthorized)
    (asserts! (is-eq (get contract-status contract) "active") err-invalid-status)
    
    ;; Mark contract as completed
    (map-set work-contracts
      {contract-id: contract-id}
      (merge contract {
        contract-status: "completed",
        completion-date: (some current-time)
      })
    )
    
    ;; Update job status
    (let
      (
        (job (unwrap! (map-get? job-postings {job-id: (get job-id contract)}) err-not-found))
      )
      (map-set job-postings
        {job-id: (get job-id contract)}
        (merge job {status: "completed"})
      )
    )
    
    ;; Schedule escrow release
    (unwrap-panic (schedule-escrow-release contract-id))
    
    (ok true)
  )
)

;; Release escrowed payment
(define-public (release-payment (contract-id uint) (release-amount uint))
  (let
    (
      (contract (unwrap! (map-get? work-contracts {contract-id: contract-id}) err-not-found))
      (escrow (unwrap! (map-get? payment-escrows {contract-id: contract-id}) err-not-found))
    )
    ;; Only client can release payment or automatic release after delay
    (asserts! (is-eq tx-sender (get client contract)) err-unauthorized)
    (asserts! (<= release-amount (get amount-locked escrow)) err-insufficient-funds)
    
    ;; Update escrow balances
    (unwrap-panic (process-payment-release contract-id release-amount))
    
    (ok release-amount)
  )
)

;; Private Helper Functions

(define-private (setup-payment-escrow (contract-id uint) (escrow-amount uint))
  (let
    (
      (platform-fee (/ (* escrow-amount platform-fee-rate) u1000000))
      (locked-amount (- escrow-amount platform-fee))
    )
    ;; Create escrow record
    (map-set payment-escrows
      {contract-id: contract-id}
      {
        total-amount: escrow-amount,
        amount-locked: locked-amount,
        amount-released: u0,
        platform-fee: platform-fee,
        client-deposit: escrow-amount,
        release-schedule: (list locked-amount),
        automatic-release: true,
        release-delay: escrow-release-delay,
        last-activity: u1640995200,
        dispute-raised: false
      }
    )
    (ok true)
  )
)

(define-private (schedule-escrow-release (contract-id uint))
  (let
    (
      (escrow (unwrap! (map-get? payment-escrows {contract-id: contract-id}) (err u999)))
      (current-time u1640995200)
    )
    ;; Update last activity for automatic release timer
    (map-set payment-escrows
      {contract-id: contract-id}
      (merge escrow {
        last-activity: current-time
      })
    )
    (ok true)
  )
)

(define-private (process-payment-release (contract-id uint) (release-amount uint))
  (let
    (
      (escrow (unwrap! (map-get? payment-escrows {contract-id: contract-id}) (err u999)))
      (new-locked (- (get amount-locked escrow) release-amount))
      (new-released (+ (get amount-released escrow) release-amount))
    )
    ;; Update escrow balances
    (map-set payment-escrows
      {contract-id: contract-id}
      (merge escrow {
        amount-locked: new-locked,
        amount-released: new-released
      })
    )
    
    ;; Update total value transacted
    (var-set total-value-transacted (+ (var-get total-value-transacted) release-amount))
    
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-job (job-id uint))
  (map-get? job-postings {job-id: job-id})
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? job-proposals {proposal-id: proposal-id})
)

(define-read-only (get-work-contract (contract-id uint))
  (map-get? work-contracts {contract-id: contract-id})
)

(define-read-only (get-work-progress (contract-id uint) (update-id uint))
  (map-get? work-progress {contract-id: contract-id, update-id: update-id})
)

(define-read-only (get-payment-escrow (contract-id uint))
  (map-get? payment-escrows {contract-id: contract-id})
)

(define-read-only (get-marketplace-stats)
  {
    total-jobs: (var-get total-jobs-posted),
    active-jobs: (- (var-get next-job-id) u1),
    total-proposals: (- (var-get next-proposal-id) u1),
    active-contracts: (- (var-get next-contract-id) u1),
    total-value: (var-get total-value-transacted),
    platform-fee-rate: platform-fee-rate
  }
)

