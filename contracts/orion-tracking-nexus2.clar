;; orion-tracking-nexus

;; This protocol manages digital asset registration with comprehensive metadata tracking
;; and granular permission controls for decentralized ownership verification

;; -----------------------------
;; PROTOCOL ERROR DEFINITIONS
;; -----------------------------
(define-constant ERR-ASSET-NOT-FOUND (err u301))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u307)) 
(define-constant ERR-DUPLICATE-REGISTRATION (err u302))
(define-constant ERR-INVALID-IDENTIFIER-FORMAT (err u303))
(define-constant ERR-MEASUREMENT-OUT_OF_BOUNDS (err u304))
(define-constant ERR-PERMISSION-DENIED (err u305))
(define-constant ERR-INVALID-RECIPIENT (err u306))
(define-constant ERR-VIEW-ACCESS-DENIED (err u308))

;; Protocol administrator designation
(define-constant PROTOCOL-AUTHORITY tx-sender)

;; -----------------------------
;; PERSISTENT STORAGE ARCHITECTURE
;; -----------------------------

;; Global counter tracking total registered assets
(define-data-var total-asset-counter uint u0)

;; Core asset information storage mapping
(define-map quantum-asset-vault
  { asset-key: uint }
  {
    identifier-label: (string-ascii 64),
    original-creator: principal,
    measurement-value: uint,
    creation-block-height: uint,
    metadata-description: (string-ascii 128),
    classification-tags: (list 10 (string-ascii 32))
  }
)

;; Access control management for individual assets  
(define-map access-control-matrix
  { asset-key: uint, authorized-principal: principal }
  { viewing-permitted: bool }
)

;; -----------------------------
;; INTERNAL VALIDATION UTILITIES
;; -----------------------------

;; Validates asset presence in the quantum vault
(define-private (asset-registered-check (asset-key uint))
  (is-some (map-get? quantum-asset-vault { asset-key: asset-key }))
)

;; Confirms creator ownership validation
(define-private (creator-verification (asset-key uint) (potential-creator principal))
  (match (map-get? quantum-asset-vault { asset-key: asset-key })
    asset-data (is-eq (get original-creator asset-data) potential-creator)
    false
  )
)

;; Extracts measurement data for specified asset
(define-private (extract-asset-measurement (asset-key uint))
  (default-to u0 
    (get measurement-value 
      (map-get? quantum-asset-vault { asset-key: asset-key })
    )
  )
)

;; Validates individual classification tag format
(define-private (classification-tag-valid? (tag (string-ascii 32)))
  (and 
    (> (len tag) u0)
    (< (len tag) u33)
  )
)

;; Performs comprehensive validation on classification collection
(define-private (validate-classification-set (tags (list 10 (string-ascii 32))))
  (and
    (> (len tags) u0)
    (<= (len tags) u10)
    (is-eq (len (filter classification-tag-valid? tags)) (len tags))
  )
)

;; Text length boundary verification utility
(define-private (text-boundary-check (content (string-ascii 64)) (minimum-length uint) (maximum-length uint))
  (and 
    (>= (len content) minimum-length)
    (<= (len content) maximum-length)
  )
)

;; Atomic counter increment operation with previous value return
(define-private (advance-asset-counter)
  (let ((previous-count (var-get total-asset-counter)))
    (var-set total-asset-counter (+ previous-count u1))
    (ok previous-count)
  )
)

;; Additional validation helper for measurement ranges
(define-private (measurement-within-bounds (value uint))
  (and (> value u0) (< value u1000000000))
)

;; String content validation for non-empty requirements  
(define-private (non-empty-string-check (text (string-ascii 128)))
  (> (len text) u0)
)

;; -----------------------------
;; PUBLIC PROTOCOL INTERFACE
;; -----------------------------

;; Primary asset registration endpoint with comprehensive validation
(define-public (create-quantum-asset 
    (identifier-label (string-ascii 64)) 
    (measurement-value uint) 
    (metadata-description (string-ascii 128)) 
    (classification-tags (list 10 (string-ascii 32))))
  (let
    (
      (next-asset-id (+ (var-get total-asset-counter) u1))
    )
    ;; Multi-layer input validation protocol
    (asserts! (and (> (len identifier-label) u0) (< (len identifier-label) u65)) ERR-INVALID-IDENTIFIER-FORMAT)
    (asserts! (measurement-within-bounds measurement-value) ERR-MEASUREMENT-OUT_OF_BOUNDS)
    (asserts! (and (> (len metadata-description) u0) (< (len metadata-description) u129)) ERR-INVALID-IDENTIFIER-FORMAT)
    (asserts! (validate-classification-set classification-tags) ERR-INVALID-IDENTIFIER-FORMAT)

    ;; Asset record creation and storage
    (map-insert quantum-asset-vault
      { asset-key: next-asset-id }
      {
        identifier-label: identifier-label,
        original-creator: tx-sender,
        measurement-value: measurement-value,
        creation-block-height: block-height,
        metadata-description: metadata-description,
        classification-tags: classification-tags
      }
    )

    ;; Initial access permission establishment for creator
    (map-insert access-control-matrix
      { asset-key: next-asset-id, authorized-principal: tx-sender }
      { viewing-permitted: true }
    )

    ;; Counter advancement and asset ID return
    (var-set total-asset-counter next-asset-id)
    (ok next-asset-id)
  )
)

;; Metadata retrieval interface for registered assets
(define-public (retrieve-asset-metadata (asset-key uint))
  (let
    (
      (asset-data (unwrap! (map-get? quantum-asset-vault { asset-key: asset-key }) ERR-ASSET-NOT-FOUND))
    )
    (ok (get metadata-description asset-data))
  )
)

;; Access permission verification endpoint
(define-public (validate-access-rights (asset-key uint) (requesting-principal principal))
  (let
    (
      (permission-status (map-get? access-control-matrix { asset-key: asset-key, authorized-principal: requesting-principal }))
    )
    (ok (is-some permission-status))
  )
)

;; Classification tag enumeration utility
(define-public (enumerate-asset-classifications (asset-key uint))
  (let
    (
      (asset-data (unwrap! (map-get? quantum-asset-vault { asset-key: asset-key }) ERR-ASSET-NOT-FOUND))
    )
    (ok (len (get classification-tags asset-data)))
  )
)

;; Identifier format validation service
(define-public (verify-identifier-compliance (identifier-label (string-ascii 64)))
  (ok (and (> (len identifier-label) u0) (<= (len identifier-label) u64)))
)

;; Ownership transfer protocol with authorization verification
(define-public (transfer-asset-ownership (asset-key uint) (new-owner principal))
  (let
    (
      (current-asset-data (unwrap! (map-get? quantum-asset-vault { asset-key: asset-key }) ERR-ASSET-NOT-FOUND))
    )
    ;; Comprehensive authorization and existence validation
    (asserts! (asset-registered-check asset-key) ERR-ASSET-NOT-FOUND)
    (asserts! (is-eq (get original-creator current-asset-data) tx-sender) ERR-PERMISSION-DENIED)

    ;; Ownership record modification
    (map-set quantum-asset-vault
      { asset-key: asset-key }
      (merge current-asset-data { original-creator: new-owner })
    )
    (ok true)
  )
)

;; Comprehensive asset metadata modification interface
(define-public (update-asset-properties 
    (asset-key uint) 
    (updated-identifier (string-ascii 64)) 
    (updated-measurement uint) 
    (updated-description (string-ascii 128)) 
    (updated-classifications (list 10 (string-ascii 32))))
  (let
    (
      (existing-asset-data (unwrap! (map-get? quantum-asset-vault { asset-key: asset-key }) ERR-ASSET-NOT-FOUND))
    )
    ;; Extensive validation sequence for all parameters
    (asserts! (asset-registered-check asset-key) ERR-ASSET-NOT-FOUND)
    (asserts! (is-eq (get original-creator existing-asset-data) tx-sender) ERR-PERMISSION-DENIED)
    (asserts! (and (> (len updated-identifier) u0) (< (len updated-identifier) u65)) ERR-INVALID-IDENTIFIER-FORMAT)
    (asserts! (measurement-within-bounds updated-measurement) ERR-MEASUREMENT-OUT_OF_BOUNDS)
    (asserts! (and (> (len updated-description) u0) (< (len updated-description) u129)) ERR-INVALID-IDENTIFIER-FORMAT)
    (asserts! (validate-classification-set updated-classifications) ERR-INVALID-IDENTIFIER-FORMAT)

    ;; Complete asset record update operation
    (map-set quantum-asset-vault
      { asset-key: asset-key }
      (merge existing-asset-data { 
        identifier-label: updated-identifier, 
        measurement-value: updated-measurement, 
        metadata-description: updated-description, 
        classification-tags: updated-classifications 
      })
    )
    (ok true)
  )
)

;; Asset removal protocol with ownership verification
(define-public (deregister-quantum-asset (asset-key uint))
  (let
    (
      (target-asset-data (unwrap! (map-get? quantum-asset-vault { asset-key: asset-key }) ERR-ASSET-NOT-FOUND))
    )
    ;; Authorization and existence confirmation
    (asserts! (asset-registered-check asset-key) ERR-ASSET-NOT-FOUND)
    (asserts! (is-eq (get original-creator target-asset-data) tx-sender) ERR-PERMISSION-DENIED)

    ;; Permanent asset record removal
    (map-delete quantum-asset-vault { asset-key: asset-key })
    (ok true)
  )
)

;; Measurement value extraction service
(define-public (get-asset-measurement-data (asset-key uint))
  (let
    (
      (asset-record (unwrap! (map-get? quantum-asset-vault { asset-key: asset-key }) ERR-ASSET-NOT-FOUND))
    )
    (ok (get measurement-value asset-record))
  )
)

;; Total registered asset count retrieval
(define-public (get-total-registered-assets)
  (ok (var-get total-asset-counter))
)

;; Asset creation block height information
(define-public (get-asset-creation-block (asset-key uint))
  (let
    (
      (asset-details (unwrap! (map-get? quantum-asset-vault { asset-key: asset-key }) ERR-ASSET-NOT-FOUND))
    )
    (ok (get creation-block-height asset-details))
  )
)

