;; Meridian Finance Protocol - Bitcoin-backed Decentralized Lending Platform
;; A trustless lending protocol on Stacks leveraging Bitcoin as collateral infrastructure

;; Constants
(define-constant PROTOCOL_ADMINISTRATOR tx-sender)
(define-constant ERR_UNAUTHORIZED_ACCESS (err u401))
(define-constant ERR_OBLIGATION_NOT_FOUND (err u404))
(define-constant ERR_INADEQUATE_COLLATERAL (err u400))
(define-constant ERR_OBLIGATION_EXISTS (err u409))
(define-constant ERR_OBLIGATION_INACTIVE (err u410))
(define-constant ERR_TRANSACTION_FAILED (err u500))
(define-constant ERR_LIQUIDATION_FORBIDDEN (err u403))

;; Minimum collateral ratio (150% = 15000 basis points)
(define-constant MINIMUM_COLLATERAL_THRESHOLD u15000)
(define-constant BASIS_POINT_DENOMINATOR u10000)
(define-constant STANDARD_APR u500) ;; 5% annual percentage rate
(define-constant LIQUIDATION_INCENTIVE u1000) ;; 10%

;; Data Variables
(define-data-var obligation-sequence uint u0)
(define-data-var cumulative-obligations-issued uint u0)
(define-data-var current-active-obligations uint u0)
(define-data-var protocol-commission-rate uint u200) ;; 2%

;; Data Maps
(define-map credit-obligations 
  uint 
  {
    debtor: principal,
    principal-amount: uint,
    security-deposit: uint,
    apr-rate: uint,
    origination-block: uint,
    term-duration-blocks: uint,
    settled: bool,
    defaulted: bool
  })

(define-map debtor-obligation-registry principal (list 100 uint))
(define-map obligation-settlement-history uint (list 50 {block-height: uint, amount: uint}))

;; Capital pool for lending operations
(define-data-var capital-reserve-balance uint u0)
(define-map creditor-contributions principal uint)

;; Read-only functions
(define-read-only (get-obligation-details (obligation-id uint))
  (map-get? credit-obligations obligation-id))

(define-read-only (get-debtor-obligations (debtor principal))
  (default-to (list) (map-get? debtor-obligation-registry debtor)))

(define-read-only (get-settlement-history (obligation-id uint))
  (default-to (list) (map-get? obligation-settlement-history obligation-id)))

(define-read-only (get-capital-reserve)
  (var-get capital-reserve-balance))

(define-read-only (get-creditor-contribution (creditor principal))
  (default-to u0 (map-get? creditor-contributions creditor)))

(define-read-only (calculate-accrued-interest (obligation-id uint))
  (match (map-get? credit-obligations obligation-id)
    obligation-record (let
      ((blocks-elapsed (- block-height (get origination-block obligation-record)))
       (principal-amount (get principal-amount obligation-record))
       (apr-rate (get apr-rate obligation-record)))
      ;; Simple interest calculation: principal * rate * time / (basis-points * blocks-per-year)
      ;; Assuming ~52,560 blocks per year (10 min Bitcoin blocks)
      (/ (* (* principal-amount apr-rate) blocks-elapsed) (* BASIS_POINT_DENOMINATOR u52560)))
    u0))

(define-read-only (calculate-total-obligation (obligation-id uint))
  (match (map-get? credit-obligations obligation-id)
    obligation-record (+ (get principal-amount obligation-record) (calculate-accrued-interest obligation-id))
    u0))

(define-read-only (is-obligation-vulnerable (obligation-id uint))
  (match (map-get? credit-obligations obligation-id)
    obligation-record (let
      ((total-liability (calculate-total-obligation obligation-id))
       (security-value (get security-deposit obligation-record))
       (current-collateralization (if (> total-liability u0) 
                        (/ (* security-value BASIS_POINT_DENOMINATOR) total-liability)
                        u0)))
      (and 
        (not (get settled obligation-record))
        (not (get defaulted obligation-record))
        (< current-collateralization MINIMUM_COLLATERAL_THRESHOLD)))
    false))

;; Public functions

;; Creditors can contribute STX to the capital reserve
(define-public (contribute-to-reserve (amount uint))
  (let ((existing-contribution (get-creditor-contribution tx-sender)))
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set capital-reserve-balance (+ (var-get capital-reserve-balance) amount))
    (map-set creditor-contributions tx-sender (+ existing-contribution amount))
    (ok amount)))

;; Creditors can withdraw their contributions (simplified - should include yield calculations)
(define-public (withdraw-from-reserve (amount uint))
  (let ((existing-contribution (get-creditor-contribution tx-sender)))
    (asserts! (<= amount existing-contribution) ERR_INADEQUATE_COLLATERAL)
    (asserts! (<= amount (var-get capital-reserve-balance)) ERR_INADEQUATE_COLLATERAL)
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (var-set capital-reserve-balance (- (var-get capital-reserve-balance) amount))
    (map-set creditor-contributions tx-sender (- existing-contribution amount))
    (ok amount)))

;; Originate a new credit obligation (debtor provides STX as collateral)
(define-public (originate-obligation (principal-amount uint) (security-deposit uint) (term-blocks uint))
  (let ((obligation-id (+ (var-get obligation-sequence) u1))
        (collateralization-ratio (/ (* security-deposit BASIS_POINT_DENOMINATOR) principal-amount))
        (debtor-registry (get-debtor-obligations tx-sender)))
    
    ;; Validation
    (asserts! (>= collateralization-ratio MINIMUM_COLLATERAL_THRESHOLD) ERR_INADEQUATE_COLLATERAL)
    (asserts! (<= principal-amount (var-get capital-reserve-balance)) ERR_INADEQUATE_COLLATERAL)
    (asserts! (> term-blocks u0) (err u400))
    
    ;; Transfer security deposit from debtor to protocol
    (try! (stx-transfer? security-deposit tx-sender (as-contract tx-sender)))
    
    ;; Disburse principal to debtor from reserve
    (try! (as-contract (stx-transfer? principal-amount tx-sender tx-sender)))
    
    ;; Update reserve balance
    (var-set capital-reserve-balance (- (var-get capital-reserve-balance) principal-amount))
    
    ;; Create obligation record
    (map-set credit-obligations obligation-id {
      debtor: tx-sender,
      principal-amount: principal-amount,
      security-deposit: security-deposit,
      apr-rate: STANDARD_APR,
      origination-block: block-height,
      term-duration-blocks: term-blocks,
      settled: false,
      defaulted: false
    })
    
    ;; Update debtor's obligation registry
    (map-set debtor-obligation-registry tx-sender (unwrap! (as-max-len? (append debtor-registry obligation-id) u100) (err u500)))
    
    ;; Update protocol counters
    (var-set obligation-sequence obligation-id)
    (var-set cumulative-obligations-issued (+ (var-get cumulative-obligations-issued) u1))
    (var-set current-active-obligations (+ (var-get current-active-obligations) u1))
    
    (ok obligation-id)))

;; Settle credit obligation
(define-public (settle-obligation (obligation-id uint))
  (match (map-get? credit-obligations obligation-id)
    obligation-record (let
      ((total-liability (calculate-total-obligation obligation-id))
       (protocol-commission (/ (* total-liability (var-get protocol-commission-rate)) BASIS_POINT_DENOMINATOR))
       (reserve-remittance (- total-liability protocol-commission)))
      
      ;; Validation
      (asserts! (is-eq (get debtor obligation-record) tx-sender) ERR_UNAUTHORIZED_ACCESS)
      (asserts! (not (get settled obligation-record)) ERR_OBLIGATION_INACTIVE)
      (asserts! (not (get defaulted obligation-record)) ERR_OBLIGATION_INACTIVE)
      
      ;; Transfer settlement amount from debtor
      (try! (stx-transfer? total-liability tx-sender (as-contract tx-sender)))
      
      ;; Return security deposit to debtor
      (try! (as-contract (stx-transfer? (get security-deposit obligation-record) tx-sender (get debtor obligation-record))))
      
      ;; Update reserve balance (net of protocol commission)
      (var-set capital-reserve-balance (+ (var-get capital-reserve-balance) reserve-remittance))
      
      ;; Mark obligation as settled
      (map-set credit-obligations obligation-id (merge obligation-record {settled: true}))
      
      ;; Record settlement transaction
      (let ((settlement-log (get-settlement-history obligation-id)))
        (map-set obligation-settlement-history obligation-id 
          (unwrap! (as-max-len? (append settlement-log {block-height: block-height, amount: total-liability}) u50) (err u500))))
      
      ;; Update active obligations counter
      (var-set current-active-obligations (- (var-get current-active-obligations) u1))
      
      (ok total-liability))
    ERR_OBLIGATION_NOT_FOUND))

;; Liquidate undercollateralized obligation
(define-public (liquidate-obligation (obligation-id uint))
  (match (map-get? credit-obligations obligation-id)
    obligation-record (let
      ((total-liability (calculate-total-obligation obligation-id))
       (security-value (get security-deposit obligation-record))
       (liquidator-compensation (/ (* security-value LIQUIDATION_INCENTIVE) BASIS_POINT_DENOMINATOR))
       (liquidator-payout liquidator-compensation)
       (reserve-recovery (- security-value liquidator-compensation)))
      
      ;; Validation
      (asserts! (is-obligation-vulnerable obligation-id) ERR_LIQUIDATION_FORBIDDEN)
      
      ;; Transfer liquidator compensation
      (try! (as-contract (stx-transfer? liquidator-payout tx-sender tx-sender)))
      
      ;; Transfer remaining security to reserve
      (var-set capital-reserve-balance (+ (var-get capital-reserve-balance) reserve-recovery))
      
      ;; Mark obligation as defaulted
      (map-set credit-obligations obligation-id (merge obligation-record {defaulted: true}))
      
      ;; Update active obligations counter
      (var-set current-active-obligations (- (var-get current-active-obligations) u1))
      
      (ok {liquidated-collateral: security-value, liquidator-compensation: liquidator-payout}))
    ERR_OBLIGATION_NOT_FOUND))

;; Administrative function to adjust protocol commission
(define-public (adjust-protocol-commission (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender PROTOCOL_ADMINISTRATOR) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (<= new-rate u1000) (err u400)) ;; Maximum 10%
    (var-set protocol-commission-rate new-rate)
    (ok new-rate)))

;; Retrieve protocol metrics
(define-read-only (get-protocol-metrics)
  {
    cumulative-obligations-issued: (var-get cumulative-obligations-issued),
    current-active-obligations: (var-get current-active-obligations),
    capital-reserve-balance: (var-get capital-reserve-balance),
    protocol-commission-rate: (var-get protocol-commission-rate)
  })