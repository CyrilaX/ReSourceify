;;; resource-market-v1.clar
;;; A decentralized marketplace for trading industrial waste and byproducts.
;;; Sellers can list materials, and buyers can purchase them using STX.

;;; --- Constants ---
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MARKET-FEE-PERCENT u2) ;; 2% market fee on each sale
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-LISTING-NOT-FOUND (err u101))
(define-constant ERR-LISTING-INACTIVE (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-SELLER-CANNOT-BE-BUYER (err u104))
(define-constant ERR-INVALID-QUANTITY (err u105))
(define-constant ERR-INVALID-PRICE (err u106))
(define-constant ERR-INVALID-STRING (err u107))
(define-constant ERR-CONTRACT-PAUSED (err u503))

;;; --- Data Variables and Maps ---

;; Counter for listing IDs
(define-data-var listing-id-counter uint u0)

;; Contract pause state
(define-data-var contract-paused bool false)

;; Map of listings
(define-map listings uint {
    seller: principal,
    material-type: (string-ascii 40),
    description-url: (string-ascii 256), ;; Link to detailed description/specs
    quantity-kg: uint,
    price-ustx-per-kg: uint,
    is-active: bool
})

;;; --- Private Helper Functions ---

;; Calculate market fee for a given amount
(define-private (calculate-market-fee (amount uint))
    (/ (* amount MARKET-FEE-PERCENT) u100)
)

;; Validate listing parameters
(define-private (validate-listing-params (quantity-kg uint) (price-ustx-per-kg uint))
    (and (> quantity-kg u0) (> price-ustx-per-kg u0))
)

;; Validate string parameters are not empty
(define-private (validate-string-params (material-type (string-ascii 40)) (description-url (string-ascii 256)))
    (and 
        (> (len material-type) u0)
        (> (len description-url) u0)
    )
)

;;; --- Contract Admin Functions ---

;; Toggle contract pause state (emergency function)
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
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (validate-listing-params quantity-kg price-ustx-per-kg) ERR-INVALID-QUANTITY)
        (asserts! (validate-string-params material-type description-url) ERR-INVALID-STRING)
        (let ((new-listing-id (+ (var-get listing-id-counter) u1))
              (validated-material-type material-type)
              (validated-description-url description-url))
            (map-set listings new-listing-id {
                seller: tx-sender,
                material-type: validated-material-type,
                description-url: validated-description-url,
                quantity-kg: quantity-kg,
                price-ustx-per-kg: price-ustx-per-kg,
                is-active: true
            })
            (var-set listing-id-counter new-listing-id)
            (print {
                type: "listing_created",
                listing-id: new-listing-id,
                seller: tx-sender,
                material: validated-material-type
            })
            (ok new-listing-id)
        )
    )
)

;; Deactivates a listing so it can no longer be purchased
(define-public (deactivate-listing (id uint))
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

;; Purchase a waste material listing
(define-public (purchase-listing (id uint))
    (begin
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (let ((listing (unwrap! (map-get? listings id) ERR-LISTING-NOT-FOUND)))
            (asserts! (get is-active listing) ERR-LISTING-INACTIVE)
            (asserts! (not (is-eq tx-sender (get seller listing))) ERR-SELLER-CANNOT-BE-BUYER)

            (let ((total-cost-ustx (* (get quantity-kg listing) (get price-ustx-per-kg listing)))
                  (market-fee (calculate-market-fee total-cost-ustx))
                  (seller-proceeds (- total-cost-ustx market-fee)))

                ;; Verify buyer has sufficient balance
                (asserts! (>= (stx-get-balance tx-sender) total-cost-ustx) ERR-INSUFFICIENT-FUNDS)

                ;; Transfer total cost from buyer to contract (escrow)
                (try! (stx-transfer? total-cost-ustx tx-sender (as-contract tx-sender)))

                ;; Pay seller from escrow
                (try! (as-contract (stx-transfer? seller-proceeds (as-contract tx-sender) (get seller listing))))

                ;; Pay market fee to contract owner from escrow
                (try! (as-contract (stx-transfer? market-fee (as-contract tx-sender) CONTRACT-OWNER)))

                ;; Mark the listing as inactive after purchase
                (map-set listings id (merge listing {is-active: false}))

                (print {
                    type: "listing_purchased",
                    listing-id: id,
                    buyer: tx-sender,
                    seller: (get seller listing),
                    amount-ustx: total-cost-ustx,
                    market-fee: market-fee
                })
                (ok true)
            )
        )
    )
)

;; Update listing quantity (partial fulfillment support)
(define-public (update-listing-quantity (id uint) (new-quantity-kg uint))
    (let ((listing (unwrap! (map-get? listings id) ERR-LISTING-NOT-FOUND)))
        (asserts! (is-eq tx-sender (get seller listing)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active listing) ERR-LISTING-INACTIVE)
        (asserts! (> new-quantity-kg u0) ERR-INVALID-QUANTITY)
        (map-set listings id (merge listing {quantity-kg: new-quantity-kg}))
        (print {
            type: "listing_quantity_updated",
            listing-id: id,
            seller: tx-sender,
            new-quantity: new-quantity-kg
        })
        (ok true)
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
(define-read-only (get-market-fee-percent)
    (ok MARKET-FEE-PERCENT)
)

;; Get the contract's paused status
(define-read-only (is-contract-paused)
    (var-get contract-paused)
)

;; Check if a listing exists and is active
(define-read-only (is-listing-active (id uint))
    (match (map-get? listings id)
        listing (get is-active listing)
        false
    )
)

;; Calculate total cost for purchasing a listing
(define-read-only (calculate-purchase-cost (id uint))
    (match (map-get? listings id)
        listing 
            (let ((total-cost (* (get quantity-kg listing) (get price-ustx-per-kg listing))))
                (ok {
                    total-cost: total-cost,
                    market-fee: (calculate-market-fee total-cost),
                    seller-proceeds: (- total-cost (calculate-market-fee total-cost))
                })
            )
        ERR-LISTING-NOT-FOUND
    )
)

;; Get contract owner
(define-read-only (get-contract-owner)
    CONTRACT-OWNER
)