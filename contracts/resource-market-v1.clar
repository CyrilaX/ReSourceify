;;; resource-market-v1.clar
;;; A decentralized marketplace for trading industrial waste and byproducts.
;;; Sellers can list materials, and buyers can purchase them using STX.

;;; --- Constants ---
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MARKET-FEE-PERCENT u2 ;; 2% market fee on each sale
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-LISTING-NOT-FOUND (err u101))
(define-constant ERR-LISTING-INACTIVE (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-SELLER-CANNOT-BE-BUYER (err u104))
(define-constant ERR-INVALID-QUANTITY (err u105))
(define-constant ERR-INVALID-PRICE (err u106))

;;; --- Data Variables and Maps ---

;; Counter for listing IDs
(define-data-var listing-id-counter uint u0)

;; Map of listings
(define-map listings uint {
    seller: principal,
    material-type: (string-ascii 40),
    description-url: (string-ascii 256), ;; Link to detailed description/specs
    quantity-kg: uint,
    price-ustx-per-kg: uint,
    is-active: bool
})

;;; --- Contract Admin Functions ---

;; A function to pause all trading in an emergency
(define-data-var contract-paused bool false)

(define-public (toggle-contract-pause)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set contract-paused (not (var-get contract-paused)))
        (ok (var-get contract-paused))
    )
)

;;; --- Core Public Functions ---

;; Creates a new listing for a waste material
(define-public (create-listing (material-type (string-ascii 40)) (description-url (string-ascii 256)) (quantity-kg uint) (price-ustx-per-kg uint))
    (begin
        (asserts! (not (var-get contract-paused)) (err u503)) ;; 503 Service Unavailable
        (asserts! (> quantity-kg u0) ERR-INVALID-QUANTITY)
        (asserts! (> price-ustx-per-kg u0) ERR-INVALID-PRICE)
        (let ((new-listing-id (+ u1 (var-get listing-id-counter))))
            (map-set listings new-listing-id {
                seller: tx-sender,
                material-type: material-type,
                description-url: description-url,
                quantity-kg: quantity-kg,
                price-ustx-per-kg: price-ustx-per-kg,
                is-active: true
            })
            (var-set listing-id-counter new-listing-id)
            (print {
                type: "listing_created",
                listing-id: new-listing-id,
                seller: tx-sender,
                material: material-type
            })
            (ok new-listing-id)
        )
    )
)

;; Deactivates a listing so it can no longer be purchased
(define-public (deactivate-listing (id uint))
    (begin
        (let ((listing (unwrap! (map-get? listings id) ERR-LISTING-NOT-FOUND)))
            (asserts! (is-eq tx-sender (get seller listing)) ERR-NOT-AUTHORIZED)
            (asserts! (get is-active listing) ERR-LISTING-INACTIVE)
            (map-set listings id (merge listing {is-active: false}))
            (print {
                type: "listing_deactivated",
                listing-id: id,
                seller: (get seller listing)
            })
            (ok true)
        )
    )
)

;; Purchase a waste material listing
(define-public (purchase-listing (id uint))
    (begin
        (asserts! (not (var-get contract-paused)) (err u503))
        (let ((listing (unwrap! (map-get? listings id) ERR-LISTING-NOT-FOUND)))
            (asserts! (get is-active listing) ERR-LISTING-INACTIVE)
            (asserts! (not (is-eq tx-sender (get seller listing))) ERR-SELLER-CANNOT-BE-BUYER)

            (let ((total-cost-ustx (* (get quantity-kg listing) (get price-ustx-per-kg listing)))
                  (market-fee (/ (* total-cost-ustx MARKET-FEE-PERCENT) u100))
                  (seller-proceeds (- total-cost-ustx market-fee)))

                ;; Transfer total cost from buyer to contract (escrow)
                (try! (stx-transfer? total-cost-ustx tx-sender (as-contract tx-sender)))

                ;; Pay seller from escrow
                (try! (as-contract (stx-transfer? seller-proceeds (as-contract tx-sender) (get seller listing))))

                ;; Pay market fee to contract owner from escrow
                (try! (as-contract (stx-transfer? market-fee (as-contract tx-sender) CONTRACT-OWNER)))

                ;; Mark the listing as inactive after purchase
                (map-set listings id (merge listing { is-active: false }))

                (print {
                    type: "listing_purchased",
                    listing-id: id,
                    buyer: tx-sender,
                    seller: (get seller listing),
                    amount-ustx: total-cost-ustx
                })
                (ok true)
            )
        )
    )
)

;;; --- Read-Only Functions ---

;; Get the details of a specific listing
(define-read-only (get-listing-details (id uint))
    (map-get? listings id)
)

;; Get the total number of listings created
(define-read-only (get-listing-count)
    (ok (var-get listing-id-counter))
)

;; Get the current market fee percentage
(define-read-only (get-market-fee)
    (ok MARKET-FEE-PERCENT)
)

;; Get the contract's paused status
(define-read-only (is-paused)
    (var-get contract-paused)
)