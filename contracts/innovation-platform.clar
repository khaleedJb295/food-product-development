;; Innovation Platform for Food Product Development
;; Manages recipe formulation, testing coordination, scale-up support, and commercialization tracking

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))

(define-data-var project-nonce uint u0)

(define-map projects
  { project-id: uint }
  {
    creator: principal,
    name: (string-ascii 100),
    recipe-hash: (string-ascii 64),
    status: (string-ascii 20),
    testing-complete: bool,
    scale-up-approved: bool,
    commercialization-ready: bool,
    created-at: uint
  }
)

(define-map project-collaborators
  { project-id: uint, collaborator: principal }
  { role: (string-ascii 50), active: bool }
)

(define-public (create-project (name (string-ascii 100)) (recipe-hash (string-ascii 64)))
  (let
    (
      (project-id (var-get project-nonce))
    )
    (asserts! (is-none (map-get? projects { project-id: project-id })) err-already-exists)
    (map-set projects
      { project-id: project-id }
      {
        creator: tx-sender,
        name: name,
        recipe-hash: recipe-hash,
        status: "formulation",
        testing-complete: false,
        scale-up-approved: false,
        commercialization-ready: false,
        created-at: stacks-block-height
      }
    )
    (var-set project-nonce (+ project-id u1))
    (ok project-id)
  )
)

(define-public (add-collaborator (project-id uint) (collaborator principal) (role (string-ascii 50)))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator project)) err-unauthorized)
    (ok (map-set project-collaborators
      { project-id: project-id, collaborator: collaborator }
      { role: role, active: true }
    ))
  )
)

(define-public (update-testing-status (project-id uint) (complete bool))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get creator project)) (is-collaborator project-id tx-sender)) err-unauthorized)
    (ok (map-set projects
      { project-id: project-id }
      (merge project { testing-complete: complete, status: (if complete "testing-complete" "testing") })
    ))
  )
)

(define-public (approve-scale-up (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator project)) err-unauthorized)
    (asserts! (get testing-complete project) (err u104))
    (ok (map-set projects
      { project-id: project-id }
      (merge project { scale-up-approved: true, status: "scale-up" })
    ))
  )
)

(define-public (mark-commercialization-ready (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator project)) err-unauthorized)
    (asserts! (get scale-up-approved project) (err u105))
    (ok (map-set projects
      { project-id: project-id }
      (merge project { commercialization-ready: true, status: "commercial" })
    ))
  )
)

(define-read-only (get-project (project-id uint))
  (ok (map-get? projects { project-id: project-id }))
)

(define-read-only (get-collaborator-status (project-id uint) (collaborator principal))
  (ok (map-get? project-collaborators { project-id: project-id, collaborator: collaborator }))
)

(define-private (is-collaborator (project-id uint) (user principal))
  (match (map-get? project-collaborators { project-id: project-id, collaborator: user })
    collab (get active collab)
    false
  )
)
