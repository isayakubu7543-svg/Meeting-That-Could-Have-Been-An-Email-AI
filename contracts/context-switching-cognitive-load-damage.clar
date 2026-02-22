;; Context Switching Cognitive Load Damage Contract
;; Tracks and calculates productivity loss from meeting interruptions and context switching

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-input (err u101))
(define-constant err-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-unauthorized (err u104))

;; Cognitive load multipliers (scaled by 100 for precision)
(define-constant deep-work-multiplier u300)
(define-constant shallow-work-multiplier u150)
(define-constant recovery-time-minutes u23)
(define-constant max-flow-state-score u10000)

;; Data Variables
(define-data-var total-interruptions uint u0)
(define-data-var total-productivity-loss uint u0)
(define-data-var global-flow-state-score uint u10000)

;; Data Maps
(define-map interruption-events
  { event-id: uint }
  {
    user: principal,
    timestamp: uint,
    work-type: (string-ascii 20),
    flow-state-level: uint,
    meeting-duration: uint,
    cognitive-load-score: uint,
    productivity-loss: uint
  }
)

(define-map user-statistics
  { user: principal }
  {
    total-interruptions: uint,
    total-productivity-loss: uint,
    average-cognitive-load: uint,
    total-flow-time-lost: uint,
    last-interruption: uint
  }
)

(define-map daily-metrics
  { date: uint }
  {
    interruption-count: uint,
    total-damage: uint,
    peak-flow-state-loss: uint
  }
)

;; Private Functions
(define-private (calculate-cognitive-load (flow-state uint) (work-type (string-ascii 20)) (duration uint))
  (let
    (
      (base-multiplier (if (is-eq work-type "deep-work") 
                          deep-work-multiplier 
                          shallow-work-multiplier))
      (flow-factor (/ (* flow-state u100) u10))
      (duration-factor (+ duration recovery-time-minutes))
    )
    (/ (* (* base-multiplier flow-factor) duration-factor) u10000)
  )
)

(define-private (calculate-productivity-loss (cognitive-load uint) (flow-state uint))
  (let
    (
      (flow-penalty (/ (* flow-state cognitive-load) u100))
    )
    (+ cognitive-load flow-penalty)
  )
)

(define-private (update-global-flow-state (new-interruption uint))
  (let
    (
      (current-score (var-get global-flow-state-score))
      (degradation (/ new-interruption u10))
      (new-score (if (> current-score degradation)
                    (- current-score degradation)
                    u0))
    )
    (var-set global-flow-state-score new-score)
    new-score
  )
)

;; Public Functions
(define-public (record-interruption 
  (event-id uint)
  (work-type (string-ascii 20))
  (flow-state-level uint)
  (meeting-duration uint)
  (timestamp uint))
  (let
    (
      (cognitive-load (calculate-cognitive-load flow-state-level work-type meeting-duration))
      (productivity-loss (calculate-productivity-loss cognitive-load flow-state-level))
      (user-stats (default-to 
        { total-interruptions: u0, total-productivity-loss: u0, 
          average-cognitive-load: u0, total-flow-time-lost: u0, last-interruption: u0 }
        (map-get? user-statistics { user: tx-sender })))
      (new-interruption-count (+ (get total-interruptions user-stats) u1))
      (new-total-loss (+ (get total-productivity-loss user-stats) productivity-loss))
      (new-avg-load (/ (+ (* (get average-cognitive-load user-stats) 
                           (get total-interruptions user-stats)) 
                          cognitive-load) 
                       new-interruption-count))
      (date-key (/ timestamp u86400))
      (daily-stats (default-to 
        { interruption-count: u0, total-damage: u0, peak-flow-state-loss: u0 }
        (map-get? daily-metrics { date: date-key })))
    )
    (asserts! (<= flow-state-level u10) err-invalid-input)
    (asserts! (> meeting-duration u0) err-invalid-input)
    (asserts! (is-none (map-get? interruption-events { event-id: event-id })) err-already-exists)
    
    ;; Store interruption event
    (map-set interruption-events
      { event-id: event-id }
      {
        user: tx-sender,
        timestamp: timestamp,
        work-type: work-type,
        flow-state-level: flow-state-level,
        meeting-duration: meeting-duration,
        cognitive-load-score: cognitive-load,
        productivity-loss: productivity-loss
      }
    )
    
    ;; Update user statistics
    (map-set user-statistics
      { user: tx-sender }
      {
        total-interruptions: new-interruption-count,
        total-productivity-loss: new-total-loss,
        average-cognitive-load: new-avg-load,
        total-flow-time-lost: (+ (get total-flow-time-lost user-stats) 
                                 (+ meeting-duration recovery-time-minutes)),
        last-interruption: timestamp
      }
    )
    
    ;; Update daily metrics
    (map-set daily-metrics
      { date: date-key }
      {
        interruption-count: (+ (get interruption-count daily-stats) u1),
        total-damage: (+ (get total-damage daily-stats) productivity-loss),
        peak-flow-state-loss: (if (> flow-state-level (get peak-flow-state-loss daily-stats))
                                 flow-state-level
                                 (get peak-flow-state-loss daily-stats))
      }
    )
    
    ;; Update global statistics
    (var-set total-interruptions (+ (var-get total-interruptions) u1))
    (var-set total-productivity-loss (+ (var-get total-productivity-loss) productivity-loss))
    (update-global-flow-state productivity-loss)
    
    (ok {
      event-id: event-id,
      cognitive-load: cognitive-load,
      productivity-loss: productivity-loss,
      new-global-flow-state: (var-get global-flow-state-score)
    })
  )
)

;; Read-only Functions
(define-read-only (get-interruption-event (event-id uint))
  (ok (map-get? interruption-events { event-id: event-id }))
)

(define-read-only (get-user-statistics (user principal))
  (ok (map-get? user-statistics { user: user }))
)

(define-read-only (get-daily-metrics (date uint))
  (ok (map-get? daily-metrics { date: date }))
)

(define-read-only (get-global-statistics)
  (ok {
    total-interruptions: (var-get total-interruptions),
    total-productivity-loss: (var-get total-productivity-loss),
    global-flow-state-score: (var-get global-flow-state-score),
    average-loss-per-interruption: (if (> (var-get total-interruptions) u0)
                                      (/ (var-get total-productivity-loss) 
                                         (var-get total-interruptions))
                                      u0)
  })
)

(define-read-only (calculate-context-switch-cost 
  (work-type (string-ascii 20))
  (flow-state uint)
  (duration uint))
  (let
    (
      (cognitive-load (calculate-cognitive-load flow-state work-type duration))
      (productivity-loss (calculate-productivity-loss cognitive-load flow-state))
    )
    (ok {
      cognitive-load: cognitive-load,
      productivity-loss: productivity-loss,
      recovery-time: recovery-time-minutes,
      total-impact-minutes: (+ duration recovery-time-minutes)
    })
  )
)

(define-read-only (get-recovery-recommendation (flow-state uint))
  (ok {
    base-recovery-time: recovery-time-minutes,
    recommended-recovery: (+ recovery-time-minutes (/ (* flow-state u5) u1)),
    flow-restoration-priority: (if (>= flow-state u8) "high" "normal")
  })
)

;; title: context-switching-cognitive-load-damage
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

