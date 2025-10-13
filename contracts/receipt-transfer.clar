(define-constant ERR-NOT-OWNER (err u200))
(define-constant ERR-RECEIPT-NOT-FOUND (err u201))
(define-constant ERR-INVALID-PRICE (err u202))
(define-constant ERR-LISTING-NOT-FOUND (err u203))
(define-constant ERR-LISTING-INACTIVE (err u204))
(define-constant ERR-COLLATERALIZED (err u205))
(define-constant ERR-SELF-TRANSFER (err u206))

(define-data-var listing-id-nonce uint u0)

(define-map receipt-ownership
  uint
  principal)

(define-map active-loans
  uint
  uint)

(define-map marketplace-listings
  uint
  {receipt-id: uint, seller: principal, price: uint, 
   listed-at: uint, active: bool})

(define-map transfer-history
  {receipt-id: uint, index: uint}
  {from: principal, to: principal, price: uint, timestamp: uint})

(define-map transfer-count
  uint
  uint)

(define-public (register-receipt (receipt-id uint) (owner principal))
  (begin
    (asserts! (is-none (map-get? receipt-ownership receipt-id)) (err u103))
    (map-set receipt-ownership receipt-id owner)
    (ok true)))

(define-public (transfer-receipt (receipt-id uint) (new-owner principal))
  (let ((current-owner (unwrap! (map-get? receipt-ownership receipt-id) ERR-RECEIPT-NOT-FOUND)))
    (asserts! (is-eq tx-sender current-owner) ERR-NOT-OWNER)
    (asserts! (not (is-eq tx-sender new-owner)) ERR-SELF-TRANSFER)
    (asserts! (is-none (map-get? active-loans receipt-id)) ERR-COLLATERALIZED)
    (map-set receipt-ownership receipt-id new-owner)
    (record-transfer receipt-id current-owner new-owner u0)))

(define-public (list-receipt (receipt-id uint) (price uint))
  (let ((listing-id (+ (var-get listing-id-nonce) u1))
        (owner (unwrap! (map-get? receipt-ownership receipt-id) ERR-RECEIPT-NOT-FOUND)))
    (asserts! (is-eq tx-sender owner) ERR-NOT-OWNER)
    (asserts! (> price u0) ERR-INVALID-PRICE)
    (asserts! (is-none (map-get? active-loans receipt-id)) ERR-COLLATERALIZED)
    (map-set marketplace-listings listing-id
      {receipt-id: receipt-id, seller: tx-sender, price: price,
       listed-at: stacks-block-height, active: true})
    (var-set listing-id-nonce listing-id)
    (ok listing-id)))

(define-public (purchase-receipt (listing-id uint))
  (let ((listing (unwrap! (map-get? marketplace-listings listing-id) ERR-LISTING-NOT-FOUND)))
    (asserts! (get active listing) ERR-LISTING-INACTIVE)
    (asserts! (not (is-eq tx-sender (get seller listing))) ERR-SELF-TRANSFER)
    (try! (stx-transfer? (get price listing) tx-sender (get seller listing)))
    (map-set receipt-ownership (get receipt-id listing) tx-sender)
    (map-set marketplace-listings listing-id (merge listing {active: false}))
    (let ((transfer-result (record-transfer (get receipt-id listing) (get seller listing) tx-sender (get price listing))))
      (ok (get receipt-id listing)))))

(define-public (cancel-listing (listing-id uint))
  (let ((listing (unwrap! (map-get? marketplace-listings listing-id) ERR-LISTING-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get seller listing)) ERR-NOT-OWNER)
    (asserts! (get active listing) ERR-LISTING-INACTIVE)
    (map-set marketplace-listings listing-id (merge listing {active: false}))
    (ok true)))

(define-private (record-transfer (receipt-id uint) (from principal) (to principal) (price uint))
  (let ((count (default-to u0 (map-get? transfer-count receipt-id))))
    (map-set transfer-history {receipt-id: receipt-id, index: count}
      {from: from, to: to, price: price, timestamp: stacks-block-height})
    (map-set transfer-count receipt-id (+ count u1))
    (ok true)))

(define-read-only (get-receipt-owner (receipt-id uint))
  (map-get? receipt-ownership receipt-id))

(define-read-only (get-listing (listing-id uint))
  (map-get? marketplace-listings listing-id))

(define-read-only (get-transfer-record (receipt-id uint) (index uint))
  (map-get? transfer-history {receipt-id: receipt-id, index: index}))

(define-read-only (get-transfer-count (receipt-id uint))
  (default-to u0 (map-get? transfer-count receipt-id)))
