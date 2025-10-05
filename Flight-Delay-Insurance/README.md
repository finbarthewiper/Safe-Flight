# FlightShield: Automated Flight Delay Insurance Protocol

## Overview

FlightShield is a decentralized insurance platform built on the Stacks blockchain that provides automated compensation for flight delays. The protocol uses trusted oracle data feeds to verify flight delays and automatically processes claims without manual intervention, offering transparent pricing and instant settlements.

## Key Features

- **Automated Claims Processing**: Claims are automatically settled when verified delay data meets the threshold
- **Oracle-Based Verification**: Trusted oracle provides verified flight delay information
- **Transparent Pricing**: Premium rates and payout multipliers are clearly defined and configurable
- **Instant Payouts**: Compensation is transferred immediately upon successful claim validation
- **Policy Management**: Users can purchase, claim, and cancel insurance policies
- **Admin Controls**: Protocol parameters can be updated by the contract administrator

## Contract Architecture

### Data Variables

- `contract-admin`: Administrator with governance privileges
- `authorized-oracle`: Trusted oracle address for submitting flight delay data
- `min-delay-minutes`: Minimum delay required for claim eligibility (default: 60 minutes)
- `premium-rate-bps`: Premium rate in basis points (default: 10 = 0.1% of ticket price)
- `payout-multiplier-pct`: Payout multiplier as percentage (default: 300 = 3x premium)

### Constants

- `max-coverage-minutes`: Maximum delay coverage of 1440 minutes (24 hours)
- `max-premium-rate`: Premium rate cap of 1000 basis points (10%)
- `max-payout-ratio`: Maximum payout multiplier of 1000% (10x)
- Flight code length constraints: 2-8 characters

### Data Structures

**Policies Map**
Stores insurance policy information indexed by policy ID and flight code:
- `owner`: Policy holder's principal address
- `departure-time`: Scheduled departure timestamp
- `premium-paid`: Amount paid for insurance
- `max-payout`: Maximum compensation amount
- `is-active`: Policy active status
- `claim-settled`: Claim processing status

**Flight Delays Map**
Stores oracle-verified delay data indexed by flight code and departure time:
- `delay-minutes`: Duration of delay in minutes
- `is-verified`: Oracle verification status

## Core Functions

### Public Functions

#### buy-insurance
Purchases a new insurance policy for a specific flight.

**Parameters:**
- `flight-code`: Flight identifier (2-8 characters)
- `departure-time`: Scheduled departure timestamp
- `ticket-price`: Ticket value for premium calculation

**Returns:** Policy ID on success

**Process:**
1. Validates flight code format and departure time
2. Calculates premium and maximum payout
3. Transfers premium to contract
4. Creates and stores policy record
5. Returns unique policy ID

#### claim-payout
Processes compensation claim for a delayed flight.

**Parameters:**
- `policy-id`: Unique policy identifier
- `flight-code`: Flight identifier

**Returns:** Success or error

**Validations:**
- Policy must exist and be active
- Claim must not be already processed
- Caller must be policy owner
- Flight delay must be verified by oracle
- Delay must meet minimum threshold

#### cancel-policy
Cancels an active policy and refunds 50% of premium.

**Parameters:**
- `policy-id`: Unique policy identifier
- `flight-code`: Flight identifier

**Returns:** Success or error

**Requirements:**
- Policy must be active
- Claim must not be processed
- Caller must be policy owner
- Departure time must be in the future

#### report-delay
Oracle function to submit verified flight delay information.

**Parameters:**
- `flight-code`: Flight identifier
- `actual-departure`: Actual departure timestamp
- `delay-minutes`: Duration of delay

**Access:** Restricted to authorized oracle only

#### set-oracle
Updates the authorized oracle address.

**Parameters:**
- `new-oracle`: New oracle principal address

**Access:** Admin only

#### update-settings
Updates protocol configuration parameters.

**Parameters:**
- `new-delay-threshold`: Minimum delay for claims (1-1440 minutes)
- `new-premium-rate`: Premium rate in basis points (1-1000)
- `new-payout-multiplier`: Payout multiplier percentage (101-1000)

**Access:** Admin only

### Read-Only Functions

#### compute-premium
Calculates insurance premium based on ticket value.

**Parameters:**
- `ticket-value`: Ticket price

**Returns:** Premium amount

**Formula:** `(ticket-value * premium-rate-bps) / 10000`

#### compute-payout
Determines maximum payout based on premium.

**Parameters:**
- `premium`: Premium amount

**Returns:** Maximum payout amount

**Formula:** `(premium * payout-multiplier-pct) / 100`

#### is-claim-eligible
Checks if a flight delay qualifies for compensation.

**Parameters:**
- `flight-code`: Flight identifier
- `departure-time`: Scheduled departure timestamp

**Returns:** Boolean indicating eligibility

#### get-policy
Retrieves complete policy information.

**Parameters:**
- `policy-id`: Unique policy identifier
- `flight-code`: Flight identifier

**Returns:** Policy data or none

#### get-delay-info
Fetches verified flight delay data.

**Parameters:**
- `flight-code`: Flight identifier
- `departure-time`: Departure timestamp

**Returns:** Delay information or none

#### get-config
Returns current protocol configuration.

**Returns:** Configuration object with admin, oracle, and parameter settings

## Error Codes

- `u100`: ERR-NOT-AUTHORIZED - Caller is not contract administrator
- `u101`: ERR-INVALID-ORACLE - Caller is not authorized oracle
- `u102`: ERR-INVALID-PREMIUM - Calculated premium is invalid or zero
- `u103`: ERR-DUPLICATE-POLICY - Policy already exists
- `u104`: ERR-POLICY-NOT-FOUND - No policy found with given identifier
- `u105`: ERR-POLICY-EXPIRED - Policy is no longer active
- `u106`: ERR-CLAIM-PROCESSED - Claim already processed
- `u107`: ERR-NOT-POLICY-OWNER - Caller is not the policy owner
- `u108`: ERR-INSUFFICIENT-DELAY - Delay does not meet minimum threshold
- `u109`: ERR-UNVERIFIED-DATA - Flight data not verified by oracle
- `u110`: ERR-INVALID-DEPARTURE - Departure time is invalid or in the past
- `u111`: ERR-INVALID-CONFIG - Configuration parameter out of range
- `u112`: ERR-INVALID-FLIGHT-CODE - Flight code format invalid
- `u113`: ERR-DELAY-TOO-LONG - Delay exceeds maximum coverage
- `u114`: ERR-INVALID-TIMESTAMP - Timestamp value is invalid or zero

## Usage Example

### Purchasing Insurance

```clarity
(contract-call? .flightshield buy-insurance 
  "AA123" 
  u1000000 
  u50000000)
```

This purchases insurance for flight AA123 with a ticket price of 500 STX, scheduled to depart at block height 1000000.

### Claiming Payout

```clarity
(contract-call? .flightshield claim-payout 
  u1 
  "AA123")
```

This processes a claim for policy ID 1 on flight AA123.

### Oracle Reporting

```clarity
(contract-call? .flightshield report-delay 
  "AA123" 
  u1000100 
  u75)
```

Oracle reports that flight AA123 departed 75 minutes late.

## Security Considerations

1. **Oracle Trust**: The system relies on a single trusted oracle. Consider implementing multi-oracle consensus for production use.
2. **Admin Privileges**: The contract administrator has significant control. Consider implementing timelocks or multi-signature requirements.
3. **Premium Custody**: All premiums are held in the contract. Ensure adequate liquidity for payouts.
4. **Block Height vs Timestamp**: The contract uses block height for time comparison, which may not align with real-world timestamps.