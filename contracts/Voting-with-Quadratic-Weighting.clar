(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-voting-ended (err u103))
(define-constant err-voting-not-started (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-invalid-proposal (err u106))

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
