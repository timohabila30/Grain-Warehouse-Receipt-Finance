(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-ALREADY-EXISTS (err u103))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u104))
(define-constant ERR-LOAN-OVERDUE (err u105))
(define-constant ERR-AUCTION-ACTIVE (err u106))

(define-data-var receipt-id-nonce uint u0)
(define-data-var loan-id-nonce uint u0)

(define-map warehouse-receipts 
  uint 
  {farmer: principal, grain-type: (string-ascii 50), quantity: uint, 
   quality-grade: uint, issue-date: uint, warehouse-id: uint})

(define-map loans 
  uint 
  {borrower: principal, lender: principal, amount: uint, collateral-id: uint,
   interest-rate: uint, due-date: uint, status: (string-ascii 20)})

(define-map auctions 
  uint 
  {collateral-id: uint, starting-price: uint, current-bid: uint, 
   bidder: (optional principal), end-block: uint, active: bool})

(define-public (issue-receipt (grain-type (string-ascii 50)) (quantity uint) 
                              (quality-grade uint) (warehouse-id uint))
  (let ((receipt-id (+ (var-get receipt-id-nonce) u1)))
    (asserts! (> quantity u0) ERR-INVALID-AMOUNT)
    (map-set warehouse-receipts receipt-id
      {farmer: tx-sender, grain-type: grain-type, quantity: quantity,
       quality-grade: quality-grade, issue-date: stacks-block-height, 
       warehouse-id: warehouse-id})
    (var-set receipt-id-nonce receipt-id)
    (ok receipt-id)))

(define-public (create-loan (lender principal) (amount uint) (collateral-id uint)
                           (interest-rate uint) (loan-duration uint))
  (let ((loan-id (+ (var-get loan-id-nonce) u1))
        (receipt (unwrap! (map-get? warehouse-receipts collateral-id) ERR-NOT-FOUND)))
    (asserts! (is-eq (get farmer receipt) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= (* (get quantity receipt) u1000) (* amount u2)) ERR-INSUFFICIENT-COLLATERAL)
    (map-set loans loan-id
      {borrower: tx-sender, lender: lender, amount: amount, collateral-id: collateral-id,
       interest-rate: interest-rate, due-date: (+ stacks-block-height loan-duration),
       status: "active"})
    (var-set loan-id-nonce loan-id)
    (try! (stx-transfer? amount lender tx-sender))
    (ok loan-id)))

(define-public (repay-loan (loan-id uint))
  (let ((loan (unwrap! (map-get? loans loan-id) ERR-NOT-FOUND))
        (repayment-amount (+ (get amount loan) 
                            (/ (* (get amount loan) (get interest-rate loan)) u10000))))
    (asserts! (is-eq (get borrower loan) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status loan) "active") ERR-NOT-FOUND)
    (try! (stx-transfer? repayment-amount tx-sender (get lender loan)))
    (map-set loans loan-id (merge loan {status: "repaid"}))
    (ok true)))

(define-public (liquidate-loan (loan-id uint))
  (let ((loan (unwrap! (map-get? loans loan-id) ERR-NOT-FOUND)))
    (asserts! (is-eq (get lender loan) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status loan) "active") ERR-NOT-FOUND)
    (asserts! (> stacks-block-height (get due-date loan)) ERR-LOAN-OVERDUE)
    (map-set loans loan-id (merge loan {status: "defaulted"}))
    (let ((auction-id loan-id)
          (starting-price (/ (get amount loan) u2)))
      (map-set auctions auction-id
        {collateral-id: (get collateral-id loan), starting-price: starting-price,
         current-bid: starting-price, bidder: none, 
         end-block: (+ stacks-block-height u144), active: true})
      (ok auction-id))))

(define-public (place-bid (auction-id uint) (bid-amount uint))
  (let ((auction (unwrap! (map-get? auctions auction-id) ERR-NOT-FOUND)))
    (asserts! (get active auction) ERR-NOT-FOUND)
    (asserts! (< stacks-block-height (get end-block auction)) ERR-AUCTION-ACTIVE)
    (asserts! (> bid-amount (get current-bid auction)) ERR-INVALID-AMOUNT)
    (if (is-some (get bidder auction))
      (try! (stx-transfer? (get current-bid auction) 
                          tx-sender (unwrap-panic (get bidder auction))))
      true)
    (try! (stx-transfer? bid-amount tx-sender (as-contract tx-sender)))
    (map-set auctions auction-id 
      (merge auction {current-bid: bid-amount, bidder: (some tx-sender)}))
    (ok true)))

(define-public (close-auction (auction-id uint))
  (let ((auction (unwrap! (map-get? auctions auction-id) ERR-NOT-FOUND))
        (loan (unwrap! (map-get? loans auction-id) ERR-NOT-FOUND)))
    (asserts! (get active auction) ERR-NOT-FOUND)
    (asserts! (>= stacks-block-height (get end-block auction)) ERR-AUCTION-ACTIVE)
    (let ((has-winner (is-some (get bidder auction))))
      (begin
        (if has-winner
          (let ((winner (unwrap-panic (get bidder auction))))
            (try! (as-contract (stx-transfer? (get current-bid auction) 
                                            tx-sender (get lender loan))))
            (map-set warehouse-receipts (get collateral-id auction)
              (merge (unwrap! (map-get? warehouse-receipts (get collateral-id auction)) ERR-NOT-FOUND)
                     {farmer: winner})))
          true)
        (map-set auctions auction-id (merge auction {active: false}))
        (ok has-winner)))))

(define-read-only (get-receipt (receipt-id uint))
  (map-get? warehouse-receipts receipt-id))

(define-read-only (get-loan (loan-id uint))
  (map-get? loans loan-id))

(define-read-only (get-auction (auction-id uint))
  (map-get? auctions auction-id))

(define-read-only (calculate-collateral-value (receipt-id uint))
  (match (map-get? warehouse-receipts receipt-id)
    receipt (* (get quantity receipt) u1000)
    u0))

(define-read-only (is-loan-overdue (loan-id uint))
  (match (map-get? loans loan-id)
    loan (> stacks-block-height (get due-date loan))
    false))

(define-read-only (get-current-block)
  stacks-block-height)
