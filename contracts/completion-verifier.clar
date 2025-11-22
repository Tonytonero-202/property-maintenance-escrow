;; title: completion-verifier
;; version: 1.0.0
;; summary: Independent verification system for work completion
;; description: Confirms work completion before releasing funds to service providers

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-VERIFICATION-NOT-FOUND (err u201))
(define-constant ERR-INVALID-STATUS (err u202))
(define-constant ERR-ALREADY-VERIFIED (err u203))
(define-constant ERR-INVALID-SCORE (err u204))
(define-constant ERR-VERIFIER-NOT-ASSIGNED (err u205))
(define-constant ERR-EVIDENCE-REQUIRED (err u206))
(define-constant ERR-CHECKLIST-INCOMPLETE (err u207))

;; Verification status constants
(define-constant STATUS-PENDING u1)
(define-constant STATUS-IN-REVIEW u2)
(define-constant STATUS-APPROVED u3)
(define-constant STATUS-REJECTED u4)
(define-constant STATUS-DISPUTED u5)

;; Quality score thresholds
(define-constant MIN-PASSING-SCORE u70)
(define-constant MAX-QUALITY-SCORE u100)

;; Data Variables
(define-data-var verification-nonce uint u0)
(define-data-var verification-fee uint u50000000) ;; 50 STX fee for verifiers
(define-data-var total-verifications uint u0)

;; Data Maps
(define-map verifications
  uint
  {
    job-id: uint,
    verifier: principal,
    contractor: principal,
    owner: principal,
    status: uint,
    quality-score: (optional uint),
    created-at: uint,
    reviewed-at: (optional uint),
    evidence-hash: (optional (string-ascii 64)),
    notes: (optional (string-ascii 512))
  }
)

(define-map verification-checklist
  uint
  {
    work-completed: bool,
    quality-acceptable: bool,
    safety-compliant: bool,
    cleanup-done: bool,
    documentation-provided: bool
  }
)

(define-map verifier-reputation
  principal
  {
    total-verifications: uint,
    approved-count: uint,
    rejected-count: uint,
    disputed-count: uint,
    average-response-time: uint,
    total-earned: uint
  }
)

(define-map contractor-rating
  principal
  {
    total-jobs: uint,
    total-score: uint,
    average-score: uint,
    approved-jobs: uint,
    rejected-jobs: uint
  }
)

(define-map verification-evidence
  uint
  {
    photo-count: uint,
    photo-hashes: (list 10 (string-ascii 64)),
    document-hash: (optional (string-ascii 64)),
    video-hash: (optional (string-ascii 64))
  }
)

;; Private Functions
(define-private (calculate-average-score (total uint) (count uint))
  (if (> count u0)
    (/ total count)
    u0
  )
)

(define-private (update-verifier-reputation (verifier principal) (approved bool) (response-time uint))
  (let
    (
      (current-rep (default-to
        {total-verifications: u0, approved-count: u0, rejected-count: u0, disputed-count: u0, average-response-time: u0, total-earned: u0}
        (map-get? verifier-reputation verifier)
      ))
      (new-total (+ (get total-verifications current-rep) u1))
    )
    (map-set verifier-reputation verifier {
      total-verifications: new-total,
      approved-count: (if approved (+ (get approved-count current-rep) u1) (get approved-count current-rep)),
      rejected-count: (if approved (get rejected-count current-rep) (+ (get rejected-count current-rep) u1)),
      disputed-count: (get disputed-count current-rep),
      average-response-time: (/ (+ (* (get average-response-time current-rep) (get total-verifications current-rep)) response-time) new-total),
      total-earned: (+ (get total-earned current-rep) (var-get verification-fee))
    })
  )
)

(define-private (update-contractor-rating (contractor principal) (score uint) (approved bool))
  (let
    (
      (current-rating (default-to
        {total-jobs: u0, total-score: u0, average-score: u0, approved-jobs: u0, rejected-jobs: u0}
        (map-get? contractor-rating contractor)
      ))
      (new-total (+ (get total-jobs current-rating) u1))
      (new-score-total (+ (get total-score current-rating) score))
    )
    (map-set contractor-rating contractor {
      total-jobs: new-total,
      total-score: new-score-total,
      average-score: (calculate-average-score new-score-total new-total),
      approved-jobs: (if approved (+ (get approved-jobs current-rating) u1) (get approved-jobs current-rating)),
      rejected-jobs: (if approved (get rejected-jobs current-rating) (+ (get rejected-jobs current-rating) u1))
    })
  )
)

(define-private (checklist-complete (verification-id uint))
  (match (map-get? verification-checklist verification-id)
    checklist (and
      (get work-completed checklist)
      (get quality-acceptable checklist)
      (get safety-compliant checklist)
      (get cleanup-done checklist)
      (get documentation-provided checklist)
    )
    false
  )
)

;; Public Functions
(define-public (create-verification (job-id uint) (contractor principal) (owner principal))
  (let
    (
      (verification-id (+ (var-get verification-nonce) u1))
    )
    (map-set verifications verification-id {
      job-id: job-id,
      verifier: tx-sender,
      contractor: contractor,
      owner: owner,
      status: STATUS-PENDING,
      quality-score: none,
      created-at: stacks-block-height,
      reviewed-at: none,
      evidence-hash: none,
      notes: none
    })
    
    (map-set verification-checklist verification-id {
      work-completed: false,
      quality-acceptable: false,
      safety-compliant: false,
      cleanup-done: false,
      documentation-provided: false
    })
    
    (var-set verification-nonce verification-id)
    (ok verification-id)
  )
)

(define-public (start-review (verification-id uint))
  (let
    (
      (verification (unwrap! (map-get? verifications verification-id) ERR-VERIFICATION-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get verifier verification)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status verification) STATUS-PENDING) ERR-INVALID-STATUS)
    
    (map-set verifications verification-id (merge verification {
      status: STATUS-IN-REVIEW
    }))
    
    (ok true)
  )
)

(define-public (update-checklist-item (verification-id uint) (item (string-ascii 32)) (value bool))
  (let
    (
      (verification (unwrap! (map-get? verifications verification-id) ERR-VERIFICATION-NOT-FOUND))
      (checklist (unwrap! (map-get? verification-checklist verification-id) ERR-VERIFICATION-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get verifier verification)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status verification) STATUS-IN-REVIEW) ERR-INVALID-STATUS)
    
    (map-set verification-checklist verification-id
      (if (is-eq item "work-completed")
        (merge checklist {work-completed: value})
        (if (is-eq item "quality-acceptable")
          (merge checklist {quality-acceptable: value})
          (if (is-eq item "safety-compliant")
            (merge checklist {safety-compliant: value})
            (if (is-eq item "cleanup-done")
              (merge checklist {cleanup-done: value})
              (merge checklist {documentation-provided: value})
            )
          )
        )
      )
    )
    
    (ok true)
  )
)

(define-public (submit-evidence (verification-id uint) (evidence-hash (string-ascii 64)) (photo-hashes (list 10 (string-ascii 64))))
  (let
    (
      (verification (unwrap! (map-get? verifications verification-id) ERR-VERIFICATION-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get contractor verification)) ERR-NOT-AUTHORIZED)
    
    (map-set verification-evidence verification-id {
      photo-count: (len photo-hashes),
      photo-hashes: photo-hashes,
      document-hash: (some evidence-hash),
      video-hash: none
    })
    
    (map-set verifications verification-id (merge verification {
      evidence-hash: (some evidence-hash)
    }))
    
    (ok true)
  )
)

(define-public (approve-verification (verification-id uint) (quality-score uint) (notes (string-ascii 512)))
  (let
    (
      (verification (unwrap! (map-get? verifications verification-id) ERR-VERIFICATION-NOT-FOUND))
      (response-time (- stacks-block-height (get created-at verification)))
    )
    (asserts! (is-eq tx-sender (get verifier verification)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status verification) STATUS-IN-REVIEW) ERR-INVALID-STATUS)
    (asserts! (and (>= quality-score MIN-PASSING-SCORE) (<= quality-score MAX-QUALITY-SCORE)) ERR-INVALID-SCORE)
    (asserts! (checklist-complete verification-id) ERR-CHECKLIST-INCOMPLETE)
    
    (map-set verifications verification-id (merge verification {
      status: STATUS-APPROVED,
      quality-score: (some quality-score),
      reviewed-at: (some stacks-block-height),
      notes: (some notes)
    }))
    
    (update-verifier-reputation tx-sender true response-time)
    (update-contractor-rating (get contractor verification) quality-score true)
    (var-set total-verifications (+ (var-get total-verifications) u1))
    
    (ok true)
  )
)

(define-public (reject-verification (verification-id uint) (quality-score uint) (notes (string-ascii 512)))
  (let
    (
      (verification (unwrap! (map-get? verifications verification-id) ERR-VERIFICATION-NOT-FOUND))
      (response-time (- stacks-block-height (get created-at verification)))
    )
    (asserts! (is-eq tx-sender (get verifier verification)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status verification) STATUS-IN-REVIEW) ERR-INVALID-STATUS)
    (asserts! (<= quality-score MAX-QUALITY-SCORE) ERR-INVALID-SCORE)
    
    (map-set verifications verification-id (merge verification {
      status: STATUS-REJECTED,
      quality-score: (some quality-score),
      reviewed-at: (some stacks-block-height),
      notes: (some notes)
    }))
    
    (update-verifier-reputation tx-sender false response-time)
    (update-contractor-rating (get contractor verification) quality-score false)
    (var-set total-verifications (+ (var-get total-verifications) u1))
    
    (ok true)
  )
)

(define-public (dispute-verification (verification-id uint) (reason (string-ascii 256)))
  (let
    (
      (verification (unwrap! (map-get? verifications verification-id) ERR-VERIFICATION-NOT-FOUND))
    )
    (asserts! (or (is-eq tx-sender (get contractor verification)) (is-eq tx-sender (get owner verification))) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq (get status verification) STATUS-APPROVED) (is-eq (get status verification) STATUS-REJECTED)) ERR-INVALID-STATUS)
    
    (map-set verifications verification-id (merge verification {
      status: STATUS-DISPUTED
    }))
    
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-verification (verification-id uint))
  (ok (map-get? verifications verification-id))
)

(define-read-only (get-checklist (verification-id uint))
  (ok (map-get? verification-checklist verification-id))
)

(define-read-only (get-evidence (verification-id uint))
  (ok (map-get? verification-evidence verification-id))
)

(define-read-only (get-verifier-reputation (verifier principal))
  (ok (map-get? verifier-reputation verifier))
)

(define-read-only (get-contractor-rating (contractor principal))
  (ok (map-get? contractor-rating contractor))
)

(define-read-only (get-verification-fee)
  (ok (var-get verification-fee))
)

(define-read-only (get-total-verifications)
  (ok (var-get total-verifications))
)

(define-read-only (is-checklist-complete (verification-id uint))
  (ok (checklist-complete verification-id))
)

