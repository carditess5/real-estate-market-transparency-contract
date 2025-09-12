;; Transaction Data Verification and Validation Smart Contract
;; This contract handles transaction record management, verification, and validation
;; for the Real Estate Market Transparency ecosystem

;; =================================================================
;; CONSTANTS AND ERROR CODES
;; =================================================================

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u4001))
(define-constant ERR_TRANSACTION_NOT_FOUND (err u4002))
(define-constant ERR_INVALID_TRANSACTION_TYPE (err u4003))
(define-constant ERR_TRANSACTION_ALREADY_VERIFIED (err u4004))
(define-constant ERR_INSUFFICIENT_BALANCE (err u4005))
(define-constant ERR_INVALID_AMOUNT (err u4006))
(define-constant ERR_INVALID_PARTICIPANT (err u4007))
(define-constant ERR_VERIFICATION_FAILED (err u4008))
(define-constant ERR_DOCUMENT_NOT_FOUND (err u4009))
(define-constant ERR_FRAUD_DETECTED (err u4010))
(define-constant ERR_INCOMPLETE_VERIFICATION (err u4011))
(define-constant ERR_DISPUTE_EXISTS (err u4012))

;; Transaction type constants
(define-constant TRANSACTION_TYPE_SALE u1)
(define-constant TRANSACTION_TYPE_PURCHASE u2)
(define-constant TRANSACTION_TYPE_REFINANCE u3)
(define-constant TRANSACTION_TYPE_LEASE u4)
(define-constant TRANSACTION_TYPE_TRANSFER u5)

;; Transaction status constants
(define-constant STATUS_PENDING u1)
(define-constant STATUS_VERIFYING u2)
(define-constant STATUS_VERIFIED u3)
(define-constant STATUS_COMPLETED u4)
(define-constant STATUS_DISPUTED u5)
(define-constant STATUS_CANCELLED u6)

;; Verifier type constants
(define-constant VERIFIER_TYPE_AGENT u1)
(define-constant VERIFIER_TYPE_APPRAISER u2)
(define-constant VERIFIER_TYPE_LENDER u3)
(define-constant VERIFIER_TYPE_TITLE_COMPANY u4)
(define-constant VERIFIER_TYPE_INSPECTOR u5)
(define-constant VERIFIER_TYPE_GOVERNMENT u6)

;; Document type constants
(define-constant DOC_TYPE_PURCHASE_AGREEMENT u1)
(define-constant DOC_TYPE_DEED u2)
(define-constant DOC_TYPE_MORTGAGE u3)
(define-constant DOC_TYPE_TITLE_INSURANCE u4)
(define-constant DOC_TYPE_APPRAISAL u5)
(define-constant DOC_TYPE_INSPECTION_REPORT u6)
(define-constant DOC_TYPE_CLOSING_DISCLOSURE u7)

;; Fee constants
(define-constant TRANSACTION_REGISTRATION_FEE u1000000) ;; 1 STX
(define-constant VERIFICATION_FEE u300000) ;; 0.3 STX
(define-constant DOCUMENT_UPLOAD_FEE u100000) ;; 0.1 STX
(define-constant DISPUTE_FILING_FEE u2000000) ;; 2 STX

;; =================================================================
;; DATA MAPS AND VARIABLES
;; =================================================================

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Transaction registry
(define-map transactions
  { transaction-id: (string-ascii 64) }
  {
    property-id: (string-ascii 64),
    transaction-type: uint,
    buyer: (optional principal),
    seller: (optional principal),
    agent: (optional principal),
    transaction-amount: uint,
    registration-date: uint,
    expected-closing-date: uint,
    actual-closing-date: uint,
    status: uint,
    verification-count: uint,
    required-verifications: uint,
    fraud-score: uint,
    registered-by: principal
  }
)

;; Transaction verifications
(define-map transaction-verifications
  { transaction-id: (string-ascii 64), verifier: principal }
  {
    verifier-type: uint,
    verification-data: (string-ascii 500),
    verification-status: bool,
    verification-date: uint,
    confidence-level: uint,
    additional-notes: (string-ascii 300)
  }
)

;; Transaction documents
(define-map transaction-documents
  { transaction-id: (string-ascii 64), document-id: (string-ascii 64) }
  {
    document-type: uint,
    document-hash: (string-ascii 64),
    uploaded-by: principal,
    upload-date: uint,
    verified: bool,
    verified-by: (optional principal),
    verification-date: (optional uint)
  }
)

;; Authorized verifiers
(define-map authorized-verifiers
  { verifier: principal }
  {
    verifier-type: uint,
    license-number: (string-ascii 64),
    authorization-date: uint,
    jurisdiction: (string-ascii 100),
    active: bool,
    verification-count: uint,
    success-rate: uint
  }
)

;; Fraud detection patterns
(define-map fraud-patterns
  { pattern-id: uint }
  {
    pattern-description: (string-ascii 300),
    risk-score: uint,
    detection-criteria: (string-ascii 400),
    active: bool,
    created-by: principal,
    creation-date: uint
  }
)

;; Dispute records
(define-map disputes
  { dispute-id: (string-ascii 64) }
  {
    transaction-id: (string-ascii 64),
    filed-by: principal,
    dispute-type: uint,
    description: (string-ascii 500),
    filing-date: uint,
    status: uint,
    resolution: (optional (string-ascii 500)),
    resolution-date: (optional uint),
    resolved-by: (optional principal)
  }
)

;; Audit trail for all actions
(define-map audit-trail
  { transaction-id: (string-ascii 64), action-id: uint }
  {
    action-type: (string-ascii 64),
    performed-by: principal,
    timestamp: uint,
    details: (string-ascii 400),
    previous-state: (string-ascii 200),
    new-state: (string-ascii 200)
  }
)

;; Compliance tracking
(define-map compliance-records
  { transaction-id: (string-ascii 64) }
  {
    regulatory-requirements: (list 10 (string-ascii 64)),
    compliance-status: (list 10 bool),
    compliance-officer: (optional principal),
    last-compliance-check: uint,
    compliance-score: uint
  }
)

;; Global counters and statistics
(define-data-var total-transactions uint u0)
(define-data-var total-verifications uint u0)
(define-data-var total-disputes uint u0)
(define-data-var next-fraud-pattern-id uint u1)
(define-data-var next-action-id uint u1)
(define-data-var contract-balance uint u0)

;; =================================================================
;; PRIVATE FUNCTIONS
;; =================================================================

;; Check if caller is contract owner
(define-private (is-contract-owner (caller principal))
  (is-eq caller (var-get contract-owner))
)

;; Check if transaction type is valid
(define-private (is-valid-transaction-type (transaction-type uint))
  (and (>= transaction-type TRANSACTION_TYPE_SALE)
       (<= transaction-type TRANSACTION_TYPE_TRANSFER))
)

;; Check if verifier is authorized
(define-private (is-authorized-verifier (verifier principal) (verifier-type uint))
  (match (map-get? authorized-verifiers {verifier: verifier})
    auth-info (and (get active auth-info)
                   (is-eq (get verifier-type auth-info) verifier-type))
    false
  )
)

;; Calculate fraud risk score
(define-private (calculate-fraud-score 
  (transaction-amount uint)
  (transaction-type uint)
  (verification-count uint)
)
  (let (
    (amount-risk (if (> transaction-amount u50000000) u30 ;; High value risk
                     (if (> transaction-amount u10000000) u20 u10)))
    (type-risk (if (is-eq transaction-type TRANSACTION_TYPE_TRANSFER) u25 u10))
    (verification-risk (if (< verification-count u3) u35 u5))
  )
    (+ amount-risk type-risk verification-risk)
  )
)

;; Check if all required verifications are complete
(define-private (all-verifications-complete (transaction-id (string-ascii 64)))
  (match (map-get? transactions {transaction-id: transaction-id})
    tx-info (>= (get verification-count tx-info) (get required-verifications tx-info))
    false
  )
)

;; Add audit trail entry
(define-private (add-audit-entry
  (transaction-id (string-ascii 64))
  (action-type (string-ascii 64))
  (details (string-ascii 400))
  (previous-state (string-ascii 200))
  (new-state (string-ascii 200))
)
  (let (
    (action-id (var-get next-action-id))
  )
    (map-set audit-trail
      {transaction-id: transaction-id, action-id: action-id}
      {
        action-type: action-type,
        performed-by: tx-sender,
        timestamp: block-height,
        details: details,
        previous-state: previous-state,
        new-state: new-state
      }
    )
    (var-set next-action-id (+ action-id u1))
    action-id
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - TRANSACTION MANAGEMENT
;; =================================================================

;; Register a new transaction
(define-public (register-transaction
  (transaction-id (string-ascii 64))
  (property-id (string-ascii 64))
  (transaction-type uint)
  (buyer (optional principal))
  (seller (optional principal))
  (agent (optional principal))
  (transaction-amount uint)
  (expected-closing-date uint)
  (required-verifications uint)
)
  (let (
    (caller tx-sender)
    (existing-transaction (map-get? transactions {transaction-id: transaction-id}))
    (current-block block-height)
  )
    (asserts! (is-none existing-transaction) ERR_TRANSACTION_ALREADY_VERIFIED)
    (asserts! (is-valid-transaction-type transaction-type) ERR_INVALID_TRANSACTION_TYPE)
    (asserts! (> transaction-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> required-verifications u0) ERR_INVALID_PARTICIPANT)
    
    ;; Charge registration fee
    (try! (stx-transfer? TRANSACTION_REGISTRATION_FEE caller (as-contract tx-sender)))
    
    (let (
      (fraud-score (calculate-fraud-score transaction-amount transaction-type u0))
    )
      ;; Register the transaction
      (map-set transactions
        {transaction-id: transaction-id}
        {
          property-id: property-id,
          transaction-type: transaction-type,
          buyer: buyer,
          seller: seller,
          agent: agent,
          transaction-amount: transaction-amount,
          registration-date: current-block,
          expected-closing-date: expected-closing-date,
          actual-closing-date: u0,
          status: STATUS_PENDING,
          verification-count: u0,
          required-verifications: required-verifications,
          fraud-score: fraud-score,
          registered-by: caller
        }
      )
      
      ;; Add audit trail entry
      (add-audit-entry 
        transaction-id 
        "TRANSACTION_REGISTERED" 
        "New transaction registered in system"
        "NONE"
        "PENDING")
      
      ;; Update statistics
      (var-set total-transactions (+ (var-get total-transactions) u1))
      (var-set contract-balance (+ (var-get contract-balance) TRANSACTION_REGISTRATION_FEE))
      
      (ok transaction-id)
    )
  )
)

;; Submit transaction verification
(define-public (submit-transaction-verification
  (transaction-id (string-ascii 64))
  (verifier-type uint)
  (verification-data (string-ascii 500))
  (verification-status bool)
  (confidence-level uint)
  (additional-notes (string-ascii 300))
)
  (let (
    (caller tx-sender)
    (tx-info (map-get? transactions {transaction-id: transaction-id}))
    (existing-verification (map-get? transaction-verifications 
                           {transaction-id: transaction-id, verifier: caller}))
  )
    (asserts! (is-some tx-info) ERR_TRANSACTION_NOT_FOUND)
    (asserts! (is-authorized-verifier caller verifier-type) ERR_UNAUTHORIZED)
    (asserts! (is-none existing-verification) ERR_TRANSACTION_ALREADY_VERIFIED)
    (asserts! (<= confidence-level u100) ERR_INVALID_AMOUNT)
    
    ;; Charge verification fee
    (try! (stx-transfer? VERIFICATION_FEE caller (as-contract tx-sender)))
    
    (let (
      (transaction (unwrap-panic tx-info))
      (current-block block-height)
    )
      ;; Submit verification
      (map-set transaction-verifications
        {transaction-id: transaction-id, verifier: caller}
        {
          verifier-type: verifier-type,
          verification-data: verification-data,
          verification-status: verification-status,
          verification-date: current-block,
          confidence-level: confidence-level,
          additional-notes: additional-notes
        }
      )
      
      ;; Update transaction verification count
      (let (
        (new-verification-count (+ (get verification-count transaction) u1))
        (new-status (if (all-verifications-complete transaction-id)
                        STATUS_VERIFIED
                        STATUS_VERIFYING))
      )
        (map-set transactions
          {transaction-id: transaction-id}
          (merge transaction {
            verification-count: new-verification-count,
            status: new-status
          })
        )
        
        ;; Add audit trail entry
        (add-audit-entry 
          transaction-id 
          "VERIFICATION_SUBMITTED" 
          "Transaction verification submitted"
          (if (is-eq (get status transaction) STATUS_PENDING) "PENDING" "VERIFYING")
          (if (is-eq new-status STATUS_VERIFIED) "VERIFIED" "VERIFYING"))
        
        ;; Update statistics
        (var-set total-verifications (+ (var-get total-verifications) u1))
        (var-set contract-balance (+ (var-get contract-balance) VERIFICATION_FEE))
        
        (ok new-verification-count)
      )
    )
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - DOCUMENT MANAGEMENT
;; =================================================================

;; Upload transaction document
(define-public (upload-transaction-document
  (transaction-id (string-ascii 64))
  (document-id (string-ascii 64))
  (document-type uint)
  (document-hash (string-ascii 64))
)
  (let (
    (caller tx-sender)
    (tx-info (map-get? transactions {transaction-id: transaction-id}))
  )
    (asserts! (is-some tx-info) ERR_TRANSACTION_NOT_FOUND)
    (asserts! (>= document-type DOC_TYPE_PURCHASE_AGREEMENT) ERR_INVALID_TRANSACTION_TYPE)
    (asserts! (<= document-type DOC_TYPE_CLOSING_DISCLOSURE) ERR_INVALID_TRANSACTION_TYPE)
    
    ;; Charge document upload fee
    (try! (stx-transfer? DOCUMENT_UPLOAD_FEE caller (as-contract tx-sender)))
    
    ;; Upload document
    (map-set transaction-documents
      {transaction-id: transaction-id, document-id: document-id}
      {
        document-type: document-type,
        document-hash: document-hash,
        uploaded-by: caller,
        upload-date: block-height,
        verified: false,
        verified-by: none,
        verification-date: none
      }
    )
    
    ;; Add audit trail entry
    (add-audit-entry 
      transaction-id 
      "DOCUMENT_UPLOADED" 
      "Transaction document uploaded"
      "NO_DOCUMENT"
      "DOCUMENT_PENDING")
    
    (var-set contract-balance (+ (var-get contract-balance) DOCUMENT_UPLOAD_FEE))
    
    (ok document-id)
  )
)

;; Verify transaction document
(define-public (verify-transaction-document
  (transaction-id (string-ascii 64))
  (document-id (string-ascii 64))
)
  (let (
    (caller tx-sender)
    (doc-info (map-get? transaction-documents 
                {transaction-id: transaction-id, document-id: document-id}))
  )
    (asserts! (is-some doc-info) ERR_DOCUMENT_NOT_FOUND)
    (asserts! (is-authorized-verifier caller VERIFIER_TYPE_GOVERNMENT) ERR_UNAUTHORIZED)
    
    ;; Verify document
    (map-set transaction-documents
      {transaction-id: transaction-id, document-id: document-id}
      (merge (unwrap-panic doc-info) {
        verified: true,
        verified-by: (some caller),
        verification-date: (some block-height)
      })
    )
    
    ;; Add audit trail entry
    (add-audit-entry 
      transaction-id 
      "DOCUMENT_VERIFIED" 
      "Transaction document verified"
      "DOCUMENT_PENDING"
      "DOCUMENT_VERIFIED")
    
    (ok true)
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - DISPUTE MANAGEMENT
;; =================================================================

;; File a dispute
(define-public (file-dispute
  (dispute-id (string-ascii 64))
  (transaction-id (string-ascii 64))
  (dispute-type uint)
  (description (string-ascii 500))
)
  (let (
    (caller tx-sender)
    (tx-info (map-get? transactions {transaction-id: transaction-id}))
  )
    (asserts! (is-some tx-info) ERR_TRANSACTION_NOT_FOUND)
    
    ;; Charge dispute filing fee
    (try! (stx-transfer? DISPUTE_FILING_FEE caller (as-contract tx-sender)))
    
    ;; File dispute
    (map-set disputes
      {dispute-id: dispute-id}
      {
        transaction-id: transaction-id,
        filed-by: caller,
        dispute-type: dispute-type,
        description: description,
        filing-date: block-height,
        status: STATUS_PENDING,
        resolution: none,
        resolution-date: none,
        resolved-by: none
      }
    )
    
    ;; Update transaction status
    (map-set transactions
      {transaction-id: transaction-id}
      (merge (unwrap-panic tx-info) {status: STATUS_DISPUTED})
    )
    
    ;; Add audit trail entry
    (add-audit-entry 
      transaction-id 
      "DISPUTE_FILED" 
      "Dispute filed against transaction"
      "NORMAL"
      "DISPUTED")
    
    ;; Update statistics
    (var-set total-disputes (+ (var-get total-disputes) u1))
    (var-set contract-balance (+ (var-get contract-balance) DISPUTE_FILING_FEE))
    
    (ok dispute-id)
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - VERIFIER MANAGEMENT
;; =================================================================

;; Register as authorized verifier
(define-public (register-authorized-verifier
  (verifier-type uint)
  (license-number (string-ascii 64))
  (jurisdiction (string-ascii 100))
)
  (let (
    (caller tx-sender)
  )
    (asserts! (>= verifier-type VERIFIER_TYPE_AGENT) ERR_INVALID_TRANSACTION_TYPE)
    (asserts! (<= verifier-type VERIFIER_TYPE_GOVERNMENT) ERR_INVALID_TRANSACTION_TYPE)
    
    ;; Register verifier (requires admin approval for government verifiers)
    (if (is-eq verifier-type VERIFIER_TYPE_GOVERNMENT)
        (asserts! (is-contract-owner caller) ERR_UNAUTHORIZED)
        true
    )
    
    (map-set authorized-verifiers
      {verifier: caller}
      {
        verifier-type: verifier-type,
        license-number: license-number,
        authorization-date: block-height,
        jurisdiction: jurisdiction,
        active: true,
        verification-count: u0,
        success-rate: u100
      }
    )
    
    (ok true)
  )
)

;; =================================================================
;; READ-ONLY FUNCTIONS
;; =================================================================

;; Get transaction information
(define-read-only (get-transaction-info (transaction-id (string-ascii 64)))
  (map-get? transactions {transaction-id: transaction-id})
)

;; Get transaction verification
(define-read-only (get-transaction-verification 
  (transaction-id (string-ascii 64)) 
  (verifier principal)
)
  (map-get? transaction-verifications {transaction-id: transaction-id, verifier: verifier})
)

;; Get document information
(define-read-only (get-document-info 
  (transaction-id (string-ascii 64)) 
  (document-id (string-ascii 64))
)
  (map-get? transaction-documents {transaction-id: transaction-id, document-id: document-id})
)

;; Get verifier information
(define-read-only (get-verifier-info (verifier principal))
  (map-get? authorized-verifiers {verifier: verifier})
)

;; Get dispute information
(define-read-only (get-dispute-info (dispute-id (string-ascii 64)))
  (map-get? disputes {dispute-id: dispute-id})
)

;; Get contract statistics
(define-read-only (get-contract-statistics)
  {
    total-transactions: (var-get total-transactions),
    total-verifications: (var-get total-verifications),
    total-disputes: (var-get total-disputes),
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
