# Meridian Finance Protocol

A trustless, Bitcoin-backed decentralized lending protocol built on Stacks blockchain, enabling secure micro-lending with cryptographic collateralization.

## Overview

Meridian Finance Protocol introduces a novel approach to decentralized lending by leveraging Bitcoin's security model through the Stacks blockchain. The protocol facilitates peer-to-pool lending where borrowers can obtain liquidity by depositing collateral, while lenders earn yield by contributing to the capital reserve.

## Core Features

###  Capital Reserve System
- **Creditor Contributions**: Lenders deposit STX tokens into a shared capital reserve
- **Automated Disbursement**: Loans are automatically disbursed from the reserve upon obligation origination
- **Yield Generation**: Contributors earn interest proportional to their stake (implementation expandable)

###  Collateralized Obligations
- **Overcollateralization**: Minimum 150% collateral-to-loan ratio ensures protocol solvency
- **Flexible Terms**: Borrowers can customize loan duration based on their needs
- **Transparent Interest**: Simple interest calculation at 5% APR (configurable)

###  Autonomous Liquidation
- **Health Monitoring**: Real-time collateralization ratio tracking
- **Liquidation Incentives**: 10% reward for liquidators who restore protocol health
- **Protection Mechanism**: Safeguards lender capital against market volatility

###  Protocol Governance
- **Adjustable Parameters**: Administrative controls for commission rates
- **Transparent Metrics**: Real-time protocol statistics and health monitoring
- **Immutable Core Logic**: Battle-tested smart contract architecture

## Technical Architecture

### Smart Contract Structure

```
Meridian Finance Protocol
├── Capital Reserve Management
│   ├── contribute-to-reserve()
│   └── withdraw-from-reserve()
├── Obligation Lifecycle
│   ├── originate-obligation()
│   ├── settle-obligation()
│   └── liquidate-obligation()
└── Analytics & Monitoring
    ├── calculate-accrued-interest()
    ├── calculate-total-obligation()
    └── get-protocol-metrics()
```

### Key Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| Minimum Collateral Ratio | 150% | Required overcollateralization threshold |
| Standard APR | 5% | Default annual percentage rate |
| Protocol Commission | 2% | Platform fee on settled obligations |
| Liquidation Incentive | 10% | Reward for liquidators |

## How It Works

### For Creditors (Lenders)

1. **Contribute**: Deposit STX tokens to the capital reserve
2. **Earn**: Automatically earn interest as obligations are settled
3. **Withdraw**: Retrieve contributions plus accrued yield at any time

### For Debtors (Borrowers)

1. **Collateralize**: Deposit 150%+ collateral in STX
2. **Borrow**: Receive loan principal from the capital reserve
3. **Repay**: Settle obligation with interest to reclaim collateral

### For Liquidators

1. **Monitor**: Track undercollateralized obligations via `is-obligation-vulnerable()`
2. **Liquidate**: Call `liquidate-obligation()` when threshold breached
3. **Profit**: Receive 10% of collateral as compensation

## Getting Started

### Prerequisites

- Stacks wallet (Hiro, Xverse, or Leather)
- STX tokens for transactions
- Clarity development environment (for deployment)

### Deployment

```bash
# Clone the repository
git clone https://github.com/onyekachukwu05/Meridian-Finance.git

# Navigate to project directory
cd meridian-protocol

# Deploy to Stacks testnet
clarinet deploy --testnet

# Deploy to mainnet (ensure thorough testing)
clarinet deploy --mainnet
```

### Interacting with the Protocol

```clarity
;; Contribute to capital reserve
(contract-call? .meridian-finance contribute-to-reserve u1000000)

;; Originate a credit obligation
(contract-call? .meridian-finance originate-obligation 
  u500000    ;; principal amount
  u750000    ;; security deposit (150% collateral)
  u52560)    ;; term duration (1 year in blocks)

;; Settle an obligation
(contract-call? .meridian-finance settle-obligation u1)

;; Check protocol health
(contract-call? .meridian-finance get-protocol-metrics)
```

## Security Considerations

- **Auditing Required**: Contract should undergo professional security audit before mainnet deployment
- **Collateral Management**: Always maintain collateral ratios above 150% to avoid liquidation
- **Price Oracle Integration**: Future versions should integrate real-time price feeds
- **Bitcoin Integration**: Production implementation should utilize actual BTC collateral via sBTC

## Roadmap

- [ ] Integration with sBTC for native Bitcoin collateral
- [ ] Dynamic interest rate models based on utilization
- [ ] Governance token for decentralized parameter adjustment
- [ ] Advanced liquidation Dutch auction mechanisms
- [ ] Cross-collateral support (multiple asset types)
- [ ] Mobile application for seamless UX