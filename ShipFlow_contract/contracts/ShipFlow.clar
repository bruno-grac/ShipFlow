;; title: ShipFlow
;; version: 1.0.0
;; summary: On-chain shipping logistics tracking and consignment tokenization
;; description: Provides real-time, on-chain tracking and transparency for shipping
;;              logistics by tokenizing consignment data. Enables shippers, carriers,
;;              and recipients to track shipments with full transparency.

;; ============================================
;; TRAITS
;; ============================================

;; ============================================
;; TOKEN DEFINITIONS
;; ============================================

;; Non-fungible token representing unique consignments
(define-non-fungible-token consignment-token uint)

;; ============================================
;; CONSTANTS
;; ============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CONSIGNMENT-NOT-FOUND (err u101))
(define-constant ERR-INVALID-STATUS (err u102))
(define-constant ERR-ALREADY-DELIVERED (err u103))
(define-constant ERR-INVALID-CARRIER (err u104))
(define-constant ERR-CONSIGNMENT-EXISTS (err u105))
(define-constant ERR-INVALID-RECIPIENT (err u106))
(define-constant ERR-TRANSFER-FAILED (err u107))

;; Shipment status codes
(define-constant STATUS-CREATED u0)
(define-constant STATUS-PICKED-UP u1)
(define-constant STATUS-IN-TRANSIT u2)
(define-constant STATUS-OUT-FOR-DELIVERY u3)
(define-constant STATUS-DELIVERED u4)
(define-constant STATUS-CANCELLED u5)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Consignment counter for unique IDs
(define-data-var consignment-counter uint u0)

;; ============================================
;; DATA MAPS
;; ============================================

;; Main consignment data storage
(define-map consignments
    uint
    {
        shipper: principal,
        carrier: principal,
        recipient: principal,
        origin: (string-ascii 100),
        destination: (string-ascii 100),
        description: (string-ascii 200),
        weight-kg: uint,
        status: uint,
        created-at: uint,
        updated-at: uint,
        delivered-at: uint
    }
)

;; Tracking history for each consignment
(define-map tracking-history
    { consignment-id: uint, checkpoint-index: uint }
    {
        location: (string-ascii 100),
        status: uint,
        timestamp: uint,
        notes: (string-ascii 200),
        updated-by: principal
    }
)

;; Number of checkpoints per consignment
(define-map checkpoint-counts uint uint)

;; Authorized carriers
(define-map authorized-carriers principal bool)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender (var-get contract-owner))
)

;; Check if caller is an authorized carrier
(define-private (is-authorized-carrier (carrier principal))
    (default-to false (map-get? authorized-carriers carrier))
)

;; Check if caller is shipper of a consignment
(define-private (is-shipper (consignment-id uint))
    (match (map-get? consignments consignment-id)
        consignment (is-eq tx-sender (get shipper consignment))
        false
    )
)

;; Check if caller is carrier of a consignment
(define-private (is-carrier (consignment-id uint))
    (match (map-get? consignments consignment-id)
        consignment (is-eq tx-sender (get carrier consignment))
        false
    )
)

;; Check if caller is recipient of a consignment
(define-private (is-recipient (consignment-id uint))
    (match (map-get? consignments consignment-id)
        consignment (is-eq tx-sender (get recipient consignment))
        false
    )
)

;; Validate status transition
(define-private (is-valid-status-transition (current-status uint) (new-status uint))
    (or
        ;; Created -> Picked Up
        (and (is-eq current-status STATUS-CREATED) (is-eq new-status STATUS-PICKED-UP))
        ;; Created -> Cancelled
        (and (is-eq current-status STATUS-CREATED) (is-eq new-status STATUS-CANCELLED))
        ;; Picked Up -> In Transit
        (and (is-eq current-status STATUS-PICKED-UP) (is-eq new-status STATUS-IN-TRANSIT))
        ;; In Transit -> Out for Delivery
        (and (is-eq current-status STATUS-IN-TRANSIT) (is-eq new-status STATUS-OUT-FOR-DELIVERY))
        ;; In Transit -> In Transit (multiple transit points)
        (and (is-eq current-status STATUS-IN-TRANSIT) (is-eq new-status STATUS-IN-TRANSIT))
        ;; Out for Delivery -> Delivered
        (and (is-eq current-status STATUS-OUT-FOR-DELIVERY) (is-eq new-status STATUS-DELIVERED))
    )
)

;; ============================================
;; PUBLIC FUNCTIONS
;; ============================================

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

;; Register an authorized carrier
(define-public (register-carrier (carrier principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-set authorized-carriers carrier true)
        (ok true)
    )
)

;; Remove an authorized carrier
(define-public (remove-carrier (carrier principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-delete authorized-carriers carrier)
        (ok true)
    )
)

;; Create a new consignment
(define-public (create-consignment
    (carrier principal)
    (recipient principal)
    (origin (string-ascii 100))
    (destination (string-ascii 100))
    (description (string-ascii 200))
    (weight-kg uint)
)
    (let
        (
            (consignment-id (+ (var-get consignment-counter) u1))
            (current-time stacks-block-height)
        )
        ;; Validate carrier is authorized
        (asserts! (is-authorized-carrier carrier) ERR-INVALID-CARRIER)
        ;; Validate recipient is not the shipper
        (asserts! (not (is-eq tx-sender recipient)) ERR-INVALID-RECIPIENT)

        ;; Mint NFT for the consignment
        (try! (nft-mint? consignment-token consignment-id tx-sender))

        ;; Store consignment data
        (map-set consignments consignment-id
            {
                shipper: tx-sender,
                carrier: carrier,
                recipient: recipient,
                origin: origin,
                destination: destination,
                description: description,
                weight-kg: weight-kg,
                status: STATUS-CREATED,
                created-at: current-time,
                updated-at: current-time,
                delivered-at: u0
            }
        )

        ;; Initialize checkpoint count
        (map-set checkpoint-counts consignment-id u0)

        ;; Add initial tracking entry
        (map-set tracking-history
            { consignment-id: consignment-id, checkpoint-index: u0 }
            {
                location: origin,
                status: STATUS-CREATED,
                timestamp: current-time,
                notes: "Consignment created",
                updated-by: tx-sender
            }
        )
        (map-set checkpoint-counts consignment-id u1)

        ;; Update counter
        (var-set consignment-counter consignment-id)

        (ok consignment-id)
    )
)

;; Update consignment status with tracking info
(define-public (update-status
    (consignment-id uint)
    (new-status uint)
    (location (string-ascii 100))
    (notes (string-ascii 200))
)
    (let
        (
            (consignment (unwrap! (map-get? consignments consignment-id) ERR-CONSIGNMENT-NOT-FOUND))
            (current-status (get status consignment))
            (checkpoint-count (default-to u0 (map-get? checkpoint-counts consignment-id)))
            (current-time stacks-block-height)
        )
        ;; Only carrier can update status
        (asserts! (is-carrier consignment-id) ERR-NOT-AUTHORIZED)
        ;; Cannot update if already delivered
        (asserts! (not (is-eq current-status STATUS-DELIVERED)) ERR-ALREADY-DELIVERED)
        ;; Validate status transition
        (asserts! (is-valid-status-transition current-status new-status) ERR-INVALID-STATUS)

        ;; Update consignment status
        (map-set consignments consignment-id
            (merge consignment {
                status: new-status,
                updated-at: current-time,
                delivered-at: (if (is-eq new-status STATUS-DELIVERED) current-time u0)
            })
        )

        ;; Add tracking history entry
        (map-set tracking-history
            { consignment-id: consignment-id, checkpoint-index: checkpoint-count }
            {
                location: location,
                status: new-status,
                timestamp: current-time,
                notes: notes,
                updated-by: tx-sender
            }
        )
        (map-set checkpoint-counts consignment-id (+ checkpoint-count u1))

        ;; If delivered, transfer NFT to recipient
        (if (is-eq new-status STATUS-DELIVERED)
            (try! (nft-transfer? consignment-token consignment-id (get shipper consignment) (get recipient consignment)))
            true
        )

        (ok true)
    )
)

;; Cancel a consignment (only shipper, before pickup)
(define-public (cancel-consignment (consignment-id uint))
    (let
        (
            (consignment (unwrap! (map-get? consignments consignment-id) ERR-CONSIGNMENT-NOT-FOUND))
            (current-status (get status consignment))
            (checkpoint-count (default-to u0 (map-get? checkpoint-counts consignment-id)))
            (current-time stacks-block-height)
        )
        ;; Only shipper can cancel
        (asserts! (is-shipper consignment-id) ERR-NOT-AUTHORIZED)
        ;; Can only cancel if not yet picked up
        (asserts! (is-eq current-status STATUS-CREATED) ERR-INVALID-STATUS)

        ;; Update status to cancelled
        (map-set consignments consignment-id
            (merge consignment {
                status: STATUS-CANCELLED,
                updated-at: current-time
            })
        )

        ;; Add cancellation to tracking history
        (map-set tracking-history
            { consignment-id: consignment-id, checkpoint-index: checkpoint-count }
            {
                location: (get origin consignment),
                status: STATUS-CANCELLED,
                timestamp: current-time,
                notes: "Consignment cancelled by shipper",
                updated-by: tx-sender
            }
        )
        (map-set checkpoint-counts consignment-id (+ checkpoint-count u1))

        (ok true)
    )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Get total consignments created
(define-read-only (get-total-consignments)
    (var-get consignment-counter)
)

;; Get consignment details
(define-read-only (get-consignment (consignment-id uint))
    (map-get? consignments consignment-id)
)

;; Get tracking checkpoint
(define-read-only (get-tracking-checkpoint (consignment-id uint) (checkpoint-index uint))
    (map-get? tracking-history { consignment-id: consignment-id, checkpoint-index: checkpoint-index })
)

;; Get number of checkpoints for a consignment
(define-read-only (get-checkpoint-count (consignment-id uint))
    (default-to u0 (map-get? checkpoint-counts consignment-id))
)

;; Check if a carrier is authorized
(define-read-only (is-carrier-authorized (carrier principal))
    (default-to false (map-get? authorized-carriers carrier))
)

;; Get consignment status as string
(define-read-only (get-status-string (status uint))
    (if (is-eq status STATUS-CREATED)
        "Created"
        (if (is-eq status STATUS-PICKED-UP)
            "Picked Up"
            (if (is-eq status STATUS-IN-TRANSIT)
                "In Transit"
                (if (is-eq status STATUS-OUT-FOR-DELIVERY)
                    "Out for Delivery"
                    (if (is-eq status STATUS-DELIVERED)
                        "Delivered"
                        (if (is-eq status STATUS-CANCELLED)
                            "Cancelled"
                            "Unknown"
                        )
                    )
                )
            )
        )
    )
)

;; Get consignment owner (NFT holder)
(define-read-only (get-consignment-owner (consignment-id uint))
    (nft-get-owner? consignment-token consignment-id)
)

;; Check if consignment is delivered
(define-read-only (is-delivered (consignment-id uint))
    (match (map-get? consignments consignment-id)
        consignment (is-eq (get status consignment) STATUS-DELIVERED)
        false
    )
)

;; Get consignment current status
(define-read-only (get-current-status (consignment-id uint))
    (match (map-get? consignments consignment-id)
        consignment (some (get status consignment))
        none
    )
)
