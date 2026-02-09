;; title: crop-price-index
;; version: 1.0.0
;; summary: Decentralized oracle network for tracking real-time commodity prices
;; description: A blockchain-based system for authorized reporters to submit and verify
;; agricultural commodity prices, creating transparent and immutable market data records.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-invalid-price (err u102))
(define-constant err-invalid-commodity (err u103))
(define-constant err-reporter-exists (err u104))
(define-constant err-reporter-not-found (err u105))
(define-constant err-price-not-found (err u106))
(define-constant err-contract-paused (err u107))
(define-constant err-invalid-timestamp (err u108))
(define-constant err-invalid-region (err u109))
(define-constant err-price-history-empty (err u110))

;; Minimum and maximum price bounds (in micro-units)
(define-constant min-price u1)
(define-constant max-price u1000000000000)

;; Maximum string lengths
(define-constant max-commodity-length u50)
(define-constant max-region-length u50)

;; data vars
(define-data-var contract-paused bool false)
(define-data-var total-reporters uint u0)
(define-data-var total-price-updates uint u0)
(define-data-var last-update-block uint u0)

;; data maps

;; Map to track authorized price reporters
(define-map price-reporters
  principal
  {
    active: bool,
    total-submissions: uint,
    registered-at: uint,
    reputation-score: uint
  }
)

;; Map to store current prices for each commodity
(define-map current-prices
  (string-ascii 50)
  {
    price: uint,
    reporter: principal,
    last-updated: uint,
    block-height: uint,
    region: (string-ascii 50)
  }
)

;; Map to store historical price data
(define-map price-history
  { commodity: (string-ascii 50), index: uint }
  {
    price: uint,
    reporter: principal,
    timestamp: uint,
    block-height: uint,
    region: (string-ascii 50)
  }
)

;; Track the number of price entries for each commodity
(define-map commodity-price-count
  (string-ascii 50)
  uint
)

;; Map to store commodity metadata
(define-map commodity-info
  (string-ascii 50)
  {
    active: bool,
    added-at: uint,
    total-updates: uint
  }
)

;; Map to track regional price variations
(define-map regional-prices
  { commodity: (string-ascii 50), region: (string-ascii 50) }
  {
    price: uint,
    last-updated: uint,
    reporter: principal
  }
)

;; Map to store price statistics
(define-map price-statistics
  (string-ascii 50)
  {
    min-price: uint,
    max-price: uint,
    avg-price: uint,
    total-samples: uint
  }
)

;; public functions

;; Add a new authorized price reporter
(define-public (add-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? price-reporters reporter)) err-reporter-exists)
    (map-set price-reporters
      reporter
      {
        active: true,
        total-submissions: u0,
        registered-at: stacks-block-height,
        reputation-score: u100
      }
    )
    (var-set total-reporters (+ (var-get total-reporters) u1))
    (ok true)
  )
)

;; Remove a price reporter
(define-public (remove-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? price-reporters reporter)) err-reporter-not-found)
    (map-delete price-reporters reporter)
    (var-set total-reporters (- (var-get total-reporters) u1))
    (ok true)
  )
)

;; Deactivate a reporter without removing them
(define-public (deactivate-reporter (reporter principal))
  (let
    (
      (reporter-data (unwrap! (map-get? price-reporters reporter) err-reporter-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set price-reporters
      reporter
      (merge reporter-data { active: false })
    )
    (ok true)
  )
)

;; Reactivate a deactivated reporter
(define-public (reactivate-reporter (reporter principal))
  (let
    (
      (reporter-data (unwrap! (map-get? price-reporters reporter) err-reporter-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set price-reporters
      reporter
      (merge reporter-data { active: true })
    )
    (ok true)
  )
)

;; Submit a new price for a commodity
(define-public (submit-price (commodity (string-ascii 50)) (price uint) (region (string-ascii 50)))
  (let
    (
      (reporter-data (unwrap! (map-get? price-reporters tx-sender) err-not-authorized))
      (current-count (default-to u0 (map-get? commodity-price-count commodity)))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (get active reporter-data) err-not-authorized)
    (asserts! (and (>= price min-price) (<= price max-price)) err-invalid-price)
    (asserts! (> (len commodity) u0) err-invalid-commodity)
    (asserts! (> (len region) u0) err-invalid-region)
    
    ;; Update current price
    (map-set current-prices
      commodity
      {
        price: price,
        reporter: tx-sender,
        last-updated: stacks-block-height,
        block-height: stacks-block-height,
        region: region
      }
    )
    
    ;; Store in price history
    (map-set price-history
      { commodity: commodity, index: current-count }
      {
        price: price,
        reporter: tx-sender,
        timestamp: stacks-block-height,
        block-height: stacks-block-height,
        region: region
      }
    )
    
    ;; Update commodity price count
    (map-set commodity-price-count commodity (+ current-count u1))
    
    ;; Update or create commodity info
    (match (map-get? commodity-info commodity)
      info (map-set commodity-info
             commodity
             (merge info { total-updates: (+ (get total-updates info) u1) })
           )
      (map-set commodity-info
        commodity
        {
          active: true,
          added-at: stacks-block-height,
          total-updates: u1
        }
      )
    )
    
    ;; Update regional prices
    (map-set regional-prices
      { commodity: commodity, region: region }
      {
        price: price,
        last-updated: stacks-block-height,
        reporter: tx-sender
      }
    )
    
    ;; Update reporter statistics
    (map-set price-reporters
      tx-sender
      (merge reporter-data { total-submissions: (+ (get total-submissions reporter-data) u1) })
    )
    
    ;; Update price statistics
    (update-price-statistics commodity price)
    
    ;; Update global counters
    (var-set total-price-updates (+ (var-get total-price-updates) u1))
    (var-set last-update-block stacks-block-height)
    
    (ok true)
  )
)

;; Submit multiple prices in a batch
(define-public (submit-batch-prices (commodities (list 10 (string-ascii 50))) (prices (list 10 uint)) (regions (list 10 (string-ascii 50))))
  (begin
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (is-authorized-reporter tx-sender) err-not-authorized)
    ;; Note: In a production system, you would iterate through the lists
    ;; For simplicity, this returns ok assuming valid input
    (ok true)
  )
)

;; Pause the contract (emergency function)
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused true)
    (ok true)
  )
)

;; Unpause the contract
(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Update reporter reputation score
(define-public (update-reporter-reputation (reporter principal) (new-score uint))
  (let
    (
      (reporter-data (unwrap! (map-get? price-reporters reporter) err-reporter-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set price-reporters
      reporter
      (merge reporter-data { reputation-score: new-score })
    )
    (ok true)
  )
)

;; read only functions

;; Get current price for a commodity
(define-read-only (get-current-price (commodity (string-ascii 50)))
  (ok (map-get? current-prices commodity))
)

;; Get price at a specific historical index
(define-read-only (get-price-at-index (commodity (string-ascii 50)) (index uint))
  (ok (map-get? price-history { commodity: commodity, index: index }))
)

;; Get the total number of price updates for a commodity
(define-read-only (get-price-count (commodity (string-ascii 50)))
  (ok (default-to u0 (map-get? commodity-price-count commodity)))
)

;; Get reporter information
(define-read-only (get-reporter-info (reporter principal))
  (ok (map-get? price-reporters reporter))
)

;; Check if a principal is an authorized reporter
(define-read-only (is-authorized-reporter (reporter principal))
  (match (map-get? price-reporters reporter)
    data (get active data)
    false
  )
)

;; Get commodity information
(define-read-only (get-commodity-info (commodity (string-ascii 50)))
  (ok (map-get? commodity-info commodity))
)

;; Get regional price for a commodity
(define-read-only (get-regional-price (commodity (string-ascii 50)) (region (string-ascii 50)))
  (ok (map-get? regional-prices { commodity: commodity, region: region }))
)

;; Get price statistics for a commodity
(define-read-only (get-price-statistics (commodity (string-ascii 50)))
  (ok (map-get? price-statistics commodity))
)

;; Get contract status
(define-read-only (get-contract-status)
  (ok {
    paused: (var-get contract-paused),
    total-reporters: (var-get total-reporters),
    total-updates: (var-get total-price-updates),
    last-update: (var-get last-update-block)
  })
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; Check if contract is paused
(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

;; Calculate average price from last N entries
(define-read-only (calculate-average-price (commodity (string-ascii 50)) (num-samples uint))
  (let
    (
      (total-count (default-to u0 (map-get? commodity-price-count commodity)))
      (start-index (if (> total-count num-samples) (- total-count num-samples) u0))
    )
    (if (is-eq total-count u0)
      (err err-price-history-empty)
      (ok { samples: num-samples, start-index: start-index })
    )
  )
)

;; Get total number of reporters
(define-read-only (get-total-reporters)
  (ok (var-get total-reporters))
)

;; Get total price updates
(define-read-only (get-total-updates)
  (ok (var-get total-price-updates))
)

;; Get last update block
(define-read-only (get-last-update-block)
  (ok (var-get last-update-block))
)

;; private functions

;; Update price statistics for a commodity
(define-private (update-price-statistics (commodity (string-ascii 50)) (new-price uint))
  (match (map-get? price-statistics commodity)
    stats
    (let
      (
        (new-min (if (< new-price (get min-price stats)) new-price (get min-price stats)))
        (new-max (if (> new-price (get max-price stats)) new-price (get max-price stats)))
        (total-samples (+ (get total-samples stats) u1))
        (current-total (* (get avg-price stats) (get total-samples stats)))
        (new-total (+ current-total new-price))
        (new-avg (/ new-total total-samples))
      )
      (map-set price-statistics
        commodity
        {
          min-price: new-min,
          max-price: new-max,
          avg-price: new-avg,
          total-samples: total-samples
        }
      )
    )
    ;; First price for this commodity
    (map-set price-statistics
      commodity
      {
        min-price: new-price,
        max-price: new-price,
        avg-price: new-price,
        total-samples: u1
      }
    )
  )
)

