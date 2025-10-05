;; FlightShield: Automated Flight Delay Insurance Protocol Smart Contract
;; A decentralized insurance platform that provides instant, automated compensation
;; for flight delays verified through trusted oracle data feeds. Policyholders receive
;; transparent pricing and automatic claim settlements without manual intervention.

;; Contract administrator with governance privileges
(define-data-var contract-admin principal tx-sender)

;; Trusted oracle address authorized to submit verified flight delay data
(define-data-var authorized-oracle principal 'SP000000000000000000002Q6VF78)

;; Minimum delay minutes required to trigger claim eligibility (default: 60 minutes)
(define-data-var min-delay-minutes uint u60)

;; Premium rate as basis points (default: 10 = 0.1% of ticket price)
(define-data-var premium-rate-bps uint u10)

;; Payout multiplier as percentage (default: 300 = 3x premium)
(define-data-var payout-multiplier-pct uint u300)

;; Maximum delay coverage in minutes (24 hours)
(define-constant max-coverage-minutes u1440)

;; Maximum premium rate cap (10% in basis points)
(define-constant max-premium-rate u1000)

;; Maximum payout multiplier (10x in percentage)
(define-constant max-payout-ratio u1000)

;; Flight code length constraints
(define-constant min-flight-code-length u2)
(define-constant max-flight-code-length u8)

;; Error: Caller is not the contract administrator
(define-constant ERR-NOT-AUTHORIZED (err u100))

;; Error: Caller is not the authorized oracle
(define-constant ERR-INVALID-ORACLE (err u101))

;; Error: Calculated premium amount is invalid or zero
(define-constant ERR-INVALID-PREMIUM (err u102))

;; Error: Policy with this identifier already exists
(define-constant ERR-DUPLICATE-POLICY (err u103))

;; Error: No policy found with given identifier
(define-constant ERR-POLICY-NOT-FOUND (err u104))

;; Error: Policy has expired or is no longer active
(define-constant ERR-POLICY-EXPIRED (err u105))

;; Error: Claim has already been processed for this policy
(define-constant ERR-CLAIM-PROCESSED (err u106))

;; Error: Caller is not the policy owner
(define-constant ERR-NOT-POLICY-OWNER (err u107))

;; Error: Flight delay does not meet minimum threshold
(define-constant ERR-INSUFFICIENT-DELAY (err u108))

;; Error: Flight data has not been verified by oracle
(define-constant ERR-UNVERIFIED-DATA (err u109))

;; Error: Departure time is invalid or in the past
(define-constant ERR-INVALID-DEPARTURE (err u110))

;; Error: Configuration parameter is out of valid range
(define-constant ERR-INVALID-CONFIG (err u111))

;; Error: Flight code format does not meet requirements
(define-constant ERR-INVALID-FLIGHT-CODE (err u112))

;; Error: Delay duration exceeds maximum coverage limit
(define-constant ERR-DELAY-TOO-LONG (err u113))

;; Error: Timestamp value is invalid or zero
(define-constant ERR-INVALID-TIMESTAMP (err u114))

;; Stores insurance policy data indexed by policy ID and flight code
(define-map policies
  { policy-id: uint, flight-code: (string-utf8 15) }
  {
    owner: principal,
    departure-time: uint,
    premium-paid: uint,
    max-payout: uint,
    is-active: bool,
    claim-settled: bool
  }
)

;; Stores oracle-verified flight delay information
(define-map flight-delays
  { flight-code: (string-utf8 15), departure-time: uint }
  { delay-minutes: uint, is-verified: bool }
)

;; Counter for generating unique policy identifiers
(define-data-var next-policy-id uint u1)

;; Validates that oracle address is different from admin and sender
(define-private (is-valid-oracle (oracle principal))
  (and 
    (not (is-eq oracle (var-get contract-admin)))
    (not (is-eq oracle tx-sender)))
)

;; Checks if delay threshold is within acceptable range
(define-private (is-valid-delay-threshold (minutes uint))
  (and (> minutes u0) (<= minutes max-coverage-minutes))
)

;; Validates premium rate is within allowed bounds
(define-private (is-valid-premium-rate (rate uint))
  (and (> rate u0) (<= rate max-premium-rate))
)

;; Ensures payout multiplier is reasonable and within limits
(define-private (is-valid-payout-multiplier (multiplier uint))
  (and (> multiplier u100) (<= multiplier max-payout-ratio))
)

;; Verifies flight code meets length requirements
(define-private (is-valid-flight-code (code (string-utf8 15)))
  (and 
    (>= (len code) min-flight-code-length)
    (<= (len code) max-flight-code-length))
)

;; Checks if timestamp is a valid positive value
(define-private (is-valid-timestamp (time uint))
  (> time u0)
)

;; Calculates insurance premium based on ticket value and current rate
(define-read-only (compute-premium (ticket-value uint))
  (/ (* ticket-value (var-get premium-rate-bps)) u10000)
)

;; Determines maximum compensation based on premium and multiplier
(define-read-only (compute-payout (premium uint))
  (/ (* premium (var-get payout-multiplier-pct)) u100)
)

;; Updates the authorized oracle address (admin only)
(define-public (set-oracle (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-oracle new-oracle) ERR-INVALID-CONFIG)
    (ok (var-set authorized-oracle new-oracle))
  )
)

;; Updates protocol parameters including delay threshold, premium rate, and payout multiplier
(define-public (update-settings 
                (new-delay-threshold uint) 
                (new-premium-rate uint)
                (new-payout-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-delay-threshold new-delay-threshold) ERR-INVALID-CONFIG)
    (asserts! (is-valid-premium-rate new-premium-rate) ERR-INVALID-CONFIG)
    (asserts! (is-valid-payout-multiplier new-payout-multiplier) ERR-INVALID-CONFIG)
    (var-set min-delay-minutes new-delay-threshold)
    (var-set premium-rate-bps new-premium-rate)
    (var-set payout-multiplier-pct new-payout-multiplier)
    (ok true)
  )
)

;; Creates a new insurance policy for a specific flight
(define-public (buy-insurance
                (flight-code (string-utf8 15))
                (departure-time uint)
                (ticket-price uint))
  (let (
    (premium (compute-premium ticket-price))
    (payout (compute-payout premium))
    (policy-id (var-get next-policy-id))
  )
    (asserts! (is-valid-flight-code flight-code) ERR-INVALID-FLIGHT-CODE)
    (asserts! (is-valid-timestamp departure-time) ERR-INVALID-TIMESTAMP)
    (asserts! (> premium u0) ERR-INVALID-PREMIUM)
    (asserts! (> departure-time block-height) ERR-INVALID-DEPARTURE)
    (asserts! (is-none (map-get? policies 
                                { policy-id: policy-id, flight-code: flight-code })) 
              ERR-DUPLICATE-POLICY)
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    (map-set policies
      { policy-id: policy-id, flight-code: flight-code }
      {
        owner: tx-sender,
        departure-time: departure-time,
        premium-paid: premium,
        max-payout: payout,
        is-active: true,
        claim-settled: false
      }
    )
    (var-set next-policy-id (+ policy-id u1))
    (ok policy-id)
  )
)

;; Oracle function to submit verified flight delay data
(define-public (report-delay
                (flight-code (string-utf8 15))
                (actual-departure uint)
                (delay-minutes uint))
  (begin
    (asserts! (is-eq tx-sender (var-get authorized-oracle)) ERR-INVALID-ORACLE)
    (asserts! (is-valid-flight-code flight-code) ERR-INVALID-FLIGHT-CODE)
    (asserts! (is-valid-timestamp actual-departure) ERR-INVALID-TIMESTAMP)
    (asserts! (<= delay-minutes max-coverage-minutes) ERR-DELAY-TOO-LONG)
    (map-set flight-delays
      { flight-code: flight-code, departure-time: actual-departure }
      { delay-minutes: delay-minutes, is-verified: true }
    )
    (ok true)
  )
)

;; Checks if a flight delay meets the minimum threshold for claims
(define-read-only (is-claim-eligible
                    (flight-code (string-utf8 15))
                    (departure-time uint))
  (if (and 
       (is-valid-flight-code flight-code)
       (is-valid-timestamp departure-time))
    (match (map-get? flight-delays 
                    { flight-code: flight-code, departure-time: departure-time })
      delay-info (and
                  (get is-verified delay-info)
                  (>= (get delay-minutes delay-info) (var-get min-delay-minutes)))
      false
    )
    false
  )
)

;; Processes a compensation claim for a delayed flight
(define-public (claim-payout
                (policy-id uint)
                (flight-code (string-utf8 15)))
  (let (
    (policy-key { policy-id: policy-id, flight-code: flight-code })
  )
    (asserts! (is-valid-flight-code flight-code) ERR-INVALID-FLIGHT-CODE)
    (match (map-get? policies policy-key)
      policy 
        (let (
          (scheduled-time (get departure-time policy))
        )
          (asserts! (get is-active policy) ERR-POLICY-EXPIRED)
          (asserts! (not (get claim-settled policy)) ERR-CLAIM-PROCESSED)
          (asserts! (is-valid-timestamp scheduled-time) ERR-INVALID-TIMESTAMP)
          (asserts! (is-eq tx-sender (get owner policy)) ERR-NOT-POLICY-OWNER)
          (asserts! (is-claim-eligible flight-code scheduled-time) ERR-INSUFFICIENT-DELAY)
          (map-set policies
            policy-key
            (merge policy { claim-settled: true })
          )
          (as-contract (stx-transfer? (get max-payout policy) 
                                    tx-sender 
                                    (get owner policy)))
        )
      ERR-POLICY-NOT-FOUND
    )
  )
)

;; Cancels an active policy and refunds 50% of the premium
(define-public (cancel-policy
                (policy-id uint)
                (flight-code (string-utf8 15)))
  (let (
    (policy-key { policy-id: policy-id, flight-code: flight-code })
  )
    (asserts! (is-valid-flight-code flight-code) ERR-INVALID-FLIGHT-CODE)
    (match (map-get? policies policy-key)
      policy
        (begin
          (asserts! (get is-active policy) ERR-POLICY-EXPIRED)
          (asserts! (not (get claim-settled policy)) ERR-CLAIM-PROCESSED)
          (asserts! (is-eq tx-sender (get owner policy)) ERR-NOT-POLICY-OWNER)
          (asserts! (> (get departure-time policy) block-height) ERR-INVALID-DEPARTURE)
          (map-set policies
            policy-key
            (merge policy { is-active: false })
          )
          (as-contract (stx-transfer? (/ (get premium-paid policy) u2) 
                                    tx-sender 
                                    (get owner policy)))
        )
      ERR-POLICY-NOT-FOUND
    )
  )
)

;; Retrieves complete policy information by ID and flight code
(define-read-only (get-policy
                    (policy-id uint)
                    (flight-code (string-utf8 15)))
  (if (is-valid-flight-code flight-code)
    (map-get? policies { policy-id: policy-id, flight-code: flight-code })
    none
  )
)

;; Fetches verified flight delay data from oracle submissions
(define-read-only (get-delay-info
                    (flight-code (string-utf8 15))
                    (departure-time uint))
  (if (and
       (is-valid-flight-code flight-code)
       (is-valid-timestamp departure-time))
    (map-get? flight-delays { flight-code: flight-code, departure-time: departure-time })
    none
  )
)

;; Returns current protocol configuration and parameters
(define-read-only (get-config)
  {
    admin: (var-get contract-admin),
    oracle: (var-get authorized-oracle),
    min-delay: (var-get min-delay-minutes),
    premium-rate: (var-get premium-rate-bps),
    payout-multiplier: (var-get payout-multiplier-pct)
  }
)