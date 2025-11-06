# 🚀 Cross-Chain NFT Teleporter

> 🌉 Bridge your NFTs across different blockchains seamlessly with lock/mint mechanics

## 📋 Overview

The Cross-Chain NFT Teleporter is a Clarity smart contract that enables secure NFT transfers between different blockchain networks. Lock your NFT on one chain and mint a representation on another, with full cross-chain verification and burn/mint mechanics.

## ✨ Features

- 🔒 **Lock & Unlock**: Secure NFT locking mechanism on origin chains
- 🏭 **Mint & Burn**: Create and destroy cross-chain representations
- ✅ **Cross-Chain Verification**: Operator-based verification system
- 👑 **Admin Controls**: Emergency functions and operator management
- 📊 **Batch Operations**: Process multiple verifications at once
- 🛡️ **Security First**: Multiple validation layers and error handling
- 💰 **Dynamic Fee System**: Configurable fees with operator revenue sharing

## 🎯 Core Functions

### 🎨 NFT Operations
- `mint-original(recipient)` - Mint new original NFT
- `transfer(token-id, sender, recipient)` - Transfer NFT (if not locked)

### 🌉 Cross-Chain Operations
- `lock-for-teleport(token-id, destination-chain)` - Lock NFT for cross-chain transfer
- `unlock-from-teleport(token-id)` - Unlock previously locked NFT
- `mint-cross-chain(recipient, original-chain, original-token-id)` - Mint cross-chain representation
- `burn-cross-chain(token-id)` - Burn cross-chain representation

### ✅ Verification System
- `verify-cross-chain-lock(chain-id, token-id)` - Verify cross-chain lock
- `batch-verify-tokens(verifications)` - Batch verify multiple tokens

### 👑 Admin Functions
- `set-chain-operator(chain-id, operator)` - Set chain operator
- `remove-chain-operator(chain-id)` - Remove chain operator
- `toggle-teleporter()` - Enable/disable teleporter
- `emergency-unlock(token-id)` - Emergency unlock function
- `emergency-burn(token-id)` - Emergency burn function
- `set-default-fee(amount)` - Set default teleportation fee
- `set-chain-fee(chain-id, amount)` - Set chain-specific fee
- `withdraw-fees(amount)` - Withdraw collected protocol fees

### 💰 Fee Management
- `withdraw-operator-earnings()` - Operators claim their earned fees
- `get-teleport-fee(chain-id)` - Query fee for specific chain
- `get-total-fees-collected()` - View total protocol fees
- `get-operator-earnings(operator)` - Check operator earnings
- `get-fee-stats()` - Get comprehensive fee statistics

## 📖 Read-Only Functions

- `get-last-token-id()` - Get the last minted token ID
- `get-token-uri(token-id)` - Get token metadata URI
- `get-owner(token-id)` - Get token owner
- `get-locked-token-info(token-id)` - Get lock information
- `get-cross-chain-info(token-id)` - Get cross-chain metadata
- `is-chain-operator(chain-id)` - Check if chain has operator
- `get-chain-operator(chain-id)` - Get chain operator address
- `is-token-verified(chain-id, token-id)` - Check verification status
- `is-teleporter-enabled()` - Check if teleporter is active
- `get-token-metadata(token-id)` - Get complete token metadata
- `get-chain-stats(chain-id)` - Get chain statistics

## 🚀 Quick Start

### 1️⃣ Deploy Contract
```bash
clarinet deploy --testnet
```

### 2️⃣ Set Up Chain Operator
```clarity
(contract-call? .cross-chain-nft-teleporter set-chain-operator u2 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### 3️⃣ Configure Fees (Optional)
```clarity
(contract-call? .cross-chain-nft-teleporter set-chain-fee u2 u2000000)
```

### 4️⃣ Mint Original NFT
```clarity
(contract-call? .cross-chain-nft-teleporter mint-original 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### 5️⃣ Lock for Teleportation (with fee payment)
```clarity
(contract-call? .cross-chain-nft-teleporter lock-for-teleport u1 u2)
```

### 6️⃣ Verify Cross-Chain Lock
```clarity
(contract-call? .cross-chain-nft-teleporter verify-cross-chain-lock u1 u1)
```

### 7️⃣ Mint on Destination Chain
```clarity
(contract-call? .cross-chain-nft-teleporter mint-cross-chain 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG u1 u1)
```

### 8️⃣ Withdraw Operator Earnings
```clarity
(contract-call? .cross-chain-nft-teleporter withdraw-operator-earnings)
```

## 🔄 Cross-Chain Flow

```
Origin Chain (A)          Destination Chain (B)
     │                           │
     ├─ 1. Lock NFT              │
     ├─ 2. Emit Event ──────────▶├─ 3. Verify Lock
     │                           ├─ 4. Mint Representation
     │                           │
     ├─ 5. Verify Burn ◀─────────├─ 6. Burn Representation
     ├─ 7. Unlock NFT            │
     │                           │
```

## 🛠️ Development

### Prerequisites
- 📦 [Clarinet](https://github.com/hirosystems/clarinet)
- 🦀 Rust toolchain
- 📝 VS Code (recommended)

### Testing
```bash
clarinet test
```

### Console
```bash
clarinet console
```

## ⚠️ Error Codes

| Code | Description |
|------|-------------|
| `u100` | Owner only operation |
| `u101` | Token not found |
| `u102` | Token already locked |
| `u103` | Token not locked |
| `u104` | Invalid chain |
| `u105` | Unauthorized operation |
| `u106` | Token already minted |
| `u107` | Invalid token |
| `u108` | Insufficient fee payment |
| `u109` | No fees available for withdrawal |

## 🔐 Security Features

- 🎭 **Role-based Access**: Owner and operator permissions
- 🚨 **Emergency Functions**: Admin emergency unlock/burn
- ✋ **Transfer Restrictions**: Locked tokens cannot be transferred
- 🔍 **Verification Required**: Cross-chain operations need verification
- 🛑 **Circuit Breaker**: Toggle teleporter functionality
- 💸 **Fee Enforcement**: Automatic fee collection on teleportation

## 💰 Economic Model

- **Default Fee**: 1,000,000 micro-STX (1 STX) per teleportation
- **Operator Share**: 20% of each fee goes to the destination chain operator
- **Protocol Share**: 80% goes to the protocol treasury
- **Customizable**: Fees can be set per chain for flexibility
- **Withdrawable**: Operators can claim earnings anytime

## 🤝 Contributing

1. 🍴 Fork the repository
2. 🌿 Create a feature branch
3. 💻 Make your changes
4. 🧪 Run tests
5. 📝 Submit a pull request

## 📄 License

MIT License - feel free to use this contract in your projects!

## 🌟 Support

Found this useful? Give it a ⭐ on GitHub!

---

*Built with ❤️ using Clarity and Clarinet*
