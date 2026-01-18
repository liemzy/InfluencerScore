# InfluencerScore

A decentralized influencer authenticity reputation oracle built on the Stacks blockchain. This smart contract tracks follower genuineness, engagement metrics, and sponsored content transparency using on-chain verification to provide trustworthy reputation scores for social media influencers.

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

InfluencerScore addresses the growing need for transparency in influencer marketing by providing an immutable, on-chain reputation system. The contract enables:

- Verification of follower authenticity (detecting fake followers)
- Tracking of engagement metrics quality
- Monitoring sponsored content disclosure compliance
- Historical reputation tracking through score snapshots

The system uses authorized oracles to submit verification data, ensuring data integrity while maintaining decentralization.

## Features

### Reputation Scoring System
- **Composite Score**: Weighted combination of three key metrics (0-1000 scale)
- **Follower Genuineness Score** (35% weight): Measures the ratio of genuine to total followers
- **Engagement Score** (35% weight): Evaluates engagement rate quality with optimal range detection
- **Transparency Score** (30% weight): Tracks sponsored content disclosure compliance

### Oracle-Based Verification
- Authorized oracle network for submitting verification data
- Multi-oracle support with owner-controlled authorization
- Verification records with data hash integrity checks

### Sponsored Content Registry
- On-chain registration of sponsored posts
- Disclosure tracking for regulatory compliance
- Oracle verification of content authenticity

### Historical Tracking
- Score snapshots for reputation history
- Verification audit trail
- Timestamp-based record keeping

### Reputation Tiers
- **Excellent**: Score 700-1000
- **High**: Score 400-699
- **Medium**: Score 200-399
- **Low**: Score 0-199
- **Unverified**: No metrics available

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Score Range | 0-1000 |
| Engagement Rate Unit | Basis points (100 = 1%) |

### Score Weights
| Metric | Weight |
|--------|--------|
| Follower Genuineness | 35% |
| Engagement | 35% |
| Transparency | 30% |

### Error Codes
| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller is not the contract owner |
| u101 | ERR-INFLUENCER-NOT-FOUND | Influencer not registered |
| u102 | ERR-INFLUENCER-ALREADY-EXISTS | Influencer already registered |
| u103 | ERR-INVALID-SCORE | Score value out of bounds |
| u104 | ERR-ORACLE-NOT-AUTHORIZED | Caller is not an authorized oracle |
| u105 | ERR-INVALID-METRICS | Invalid metric values provided |
| u106 | ERR-CONTENT-NOT-FOUND | Sponsored content not found |
| u107 | ERR-ALREADY-VERIFIED | Content already verified |
| u108 | ERR-INVALID-PLATFORM | Invalid platform identifier |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) - For deployment
- Node.js 16+ (for testing utilities)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/InfluencerScore.git
cd InfluencerScore
```

2. Install Clarinet (if not already installed):
```bash
# macOS
brew install clarinet

# Windows (using winget)
winget install clarinet

# Linux
curl -L https://github.com/hirosystems/clarinet/releases/download/v1.8.0/clarinet-linux-x64.tar.gz | tar xz
```

3. Verify installation:
```bash
clarinet --version
```

4. Run tests:
```bash
cd InfluencerScore_contract
clarinet test
```

5. Launch local console:
```bash
clarinet console
```

## Usage Examples

### Register as an Influencer

```clarity
;; Register with platform ID and platform name
(contract-call? .InfluencerScore register-influencer "instagram_handle_123" "instagram")
```

### Submit Follower Verification (Oracle Only)

```clarity
;; Oracle submits follower genuineness data
(contract-call? .InfluencerScore submit-follower-verification
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; influencer principal
    u100000                                       ;; total followers
    u85000                                        ;; genuine followers
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef  ;; data hash
)
```

### Submit Engagement Verification (Oracle Only)

```clarity
;; Oracle submits engagement metrics (rate in basis points: 350 = 3.5%)
(contract-call? .InfluencerScore submit-engagement-verification
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; influencer principal
    u350                                          ;; avg engagement rate (3.5%)
    0xabcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890  ;; data hash
)
```

### Register Sponsored Content

```clarity
;; Influencer registers sponsored post with disclosure
(contract-call? .InfluencerScore register-sponsored-content
    0xfedcba0987654321fedcba0987654321fedcba0987654321fedcba0987654321  ;; content hash
    "instagram"                                                          ;; platform
    true                                                                 ;; disclosed as sponsored
)
```

### Query Influencer Reputation

```clarity
;; Get full metrics
(contract-call? .InfluencerScore get-influencer-metrics 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get score breakdown
(contract-call? .InfluencerScore get-score-breakdown 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get reputation tier
(contract-call? .InfluencerScore get-reputation-tier 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
;; Returns: "excellent", "high", "medium", "low", or "unverified"
```

### Admin Functions (Contract Owner Only)

```clarity
;; Add an authorized oracle
(contract-call? .InfluencerScore add-oracle 'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE)

;; Remove an authorized oracle
(contract-call? .InfluencerScore remove-oracle 'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE)
```

## Contract Functions

### Admin Functions

| Function | Access | Description |
|----------|--------|-------------|
| `add-oracle` | Owner | Authorize a principal as a verification oracle |
| `remove-oracle` | Owner | Revoke oracle authorization |

### Influencer Functions

| Function | Access | Description |
|----------|--------|-------------|
| `register-influencer` | Public | Register as an influencer with platform details |
| `deactivate-influencer` | Influencer | Deactivate own influencer account |
| `register-sponsored-content` | Influencer | Register sponsored content with disclosure status |

### Oracle Functions

| Function | Access | Description |
|----------|--------|-------------|
| `submit-follower-verification` | Oracle | Submit follower genuineness verification data |
| `submit-engagement-verification` | Oracle | Submit engagement metrics verification data |
| `verify-sponsored-content` | Oracle | Verify registered sponsored content |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-influencer-profile` | Get influencer profile data |
| `get-influencer-metrics` | Get full metrics for an influencer |
| `get-composite-score` | Get the composite reputation score |
| `get-score-breakdown` | Get detailed score breakdown by category |
| `get-score-snapshot` | Get historical score snapshot |
| `get-snapshot-count` | Get number of score snapshots |
| `get-sponsored-content` | Get sponsored content details |
| `get-content-count` | Get total sponsored content count |
| `get-verification-record` | Get verification record details |
| `is-oracle` | Check if principal is authorized oracle |
| `get-total-influencers` | Get total registered influencers |
| `get-total-sponsored-content` | Get total sponsored content count |
| `get-total-verifications` | Get total verifications performed |
| `is-influencer-active` | Check if influencer is registered and active |
| `get-reputation-tier` | Get reputation tier classification |

## Deployment Guide

### Testnet Deployment

1. Configure your deployment settings in `Clarinet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Generate mainnet deployment:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

1. Add authorized oracles:
```clarity
(contract-call? .InfluencerScore add-oracle 'ORACLE_PRINCIPAL_ADDRESS)
```

2. Verify oracle authorization:
```clarity
(contract-call? .InfluencerScore is-oracle 'ORACLE_PRINCIPAL_ADDRESS)
```

## Security Notes

### Access Control
- **Contract Owner**: Only the deploying address can add/remove oracles. This address is set at deployment and cannot be changed.
- **Oracle Authorization**: Only authorized oracles can submit verification data. Carefully vet oracle operators before authorization.
- **Influencer Self-Management**: Influencers can only modify their own profiles and content.

### Data Integrity
- **Data Hashes**: All verification submissions include a data hash for off-chain data integrity verification.
- **Immutable History**: Score snapshots and verification records are immutable once created.
- **Timestamp Verification**: All records include block height timestamps for audit trails.

### Best Practices
1. **Oracle Security**: Ensure oracle private keys are securely managed. Consider multi-sig solutions for oracle operations.
2. **Rate Limiting**: Consider implementing off-chain rate limiting for oracle submissions to prevent spam.
3. **Data Validation**: The contract validates input bounds but off-chain systems should perform additional validation.
4. **Audit Trail**: Maintain off-chain records that correspond to on-chain data hashes for dispute resolution.

### Known Limitations
- Score calculations use integer arithmetic; precision is limited to the 0-1000 scale.
- Platform IDs are not verified on-chain; off-chain validation is required.
- The contract owner cannot be transferred; plan deployment address carefully.

### Audit Status
This contract should undergo a professional security audit before mainnet deployment with significant value at stake.

## License

MIT License - See LICENSE file for details.

---

Built on [Stacks](https://stacks.co) | Powered by [Clarity](https://clarity-lang.org)
