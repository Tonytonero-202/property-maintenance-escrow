;; title: maintenance-escrow
;; version: 1.0.0
;; summary: Secure escrow system for property maintenance payments
;; description: Holds funds for contractor work until tasks are verified and approved

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-JOB-NOT-FOUND (err u101))
(define-constant ERR-INVALID-STATUS (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-JOB-EXPIRED (err u104))
(define-constant ERR-ALREADY-EXISTS (err u105))
(define-constant ERR-INVALID-AMOUNT (err u106))
(define-constant ERR-TRANSFER-FAILED (err u107))

;; Job status constants
(define-constant STATUS-CREATED u1)
(define-constant STATUS-ACCEPTED u2)
(define-constant STATUS-IN-PROGRESS u3)
(define-constant STATUS-COMPLETED u4)
(define-constant STATUS-VERIFIED u5)
(define-constant STATUS-PAID u6)
(define-constant STATUS-CANCELLED u7)
(define-constant STATUS-DISPUTED u8)

;; Data Variables
(define-data-var job-nonce uint u0)
(define-data-var platform-fee-percentage uint u2) ;; 2% platform fee
(define-data-var total-escrowed uint u0)

;; Data Maps
(define-map jobs
  uint
  {
    owner: principal,
    contractor: (optional principal),
    verifier: (optional principal),
    amount: uint,
    description: (string-ascii 256),
    status: uint,
    created-at: uint,
    deadline: uint,
    completed-at: (optional uint),
    verified-at: (optional uint)
  }
)

(define-map job-funds
  uint
  {
    escrow-balance: uint,
    contractor-paid: uint,
    platform-fee: uint
  }
)

(define-map user-stats
  principal
  {
    jobs-created: uint,
    jobs-completed: uint,
    total-earned: uint,
    total-spent: uint
  }
)

;; Private Functions
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u100)
)

(define-private (update-user-stats (user principal) (jobs-delta uint) (completed-delta uint) (earned-delta uint) (spent-delta uint))
  (let
    (
      (current-stats (default-to 
        {jobs-created: u0, jobs-completed: u0, total-earned: u0, total-spent: u0}
        (map-get? user-stats user)
      ))
    )
    (map-set user-stats user {
      jobs-created: (+ (get jobs-created current-stats) jobs-delta),
      jobs-completed: (+ (get jobs-completed current-stats) completed-delta),
      total-earned: (+ (get total-earned current-stats) earned-delta),
      total-spent: (+ (get total-spent current-stats) spent-delta)
    })
  )
)

;; Public Functions
(define-public (create-job (amount uint) (description (string-ascii 256)) (deadline uint))
  (let
    (
      (job-id (+ (var-get job-nonce) u1))
      (platform-fee (calculate-platform-fee amount))
      (total-required (+ amount platform-fee))
    )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> deadline stacks-block-height) ERR-INVALID-STATUS)
    
    (try! (stx-transfer? total-required tx-sender (as-contract tx-sender)))
    
    (map-set jobs job-id {
      owner: tx-sender,
      contractor: none,
      verifier: none,
      amount: amount,
      description: description,
      status: STATUS-CREATED,
      created-at: stacks-block-height,
      deadline: deadline,
      completed-at: none,
      verified-at: none
    })
    
    (map-set job-funds job-id {
      escrow-balance: total-required,
      contractor-paid: u0,
      platform-fee: platform-fee
    })
    
    (var-set job-nonce job-id)
    (var-set total-escrowed (+ (var-get total-escrowed) total-required))
    (update-user-stats tx-sender u1 u0 u0 total-required)
    
    (ok job-id)
  )
)

(define-public (accept-job (job-id uint))
  (let
    (
      (job (unwrap! (map-get? jobs job-id) ERR-JOB-NOT-FOUND))
    )
    (asserts! (is-eq (get status job) STATUS-CREATED) ERR-INVALID-STATUS)
    (asserts! (< stacks-block-height (get deadline job)) ERR-JOB-EXPIRED)
    
    (map-set jobs job-id (merge job {
      contractor: (some tx-sender),
      status: STATUS-ACCEPTED
    }))
    
    (ok true)
  )
)

(define-public (start-work (job-id uint))
  (let
    (
      (job (unwrap! (map-get? jobs job-id) ERR-JOB-NOT-FOUND))
    )
    (asserts! (is-eq (some tx-sender) (get contractor job)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status job) STATUS-ACCEPTED) ERR-INVALID-STATUS)
    
    (map-set jobs job-id (merge job {
      status: STATUS-IN-PROGRESS
    }))
    
    (ok true)
  )
)

(define-public (complete-work (job-id uint))
  (let
    (
      (job (unwrap! (map-get? jobs job-id) ERR-JOB-NOT-FOUND))
    )
    (asserts! (is-eq (some tx-sender) (get contractor job)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status job) STATUS-IN-PROGRESS) ERR-INVALID-STATUS)
    
    (map-set jobs job-id (merge job {
      status: STATUS-COMPLETED,
      completed-at: (some stacks-block-height)
    }))
    
    (ok true)
  )
)

(define-public (assign-verifier (job-id uint) (verifier principal))
  (let
    (
      (job (unwrap! (map-get? jobs job-id) ERR-JOB-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner job)) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq (get status job) STATUS-CREATED) (is-eq (get status job) STATUS-ACCEPTED)) ERR-INVALID-STATUS)
    
    (map-set jobs job-id (merge job {
      verifier: (some verifier)
    }))
    
    (ok true)
  )
)

(define-public (verify-completion (job-id uint))
  (let
    (
      (job (unwrap! (map-get? jobs job-id) ERR-JOB-NOT-FOUND))
    )
    (asserts! (is-eq (some tx-sender) (get verifier job)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status job) STATUS-COMPLETED) ERR-INVALID-STATUS)
    
    (map-set jobs job-id (merge job {
      status: STATUS-VERIFIED,
      verified-at: (some stacks-block-height)
    }))
    
    (ok true)
  )
)

(define-public (release-payment (job-id uint))
  (let
    (
      (job (unwrap! (map-get? jobs job-id) ERR-JOB-NOT-FOUND))
      (funds (unwrap! (map-get? job-funds job-id) ERR-JOB-NOT-FOUND))
      (contractor (unwrap! (get contractor job) ERR-NOT-AUTHORIZED))
      (payment-amount (get amount job))
    )
    (asserts! (is-eq tx-sender (get owner job)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status job) STATUS-VERIFIED) ERR-INVALID-STATUS)
    (asserts! (> (get escrow-balance funds) u0) ERR-INSUFFICIENT-FUNDS)
    
    (try! (as-contract (stx-transfer? payment-amount tx-sender contractor)))
    
    (map-set jobs job-id (merge job {
      status: STATUS-PAID
    }))
    
    (map-set job-funds job-id (merge funds {
      escrow-balance: (- (get escrow-balance funds) payment-amount),
      contractor-paid: payment-amount
    }))
    
    (var-set total-escrowed (- (var-get total-escrowed) payment-amount))
    (update-user-stats contractor u0 u1 payment-amount u0)
    
    (ok true)
  )
)

(define-public (cancel-job (job-id uint))
  (let
    (
      (job (unwrap! (map-get? jobs job-id) ERR-JOB-NOT-FOUND))
      (funds (unwrap! (map-get? job-funds job-id) ERR-JOB-NOT-FOUND))
      (refund-amount (get escrow-balance funds))
    )
    (asserts! (is-eq tx-sender (get owner job)) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq (get status job) STATUS-CREATED) (is-eq (get status job) STATUS-ACCEPTED)) ERR-INVALID-STATUS)
    
    (try! (as-contract (stx-transfer? refund-amount tx-sender (get owner job))))
    
    (map-set jobs job-id (merge job {
      status: STATUS-CANCELLED
    }))
    
    (map-set job-funds job-id (merge funds {
      escrow-balance: u0
    }))
    
    (var-set total-escrowed (- (var-get total-escrowed) refund-amount))
    
    (ok true)
  )
)

(define-public (dispute-job (job-id uint))
  (let
    (
      (job (unwrap! (map-get? jobs job-id) ERR-JOB-NOT-FOUND))
    )
    (asserts! (or (is-eq tx-sender (get owner job)) (is-eq (some tx-sender) (get contractor job))) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq (get status job) STATUS-IN-PROGRESS) (is-eq (get status job) STATUS-COMPLETED)) ERR-INVALID-STATUS)
    
    (map-set jobs job-id (merge job {
      status: STATUS-DISPUTED
    }))
    
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-job (job-id uint))
  (ok (map-get? jobs job-id))
)

(define-read-only (get-job-funds (job-id uint))
  (ok (map-get? job-funds job-id))
)

(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-stats user))
)

(define-read-only (get-total-escrowed)
  (ok (var-get total-escrowed))
)

(define-read-only (get-platform-fee-percentage)
  (ok (var-get platform-fee-percentage))
)

(define-read-only (get-job-count)
  (ok (var-get job-nonce))
)

