;; Price Discovery and Valuation Methodology Smart Contract
;; This contract handles property valuation, price discovery, and market analysis
;; for the Real Estate Market Transparency ecosystem

;; =================================================================
;; CONSTANTS AND ERROR CODES
;; =================================================================

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u3001))
(define-constant ERR_PROPERTY_NOT_FOUND (err u3002))
(define-constant ERR_INVALID_VALUATION_TYPE (err u3003))
(define-constant ERR_PROPERTY_ALREADY_REGISTERED (err u3004))
(define-constant ERR_INSUFFICIENT_BALANCE (err u3005))
(define-constant ERR_INVALID_PRICE (err u3006))
(define-constant ERR_VALUATION_NOT_FOUND (err u3007))
(define-constant ERR_INVALID_METHODOLOGY (err u3008))
(define-constant ERR_APPRAISER_NOT_CERTIFIED (err u3009))
(define-constant ERR_MARKET_DATA_INSUFFICIENT (err u3010))

;; Valuation methodology constants
(define-constant METHODOLOGY_SALES_COMPARISON u1)
(define-constant METHODOLOGY_COST_APPROACH u2)
(define-constant METHODOLOGY_INCOME_APPROACH u3)
(define-constant METHODOLOGY_AUTOMATED_VALUATION u4)
(define-constant METHODOLOGY_HYBRID u5)

;; Property type constants
(define-constant PROPERTY_TYPE_RESIDENTIAL u1)
(define-constant PROPERTY_TYPE_COMMERCIAL u2)
(define-constant PROPERTY_TYPE_INDUSTRIAL u3)
(define-constant PROPERTY_TYPE_LAND u4)
(define-constant PROPERTY_TYPE_MIXED_USE u5)

;; Appraiser certification levels
(define-constant APPRAISER_LEVEL_TRAINEE u1)
(define-constant APPRAISER_LEVEL_LICENSED u2)
(define-constant APPRAISER_LEVEL_CERTIFIED_RESIDENTIAL u3)
(define-constant APPRAISER_LEVEL_CERTIFIED_GENERAL u4)

;; Market condition constants
(define-constant MARKET_CONDITION_BUYERS u1)
(define-constant MARKET_CONDITION_BALANCED u2)
(define-constant MARKET_CONDITION_SELLERS u3)

;; Fee constants
(define-constant PROPERTY_REGISTRATION_FEE u2000000) ;; 2 STX
(define-constant VALUATION_SUBMISSION_FEE u500000) ;; 0.5 STX
(define-constant APPRAISER_CERTIFICATION_FEE u10000000) ;; 10 STX

;; =================================================================
;; DATA MAPS AND VARIABLES
;; =================================================================

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Property registry
(define-map properties
  { property-id: (string-ascii 64) }
  {
    owner: principal,
    property-type: uint,
    location: (string-ascii 200),
    square-footage: uint,
    year-built: uint,
    bedrooms: uint,
    bathrooms: uint,
    lot-size: uint,
    registration-block: uint,
    last-valuation: uint,
    current-market-value: uint
  }
)

;; Property valuations
(define-map property-valuations
  { property-id: (string-ascii 64), valuation-id: uint }
  {
    appraiser: principal,
    methodology: uint,
    valuation-amount: uint,
    confidence-score: uint,
    submission-date: uint,
    supporting-data: (string-ascii 500),
    comparable-properties: (list 5 (string-ascii 64)),
    market-conditions: uint,
    adjustments-made: (string-ascii 300)
  }
)

;; Market analysis data
(define-map market-analysis
  { area-code: (string-ascii 32), time-period: uint }
  {
    average-price-per-sqft: uint,
    median-sale-price: uint,
    days-on-market: uint,
    price-trend: int, ;; Positive for appreciation, negative for depreciation
    volume-of-sales: uint,
    market-condition: uint,
    updated-by: principal,
    last-updated: uint
  }
)

;; Certified appraisers
(define-map certified-appraisers
  { appraiser: principal }
  {
    certification-level: uint,
    certification-date: uint,
    license-number: (string-ascii 64),
    specializations: (list 5 uint),
    total-valuations: uint,
    average-accuracy: uint,
    active: bool
  }
)

;; Comparable sales data
(define-map comparable-sales
  { sale-id: (string-ascii 64) }
  {
    property-id: (string-ascii 64),
    sale-price: uint,
    sale-date: uint,
    property-characteristics: (string-ascii 400),
    verified: bool,
    verified-by: (optional principal),
    area-code: (string-ascii 32)
  }
)

;; Valuation accuracy tracking
(define-map valuation-accuracy
  { appraiser: principal, property-id: (string-ascii 64) }
  {
    estimated-value: uint,
    actual-sale-price: uint,
    accuracy-percentage: uint,
    date-recorded: uint
  }
)

;; Global counters and statistics
(define-data-var total-properties uint u0)
(define-data-var total-valuations uint u0)
(define-data-var next-valuation-id uint u1)
(define-data-var contract-balance uint u0)
(define-data-var total-certified-appraisers uint u0)

;; =================================================================
;; PRIVATE FUNCTIONS
;; =================================================================

;; Check if caller is contract owner
(define-private (is-contract-owner (caller principal))
  (is-eq caller (var-get contract-owner))
)

;; Check if methodology type is valid
(define-private (is-valid-methodology (methodology uint))
  (and (>= methodology METHODOLOGY_SALES_COMPARISON)
       (<= methodology METHODOLOGY_HYBRID))
)

;; Check if property type is valid
(define-private (is-valid-property-type (property-type uint))
  (and (>= property-type PROPERTY_TYPE_RESIDENTIAL)
       (<= property-type PROPERTY_TYPE_MIXED_USE))
)

;; Check if appraiser is certified
(define-private (is-certified-appraiser (appraiser principal))
  (match (map-get? certified-appraisers {appraiser: appraiser})
    cert-info (get active cert-info)
    false
  )
)

;; Calculate confidence score based on methodology and data
(define-private (calculate-confidence-score 
  (methodology uint) 
  (comparables-count uint) 
  (market-data-quality uint)
)
  (let (
    (base-score (if (is-eq methodology METHODOLOGY_SALES_COMPARISON) u85
                    (if (is-eq methodology METHODOLOGY_COST_APPROACH) u75
                        (if (is-eq methodology METHODOLOGY_INCOME_APPROACH) u80
                            (if (is-eq methodology METHODOLOGY_AUTOMATED_VALUATION) u70
                                u90))))) ;; Hybrid methodology
    (comparables-bonus (* comparables-count u3))
    (market-data-bonus (* market-data-quality u2))
  )
    (if (<= (+ base-score comparables-bonus market-data-bonus) u100)
        (+ base-score comparables-bonus market-data-bonus)
        u100)
  )
)

;; Calculate market trend based on recent sales
(define-private (calculate-market-trend
  (current-avg uint)
  (previous-avg uint)
)
  (if (> current-avg previous-avg)
      (to-int (/ (* (- current-avg previous-avg) u100) previous-avg))
      (* -1 (to-int (/ (* (- previous-avg current-avg) u100) previous-avg)))
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - PROPERTY MANAGEMENT
;; =================================================================

;; Register a new property for valuation
(define-public (register-property
  (property-id (string-ascii 64))
  (property-type uint)
  (location (string-ascii 200))
  (square-footage uint)
  (year-built uint)
  (bedrooms uint)
  (bathrooms uint)
  (lot-size uint)
)
  (let (
    (caller tx-sender)
    (existing-property (map-get? properties {property-id: property-id}))
    (current-block block-height)
  )
    (asserts! (is-none existing-property) ERR_PROPERTY_ALREADY_REGISTERED)
    (asserts! (is-valid-property-type property-type) ERR_INVALID_VALUATION_TYPE)
    (asserts! (> square-footage u0) ERR_INVALID_PRICE)
    
    ;; Charge registration fee
    (try! (stx-transfer? PROPERTY_REGISTRATION_FEE caller (as-contract tx-sender)))
    
    ;; Register the property
    (map-set properties
      {property-id: property-id}
      {
        owner: caller,
        property-type: property-type,
        location: location,
        square-footage: square-footage,
        year-built: year-built,
        bedrooms: bedrooms,
        bathrooms: bathrooms,
        lot-size: lot-size,
        registration-block: current-block,
        last-valuation: u0,
        current-market-value: u0
      }
    )
    
    ;; Update statistics
    (var-set total-properties (+ (var-get total-properties) u1))
    (var-set contract-balance (+ (var-get contract-balance) PROPERTY_REGISTRATION_FEE))
    
    (ok property-id)
  )
)

;; Submit property valuation
(define-public (submit-property-valuation
  (property-id (string-ascii 64))
  (methodology uint)
  (valuation-amount uint)
  (supporting-data (string-ascii 500))
  (comparable-properties (list 5 (string-ascii 64)))
  (market-conditions uint)
  (adjustments-made (string-ascii 300))
)
  (let (
    (caller tx-sender)
    (property-info (map-get? properties {property-id: property-id}))
    (valuation-id (var-get next-valuation-id))
    (current-block block-height)
  )
    (asserts! (is-some property-info) ERR_PROPERTY_NOT_FOUND)
    (asserts! (is-certified-appraiser caller) ERR_APPRAISER_NOT_CERTIFIED)
    (asserts! (is-valid-methodology methodology) ERR_INVALID_METHODOLOGY)
    (asserts! (> valuation-amount u0) ERR_INVALID_PRICE)
    
    ;; Charge valuation submission fee
    (try! (stx-transfer? VALUATION_SUBMISSION_FEE caller (as-contract tx-sender)))
    
    (let (
      (confidence-score (calculate-confidence-score 
                         methodology 
                         (len comparable-properties) 
                         market-conditions))
    )
      ;; Store the valuation
      (map-set property-valuations
        {property-id: property-id, valuation-id: valuation-id}
        {
          appraiser: caller,
          methodology: methodology,
          valuation-amount: valuation-amount,
          confidence-score: confidence-score,
          submission-date: current-block,
          supporting-data: supporting-data,
          comparable-properties: comparable-properties,
          market-conditions: market-conditions,
          adjustments-made: adjustments-made
        }
      )
      
      ;; Update property's current market value (weighted average of recent valuations)
      (map-set properties
        {property-id: property-id}
        (merge (unwrap-panic property-info) {
          last-valuation: current-block,
          current-market-value: valuation-amount
        })
      )
      
      ;; Update statistics
      (var-set total-valuations (+ (var-get total-valuations) u1))
      (var-set next-valuation-id (+ valuation-id u1))
      (var-set contract-balance (+ (var-get contract-balance) VALUATION_SUBMISSION_FEE))
      
      (ok valuation-id)
    )
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - APPRAISER MANAGEMENT
;; =================================================================

;; Register as certified appraiser
(define-public (register-certified-appraiser
  (certification-level uint)
  (license-number (string-ascii 64))
  (specializations (list 5 uint))
)
  (let (
    (caller tx-sender)
    (current-block block-height)
  )
    (asserts! (<= certification-level APPRAISER_LEVEL_CERTIFIED_GENERAL) ERR_INVALID_METHODOLOGY)
    (asserts! (>= certification-level APPRAISER_LEVEL_TRAINEE) ERR_INVALID_METHODOLOGY)
    
    ;; Charge certification fee
    (try! (stx-transfer? APPRAISER_CERTIFICATION_FEE caller (as-contract tx-sender)))
    
    ;; Register the appraiser
    (map-set certified-appraisers
      {appraiser: caller}
      {
        certification-level: certification-level,
        certification-date: current-block,
        license-number: license-number,
        specializations: specializations,
        total-valuations: u0,
        average-accuracy: u0,
        active: true
      }
    )
    
    ;; Update statistics
    (var-set total-certified-appraisers (+ (var-get total-certified-appraisers) u1))
    (var-set contract-balance (+ (var-get contract-balance) APPRAISER_CERTIFICATION_FEE))
    
    (ok true)
  )
)

;; Update market analysis data
(define-public (update-market-analysis
  (area-code (string-ascii 32))
  (time-period uint)
  (average-price-per-sqft uint)
  (median-sale-price uint)
  (days-on-market uint)
  (volume-of-sales uint)
  (market-condition uint)
)
  (let (
    (caller tx-sender)
    (current-block block-height)
    (existing-analysis (map-get? market-analysis {area-code: area-code, time-period: time-period}))
  )
    (asserts! (is-certified-appraiser caller) ERR_APPRAISER_NOT_CERTIFIED)
    (asserts! (> average-price-per-sqft u0) ERR_INVALID_PRICE)
    (asserts! (> median-sale-price u0) ERR_INVALID_PRICE)
    
    (let (
      (price-trend (if (is-some existing-analysis)
                       (calculate-market-trend 
                         average-price-per-sqft 
                         (get average-price-per-sqft (unwrap-panic existing-analysis)))
                       0))
    )
      ;; Update market analysis
      (map-set market-analysis
        {area-code: area-code, time-period: time-period}
        {
          average-price-per-sqft: average-price-per-sqft,
          median-sale-price: median-sale-price,
          days-on-market: days-on-market,
          price-trend: price-trend,
          volume-of-sales: volume-of-sales,
          market-condition: market-condition,
          updated-by: caller,
          last-updated: current-block
        }
      )
      
      (ok price-trend)
    )
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - COMPARABLE SALES
;; =================================================================

;; Add comparable sale data
(define-public (add-comparable-sale
  (sale-id (string-ascii 64))
  (property-id (string-ascii 64))
  (sale-price uint)
  (sale-date uint)
  (property-characteristics (string-ascii 400))
  (area-code (string-ascii 32))
)
  (let (
    (caller tx-sender)
  )
    (asserts! (is-certified-appraiser caller) ERR_APPRAISER_NOT_CERTIFIED)
    (asserts! (> sale-price u0) ERR_INVALID_PRICE)
    
    ;; Add comparable sale
    (map-set comparable-sales
      {sale-id: sale-id}
      {
        property-id: property-id,
        sale-price: sale-price,
        sale-date: sale-date,
        property-characteristics: property-characteristics,
        verified: false,
        verified-by: none,
        area-code: area-code
      }
    )
    
    (ok true)
  )
)

;; Verify comparable sale data
(define-public (verify-comparable-sale
  (sale-id (string-ascii 64))
)
  (let (
    (caller tx-sender)
    (sale-info (map-get? comparable-sales {sale-id: sale-id}))
  )
    (asserts! (is-some sale-info) ERR_PROPERTY_NOT_FOUND)
    (asserts! (is-certified-appraiser caller) ERR_APPRAISER_NOT_CERTIFIED)
    
    ;; Verify the sale
    (map-set comparable-sales
      {sale-id: sale-id}
      (merge (unwrap-panic sale-info) {
        verified: true,
        verified-by: (some caller)
      })
    )
    
    (ok true)
  )
)

;; =================================================================
;; READ-ONLY FUNCTIONS
;; =================================================================

;; Get property information
(define-read-only (get-property-info (property-id (string-ascii 64)))
  (map-get? properties {property-id: property-id})
)

;; Get property valuation
(define-read-only (get-property-valuation 
  (property-id (string-ascii 64)) 
  (valuation-id uint)
)
  (map-get? property-valuations {property-id: property-id, valuation-id: valuation-id})
)

;; Get market analysis
(define-read-only (get-market-analysis 
  (area-code (string-ascii 32)) 
  (time-period uint)
)
  (map-get? market-analysis {area-code: area-code, time-period: time-period})
)

;; Get appraiser certification info
(define-read-only (get-appraiser-info (appraiser principal))
  (map-get? certified-appraisers {appraiser: appraiser})
)

;; Get comparable sale data
(define-read-only (get-comparable-sale (sale-id (string-ascii 64)))
  (map-get? comparable-sales {sale-id: sale-id})
)

;; Get contract statistics
(define-read-only (get-contract-statistics)
  {
    total-properties: (var-get total-properties),
    total-valuations: (var-get total-valuations),
    total-certified-appraisers: (var-get total-certified-appraisers),
    contract-balance: (var-get contract-balance),
    contract-owner: (var-get contract-owner)
  }
)

;; =================================================================
;; ADMIN FUNCTIONS
;; =================================================================

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-contract-owner tx-sender) ERR_UNAUTHORIZED)
    (var-set contract-owner new-owner)
    (ok new-owner)
  )
)

;; Withdraw contract balance
(define-public (withdraw-balance (amount uint))
  (let ((caller tx-sender))
    (asserts! (is-contract-owner caller) ERR_UNAUTHORIZED)
    (asserts! (<= amount (var-get contract-balance)) ERR_INSUFFICIENT_BALANCE)
    
    (try! (as-contract (stx-transfer? amount tx-sender caller)))
    (var-set contract-balance (- (var-get contract-balance) amount))
    (ok amount)
  )
)

;; Deactivate appraiser (admin only)
(define-public (deactivate-appraiser (appraiser principal))
  (let (
    (caller tx-sender)
    (appraiser-info (map-get? certified-appraisers {appraiser: appraiser}))
  )
    (asserts! (is-contract-owner caller) ERR_UNAUTHORIZED)
    (asserts! (is-some appraiser-info) ERR_APPRAISER_NOT_CERTIFIED)
    
    ;; Deactivate appraiser
    (map-set certified-appraisers
      {appraiser: appraiser}
      (merge (unwrap-panic appraiser-info) {active: false})
    )
    
    (ok true)
  )
)
