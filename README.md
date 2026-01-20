# BandwidthVault

Next-generation connectivity protocol creating synthetic positions on millimeter wave deployment, distributed computing infrastructure, and ultra-low latency network expansion.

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

BandwidthVault is a decentralized finance (DeFi) protocol built on the Stacks blockchain using Clarity smart contracts. The protocol enables users to create synthetic positions backed by STX collateral, representing exposure to next-generation connectivity infrastructure including millimeter wave networks, distributed computing, and ultra-low latency systems.

The protocol introduces the `bandwidth-token`, a fungible token that represents synthetic ownership of connectivity infrastructure positions.

## Features

### Synthetic Position Management
- Create collateralized synthetic positions for three asset types
- Add collateral to existing positions to improve health ratios
- Close positions and reclaim collateral minus protocol fees
- Transfer positions between users with automatic balance updates

### Position Types
1. **Millimeter Wave (mmWave)** - Type ID: 1 - Exposure to millimeter wave deployment infrastructure
2. **Distributed Computing** - Type ID: 2 - Exposure to distributed computing infrastructure
3. **Ultra-Low Latency** - Type ID: 3 - Exposure to ultra-low latency network expansion

### Token Staking
- Stake bandwidth tokens to earn protocol rewards
- Flexible unstaking with tracked reward debt
- Block-height based reward calculations

### Protocol Governance
- Owner-controlled price feed updates
- Emergency pause functionality
- Treasury management for collected fees

## Technical Specifications

| Parameter | Value | Description |
|-----------|-------|-------------|
| Blockchain | Stacks | Bitcoin Layer 2 |
| Language | Clarity | Decidable smart contract language |
| Token Standard | SIP-010 Compatible | Fungible token |
| Minimum Collateral Ratio | 150% | Required for position creation |
| Liquidation Threshold | 120% | Positions below this can be liquidated |
| Protocol Fee | 0.5% (50 BPS) | Charged on position closure |
| Minimum Position Size | 1,000,000 micro-STX | 1 STX minimum |
| Max Positions Per User | 50 | List capacity limit |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission |
| u101 | ERR-INSUFFICIENT-BALANCE | Insufficient token/collateral balance |
| u102 | ERR-INVALID-AMOUNT | Invalid amount specified |
| u103 | ERR-POSITION-NOT-FOUND | Position does not exist or inactive |
| u104 | ERR-POSITION-ALREADY-EXISTS | Position already exists |
| u105 | ERR-INVALID-POSITION-TYPE | Invalid position type (must be 1, 2, or 3) |
| u106 | ERR-POSITION-LOCKED | Position is locked |
| u107 | ERR-INVALID-COLLATERAL | Invalid collateral specification |
| u108 | ERR-BELOW-MIN-COLLATERAL | Below minimum collateral requirement |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://docs.stacks.co/docs/cli) - For deployment
- Node.js 16+ (for testing utilities)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/BandwidthVault.git
cd BandwidthVault
```

2. Install Clarinet (if not already installed):
```bash
# macOS
brew install clarinet

# Linux/Windows
curl -L https://github.com/hirosystems/clarinet/releases/download/v2.0.0/clarinet-linux-x64.tar.gz | tar xz
```

3. Verify the installation:
```bash
cd BandwidthVault_contract
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Creating a Synthetic Position

Create a position with 10 STX collateral for millimeter wave exposure:

```clarity
;; Position type 1 = mmWave, collateral = 10,000,000 micro-STX (10 STX)
(contract-call? .BandwidthVault create-position u1 u10000000)
```

### Adding Collateral

Add 5 STX to an existing position:

```clarity
;; Add 5 STX to position ID 1
(contract-call? .BandwidthVault add-collateral u1 u5000000)
```

### Closing a Position

Close a position and withdraw collateral:

```clarity
;; Close position ID 1
(contract-call? .BandwidthVault close-position u1)
```

### Staking Tokens

Stake bandwidth tokens for rewards:

```clarity
;; Stake 1000 bandwidth tokens
(contract-call? .BandwidthVault stake-tokens u1000)
```

### Unstaking Tokens

Withdraw staked tokens:

```clarity
;; Unstake 500 tokens
(contract-call? .BandwidthVault unstake-tokens u500)
```

### Transferring a Position

Transfer position ownership to another user:

```clarity
;; Transfer position ID 1 to recipient
(contract-call? .BandwidthVault transfer-position u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Reading Protocol Statistics

```clarity
;; Get overall protocol stats
(contract-call? .BandwidthVault get-protocol-stats)
;; Returns: { total-positions, total-collateral, total-synthetic-minted, is-paused }

;; Get current prices
(contract-call? .BandwidthVault get-prices)
;; Returns: { mmwave, compute, latency }

;; Get position details
(contract-call? .BandwidthVault get-position u1)

;; Check if position is liquidatable
(contract-call? .BandwidthVault is-liquidatable u1)
```

## Contract Functions

### Public Functions

#### Position Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-position` | `position-type: uint, collateral: uint` | Creates a new synthetic position with specified collateral |
| `add-collateral` | `position-id: uint, amount: uint` | Adds collateral to an existing position |
| `close-position` | `position-id: uint` | Closes position, burns tokens, returns collateral minus fees |
| `transfer-position` | `position-id: uint, recipient: principal` | Transfers position ownership to another user |

#### Staking

| Function | Parameters | Description |
|----------|------------|-------------|
| `stake-tokens` | `amount: uint` | Stakes bandwidth tokens for rewards |
| `unstake-tokens` | `amount: uint` | Withdraws staked tokens |

#### Admin Functions (Owner Only)

| Function | Parameters | Description |
|----------|------------|-------------|
| `initialize` | none | One-time protocol initialization |
| `update-price` | `position-type: uint, new-price: uint` | Updates price feed for position type |
| `set-protocol-paused` | `paused: bool` | Pauses/unpauses the protocol |
| `withdraw-treasury` | `position-type: uint, amount: uint, recipient: principal` | Withdraws treasury funds |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-position` | `position-id: uint` | Position details (optional) |
| `get-user-position-ids` | `user: principal` | List of position IDs |
| `get-user-synthetic-balance` | `user: principal, position-type: uint` | Synthetic balance for type |
| `get-staking-info` | `user: principal` | Staking details (optional) |
| `get-protocol-stats` | none | Protocol statistics |
| `get-prices` | none | Current prices for all types |
| `get-treasury-balance` | `position-type: uint` | Treasury balance for type |
| `get-collateral-ratio` | `position-id: uint` | Collateral ratio percentage |
| `is-liquidatable` | `position-id: uint` | Boolean liquidation status |
| `get-bandwidth-balance` | `user: principal` | User's bandwidth token balance |

## Deployment Guide

### Testnet Deployment

1. Configure your Stacks testnet wallet in `Clarinet.toml`

2. Deploy to testnet:
```bash
cd BandwidthVault_contract
clarinet deployments apply --testnet
```

3. Verify deployment on [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Update `Clarinet.toml` with mainnet configuration:
```toml
[project]
name = "BandwidthVault"

[[project.contracts]]
path = "contracts/BandwidthVault.clar"
```

3. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

4. Initialize the protocol (owner only):
```clarity
(contract-call? .BandwidthVault initialize)
```

### Post-Deployment Checklist

- [ ] Verify contract deployment on Stacks Explorer
- [ ] Call `initialize` function as contract owner
- [ ] Set initial prices via `update-price` for each position type
- [ ] Test position creation with small amounts
- [ ] Monitor protocol statistics via `get-protocol-stats`

## Security Notes

### Collateralization Model

- All positions require 150% minimum collateralization
- Positions below 120% collateral ratio become eligible for liquidation
- Users should monitor their collateral ratios during price volatility

### Access Control

- Admin functions are restricted to `CONTRACT-OWNER` (deployer)
- Position modifications require owner authentication
- Emergency pause functionality available for security incidents

### Price Oracles

- Current implementation uses simulated price feeds set by the contract owner
- Production deployments should integrate with decentralized oracle solutions
- Price manipulation risks exist with centralized price feeds

### Known Limitations

- Maximum 50 positions per user (list capacity)
- No automated liquidation mechanism (liquidation eligibility check only)
- Price feeds are manually updated by contract owner

### Best Practices

1. **Monitor Positions**: Regularly check collateral ratios, especially during market volatility
2. **Maintain Buffer**: Keep collateral ratio well above the 120% liquidation threshold
3. **Verify Transactions**: Always verify transaction parameters before signing
4. **Test on Testnet**: Test all interactions on testnet before mainnet usage

### Audit Status

This contract should undergo professional security audits before mainnet deployment with significant value locked. Current implementation is suitable for testnet and development purposes.

## License

MIT License - See LICENSE file for details.

---

**Disclaimer**: This software is provided as-is. Users should conduct their own research and understand the risks associated with DeFi protocols before interacting with the contract.
