;; RideShareEarnings Smart Contract
;; A contract for managing ride earnings between passengers and drivers

;; Constants
(define-constant service-administrator tx-sender)
(define-constant err-admin-required (err u400))
(define-constant err-driver-not-found (err u401))
(define-constant err-unauthorized-access (err u402))
(define-constant err-invalid-fare (err u403))
(define-constant err-insufficient-credits (err u404))
(define-constant err-duplicate-record (err u405))
(define-constant err-invalid-trip-time (err u406))
(define-constant err-transfer-failed (err u407))

;; Data Variables
(define-data-var service-active bool true)

;; Data Maps
(define-map drivers
    { driver: principal }
    {
        passenger: principal,
        per-mile-rate: uint,
        total-miles-driven: uint,
        total-earnings-accumulated: uint,
        last-payout-height: uint,
        driver-active: bool
    }
)

(define-map ride-trips
    { driver: principal, trip-id: uint }
    {
        trip-start-block: uint,
        trip-end-block: uint,
        miles-traveled: uint,
        fare-earned: uint,
        fare-paid: bool
    }
)

(define-map passenger-credits
    { passenger: principal }
    { credit-balance: uint }
)

(define-map driver-trip-tracker
    { driver: principal }
    { trip-counter: uint }
)

;; Private Functions
(define-private (get-trip-counter (driver principal))
    (default-to u0 (get trip-counter (map-get? driver-trip-tracker { driver: driver })))
)

(define-private (increment-trip-counter (driver principal))
    (let ((current-counter (get-trip-counter driver)))
        (map-set driver-trip-tracker 
            { driver: driver } 
            { trip-counter: (+ current-counter u1) }
        )
        (+ current-counter u1)
    )
)

;; Read-only Functions
(define-read-only (get-driver-profile (driver principal))
    (map-get? drivers { driver: driver })
)

(define-read-only (get-trip-info (driver principal) (trip-id uint))
    (map-get? ride-trips { driver: driver, trip-id: trip-id })
)

(define-read-only (get-passenger-credits (passenger principal))
    (default-to u0 (get credit-balance (map-get? passenger-credits { passenger: passenger })))
)

(define-read-only (is-service-active)
    (var-get service-active)
)

(define-read-only (calculate-trip-fare (per-mile-rate uint) (miles uint))
    (* per-mile-rate miles)
)

;; Public Functions

;; Register a new driver
(define-public (register-driver (driver principal) (per-mile-rate uint))
    (let ((passenger tx-sender))
        (asserts! (var-get service-active) err-driver-not-found)
        (asserts! (> per-mile-rate u0) err-invalid-fare)
        (asserts! (is-none (map-get? drivers { driver: driver })) err-duplicate-record)
        
        (map-set drivers
            { driver: driver }
            {
                passenger: passenger,
                per-mile-rate: per-mile-rate,
                total-miles-driven: u0,
                total-earnings-accumulated: u0,
                last-payout-height: stacks-block-height,
                driver-active: true
            }
        )
        (ok true)
    )
)

;; Update driver per-mile rate (passenger only)
(define-public (update-mile-rate (driver principal) (new-rate uint))
    (let ((driver-profile (unwrap! (map-get? drivers { driver: driver }) err-driver-not-found)))
        (asserts! (var-get service-active) err-driver-not-found)
        (asserts! (is-eq tx-sender (get passenger driver-profile)) err-unauthorized-access)
        (asserts! (> new-rate u0) err-invalid-fare)
        
        (map-set drivers
            { driver: driver }
            (merge driver-profile { per-mile-rate: new-rate })
        )
        (ok true)
    )
)

;; Log completed trip miles
(define-public (log-trip-miles (miles uint))
    (let (
        (driver tx-sender)
        (driver-profile (unwrap! (map-get? drivers { driver: driver }) err-driver-not-found))
        (trip-id (increment-trip-counter driver))
        (fare-earned (calculate-trip-fare (get per-mile-rate driver-profile) miles))
    )
        (asserts! (var-get service-active) err-driver-not-found)
        (asserts! (get driver-active driver-profile) err-unauthorized-access)
        (asserts! (> miles u0) err-invalid-trip-time)
        
        ;; Create trip record
        (map-set ride-trips
            { driver: driver, trip-id: trip-id }
            {
                trip-start-block: stacks-block-height,
                trip-end-block: stacks-block-height,
                miles-traveled: miles,
                fare-earned: fare-earned,
                fare-paid: false
            }
        )
        
        ;; Update driver totals
        (map-set drivers
            { driver: driver }
            (merge driver-profile {
                total-miles-driven: (+ (get total-miles-driven driver-profile) miles)
            })
        )
        
        (ok trip-id)
    )
)

;; Load passenger credits
(define-public (load-credits (amount uint))
    (let ((passenger tx-sender))
        (asserts! (var-get service-active) err-driver-not-found)
        (asserts! (> amount u0) err-invalid-fare)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Update passenger credits
        (let ((current-balance (get-passenger-credits passenger)))
            (map-set passenger-credits
                { passenger: passenger }
                { credit-balance: (+ current-balance amount) }
            )
        )
        (ok true)
    )
)

;; Pay driver for specific trip
(define-public (pay-trip-fare (driver principal) (trip-id uint))
    (let (
        (passenger tx-sender)
        (driver-profile (unwrap! (map-get? drivers { driver: driver }) err-driver-not-found))
        (trip-info (unwrap! (map-get? ride-trips { driver: driver, trip-id: trip-id }) err-driver-not-found))
        (current-balance (get-passenger-credits passenger))
        (fare-amount (get fare-earned trip-info))
    )
        (asserts! (var-get service-active) err-driver-not-found)
        (asserts! (is-eq passenger (get passenger driver-profile)) err-unauthorized-access)
        (asserts! (not (get fare-paid trip-info)) err-duplicate-record)
        (asserts! (>= current-balance fare-amount) err-insufficient-credits)
        
        ;; Transfer payment to driver
        (try! (as-contract (stx-transfer? fare-amount tx-sender driver)))
        
        ;; Update passenger credits
        (map-set passenger-credits
            { passenger: passenger }
            { credit-balance: (- current-balance fare-amount) }
        )
        
        ;; Mark trip as paid
        (map-set ride-trips
            { driver: driver, trip-id: trip-id }
            (merge trip-info { fare-paid: true })
        )
        
        ;; Update driver earnings
        (map-set drivers
            { driver: driver }
            (merge driver-profile {
                total-earnings-accumulated: (+ (get total-earnings-accumulated driver-profile) fare-amount),
                last-payout-height: stacks-block-height
            })
        )
        
        (ok true)
    )
)

;; Suspend driver (passenger only)
(define-public (suspend-driver (driver principal))
    (let ((driver-profile (unwrap! (map-get? drivers { driver: driver }) err-driver-not-found)))
        (asserts! (var-get service-active) err-driver-not-found)
        (asserts! (is-eq tx-sender (get passenger driver-profile)) err-unauthorized-access)
        
        (map-set drivers
            { driver: driver }
            (merge driver-profile { driver-active: false })
        )
        (ok true)
    )
)

;; Reactivate driver (passenger only)
(define-public (reactivate-driver (driver principal))
    (let ((driver-profile (unwrap! (map-get? drivers { driver: driver }) err-driver-not-found)))
        (asserts! (var-get service-active) err-driver-not-found)
        (asserts! (is-eq tx-sender (get passenger driver-profile)) err-unauthorized-access)
        
        (map-set drivers
            { driver: driver }
            (merge driver-profile { driver-active: true })
        )
        (ok true)
    )
)

;; Withdraw passenger credits (passenger only)
(define-public (withdraw-credits (amount uint))
    (let (
        (passenger tx-sender)
        (available-balance (get-passenger-credits passenger))
    )
        (asserts! (var-get service-active) err-driver-not-found)
        (asserts! (> amount u0) err-invalid-fare)
        (asserts! (>= available-balance amount) err-insufficient-credits)
        
        ;; Transfer STX back to passenger
        (try! (as-contract (stx-transfer? amount tx-sender passenger)))
        
        ;; Update credits
        (map-set passenger-credits
            { passenger: passenger }
            { credit-balance: (- available-balance amount) }
        )
        (ok true)
    )
)

;; Emergency functions (service administrator only)
(define-public (suspend-service)
    (begin
        (asserts! (is-eq tx-sender service-administrator) err-admin-required)
        (var-set service-active false)
        (ok true)
    )
)

(define-public (resume-service)
    (begin
        (asserts! (is-eq tx-sender service-administrator) err-admin-required)
        (var-set service-active true)
        (ok true)
    )
)