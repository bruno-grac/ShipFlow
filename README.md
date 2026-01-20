# ShipFlow

Provides real-time, on-chain tracking and transparency for shipping logistics by tokenizing consignment data on the Stacks blockchain.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

ShipFlow is a decentralized shipping logistics platform built on the Stacks blockchain using Clarity smart contracts. It enables shippers, carriers, and recipients to track shipments with full transparency by tokenizing each consignment as a non-fungible token (NFT). The contract maintains an immutable record of all shipping milestones, providing trustless verification of delivery status and chain of custody.

## Features

- **Consignment Tokenization**: Each shipment is represented as a unique NFT (SIP-009 compatible), providing proof of ownership and enabling transferability
- **Real-Time Status Tracking**: Track shipments through six distinct statuses: Created, Picked Up, In Transit, Out for Delivery, Delivered, and Cancelled
- **Checkpoint History**: Immutable tracking history with location, timestamp, status, and notes for each checkpoint
- **Carrier Authorization System**: Only registered and authorized carriers can update shipment statuses
- **Role-Based Access Control**: Distinct permissions for contract owner, shippers, carriers, and recipients
- **Automatic NFT Transfer**: Upon delivery confirmation, the consignment NFT automatically transfers to the recipient
- **Status Transition Validation**: Enforced workflow prevents invalid status changes, ensuring data integrity

## Technical Specifications

| Specification | Details |
|---------------|---------|
| Blockchain | Stacks |
| Smart Contract Language | Clarity |
| Contract Version | 1.0.0 |
| Token Standard | Non-Fungible Token (NFT) |

### Data Structures

**Consignment Record:**
- `shipper`: Principal address of the sender
- `carrier`: Principal address of the assigned carrier
- `recipient`: Principal address of the receiver
- `origin`: Origin location (up to 100 characters)
- `destination`: Destination location (up to 100 characters)
- `description`: Shipment description (up to 200 characters)
- `weight-kg`: Weight in kilograms
- `status`: Current status code (0-5)
- `created-at`: Block height at creation
- `updated-at`: Block height of last update
- `delivered-at`: Block height at delivery (0 if not delivered)

**Tracking Checkpoint:**
- `location`: Current location (up to 100 characters)
- `status`: Status code at checkpoint
- `timestamp`: Block height at checkpoint
- `notes`: Additional notes (up to 200 characters)
- `updated-by`: Principal who recorded the checkpoint

### Status Codes

| Code | Status | Description |
|------|--------|-------------|
| 0 | Created | Consignment registered, awaiting pickup |
| 1 | Picked Up | Carrier has collected the shipment |
| 2 | In Transit | Shipment is moving between locations |
| 3 | Out for Delivery | Final delivery in progress |
| 4 | Delivered | Successfully delivered to recipient |
| 5 | Cancelled | Shipment cancelled before pickup |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission for this action |
| u101 | ERR-CONSIGNMENT-NOT-FOUND | Specified consignment does not exist |
| u102 | ERR-INVALID-STATUS | Invalid status transition attempted |
| u103 | ERR-ALREADY-DELIVERED | Cannot modify delivered consignment |
| u104 | ERR-INVALID-CARRIER | Carrier is not authorized |
| u105 | ERR-CONSIGNMENT-EXISTS | Consignment already exists |
| u106 | ERR-INVALID-RECIPIENT | Invalid recipient specified |
| u107 | ERR-TRANSFER-FAILED | NFT transfer operation failed |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or later)
- [Node.js](https://nodejs.org/) (v16 or later)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/ShipFlow.git
cd ShipFlow
```

2. Install dependencies:
```bash
cd ShipFlow_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

Or using Vitest:
```bash
npm test
```

## Usage Examples

### Creating a Consignment (Shipper)

```clarity
;; First, ensure the carrier is authorized (contract owner only)
(contract-call? .ShipFlow register-carrier 'SP2CARRIER...)

;; Create a new consignment
(contract-call? .ShipFlow create-consignment
    'SP2CARRIER...              ;; carrier principal
    'SP3RECIPIENT...            ;; recipient principal
    "New York, NY"              ;; origin
    "Los Angeles, CA"           ;; destination
    "Electronics - Handle with care"  ;; description
    u25                         ;; weight in kg
)
;; Returns: (ok u1) - the consignment ID
```

### Updating Shipment Status (Carrier)

```clarity
;; Mark as picked up
(contract-call? .ShipFlow update-status
    u1                          ;; consignment ID
    u1                          ;; STATUS-PICKED-UP
    "New York Distribution Center"  ;; location
    "Package collected from shipper" ;; notes
)

;; Mark as in transit
(contract-call? .ShipFlow update-status
    u1                          ;; consignment ID
    u2                          ;; STATUS-IN-TRANSIT
    "Chicago, IL"               ;; location
    "In transit via ground transport" ;; notes
)

;; Mark as delivered
(contract-call? .ShipFlow update-status
    u1                          ;; consignment ID
    u4                          ;; STATUS-DELIVERED
    "Los Angeles, CA"           ;; location
    "Delivered to recipient, signed" ;; notes
)
```

### Querying Consignment Data

```clarity
;; Get consignment details
(contract-call? .ShipFlow get-consignment u1)

;; Get specific tracking checkpoint
(contract-call? .ShipFlow get-tracking-checkpoint u1 u0)

;; Get total number of checkpoints
(contract-call? .ShipFlow get-checkpoint-count u1)

;; Check delivery status
(contract-call? .ShipFlow is-delivered u1)

;; Get human-readable status
(contract-call? .ShipFlow get-status-string u2)
;; Returns: "In Transit"
```

### Cancelling a Consignment (Shipper Only)

```clarity
;; Can only cancel before pickup (status = Created)
(contract-call? .ShipFlow cancel-consignment u1)
```

## Contract Functions

### Administrative Functions

| Function | Access | Description |
|----------|--------|-------------|
| `transfer-ownership(new-owner)` | Owner | Transfer contract ownership to a new principal |
| `register-carrier(carrier)` | Owner | Authorize a carrier to update shipment statuses |
| `remove-carrier(carrier)` | Owner | Revoke carrier authorization |

### Core Functions

| Function | Access | Description |
|----------|--------|-------------|
| `create-consignment(carrier, recipient, origin, destination, description, weight-kg)` | Any | Create a new tokenized consignment |
| `update-status(consignment-id, new-status, location, notes)` | Carrier | Update consignment status and add tracking checkpoint |
| `cancel-consignment(consignment-id)` | Shipper | Cancel a consignment (only before pickup) |

### Read-Only Functions

| Function | Returns | Description |
|----------|---------|-------------|
| `get-contract-owner()` | principal | Returns the contract owner address |
| `get-total-consignments()` | uint | Returns total number of consignments created |
| `get-consignment(id)` | optional tuple | Returns consignment details |
| `get-tracking-checkpoint(id, index)` | optional tuple | Returns specific tracking checkpoint |
| `get-checkpoint-count(id)` | uint | Returns number of checkpoints for a consignment |
| `is-carrier-authorized(carrier)` | bool | Checks if a carrier is authorized |
| `get-status-string(status)` | string | Returns human-readable status |
| `get-consignment-owner(id)` | optional principal | Returns NFT owner of consignment |
| `is-delivered(id)` | bool | Checks if consignment is delivered |
| `get-current-status(id)` | optional uint | Returns current status code |

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
cd ShipFlow_contract
clarinet console
```

2. Deploy and test in the REPL environment.

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or `settings/Testnet.toml`.

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Verify deployment on the [Stacks Explorer](https://explorer.stacks.co/).

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`.

2. Generate and review deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Apply deployment (requires funded wallet):
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

4. Verify contract on [Stacks Explorer](https://explorer.stacks.co/).

### Post-Deployment Setup

1. Register initial authorized carriers:
```clarity
(contract-call? .ShipFlow register-carrier 'SP...)
```

2. Consider transferring ownership to a multisig for production use.

## Security Notes

### Access Control

- **Contract Owner**: Has exclusive rights to register/remove carriers and transfer ownership. Protect this account carefully.
- **Carriers**: Must be explicitly authorized before they can update shipment statuses. Regularly audit the carrier list.
- **Shippers**: Can create consignments and cancel only their own shipments (before pickup).
- **Recipients**: Automatically receive the NFT upon delivery confirmation.

### Status Validation

The contract enforces strict status transitions to prevent manipulation:

- Created -> Picked Up OR Cancelled
- Picked Up -> In Transit
- In Transit -> Out for Delivery OR In Transit (multiple transit points)
- Out for Delivery -> Delivered

### Best Practices

1. **Carrier Management**: Regularly audit and remove inactive or compromised carrier addresses.

2. **Ownership Security**: Consider using a multisig wallet for the contract owner in production environments.

3. **Input Validation**: All string inputs have maximum length limits enforced at the contract level.

4. **Immutable History**: Once a tracking checkpoint is recorded, it cannot be modified or deleted.

5. **NFT Custody**: The shipper holds the consignment NFT until delivery, at which point it automatically transfers to the recipient.

### Known Limitations

- Block height is used for timestamps rather than actual time, as Clarity does not have access to real-world timestamps.
- Maximum string lengths are enforced (100 characters for locations, 200 for descriptions/notes).
- Status transitions are one-way (cannot revert from In Transit back to Picked Up, etc.).

## License

This project is open source. See the LICENSE file for details.

---

Built with Clarity on Stacks
