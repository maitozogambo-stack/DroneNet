;; DroneNet - Blockchain Drone Flight Registry Smart Contract
;; A comprehensive system for managing drone registrations, flight plans, and compliance

;; ===========================================
;; ERROR CODES
;; ===========================================

(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-DRONE-NOT-FOUND (err u101))
(define-constant ERR-FLIGHT-NOT-FOUND (err u102))
(define-constant ERR-INVALID-COORDINATES (err u103))
(define-constant ERR-INVALID-TIME (err u104))
(define-constant ERR-FLIGHT-ALREADY-ACTIVE (err u105))
(define-constant ERR-NO-FLY-ZONE (err u106))
(define-constant ERR-DRONE-NOT-CERTIFIED (err u107))
(define-constant ERR-FLIGHT-NOT-ACTIVE (err u108))
(define-constant ERR-INVALID-STATUS (err u109))
(define-constant ERR-ZONE-EXISTS (err u110))
(define-constant ERR-INVALID-ALTITUDE (err u111))
(define-constant ERR-INVALID-SPEED (err u112))

;; ===========================================
;; DATA VARIABLES
;; ===========================================

(define-data-var contract-owner principal tx-sender)
(define-data-var next-drone-id uint u1)
(define-data-var next-flight-id uint u1)
(define-data-var next-zone-id uint u1)
(define-data-var total-registered-drones uint u0)
(define-data-var total-flights-planned uint u0)
(define-data-var total-active-flights uint u0)

;; ===========================================
;; DATA MAPS
;; ===========================================

;; Drone registration data
(define-map drones uint {
    operator: principal,
    model: (string-ascii 50),
    max-altitude: uint,
    max-speed: uint,
    registration-time: uint,
    is-certified: bool,
    total-flights: uint,
    last-maintenance: uint
})

;; Flight plan data
(define-map flights uint {
    drone-id: uint,
    operator: principal,
    origin-lat: int,
    origin-lon: int,
    dest-lat: int,
    dest-lon: int,
    departure-time: uint,
    arrival-time: uint,
    duration: uint,
    altitude: uint,
    status: (string-ascii 20),
    created-time: uint,
    weather-cleared: bool
})

;; No-fly zones
(define-map no-fly-zones uint {
    name: (string-ascii 50),
    center-lat: int,
    center-lon: int,
    radius: uint,
    zone-type: (string-ascii 20),
    is-active: bool,
    created-by: principal
})

;; Operator certifications
(define-map operator-certifications principal {
    certification-level: uint,
    issued-date: uint,
    expiry-date: uint,
    total-flight-hours: uint,
    violations: uint,
    is-valid: bool
})

;; Flight incidents
(define-map flight-incidents uint {
    flight-id: uint,
    incident-type: (string-ascii 30),
    description: (string-ascii 200),
    severity: uint,
    reported-by: principal,
    timestamp: uint,
    resolved: bool
})

;; Emergency contacts for operators
(define-map emergency-contacts principal {
    name: (string-ascii 50),
    phone: (string-ascii 20),
    email: (string-ascii 50)
})

;; ===========================================
;; PRIVATE FUNCTIONS
;; ===========================================

;; Check if coordinates are within valid range
(define-private (is-valid-coordinates (lat int) (lon int))
    (and 
        (>= lat -900000000)  ;; -90 degrees * 10^7
        (<= lat 900000000)   ;; 90 degrees * 10^7
        (>= lon -1800000000) ;; -180 degrees * 10^7
        (<= lon 1800000000)  ;; 180 degrees * 10^7
    )
)

;; Calculate distance between two points (simplified)
(define-private (calculate-distance (lat1 int) (lon1 int) (lat2 int) (lon2 int))
    (let (
        (lat-diff (if (>= lat1 lat2) (- lat1 lat2) (- lat2 lat1)))
        (lon-diff (if (>= lon1 lon2) (- lon1 lon2) (- lon2 lon1)))
        (lat-diff-abs (if (>= lat-diff 0) lat-diff (- 0 lat-diff)))
        (lon-diff-abs (if (>= lon-diff 0) lon-diff (- 0 lon-diff)))
    )
        ;; Simplified distance calculation (not geographically accurate) - return as uint
        (to-uint (+ (* lat-diff-abs lat-diff-abs) (* lon-diff-abs lon-diff-abs)))
    )
)

;; Check if location is in no-fly zone (simplified - checks first 5 zones)
(define-private (is-in-no-fly-zone (lat int) (lon int))
    (or
        (check-single-zone lat lon u1)
        (check-single-zone lat lon u2)
        (check-single-zone lat lon u3)
        (check-single-zone lat lon u4)
        (check-single-zone lat lon u5)
    )
)

;; Helper function for checking a single zone
(define-private (check-single-zone (lat int) (lon int) (zone-id uint))
    (match (map-get? no-fly-zones zone-id)
        zone-data
            (if (get is-active zone-data)
                (let (
                    (distance (calculate-distance 
                        (get center-lat zone-data)
                        (get center-lon zone-data)
                        lat
                        lon
                    ))
                    (radius-squared (* (get radius zone-data) (get radius zone-data)))
                )
                    (<= distance radius-squared)
                )
                false
            )
        false
    )
)

;; Validate flight time
(define-private (is-valid-flight-time (departure uint) (duration uint))
    (and 
        (> departure stacks-block-height)
        (> duration u0)
        (< duration u86400)  ;; Max 24 hours
    )
)

;; ===========================================
;; PUBLIC FUNCTIONS - DRONE MANAGEMENT
;; ===========================================

;; Register a new drone
(define-public (register-drone (model (string-ascii 50)) (max-altitude uint) (max-speed uint))
    (let (
        (drone-id (var-get next-drone-id))
        (current-time stacks-block-height)
    )
        (asserts! (<= max-altitude u5000) ERR-INVALID-ALTITUDE)  ;; Max 5000 feet
        (asserts! (<= max-speed u100) ERR-INVALID-SPEED)         ;; Max 100 mph
        
        (map-set drones drone-id {
            operator: tx-sender,
            model: model,
            max-altitude: max-altitude,
            max-speed: max-speed,
            registration-time: current-time,
            is-certified: false,
            total-flights: u0,
            last-maintenance: current-time
        })
        
        (var-set next-drone-id (+ drone-id u1))
        (var-set total-registered-drones (+ (var-get total-registered-drones) u1))
        
        (ok drone-id)
    )
)

;; Certify a drone for flight operations
(define-public (certify-drone (drone-id uint))
    (let (
        (drone-data (unwrap! (map-get? drones drone-id) ERR-DRONE-NOT-FOUND))
    )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        
        (map-set drones drone-id 
            (merge drone-data { is-certified: true })
        )
        
        (ok true)
    )
)

;; Update drone maintenance record
(define-public (update-maintenance (drone-id uint))
    (let (
        (drone-data (unwrap! (map-get? drones drone-id) ERR-DRONE-NOT-FOUND))
    )
        (asserts! (is-eq tx-sender (get operator drone-data)) ERR-NOT-AUTHORIZED)
        
        (map-set drones drone-id 
            (merge drone-data { last-maintenance: stacks-block-height })
        )
        
        (ok true)
    )
)

;; ===========================================
;; PUBLIC FUNCTIONS - FLIGHT PLANNING
;; ===========================================

;; Plan a new flight
(define-public (plan-flight (drone-id uint) (origin-lat int) (origin-lon int) 
                           (dest-lat int) (dest-lon int) (departure-time uint) (duration uint) (altitude uint))
    (let (
        (flight-id (var-get next-flight-id))
        (drone-data (unwrap! (map-get? drones drone-id) ERR-DRONE-NOT-FOUND))
        (arrival-time (+ departure-time duration))
    )
        ;; Validation checks
        (asserts! (is-eq tx-sender (get operator drone-data)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-certified drone-data) ERR-DRONE-NOT-CERTIFIED)
        (asserts! (is-valid-coordinates origin-lat origin-lon) ERR-INVALID-COORDINATES)
        (asserts! (is-valid-coordinates dest-lat dest-lon) ERR-INVALID-COORDINATES)
        (asserts! (is-valid-flight-time departure-time duration) ERR-INVALID-TIME)
        (asserts! (<= altitude (get max-altitude drone-data)) ERR-INVALID-ALTITUDE)
        
        ;; Create flight record
        (map-set flights flight-id {
            drone-id: drone-id,
            operator: tx-sender,
            origin-lat: origin-lat,
            origin-lon: origin-lon,
            dest-lat: dest-lat,
            dest-lon: dest-lon,
            departure-time: departure-time,
            arrival-time: arrival-time,
            duration: duration,
            altitude: altitude,
            status: "planned",
            created-time: stacks-block-height,
            weather-cleared: false
        })
        
        ;; Update counters
        (var-set next-flight-id (+ flight-id u1))
        (var-set total-flights-planned (+ (var-get total-flights-planned) u1))
        
        (ok flight-id)
    )
)

;; Activate a planned flight
(define-public (activate-flight (flight-id uint))
    (let (
        (flight-data (unwrap! (map-get? flights flight-id) ERR-FLIGHT-NOT-FOUND))
    )
        (asserts! (is-eq tx-sender (get operator flight-data)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status flight-data) "planned") ERR-FLIGHT-ALREADY-ACTIVE)
        
        (map-set flights flight-id 
            (merge flight-data { status: "active" })
        )
        
        (var-set total-active-flights (+ (var-get total-active-flights) u1))
        
        (ok true)
    )
)

;; Complete a flight
(define-public (complete-flight (flight-id uint))
    (let (
        (flight-data (unwrap! (map-get? flights flight-id) ERR-FLIGHT-NOT-FOUND))
        (drone-data (unwrap! (map-get? drones (get drone-id flight-data)) ERR-DRONE-NOT-FOUND))
    )
        (asserts! (is-eq tx-sender (get operator flight-data)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status flight-data) "active") ERR-FLIGHT-NOT-ACTIVE)
        
        ;; Update flight status
        (map-set flights flight-id 
            (merge flight-data { status: "completed" })
        )
        
        ;; Update drone flight count
        (map-set drones (get drone-id flight-data)
            (merge drone-data { total-flights: (+ (get total-flights drone-data) u1) })
        )
        
        (var-set total-active-flights (- (var-get total-active-flights) u1))
        
        (ok true)
    )
)

;; Cancel a flight
(define-public (cancel-flight (flight-id uint))
    (let (
        (flight-data (unwrap! (map-get? flights flight-id) ERR-FLIGHT-NOT-FOUND))
    )
        (asserts! (is-eq tx-sender (get operator flight-data)) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq (get status flight-data) "completed")) ERR-INVALID-STATUS)
        
        (map-set flights flight-id 
            (merge flight-data { status: "cancelled" })
        )
        
        (if (is-eq (get status flight-data) "active")
            (var-set total-active-flights (- (var-get total-active-flights) u1))
            true
        )
        
        (ok true)
    )
)

;; ===========================================
;; PUBLIC FUNCTIONS - ZONE MANAGEMENT
;; ===========================================

;; Create a no-fly zone (admin only)
(define-public (create-no-fly-zone (name (string-ascii 50)) (center-lat int) (center-lon int) 
                                  (radius uint) (zone-type (string-ascii 20)))
    (let (
        (zone-id (var-get next-zone-id))
    )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        (asserts! (is-valid-coordinates center-lat center-lon) ERR-INVALID-COORDINATES)
        
        (map-set no-fly-zones zone-id {
            name: name,
            center-lat: center-lat,
            center-lon: center-lon,
            radius: radius,
            zone-type: zone-type,
            is-active: true,
            created-by: tx-sender
        })
        
        (var-set next-zone-id (+ zone-id u1))
        
        (ok zone-id)
    )
)

;; Toggle no-fly zone status
(define-public (toggle-no-fly-zone (zone-id uint))
    (let (
        (zone-data (unwrap! (map-get? no-fly-zones zone-id) ERR-FLIGHT-NOT-FOUND))
    )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        
        (map-set no-fly-zones zone-id 
            (merge zone-data { is-active: (not (get is-active zone-data)) })
        )
        
        (ok true)
    )
)

;; ===========================================
;; PUBLIC FUNCTIONS - OPERATOR MANAGEMENT
;; ===========================================

;; Issue operator certification
(define-public (issue-certification (operator principal) (level uint) (expiry-date uint))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        
        (map-set operator-certifications operator {
            certification-level: level,
            issued-date: stacks-block-height,
            expiry-date: expiry-date,
            total-flight-hours: u0,
            violations: u0,
            is-valid: true
        })
        
        (ok true)
    )
)

;; Report incident
(define-public (report-incident (flight-id uint) (incident-type (string-ascii 30)) 
                               (description (string-ascii 200)) (severity uint))
    (let (
        (flight-data (unwrap! (map-get? flights flight-id) ERR-FLIGHT-NOT-FOUND))
        (incident-id (var-get next-flight-id))
    )
        (map-set flight-incidents incident-id {
            flight-id: flight-id,
            incident-type: incident-type,
            description: description,
            severity: severity,
            reported-by: tx-sender,
            timestamp: stacks-block-height,
            resolved: false
        })
        
        (ok incident-id)
    )
)

;; ===========================================
;; READ-ONLY FUNCTIONS
;; ===========================================

;; Get drone information
(define-read-only (get-drone-info (drone-id uint))
    (map-get? drones drone-id)
)

;; Get flight information
(define-read-only (get-flight-info (flight-id uint))
    (map-get? flights flight-id)
)

;; Get flight status
(define-read-only (get-flight-status (flight-id uint))
    (match (map-get? flights flight-id)
        flight-data (ok (get status flight-data))
        ERR-FLIGHT-NOT-FOUND
    )
)

;; Get no-fly zone information
(define-read-only (get-no-fly-zone (zone-id uint))
    (map-get? no-fly-zones zone-id)
)

;; Get operator certification
(define-read-only (get-operator-certification (operator principal))
    (map-get? operator-certifications operator)
)

;; Get system statistics
(define-read-only (get-system-stats)
    (ok {
        total-drones: (var-get total-registered-drones),
        total-flights: (var-get total-flights-planned),
        active-flights: (var-get total-active-flights),
        contract-owner: (var-get contract-owner)
    })
)

;; Check if operator is certified
(define-read-only (is-operator-certified (operator principal))
    (match (map-get? operator-certifications operator)
        cert-data (and 
            (get is-valid cert-data)
            (> (get expiry-date cert-data) stacks-block-height)
        )
        false
    )
)

;; Get emergency contact
(define-read-only (get-emergency-contact (operator principal))
    (map-get? emergency-contacts operator)
)

;; ===========================================
;; ADMIN FUNCTIONS
;; ===========================================

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

;; title: drone-registry
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

