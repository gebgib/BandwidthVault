;; title: BandwidthVault
;; version: 1.0.0
;; summary: Next-generation connectivity protocol for synthetic positions
;; description: Creates synthetic positions on millimeter wave deployment,
;;              distributed computing infrastructure, and ultra-low latency network expansion

;; traits
;;

;; token definitions
(define-fungible-token bandwidth-token)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-POSITION-NOT-FOUND (err u103))
(define-constant ERR-POSITION-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-POSITION-TYPE (err u105))
(define-constant ERR-POSITION-LOCKED (err u106))
(define-constant ERR-INVALID-COLLATERAL (err u107))
(define-constant ERR-BELOW-MIN-COLLATERAL (err u108))

;; Position types
(define-constant POSITION-TYPE-MMWAVE u1)        ;; Millimeter wave deployment
(define-constant POSITION-TYPE-COMPUTE u2)       ;; Distributed computing infrastructure
(define-constant POSITION-TYPE-LATENCY u3)       ;; Ultra-low latency network

;; Protocol parameters
(define-constant MIN-COLLATERAL-RATIO u150)      ;; 150% minimum collateral
(define-constant LIQUIDATION-THRESHOLD u120)     ;; 120% liquidation threshold
(define-constant PROTOCOL-FEE-BPS u50)           ;; 0.5% protocol fee
(define-constant MIN-POSITION-SIZE u1000000)     ;; Minimum 1 STX (in micro-STX)

;; data vars
(define-data-var total-positions uint u0)
(define-data-var total-collateral uint u0)
(define-data-var total-synthetic-minted uint u0)
(define-data-var protocol-paused bool false)
(define-data-var next-position-id uint u1)

;; Price feeds (simulated - in production would use oracle)
(define-data-var mmwave-price uint u1000000)     ;; Price in micro-STX
(define-data-var compute-price uint u500000)     ;; Price in micro-STX
(define-data-var latency-price uint u750000)     ;; Price in micro-STX

;; data maps

;; Synthetic positions
(define-map positions
    uint
    {
        owner: principal,
        position-type: uint,
        collateral: uint,
        synthetic-amount: uint,
        created-at: uint,
        last-updated: uint,
        is-active: bool
    }
)

;; User position tracking
(define-map user-positions
    principal
    (list 50 uint)
)

;; User balances for each position type
(define-map user-synthetic-balances
    { user: principal, position-type: uint }
    uint
)

;; Protocol treasury
(define-map treasury-balances
    uint
    uint
)

;; Staking rewards tracking
(define-map staking-info
    principal
    {
        staked-amount: uint,
        reward-debt: uint,
        last-stake-block: uint
    }
)

;; public functions

;; Initialize protocol (one-time setup)
(define-public (initialize)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (ok true)
    )
)

;; Create a new synthetic position
(define-public (create-position (position-type uint) (collateral uint))
    (let
        (
            (position-id (var-get next-position-id))
            (price (get-position-price position-type))
            (synthetic-amount (calculate-synthetic-amount collateral price))
            (current-positions (default-to (list) (map-get? user-positions tx-sender)))
        )
        ;; Validations
        (asserts! (not (var-get protocol-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (>= collateral MIN-POSITION-SIZE) ERR-BELOW-MIN-COLLATERAL)
        (asserts! (is-valid-position-type position-type) ERR-INVALID-POSITION-TYPE)
        (asserts! (> synthetic-amount u0) ERR-INVALID-AMOUNT)

        ;; Transfer collateral from user
        (try! (stx-transfer? collateral tx-sender (as-contract tx-sender)))

        ;; Create position
        (map-set positions position-id {
            owner: tx-sender,
            position-type: position-type,
            collateral: collateral,
            synthetic-amount: synthetic-amount,
            created-at: stacks-block-height,
            last-updated: stacks-block-height,
            is-active: true
        })

        ;; Update user positions list
        (map-set user-positions tx-sender
            (unwrap! (as-max-len? (append current-positions position-id) u50) ERR-INVALID-AMOUNT))

        ;; Update user synthetic balance
        (map-set user-synthetic-balances
            { user: tx-sender, position-type: position-type }
            (+ (get-user-synthetic-balance tx-sender position-type) synthetic-amount))

        ;; Mint bandwidth tokens
        (try! (ft-mint? bandwidth-token synthetic-amount tx-sender))

        ;; Update global state
        (var-set next-position-id (+ position-id u1))
        (var-set total-positions (+ (var-get total-positions) u1))
        (var-set total-collateral (+ (var-get total-collateral) collateral))
        (var-set total-synthetic-minted (+ (var-get total-synthetic-minted) synthetic-amount))

        (ok position-id)
    )
)

;; Add collateral to existing position
(define-public (add-collateral (position-id uint) (amount uint))
    (let
        (
            (position (unwrap! (map-get? positions position-id) ERR-POSITION-NOT-FOUND))
        )
        ;; Validations
        (asserts! (is-eq (get owner position) tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active position) ERR-POSITION-NOT-FOUND)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Transfer additional collateral
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update position
        (map-set positions position-id
            (merge position {
                collateral: (+ (get collateral position) amount),
                last-updated: stacks-block-height
            }))

        ;; Update global collateral
        (var-set total-collateral (+ (var-get total-collateral) amount))

        (ok true)
    )
)

;; Close position and withdraw collateral
(define-public (close-position (position-id uint))
    (let
        (
            (position (unwrap! (map-get? positions position-id) ERR-POSITION-NOT-FOUND))
            (owner (get owner position))
            (collateral (get collateral position))
            (synthetic-amount (get synthetic-amount position))
            (position-type (get position-type position))
            (fee (/ (* collateral PROTOCOL-FEE-BPS) u10000))
            (return-amount (- collateral fee))
        )
        ;; Validations
        (asserts! (is-eq owner tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active position) ERR-POSITION-NOT-FOUND)

        ;; Burn synthetic tokens
        (try! (ft-burn? bandwidth-token synthetic-amount tx-sender))

        ;; Return collateral minus fee
        (try! (as-contract (stx-transfer? return-amount tx-sender owner)))

        ;; Update position to inactive
        (map-set positions position-id
            (merge position {
                is-active: false,
                collateral: u0,
                synthetic-amount: u0,
                last-updated: stacks-block-height
            }))

        ;; Update user synthetic balance
        (map-set user-synthetic-balances
            { user: tx-sender, position-type: position-type }
            (- (get-user-synthetic-balance tx-sender position-type) synthetic-amount))

        ;; Update global state
        (var-set total-positions (- (var-get total-positions) u1))
        (var-set total-collateral (- (var-get total-collateral) collateral))
        (var-set total-synthetic-minted (- (var-get total-synthetic-minted) synthetic-amount))

        ;; Add fee to treasury
        (map-set treasury-balances position-type
            (+ (default-to u0 (map-get? treasury-balances position-type)) fee))

        (ok return-amount)
    )
)

;; Stake bandwidth tokens for rewards
(define-public (stake-tokens (amount uint))
    (let
        (
            (current-stake-info (default-to
                { staked-amount: u0, reward-debt: u0, last-stake-block: u0 }
                (map-get? staking-info tx-sender)))
        )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= (ft-get-balance bandwidth-token tx-sender) amount) ERR-INSUFFICIENT-BALANCE)

        ;; Transfer tokens to contract
        (try! (ft-transfer? bandwidth-token amount tx-sender (as-contract tx-sender)))

        ;; Update staking info
        (map-set staking-info tx-sender {
            staked-amount: (+ (get staked-amount current-stake-info) amount),
            reward-debt: (get reward-debt current-stake-info),
            last-stake-block: stacks-block-height
        })

        (ok true)
    )
)

;; Unstake bandwidth tokens
(define-public (unstake-tokens (amount uint))
    (let
        (
            (stake-info (unwrap! (map-get? staking-info tx-sender) ERR-POSITION-NOT-FOUND))
            (staked (get staked-amount stake-info))
        )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= staked amount) ERR-INSUFFICIENT-BALANCE)

        ;; Transfer tokens back to user
        (try! (as-contract (ft-transfer? bandwidth-token amount tx-sender tx-sender)))

        ;; Update staking info
        (map-set staking-info tx-sender
            (merge stake-info {
                staked-amount: (- staked amount)
            }))

        (ok true)
    )
)

;; Transfer synthetic position to another user
(define-public (transfer-position (position-id uint) (recipient principal))
    (let
        (
            (position (unwrap! (map-get? positions position-id) ERR-POSITION-NOT-FOUND))
            (position-type (get position-type position))
            (synthetic-amount (get synthetic-amount position))
            (recipient-positions (default-to (list) (map-get? user-positions recipient)))
        )
        ;; Validations
        (asserts! (is-eq (get owner position) tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active position) ERR-POSITION-NOT-FOUND)

        ;; Update position owner
        (map-set positions position-id
            (merge position {
                owner: recipient,
                last-updated: stacks-block-height
            }))

        ;; Update recipient positions list
        (map-set user-positions recipient
            (unwrap! (as-max-len? (append recipient-positions position-id) u50) ERR-INVALID-AMOUNT))

        ;; Update synthetic balances
        (map-set user-synthetic-balances
            { user: tx-sender, position-type: position-type }
            (- (get-user-synthetic-balance tx-sender position-type) synthetic-amount))
        (map-set user-synthetic-balances
            { user: recipient, position-type: position-type }
            (+ (get-user-synthetic-balance recipient position-type) synthetic-amount))

        ;; Transfer bandwidth tokens
        (try! (ft-transfer? bandwidth-token synthetic-amount tx-sender recipient))

        (ok true)
    )
)

;; Admin: Update price feeds
(define-public (update-price (position-type uint) (new-price uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> new-price u0) ERR-INVALID-AMOUNT)
        (asserts! (is-valid-position-type position-type) ERR-INVALID-POSITION-TYPE)

        (if (is-eq position-type POSITION-TYPE-MMWAVE)
            (var-set mmwave-price new-price)
            (if (is-eq position-type POSITION-TYPE-COMPUTE)
                (var-set compute-price new-price)
                (var-set latency-price new-price)))

        (ok true)
    )
)

;; Admin: Pause/unpause protocol
(define-public (set-protocol-paused (paused bool))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set protocol-paused paused)
        (ok true)
    )
)

;; Admin: Withdraw treasury funds
(define-public (withdraw-treasury (position-type uint) (amount uint) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (>= (default-to u0 (map-get? treasury-balances position-type)) amount) ERR-INSUFFICIENT-BALANCE)

        (try! (as-contract (stx-transfer? amount tx-sender recipient)))

        (map-set treasury-balances position-type
            (- (default-to u0 (map-get? treasury-balances position-type)) amount))

        (ok true)
    )
)

;; read only functions

;; Get position details
(define-read-only (get-position (position-id uint))
    (map-get? positions position-id)
)

;; Get user's position IDs
(define-read-only (get-user-position-ids (user principal))
    (default-to (list) (map-get? user-positions user))
)

;; Get user synthetic balance for a position type
(define-read-only (get-user-synthetic-balance (user principal) (position-type uint))
    (default-to u0 (map-get? user-synthetic-balances { user: user, position-type: position-type }))
)

;; Get staking info for user
(define-read-only (get-staking-info (user principal))
    (map-get? staking-info user)
)

;; Get protocol statistics
(define-read-only (get-protocol-stats)
    {
        total-positions: (var-get total-positions),
        total-collateral: (var-get total-collateral),
        total-synthetic-minted: (var-get total-synthetic-minted),
        is-paused: (var-get protocol-paused)
    }
)

;; Get current prices
(define-read-only (get-prices)
    {
        mmwave: (var-get mmwave-price),
        compute: (var-get compute-price),
        latency: (var-get latency-price)
    }
)

;; Get treasury balance for position type
(define-read-only (get-treasury-balance (position-type uint))
    (default-to u0 (map-get? treasury-balances position-type))
)

;; Calculate collateral ratio for a position
(define-read-only (get-collateral-ratio (position-id uint))
    (match (map-get? positions position-id)
        position
        (let
            (
                (collateral (get collateral position))
                (synthetic-amount (get synthetic-amount position))
                (price (get-position-price (get position-type position)))
            )
            (if (> synthetic-amount u0)
                (some (/ (* collateral u100) (/ (* synthetic-amount price) u1000000)))
                none))
        none)
)

;; Check if position is liquidatable
(define-read-only (is-liquidatable (position-id uint))
    (match (get-collateral-ratio position-id)
        ratio (< ratio LIQUIDATION-THRESHOLD)
        false)
)

;; Get bandwidth token balance
(define-read-only (get-bandwidth-balance (user principal))
    (ft-get-balance bandwidth-token user)
)

;; private functions

;; Validate position type
(define-private (is-valid-position-type (position-type uint))
    (or
        (is-eq position-type POSITION-TYPE-MMWAVE)
        (or
            (is-eq position-type POSITION-TYPE-COMPUTE)
            (is-eq position-type POSITION-TYPE-LATENCY)))
)

;; Get price for position type
(define-private (get-position-price (position-type uint))
    (if (is-eq position-type POSITION-TYPE-MMWAVE)
        (var-get mmwave-price)
        (if (is-eq position-type POSITION-TYPE-COMPUTE)
            (var-get compute-price)
            (var-get latency-price)))
)

;; Calculate synthetic amount based on collateral and price
(define-private (calculate-synthetic-amount (collateral uint) (price uint))
    (/ (* collateral u1000000) (* price MIN-COLLATERAL-RATIO))
)
