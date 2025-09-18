(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-locked (err u102))
(define-constant err-not-locked (err u103))
(define-constant err-invalid-chain (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-already-minted (err u106))
(define-constant err-invalid-token (err u107))

(define-data-var next-token-id uint u1)
(define-data-var teleporter-enabled bool true)

(define-map chain-operators uint principal)
(define-map locked-tokens uint {owner: principal, dest-chain: uint, locked-at: uint})
(define-map cross-chain-tokens uint {original-chain: uint, original-token: uint, minted-at: uint})
(define-map chain-verifications {source-chain: uint, source-token: uint} {verified: bool, verifier: principal})

(define-non-fungible-token teleporter-nft uint)

(define-read-only (get-last-token-id)
  (- (var-get next-token-id) u1))

(define-read-only (get-token-uri (nft-id uint))
  (ok (some "https://teleporter.nft/")))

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

(define-public (mint-original (recipient principal))
  (let ((nft-id (var-get next-token-id)))
    (begin
      (asserts! (var-get teleporter-enabled) err-unauthorized)
      (try! (nft-mint? teleporter-nft nft-id recipient))
      (var-set next-token-id (+ nft-id u1))
      (ok nft-id))))

(define-public (lock-for-teleport (nft-id uint) (destination-chain uint))
  (let ((token-owner (unwrap! (nft-get-owner? teleporter-nft nft-id) err-not-found)))
    (begin
      (asserts! (var-get teleporter-enabled) err-unauthorized)
      (asserts! (is-eq tx-sender token-owner) err-unauthorized)
      (asserts! (is-some (map-get? chain-operators destination-chain)) err-invalid-chain)
      (asserts! (is-none (map-get? locked-tokens nft-id)) err-already-locked)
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
    is-supported: (is-some (map-get? chain-operators network-id))
  }))
