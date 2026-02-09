;; title: kubernetes-yaml-line-counter
;; version: 1.0.0
;; summary: Monitors configuration file complexity
;; description: Tracks when your config files have more lines than your application code

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-line-count (err u201))
(define-constant err-project-not-found (err u202))
(define-constant err-no-snapshots (err u203))
(define-constant err-threshold-exceeded (err u204))
(define-constant err-already-exists (err u205))

(define-constant warning-threshold-percentage u100) ;; Alert when config >= 100% of code

;; data vars
;;
(define-data-var total-projects-tracked uint u0)
(define-data-var total-snapshots-recorded uint u0)
(define-data-var critical-projects uint u0)

;; data maps
;;
;; Map to store line count snapshots
(define-map line-count-snapshots
  { project-id: (string-ascii 64), snapshot-id: uint }
  {
    yaml-lines: uint,
    code-lines: uint,
    ratio-percentage: uint,
    timestamp: uint,
    reporter: principal,
    notes: (string-ascii 256)
  }
)

;; Map to store project configuration
(define-map project-configs
  { project-id: (string-ascii 64) }
  {
    owner: principal,
    total-snapshots: uint,
    latest-yaml-lines: uint,
    latest-code-lines: uint,
    latest-ratio: uint,
    max-ratio-seen: uint,
    is-critical: bool,
    created-at: uint,
    last-updated: uint
  }
)

;; Map to track alert status
(define-map project-alerts
  { project-id: (string-ascii 64) }
  {
    alert-triggered: bool,
    alert-count: uint,
    last-alert-block: uint
  }
)

;; Map for project snapshot history
(define-map snapshot-history
  { project-id: (string-ascii 64), index: uint }
  { snapshot-id: uint, timestamp: uint, ratio: uint }
)

;; Map to track total snapshots per project
(define-map project-snapshot-index
  { project-id: (string-ascii 64) }
  { current-index: uint }
)

;; public functions
;;

;; Initialize a new project for tracking
(define-public (initialize-project (project-id (string-ascii 64)))
  (let
    (
      (existing-project (map-get? project-configs { project-id: project-id }))
    )
    (asserts! (is-none existing-project) err-already-exists)
    (map-set project-configs
      { project-id: project-id }
      {
        owner: tx-sender,
        total-snapshots: u0,
        latest-yaml-lines: u0,
        latest-code-lines: u0,
        latest-ratio: u0,
        max-ratio-seen: u0,
        is-critical: false,
        created-at: stacks-block-height,
        last-updated: stacks-block-height
      }
    )
    (map-set project-alerts
      { project-id: project-id }
      {
        alert-triggered: false,
        alert-count: u0,
        last-alert-block: u0
      }
    )
    (map-set project-snapshot-index
      { project-id: project-id }
      { current-index: u0 }
    )
    (var-set total-projects-tracked (+ (var-get total-projects-tracked) u1))
    (ok true)
  )
)

;; Record a line count snapshot
(define-public (record-snapshot
  (project-id (string-ascii 64))
  (yaml-lines uint)
  (code-lines uint)
  (notes (string-ascii 256)))
  (let
    (
      (project (unwrap! (map-get? project-configs { project-id: project-id }) err-project-not-found))
      (snapshot-index-data (unwrap! (map-get? project-snapshot-index { project-id: project-id }) err-project-not-found))
      (current-snapshot-id (get total-snapshots project))
      (current-index (get current-index snapshot-index-data))
      (ratio (calculate-ratio yaml-lines code-lines))
      (new-max-ratio (if (> ratio (get max-ratio-seen project)) ratio (get max-ratio-seen project)))
      (is-now-critical (>= ratio warning-threshold-percentage))
      (was-critical (get is-critical project))
    )
    (asserts! (> yaml-lines u0) err-invalid-line-count)
    (asserts! (> code-lines u0) err-invalid-line-count)
    
    ;; Store the snapshot
    (map-set line-count-snapshots
      { project-id: project-id, snapshot-id: current-snapshot-id }
      {
        yaml-lines: yaml-lines,
        code-lines: code-lines,
        ratio-percentage: ratio,
        timestamp: stacks-block-height,
        reporter: tx-sender,
        notes: notes
      }
    )
    
    ;; Update snapshot history
    (map-set snapshot-history
      { project-id: project-id, index: current-index }
      { snapshot-id: current-snapshot-id, timestamp: stacks-block-height, ratio: ratio }
    )
    
    ;; Update project config
    (map-set project-configs
      { project-id: project-id }
      {
        owner: (get owner project),
        total-snapshots: (+ current-snapshot-id u1),
        latest-yaml-lines: yaml-lines,
        latest-code-lines: code-lines,
        latest-ratio: ratio,
        max-ratio-seen: new-max-ratio,
        is-critical: is-now-critical,
        created-at: (get created-at project),
        last-updated: stacks-block-height
      }
    )
    
    ;; Update snapshot index
    (map-set project-snapshot-index
      { project-id: project-id }
      { current-index: (+ current-index u1) }
    )
    
    ;; Handle critical status change
    (if (and is-now-critical (not was-critical))
      (var-set critical-projects (+ (var-get critical-projects) u1))
      true
    )
    (if (and (not is-now-critical) was-critical)
      (var-set critical-projects (- (var-get critical-projects) u1))
      true
    )
    
    ;; Update alerts if critical
    (if is-now-critical
      (update-alert project-id)
      true
    )
    
    (var-set total-snapshots-recorded (+ (var-get total-snapshots-recorded) u1))
    (ok true)
  )
)

;; Update project ownership
(define-public (transfer-ownership (project-id (string-ascii 64)) (new-owner principal))
  (let
    (
      (project (unwrap! (map-get? project-configs { project-id: project-id }) err-project-not-found))
    )
    (asserts! (is-eq tx-sender (get owner project)) err-owner-only)
    (map-set project-configs
      { project-id: project-id }
      (merge project { owner: new-owner })
    )
    (ok true)
  )
)

;; read only functions
;;

;; Get project configuration
(define-read-only (get-project-config (project-id (string-ascii 64)))
  (ok (map-get? project-configs { project-id: project-id }))
)

;; Get specific snapshot
(define-read-only (get-snapshot (project-id (string-ascii 64)) (snapshot-id uint))
  (ok (map-get? line-count-snapshots { project-id: project-id, snapshot-id: snapshot-id }))
)

;; Check if project is critical
(define-read-only (is-project-critical (project-id (string-ascii 64)))
  (match (map-get? project-configs { project-id: project-id })
    project (ok (get is-critical project))
    (ok false)
  )
)

;; Get project alert status
(define-read-only (get-alert-status (project-id (string-ascii 64)))
  (ok (map-get? project-alerts { project-id: project-id }))
)

;; Get total projects tracked
(define-read-only (get-total-projects-tracked)
  (ok (var-get total-projects-tracked))
)

;; Get total snapshots recorded
(define-read-only (get-total-snapshots-recorded)
  (ok (var-get total-snapshots-recorded))
)

;; Get critical projects count
(define-read-only (get-critical-projects-count)
  (ok (var-get critical-projects))
)

;; Get snapshot from history by index
(define-read-only (get-snapshot-by-index (project-id (string-ascii 64)) (index uint))
  (ok (map-get? snapshot-history { project-id: project-id, index: index }))
)

;; Get current snapshot index for project
(define-read-only (get-snapshot-index (project-id (string-ascii 64)))
  (match (map-get? project-snapshot-index { project-id: project-id })
    data (ok (get current-index data))
    (ok u0)
  )
)

;; Get comparison of latest snapshot to threshold
(define-read-only (get-threshold-comparison (project-id (string-ascii 64)))
  (match (map-get? project-configs { project-id: project-id })
    project 
      (ok {
        ratio: (get latest-ratio project),
        threshold: warning-threshold-percentage,
        is-exceeding: (>= (get latest-ratio project) warning-threshold-percentage)
      })
    err-project-not-found
  )
)

;; private functions
;;

;; Calculate ratio percentage (yaml-lines / code-lines * 100)
(define-private (calculate-ratio (yaml-lines uint) (code-lines uint))
  (if (is-eq code-lines u0)
    u0
    (/ (* yaml-lines u100) code-lines)
  )
)

;; Update alert status
(define-private (update-alert (project-id (string-ascii 64)))
  (match (map-get? project-alerts { project-id: project-id })
    alert-data
      (begin
        (map-set project-alerts
          { project-id: project-id }
          {
            alert-triggered: true,
            alert-count: (+ (get alert-count alert-data) u1),
            last-alert-block: stacks-block-height
          }
        )
        true
      )
    false
  )
)

