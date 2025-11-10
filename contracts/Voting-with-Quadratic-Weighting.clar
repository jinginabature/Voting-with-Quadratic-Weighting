(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-voting-ended (err u103))
(define-constant err-voting-not-started (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-invalid-proposal (err u106))

(define-constant err-self-delegation (err u107))
(define-constant err-no-delegation (err u108))

(define-constant err-no-votes-to-withdraw (err u109))
(define-constant err-already-withdrawn (err u110))
(define-constant refund-percentage u80)

(define-data-var proposal-counter uint u0)

(define-map proposals
  { proposal-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    creator: principal,
    start-block: uint,
    end-block: uint,
    yes-votes: uint,
    no-votes: uint,
    total-weight: uint,
    status: (string-ascii 20)
  }
)

(define-map votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool,
    weight: uint,
    cost: uint
  }
)

(define-map voter-weights
  { proposal-id: uint, voter: principal }
  uint
)

(define-private (calculate-quadratic-cost (weight uint))
  (* weight weight)
)

(define-private (calculate-max-votes (balance uint))
  (if (<= balance u1)
    balance
    (if (<= balance u4)
      u2
      (if (<= balance u9)
        u3
        (if (<= balance u16)
          u4
          (if (<= balance u25)
            u5
            (if (<= balance u36)
              u6
              (if (<= balance u49)
                u7
                (if (<= balance u64)
                  u8
                  (if (<= balance u81)
                    u9
                    (if (<= balance u100)
                      u10
                      (if (<= balance u10000)
                        (/ balance u100)
                        (/ balance u1000)
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-voter-weight (proposal-id uint) (voter principal))
  (default-to u0 (map-get? voter-weights { proposal-id: proposal-id, voter: voter }))
)

(define-read-only (is-voting-active (proposal-id uint))
  (match (get-proposal proposal-id)
    proposal
    (let ((current-block stacks-block-height))
      (and 
        (>= current-block (get start-block proposal))
        (<= current-block (get end-block proposal))
      )
    )
    false
  )
)

(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (voting-period uint))
  (let (
    (proposal-id (+ (var-get proposal-counter) u1))
    (start-block stacks-block-height)
    (end-block (+ stacks-block-height voting-period))
  )
    (map-set proposals
      { proposal-id: proposal-id }
      {
        title: title,
        description: description,
        creator: tx-sender,
        start-block: start-block,
        end-block: end-block,
        yes-votes: u0,
        no-votes: u0,
        total-weight: u0,
        status: "active"
      }
    )
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

(define-public (vote (proposal-id uint) (vote-choice bool) (weight uint))
  (let (
    (voter tx-sender)
    (voter-balance (stx-get-balance tx-sender))
    (cost (calculate-quadratic-cost weight))
    (max-votes (calculate-max-votes voter-balance))
    (current-weight (get-voter-weight proposal-id voter))
    (new-total-weight (+ current-weight weight))
  )
    (asserts! (is-some (get-proposal proposal-id)) err-not-found)
    (asserts! (is-voting-active proposal-id) err-voting-not-started)
    (asserts! (<= new-total-weight max-votes) err-insufficient-funds)
    (asserts! (>= voter-balance cost) err-insufficient-funds)
    
    (try! (stx-burn? cost tx-sender))
    
    (match (get-proposal proposal-id)
      proposal
      (let (
        (updated-yes (if vote-choice (+ (get yes-votes proposal) weight) (get yes-votes proposal)))
        (updated-no (if vote-choice (get no-votes proposal) (+ (get no-votes proposal) weight)))
        (updated-total (+ (get total-weight proposal) weight))
      )
        (map-set proposals
          { proposal-id: proposal-id }
          (merge proposal {
            yes-votes: updated-yes,
            no-votes: updated-no,
            total-weight: updated-total
          })
        )
        (map-set votes
          { proposal-id: proposal-id, voter: voter }
          {
            vote: vote-choice,
            weight: weight,
            cost: cost
          }
        )
        (map-set voter-weights
          { proposal-id: proposal-id, voter: voter }
          new-total-weight
        )
        (ok true)
      )
      err-not-found
    )
  )
)

(define-public (finalize-proposal (proposal-id uint))
  (match (get-proposal proposal-id)
    proposal
    (let ((current-block stacks-block-height))
      (asserts! (> current-block (get end-block proposal)) err-voting-not-started)
      (asserts! (is-eq (get creator proposal) tx-sender) err-owner-only)
      
      (let ((result (if (> (get yes-votes proposal) (get no-votes proposal)) "passed" "rejected")))
        (map-set proposals
          { proposal-id: proposal-id }
          (merge proposal { status: result })
        )
        (ok result)
      )
    )
    err-not-found
  )
)

(define-read-only (get-voting-power (voter principal))
  (calculate-max-votes (stx-get-balance voter))
)

(define-read-only (get-vote-cost (weight uint))
  (calculate-quadratic-cost weight)
)

(define-read-only (get-proposal-result (proposal-id uint))
  (match (get-proposal proposal-id)
    proposal
    (ok {
      yes-votes: (get yes-votes proposal),
      no-votes: (get no-votes proposal),
      total-weight: (get total-weight proposal),
      status: (get status proposal)
    })
    err-not-found
  )
)




(define-map delegations
  { delegator: principal }
  { delegate: principal, expires-at: uint }
)

(define-map delegation-totals
  { delegate: principal }
  { total-power: uint, delegator-count: uint }
)

(define-private (get-delegation-power (delegator principal))
  (let ((delegator-balance (stx-get-balance delegator)))
    (calculate-max-votes delegator-balance)
  )
)

(define-read-only (get-delegation (delegator principal))
  (map-get? delegations { delegator: delegator })
)

(define-read-only (get-delegate-power (delegate principal))
  (default-to { total-power: u0, delegator-count: u0 } 
    (map-get? delegation-totals { delegate: delegate })
  )
)

(define-read-only (get-effective-voting-power (voter principal))
  (let (
    (own-power (get-voting-power voter))
    (delegated-power (get total-power (get-delegate-power voter)))
  )
    (+ own-power delegated-power)
  )
)

(define-public (delegate-votes (delegate principal) (duration uint))
  (let (
    (delegator tx-sender)
    (expires-at (+ stacks-block-height duration))
    (delegator-power (get-delegation-power delegator))
  )
    (asserts! (not (is-eq delegator delegate)) err-self-delegation)
    
    (match (get-delegation delegator)
      existing-delegation
      (let (
        (old-delegate (get delegate existing-delegation))
        (old-totals (get-delegate-power old-delegate))
      )
        (map-set delegation-totals
          { delegate: old-delegate }
          {
            total-power: (- (get total-power old-totals) delegator-power),
            delegator-count: (- (get delegator-count old-totals) u1)
          }
        )
      )
      true
    )
    
    (let ((current-totals (get-delegate-power delegate)))
      (map-set delegation-totals
        { delegate: delegate }
        {
          total-power: (+ (get total-power current-totals) delegator-power),
          delegator-count: (+ (get delegator-count current-totals) u1)
        }
      )
    )
    
    (map-set delegations
      { delegator: delegator }
      { delegate: delegate, expires-at: expires-at }
    )
    (ok true)
  )
)

(define-public (revoke-delegation)
  (let ((delegator tx-sender))
    (match (get-delegation delegator)
      delegation-info
      (let (
        (delegate (get delegate delegation-info))
        (delegator-power (get-delegation-power delegator))
        (current-totals (get-delegate-power delegate))
      )
        (map-set delegation-totals
          { delegate: delegate }
          {
            total-power: (- (get total-power current-totals) delegator-power),
            delegator-count: (- (get delegator-count current-totals) u1)
          }
        )
        (map-delete delegations { delegator: delegator })
        (ok true)
      )
      err-no-delegation
    )
  )
)


(define-map vote-withdrawals
  { proposal-id: uint, voter: principal }
  { withdrawn: bool, refund-amount: uint }
)

(define-private (calculate-refund (original-cost uint))
  (/ (* original-cost refund-percentage) u100)
)

(define-read-only (get-withdrawal-info (proposal-id uint) (voter principal))
  (map-get? vote-withdrawals { proposal-id: proposal-id, voter: voter })
)

(define-read-only (can-withdraw-vote (proposal-id uint) (voter principal))
  (match (get-vote proposal-id voter)
    vote-info
    (if (is-voting-active proposal-id)
      (match (get-withdrawal-info proposal-id voter)
        withdrawal-info (ok { can-withdraw: false, refund: u0 })
        (let ((refund (calculate-refund (get cost vote-info))))
          (ok { can-withdraw: true, refund: refund })
        )
      )
      (ok { can-withdraw: false, refund: u0 })
    )
    (ok { can-withdraw: false, refund: u0 })
  )
)

(define-public (withdraw-vote (proposal-id uint))
  (let ((voter tx-sender))
    (asserts! (is-voting-active proposal-id) err-voting-ended)
    
    (match (get-vote proposal-id voter)
      vote-info
      (begin
        (asserts! (is-none (get-withdrawal-info proposal-id voter)) err-already-withdrawn)
        
        (let (
          (vote-weight (get weight vote-info))
          (vote-choice (get vote vote-info))
          (original-cost (get cost vote-info))
          (refund-amount (calculate-refund original-cost))
          (current-weight (get-voter-weight proposal-id voter))
        )
          (match (get-proposal proposal-id)
            proposal
            (let (
              (updated-yes (if vote-choice (- (get yes-votes proposal) vote-weight) (get yes-votes proposal)))
              (updated-no (if vote-choice (get no-votes proposal) (- (get no-votes proposal) vote-weight)))
              (updated-total (- (get total-weight proposal) vote-weight))
            )
              (map-set proposals
                { proposal-id: proposal-id }
                (merge proposal {
                  yes-votes: updated-yes,
                  no-votes: updated-no,
                  total-weight: updated-total
                })
              )
              (map-set voter-weights
                { proposal-id: proposal-id, voter: voter }
                (- current-weight vote-weight)
              )
              (map-set vote-withdrawals
                { proposal-id: proposal-id, voter: voter }
                { withdrawn: true, refund-amount: refund-amount }
              )
              (try! (as-contract (stx-transfer? refund-amount tx-sender voter)))
              (ok refund-amount)
            )
            err-not-found
          )
        )
      )
      err-no-votes-to-withdraw
    )
  )
)

(define-map proposal-snapshots
  { proposal-id: uint }
  { snapshot-block: uint }
)

(define-map snapshot-balances
  { proposal-id: uint, voter: principal }
  { balance: uint, cached: bool }
)

(define-read-only (get-snapshot-block (proposal-id uint))
  (match (map-get? proposal-snapshots { proposal-id: proposal-id })
    snapshot-info (some (get snapshot-block snapshot-info))
    none
  )
)

(define-read-only (get-snapshot-balance (proposal-id uint) (voter principal))
  (match (map-get? snapshot-balances { proposal-id: proposal-id, voter: voter })
    balance-info (get balance balance-info)
    (stx-get-balance voter)
  )
)

(define-read-only (get-snapshot-voting-power (proposal-id uint) (voter principal))
  (let ((snapshot-balance (get-snapshot-balance proposal-id voter)))
    (calculate-max-votes snapshot-balance)
  )
)

(define-public (cache-snapshot-balance (proposal-id uint))
  (let (
    (voter tx-sender)
    (current-balance (stx-get-balance tx-sender))
  )
    (asserts! (is-some (get-snapshot-block proposal-id)) err-not-found)
    (map-set snapshot-balances
      { proposal-id: proposal-id, voter: voter }
      { balance: current-balance, cached: true }
    )
    (ok current-balance)
  )
)

(define-public (vote-with-snapshot (proposal-id uint) (vote-choice bool) (weight uint))
  (let (
    (voter tx-sender)
    (snapshot-balance (get-snapshot-balance proposal-id voter))
    (cost (calculate-quadratic-cost weight))
    (max-votes (calculate-max-votes snapshot-balance))
    (current-weight (get-voter-weight proposal-id voter))
    (new-total-weight (+ current-weight weight))
  )
    (asserts! (is-some (get-proposal proposal-id)) err-not-found)
    (asserts! (is-voting-active proposal-id) err-voting-not-started)
    (asserts! (<= new-total-weight max-votes) err-insufficient-funds)
    (asserts! (>= snapshot-balance cost) err-insufficient-funds)
    
    (try! (stx-burn? cost tx-sender))
    
    (match (get-proposal proposal-id)
      proposal
      (let (
        (updated-yes (if vote-choice (+ (get yes-votes proposal) weight) (get yes-votes proposal)))
        (updated-no (if vote-choice (get no-votes proposal) (+ (get no-votes proposal) weight)))
        (updated-total (+ (get total-weight proposal) weight))
      )
        (map-set proposals
          { proposal-id: proposal-id }
          (merge proposal {
            yes-votes: updated-yes,
            no-votes: updated-no,
            total-weight: updated-total
          })
        )
        (map-set votes
          { proposal-id: proposal-id, voter: voter }
          { vote: vote-choice, weight: weight, cost: cost }
        )
        (map-set voter-weights
          { proposal-id: proposal-id, voter: voter }
          new-total-weight
        )
        (ok true)
      )
      err-not-found
    )
  )
)