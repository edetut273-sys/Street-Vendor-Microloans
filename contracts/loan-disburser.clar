;; Street Vendor Microloans - Loan Disburser Contract
;; Issues microloans with dynamic interest rates based on group performance and repayment history

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INVALID-DURATION (err u102))
(define-constant ERR-LOAN-NOT-FOUND (err u103))
(define-constant ERR-LOAN-ALREADY-ACTIVE (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-PAYMENT-TOO-LOW (err u106))
(define-constant ERR-LOAN-NOT-ACTIVE (err u107))
(define-constant ERR-INVALID-STATUS (err u108))

;; Loan status constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-PAID u2)
(define-constant STATUS-DEFAULTED u3)

;; Interest rate parameters (basis points)
(define-constant BASE-INTEREST-RATE u500) ;; 5%
(define-constant MIN-INTEREST-RATE u300) ;; 3%
(define-constant MAX-INTEREST-RATE u1500) ;; 15%

;; Data Variables
(define-data-var loan-id-nonce uint u0)
(define-data-var total-disbursed uint u0)
(define-data-var total-repaid uint u0)
(define-data-var contract-balance uint u0)

;; Data Maps
(define-map loans
  { loan-id: uint }
  {
    borrower: principal,
    amount: uint,
    interest-rate: uint,
    duration-blocks: uint,
    disbursed-at: uint,
    due-at: uint,
    amount-repaid: uint,
    status: uint,
    group-id: uint
  }
)

(define-map borrower-history
  { borrower: principal }
  {
    total-borrowed: uint,
    total-repaid: uint,
    active-loans: uint,
    completed-loans: uint,
    defaulted-loans: uint,
    last-loan-id: uint
  }
)

(define-map group-performance
  { group-id: uint }
  {
    total-loans: uint,
    successful-loans: uint,
    total-defaults: uint,
    average-repayment-time: uint,
    performance-score: uint
  }
)

;; Read-only functions
(define-read-only (get-loan (loan-id uint))
  (map-get? loans { loan-id: loan-id })
)

(define-read-only (get-borrower-history (borrower principal))
  (map-get? borrower-history { borrower: borrower })
)

(define-read-only (get-group-performance (group-id uint))
  (map-get? group-performance { group-id: group-id })
)

(define-read-only (get-contract-stats)
  {
    total-disbursed: (var-get total-disbursed),
    total-repaid: (var-get total-repaid),
    contract-balance: (var-get contract-balance),
    next-loan-id: (var-get loan-id-nonce)
  }
)

(define-read-only (calculate-total-due (loan-id uint))
  (match (get-loan loan-id)
    loan-data
    (let
      (
        (principal (get amount loan-data))
        (interest-rate (get interest-rate loan-data))
        (interest-amount (/ (* principal interest-rate) u10000))
      )
      (ok (+ principal interest-amount))
    )
    ERR-LOAN-NOT-FOUND
  )
)

;; Private functions
(define-private (calculate-dynamic-interest-rate (borrower principal) (group-id uint) (amount uint))
  (let
    (
      (borrower-data (default-to 
        { total-borrowed: u0, total-repaid: u0, active-loans: u0, completed-loans: u0, defaulted-loans: u0, last-loan-id: u0 }
        (get-borrower-history borrower)
      ))
      (group-data (default-to
        { total-loans: u0, successful-loans: u0, total-defaults: u0, average-repayment-time: u0, performance-score: u100 }
        (get-group-performance group-id)
      ))
      (borrower-default-rate (if (> (get completed-loans borrower-data) u0)
        (/ (* (get defaulted-loans borrower-data) u100) (get completed-loans borrower-data))
        u0
      ))
      (group-success-rate (if (> (get total-loans group-data) u0)
        (/ (* (get successful-loans group-data) u100) (get total-loans group-data))
        u50
      ))
      (rate-adjustment (if (> group-success-rate u80)
        (- u0 u100)
        (if (< group-success-rate u50)
          u300
          u0
        )
      ))
      (final-rate (+ BASE-INTEREST-RATE rate-adjustment))
    )
    (if (< final-rate MIN-INTEREST-RATE)
      MIN-INTEREST-RATE
      (if (> final-rate MAX-INTEREST-RATE)
        MAX-INTEREST-RATE
        final-rate
      )
    )
  )
)

;; Public functions
(define-public (create-loan-application (amount uint) (duration-blocks uint) (group-id uint))
  (let
    (
      (borrower tx-sender)
      (new-loan-id (var-get loan-id-nonce))
      (interest-rate (calculate-dynamic-interest-rate borrower group-id amount))
      (due-at (+ burn-block-height duration-blocks))
    )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> duration-blocks u0) ERR-INVALID-DURATION)
    (asserts! (<= amount u1000000000) ERR-INVALID-AMOUNT)
    
    (map-set loans
      { loan-id: new-loan-id }
      {
        borrower: borrower,
        amount: amount,
        interest-rate: interest-rate,
        duration-blocks: duration-blocks,
        disbursed-at: u0,
        due-at: due-at,
        amount-repaid: u0,
        status: STATUS-PENDING,
        group-id: group-id
      }
    )
    
    (var-set loan-id-nonce (+ new-loan-id u1))
    (ok new-loan-id)
  )
)

(define-public (disburse-loan (loan-id uint))
  (let
    (
      (loan-data (unwrap! (get-loan loan-id) ERR-LOAN-NOT-FOUND))
      (borrower (get borrower loan-data))
      (amount (get amount loan-data))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status loan-data) STATUS-PENDING) ERR-INVALID-STATUS)
    (asserts! (>= (var-get contract-balance) amount) ERR-INSUFFICIENT-BALANCE)
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan-data {
        disbursed-at: burn-block-height,
        status: STATUS-ACTIVE
      })
    )
    
    (var-set total-disbursed (+ (var-get total-disbursed) amount))
    (var-set contract-balance (- (var-get contract-balance) amount))
    
    (let
      (
        (borrower-data (default-to
          { total-borrowed: u0, total-repaid: u0, active-loans: u0, completed-loans: u0, defaulted-loans: u0, last-loan-id: u0 }
          (get-borrower-history borrower)
        ))
      )
      (map-set borrower-history
        { borrower: borrower }
        (merge borrower-data {
          total-borrowed: (+ (get total-borrowed borrower-data) amount),
          active-loans: (+ (get active-loans borrower-data) u1),
          last-loan-id: loan-id
        })
      )
    )
    
    (ok true)
  )
)

(define-public (make-payment (loan-id uint) (payment-amount uint))
  (let
    (
      (loan-data (unwrap! (get-loan loan-id) ERR-LOAN-NOT-FOUND))
      (borrower (get borrower loan-data))
      (total-due (unwrap! (calculate-total-due loan-id) ERR-LOAN-NOT-FOUND))
      (remaining-balance (- total-due (get amount-repaid loan-data)))
      (new-amount-repaid (+ (get amount-repaid loan-data) payment-amount))
      (is-full-payment (>= new-amount-repaid total-due))
    )
    (asserts! (is-eq tx-sender borrower) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status loan-data) STATUS-ACTIVE) ERR-LOAN-NOT-ACTIVE)
    (asserts! (> payment-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= payment-amount remaining-balance) ERR-INVALID-AMOUNT)
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan-data {
        amount-repaid: new-amount-repaid,
        status: (if is-full-payment STATUS-PAID STATUS-ACTIVE)
      })
    )
    
    (var-set total-repaid (+ (var-get total-repaid) payment-amount))
    (var-set contract-balance (+ (var-get contract-balance) payment-amount))
    
    (if is-full-payment
      (let
        (
          (borrower-data (unwrap! (get-borrower-history borrower) ERR-NOT-AUTHORIZED))
          (group-id (get group-id loan-data))
          (group-data (default-to
            { total-loans: u0, successful-loans: u0, total-defaults: u0, average-repayment-time: u0, performance-score: u100 }
            (get-group-performance group-id)
          ))
        )
        (map-set borrower-history
          { borrower: borrower }
          (merge borrower-data {
            total-repaid: (+ (get total-repaid borrower-data) total-due),
            active-loans: (- (get active-loans borrower-data) u1),
            completed-loans: (+ (get completed-loans borrower-data) u1)
          })
        )
        (map-set group-performance
          { group-id: group-id }
          (merge group-data {
            successful-loans: (+ (get successful-loans group-data) u1),
            performance-score: (if (< (+ (get performance-score group-data) u5) u100)
              (+ (get performance-score group-data) u5)
              u100
            )
          })
        )
        (ok true)
      )
      (ok true)
    )
  )
)

(define-public (mark-default (loan-id uint))
  (let
    (
      (loan-data (unwrap! (get-loan loan-id) ERR-LOAN-NOT-FOUND))
      (borrower (get borrower loan-data))
      (group-id (get group-id loan-data))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status loan-data) STATUS-ACTIVE) ERR-INVALID-STATUS)
    (asserts! (> burn-block-height (get due-at loan-data)) ERR-INVALID-STATUS)
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan-data { status: STATUS-DEFAULTED })
    )
    
    (let
      (
        (borrower-data (unwrap! (get-borrower-history borrower) ERR-NOT-AUTHORIZED))
        (group-data (default-to
          { total-loans: u0, successful-loans: u0, total-defaults: u0, average-repayment-time: u0, performance-score: u100 }
          (get-group-performance group-id)
        ))
      )
      (map-set borrower-history
        { borrower: borrower }
        (merge borrower-data {
          active-loans: (- (get active-loans borrower-data) u1),
          defaulted-loans: (+ (get defaulted-loans borrower-data) u1)
        })
      )
      (map-set group-performance
        { group-id: group-id }
        (merge group-data {
          total-defaults: (+ (get total-defaults group-data) u1),
          performance-score: (if (> (get performance-score group-data) u10)
            (- (get performance-score group-data) u10)
            u0
          )
        })
      )
    )
    (ok true)
  )
)

(define-public (fund-contract (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok true)
  )
)

(define-public (initialize-group (group-id uint))
  (begin
    (asserts! (is-none (get-group-performance group-id)) ERR-LOAN-ALREADY-ACTIVE)
    (map-set group-performance
      { group-id: group-id }
      {
        total-loans: u0,
        successful-loans: u0,
        total-defaults: u0,
        average-repayment-time: u0,
        performance-score: u100
      }
    )
    (ok true)
  )
)

