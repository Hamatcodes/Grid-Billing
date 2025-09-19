# Smart Grid Billing Contract

A comprehensive smart contract for managing smart grid energy billing and payments on the Stacks blockchain.

## Overview

This smart contract provides a complete solution for managing smart grid energy billing, including meter registration, energy reading submissions, billing calculations, and payment processing. It supports different rate structures for peak, off-peak, and base consumption periods.

## Features

- Smart meter registration and management
- Energy consumption tracking with multiple reading types
- Dynamic billing with peak, off-peak, and base rates
- Automated billing period management
- Payment processing with credit system
- Validator authorization system
- Grid statistics and revenue tracking
- Comprehensive input validation and error handling

## Contract Architecture

### Data Structures

#### Smart Meters
- Unique meter identification
- Owner information and location
- Installation tracking
- Total consumption monitoring
- Meter type classification (residential, commercial, industrial)

#### Billing Records
- Period-based billing with consumption breakdowns
- Peak, off-peak, and base consumption tracking
- Payment status and history
- Grid maintenance fees

#### Energy Readings
- Timestamped consumption readings
- Reading type classification (manual, auto, estimated)
- Validator attribution for quality assurance

### Rate Structure

- **Base Rate**: Standard consumption rate (default: 50 micro-STX per kWh)
- **Peak Rate**: High-demand period rate (default: 75 micro-STX per kWh)
- **Off-Peak Rate**: Low-demand period rate (default: 25 micro-STX per kWh)
- **Grid Fee**: Monthly maintenance fee (default: 1 STX)

## Installation and Deployment

### Prerequisites

- Stacks blockchain node access
- Clarity smart contract deployment tools
- STX tokens for deployment and testing

### Deployment Steps

1. Deploy the contract to the Stacks blockchain
2. Initialize rate structures using owner functions
3. Authorize validators for energy reading verification
4. Begin meter registration and billing operations

## Usage Guide

### For Contract Owners

#### Rate Management
```clarity
;; Set energy rates (in micro-STX per kWh)
(contract-call? .smart-grid-billing set-rates u50 u75 u25)

;; Set monthly grid maintenance fee
(contract-call? .smart-grid-billing set-grid-fee u1000000)

;; Configure billing period (in blocks)
(contract-call? .smart-grid-billing set-billing-period u2160)
```

#### Meter Registration
```clarity
;; Register a new smart meter
(contract-call? .smart-grid-billing register-smart-meter 
    'SP1234567890ABCDEF 
    "123 Main Street, City" 
    "residential")
```

#### Validator Management
```clarity
;; Authorize energy reading validator
(contract-call? .smart-grid-billing authorize-validator 'SP1234567890VALIDATOR)

;; Deauthorize validator
(contract-call? .smart-grid-billing deauthorize-validator 'SP1234567890VALIDATOR)
```

### For Meter Owners and Validators

#### Energy Reading Submission
```clarity
;; Submit energy reading (cumulative consumption in milli-kWh)
(contract-call? .smart-grid-billing submit-energy-reading 
    u1        ;; meter-id
    u150000   ;; reading-value (150 kWh = 150,000 milli-kWh)
    "auto")   ;; reading-type
```

#### Bill Payment
```clarity
;; Pay outstanding bill for specific billing period
(contract-call? .smart-grid-billing pay-bill u1 u25)

;; Add credit to meter account
(contract-call? .smart-grid-billing add-credit u1 u5000000)
```

### For Billing Operations

#### Bill Generation
```clarity
;; Generate bill for specific period with consumption breakdown
(contract-call? .smart-grid-billing generate-bill 
    u1      ;; meter-id
    u25     ;; billing-period
    u30000  ;; peak-consumption (30 kWh)
    u50000  ;; off-peak-consumption (50 kWh)
    u70000) ;; base-consumption (70 kWh)
```

## API Reference

### Read-Only Functions

#### Rate Information
- `get-rates()` - Returns current rate structure
- `get-base-rate()` - Returns base consumption rate
- `get-total-grid-revenue()` - Returns total revenue collected

#### Meter Information
- `get-smart-meter(meter-id)` - Returns meter details
- `get-meter-balance(meter-id)` - Returns balance information
- `get-billing-record(meter-id, period)` - Returns billing record
- `get-energy-reading(meter-id, block)` - Returns specific reading

#### Utility Functions
- `calculate-bill-amount(energy, peak, off-peak, base)` - Calculate bill total
- `get-current-billing-period()` - Returns current billing period
- `is-validator-authorized(validator)` - Check validator status

### Public Functions

#### Owner Functions
- `set-rates(base, peak, off-peak)` - Update energy rates
- `set-grid-fee(fee)` - Update monthly grid fee
- `set-billing-period(period)` - Update billing cycle length
- `authorize-validator(validator)` - Add authorized validator
- `deauthorize-validator(validator)` - Remove validator authorization
- `register-smart-meter(owner, location, type)` - Register new meter
- `deactivate-meter(meter-id)` - Deactivate meter
- `reactivate-meter(meter-id)` - Reactivate meter
- `generate-bill(meter-id, period, peak, off-peak, base)` - Create bill
- `withdraw-revenue(amount)` - Withdraw collected revenue
- `emergency-shutdown()` - Emergency contract shutdown

#### User Functions
- `submit-energy-reading(meter-id, value, type)` - Submit consumption reading
- `pay-bill(meter-id, period)` - Pay outstanding bill
- `add-credit(meter-id, amount)` - Add prepaid credit

## Error Codes

- `u100` - Owner only operation
- `u101` - Resource not found
- `u102` - Insufficient funds
- `u103` - Invalid amount
- `u104` - Meter already exists
- `u105` - Meter not active
- `u106` - Payment failed
- `u107` - Invalid rate
- `u108` - Unauthorized operation
- `u109` - Billing period already active
- `u110` - No outstanding balance
- `u111` - Invalid input parameter
- `u112` - Invalid principal address

## Validation Rules

### Input Constraints
- Location strings: Maximum 100 characters
- Meter types: Maximum 20 characters  
- Reading types: Maximum 10 characters
- Consumption values: Maximum 1 billion milli-kWh
- Rate values: Maximum 1 million micro-STX
- Billing periods: Maximum 1 million blocks

### Business Rules
- Only meter owners can submit readings (unless authorized validator)
- Energy readings must be cumulative and increasing
- Bills can only be generated by contract owner
- Payments require sufficient balance or STX transfer
- Meters must be active for operations