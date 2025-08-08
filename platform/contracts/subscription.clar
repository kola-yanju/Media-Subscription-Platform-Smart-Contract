;; Media Subscription Platform Contract
;; Enables media publishers to generate revenue through membership plans and individual sales
;; Features include profit distribution, access management, and membership administration

;; Error constants
(define-constant ERR-ACCESS-DENIED (err u1))
(define-constant ERR-INVALID-PRICE-CONFIG (err u2))
(define-constant ERR-ALREADY-PURCHASED (err u3))
(define-constant ERR-MEDIA-NOT-EXISTS (err u4))
(define-constant ERR-INSUFFICIENT-FUNDS (err u5))
(define-constant ERR-MEMBERSHIP-EXPIRED (err u6))
(define-constant ERR-INVALID-DURATION (err u7))
(define-constant ERR-INVALID-MEDIA-ID (err u8))
(define-constant ERR-INVALID-URI (err u9))
(define-constant ERR-INVALID-ADMIN (err u10))

;; Storage variables
(define-data-var system-admin principal tx-sender)
(define-data-var platform-fee-rate uint u50) ;; 5% platform fee (base 1000)

;; Storage maps
(define-map media-catalog
    { media-item-id: uint }
    {
        publisher: principal,
        item-cost-stx: uint,
        publisher-share-percentage: uint,
        metadata-link: (string-utf8 256),
        membership-available: bool,
        membership-duration-blocks: uint
    }
)

(define-map customer-purchases
    { buyer: principal, media-item-id: uint }
    {
        purchase-block: uint,
        membership-expires-block: uint,
        access-active: bool
    }
)

(define-map publisher-revenue
    { publisher: principal }
    { withdrawable-amount: uint }
)

;; Private helper functions
(define-private (compute-payment-split (total-amount uint))
    (let
        (
            (platform-cut (/ (* total-amount (var-get platform-fee-rate)) u1000))
        )
        {
            platform-commission: platform-cut,
            creator-earnings: (- total-amount platform-cut)
        }
    )
)

(define-private (process-payment (payment-amount uint) (receiver principal))
    (stx-transfer? payment-amount tx-sender receiver)
)

(define-private (check-membership-validity (user principal) (media-item-id uint))
    (match (map-get? customer-purchases { buyer: user, media-item-id: media-item-id })
        purchase-info (and
            (get access-active purchase-info)
            (<= block-height (get membership-expires-block purchase-info))
        )
        false
    )
)

;; Public interface functions
(define-public (add-media-item (media-item-id uint) 
                              (item-cost-stx uint) 
                              (publisher-share-percentage uint) 
                              (metadata-link (string-utf8 256)) 
                              (membership-available bool) 
                              (membership-duration-blocks uint))
    (begin
        (asserts! (> media-item-id u0) ERR-INVALID-MEDIA-ID)
        (asserts! (> item-cost-stx u0) ERR-INVALID-PRICE-CONFIG)
        (asserts! (and (>= publisher-share-percentage u0) (<= publisher-share-percentage u1000)) ERR-INVALID-PRICE-CONFIG)
        (asserts! (> (len metadata-link) u0) ERR-INVALID-URI)
        (asserts! (or (not membership-available) (> membership-duration-blocks u0)) ERR-INVALID-DURATION)
        
        (map-set media-catalog
            { media-item-id: media-item-id }
            {
                publisher: tx-sender,
                item-cost-stx: item-cost-stx,
                publisher-share-percentage: publisher-share-percentage,
                metadata-link: metadata-link,
                membership-available: membership-available,
                membership-duration-blocks: membership-duration-blocks
            }
        )
        (ok true)
    )
)

(define-public (purchase-media-access (media-item-id uint))
    (let
        (
            (media-info (unwrap! (map-get? media-catalog { media-item-id: media-item-id }) ERR-MEDIA-NOT-EXISTS))
            (payment-breakdown (compute-payment-split (get item-cost-stx media-info)))
            (publisher-address (get publisher media-info))
            (current-block block-height)
        )
        
        (asserts! (> media-item-id u0) ERR-INVALID-MEDIA-ID)
        (asserts! (not (check-membership-validity tx-sender media-item-id)) ERR-ALREADY-PURCHASED)
        
        ;; Execute payment transfer
        (try! (process-payment (get item-cost-stx media-info) (as-contract tx-sender)))
        
        ;; Update publisher revenue
        (map-set publisher-revenue
            { publisher: publisher-address }
            {
                withdrawable-amount: (+ (default-to u0 
                    (get withdrawable-amount (map-get? publisher-revenue { publisher: publisher-address })))
                    (get creator-earnings payment-breakdown))
            }
        )
        
        ;; Record customer purchase
        (map-set customer-purchases
            { buyer: tx-sender, media-item-id: media-item-id }
            {
                purchase-block: current-block,
                membership-expires-block: (if (get membership-available media-info)
                    (+ current-block (get membership-duration-blocks media-info))
                    u0),
                access-active: true
            }
        )
        
        (ok true)
    )
)

(define-public (claim-publisher-revenue)
    (let
        (
            (revenue-info (unwrap! (map-get? publisher-revenue { publisher: tx-sender }) ERR-MEDIA-NOT-EXISTS))
            (payout-amount (get withdrawable-amount revenue-info))
        )
        
        (asserts! (> payout-amount u0) ERR-INSUFFICIENT-FUNDS)
        
        ;; Clear balance before transfer to prevent reentrancy
        (map-set publisher-revenue
            { publisher: tx-sender }
            { withdrawable-amount: u0 }
        )
        
        ;; Process withdrawal
        (try! (process-payment payout-amount tx-sender))
        (ok true)
    )
)

(define-public (cancel-membership (media-item-id uint))
    (let
        (
            (membership-info (unwrap! (map-get? customer-purchases 
                { buyer: tx-sender, media-item-id: media-item-id }) ERR-MEDIA-NOT-EXISTS))
        )
        
        (asserts! (> media-item-id u0) ERR-INVALID-MEDIA-ID)
        (asserts! (get access-active membership-info) ERR-MEDIA-NOT-EXISTS)
        
        (map-set customer-purchases
            { buyer: tx-sender, media-item-id: media-item-id }
            {
                purchase-block: (get purchase-block membership-info),
                membership-expires-block: block-height,
                access-active: false
            }
        )
        (ok true)
    )
)

;; Query functions
(define-read-only (get-media-details (media-item-id uint))
    (map-get? media-catalog { media-item-id: media-item-id })
)

(define-read-only (get-purchase-details (buyer principal) (media-item-id uint))
    (map-get? customer-purchases { buyer: buyer, media-item-id: media-item-id })
)

(define-read-only (get-publisher-balance (publisher principal))
    (default-to u0 (get withdrawable-amount (map-get? publisher-revenue { publisher: publisher })))
)

(define-read-only (check-media-access (buyer principal) (media-item-id uint))
    (begin
        (asserts! (> media-item-id u0) ERR-INVALID-MEDIA-ID)
        (match (map-get? customer-purchases { buyer: buyer, media-item-id: media-item-id })
            purchase-info (ok (check-membership-validity buyer media-item-id))
            ERR-MEDIA-NOT-EXISTS
        )
    )
)

;; Administration functions
(define-public (modify-platform-fee (new-fee-rate uint))
    (begin
        (asserts! (is-eq tx-sender (var-get system-admin)) ERR-ACCESS-DENIED)
        (asserts! (<= new-fee-rate u1000) ERR-INVALID-PRICE-CONFIG)
        (var-set platform-fee-rate new-fee-rate)
        (ok true)
    )
)

(define-public (change-system-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender (var-get system-admin)) ERR-ACCESS-DENIED)
        ;; Verify the new admin is not the zero address
        (asserts! (not (is-eq new-admin 'SP000000000000000000002Q6VF78)) ERR-INVALID-ADMIN)
        (var-set system-admin new-admin)
        (ok true)
    )
)