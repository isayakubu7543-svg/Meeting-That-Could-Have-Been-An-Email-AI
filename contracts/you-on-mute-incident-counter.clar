;; You're On Mute Incident Counter Contract
;; Chronicles and analyzes audio management failures in virtual meetings

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-invalid-input (err u301))
(define-constant err-not-found (err u302))
(define-constant err-meeting-exists (err u303))
(define-constant err-meeting-not-active (err u304))

;; Incident severity thresholds
(define-constant minor-incident-duration u5)
(define-constant moderate-incident-duration u15)
(define-constant severe-incident-duration u30)

;; Scoring weights
(define-constant incident-base-score u10)
(define-constant repeat-offender-multiplier u150)
(define-constant meeting-disruption-weight u50)
(define-constant pandemic-era-start u1577836800) ;; Jan 1, 2020

;; Data Variables
(define-data-var total-incidents uint u0)
(define-data-var total-meetings uint u0)
(define-data-var worst-offender-count uint u0)
(define-data-var global-mute-awareness-score uint u10000)

;; Data Maps
(define-map mute-incidents
  { incident-id: uint }
  {
    meeting-id: uint,
    user: principal,
    timestamp: uint,
    duration-seconds: uint,
    attempts-to-speak: uint,
    reminder-count: uint,
    incident-severity: (string-ascii 10),
    resolved-by-self: bool
  }
)

(define-map meeting-sessions
  { meeting-id: uint }
  {
    host: principal,
    start-time: uint,
    end-time: uint,
    participant-count: uint,
    total-mute-incidents: uint,
    total-disruption-time: uint,
    is-active: bool,
    meeting-efficiency-score: uint
  }
)

(define-map user-mute-statistics
  { user: principal }
  {
    total-incidents: uint,
    incidents-per-meeting: uint,
    total-wasted-time: uint,
    self-resolution-rate: uint,
    worst-incident-duration: uint,
    embarrassment-score: uint,
    meetings-attended: uint
  }
)

(define-map monthly-trends
  { year-month: uint }
  {
    incident-count: uint,
    meeting-count: uint,
    average-incidents-per-meeting: uint,
    improvement-score: uint
  }
)

(define-map hall-of-shame
  { rank: uint }
  {
    user: principal,
    incident-count: uint,
    updated-at: uint
  }
)

;; Private Functions
(define-private (determine-incident-severity (duration uint) (attempts uint))
  (if (or (>= duration severe-incident-duration) (>= attempts u5))
    "severe"
    (if (or (>= duration moderate-incident-duration) (>= attempts u3))
      "moderate"
      "minor"))
)

(define-private (calculate-embarrassment-score (incidents uint) (duration uint) (self-resolved bool))
  (let
    (
      (base-score (* incidents incident-base-score))
      (duration-factor (/ duration u10))
      (self-resolve-bonus (if self-resolved u0 u20))
    )
    (+ (+ base-score duration-factor) self-resolve-bonus)
  )
)

(define-private (calculate-disruption-impact (duration uint) (participants uint))
  (* (* duration participants) meeting-disruption-weight)
)

(define-private (update-awareness-score (new-incident bool))
  (let
    (
      (current-score (var-get global-mute-awareness-score))
      (degradation (if new-incident u5 u0))
      (new-score (if (> current-score degradation)
                    (- current-score degradation)
                    u0))
    )
    (var-set global-mute-awareness-score new-score)
    new-score
  )
)

;; Public Functions
(define-public (start-meeting
  (meeting-id uint)
  (timestamp uint)
  (participant-count uint))
  (begin
    (asserts! (> participant-count u0) err-invalid-input)
    (asserts! (is-none (map-get? meeting-sessions { meeting-id: meeting-id })) err-meeting-exists)
    
    (map-set meeting-sessions
      { meeting-id: meeting-id }
      {
        host: tx-sender,
        start-time: timestamp,
        end-time: u0,
        participant-count: participant-count,
        total-mute-incidents: u0,
        total-disruption-time: u0,
        is-active: true,
        meeting-efficiency-score: u100
      }
    )
    
    (var-set total-meetings (+ (var-get total-meetings) u1))
    
    (ok { meeting-id: meeting-id, status: "started" })
  )
)

(define-public (record-mute-incident
  (incident-id uint)
  (meeting-id uint)
  (timestamp uint)
  (duration-seconds uint)
  (attempts-to-speak uint)
  (reminder-count uint)
  (resolved-by-self bool))
  (let
    (
      (meeting (unwrap! (map-get? meeting-sessions { meeting-id: meeting-id }) err-not-found))
      (severity (determine-incident-severity duration-seconds attempts-to-speak))
      (user-stats (default-to
        { total-incidents: u0, incidents-per-meeting: u0, total-wasted-time: u0,
          self-resolution-rate: u0, worst-incident-duration: u0, 
          embarrassment-score: u0, meetings-attended: u0 }
        (map-get? user-mute-statistics { user: tx-sender })))
      (disruption-impact (calculate-disruption-impact duration-seconds 
                                                      (get participant-count meeting)))
      (year-month (/ timestamp u2592000))
      (monthly-stats (default-to
        { incident-count: u0, meeting-count: u0, 
          average-incidents-per-meeting: u0, improvement-score: u100 }
        (map-get? monthly-trends { year-month: year-month })))
    )
    (asserts! (get is-active meeting) err-meeting-not-active)
    (asserts! (> duration-seconds u0) err-invalid-input)
    (asserts! (is-none (map-get? mute-incidents { incident-id: incident-id })) err-meeting-exists)
    
    ;; Record incident
    (map-set mute-incidents
      { incident-id: incident-id }
      {
        meeting-id: meeting-id,
        user: tx-sender,
        timestamp: timestamp,
        duration-seconds: duration-seconds,
        attempts-to-speak: attempts-to-speak,
        reminder-count: reminder-count,
        incident-severity: severity,
        resolved-by-self: resolved-by-self
      }
    )
    
    ;; Update meeting statistics
    (map-set meeting-sessions
      { meeting-id: meeting-id }
      (merge meeting {
        total-mute-incidents: (+ (get total-mute-incidents meeting) u1),
        total-disruption-time: (+ (get total-disruption-time meeting) duration-seconds),
        meeting-efficiency-score: (if (> (get meeting-efficiency-score meeting) u10)
                                     (- (get meeting-efficiency-score meeting) u10)
                                     u0)
      })
    )
    
    ;; Update user statistics
    (let
      (
        (new-total-incidents (+ (get total-incidents user-stats) u1))
        (new-total-wasted (+ (get total-wasted-time user-stats) duration-seconds))
        (self-resolutions (+ (if resolved-by-self u1 u0) 
                            (/ (* (get self-resolution-rate user-stats) 
                                 (get total-incidents user-stats)) u100)))
      )
      (map-set user-mute-statistics
        { user: tx-sender }
        {
          total-incidents: new-total-incidents,
          incidents-per-meeting: (if (> (get meetings-attended user-stats) u0)
                                    (/ (* new-total-incidents u100) 
                                       (get meetings-attended user-stats))
                                    u0),
          total-wasted-time: new-total-wasted,
          self-resolution-rate: (if (> new-total-incidents u0)
                                   (/ (* self-resolutions u100) new-total-incidents)
                                   u0),
          worst-incident-duration: (if (> duration-seconds 
                                         (get worst-incident-duration user-stats))
                                     duration-seconds
                                     (get worst-incident-duration user-stats)),
          embarrassment-score: (calculate-embarrassment-score 
                                 new-total-incidents 
                                 duration-seconds 
                                 resolved-by-self),
          meetings-attended: (get meetings-attended user-stats)
        }
      )
    )
    
    ;; Update monthly trends
    (map-set monthly-trends
      { year-month: year-month }
      {
        incident-count: (+ (get incident-count monthly-stats) u1),
        meeting-count: (get meeting-count monthly-stats),
        average-incidents-per-meeting: (if (> (get meeting-count monthly-stats) u0)
                                          (/ (+ (get incident-count monthly-stats) u1)
                                             (get meeting-count monthly-stats))
                                          u0),
        improvement-score: (if (> (get improvement-score monthly-stats) u5)
                             (- (get improvement-score monthly-stats) u5)
                             u0)
      }
    )
    
    ;; Update global statistics
    (var-set total-incidents (+ (var-get total-incidents) u1))
    (update-awareness-score true)
    
    (ok {
      incident-id: incident-id,
      severity: severity,
      disruption-impact: disruption-impact,
      awareness-score: (var-get global-mute-awareness-score)
    })
  )
)

(define-public (end-meeting
  (meeting-id uint)
  (end-timestamp uint))
  (let
    (
      (meeting (unwrap! (map-get? meeting-sessions { meeting-id: meeting-id }) err-not-found))
      (year-month (/ end-timestamp u2592000))
      (monthly-stats (default-to
        { incident-count: u0, meeting-count: u0, 
          average-incidents-per-meeting: u0, improvement-score: u100 }
        (map-get? monthly-trends { year-month: year-month })))
    )
    (asserts! (get is-active meeting) err-meeting-not-active)
    (asserts! (is-eq (get host meeting) tx-sender) err-owner-only)
    (asserts! (> end-timestamp (get start-time meeting)) err-invalid-input)
    
    ;; Finalize meeting
    (map-set meeting-sessions
      { meeting-id: meeting-id }
      (merge meeting {
        end-time: end-timestamp,
        is-active: false
      })
    )
    
    ;; Update monthly meeting count
    (map-set monthly-trends
      { year-month: year-month }
      (merge monthly-stats {
        meeting-count: (+ (get meeting-count monthly-stats) u1)
      })
    )
    
    (ok {
      meeting-id: meeting-id,
      total-incidents: (get total-mute-incidents meeting),
      efficiency-score: (get meeting-efficiency-score meeting)
    })
  )
)

(define-public (update-user-meetings-attended)
  (let
    (
      (user-stats (default-to
        { total-incidents: u0, incidents-per-meeting: u0, total-wasted-time: u0,
          self-resolution-rate: u0, worst-incident-duration: u0, 
          embarrassment-score: u0, meetings-attended: u0 }
        (map-get? user-mute-statistics { user: tx-sender })))
    )
    (map-set user-mute-statistics
      { user: tx-sender }
      (merge user-stats {
        meetings-attended: (+ (get meetings-attended user-stats) u1)
      })
    )
    (ok { meetings-attended: (+ (get meetings-attended user-stats) u1) })
  )
)

;; Read-only Functions
(define-read-only (get-incident (incident-id uint))
  (ok (map-get? mute-incidents { incident-id: incident-id }))
)

(define-read-only (get-meeting (meeting-id uint))
  (ok (map-get? meeting-sessions { meeting-id: meeting-id }))
)

(define-read-only (get-user-statistics (user principal))
  (ok (map-get? user-mute-statistics { user: user }))
)

(define-read-only (get-monthly-trends (year-month uint))
  (ok (map-get? monthly-trends { year-month: year-month }))
)

(define-read-only (get-global-statistics)
  (ok {
    total-incidents: (var-get total-incidents),
    total-meetings: (var-get total-meetings),
    average-incidents-per-meeting: (if (> (var-get total-meetings) u0)
                                      (/ (var-get total-incidents) 
                                         (var-get total-meetings))
                                      u0),
    global-mute-awareness-score: (var-get global-mute-awareness-score),
    worst-offender-count: (var-get worst-offender-count)
  })
)

(define-read-only (get-pandemic-era-statistics (current-timestamp uint))
  (ok {
    years-since-pandemic-start: (/ (- current-timestamp pandemic-era-start) u31536000),
    total-incidents-since-2020: (var-get total-incidents),
    humanity-learning-curve: (var-get global-mute-awareness-score),
    verdict: (if (>= (var-get global-mute-awareness-score) u7000) 
               "improving" 
               "still-struggling")
  })
)

(define-read-only (calculate-user-rank (user principal))
  (let
    (
      (stats (map-get? user-mute-statistics { user: user }))
    )
    (match stats
      user-data
        (ok {
          total-incidents: (get total-incidents user-data),
          rank-category: (if (< (get total-incidents user-data) u5)
                           "novice"
                           (if (< (get total-incidents user-data) u20)
                             "intermediate"
                             (if (< (get total-incidents user-data) u50)
                               "veteran"
                               "legendary"))),
          embarrassment-level: (get embarrassment-score user-data)
        })
      (ok { total-incidents: u0, rank-category: "pristine", embarrassment-level: u0 })
    )
  )
)

;; title: you-on-mute-incident-counter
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

