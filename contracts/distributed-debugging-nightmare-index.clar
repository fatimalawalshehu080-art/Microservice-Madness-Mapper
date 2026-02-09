;; title: distributed-debugging-nightmare-index
;; version: 1.0.0
;; summary: Tracks the distributed debugging complexity metric
;; description: Measures how many services you need to tail logs from to trace a single request

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-service-count (err u101))
(define-constant err-project-not-found (err u102))
(define-constant err-invalid-timestamp (err u103))
(define-constant err-no-metrics (err u104))
(define-constant err-overflow (err u105))

;; data vars
;;
(define-data-var total-projects uint u0)
(define-data-var total-metrics-recorded uint u0)

;; data maps
;;
;; Map to store debugging metrics per project
(define-map project-metrics
  { project-id: (string-ascii 64), timestamp: uint }
  {
    services-count: uint,
    request-id: (string-ascii 128),
    reporter: principal,
    stacks-block-height: uint
  }
)

;; Map to store project statistics
(define-map project-stats
  { project-id: (string-ascii 64) }
  {
    total-metrics: uint,
    sum-services: uint,
    max-services: uint,
    min-services: uint,
    last-updated: uint,
    owner: principal
  }
)

;; Map to track active projects
(define-map active-projects
  { project-id: (string-ascii 64) }
  { is-active: bool, created-at: uint }
)

;; Map to store metric history index
(define-map metric-history
  { project-id: (string-ascii 64), index: uint }
  { timestamp: uint, services-count: uint }
)

;; Map to track metric count per project
(define-map project-metric-count
  { project-id: (string-ascii 64) }
  { count: uint }
)

;; public functions
;;

;; Register a new project
(define-public (register-project (project-id (string-ascii 64)))
  (let
    (
      (existing-project (map-get? active-projects { project-id: project-id }))
    )
    (asserts! (is-none existing-project) (err u106))
    (map-set active-projects
      { project-id: project-id }
      { is-active: true, created-at: stacks-block-height }
    )
    (map-set project-stats
      { project-id: project-id }
      {
        total-metrics: u0,
        sum-services: u0,
        max-services: u0,
        min-services: u0,
        last-updated: stacks-block-height,
        owner: tx-sender
      }
    )
    (map-set project-metric-count
      { project-id: project-id }
      { count: u0 }
    )
    (var-set total-projects (+ (var-get total-projects) u1))
    (ok true)
  )
)

;; Record a debugging metric
(define-public (record-metric 
  (project-id (string-ascii 64))
  (services-count uint)
  (request-id (string-ascii 128)))
  (let
    (
      (project (unwrap! (map-get? active-projects { project-id: project-id }) err-project-not-found))
      (stats (unwrap! (map-get? project-stats { project-id: project-id }) err-project-not-found))
      (metric-count-data (unwrap! (map-get? project-metric-count { project-id: project-id }) err-project-not-found))
      (current-count (get count metric-count-data))
      (new-total (+ (get total-metrics stats) u1))
      (new-sum (+ (get sum-services stats) services-count))
      (new-max (if (> services-count (get max-services stats)) services-count (get max-services stats)))
      (new-min (if (or (is-eq (get min-services stats) u0) (< services-count (get min-services stats))) 
                   services-count 
                   (get min-services stats)))
    )
    (asserts! (> services-count u0) err-invalid-service-count)
    (asserts! (get is-active project) err-project-not-found)
    
    ;; Store the metric
    (map-set project-metrics
      { project-id: project-id, timestamp: stacks-block-height }
      {
        services-count: services-count,
        request-id: request-id,
        reporter: tx-sender,
        stacks-block-height: stacks-block-height
      }
    )
    
    ;; Update metric history
    (map-set metric-history
      { project-id: project-id, index: current-count }
      { timestamp: stacks-block-height, services-count: services-count }
    )
    
    ;; Update stats
    (map-set project-stats
      { project-id: project-id }
      {
        total-metrics: new-total,
        sum-services: new-sum,
        max-services: new-max,
        min-services: new-min,
        last-updated: stacks-block-height,
        owner: (get owner stats)
      }
    )
    
    ;; Update metric count
    (map-set project-metric-count
      { project-id: project-id }
      { count: (+ current-count u1) }
    )
    
    (var-set total-metrics-recorded (+ (var-get total-metrics-recorded) u1))
    (ok true)
  )
)

;; Deactivate a project
(define-public (deactivate-project (project-id (string-ascii 64)))
  (let
    (
      (project (unwrap! (map-get? active-projects { project-id: project-id }) err-project-not-found))
      (stats (unwrap! (map-get? project-stats { project-id: project-id }) err-project-not-found))
    )
    (asserts! (is-eq tx-sender (get owner stats)) err-owner-only)
    (map-set active-projects
      { project-id: project-id }
      { is-active: false, created-at: (get created-at project) }
    )
    (ok true)
  )
)

;; read only functions
;;

;; Get project statistics
(define-read-only (get-project-stats (project-id (string-ascii 64)))
  (ok (map-get? project-stats { project-id: project-id }))
)

;; Get average services per request for a project
(define-read-only (get-average-services (project-id (string-ascii 64)))
  (let
    (
      (stats (unwrap! (map-get? project-stats { project-id: project-id }) err-project-not-found))
      (total (get total-metrics stats))
      (sum (get sum-services stats))
    )
    (asserts! (> total u0) err-no-metrics)
    (ok (/ sum total))
  )
)

;; Get specific metric
(define-read-only (get-metric (project-id (string-ascii 64)) (timestamp uint))
  (ok (map-get? project-metrics { project-id: project-id, timestamp: timestamp }))
)

;; Get project active status
(define-read-only (is-project-active (project-id (string-ascii 64)))
  (match (map-get? active-projects { project-id: project-id })
    project (ok (get is-active project))
    (ok false)
  )
)

;; Get total projects
(define-read-only (get-total-projects)
  (ok (var-get total-projects))
)

;; Get total metrics recorded
(define-read-only (get-total-metrics-recorded)
  (ok (var-get total-metrics-recorded))
)

;; Get metric from history by index
(define-read-only (get-metric-by-index (project-id (string-ascii 64)) (index uint))
  (ok (map-get? metric-history { project-id: project-id, index: index }))
)

;; Get project metric count
(define-read-only (get-project-metric-count (project-id (string-ascii 64)))
  (match (map-get? project-metric-count { project-id: project-id })
    data (ok (get count data))
    (ok u0)
  )
)

