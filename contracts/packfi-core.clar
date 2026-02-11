;; PackFi - Blockchain Packaging Recycling Credits System
;; A smart contract for managing recycling credits and sustainable packaging

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-already-initialized (err u102))
(define-constant err-not-initialized (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-insufficient-balance (err u105))
(define-constant err-packaging-not-found (err u106))
(define-constant err-packaging-exists (err u107))
(define-constant err-issuer-exists (err u108))
(define-constant err-invalid-recipient (err u109))
(define-constant err-self-transfer (err u110))
(define-constant err-invalid-packaging-id (err u111))

;; Data Variables
(define-data-var contract-admin principal contract-owner)
(define-data-var is-initialized bool false)
(define-data-var total-credits-issued uint u0)
(define-data-var total-credits-redeemed uint u0)
(define-data-var next-packaging-id uint u1)
(define-data-var platform-fee-percentage uint u0)

;; Data Maps

;; Track credit balances for each user
(define-map credit-balances
  principal
  uint
)

;; Track authorized credit issuers
(define-map authorized-issuers
  principal
  {
    authorized: bool,
    total-issued: uint,
    registered-at: uint
  }
)

;; Track packaging types and their credit values
(define-map packaging-types
  uint
  {
    name: (string-ascii 50),
    material-type: (string-ascii 30),
    credit-value: uint,
    active: bool,
    total-recycled: uint,
    created-by: principal,
    created-at: uint
  }
)

;; Track packaging names to IDs for easy lookup
(define-map packaging-name-to-id
  (string-ascii 50)
  uint
)

;; Track user recycling statistics
(define-map user-stats
  principal
  {
    total-credits-earned: uint,
    total-credits-spent: uint,
    total-items-recycled: uint,
    first-activity: uint,
    last-activity: uint
  }
)

;; Track individual recycling transactions
(define-map recycling-history
  { user: principal, index: uint }
  {
    packaging-id: uint,
    credits-issued: uint,
    timestamp: uint,
    issuer: principal
  }
)

;; Track user's recycling transaction count
(define-map user-transaction-count
  principal
  uint
)

;; Track credit transfers
(define-map transfer-history
  { from: principal, index: uint }
  {
    to: principal,
    amount: uint,
    timestamp: uint
  }
)

;; Track user's transfer count
(define-map user-transfer-count
  principal
  uint
)

;; Administrative Functions

;; Initialize the contract
(define-public (initialize (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get is-initialized)) err-already-initialized)
    (var-set contract-admin admin)
    (var-set is-initialized true)
    (ok true)
  )
)

;; Register a new authorized issuer
(define-public (register-issuer (issuer principal))
  (let
    (
      (admin (var-get contract-admin))
    )
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (is-eq tx-sender admin) err-owner-only)
    (asserts! (is-none (map-get? authorized-issuers issuer)) err-issuer-exists)
    (map-set authorized-issuers issuer {
      authorized: true,
      total-issued: u0,
      registered-at: stacks-block-height
    })
    (ok true)
  )
)

;; Revoke issuer authorization
(define-public (revoke-issuer (issuer principal))
  (let
    (
      (admin (var-get contract-admin))
    )
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (is-eq tx-sender admin) err-owner-only)
    (match (map-get? authorized-issuers issuer)
      issuer-data (begin
        (map-set authorized-issuers issuer (merge issuer-data { authorized: false }))
        (ok true)
      )
      err-not-authorized
    )
  )
)

;; Register a new packaging type
(define-public (register-packaging-type 
  (name (string-ascii 50))
  (material-type (string-ascii 30))
  (credit-value uint)
)
  (let
    (
      (admin (var-get contract-admin))
      (packaging-id (var-get next-packaging-id))
    )
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (is-eq tx-sender admin) err-owner-only)
    (asserts! (> credit-value u0) err-invalid-amount)
    (asserts! (is-none (map-get? packaging-name-to-id name)) err-packaging-exists)
    
    (map-set packaging-types packaging-id {
      name: name,
      material-type: material-type,
      credit-value: credit-value,
      active: true,
      total-recycled: u0,
      created-by: tx-sender,
      created-at: stacks-block-height
    })
    
    (map-set packaging-name-to-id name packaging-id)
    (var-set next-packaging-id (+ packaging-id u1))
    (ok packaging-id)
  )
)

;; Update packaging credit value
(define-public (update-packaging-credit-value (packaging-id uint) (new-credit-value uint))
  (let
    (
      (admin (var-get contract-admin))
    )
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (is-eq tx-sender admin) err-owner-only)
    (asserts! (> new-credit-value u0) err-invalid-amount)
    
    (match (map-get? packaging-types packaging-id)
      packaging-data (begin
        (map-set packaging-types packaging-id (merge packaging-data { credit-value: new-credit-value }))
        (ok true)
      )
      err-packaging-not-found
    )
  )
)

;; Deactivate a packaging type
(define-public (deactivate-packaging-type (packaging-id uint))
  (let
    (
      (admin (var-get contract-admin))
    )
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (is-eq tx-sender admin) err-owner-only)
    
    (match (map-get? packaging-types packaging-id)
      packaging-data (begin
        (map-set packaging-types packaging-id (merge packaging-data { active: false }))
        (ok true)
      )
      err-packaging-not-found
    )
  )
)

;; Credit Operations

;; Issue credits to a user for recycling
(define-public (issue-credits (recipient principal) (packaging-id uint) (quantity uint))
  (let
    (
      (issuer-data (unwrap! (map-get? authorized-issuers tx-sender) err-not-authorized))
      (packaging-data (unwrap! (map-get? packaging-types packaging-id) err-packaging-not-found))
      (credit-amount (* (get credit-value packaging-data) quantity))
      (current-balance (default-to u0 (map-get? credit-balances recipient)))
      (current-stats (default-to 
        { total-credits-earned: u0, total-credits-spent: u0, total-items-recycled: u0, 
          first-activity: stacks-block-height, last-activity: stacks-block-height }
        (map-get? user-stats recipient)
      ))
      (tx-count (default-to u0 (map-get? user-transaction-count recipient)))
    )
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (get authorized issuer-data) err-not-authorized)
    (asserts! (get active packaging-data) err-packaging-not-found)
    (asserts! (> quantity u0) err-invalid-amount)
    (asserts! (not (is-eq recipient tx-sender)) err-invalid-recipient)
    
    ;; Update recipient balance
    (map-set credit-balances recipient (+ current-balance credit-amount))
    
    ;; Update user stats
    (map-set user-stats recipient (merge current-stats {
      total-credits-earned: (+ (get total-credits-earned current-stats) credit-amount),
      total-items-recycled: (+ (get total-items-recycled current-stats) quantity),
      last-activity: stacks-block-height
    }))
    
    ;; Record transaction
    (map-set recycling-history { user: recipient, index: tx-count } {
      packaging-id: packaging-id,
      credits-issued: credit-amount,
      timestamp: stacks-block-height,
      issuer: tx-sender
    })
    
    (map-set user-transaction-count recipient (+ tx-count u1))
    
    ;; Update packaging stats
    (map-set packaging-types packaging-id 
      (merge packaging-data { total-recycled: (+ (get total-recycled packaging-data) quantity) })
    )
    
    ;; Update issuer stats
    (map-set authorized-issuers tx-sender 
      (merge issuer-data { total-issued: (+ (get total-issued issuer-data) credit-amount) })
    )
    
    ;; Update global stats
    (var-set total-credits-issued (+ (var-get total-credits-issued) credit-amount))
    
    (ok credit-amount)
  )
)

;; Batch issue credits to multiple recipients
(define-public (batch-issue-credits 
  (recipients (list 10 principal))
  (packaging-id uint)
  (quantities (list 10 uint))
)
  (let
    (
      (issuer-data (unwrap! (map-get? authorized-issuers tx-sender) err-not-authorized))
    )
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (get authorized issuer-data) err-not-authorized)
    (asserts! (is-eq (len recipients) (len quantities)) err-invalid-amount)
    
    (ok (map batch-issue-helper recipients quantities))
  )
)

;; Helper function for batch issuing
(define-private (batch-issue-helper (recipient principal) (quantity uint))
  (match (issue-credits recipient u1 quantity)
    success true
    error false
  )
)

;; Transfer credits between users
(define-public (transfer-credits (recipient principal) (amount uint))
  (let
    (
      (sender-balance (default-to u0 (map-get? credit-balances tx-sender)))
      (recipient-balance (default-to u0 (map-get? credit-balances recipient)))
      (transfer-count (default-to u0 (map-get? user-transfer-count tx-sender)))
      (sender-stats (default-to 
        { total-credits-earned: u0, total-credits-spent: u0, total-items-recycled: u0, 
          first-activity: stacks-block-height, last-activity: stacks-block-height }
        (map-get? user-stats tx-sender)
      ))
      (recipient-stats (default-to 
        { total-credits-earned: u0, total-credits-spent: u0, total-items-recycled: u0, 
          first-activity: stacks-block-height, last-activity: stacks-block-height }
        (map-get? user-stats recipient)
      ))
    )
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    (asserts! (not (is-eq tx-sender recipient)) err-self-transfer)
    
    ;; Update balances
    (map-set credit-balances tx-sender (- sender-balance amount))
    (map-set credit-balances recipient (+ recipient-balance amount))
    
    ;; Update stats
    (map-set user-stats tx-sender (merge sender-stats { last-activity: stacks-block-height }))
    (map-set user-stats recipient (merge recipient-stats { 
      total-credits-earned: (+ (get total-credits-earned recipient-stats) amount),
      last-activity: stacks-block-height 
    }))
    
    ;; Record transfer
    (map-set transfer-history { from: tx-sender, index: transfer-count } {
      to: recipient,
      amount: amount,
      timestamp: stacks-block-height
    })
    
    (map-set user-transfer-count tx-sender (+ transfer-count u1))
    
    (ok true)
  )
)

;; Redeem credits (burn them)
(define-public (redeem-credits (amount uint))
  (let
    (
      (sender-balance (default-to u0 (map-get? credit-balances tx-sender)))
      (sender-stats (default-to 
        { total-credits-earned: u0, total-credits-spent: u0, total-items-recycled: u0, 
          first-activity: stacks-block-height, last-activity: stacks-block-height }
        (map-get? user-stats tx-sender)
      ))
    )
    (asserts! (var-get is-initialized) err-not-initialized)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    
    ;; Update balance
    (map-set credit-balances tx-sender (- sender-balance amount))
    
    ;; Update stats
    (map-set user-stats tx-sender (merge sender-stats { 
      total-credits-spent: (+ (get total-credits-spent sender-stats) amount),
      last-activity: stacks-block-height 
    }))
    
    ;; Update global stats
    (var-set total-credits-redeemed (+ (var-get total-credits-redeemed) amount))
    
    (ok true)
  )
)

;; Read-only Functions

;; Get user's credit balance
(define-read-only (get-balance (user principal))
  (ok (default-to u0 (map-get? credit-balances user)))
)

;; Get packaging type information
(define-read-only (get-packaging-info (packaging-id uint))
  (ok (map-get? packaging-types packaging-id))
)

;; Get packaging ID by name
(define-read-only (get-packaging-id-by-name (name (string-ascii 50)))
  (ok (map-get? packaging-name-to-id name))
)

;; Check if user is authorized issuer
(define-read-only (is-authorized-issuer (issuer principal))
  (match (map-get? authorized-issuers issuer)
    issuer-data (ok (get authorized issuer-data))
    (ok false)
  )
)

;; Get issuer information
(define-read-only (get-issuer-info (issuer principal))
  (ok (map-get? authorized-issuers issuer))
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-stats user))
)

;; Get recycling transaction
(define-read-only (get-recycling-transaction (user principal) (index uint))
  (ok (map-get? recycling-history { user: user, index: index }))
)

;; Get user's transaction count
(define-read-only (get-user-transaction-count (user principal))
  (ok (default-to u0 (map-get? user-transaction-count user)))
)

;; Get transfer history
(define-read-only (get-transfer-history (from principal) (index uint))
  (ok (map-get? transfer-history { from: from, index: index }))
)

;; Get total credits in circulation
(define-read-only (get-total-supply)
  (ok (- (var-get total-credits-issued) (var-get total-credits-redeemed)))
)

;; Get total credits issued
(define-read-only (get-total-credits-issued)
  (ok (var-get total-credits-issued))
)

;; Get total credits redeemed
(define-read-only (get-total-credits-redeemed)
  (ok (var-get total-credits-redeemed))
)

;; Get contract admin
(define-read-only (get-contract-admin)
  (ok (var-get contract-admin))
)

;; Check if contract is initialized
(define-read-only (is-contract-initialized)
  (ok (var-get is-initialized))
)

;; Get next packaging ID
(define-read-only (get-next-packaging-id)
  (ok (var-get next-packaging-id))
)

;; Get platform fee percentage
(define-read-only (get-platform-fee)
  (ok (var-get platform-fee-percentage))
)

;; title: packfi-core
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

