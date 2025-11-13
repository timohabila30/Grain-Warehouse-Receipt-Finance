(define-constant ERR-NOT-WAREHOUSE (err u300))
(define-constant ERR-POLICY-NOT-FOUND (err u301))
(define-constant ERR-INVALID-PREMIUM (err u302))
(define-constant ERR-CLAIM-EXISTS (err u303))
(define-constant ERR-INSUFFICIENT-COVERAGE (err u304))
(define-constant ERR-NO-DEGRADATION (err u305))
(define-constant ERR-POLICY-EXPIRED (err u306))
(define-constant ERR-ALREADY-CLAIMED (err u307))

(define-data-var policy-id-nonce uint u0)
(define-data-var warehouse-pool uint u0)

(define-map authorized-warehouses principal bool)

(define-map insurance-policies
  uint
  {receipt-id: uint, warehouse: principal, farmer: principal,
   guaranteed-grade: uint, coverage-amount: uint, premium: uint,
   start-block: uint, end-block: uint, claimed: bool})

(define-map claims
  uint
  {policy-id: uint, actual-grade: uint, payout: uint,
   claim-block: uint, approved: bool})

(define-public (authorize-warehouse (warehouse principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-NOT-WAREHOUSE)
    (map-set authorized-warehouses warehouse true)
    (ok true)))

(define-public (issue-policy (receipt-id uint) (farmer principal)
                             (guaranteed-grade uint) (coverage-amount uint)
                             (premium uint) (duration uint))
  (let ((policy-id (+ (var-get policy-id-nonce) u1)))
    (asserts! (default-to false (map-get? authorized-warehouses tx-sender)) ERR-NOT-WAREHOUSE)
    (asserts! (> premium u0) ERR-INVALID-PREMIUM)
    (try! (stx-transfer? premium farmer tx-sender))
    (var-set warehouse-pool (+ (var-get warehouse-pool) premium))
    (map-set insurance-policies policy-id
      {receipt-id: receipt-id, warehouse: tx-sender, farmer: farmer,
       guaranteed-grade: guaranteed-grade, coverage-amount: coverage-amount,
       premium: premium, start-block: stacks-block-height,
       end-block: (+ stacks-block-height duration), claimed: false})
    (var-set policy-id-nonce policy-id)
    (ok policy-id)))

(define-public (file-claim (policy-id uint) (actual-grade uint))
  (let ((policy (unwrap! (map-get? insurance-policies policy-id) ERR-POLICY-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get farmer policy)) ERR-NOT-WAREHOUSE)
    (asserts! (not (get claimed policy)) ERR-ALREADY-CLAIMED)
    (asserts! (<= stacks-block-height (get end-block policy)) ERR-POLICY-EXPIRED)
    (asserts! (< actual-grade (get guaranteed-grade policy)) ERR-NO-DEGRADATION)
    (let ((grade-diff (- (get guaranteed-grade policy) actual-grade))
          (payout (/ (* (get coverage-amount policy) grade-diff) u10)))
      (asserts! (<= payout (var-get warehouse-pool)) ERR-INSUFFICIENT-COVERAGE)
      (try! (as-contract (stx-transfer? payout tx-sender (get farmer policy))))
      (var-set warehouse-pool (- (var-get warehouse-pool) payout))
      (map-set insurance-policies policy-id (merge policy {claimed: true}))
      (map-set claims policy-id
        {policy-id: policy-id, actual-grade: actual-grade, payout: payout,
         claim-block: stacks-block-height, approved: true})
      (ok payout))))

(define-read-only (get-policy (policy-id uint))
  (map-get? insurance-policies policy-id))

(define-read-only (get-claim (policy-id uint))
  (map-get? claims policy-id))

(define-read-only (get-pool-balance)
  (var-get warehouse-pool))

(define-read-only (is-warehouse-authorized (warehouse principal))
  (default-to false (map-get? authorized-warehouses warehouse)))

(define-constant contract-owner tx-sender)
