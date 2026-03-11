(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-locked (err u102))
(define-constant err-not-locked (err u103))
(define-constant err-invalid-chain (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-already-minted (err u106))
(define-constant err-invalid-token (err u107))
(define-constant err-insufficient-fee (err u108))
(define-constant err-no-fees-available (err u109))
(define-constant err-not-expired (err u110))

(define-data-var next-token-id uint u1)
(define-data-var teleporter-enabled bool true)
(define-data-var default-teleport-fee uint u1000000)
(define-data-var total-fees-collected uint u0)
(define-data-var lock-expiry-blocks uint u1000)

(define-map chain-operators uint principal)
(define-map locked-tokens uint {owner: principal, dest-chain: uint, locked-at: uint})
(define-map cross-chain-tokens uint {original-chain: uint, original-token: uint, minted-at: uint})
(define-map chain-verifications {source-chain: uint, source-token: uint} {verified: bool, verifier: principal})
(define-map chain-fees uint uint)
(define-map operator-earnings principal uint)
(define-map token-uris uint (string-ascii 256))

(define-non-fungible-token teleporter-nft uint)

(define-read-only (get-last-token-id)
  (- (var-get next-token-id) u1))

(define-read-only (get-token-uri (nft-id uint))
  (let ((maybe-uri (map-get? token-uris nft-id)))
    (ok (if (is-some maybe-uri) maybe-uri (some "https://teleporter.nft/")))))

(define-public (set-token-uri (nft-id uint) (uri (string-ascii 256)))
  (let ((owner (unwrap! (nft-get-owner? teleporter-nft nft-id) err-not-found)))
    (begin
      (asserts! (or (is-eq tx-sender owner) (is-eq tx-sender contract-owner)) err-unauthorized)
      (map-set token-uris nft-id uri)
      (ok true))))

(define-read-only (get-owner (nft-id uint))
  (ok (nft-get-owner? teleporter-nft nft-id)))

(define-read-only (get-locked-token-info (nft-id uint))
  (map-get? locked-tokens nft-id))

(define-read-only (get-cross-chain-info (nft-id uint))
  (map-get? cross-chain-tokens nft-id))

(define-read-only (is-chain-operator (network-id uint))
  (is-some (map-get? chain-operators network-id)))

(define-read-only (get-chain-operator (network-id uint))
  (map-get? chain-operators network-id))

(define-read-only (is-token-verified (network-id uint) (nft-id uint))
  (default-to false (get verified (map-get? chain-verifications {source-chain: network-id, source-token: nft-id}))))

(define-read-only (is-teleporter-enabled)
  (var-get teleporter-enabled))

(define-read-only (get-teleport-fee (destination-chain uint))
  (default-to (var-get default-teleport-fee) (map-get? chain-fees destination-chain)))

(define-read-only (get-total-fees-collected)
  (var-get total-fees-collected))

(define-read-only (get-lock-expiry-blocks)
  (var-get lock-expiry-blocks))

(define-read-only (get-operator-earnings (operator principal))
  (default-to u0 (map-get? operator-earnings operator)))

(define-public (set-chain-operator (network-id uint) (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set chain-operators network-id operator))))

(define-public (remove-chain-operator (network-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete chain-operators network-id))))

(define-public (toggle-teleporter)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set teleporter-enabled (not (var-get teleporter-enabled))))))

(define-public (set-default-fee (fee-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set default-teleport-fee fee-amount))))

(define-public (set-chain-fee (destination-chain uint) (fee-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set chain-fees destination-chain fee-amount))))

(define-public (set-lock-expiry-blocks (blocks uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set lock-expiry-blocks blocks))))

(define-public (withdraw-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get total-fees-collected)) err-no-fees-available)
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set total-fees-collected (- (var-get total-fees-collected) amount))
    (ok amount)))

(define-public (withdraw-operator-earnings)
  (let ((earnings (get-operator-earnings tx-sender)))
    (begin
      (asserts! (> earnings u0) err-no-fees-available)
      (try! (as-contract (stx-transfer? earnings tx-sender tx-sender)))
      (map-set operator-earnings tx-sender u0)
      (ok earnings))))

(define-public (mint-original (recipient principal))
  (let ((nft-id (var-get next-token-id)))
    (begin
      (asserts! (var-get teleporter-enabled) err-unauthorized)
      (try! (nft-mint? teleporter-nft nft-id recipient))
      (var-set next-token-id (+ nft-id u1))
      (ok nft-id))))

(define-public (lock-for-teleport (nft-id uint) (destination-chain uint))
  (let (
    (token-owner (unwrap! (nft-get-owner? teleporter-nft nft-id) err-not-found))
    (fee-amount (get-teleport-fee destination-chain))
    (operator-share (/ (* fee-amount u20) u100))
    (protocol-share (- fee-amount operator-share))
    (chain-operator (unwrap! (map-get? chain-operators destination-chain) err-invalid-chain))
  )
    (begin
      (asserts! (var-get teleporter-enabled) err-unauthorized)
      (asserts! (is-eq tx-sender token-owner) err-unauthorized)
      (asserts! (is-none (map-get? locked-tokens nft-id)) err-already-locked)
      (try! (stx-transfer? fee-amount tx-sender (as-contract tx-sender)))
      (var-set total-fees-collected (+ (var-get total-fees-collected) protocol-share))
      (map-set operator-earnings chain-operator (+ (get-operator-earnings chain-operator) operator-share))
      (try! (nft-transfer? teleporter-nft nft-id tx-sender (as-contract tx-sender)))
      (map-set locked-tokens nft-id {
        owner: token-owner,
        dest-chain: destination-chain,
        locked-at: stacks-block-height
      })
      (ok true))))

(define-public (unlock-from-teleport (nft-id uint))
  (let ((lock-info (unwrap! (map-get? locked-tokens nft-id) err-not-locked)))
    (begin
      (asserts! (var-get teleporter-enabled) err-unauthorized)
      (asserts! (is-eq tx-sender (get owner lock-info)) err-unauthorized)
      (try! (as-contract (nft-transfer? teleporter-nft nft-id tx-sender (get owner lock-info))))
      (map-delete locked-tokens nft-id)
      (ok true))))

(define-public (unlock-expired (nft-id uint))
  (let ((lock-info (unwrap! (map-get? locked-tokens nft-id) err-not-locked)))
    (begin
      (asserts! (var-get teleporter-enabled) err-unauthorized)
      (asserts! (is-eq tx-sender (get owner lock-info)) err-unauthorized)
      (asserts! (>= (- stacks-block-height (get locked-at lock-info)) (var-get lock-expiry-blocks)) err-not-expired)
      (try! (as-contract (nft-transfer? teleporter-nft nft-id tx-sender (get owner lock-info))))
      (map-delete locked-tokens nft-id)
      (ok true))))

(define-public (verify-cross-chain-lock (network-id uint) (nft-id uint))
  (let ((operator (unwrap! (map-get? chain-operators network-id) err-invalid-chain)))
    (begin
      (asserts! (var-get teleporter-enabled) err-unauthorized)
      (asserts! (is-eq tx-sender operator) err-unauthorized)
      (map-set chain-verifications {source-chain: network-id, source-token: nft-id} {
        verified: true,
        verifier: tx-sender
      })
      (ok true))))

(define-public (mint-cross-chain (recipient principal) (original-chain uint) (original-nft-id uint))
  (let (
    (new-nft-id (var-get next-token-id))
    (operator (unwrap! (map-get? chain-operators original-chain) err-invalid-chain))
  )
    (begin
      (asserts! (var-get teleporter-enabled) err-unauthorized)
      (asserts! (is-eq tx-sender operator) err-unauthorized)
      (asserts! (is-token-verified original-chain original-nft-id) err-unauthorized)
      (try! (nft-mint? teleporter-nft new-nft-id recipient))
      (map-set cross-chain-tokens new-nft-id {
        original-chain: original-chain,
        original-token: original-nft-id,
        minted-at: stacks-block-height
      })
      (var-set next-token-id (+ new-nft-id u1))
      (ok new-nft-id))))

(define-public (burn-cross-chain (nft-id uint))
  (let (
    (token-owner (unwrap! (nft-get-owner? teleporter-nft nft-id) err-not-found))
    (cross-chain-info (unwrap! (map-get? cross-chain-tokens nft-id) err-invalid-token))
    (operator (unwrap! (map-get? chain-operators (get original-chain cross-chain-info)) err-invalid-chain))
  )
    (begin
      (asserts! (var-get teleporter-enabled) err-unauthorized)
      (asserts! (or (is-eq tx-sender token-owner) (is-eq tx-sender operator)) err-unauthorized)
      (try! (nft-burn? teleporter-nft nft-id token-owner))
      (map-delete cross-chain-tokens nft-id)
      (ok true))))

(define-public (emergency-unlock (nft-id uint))
  (let ((lock-info (unwrap! (map-get? locked-tokens nft-id) err-not-locked)))
    (begin
      (asserts! (is-eq tx-sender contract-owner) err-owner-only)
      (try! (as-contract (nft-transfer? teleporter-nft nft-id tx-sender (get owner lock-info))))
      (map-delete locked-tokens nft-id)
      (ok true))))

(define-public (emergency-burn (nft-id uint))
  (let ((token-owner (unwrap! (nft-get-owner? teleporter-nft nft-id) err-not-found)))
    (begin
      (asserts! (is-eq tx-sender contract-owner) err-owner-only)
      (try! (nft-burn? teleporter-nft nft-id token-owner))
      (map-delete cross-chain-tokens nft-id)
      (ok true))))

(define-public (batch-verify-tokens (verifications (list 10 {source-chain: uint, source-token: uint})))
  (let ((operator-chain (unwrap! (element-at verifications u0) err-not-found)))
    (begin
      (asserts! (var-get teleporter-enabled) err-unauthorized)
      (asserts! (is-eq tx-sender (unwrap! (map-get? chain-operators (get source-chain operator-chain)) err-invalid-chain)) err-unauthorized)
      (ok (map verify-single-token verifications)))))

(define-private (verify-single-token (verification {source-chain: uint, source-token: uint}))
  (begin
    (map-set chain-verifications verification {
      verified: true,
      verifier: tx-sender
    })
    true))

(define-public (transfer (nft-id uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) err-unauthorized)
    (asserts! (is-none (map-get? locked-tokens nft-id)) err-already-locked)
    (nft-transfer? teleporter-nft nft-id sender recipient)))

(define-read-only (get-token-metadata (nft-id uint))
  (let (
    (cross-chain-info (map-get? cross-chain-tokens nft-id))
    (lock-info (map-get? locked-tokens nft-id))
  )
    (ok {
      nft-id: nft-id,
      cross-chain-info: cross-chain-info,
      lock-info: lock-info,
      owner: (nft-get-owner? teleporter-nft nft-id)
    })))

(define-read-only (get-chain-stats (network-id uint))
  (ok {
    network-id: network-id,
    operator: (map-get? chain-operators network-id),
    is-supported: (is-some (map-get? chain-operators network-id)),
    teleport-fee: (get-teleport-fee network-id)
  }))

(define-read-only (get-fee-stats)
  (ok {
    default-fee: (var-get default-teleport-fee),
    total-collected: (var-get total-fees-collected)
  }))

(define-read-only (get-teleport-quote (nft-id uint) (sender principal) (destination-chain uint))
  (let (
    (maybe-owner (nft-get-owner? teleporter-nft nft-id))
    (owner-present (is-some maybe-owner))
    (owner (default-to sender maybe-owner))
    (locked (is-some (map-get? locked-tokens nft-id)))
    (enabled (var-get teleporter-enabled))
    (supported (is-some (map-get? chain-operators destination-chain)))
    (fee-amount (get-teleport-fee destination-chain))
    (operator-share (/ (* fee-amount u20) u100))
    (protocol-share (- fee-amount operator-share))
    (is-owner (and owner-present (is-eq sender owner)))
    (can-lock (and enabled supported owner-present (is-eq sender owner) (not locked)))
  )
    (ok {
      nft-id: nft-id,
      destination-chain: destination-chain,
      enabled: enabled,
      supported: supported,
      owner: maybe-owner,
      is-owner: is-owner,
      is-locked: locked,
      fee: fee-amount,
      operator-share: operator-share,
      protocol-share: protocol-share,
      can-lock: can-lock
    })))

(define-private (batch-lock-iter (nft-id uint) (state (response uint uint)))
  (let ((chain (try! state)))
    (try! (lock-for-teleport nft-id chain))
    (ok chain)))

(define-public (batch-lock-for-teleport (nft-ids (list 10 uint)) (destination-chain uint))
  (begin
    (try! (fold batch-lock-iter nft-ids (ok destination-chain)))
    (ok true)))
