# Healthcare Consent Authorization System

## Overview

The Healthcare Consent Authorization System is a blockchain-based smart contract written in Clarity for managing patient consent for medical procedures. It provides cryptographic verification, immutable audit trails, and controlled access between patients and healthcare providers for medical consent management.

## Features

- Patient registration and management
- Healthcare provider credential verification
- Medical procedure definitions with risk levels
- Consent granting and revocation
- Automated consent expiration tracking
- Comprehensive audit logging
- Emergency administrative controls
- Batch consent verification
- Expiration warnings

## Architecture

### Data Structures

**Patients Map**
- Stores patient registration information
- Tracks registration timestamp and active status
- Unique patient ID assignment

**Providers Map**
- Contains healthcare provider credentials
- Includes name, license number, and authorization status
- Registration timestamp tracking

**Procedures Map**
- Medical procedure definitions requiring consent
- Risk level classification (1-5 scale)
- Creator and creation timestamp tracking

**Consents Map**
- Active consent agreements between patients and providers
- Status tracking (granted, revoked, expired)
- Expiration management and optional witness recording

**Audit Log Map**
- Immutable historical record of all consent state transitions
- Tracks actions, timestamps, and previous states

## Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (u100)` - Access denied
- `ERR-PATIENT-NOT-FOUND (u101)` - Patient not registered
- `ERR-CONSENT-NOT-FOUND (u102)` - Consent record does not exist
- `ERR-INVALID-PROCEDURE-ID (u103)` - Invalid or inactive procedure
- `ERR-CONSENT-ALREADY-EXISTS (u104)` - Duplicate consent attempt
- `ERR-CONSENT-EXPIRED (u105)` - Consent has expired
- `ERR-INVALID-EXPIRY-TIME (u106)` - Invalid expiration duration
- `ERR-HEALTHCARE-PROVIDER-NOT-AUTHORIZED (u107)` - Provider not authorized
- `ERR-INVALID-CONSENT-STATUS (u108)` - Invalid consent state
- `ERR-PATIENT-ALREADY-REGISTERED (u109)` - Duplicate patient registration
- `ERR-PROVIDER-NOT-REGISTERED (u110)` - Provider not found
- `ERR-INVALID-INPUT (u111)` - Invalid input parameter
- `ERR-INVALID-STRING-LENGTH (u112)` - String length constraint violation

### Consent Status
- `status-granted (u1)` - Active consent
- `status-revoked (u2)` - Revoked consent
- `status-expired (u3)` - Expired consent

### Configuration
- `min-consent-duration` - Minimum consent duration: 86,400 blocks
- `procedure-name-max-len` - Maximum 100 characters
- `provider-name-max-len` - Maximum 50 characters
- `license-num-max-len` - Maximum 30 characters
- `description-max-len` - Maximum 500 characters
- `notes-max-len` - Maximum 200 characters
- `reason-max-len` - Maximum 100 characters

## Public Functions

### Patient Management

**register-patient()**
- Registers a new patient in the system
- Returns unique patient ID
- Automatically activates patient account

### Provider Management

**register-provider(provider-address, name, license)**
- Registers a healthcare provider (owner only)
- Parameters:
  - `provider-address`: Provider's principal address
  - `name`: Provider's full name (max 50 chars)
  - `license`: Medical license number (max 30 chars)
- Returns unique provider ID

**deauthorize-provider(provider-address)**
- Deactivates a healthcare provider (owner only)
- Prevents provider from receiving new consents

### Procedure Management

**create-procedure(name, description, risk-level)**
- Creates a medical procedure definition
- Parameters:
  - `name`: Procedure name (max 100 chars)
  - `description`: Procedure description (max 500 chars)
  - `risk-level`: Risk classification (1-5)
- Only authorized providers can create procedures
- Returns unique procedure ID

### Consent Management

**grant-consent(procedure-id, provider-address, duration, consent-notes, witness-address)**
- Patient grants consent for a medical procedure
- Parameters:
  - `procedure-id`: Target procedure identifier
  - `provider-address`: Healthcare provider principal
  - `duration`: Consent validity in blocks (minimum 86,400)
  - `consent-notes`: Optional notes (max 200 chars)
  - `witness-address`: Optional witness principal
- Creates audit log entry
- Returns unique consent ID

**revoke-consent(procedure-id, provider-address)**
- Patient revokes previously granted consent
- Only the patient who granted consent can revoke
- Updates audit log with revocation timestamp

**emergency-revoke(patient-address, procedure-id, provider-address, reason)**
- Administrative emergency consent revocation (owner only)
- Parameters:
  - `patient-address`: Patient principal
  - `procedure-id`: Procedure identifier
  - `provider-address`: Provider principal
  - `reason`: Justification for emergency revocation (max 100 chars)
- Creates audit log entry with emergency flag

## Read-Only Functions

**verify-consent(patient-address, procedure-id, provider-address)**
- Verifies active consent status
- Checks expiration and consent state
- Returns success or specific error

**get-patient(patient-address)**
- Retrieves patient registration details
- Returns patient data or none

**get-provider(provider-address)**
- Retrieves provider credentials and status
- Returns provider data or none

**get-procedure(procedure-id)**
- Retrieves procedure information
- Returns procedure data or none

**get-consent(patient-address, procedure-id, provider-address)**
- Retrieves consent agreement details
- Access control: patient, provider, or owner only
- Returns consent data or authorization error

**get-audit-entry(consent-id)**
- Retrieves audit log entry by consent ID
- Returns audit data or none

**is-expiring-soon(patient-address, procedure-id, provider-address, warning-threshold)**
- Checks if consent is approaching expiration
- Parameters:
  - `warning-threshold`: Blocks before expiration to trigger warning
- Returns boolean indicating near-expiration status

**verify-batch-consents(patient-address, procedure-ids, provider-address)**
- Verifies multiple consents simultaneously
- Parameters:
  - `procedure-ids`: List of up to 10 procedure IDs
- Returns list of boolean verification results

## Usage Examples

### Patient Registration
```clarity
(contract-call? .healthcare-consent register-patient)
```

### Provider Registration (Owner Only)
```clarity
(contract-call? .healthcare-consent register-provider 
  'SP1234...PROVIDER
  "Dr. Jane Smith"
  "MD-12345")
```

### Creating a Procedure
```clarity
(contract-call? .healthcare-consent create-procedure
  "Cardiac Catheterization"
  "Minimally invasive procedure to diagnose and treat cardiovascular conditions"
  u4)
```

### Granting Consent
```clarity
(contract-call? .healthcare-consent grant-consent
  u1
  'SP1234...PROVIDER
  u172800
  (some "Patient understands all risks")
  (some 'SP5678...WITNESS))
```

### Verifying Consent
```clarity
(contract-call? .healthcare-consent verify-consent
  'SP9876...PATIENT
  u1
  'SP1234...PROVIDER)
```

### Revoking Consent
```clarity
(contract-call? .healthcare-consent revoke-consent
  u1
  'SP1234...PROVIDER)
```