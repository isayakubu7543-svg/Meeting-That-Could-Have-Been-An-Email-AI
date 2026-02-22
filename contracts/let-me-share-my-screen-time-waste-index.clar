;; Let Me Share My Screen Time Waste Index Contract
;; Measures and tracks efficiency losses during screen sharing sessions

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-input (err u201))
(define-constant err-not-found (err u202))
(define-constant err-session-exists (err u203))
(define-constant err-session-not-active (err u204))

;; Time thresholds (in seconds)
(define-constant awkward-silence-threshold u10)
(define-constant technical-difficulty-threshold u30)
(define-constant excessive-wait-threshold u120)
(define-constant max-session-duration u7200)

;; Waste severity multipliers
(define-constant low-severity-multiplier u100)
(define-constant medium-severity-multiplier u200)
(define-constant high-severity-multiplier u300)

;; Data Variables
(define-data-var total-sessions uint u0)
(define-data-var total-waste-time uint u0)
(define-data-var highest-waste-index uint u0)

;; Data Maps
(define-map screen-share-sessions
  { session-id: uint }
  {
    initiator: principal,
    start-time: uint,
    end-time: uint,
    total-attempts: uint,
    successful-share: bool,
    awkward-silence-duration: uint,
    technical-difficulty-duration: uint,
    participant-count: uint,
    waste-index: uint,
    is-active: bool
  }
)

(define-map session-incidents
  { session-id: uint, incident-id: uint }
  {
    incident-type: (string-ascii 30),
    timestamp: uint,
    duration: uint,
    severity: (string-ascii 10),
    resolution-time: uint
  }
)

(define-map user-share-statistics
  { user: principal }
  {
    total-sessions: uint,
    failed-attempts: uint,
    total-waste-time: uint,
    average-waste-index: uint,
    worst-incident-time: uint
  }
)

(define-map daily-waste-metrics
  { date: uint }
  {
    session-count: uint,
    total-waste-minutes: uint,
    average-waste-index: uint,
    worst-session-id: uint
  }
)

;; Private Functions
(define-private (calculate-waste-index 
  (awkward-silence uint)
  (tech-difficulty uint)
  (attempts uint)
  (participants uint))
  (let
    (
      (silence-score (if (> awkward-silence awkward-silence-threshold)
                        (/ (* (- awkward-silence awkward-silence-threshold) medium-severity-multiplier) u10)
                        u0))
      (tech-score (if (> tech-difficulty technical-difficulty-threshold)
                     (/ (* (- tech-difficulty technical-difficulty-threshold) high-severity-multiplier) u10)
                     u0))
      (attempt-penalty (* (if (> attempts u1) (- attempts u1) u0) u50))
      (participant-multiplier (if (> participants u5) 
                                (/ (* participants u120) u100)
                                u100))
      (base-waste (+ (+ silence-score tech-score) attempt-penalty))
    )
    (/ (* base-waste participant-multiplier) u100)
  )
)

(define-private (determine-severity (duration uint))
  (if (>= duration excessive-wait-threshold)
    "high"
    (if (>= duration technical-difficulty-threshold)
      "medium"
      "low"))
)

(define-private (get-severity-score (severity (string-ascii 10)))
  (if (is-eq severity "high")
    high-severity-multiplier
    (if (is-eq severity "medium")
      medium-severity-multiplier
      low-severity-multiplier))
)

;; Public Functions
(define-public (start-screen-share-session
  (session-id uint)
  (timestamp uint)
  (participant-count uint))
  (begin
    (asserts! (> participant-count u0) err-invalid-input)
    (asserts! (is-none (map-get? screen-share-sessions { session-id: session-id })) err-session-exists)
    
    (map-set screen-share-sessions
      { session-id: session-id }
      {
        initiator: tx-sender,
        start-time: timestamp,
        end-time: u0,
        total-attempts: u1,
        successful-share: false,
        awkward-silence-duration: u0,
        technical-difficulty-duration: u0,
        participant-count: participant-count,
        waste-index: u0,
        is-active: true
      }
    )
    
    (var-set total-sessions (+ (var-get total-sessions) u1))
    
    (ok { session-id: session-id, status: "started" })
  )
)

(define-public (record-share-attempt
  (session-id uint)
  (successful bool))
  (let
    (
      (session (unwrap! (map-get? screen-share-sessions { session-id: session-id }) err-not-found))
    )
    (asserts! (get is-active session) err-session-not-active)
    (asserts! (is-eq (get initiator session) tx-sender) err-owner-only)
    
    (map-set screen-share-sessions
      { session-id: session-id }
      (merge session {
        total-attempts: (+ (get total-attempts session) u1),
        successful-share: (or (get successful-share session) successful)
      })
    )
    
    (ok { attempts: (+ (get total-attempts session) u1), successful: successful })
  )
)

(define-public (record-incident
  (session-id uint)
  (incident-id uint)
  (incident-type (string-ascii 30))
  (timestamp uint)
  (duration uint))
  (let
    (
      (session (unwrap! (map-get? screen-share-sessions { session-id: session-id }) err-not-found))
      (severity (determine-severity duration))
    )
    (asserts! (get is-active session) err-session-not-active)
    (asserts! (> duration u0) err-invalid-input)
    (asserts! (is-none (map-get? session-incidents { session-id: session-id, incident-id: incident-id })) 
              err-session-exists)
    
    (map-set session-incidents
      { session-id: session-id, incident-id: incident-id }
      {
        incident-type: incident-type,
        timestamp: timestamp,
        duration: duration,
        severity: severity,
        resolution-time: (+ timestamp duration)
      }
    )
    
    ;; Update session metrics based on incident type
    (if (is-eq incident-type "awkward-silence")
      (map-set screen-share-sessions
        { session-id: session-id }
        (merge session {
          awkward-silence-duration: (+ (get awkward-silence-duration session) duration)
        }))
      (map-set screen-share-sessions
        { session-id: session-id }
        (merge session {
          technical-difficulty-duration: (+ (get technical-difficulty-duration session) duration)
        }))
    )
    
    (ok { incident-id: incident-id, severity: severity })
  )
)

(define-public (end-screen-share-session
  (session-id uint)
  (end-timestamp uint))
  (let
    (
      (session (unwrap! (map-get? screen-share-sessions { session-id: session-id }) err-not-found))
      (waste-index (calculate-waste-index
                     (get awkward-silence-duration session)
                     (get technical-difficulty-duration session)
                     (get total-attempts session)
                     (get participant-count session)))
      (total-waste (+ (get awkward-silence-duration session) 
                     (get technical-difficulty-duration session)))
      (user-stats (default-to
        { total-sessions: u0, failed-attempts: u0, total-waste-time: u0,
          average-waste-index: u0, worst-incident-time: u0 }
        (map-get? user-share-statistics { user: tx-sender })))
      (date-key (/ end-timestamp u86400))
      (daily-stats (default-to
        { session-count: u0, total-waste-minutes: u0, average-waste-index: u0, worst-session-id: u0 }
        (map-get? daily-waste-metrics { date: date-key })))
    )
    (asserts! (get is-active session) err-session-not-active)
    (asserts! (is-eq (get initiator session) tx-sender) err-owner-only)
    (asserts! (> end-timestamp (get start-time session)) err-invalid-input)
    
    ;; Update session
    (map-set screen-share-sessions
      { session-id: session-id }
      (merge session {
        end-time: end-timestamp,
        waste-index: waste-index,
        is-active: false
      })
    )
    
    ;; Update user statistics
    (map-set user-share-statistics
      { user: tx-sender }
      {
        total-sessions: (+ (get total-sessions user-stats) u1),
        failed-attempts: (+ (get failed-attempts user-stats) 
                           (if (get successful-share session) u0 u1)),
        total-waste-time: (+ (get total-waste-time user-stats) total-waste),
        average-waste-index: (/ (+ (* (get average-waste-index user-stats) 
                                     (get total-sessions user-stats))
                                  waste-index)
                               (+ (get total-sessions user-stats) u1)),
        worst-incident-time: (if (> total-waste (get worst-incident-time user-stats))
                               total-waste
                               (get worst-incident-time user-stats))
      }
    )
    
    ;; Update daily metrics
    (map-set daily-waste-metrics
      { date: date-key }
      {
        session-count: (+ (get session-count daily-stats) u1),
        total-waste-minutes: (+ (get total-waste-minutes daily-stats) (/ total-waste u60)),
        average-waste-index: (/ (+ (* (get average-waste-index daily-stats) 
                                     (get session-count daily-stats))
                                  waste-index)
                               (+ (get session-count daily-stats) u1)),
        worst-session-id: (if (> waste-index (get average-waste-index daily-stats))
                            session-id
                            (get worst-session-id daily-stats))
      }
    )
    
    ;; Update global statistics
    (var-set total-waste-time (+ (var-get total-waste-time) total-waste))
    (if (> waste-index (var-get highest-waste-index))
      (var-set highest-waste-index waste-index)
      false
    )
    
    (ok {
      session-id: session-id,
      waste-index: waste-index,
      total-waste-seconds: total-waste
    })
  )
)

;; Read-only Functions
(define-read-only (get-session (session-id uint))
  (ok (map-get? screen-share-sessions { session-id: session-id }))
)

(define-read-only (get-incident (session-id uint) (incident-id uint))
  (ok (map-get? session-incidents { session-id: session-id, incident-id: incident-id }))
)

(define-read-only (get-user-statistics (user principal))
  (ok (map-get? user-share-statistics { user: user }))
)

(define-read-only (get-daily-metrics (date uint))
  (ok (map-get? daily-waste-metrics { date: date }))
)

(define-read-only (get-global-waste-statistics)
  (ok {
    total-sessions: (var-get total-sessions),
    total-waste-time-seconds: (var-get total-waste-time),
    total-waste-time-hours: (/ (var-get total-waste-time) u3600),
    highest-waste-index: (var-get highest-waste-index)
  })
)

(define-read-only (estimate-waste-index
  (silence-duration uint)
  (tech-duration uint)
  (attempts uint)
  (participants uint))
  (ok (calculate-waste-index silence-duration tech-duration attempts participants))
)

;; title: let-me-share-my-screen-time-waste-index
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

