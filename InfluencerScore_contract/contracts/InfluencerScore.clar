;; title: InfluencerScore
;; version: 1.0.0
;; summary: Influencer authenticity reputation oracle
;; description: Tracks follower genuineness, engagement metrics, and sponsored content
;;              transparency using on-chain verification for influencer reputation scoring.

;; ============================================
;; CONSTANTS
;; ============================================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INFLUENCER-NOT-FOUND (err u101))
(define-constant ERR-INFLUENCER-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-SCORE (err u103))
(define-constant ERR-ORACLE-NOT-AUTHORIZED (err u104))
(define-constant ERR-INVALID-METRICS (err u105))
(define-constant ERR-CONTENT-NOT-FOUND (err u106))
(define-constant ERR-ALREADY-VERIFIED (err u107))
(define-constant ERR-INVALID-PLATFORM (err u108))

;; Score boundaries (0-1000 scale for precision)
(define-constant MAX-SCORE u1000)
(define-constant MIN-SCORE u0)

;; Weight multipliers for composite score calculation (sum = 100)
(define-constant WEIGHT-FOLLOWER-GENUINENESS u35)
(define-constant WEIGHT-ENGAGEMENT u35)
(define-constant WEIGHT-TRANSPARENCY u30)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Total registered influencers
(define-data-var total-influencers uint u0)

;; Total sponsored content registered
(define-data-var total-sponsored-content uint u0)

;; Total verifications performed
(define-data-var total-verifications uint u0)

;; ============================================
;; DATA MAPS
;; ============================================

;; Authorized oracles that can submit verification data
(define-map authorized-oracles principal bool)

;; Main influencer profile data
(define-map influencer-profiles
    principal
    {
        platform-id: (string-ascii 64),
        platform: (string-ascii 32),
        registered-at: uint,
        last-updated: uint,
        is-active: bool
    }
)

;; Influencer reputation metrics
(define-map influencer-metrics
    principal
    {
        follower-genuineness-score: uint,
        engagement-score: uint,
        transparency-score: uint,
        composite-score: uint,
        total-followers: uint,
        genuine-followers: uint,
        avg-engagement-rate: uint,
        sponsored-posts-disclosed: uint,
        sponsored-posts-total: uint,
        verification-count: uint
    }
)

;; Historical score snapshots for tracking changes
(define-map score-history
    { influencer: principal, snapshot-id: uint }
    {
        composite-score: uint,
        timestamp: uint,
        verified-by: principal
    }
)

;; Influencer snapshot counter
(define-map influencer-snapshot-count principal uint)

;; Sponsored content registry
(define-map sponsored-content
    { influencer: principal, content-id: uint }
    {
        content-hash: (buff 32),
        platform: (string-ascii 32),
        disclosed: bool,
        verified: bool,
        verified-by: (optional principal),
        created-at: uint
    }
)

;; Influencer content counter
(define-map influencer-content-count principal uint)

;; Verification records
(define-map verification-records
    { influencer: principal, verification-id: uint }
    {
        oracle: principal,
        verification-type: (string-ascii 32),
        timestamp: uint,
        data-hash: (buff 32)
    }
)

;; Influencer verification counter
(define-map influencer-verification-count principal uint)

;; ============================================
;; AUTHORIZATION FUNCTIONS
;; ============================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if principal is authorized oracle
(define-private (is-authorized-oracle (oracle principal))
    (default-to false (map-get? authorized-oracles oracle))
)

;; ============================================
;; ADMIN FUNCTIONS
;; ============================================

;; Add authorized oracle
(define-public (add-oracle (oracle principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-set authorized-oracles oracle true)
        (ok true)
    )
)

;; Remove authorized oracle
(define-public (remove-oracle (oracle principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-delete authorized-oracles oracle)
        (ok true)
    )
)

;; ============================================
;; INFLUENCER REGISTRATION
;; ============================================

;; Register new influencer
(define-public (register-influencer
    (platform-id (string-ascii 64))
    (platform (string-ascii 32)))
    (let
        (
            (influencer tx-sender)
            (current-time stacks-block-height)
        )
        ;; Check influencer doesn't already exist
        (asserts! (is-none (map-get? influencer-profiles influencer)) ERR-INFLUENCER-ALREADY-EXISTS)
        ;; Validate platform
        (asserts! (> (len platform) u0) ERR-INVALID-PLATFORM)

        ;; Create influencer profile
        (map-set influencer-profiles influencer {
            platform-id: platform-id,
            platform: platform,
            registered-at: current-time,
            last-updated: current-time,
            is-active: true
        })

        ;; Initialize metrics
        (map-set influencer-metrics influencer {
            follower-genuineness-score: u500,
            engagement-score: u500,
            transparency-score: u500,
            composite-score: u500,
            total-followers: u0,
            genuine-followers: u0,
            avg-engagement-rate: u0,
            sponsored-posts-disclosed: u0,
            sponsored-posts-total: u0,
            verification-count: u0
        })

        ;; Initialize counters
        (map-set influencer-snapshot-count influencer u0)
        (map-set influencer-content-count influencer u0)
        (map-set influencer-verification-count influencer u0)

        ;; Increment total influencers
        (var-set total-influencers (+ (var-get total-influencers) u1))

        (ok true)
    )
)

;; Deactivate influencer account
(define-public (deactivate-influencer)
    (let
        (
            (influencer tx-sender)
            (profile (unwrap! (map-get? influencer-profiles influencer) ERR-INFLUENCER-NOT-FOUND))
        )
        (map-set influencer-profiles influencer (merge profile { is-active: false }))
        (ok true)
    )
)

;; ============================================
;; ORACLE VERIFICATION FUNCTIONS
;; ============================================

;; Submit follower genuineness verification
(define-public (submit-follower-verification
    (influencer principal)
    (total-followers uint)
    (genuine-followers uint)
    (data-hash (buff 32)))
    (let
        (
            (oracle tx-sender)
            (current-metrics (unwrap! (map-get? influencer-metrics influencer) ERR-INFLUENCER-NOT-FOUND))
            (profile (unwrap! (map-get? influencer-profiles influencer) ERR-INFLUENCER-NOT-FOUND))
            (genuineness-score (calculate-genuineness-score total-followers genuine-followers))
            (verification-count (default-to u0 (map-get? influencer-verification-count influencer)))
        )
        ;; Verify oracle authorization
        (asserts! (is-authorized-oracle oracle) ERR-ORACLE-NOT-AUTHORIZED)
        ;; Validate metrics
        (asserts! (>= total-followers genuine-followers) ERR-INVALID-METRICS)

        ;; Update metrics
        (map-set influencer-metrics influencer (merge current-metrics {
            follower-genuineness-score: genuineness-score,
            total-followers: total-followers,
            genuine-followers: genuine-followers,
            composite-score: (calculate-composite-score
                genuineness-score
                (get engagement-score current-metrics)
                (get transparency-score current-metrics)),
            verification-count: (+ (get verification-count current-metrics) u1)
        }))

        ;; Update profile timestamp
        (map-set influencer-profiles influencer (merge profile { last-updated: stacks-block-height }))

        ;; Record verification
        (map-set verification-records
            { influencer: influencer, verification-id: verification-count }
            {
                oracle: oracle,
                verification-type: "follower-genuineness",
                timestamp: stacks-block-height,
                data-hash: data-hash
            }
        )
        (map-set influencer-verification-count influencer (+ verification-count u1))

        ;; Create score snapshot
        (create-score-snapshot influencer oracle)

        ;; Update global counter
        (var-set total-verifications (+ (var-get total-verifications) u1))

        (ok genuineness-score)
    )
)

;; Submit engagement metrics verification
(define-public (submit-engagement-verification
    (influencer principal)
    (avg-engagement-rate uint)
    (data-hash (buff 32)))
    (let
        (
            (oracle tx-sender)
            (current-metrics (unwrap! (map-get? influencer-metrics influencer) ERR-INFLUENCER-NOT-FOUND))
            (profile (unwrap! (map-get? influencer-profiles influencer) ERR-INFLUENCER-NOT-FOUND))
            (engagement-score (calculate-engagement-score avg-engagement-rate))
            (verification-count (default-to u0 (map-get? influencer-verification-count influencer)))
        )
        ;; Verify oracle authorization
        (asserts! (is-authorized-oracle oracle) ERR-ORACLE-NOT-AUTHORIZED)
        ;; Validate engagement rate (max 100% = 10000 basis points)
        (asserts! (<= avg-engagement-rate u10000) ERR-INVALID-METRICS)

        ;; Update metrics
        (map-set influencer-metrics influencer (merge current-metrics {
            engagement-score: engagement-score,
            avg-engagement-rate: avg-engagement-rate,
            composite-score: (calculate-composite-score
                (get follower-genuineness-score current-metrics)
                engagement-score
                (get transparency-score current-metrics)),
            verification-count: (+ (get verification-count current-metrics) u1)
        }))

        ;; Update profile timestamp
        (map-set influencer-profiles influencer (merge profile { last-updated: stacks-block-height }))

        ;; Record verification
        (map-set verification-records
            { influencer: influencer, verification-id: verification-count }
            {
                oracle: oracle,
                verification-type: "engagement",
                timestamp: stacks-block-height,
                data-hash: data-hash
            }
        )
        (map-set influencer-verification-count influencer (+ verification-count u1))

        ;; Create score snapshot
        (create-score-snapshot influencer oracle)

        ;; Update global counter
        (var-set total-verifications (+ (var-get total-verifications) u1))

        (ok engagement-score)
    )
)

;; ============================================
;; SPONSORED CONTENT FUNCTIONS
;; ============================================

;; Register sponsored content by influencer
(define-public (register-sponsored-content
    (content-hash (buff 32))
    (platform (string-ascii 32))
    (disclosed bool))
    (let
        (
            (influencer tx-sender)
            (current-metrics (unwrap! (map-get? influencer-metrics influencer) ERR-INFLUENCER-NOT-FOUND))
            (content-count (default-to u0 (map-get? influencer-content-count influencer)))
        )
        ;; Register content
        (map-set sponsored-content
            { influencer: influencer, content-id: content-count }
            {
                content-hash: content-hash,
                platform: platform,
                disclosed: disclosed,
                verified: false,
                verified-by: none,
                created-at: stacks-block-height
            }
        )

        ;; Update content count
        (map-set influencer-content-count influencer (+ content-count u1))

        ;; Update metrics
        (map-set influencer-metrics influencer (merge current-metrics {
            sponsored-posts-total: (+ (get sponsored-posts-total current-metrics) u1),
            sponsored-posts-disclosed: (if disclosed
                (+ (get sponsored-posts-disclosed current-metrics) u1)
                (get sponsored-posts-disclosed current-metrics)),
            transparency-score: (calculate-transparency-score
                (if disclosed
                    (+ (get sponsored-posts-disclosed current-metrics) u1)
                    (get sponsored-posts-disclosed current-metrics))
                (+ (get sponsored-posts-total current-metrics) u1))
        }))

        ;; Recalculate composite score
        (let
            (
                (updated-metrics (unwrap! (map-get? influencer-metrics influencer) ERR-INFLUENCER-NOT-FOUND))
            )
            (map-set influencer-metrics influencer (merge updated-metrics {
                composite-score: (calculate-composite-score
                    (get follower-genuineness-score updated-metrics)
                    (get engagement-score updated-metrics)
                    (get transparency-score updated-metrics))
            }))
        )

        ;; Update global counter
        (var-set total-sponsored-content (+ (var-get total-sponsored-content) u1))

        (ok content-count)
    )
)

;; Verify sponsored content by oracle
(define-public (verify-sponsored-content
    (influencer principal)
    (content-id uint))
    (let
        (
            (oracle tx-sender)
            (content (unwrap! (map-get? sponsored-content { influencer: influencer, content-id: content-id }) ERR-CONTENT-NOT-FOUND))
        )
        ;; Verify oracle authorization
        (asserts! (is-authorized-oracle oracle) ERR-ORACLE-NOT-AUTHORIZED)
        ;; Check not already verified
        (asserts! (not (get verified content)) ERR-ALREADY-VERIFIED)

        ;; Update content verification status
        (map-set sponsored-content
            { influencer: influencer, content-id: content-id }
            (merge content {
                verified: true,
                verified-by: (some oracle)
            })
        )

        (ok true)
    )
)

;; ============================================
;; SCORE CALCULATION FUNCTIONS (PRIVATE)
;; ============================================

;; Calculate follower genuineness score (0-1000)
(define-private (calculate-genuineness-score (total uint) (genuine uint))
    (if (is-eq total u0)
        u500
        (/ (* genuine MAX-SCORE) total)
    )
)

;; Calculate engagement score based on engagement rate (0-1000)
;; Engagement rate is in basis points (100 = 1%)
;; Ideal engagement rate is considered 3-6% for most platforms
(define-private (calculate-engagement-score (rate uint))
    (if (<= rate u100)
        ;; Below 1%: low score
        (* rate u3)
    (if (<= rate u300)
        ;; 1-3%: decent score (300-600)
        (+ u300 (* (- rate u100) u15 (/ u1 u10)))
    (if (<= rate u600)
        ;; 3-6%: excellent score (600-900)
        (+ u600 (* (- rate u300) u1))
    (if (<= rate u1000)
        ;; 6-10%: peak then slight decline (900-1000)
        (+ u900 (/ (* (- rate u600) u25) u100))
        ;; Above 10%: cap at max (might indicate engagement manipulation)
        MAX-SCORE
    ))))
)

;; Calculate transparency score based on disclosure rate (0-1000)
(define-private (calculate-transparency-score (disclosed uint) (total uint))
    (if (is-eq total u0)
        u500
        (/ (* disclosed MAX-SCORE) total)
    )
)

;; Calculate weighted composite score
(define-private (calculate-composite-score (genuineness uint) (engagement uint) (transparency uint))
    (/ (+
        (* genuineness WEIGHT-FOLLOWER-GENUINENESS)
        (* engagement WEIGHT-ENGAGEMENT)
        (* transparency WEIGHT-TRANSPARENCY)
    ) u100)
)

;; Create a score snapshot for history tracking
(define-private (create-score-snapshot (influencer principal) (verifier principal))
    (let
        (
            (metrics (unwrap-panic (map-get? influencer-metrics influencer)))
            (snapshot-count (default-to u0 (map-get? influencer-snapshot-count influencer)))
        )
        (map-set score-history
            { influencer: influencer, snapshot-id: snapshot-count }
            {
                composite-score: (get composite-score metrics),
                timestamp: stacks-block-height,
                verified-by: verifier
            }
        )
        (map-set influencer-snapshot-count influencer (+ snapshot-count u1))
        true
    )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get influencer profile
(define-read-only (get-influencer-profile (influencer principal))
    (map-get? influencer-profiles influencer)
)

;; Get influencer metrics
(define-read-only (get-influencer-metrics (influencer principal))
    (map-get? influencer-metrics influencer)
)

;; Get influencer composite score
(define-read-only (get-composite-score (influencer principal))
    (match (map-get? influencer-metrics influencer)
        metrics (some (get composite-score metrics))
        none
    )
)

;; Get detailed score breakdown
(define-read-only (get-score-breakdown (influencer principal))
    (match (map-get? influencer-metrics influencer)
        metrics (some {
            follower-genuineness: (get follower-genuineness-score metrics),
            engagement: (get engagement-score metrics),
            transparency: (get transparency-score metrics),
            composite: (get composite-score metrics)
        })
        none
    )
)

;; Get score history entry
(define-read-only (get-score-snapshot (influencer principal) (snapshot-id uint))
    (map-get? score-history { influencer: influencer, snapshot-id: snapshot-id })
)

;; Get influencer snapshot count
(define-read-only (get-snapshot-count (influencer principal))
    (default-to u0 (map-get? influencer-snapshot-count influencer))
)

;; Get sponsored content details
(define-read-only (get-sponsored-content (influencer principal) (content-id uint))
    (map-get? sponsored-content { influencer: influencer, content-id: content-id })
)

;; Get influencer content count
(define-read-only (get-content-count (influencer principal))
    (default-to u0 (map-get? influencer-content-count influencer))
)

;; Get verification record
(define-read-only (get-verification-record (influencer principal) (verification-id uint))
    (map-get? verification-records { influencer: influencer, verification-id: verification-id })
)

;; Check if principal is authorized oracle
(define-read-only (is-oracle (principal-to-check principal))
    (default-to false (map-get? authorized-oracles principal-to-check))
)

;; Get total registered influencers
(define-read-only (get-total-influencers)
    (var-get total-influencers)
)

;; Get total sponsored content
(define-read-only (get-total-sponsored-content)
    (var-get total-sponsored-content)
)

;; Get total verifications
(define-read-only (get-total-verifications)
    (var-get total-verifications)
)

;; Check if influencer is registered and active
(define-read-only (is-influencer-active (influencer principal))
    (match (map-get? influencer-profiles influencer)
        profile (get is-active profile)
        false
    )
)

;; Get authenticity rating tier (0-1000 scale)
;; Returns: "unverified", "low", "medium", "high", "excellent"
(define-read-only (get-reputation-tier (influencer principal))
    (match (map-get? influencer-metrics influencer)
        metrics
            (let ((score (get composite-score metrics)))
                (if (< score u200)
                    "low"
                (if (< score u400)
                    "medium"
                (if (< score u700)
                    "high"
                    "excellent"
                )))
            )
        "unverified"
    )
)
