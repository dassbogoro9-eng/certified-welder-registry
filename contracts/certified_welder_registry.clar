;; title: certified_welder_registry
;; version: 1.0.0
;; summary: Smart contract for Certified Welder Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-DATA u400)
(define-constant ERR-EXPIRED u403)

(define-data-var contract-owner principal tx-sender)
(define-data-var next-welder-id uint u1)
(define-data-var certification-validity-period uint u31536000)

(define-map welders
  { welder-id: uint }
  { address: principal, name: (string-ascii 100), certification-level: uint, certified-at: uint, skills: (string-ascii 200) }
)

(define-map certifications
  { address: principal }
  { welder-id: uint, is-active: bool }
)

(define-map audits
  { audit-id: uint }
  { auditor: principal, welder-id: uint, status: (string-ascii 20), timestamp: uint }
)

(define-data-var audit-counter uint u1)

(define-public (register-welder (name (string-ascii 100)) (skills (string-ascii 200)) (cert-level uint))
  (let
    ((welder-id (var-get next-welder-id))
     (caller tx-sender))
    (asserts! (> (len name) u0) (err ERR-INVALID-DATA))
    (asserts! (is-none (map-get? certifications { address: caller })) (err ERR-ALREADY-EXISTS))
    (map-set welders
      { welder-id: welder-id }
      { address: caller, name: name, certification-level: cert-level, certified-at: burn-block-height, skills: skills }
    )
    (map-set certifications
      { address: caller }
      { welder-id: welder-id, is-active: true }
    )
    (var-set next-welder-id (+ welder-id u1))
    (ok welder-id)
  )
)

(define-public (revoke-certification (welder-id uint))
  (let
    ((welder (map-get? welders { welder-id: welder-id })))
    (asserts! (is-some welder) (err ERR-NOT-FOUND))
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (map-set certifications
      { address: (unwrap-panic (get address welder)) }
      { welder-id: welder-id, is-active: false }
    )
    (ok true)
  )
)

(define-public (renew-certification (welder-id uint))
  (let
    ((welder (map-get? welders { welder-id: welder-id }))
     (caller tx-sender))
    (asserts! (is-some welder) (err ERR-NOT-FOUND))
    (asserts! (is-eq (unwrap-panic (get address welder)) caller) (err ERR-UNAUTHORIZED))
    (map-set welders
      { welder-id: welder-id }
      { address: caller, name: (unwrap-panic (get name welder)), certification-level: (unwrap-panic (get certification-level welder)), certified-at: burn-block-height, skills: (unwrap-panic (get skills welder)) }
    )
    (ok true)
  )
)

(define-public (submit-audit (welder-id uint) (status (string-ascii 20)))
  (let
    ((welder (map-get? welders { welder-id: welder-id }))
     (audit-id (var-get audit-counter)))
    (asserts! (is-some welder) (err ERR-NOT-FOUND))
    (map-set audits
      { audit-id: audit-id }
      { auditor: tx-sender, welder-id: welder-id, status: status, timestamp: burn-block-height }
    )
    (var-set audit-counter (+ audit-id u1))
    (ok audit-id)
  )
)

(define-public (update-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (var-set contract-owner new-owner)
    (ok true)
  )
)

(define-read-only (get-welder (welder-id uint))
  (map-get? welders { welder-id: welder-id })
)

(define-read-only (get-certification-status (address principal))
  (map-get? certifications { address: address })
)

(define-read-only (is-certification-valid (welder-id uint))
  (let
    ((welder (map-get? welders { welder-id: welder-id })))
    (if (is-some welder)
      (let
        ((cert-age (- burn-block-height (unwrap-panic (get certified-at welder))))
         (validity-period (var-get certification-validity-period)))
        (ok (< cert-age validity-period))
      )
      (err ERR-NOT-FOUND)
    )
  )
)
