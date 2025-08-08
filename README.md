# Media Subscription Platform Smart Contract

A decentralized media monetization platform built on the Stacks blockchain using Clarity smart contracts. This contract enables content creators and media publishers to monetize their digital content through individual purchases and time-based memberships.

## Features

- **Multi-Modal Monetization**: Support for both one-time purchases and subscription-based access
- **Revenue Sharing**: Configurable revenue split between publishers and platform
- **Access Control**: Automated content access verification based on purchase status
- **Membership Management**: Time-based subscriptions with automatic expiration
- **Publisher Dashboard**: Revenue tracking and withdrawal functionality
- **Platform Administration**: Fee management and administrative controls

## Contract Architecture

### Core Data Structures

- **Media Catalog**: Registry of all available media items with pricing and metadata
- **Customer Purchases**: Record of user purchases and membership status
- **Publisher Revenue**: Earnings ledger for content creators

### Revenue Model

- Publishers set their own pricing and revenue share percentage (0-100%)
- Platform takes a configurable commission (default 5%)
- Revenue is automatically distributed upon purchase
- Publishers can withdraw earnings at any time

## Public Functions

### Publisher Functions

#### `add-media-item`
Register new media content for monetization.
```clarity
(add-media-item media-item-id item-cost-stx publisher-share-percentage metadata-link membership-available membership-duration-blocks)
```
- `media-item-id`: Unique identifier for the content
- `item-cost-stx`: Price in STX tokens
- `publisher-share-percentage`: Revenue share (base 1000, e.g., 950 = 95%)
- `metadata-link`: URI to content metadata (max 256 chars)
- `membership-available`: Enable subscription model
- `membership-duration-blocks`: Subscription length in blocks

#### `claim-publisher-revenue`
Withdraw accumulated earnings to publisher wallet.
```clarity
(claim-publisher-revenue)
```

### Customer Functions

#### `purchase-media-access`
Buy access to media content (one-time or subscription).
```clarity
(purchase-media-access media-item-id)
```

#### `cancel-membership`
Terminate active subscription early.
```clarity
(cancel-membership media-item-id)
```

### Administrative Functions

#### `modify-platform-fee`
Update platform commission rate (admin only).
```clarity
(modify-platform-fee new-fee-rate)
```

#### `change-system-admin`
Transfer administrative privileges (admin only).
```clarity
(change-system-admin new-admin)
```

## Read-Only Functions

- `get-media-details`: Retrieve media item information
- `get-purchase-details`: Check customer purchase history
- `get-publisher-balance`: View publisher's withdrawable earnings
- `check-media-access`: Verify user's access permissions

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u1 | ERR-ACCESS-DENIED | Unauthorized operation |
| u2 | ERR-INVALID-PRICE-CONFIG | Invalid pricing parameters |
| u3 | ERR-ALREADY-PURCHASED | Duplicate purchase attempt |
| u4 | ERR-MEDIA-NOT-EXISTS | Media item not found |
| u5 | ERR-INSUFFICIENT-FUNDS | Insufficient STX balance |
| u6 | ERR-MEMBERSHIP-EXPIRED | Subscription has expired |
| u7 | ERR-INVALID-DURATION | Invalid subscription duration |
| u8 | ERR-INVALID-MEDIA-ID | Invalid media identifier |
| u9 | ERR-INVALID-URI | Invalid metadata URI |
| u10 | ERR-INVALID-ADMIN | Invalid administrator address |

## Usage Examples

### Publishing Content
```clarity
;; Register a media item with 30-day subscription
(contract-call? .media-platform add-media-item 
    u1                    ;; media-item-id
    u1000000             ;; 1 STX price
    u900                 ;; 90% to publisher
    u"https://metadata-uri.com/item1"
    true                 ;; membership available
    u4320)               ;; ~30 days in blocks
```

### Purchasing Access
```clarity
;; Buy access to media item #1
(contract-call? .media-platform purchase-media-access u1)
```

### Checking Access
```clarity
;; Verify user access to content
(contract-call? .media-platform check-media-access 'SP1ABC... u1)
```

## Security Features

- **Reentrancy Protection**: Balance cleared before transfers
- **Access Control**: Admin functions restricted to authorized users
- **Input Validation**: Comprehensive parameter validation
- **Zero Address Check**: Protection against invalid administrator transfers

## Deployment Requirements

- Stacks blockchain environment
- Clarity smart contract support
- Sufficient STX for deployment and initial operations
