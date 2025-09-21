;; Skills Marketplace Platform - Provider Registration Contract
;; Register service providers with verified skills and qualifications

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u700))
(define-constant err-not-found (err u701))
(define-constant err-already-exists (err u702))
(define-constant err-unauthorized (err u703))
(define-constant err-invalid-input (err u704))
(define-constant err-insufficient-reputation (err u705))
(define-constant err-skill-not-verified (err u706))
(define-constant err-profile-inactive (err u707))
(define-constant err-invalid-availability (err u708))

;; Platform parameters
(define-constant min-reputation-score u300) ;; 3.0 out of 5.0
(define-constant verification-fee u5000000) ;; 5 STX
(define-constant max-skills-per-provider u10)
(define-constant max-portfolio-items u20)
(define-constant reputation-scale u100) ;; Scale for reputation (0-500)

;; Data Variables
(define-data-var next-provider-id uint u1)
(define-data-var next-skill-id uint u1)
(define-data-var next-portfolio-id uint u1)
(define-data-var next-review-id uint u1)
(define-data-var total-providers uint u0)
(define-data-var platform-fee-rate uint u25000) ;; 2.5% platform fee

;; Service Provider Profiles
(define-map service-providers
  { provider-id: uint }
  {
    principal: principal,
    display-name: (string-ascii 100),
    professional-title: (string-ascii 100),
    bio: (string-ascii 500),
    location: (string-ascii 100),
    contact-info: (string-ascii 150),
    hourly-rate: uint,
    currency-preference: (string-ascii 10), ;; "STX", "USD", "LOCAL"
    registration-date: uint,
    last-active: uint,
    profile-status: (string-ascii 20), ;; "active", "inactive", "suspended", "pending"
    verification-status: bool,
    verification-date: (optional uint),
    total-jobs-completed: uint,
    total-earnings: uint,
    average-rating: uint, ;; Scale 0-500 (0.0-5.0)
    total-reviews: uint,
    response-time: uint, ;; Average response time in hours
    completion-rate: uint ;; Percentage * 100
  }
)

;; Principal to Provider ID mapping
(define-map provider-principals
  { principal: principal }
  { provider-id: uint }
)

;; Skills and Expertise
(define-map provider-skills
  { provider-id: uint, skill-id: uint }
  {
    skill-name: (string-ascii 100),
    skill-category: (string-ascii 50), ;; "technical", "creative", "manual", "professional"
    proficiency-level: (string-ascii 20), ;; "beginner", "intermediate", "advanced", "expert"
    years-experience: uint,
    verified: bool,
    verification-method: (optional (string-ascii 100)),
    verified-by: (optional principal),
    verification-date: (optional uint),
    rate-modifier: uint ;; Percentage modifier for base rate
  }
)

;; Portfolio and Work Examples
(define-map portfolio-items
  { provider-id: uint, portfolio-id: uint }
  {
    title: (string-ascii 200),
    description: (string-ascii 500),
    category: (string-ascii 50),
    completion-date: uint,
    project-value: (optional uint),
    client-reference: (optional principal),
    image-url: (optional (string-ascii 200)),
    document-url: (optional (string-ascii 200)),
    featured: bool,
    visibility: (string-ascii 20) ;; "public", "private", "clients-only"
  }
)

;; Availability and Scheduling
(define-map provider-availability
  { provider-id: uint, day-of-week: uint } ;; 0=Sunday, 6=Saturday
  {
    available: bool,
    start-hour: uint, ;; 24-hour format
    end-hour: uint,
    timezone: (string-ascii 50),
    break-start: (optional uint),
    break-end: (optional uint),
    max-bookings: uint
  }
)

;; Professional Reviews and Ratings
(define-map provider-reviews
  { provider-id: uint, review-id: uint }
  {
    reviewer: principal,
    job-id: (optional uint),
    rating: uint, ;; 1-5 scale
    review-title: (optional (string-ascii 100)),
    review-text: (optional (string-ascii 1000)),
    review-date: uint,
    review-type: (string-ascii 20), ;; "job-completion", "general", "skill-verification"
    helpful-votes: uint,
    response-from-provider: (optional (string-ascii 500)),
    verified-purchase: bool
  }
)

;; Certifications and Credentials
(define-map provider-certifications
  { provider-id: uint, cert-id: uint }
  {
    certification-name: (string-ascii 200),
    issuing-authority: (string-ascii 150),
    certification-date: uint,
    expiry-date: (optional uint),
    credential-id: (string-ascii 100),
    verification-url: (optional (string-ascii 200)),
    verified: bool,
    skill-category: (string-ascii 50)
  }
)

;; Service Packages and Offerings
(define-map service-packages
  { provider-id: uint, package-id: uint }
  {
    package-name: (string-ascii 100),
    description: (string-ascii 500),
    service-type: (string-ascii 50),
    duration-hours: uint,
    fixed-price: (optional uint),
    hourly-rate: (optional uint),
    includes: (string-ascii 300),
    requirements: (optional (string-ascii 200)),
    active: bool,
    popularity-score: uint
  }
)

;; Provider Statistics
(define-map provider-stats
  { provider-id: uint, period: uint } ;; Monthly stats
  {
    jobs-completed: uint,
    earnings: uint,
    client-retention: uint,
    response-time-avg: uint,
    rating-trend: int, ;; Positive/negative trend
    profile-views: uint,
    inquiries-received: uint,
    conversion-rate: uint
  }
)

;; Data variables for IDs
(define-data-var next-cert-id uint u1)
(define-data-var next-package-id uint u1)

;; Public Functions

;; Register as service provider
(define-public (register-provider
    (display-name (string-ascii 100))
    (professional-title (string-ascii 100))
    (bio (string-ascii 500))
    (location (string-ascii 100))
    (contact-info (string-ascii 150))
    (hourly-rate uint)
    (currency-preference (string-ascii 10)))
  (let
    (
      (provider-id (var-get next-provider-id))
      (current-time u1640995200)
    )
    (asserts! (is-none (map-get? provider-principals {principal: tx-sender})) err-already-exists)
    (asserts! (> hourly-rate u0) err-invalid-input)
    (asserts! (or (is-eq currency-preference "STX")
                  (or (is-eq currency-preference "USD")
                      (is-eq currency-preference "LOCAL"))) err-invalid-input)
    
    ;; Create provider profile
    (map-set service-providers
      {provider-id: provider-id}
      {
        principal: tx-sender,
        display-name: display-name,
        professional-title: professional-title,
        bio: bio,
        location: location,
        contact-info: contact-info,
        hourly-rate: hourly-rate,
        currency-preference: currency-preference,
        registration-date: current-time,
        last-active: current-time,
        profile-status: "pending",
        verification-status: false,
        verification-date: none,
        total-jobs-completed: u0,
        total-earnings: u0,
        average-rating: u400, ;; Start with 4.0/5.0
        total-reviews: u0,
        response-time: u24, ;; 24 hours default
        completion-rate: u10000 ;; 100%
      }
    )
    
    ;; Map principal to provider ID
    (map-set provider-principals
      {principal: tx-sender}
      {provider-id: provider-id}
    )
    
    ;; Update counters
    (var-set next-provider-id (+ provider-id u1))
    (var-set total-providers (+ (var-get total-providers) u1))
    
    (ok provider-id)
  )
)

;; Add skill to provider profile
(define-public (add-skill
    (skill-name (string-ascii 100))
    (skill-category (string-ascii 50))
    (proficiency-level (string-ascii 20))
    (years-experience uint))
  (let
    (
      (provider-ref (unwrap! (map-get? provider-principals {principal: tx-sender}) err-not-found))
      (provider-id (get provider-id provider-ref))
      (skill-id (var-get next-skill-id))
      (provider (unwrap! (map-get? service-providers {provider-id: provider-id}) err-not-found))
    )
    (asserts! (is-eq (get profile-status provider) "active") err-profile-inactive)
    (asserts! (or (is-eq proficiency-level "beginner")
                  (or (is-eq proficiency-level "intermediate")
                      (or (is-eq proficiency-level "advanced")
                          (is-eq proficiency-level "expert")))) err-invalid-input)
    
    ;; Add skill
    (map-set provider-skills
      {provider-id: provider-id, skill-id: skill-id}
      {
        skill-name: skill-name,
        skill-category: skill-category,
        proficiency-level: proficiency-level,
        years-experience: years-experience,
        verified: false,
        verification-method: none,
        verified-by: none,
        verification-date: none,
        rate-modifier: u100 ;; 100% of base rate
      }
    )
    
    (var-set next-skill-id (+ skill-id u1))
    (ok skill-id)
  )
)

;; Add portfolio item
(define-public (add-portfolio-item
    (title (string-ascii 200))
    (description (string-ascii 500))
    (category (string-ascii 50))
    (completion-date uint)
    (project-value (optional uint))
    (image-url (optional (string-ascii 200))))
  (let
    (
      (provider-ref (unwrap! (map-get? provider-principals {principal: tx-sender}) err-not-found))
      (provider-id (get provider-id provider-ref))
      (portfolio-id (var-get next-portfolio-id))
      (provider (unwrap! (map-get? service-providers {provider-id: provider-id}) err-not-found))
    )
    (asserts! (is-eq (get profile-status provider) "active") err-profile-inactive)
    
    ;; Add portfolio item
    (map-set portfolio-items
      {provider-id: provider-id, portfolio-id: portfolio-id}
      {
        title: title,
        description: description,
        category: category,
        completion-date: completion-date,
        project-value: project-value,
        client-reference: none,
        image-url: image-url,
        document-url: none,
        featured: false,
        visibility: "public"
      }
    )
    
    (var-set next-portfolio-id (+ portfolio-id u1))
    (ok portfolio-id)
  )
)

;; Set availability schedule
(define-public (set-availability
    (day-of-week uint)
    (available bool)
    (start-hour uint)
    (end-hour uint)
    (timezone (string-ascii 50)))
  (let
    (
      (provider-ref (unwrap! (map-get? provider-principals {principal: tx-sender}) err-not-found))
      (provider-id (get provider-id provider-ref))
    )
    (asserts! (<= day-of-week u6) err-invalid-input)
    (asserts! (and (<= start-hour u23) (<= end-hour u23)) err-invalid-input)
    (asserts! (< start-hour end-hour) err-invalid-availability)
    
    ;; Set availability
    (map-set provider-availability
      {provider-id: provider-id, day-of-week: day-of-week}
      {
        available: available,
        start-hour: start-hour,
        end-hour: end-hour,
        timezone: timezone,
        break-start: none,
        break-end: none,
        max-bookings: u5
      }
    )
    
    (ok true)
  )
)

;; Submit review for provider
(define-public (submit-provider-review
    (provider-id uint)
    (rating uint)
    (review-title (optional (string-ascii 100)))
    (review-text (optional (string-ascii 1000)))
    (job-id (optional uint)))
  (let
    (
      (review-id (var-get next-review-id))
      (current-time u1640995200)
      (provider (unwrap! (map-get? service-providers {provider-id: provider-id}) err-not-found))
    )
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-input)
    (asserts! (not (is-eq tx-sender (get principal provider))) err-invalid-input)
    
    ;; Submit review
    (map-set provider-reviews
      {provider-id: provider-id, review-id: review-id}
      {
        reviewer: tx-sender,
        job-id: job-id,
        rating: rating,
        review-title: review-title,
        review-text: review-text,
        review-date: current-time,
        review-type: (if (is-some job-id) "job-completion" "general"),
        helpful-votes: u0,
        response-from-provider: none,
        verified-purchase: (is-some job-id)
      }
    )
    
    ;; Update provider rating
    (unwrap-panic (update-provider-rating provider-id rating))
    
    (var-set next-review-id (+ review-id u1))
    (ok review-id)
  )
)

;; Verify provider skill
(define-public (verify-skill
    (provider-id uint)
    (skill-id uint)
    (verification-method (string-ascii 100)))
  (let
    (
      (skill (unwrap! (map-get? provider-skills {provider-id: provider-id, skill-id: skill-id}) err-not-found))
      (current-time u1640995200)
    )
    ;; Only contract owner or authorized verifiers can verify skills
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    
    ;; Update skill verification
    (map-set provider-skills
      {provider-id: provider-id, skill-id: skill-id}
      (merge skill {
        verified: true,
        verification-method: (some verification-method),
        verified-by: (some tx-sender),
        verification-date: (some current-time)
      })
    )
    
    (ok true)
  )
)

;; Update profile status
(define-public (update-profile-status (provider-id uint) (new-status (string-ascii 20)))
  (let
    (
      (provider (unwrap! (map-get? service-providers {provider-id: provider-id}) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (asserts! (or (is-eq new-status "active")
                  (or (is-eq new-status "inactive")
                      (or (is-eq new-status "suspended")
                          (is-eq new-status "pending")))) err-invalid-input)
    
    ;; Update status
    (map-set service-providers
      {provider-id: provider-id}
      (merge provider {profile-status: new-status})
    )
    
    (ok true)
  )
)

;; Private Helper Functions

(define-private (update-provider-rating (provider-id uint) (new-rating uint))
  (let
    (
      (provider (unwrap! (map-get? service-providers {provider-id: provider-id}) (err u999)))
      (current-avg (get average-rating provider))
      (total-reviews (get total-reviews provider))
      (new-total-reviews (+ total-reviews u1))
      ;; Calculate new average rating
      (weighted-sum (+ (* current-avg total-reviews) (* new-rating u100)))
      (new-average (/ weighted-sum new-total-reviews))
    )
    ;; Update provider with new rating stats
    (map-set service-providers
      {provider-id: provider-id}
      (merge provider {
        average-rating: new-average,
        total-reviews: new-total-reviews
      })
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-provider (provider-id uint))
  (map-get? service-providers {provider-id: provider-id})
)

(define-read-only (get-provider-by-principal (user-principal principal))
  (match (map-get? provider-principals {principal: user-principal})
    provider-ref (map-get? service-providers {provider-id: (get provider-id provider-ref)})
    none
  )
)

(define-read-only (get-provider-skill (provider-id uint) (skill-id uint))
  (map-get? provider-skills {provider-id: provider-id, skill-id: skill-id})
)

(define-read-only (get-portfolio-item (provider-id uint) (portfolio-id uint))
  (map-get? portfolio-items {provider-id: provider-id, portfolio-id: portfolio-id})
)

(define-read-only (get-provider-availability (provider-id uint) (day-of-week uint))
  (map-get? provider-availability {provider-id: provider-id, day-of-week: day-of-week})
)

(define-read-only (get-provider-review (provider-id uint) (review-id uint))
  (map-get? provider-reviews {provider-id: provider-id, review-id: review-id})
)

(define-read-only (get-platform-stats)
  {
    total-providers: (var-get total-providers),
    next-provider-id: (- (var-get next-provider-id) u1),
    total-skills: (- (var-get next-skill-id) u1),
    total-portfolio-items: (- (var-get next-portfolio-id) u1),
    platform-fee-rate: (var-get platform-fee-rate)
  }
)

