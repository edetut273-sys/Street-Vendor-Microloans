;; Street Vendor Microloans - Peer Guarantee Monitor Contract
;; Tracks group member payments, calculates collective liability, and manages defaults

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-GROUP-NOT-FOUND (err u201))
(define-constant ERR-MEMBER-NOT-FOUND (err u202))
(define-constant ERR-MEMBER-ALREADY-EXISTS (err u203))
(define-constant ERR-INVALID-AMOUNT (err u204))
(define-constant ERR-GROUP-FULL (err u205))
(define-constant ERR-INVALID-GUARANTEE (err u206))
(define-constant ERR-INSUFFICIENT-GUARANTEE (err u207))
(define-constant ERR-MEMBER-HAS-ACTIVE-LOAN (err u208))
(define-constant ERR-INVALID-PARAMETER (err u209))

;; Group parameters
(define-constant MAX-GROUP-SIZE u10)
(define-constant MIN-GROUP-SIZE u3)
(define-constant GUARANTEE-PERCENTAGE u20) ;; 20% of loan amount per member

;; Data Variables
(define-data-var group-id-nonce uint u0)
(define-data-var total-groups uint u0)
(define-data-var total-members uint u0)
(define-data-var total-guarantees-held uint u0)

;; Data Maps
(define-map guarantee-groups
  { group-id: uint }
  {
    name: (string-ascii 50),
    created-at: uint,
    member-count: uint,
    total-loans: uint,
    active-loans: uint,
    total-defaults: uint,
    group-guarantee-pool: uint,
    is-active: bool
  }
)

(define-map group-members
  { group-id: uint, member: principal }
  {
    joined-at: uint,
    loans-taken: uint,
    loans-guaranteed: uint,
    total-payments: uint,
    guarantee-amount: uint,
    missed-payments: uint,
    is-active: bool
  }
)

(define-map member-groups
  { member: principal }
  {
    primary-group: uint,
    groups-joined: (list 5 uint),
    total-guarantee-obligations: uint
  }
)

(define-map payment-records
  { group-id: uint, member: principal, payment-id: uint }
  {
    amount: uint,
    timestamp: uint,
    loan-id: uint,
    payment-type: (string-ascii 20)
  }
)

(define-map default-obligations
  { group-id: uint, defaulter: principal }
  {
    loan-id: uint,
    default-amount: uint,
    shared-obligation: uint,
    members-liable: uint,
    settled: bool
  }
)

;; Read-only functions
(define-read-only (get-group (group-id uint))
  (map-get? guarantee-groups { group-id: group-id })
)

(define-read-only (get-member (group-id uint) (member principal))
  (map-get? group-members { group-id: group-id, member: member })
)

(define-read-only (get-member-groups (member principal))
  (map-get? member-groups { member: member })
)

(define-read-only (get-default-obligation (group-id uint) (defaulter principal))
  (map-get? default-obligations { group-id: group-id, defaulter: defaulter })
)

(define-read-only (get-system-stats)
  {
    total-groups: (var-get total-groups),
    total-members: (var-get total-members),
    total-guarantees-held: (var-get total-guarantees-held),
    next-group-id: (var-get group-id-nonce)
  }
)

(define-read-only (calculate-member-liability (group-id uint) (member principal))
  (match (get-member group-id member)
    member-data
    (let
      (
        (group-data (unwrap! (get-group group-id) ERR-GROUP-NOT-FOUND))
        (active-loans (get active-loans group-data))
        (member-count (get member-count group-data))
        (guarantee-per-loan (get guarantee-amount member-data))
      )
      (ok (* guarantee-per-loan active-loans))
    )
    ERR-MEMBER-NOT-FOUND
  )
)

(define-read-only (get-group-performance-metrics (group-id uint))
  (match (get-group group-id)
    group-data
    (let
      (
        (total-loans (get total-loans group-data))
        (total-defaults (get total-defaults group-data))
        (success-rate (if (> total-loans u0)
          (/ (* (- total-loans total-defaults) u100) total-loans)
          u100
        ))
      )
      (ok {
        success-rate: success-rate,
        total-loans: total-loans,
        active-loans: (get active-loans group-data),
        defaults: total-defaults,
        member-count: (get member-count group-data)
      })
    )
    ERR-GROUP-NOT-FOUND
  )
)

;; Private functions
(define-private (calculate-shared-obligation (default-amount uint) (member-count uint))
  (if (> member-count u1)
    (/ default-amount (- member-count u1))
    default-amount
  )
)

;; Public functions
(define-public (create-guarantee-group (group-name (string-ascii 50)))
  (let
    (
      (new-group-id (var-get group-id-nonce))
      (creator tx-sender)
      (current-height burn-block-height)
    )
    (map-set guarantee-groups
      { group-id: new-group-id }
      {
        name: group-name,
        created-at: current-height,
        member-count: u0,
        total-loans: u0,
        active-loans: u0,
        total-defaults: u0,
        group-guarantee-pool: u0,
        is-active: true
      }
    )
    
    (var-set group-id-nonce (+ new-group-id u1))
    (var-set total-groups (+ (var-get total-groups) u1))
    (ok new-group-id)
  )
)

(define-public (join-group (group-id uint) (guarantee-amount uint))
  (let
    (
      (member tx-sender)
      (group-data (unwrap! (get-group group-id) ERR-GROUP-NOT-FOUND))
      (current-member-count (get member-count group-data))
    )
    (asserts! (get is-active group-data) ERR-GROUP-NOT-FOUND)
    (asserts! (< current-member-count MAX-GROUP-SIZE) ERR-GROUP-FULL)
    (asserts! (is-none (get-member group-id member)) ERR-MEMBER-ALREADY-EXISTS)
    (asserts! (> guarantee-amount u0) ERR-INVALID-AMOUNT)
    
    (map-set group-members
      { group-id: group-id, member: member }
      {
        joined-at: burn-block-height,
        loans-taken: u0,
        loans-guaranteed: u0,
        total-payments: u0,
        guarantee-amount: guarantee-amount,
        missed-payments: u0,
        is-active: true
      }
    )
    
    (map-set guarantee-groups
      { group-id: group-id }
      (merge group-data {
        member-count: (+ current-member-count u1),
        group-guarantee-pool: (+ (get group-guarantee-pool group-data) guarantee-amount)
      })
    )
    
    (match (get-member-groups member)
      existing-groups
      (map-set member-groups
        { member: member }
        (merge existing-groups {
          groups-joined: (unwrap! (as-max-len? (append (get groups-joined existing-groups) group-id) u5) ERR-GROUP-FULL),
          total-guarantee-obligations: (+ (get total-guarantee-obligations existing-groups) guarantee-amount)
        })
      )
      (map-set member-groups
        { member: member }
        {
          primary-group: group-id,
          groups-joined: (list group-id),
          total-guarantee-obligations: guarantee-amount
        }
      )
    )
    
    (var-set total-members (+ (var-get total-members) u1))
    (var-set total-guarantees-held (+ (var-get total-guarantees-held) guarantee-amount))
    (ok true)
  )
)

(define-public (record-loan-disbursement (group-id uint) (borrower principal) (loan-id uint))
  (let
    (
      (group-data (unwrap! (get-group group-id) ERR-GROUP-NOT-FOUND))
      (member-data (unwrap! (get-member group-id borrower) ERR-MEMBER-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active member-data) ERR-MEMBER-NOT-FOUND)
    
    (map-set group-members
      { group-id: group-id, member: borrower }
      (merge member-data {
        loans-taken: (+ (get loans-taken member-data) u1)
      })
    )
    
    (map-set guarantee-groups
      { group-id: group-id }
      (merge group-data {
        total-loans: (+ (get total-loans group-data) u1),
        active-loans: (+ (get active-loans group-data) u1)
      })
    )
    
    (ok true)
  )
)

(define-public (record-payment (group-id uint) (payer principal) (loan-id uint) (amount uint) (payment-id uint))
  (let
    (
      (member-data (unwrap! (get-member group-id payer) ERR-MEMBER-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    (map-set payment-records
      { group-id: group-id, member: payer, payment-id: payment-id }
      {
        amount: amount,
        timestamp: burn-block-height,
        loan-id: loan-id,
        payment-type: "regular"
      }
    )
    
    (map-set group-members
      { group-id: group-id, member: payer }
      (merge member-data {
        total-payments: (+ (get total-payments member-data) amount)
      })
    )
    
    (ok true)
  )
)

(define-public (record-loan-completion (group-id uint) (borrower principal))
  (let
    (
      (group-data (unwrap! (get-group group-id) ERR-GROUP-NOT-FOUND))
      (member-data (unwrap! (get-member group-id borrower) ERR-MEMBER-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (get active-loans group-data) u0) ERR-INVALID-PARAMETER)
    
    (map-set guarantee-groups
      { group-id: group-id }
      (merge group-data {
        active-loans: (- (get active-loans group-data) u1)
      })
    )
    
    (ok true)
  )
)

(define-public (handle-default (group-id uint) (defaulter principal) (loan-id uint) (default-amount uint))
  (let
    (
      (group-data (unwrap! (get-group group-id) ERR-GROUP-NOT-FOUND))
      (member-data (unwrap! (get-member group-id defaulter) ERR-MEMBER-NOT-FOUND))
      (member-count (get member-count group-data))
      (shared-obligation (calculate-shared-obligation default-amount member-count))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> default-amount u0) ERR-INVALID-AMOUNT)
    
    (map-set group-members
      { group-id: group-id, member: defaulter }
      (merge member-data {
        missed-payments: (+ (get missed-payments member-data) u1),
        is-active: false
      })
    )
    
    (map-set guarantee-groups
      { group-id: group-id }
      (merge group-data {
        total-defaults: (+ (get total-defaults group-data) u1),
        active-loans: (- (get active-loans group-data) u1)
      })
    )
    
    (map-set default-obligations
      { group-id: group-id, defaulter: defaulter }
      {
        loan-id: loan-id,
        default-amount: default-amount,
        shared-obligation: shared-obligation,
        members-liable: (- member-count u1),
        settled: false
      }
    )
    
    (ok shared-obligation)
  )
)

(define-public (settle-guarantee-obligation (group-id uint) (defaulter principal) (payment-amount uint))
  (let
    (
      (obligation-data (unwrap! (get-default-obligation group-id defaulter) ERR-GROUP-NOT-FOUND))
      (member tx-sender)
      (member-data (unwrap! (get-member group-id member) ERR-MEMBER-NOT-FOUND))
    )
    (asserts! (not (get settled obligation-data)) ERR-INVALID-PARAMETER)
    (asserts! (>= payment-amount (get shared-obligation obligation-data)) ERR-INSUFFICIENT-GUARANTEE)
    (asserts! (get is-active member-data) ERR-MEMBER-NOT-FOUND)
    
    (map-set group-members
      { group-id: group-id, member: member }
      (merge member-data {
        loans-guaranteed: (+ (get loans-guaranteed member-data) u1)
      })
    )
    
    (ok true)
  )
)

(define-public (remove-member (group-id uint) (member principal))
  (let
    (
      (group-data (unwrap! (get-group group-id) ERR-GROUP-NOT-FOUND))
      (member-data (unwrap! (get-member group-id member) ERR-MEMBER-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get loans-taken member-data) (get total-payments member-data)) ERR-MEMBER-HAS-ACTIVE-LOAN)
    
    (map-set group-members
      { group-id: group-id, member: member }
      (merge member-data { is-active: false })
    )
    
    (map-set guarantee-groups
      { group-id: group-id }
      (merge group-data {
        member-count: (- (get member-count group-data) u1),
        group-guarantee-pool: (- (get group-guarantee-pool group-data) (get guarantee-amount member-data))
      })
    )
    
    (ok true)
  )
)

(define-public (update-guarantee-amount (group-id uint) (new-amount uint))
  (let
    (
      (member tx-sender)
      (member-data (unwrap! (get-member group-id member) ERR-MEMBER-NOT-FOUND))
      (group-data (unwrap! (get-group group-id) ERR-GROUP-NOT-FOUND))
      (old-amount (get guarantee-amount member-data))
      (difference (if (> new-amount old-amount)
        (- new-amount old-amount)
        (- old-amount new-amount)
      ))
    )
    (asserts! (> new-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (get is-active member-data) ERR-MEMBER-NOT-FOUND)
    
    (map-set group-members
      { group-id: group-id, member: member }
      (merge member-data { guarantee-amount: new-amount })
    )
    
    (map-set guarantee-groups
      { group-id: group-id }
      (merge group-data {
        group-guarantee-pool: (if (> new-amount old-amount)
          (+ (get group-guarantee-pool group-data) difference)
          (- (get group-guarantee-pool group-data) difference)
        )
      })
    )
    
    (ok true)
  )
)

;; title: peer-guarantee-monitor
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

