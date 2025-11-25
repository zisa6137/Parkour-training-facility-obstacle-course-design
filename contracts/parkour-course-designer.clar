;; title: parkour-course-designer
;; version: 1.0.0
;; summary: Athletic training platform for designing movement courses, coordinating safety assessments, and tracking skill progression
;; description: Manages obstacle course layouts, safety inspections, participant progression tracking, instructor coordination, and facility optimization

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-difficulty (err u104))
(define-constant err-invalid-status (err u105))

;; Difficulty levels: 1=Beginner, 2=Intermediate, 3=Advanced, 4=Expert, 5=Elite
(define-constant min-difficulty u1)
(define-constant max-difficulty u5)

;; Data Variables
(define-data-var course-id-nonce uint u0)
(define-data-var participant-id-nonce uint u0)
(define-data-var instructor-id-nonce uint u0)
(define-data-var assessment-id-nonce uint u0)

;; Data Maps

;; Course Design Storage
(define-map courses
  { course-id: uint }
  {
    name: (string-ascii 100),
    difficulty: uint,
    obstacle-count: uint,
    estimated-time: uint,
    safety-rating: uint,
    created-by: principal,
    created-at: uint,
    active: bool
  }
)

;; Participant Tracking
(define-map participants
  { participant-id: uint }
  {
    address: principal,
    skill-level: uint,
    courses-completed: uint,
    total-training-hours: uint,
    certifications: uint,
    registered-at: uint,
    active: bool
  }
)

;; Participant to ID mapping
(define-map participant-addresses
  { address: principal }
  { participant-id: uint }
)

;; Course Completion Records
(define-map course-completions
  { participant-id: uint, course-id: uint }
  {
    completed-at: uint,
    completion-time: uint,
    performance-score: uint,
    instructor-id: uint
  }
)

;; Instructor Management
(define-map instructors
  { instructor-id: uint }
  {
    address: principal,
    certification-level: uint,
    specializations: uint,
    participants-trained: uint,
    courses-taught: uint,
    certified-at: uint,
    active: bool
  }
)

;; Instructor to ID mapping
(define-map instructor-addresses
  { address: principal }
  { instructor-id: uint }
)

;; Safety Assessment Records
(define-map safety-assessments
  { assessment-id: uint }
  {
    course-id: uint,
    inspector: principal,
    safety-score: uint,
    issues-found: uint,
    passed: bool,
    assessed-at: uint,
    next-assessment: uint
  }
)

;; Facility Metrics
(define-map facility-stats
  { metric-key: (string-ascii 50) }
  { value: uint }
)

;; Private Functions

(define-private (is-valid-difficulty (difficulty uint))
  (and (>= difficulty min-difficulty) (<= difficulty max-difficulty))
)

;; Public Functions

;; Create a new obstacle course design
(define-public (create-course (name (string-ascii 100)) (difficulty uint) (obstacle-count uint) (estimated-time uint) (safety-rating uint))
  (let
    (
      (new-course-id (+ (var-get course-id-nonce) u1))
    )
    (asserts! (is-valid-difficulty difficulty) err-invalid-difficulty)
    (map-set courses
      { course-id: new-course-id }
      {
        name: name,
        difficulty: difficulty,
        obstacle-count: obstacle-count,
        estimated-time: estimated-time,
        safety-rating: safety-rating,
        created-by: tx-sender,
        created-at: block-height,
        active: true
      }
    )
    (var-set course-id-nonce new-course-id)
    (ok new-course-id)
  )
)

;; Register a new participant
(define-public (register-participant)
  (let
    (
      (new-participant-id (+ (var-get participant-id-nonce) u1))
    )
    (asserts! (is-none (map-get? participant-addresses { address: tx-sender })) err-already-exists)
    (map-set participants
      { participant-id: new-participant-id }
      {
        address: tx-sender,
        skill-level: u1,
        courses-completed: u0,
        total-training-hours: u0,
        certifications: u0,
        registered-at: block-height,
        active: true
      }
    )
    (map-set participant-addresses
      { address: tx-sender }
      { participant-id: new-participant-id }
    )
    (var-set participant-id-nonce new-participant-id)
    (ok new-participant-id)
  )
)

;; Record course completion
(define-public (record-completion (participant-id uint) (course-id uint) (completion-time uint) (performance-score uint))
  (let
    (
      (instructor-data (map-get? instructor-addresses { address: tx-sender }))
      (participant-data (map-get? participants { participant-id: participant-id }))
      (course-data (map-get? courses { course-id: course-id }))
    )
    (asserts! (is-some instructor-data) err-unauthorized)
    (asserts! (is-some participant-data) err-not-found)
    (asserts! (is-some course-data) err-not-found)
    
    (map-set course-completions
      { participant-id: participant-id, course-id: course-id }
      {
        completed-at: block-height,
        completion-time: completion-time,
        performance-score: performance-score,
        instructor-id: (get instructor-id (unwrap-panic instructor-data))
      }
    )
    
    ;; Update participant stats
    (map-set participants
      { participant-id: participant-id }
      (merge (unwrap-panic participant-data)
        { courses-completed: (+ (get courses-completed (unwrap-panic participant-data)) u1) }
      )
    )
    (ok true)
  )
)

;; Register an instructor
(define-public (register-instructor (certification-level uint) (specializations uint))
  (let
    (
      (new-instructor-id (+ (var-get instructor-id-nonce) u1))
    )
    (asserts! (is-none (map-get? instructor-addresses { address: tx-sender })) err-already-exists)
    (map-set instructors
      { instructor-id: new-instructor-id }
      {
        address: tx-sender,
        certification-level: certification-level,
        specializations: specializations,
        participants-trained: u0,
        courses-taught: u0,
        certified-at: block-height,
        active: true
      }
    )
    (map-set instructor-addresses
      { address: tx-sender }
      { instructor-id: new-instructor-id }
    )
    (var-set instructor-id-nonce new-instructor-id)
    (ok new-instructor-id)
  )
)

;; Conduct safety assessment
(define-public (conduct-safety-assessment (course-id uint) (safety-score uint) (issues-found uint) (passed bool) (next-assessment uint))
  (let
    (
      (new-assessment-id (+ (var-get assessment-id-nonce) u1))
      (course-data (map-get? courses { course-id: course-id }))
    )
    (asserts! (is-some course-data) err-not-found)
    (map-set safety-assessments
      { assessment-id: new-assessment-id }
      {
        course-id: course-id,
        inspector: tx-sender,
        safety-score: safety-score,
        issues-found: issues-found,
        passed: passed,
        assessed-at: block-height,
        next-assessment: next-assessment
      }
    )
    (var-set assessment-id-nonce new-assessment-id)
    (ok new-assessment-id)
  )
)

;; Update participant skill level
(define-public (update-skill-level (participant-id uint) (new-skill-level uint))
  (let
    (
      (instructor-data (map-get? instructor-addresses { address: tx-sender }))
      (participant-data (map-get? participants { participant-id: participant-id }))
    )
    (asserts! (is-some instructor-data) err-unauthorized)
    (asserts! (is-some participant-data) err-not-found)
    (asserts! (is-valid-difficulty new-skill-level) err-invalid-difficulty)
    
    (map-set participants
      { participant-id: participant-id }
      (merge (unwrap-panic participant-data)
        { skill-level: new-skill-level }
      )
    )
    (ok true)
  )
)

;; Update facility metrics
(define-public (update-facility-metric (metric-key (string-ascii 50)) (value uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set facility-stats
      { metric-key: metric-key }
      { value: value }
    )
    (ok true)
  )
)

;; Deactivate a course
(define-public (deactivate-course (course-id uint))
  (let
    (
      (course-data (map-get? courses { course-id: course-id }))
    )
    (asserts! (is-some course-data) err-not-found)
    (asserts! (is-eq tx-sender (get created-by (unwrap-panic course-data))) err-unauthorized)
    
    (map-set courses
      { course-id: course-id }
      (merge (unwrap-panic course-data)
        { active: false }
      )
    )
    (ok true)
  )
)

;; Read-Only Functions

;; Get course details
(define-read-only (get-course (course-id uint))
  (map-get? courses { course-id: course-id })
)

;; Get participant profile
(define-read-only (get-participant (participant-id uint))
  (map-get? participants { participant-id: participant-id })
)

;; Get participant by address
(define-read-only (get-participant-by-address (address principal))
  (match (map-get? participant-addresses { address: address })
    participant-mapping (map-get? participants { participant-id: (get participant-id participant-mapping) })
    none
  )
)

;; Get instructor details
(define-read-only (get-instructor (instructor-id uint))
  (map-get? instructors { instructor-id: instructor-id })
)

;; Get instructor by address
(define-read-only (get-instructor-by-address (address principal))
  (match (map-get? instructor-addresses { address: address })
    instructor-mapping (map-get? instructors { instructor-id: (get instructor-id instructor-mapping) })
    none
  )
)

;; Get course completion record
(define-read-only (get-completion (participant-id uint) (course-id uint))
  (map-get? course-completions { participant-id: participant-id, course-id: course-id })
)

;; Get safety assessment
(define-read-only (get-safety-assessment (assessment-id uint))
  (map-get? safety-assessments { assessment-id: assessment-id })
)

;; Get facility metric
(define-read-only (get-facility-metric (metric-key (string-ascii 50)))
  (map-get? facility-stats { metric-key: metric-key })
)

;; Get total courses
(define-read-only (get-total-courses)
  (ok (var-get course-id-nonce))
)

;; Get total participants
(define-read-only (get-total-participants)
  (ok (var-get participant-id-nonce))
)

;; Get total instructors
(define-read-only (get-total-instructors)
  (ok (var-get instructor-id-nonce))
)

;; Get total assessments
(define-read-only (get-total-assessments)
  (ok (var-get assessment-id-nonce))
)

