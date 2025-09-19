;; Smart Grid Billing Contract
;; A comprehensive smart contract for managing smart grid energy billing and payments

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-funds (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-meter-already-exists (err u104))
(define-constant err-meter-not-active (err u105))
(define-constant err-payment-failed (err u106))
(define-constant err-invalid-rate (err u107))
(define-constant err-unauthorized (err u108))
(define-constant err-billing-period-active (err u109))
(define-constant err-no-outstanding-balance (err u110))
(define-constant err-invalid-input (err u111))
(define-constant err-invalid-principal (err u112))

;; Input validation constants
(define-constant max-location-length u100)
(define-constant max-meter-type-length u20)
(define-constant max-reading-type-length u10)
(define-constant max-consumption-value u1000000000) ;; 1 billion milli-kWh max
(define-constant max-rate-value u1000000) ;; 1 STX max rate
(define-constant max-period-value u1000000) ;; Maximum billing period

;; Data Variables
(define-data-var base-rate uint u50) ;; Base rate per kWh in micro-STX (0.00005 STX)
(define-data-var peak-rate uint u75) ;; Peak hour rate per kWh in micro-STX
(define-data-var off-peak-rate uint u25) ;; Off-peak rate per kWh in micro-STX
(define-data-var grid-fee uint u1000000) ;; Monthly grid maintenance fee in micro-STX (1 STX)
(define-data-var total-grid-revenue uint u0)
(define-data-var next-meter-id uint u1)
(define-data-var billing-period uint u2160) ;; ~30 days in blocks (assuming 10-min blocks)

;; Data Maps
(define-map smart-meters
    { meter-id: uint }
    {
        owner: principal,
        location: (string-ascii 100),
        is-active: bool,
        installation-block: uint,
        total-consumption: uint, ;; Total kWh consumed (in milli-kWh for precision)
        last-reading-block: uint,
        meter-type: (string-ascii 20) ;; "residential", "commercial", "industrial"
    }
)

(define-map billing-records
    { meter-id: uint, billing-period: uint }
    {
        start-block: uint,
        end-block: uint,
        energy-consumed: uint, ;; kWh consumed in this period (milli-kWh)
        peak-consumption: uint, ;; Peak hours consumption
        off-peak-consumption: uint, ;; Off-peak consumption
        base-consumption: uint, ;; Regular hours consumption
        total-amount: uint, ;; Total bill amount in micro-STX
        grid-fee: uint, ;; Grid maintenance fee
        is-paid: bool,
        payment-block: (optional uint)
    }
)

(define-map meter-balances
    { meter-id: uint }
    {
        outstanding-balance: uint,
        credit-balance: uint,
        last-payment-block: uint,
        payment-history-count: uint
    }
)

(define-map energy-readings
    { meter-id: uint, reading-block: uint }
    {
        reading-value: uint, ;; Cumulative reading in milli-kWh
        reading-type: (string-ascii 10), ;; "manual", "auto", "estimated"
        validator: (optional principal),
        timestamp: uint
    }
)

(define-map authorized-validators
    { validator: principal }
    { is-active: bool, validation-count: uint }
)

(define-map grid-statistics
    { period: uint }
    {
        total-consumption: uint,
        total-revenue: uint,
        active-meters: uint,
        peak-demand: uint
    }
)

;; Input validation functions
(define-private (is-valid-principal (p principal))
    (not (is-eq p 'SP000000000000000000002Q6VF78))
)

(define-private (is-valid-location (location (string-ascii 100)))
    (and (> (len location) u0) (<= (len location) max-location-length))
)

(define-private (is-valid-meter-type (meter-type (string-ascii 20)))
    (and (> (len meter-type) u0) (<= (len meter-type) max-meter-type-length))
)

(define-private (is-valid-reading-type (reading-type (string-ascii 10)))
    (and (> (len reading-type) u0) (<= (len reading-type) max-reading-type-length))
)

(define-private (is-valid-consumption (consumption uint))
    (and (>= consumption u0) (<= consumption max-consumption-value))
)

(define-private (is-valid-rate (rate uint))
    (and (> rate u0) (<= rate max-rate-value))
)

(define-private (is-valid-period (period uint))
    (and (> period u0) (<= period max-period-value))
)

(define-private (is-valid-meter-id (meter-id uint))
    (and (> meter-id u0) (< meter-id (var-get next-meter-id)))
)

;; Read-only functions
(define-read-only (get-contract-owner)
    contract-owner
)

(define-read-only (get-base-rate)
    (var-get base-rate)
)

(define-read-only (get-rates)
    {
        base-rate: (var-get base-rate),
        peak-rate: (var-get peak-rate),
        off-peak-rate: (var-get off-peak-rate),
        grid-fee: (var-get grid-fee)
    }
)

(define-read-only (get-smart-meter (meter-id uint))
    (map-get? smart-meters { meter-id: meter-id })
)

(define-read-only (get-meter-balance (meter-id uint))
    (map-get? meter-balances { meter-id: meter-id })
)

(define-read-only (get-billing-record (meter-id uint) (period uint))
    (map-get? billing-records { meter-id: meter-id, billing-period: period })
)

(define-read-only (get-energy-reading (meter-id uint) (reading-block uint))
    (map-get? energy-readings { meter-id: meter-id, reading-block: reading-block })
)

(define-read-only (get-total-grid-revenue)
    (var-get total-grid-revenue)
)

(define-read-only (is-validator-authorized (validator principal))
    (default-to false (get is-active (map-get? authorized-validators { validator: validator })))
)

(define-read-only (calculate-bill-amount (energy-consumed uint) (peak-consumption uint) (off-peak-consumption uint) (base-consumption uint))
    (let
        (
            (peak-cost (* peak-consumption (var-get peak-rate)))
            (off-peak-cost (* off-peak-consumption (var-get off-peak-rate)))
            (base-cost (* base-consumption (var-get base-rate)))
            (total-energy-cost (+ peak-cost (+ off-peak-cost base-cost)))
            (maintenance-fee (var-get grid-fee))
        )
        (+ total-energy-cost maintenance-fee)
    )
)

(define-read-only (get-current-billing-period)
    (/ stacks-block-height (var-get billing-period))
)

(define-read-only (get-grid-statistics (period uint))
    (map-get? grid-statistics { period: period })
)

;; Private functions
(define-private (is-contract-owner)
    (is-eq tx-sender contract-owner)
)

(define-private (meter-exists (meter-id uint))
    (is-some (map-get? smart-meters { meter-id: meter-id }))
)

(define-private (is-meter-owner (meter-id uint) (caller principal))
    (match (map-get? smart-meters { meter-id: meter-id })
        meter (is-eq (get owner meter) caller)
        false
    )
)

(define-private (is-meter-active (meter-id uint))
    (match (map-get? smart-meters { meter-id: meter-id })
        meter (get is-active meter)
        false
    )
)

(define-private (update-grid-statistics (period uint) (consumption uint) (revenue uint))
    (let
        (
            (current-stats (default-to 
                { total-consumption: u0, total-revenue: u0, active-meters: u0, peak-demand: u0 }
                (map-get? grid-statistics { period: period })
            ))
            (new-consumption (+ (get total-consumption current-stats) consumption))
            (new-revenue (+ (get total-revenue current-stats) revenue))
        )
        (map-set grid-statistics 
            { period: period }
            (merge current-stats {
                total-consumption: new-consumption,
                total-revenue: new-revenue
            })
        )
    )
)

;; Public functions

;; Owner-only functions
(define-public (set-rates (new-base-rate uint) (new-peak-rate uint) (new-off-peak-rate uint))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (is-valid-rate new-base-rate) err-invalid-rate)
        (asserts! (is-valid-rate new-peak-rate) err-invalid-rate)
        (asserts! (is-valid-rate new-off-peak-rate) err-invalid-rate)
        (var-set base-rate new-base-rate)
        (var-set peak-rate new-peak-rate)
        (var-set off-peak-rate new-off-peak-rate)
        (ok true)
    )
)

(define-public (set-grid-fee (new-fee uint))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (is-valid-rate new-fee) err-invalid-amount)
        (var-set grid-fee new-fee)
        (ok true)
    )
)

(define-public (set-billing-period (new-period uint))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (is-valid-period new-period) err-invalid-amount)
        (var-set billing-period new-period)
        (ok true)
    )
)

(define-public (authorize-validator (validator principal))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (is-valid-principal validator) err-invalid-principal)
        (map-set authorized-validators 
            { validator: validator }
            { is-active: true, validation-count: u0 }
        )
        (ok true)
    )
)

(define-public (deauthorize-validator (validator principal))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (is-valid-principal validator) err-invalid-principal)
        (map-set authorized-validators 
            { validator: validator }
            { is-active: false, validation-count: u0 }
        )
        (ok true)
    )
)

;; Meter management functions
(define-public (register-smart-meter (owner principal) (location (string-ascii 100)) (meter-type (string-ascii 20)))
    (let
        (
            (meter-id (var-get next-meter-id))
        )
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (is-valid-principal owner) err-invalid-principal)
        (asserts! (is-valid-location location) err-invalid-input)
        (asserts! (is-valid-meter-type meter-type) err-invalid-input)
        
        (map-set smart-meters
            { meter-id: meter-id }
            {
                owner: owner,
                location: location,
                is-active: true,
                installation-block: stacks-block-height,
                total-consumption: u0,
                last-reading-block: u0,
                meter-type: meter-type
            }
        )
        (map-set meter-balances
            { meter-id: meter-id }
            {
                outstanding-balance: u0,
                credit-balance: u0,
                last-payment-block: u0,
                payment-history-count: u0
            }
        )
        (var-set next-meter-id (+ meter-id u1))
        (ok meter-id)
    )
)

(define-public (deactivate-meter (meter-id uint))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (is-valid-meter-id meter-id) err-invalid-input)
        (asserts! (meter-exists meter-id) err-not-found)
        (map-set smart-meters
            { meter-id: meter-id }
            (merge (unwrap! (map-get? smart-meters { meter-id: meter-id }) err-not-found)
                   { is-active: false }
            )
        )
        (ok true)
    )
)

(define-public (reactivate-meter (meter-id uint))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (is-valid-meter-id meter-id) err-invalid-input)
        (asserts! (meter-exists meter-id) err-not-found)
        (map-set smart-meters
            { meter-id: meter-id }
            (merge (unwrap! (map-get? smart-meters { meter-id: meter-id }) err-not-found)
                   { is-active: true }
            )
        )
        (ok true)
    )
)

;; Energy reading functions
(define-public (submit-energy-reading (meter-id uint) (reading-value uint) (reading-type (string-ascii 10)))
    (let
        (
            (meter (unwrap! (map-get? smart-meters { meter-id: meter-id }) err-not-found))
            (is-authorized-validator (is-validator-authorized tx-sender))
            (is-owner (is-meter-owner meter-id tx-sender))
            (is-contract-admin (is-contract-owner))
        )
        (asserts! (is-valid-meter-id meter-id) err-invalid-input)
        (asserts! (is-valid-consumption reading-value) err-invalid-amount)
        (asserts! (is-valid-reading-type reading-type) err-invalid-input)
        (asserts! (or is-authorized-validator is-owner is-contract-admin) err-unauthorized)
        (asserts! (get is-active meter) err-meter-not-active)
        (asserts! (> reading-value (get total-consumption meter)) err-invalid-amount)
        
        ;; Update meter with new reading
        (map-set smart-meters
            { meter-id: meter-id }
            (merge meter {
                total-consumption: reading-value,
                last-reading-block: stacks-block-height
            })
        )
        
        ;; Store the reading record
        (map-set energy-readings
            { meter-id: meter-id, reading-block: stacks-block-height }
            {
                reading-value: reading-value,
                reading-type: reading-type,
                validator: (if is-authorized-validator (some tx-sender) none),
                timestamp: stacks-block-height
            }
        )
        
        ;; Update validator count if applicable
        (if is-authorized-validator
            (let
                (
                    (validator-info (unwrap! (map-get? authorized-validators { validator: tx-sender }) err-not-found))
                )
                (map-set authorized-validators
                    { validator: tx-sender }
                    (merge validator-info {
                        validation-count: (+ (get validation-count validator-info) u1)
                    })
                )
            )
            true
        )
        
        (ok true)
    )
)

;; Private helper function for safe consumption validation
(define-private (validate-and-get-consumption (consumption uint))
    (if (is-valid-consumption consumption) 
        consumption 
        u0)
)

;; Billing functions
(define-public (generate-bill (meter-id uint) (period uint) (peak-consumption uint) (off-peak-consumption uint) (base-consumption uint))
    (begin
        ;; Validate all inputs first
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (is-valid-meter-id meter-id) err-invalid-input)
        (asserts! (is-valid-period period) err-invalid-input)
        (asserts! (is-valid-consumption peak-consumption) err-invalid-amount)
        (asserts! (is-valid-consumption off-peak-consumption) err-invalid-amount)
        (asserts! (is-valid-consumption base-consumption) err-invalid-amount)
        
        ;; Process with validated inputs
        (let
            (
                (meter (unwrap! (map-get? smart-meters { meter-id: meter-id }) err-not-found))
                (validated-peak (validate-and-get-consumption peak-consumption))
                (validated-off-peak (validate-and-get-consumption off-peak-consumption))
                (validated-base (validate-and-get-consumption base-consumption))
                (total-consumption (+ validated-peak (+ validated-off-peak validated-base)))
                (bill-amount (calculate-bill-amount total-consumption validated-peak validated-off-peak validated-base))
                (current-period (get-current-billing-period))
                (start-block (* period (var-get billing-period)))
                (end-block (+ start-block (var-get billing-period)))
            )
            (asserts! (get is-active meter) err-meter-not-active)
            (asserts! (<= period current-period) err-invalid-amount)
            (asserts! (is-none (map-get? billing-records { meter-id: meter-id, billing-period: period })) err-billing-period-active)
            
            ;; Create billing record
            (map-set billing-records
                { meter-id: meter-id, billing-period: period }
                {
                    start-block: start-block,
                    end-block: end-block,
                    energy-consumed: total-consumption,
                    peak-consumption: validated-peak,
                    off-peak-consumption: validated-off-peak,
                    base-consumption: validated-base,
                    total-amount: bill-amount,
                    grid-fee: (var-get grid-fee),
                    is-paid: false,
                    payment-block: none
                }
            )
            
            ;; Update meter balance
            (let
                (
                    (current-balance (default-to 
                        { outstanding-balance: u0, credit-balance: u0, last-payment-block: u0, payment-history-count: u0 }
                        (map-get? meter-balances { meter-id: meter-id })
                    ))
                )
                (map-set meter-balances
                    { meter-id: meter-id }
                    (merge current-balance {
                        outstanding-balance: (+ (get outstanding-balance current-balance) bill-amount)
                    })
                )
            )
            
            ;; Update grid statistics
            (update-grid-statistics period total-consumption bill-amount)
            
            (ok bill-amount)
        )
    )
)

;; Payment functions
(define-public (pay-bill (meter-id uint) (validated-period uint))
    (let
        (
            (meter (unwrap! (map-get? smart-meters { meter-id: meter-id }) err-not-found))
            (billing-record (unwrap! (map-get? billing-records { meter-id: meter-id, billing-period: validated-period }) err-not-found))
            (meter-balance (unwrap! (map-get? meter-balances { meter-id: meter-id }) err-not-found))
            (bill-amount (get total-amount billing-record))
        )
        (asserts! (is-valid-meter-id meter-id) err-invalid-input)
        (asserts! (is-valid-period validated-period) err-invalid-input)
        (asserts! (is-meter-owner meter-id tx-sender) err-unauthorized)
        (asserts! (not (get is-paid billing-record)) err-no-outstanding-balance)
        (asserts! (>= (get outstanding-balance meter-balance) bill-amount) err-insufficient-funds)
        
        ;; Process payment
        (try! (stx-transfer? bill-amount tx-sender contract-owner))
        
        ;; Update billing record
        (map-set billing-records
            { meter-id: meter-id, billing-period: validated-period }
            (merge billing-record {
                is-paid: true,
                payment-block: (some stacks-block-height)
            })
        )
        
        ;; Update meter balance
        (map-set meter-balances
            { meter-id: meter-id }
            (merge meter-balance {
                outstanding-balance: (- (get outstanding-balance meter-balance) bill-amount),
                last-payment-block: stacks-block-height,
                payment-history-count: (+ (get payment-history-count meter-balance) u1)
            })
        )
        
        ;; Update total grid revenue
        (var-set total-grid-revenue (+ (var-get total-grid-revenue) bill-amount))
        
        (ok true)
    )
)

(define-public (add-credit (meter-id uint) (amount uint))
    (let
        (
            (meter-balance (unwrap! (map-get? meter-balances { meter-id: meter-id }) err-not-found))
        )
        (asserts! (is-valid-meter-id meter-id) err-invalid-input)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (is-meter-owner meter-id tx-sender) err-unauthorized)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender contract-owner))
        
        ;; Update credit balance
        (map-set meter-balances
            { meter-id: meter-id }
            (merge meter-balance {
                credit-balance: (+ (get credit-balance meter-balance) amount)
            })
        )
        
        (ok true)
    )
)

;; Emergency functions
(define-public (emergency-shutdown)
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        ;; In a real implementation, this would disable all contract functions
        ;; For now, we'll just return success
        (ok true)
    )
)

(define-public (withdraw-revenue (amount uint))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (<= amount (var-get total-grid-revenue)) err-insufficient-funds)
        (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
        (var-set total-grid-revenue (- (var-get total-grid-revenue) amount))
        (ok true)
    )
)