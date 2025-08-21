;; Performance Tracker Contract
;; Tracks performance optimization and maintenance scheduling for industrial automation systems

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-SYSTEM-NOT-FOUND (err u201))
(define-constant ERR-INVALID-INPUT (err u202))
(define-constant ERR-METRIC-NOT-FOUND (err u203))

;; Data Variables
(define-data-var system-counter uint u0)
(define-data-var metric-counter uint u0)

;; Data Maps
(define-map systems
  { system-id: uint }
  {
    name: (string-ascii 100),
    type: (string-ascii 50),
    location: (string-ascii 100),
    operator: principal,
    status: (string-ascii 20),
    efficiency-rating: uint,
    uptime-percentage: uint,
    last-maintenance: uint,
    next-maintenance: uint,
    created-at: uint
  }
)

(define-map performance-metrics
  { system-id: uint, metric-id: uint }
  {
    metric-type: (string-ascii 30),
    value: uint,
    target-value: uint,
    unit: (string-ascii 20),
    timestamp: uint,
    status: (string-ascii 20)
  }
)

(define-map maintenance-schedules
  { system-id: uint, schedule-id: uint }
  {
    maintenance-type: (string-ascii 50),
    scheduled-date: uint,
    estimated-duration: uint,
    priority: (string-ascii 20),
    technician: principal,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map authorized-operators principal bool)

;; Authorization Functions
(define-public (add-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-operators operator true))
  )
)

;; System Management Functions
(define-public (register-system
  (name (string-ascii 100))
  (type (string-ascii 50))
  (location (string-ascii 100))
  (operator principal)
)
  (let
    (
      (system-id (+ (var-get system-counter) u1))
    )
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len type) u0) ERR-INVALID-INPUT)
    (asserts!
      (or
        (is-eq tx-sender CONTRACT-OWNER)
        (default-to false (map-get? authorized-operators tx-sender))
      )
      ERR-NOT-AUTHORIZED
    )

    (map-set systems
      { system-id: system-id }
      {
        name: name,
        type: type,
        location: location,
        operator: operator,
        status: "active",
        efficiency-rating: u0,
        uptime-percentage: u100,
        last-maintenance: u0,
        next-maintenance: u0,
        created-at: block-height
      }
    )

    (var-set system-counter system-id)
    (ok system-id)
  )
)

(define-public (update-system-status
  (system-id uint)
  (new-status (string-ascii 20))
  (efficiency-rating uint)
  (uptime-percentage uint)
)
  (let
    (
      (system (unwrap! (map-get? systems { system-id: system-id }) ERR-SYSTEM-NOT-FOUND))
    )
    (asserts!
      (or
        (is-eq tx-sender CONTRACT-OWNER)
        (is-eq tx-sender (get operator system))
      )
      ERR-NOT-AUTHORIZED
    )
    (asserts! (<= efficiency-rating u100) ERR-INVALID-INPUT)
    (asserts! (<= uptime-percentage u100) ERR-INVALID-INPUT)

    (ok (map-set systems
      { system-id: system-id }
      (merge system {
        status: new-status,
        efficiency-rating: efficiency-rating,
        uptime-percentage: uptime-percentage
      })
    ))
  )
)

;; Performance Metrics Functions
(define-public (record-performance-metric
  (system-id uint)
  (metric-type (string-ascii 30))
  (value uint)
  (target-value uint)
  (unit (string-ascii 20))
)
  (let
    (
      (system (unwrap! (map-get? systems { system-id: system-id }) ERR-SYSTEM-NOT-FOUND))
      (metric-id (+ (var-get metric-counter) u1))
    )
    (asserts!
      (or
        (is-eq tx-sender CONTRACT-OWNER)
        (is-eq tx-sender (get operator system))
      )
      ERR-NOT-AUTHORIZED
    )
    (asserts! (> (len metric-type) u0) ERR-INVALID-INPUT)

    (map-set performance-metrics
      { system-id: system-id, metric-id: metric-id }
      {
        metric-type: metric-type,
        value: value,
        target-value: target-value,
        unit: unit,
        timestamp: block-height,
        status: (if (>= value target-value) "target-met" "below-target")
      }
    )

    (var-set metric-counter metric-id)
    (ok metric-id)
  )
)

;; Maintenance Scheduling Functions
(define-public (schedule-maintenance
  (system-id uint)
  (maintenance-type (string-ascii 50))
  (scheduled-date uint)
  (estimated-duration uint)
  (priority (string-ascii 20))
  (technician principal)
)
  (let
    (
      (system (unwrap! (map-get? systems { system-id: system-id }) ERR-SYSTEM-NOT-FOUND))
      (schedule-id (+ block-height system-id))
    )
    (asserts!
      (or
        (is-eq tx-sender CONTRACT-OWNER)
        (is-eq tx-sender (get operator system))
      )
      ERR-NOT-AUTHORIZED
    )
    (asserts! (> scheduled-date block-height) ERR-INVALID-INPUT)
    (asserts! (> estimated-duration u0) ERR-INVALID-INPUT)

    (map-set maintenance-schedules
      { system-id: system-id, schedule-id: schedule-id }
      {
        maintenance-type: maintenance-type,
        scheduled-date: scheduled-date,
        estimated-duration: estimated-duration,
        priority: priority,
        technician: technician,
        status: "scheduled",
        created-at: block-height
      }
    )

    (ok schedule-id)
  )
)

(define-public (complete-maintenance
  (system-id uint)
  (schedule-id uint)
)
  (let
    (
      (system (unwrap! (map-get? systems { system-id: system-id }) ERR-SYSTEM-NOT-FOUND))
      (schedule (unwrap! (map-get? maintenance-schedules { system-id: system-id, schedule-id: schedule-id }) ERR-METRIC-NOT-FOUND))
    )
    (asserts!
      (or
        (is-eq tx-sender CONTRACT-OWNER)
        (is-eq tx-sender (get technician schedule))
      )
      ERR-NOT-AUTHORIZED
    )

    (map-set maintenance-schedules
      { system-id: system-id, schedule-id: schedule-id }
      (merge schedule { status: "completed" })
    )

    (ok (map-set systems
      { system-id: system-id }
      (merge system { last-maintenance: block-height })
    ))
  )
)

;; Read-only Functions
(define-read-only (get-system (system-id uint))
  (map-get? systems { system-id: system-id })
)

(define-read-only (get-performance-metric (system-id uint) (metric-id uint))
  (map-get? performance-metrics { system-id: system-id, metric-id: metric-id })
)

(define-read-only (get-maintenance-schedule (system-id uint) (schedule-id uint))
  (map-get? maintenance-schedules { system-id: system-id, schedule-id: schedule-id })
)

(define-read-only (get-system-count)
  (var-get system-counter)
)
