;; Healthcare Consent Authorization System Smart Contract
;; Manages patient consent for medical procedures through blockchain technology
;; Provides cryptographic verification, immutable audit trails, and controlled access
;; between patients and healthcare providers for medical consent management

;; Access control and validation error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-PATIENT-NOT-FOUND (err u101))
(define-constant ERR-CONSENT-NOT-FOUND (err u102))
(define-constant ERR-INVALID-PROCEDURE-ID (err u103))
(define-constant ERR-CONSENT-ALREADY-EXISTS (err u104))
(define-constant ERR-CONSENT-EXPIRED (err u105))
(define-constant ERR-INVALID-EXPIRY-TIME (err u106))
(define-constant ERR-HEALTHCARE-PROVIDER-NOT-AUTHORIZED (err u107))
(define-constant ERR-INVALID-CONSENT-STATUS (err u108))
(define-constant ERR-PATIENT-ALREADY-REGISTERED (err u109))
(define-constant ERR-PROVIDER-NOT-REGISTERED (err u110))
(define-constant ERR-INVALID-INPUT (err u111))
(define-constant ERR-INVALID-STRING-LENGTH (err u112))

;; Consent state identifiers
(define-constant status-granted u1)
(define-constant status-revoked u2)
(define-constant status-expired u3)

;; System configuration parameters
(define-constant owner-address tx-sender)
(define-constant procedure-name-max-len u100)
(define-constant min-consent-duration u86400)
(define-constant provider-name-max-len u50)
(define-constant license-num-max-len u30)
(define-constant description-max-len u500)
(define-constant notes-max-len u200)
(define-constant reason-max-len u100)

;; Patient enrollment records with registration details
(define-map patients
  principal
  {
    patient-id: uint,
    registered-at: uint,
    is-active: bool
  }
)

;; Healthcare provider credentials and authorization records
(define-map providers
  principal
  {
    provider-id: uint,
    full-name: (string-ascii 50),
    license-number: (string-ascii 30),
    registered-at: uint,
    is-authorized: bool
  }
)

;; Medical procedure definitions requiring consent
(define-map procedures
  uint
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    risk-level: uint,
    created-by: principal,
    created-at: uint,
    is-active: bool
  }
)

;; Active consent agreements between patients and providers
(define-map consents
  {patient: principal, procedure-id: uint, provider: principal}
  {
    consent-id: uint,
    status: uint,
    granted-at: uint,
    expires-at: uint,
    revoked-at: (optional uint),
    notes: (optional (string-ascii 200)),
    witness: (optional principal)
  }
)

;; Historical audit log of consent state transitions
(define-map audit-log
  uint
  {
    patient: principal,
    procedure-id: uint,
    provider: principal,
    action: (string-ascii 20),
    performed-at: uint,
    previous-status: (optional uint)
  }
)

;; Sequence generators for unique identifiers
(define-data-var next-patient-id uint u1)
(define-data-var next-provider-id uint u1)
(define-data-var next-procedure-id uint u1)
(define-data-var next-consent-id uint u1)

;; Validates string length does not exceed maximum allowed
(define-private (is-valid-length (text (string-ascii 500)) (max-length uint))
  (<= (len text) max-length)
)

;; Checks if string contains at least one character
(define-private (is-not-empty (text (string-ascii 500)))
  (> (len text) u0)
)

;; Validates provider name format and length requirements
(define-private (is-valid-provider-name (name (string-ascii 50)))
  (and 
    (is-not-empty name)
    (is-valid-length name provider-name-max-len)
  )
)

;; Validates license number format and length requirements
(define-private (is-valid-license (license (string-ascii 30)))
  (and 
    (is-not-empty license)
    (is-valid-length license license-num-max-len)
  )
)

;; Validates procedure name meets system requirements
(define-private (is-valid-procedure-name (name (string-ascii 100)))
  (and 
    (is-not-empty name)
    (is-valid-length name procedure-name-max-len)
  )
)

;; Validates procedure description content and length
(define-private (is-valid-description (desc (string-ascii 500)))
  (and 
    (is-not-empty desc)
    (is-valid-length desc description-max-len)
  )
)

;; Validates optional consent notes if provided
(define-private (is-valid-notes (note-text (string-ascii 200)))
  (is-valid-length note-text notes-max-len)
)

;; Validates reason text for administrative actions
(define-private (is-valid-reason (reason-text (string-ascii 100)))
  (and 
    (is-not-empty reason-text)
    (is-valid-length reason-text reason-max-len)
  )
)

;; Ensures principal is valid and not zero address
(define-private (is-valid-principal (address principal))
  (not (is-eq address 'SP000000000000000000002Q6VF78))
)

;; Registers a new patient in the consent system
(define-public (register-patient)
  (let (
    (caller tx-sender)
    (new-id (var-get next-patient-id))
  )
    (asserts! (is-valid-principal caller) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? patients caller)) ERR-PATIENT-ALREADY-REGISTERED)
    
    (map-set patients caller {
      patient-id: new-id,
      registered-at: block-height,
      is-active: true
    })
    
    (var-set next-patient-id (+ new-id u1))
    (ok new-id)
  )
)

;; Registers a healthcare provider with credentials
(define-public (register-provider 
  (provider-address principal)
  (name (string-ascii 50))
  (license (string-ascii 30))
)
  (let (
    (new-id (var-get next-provider-id))
  )
    (asserts! (is-eq tx-sender owner-address) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal provider-address) ERR-INVALID-INPUT)
    (asserts! (is-valid-provider-name name) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-valid-license license) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-none (map-get? providers provider-address)) ERR-PROVIDER-NOT-REGISTERED)
    
    (map-set providers provider-address {
      provider-id: new-id,
      full-name: name,
      license-number: license,
      registered-at: block-height,
      is-authorized: true
    })
    
    (var-set next-provider-id (+ new-id u1))
    (ok new-id)
  )
)

;; Creates a new medical procedure definition
(define-public (create-procedure 
  (name (string-ascii 100))
  (description (string-ascii 500))
  (risk-level uint)
)
  (let (
    (new-id (var-get next-procedure-id))
    (provider-data (map-get? providers tx-sender))
  )
    (asserts! (is-valid-procedure-name name) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-valid-description description) ERR-INVALID-STRING-LENGTH)
    (asserts! (and (>= risk-level u1) (<= risk-level u5)) ERR-INVALID-PROCEDURE-ID)
    (asserts! (is-some provider-data) ERR-PROVIDER-NOT-REGISTERED)
    (asserts! (get is-authorized (unwrap-panic provider-data)) ERR-HEALTHCARE-PROVIDER-NOT-AUTHORIZED)
    
    (map-set procedures new-id {
      name: name,
      description: description,
      risk-level: risk-level,
      created-by: tx-sender,
      created-at: block-height,
      is-active: true
    })
    
    (var-set next-procedure-id (+ new-id u1))
    (ok new-id)
  )
)

;; Records patient consent for a medical procedure
(define-public (grant-consent 
  (procedure-id uint)
  (provider-address principal)
  (duration uint)
  (consent-notes (optional (string-ascii 200)))
  (witness-address (optional principal))
)
  (let (
    (patient-address tx-sender)
    (consent-key {patient: patient-address, procedure-id: procedure-id, provider: provider-address})
    (new-id (var-get next-consent-id))
    (expiration-block (+ block-height duration))
    (patient-data (map-get? patients patient-address))
    (provider-data (map-get? providers provider-address))
    (procedure-data (map-get? procedures procedure-id))
  )
    (asserts! (> procedure-id u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (is-valid-principal provider-address) ERR-INVALID-INPUT)
    (asserts! (>= duration min-consent-duration) ERR-INVALID-EXPIRY-TIME)
    (asserts! (match consent-notes
                note-val (is-valid-notes note-val)
                true) ERR-INVALID-STRING-LENGTH)
    (asserts! (match witness-address
                witness-val (is-valid-principal witness-val)
                true) ERR-INVALID-INPUT)
    (asserts! (is-some patient-data) ERR-PATIENT-NOT-FOUND)
    (asserts! (get is-active (unwrap-panic patient-data)) ERR-PATIENT-NOT-FOUND)
    (asserts! (is-some provider-data) ERR-PROVIDER-NOT-REGISTERED)
    (asserts! (get is-authorized (unwrap-panic provider-data)) ERR-HEALTHCARE-PROVIDER-NOT-AUTHORIZED)
    (asserts! (is-some procedure-data) ERR-INVALID-PROCEDURE-ID)
    (asserts! (get is-active (unwrap-panic procedure-data)) ERR-INVALID-PROCEDURE-ID)
    (asserts! (is-none (map-get? consents consent-key)) ERR-CONSENT-ALREADY-EXISTS)
    
    (map-set consents consent-key {
      consent-id: new-id,
      status: status-granted,
      granted-at: block-height,
      expires-at: expiration-block,
      revoked-at: none,
      notes: consent-notes,
      witness: witness-address
    })
    
    (map-set audit-log new-id {
      patient: patient-address,
      procedure-id: procedure-id,
      provider: provider-address,
      action: "granted",
      performed-at: block-height,
      previous-status: none
    })
    
    (var-set next-consent-id (+ new-id u1))
    (ok new-id)
  )
)

;; Revokes previously granted patient consent
(define-public (revoke-consent 
  (procedure-id uint)
  (provider-address principal)
)
  (let (
    (patient-address tx-sender)
    (consent-key {patient: patient-address, procedure-id: procedure-id, provider: provider-address})
    (consent-data (map-get? consents consent-key))
  )
    (asserts! (> procedure-id u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (is-valid-principal provider-address) ERR-INVALID-INPUT)
    (asserts! (is-some consent-data) ERR-CONSENT-NOT-FOUND)
    
    (let (
      (consent-info (unwrap-panic consent-data))
      (current-status (get status consent-info))
      (consent-identifier (get consent-id consent-info))
    )
      (asserts! (is-eq current-status status-granted) ERR-INVALID-CONSENT-STATUS)
      
      (map-set consents consent-key 
        (merge consent-info {
          status: status-revoked,
          revoked-at: (some block-height)
        })
      )
      
      (map-set audit-log consent-identifier {
        patient: patient-address,
        procedure-id: procedure-id,
        provider: provider-address,
        action: "revoked",
        performed-at: block-height,
        previous-status: (some current-status)
      })
      
      (ok true)
    )
  )
)

;; Verifies active consent between patient and provider
(define-read-only (verify-consent 
  (patient-address principal)
  (procedure-id uint)
  (provider-address principal)
)
  (let (
    (consent-key {patient: patient-address, procedure-id: procedure-id, provider: provider-address})
    (consent-data (map-get? consents consent-key))
  )
    (asserts! (is-valid-principal patient-address) ERR-INVALID-INPUT)
    (asserts! (> procedure-id u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (is-valid-principal provider-address) ERR-INVALID-INPUT)
    
    (match consent-data
      consent-info 
        (let (
          (current-status (get status consent-info))
          (expiration (get expires-at consent-info))
        )
          (if (and 
                (is-eq current-status status-granted)
                (< block-height expiration)
              )
            (ok true)
            (if (>= block-height expiration)
              ERR-CONSENT-EXPIRED
              ERR-INVALID-CONSENT-STATUS
            )
          )
        )
      ERR-CONSENT-NOT-FOUND
    )
  )
)

;; Retrieves patient registration details
(define-read-only (get-patient (patient-address principal))
  (if (is-valid-principal patient-address)
    (map-get? patients patient-address)
    none
  )
)

;; Retrieves provider credentials and status
(define-read-only (get-provider (provider-address principal))
  (if (is-valid-principal provider-address)
    (map-get? providers provider-address)
    none
  )
)

;; Retrieves procedure information by identifier
(define-read-only (get-procedure (procedure-id uint))
  (if (> procedure-id u0)
    (map-get? procedures procedure-id)
    none
  )
)

;; Retrieves consent agreement with access control
(define-read-only (get-consent 
  (patient-address principal)
  (procedure-id uint)
  (provider-address principal)
)
  (let (
    (consent-key {patient: patient-address, procedure-id: procedure-id, provider: provider-address})
  )
    (asserts! (is-valid-principal patient-address) ERR-INVALID-INPUT)
    (asserts! (> procedure-id u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (is-valid-principal provider-address) ERR-INVALID-INPUT)
    
    (if (or 
          (is-eq tx-sender patient-address)
          (is-eq tx-sender provider-address)
          (is-eq tx-sender owner-address)
        )
      (ok (map-get? consents consent-key))
      ERR-UNAUTHORIZED-ACCESS
    )
  )
)

;; Retrieves audit trail entry by consent identifier
(define-read-only (get-audit-entry (consent-id uint))
  (if (> consent-id u0)
    (map-get? audit-log consent-id)
    none
  )
)

;; Emergency consent revocation by system administrator
(define-public (emergency-revoke 
  (patient-address principal)
  (procedure-id uint)
  (provider-address principal)
  (reason (string-ascii 100))
)
  (let (
    (consent-key {patient: patient-address, procedure-id: procedure-id, provider: provider-address})
    (consent-data (map-get? consents consent-key))
  )
    (asserts! (is-eq tx-sender owner-address) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal patient-address) ERR-INVALID-INPUT)
    (asserts! (> procedure-id u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (is-valid-principal provider-address) ERR-INVALID-INPUT)
    (asserts! (is-valid-reason reason) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-some consent-data) ERR-CONSENT-NOT-FOUND)
    
    (let (
      (consent-info (unwrap-panic consent-data))
      (consent-identifier (get consent-id consent-info))
    )
      (map-set consents consent-key 
        (merge consent-info {
          status: status-revoked,
          revoked-at: (some block-height),
          notes: (some reason)
        })
      )
      
      (map-set audit-log consent-identifier {
        patient: patient-address,
        procedure-id: procedure-id,
        provider: provider-address,
        action: "emergency-revoked",
        performed-at: block-height,
        previous-status: (some (get status consent-info))
      })
      
      (ok true)
    )
  )
)

;; Deauthorizes a healthcare provider
(define-public (deauthorize-provider (provider-address principal))
  (let (
    (provider-data (map-get? providers provider-address))
  )
    (asserts! (is-eq tx-sender owner-address) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal provider-address) ERR-INVALID-INPUT)
    (asserts! (is-some provider-data) ERR-PROVIDER-NOT-REGISTERED)
    
    (map-set providers provider-address
      (merge (unwrap-panic provider-data) {is-authorized: false})
    )
    
    (ok true)
  )
)

;; Checks if consent is nearing expiration
(define-read-only (is-expiring-soon
  (patient-address principal)
  (procedure-id uint)
  (provider-address principal)
  (warning-threshold uint)
)
  (let (
    (consent-key {patient: patient-address, procedure-id: procedure-id, provider: provider-address})
    (consent-data (map-get? consents consent-key))
  )
    (if (and 
          (is-valid-principal patient-address)
          (> procedure-id u0)
          (is-valid-principal provider-address)
          (> warning-threshold u0)
        )
      (match consent-data
        consent-info
          (let (
            (expiration (get expires-at consent-info))
            (warning-block (+ block-height warning-threshold))
          )
            (ok (and 
                  (is-eq (get status consent-info) status-granted)
                  (> expiration block-height)
                  (<= expiration warning-block)
                ))
          )
        (ok false)
      )
      (ok false)
    )
  )
)

;; Checks consent status for a single procedure
(define-private (check-single-consent 
  (patient-address principal)
  (procedure-id uint) 
  (provider-address principal)
)
  (let (
    (consent-key {patient: patient-address, procedure-id: procedure-id, provider: provider-address})
    (consent-data (map-get? consents consent-key))
  )
    (if (and 
          (is-valid-principal patient-address)
          (> procedure-id u0)
          (is-valid-principal provider-address)
        )
      (match consent-data
        consent-info
          (and 
            (is-eq (get status consent-info) status-granted)
            (< block-height (get expires-at consent-info))
          )
        false
      )
      false
    )
  )
)

;; Verifies consent for multiple procedures at once
(define-read-only (verify-batch-consents
  (patient-address principal)
  (procedure-ids (list 10 uint))
  (provider-address principal)
)
  (if (and 
        (is-valid-principal patient-address)
        (is-valid-principal provider-address)
      )
    (ok (map check-procedure-consent procedure-ids))
    (ok (list))
  )
)

;; Helper function for batch consent verification
(define-private (check-procedure-consent (procedure-id uint))
  (check-single-consent tx-sender procedure-id tx-sender)
)