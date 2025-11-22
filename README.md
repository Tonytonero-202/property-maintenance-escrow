# Property Maintenance Escrow

A smart contract system for managing property maintenance payments through secure escrow mechanisms on the Stacks blockchain.

## Overview

The Property Maintenance Escrow system provides a trustless solution for managing payments between property owners and service providers (contractors). The system holds funds in escrow until maintenance work is verified as complete, protecting both parties from fraud and ensuring fair payment for services rendered.

## System Architecture

This project consists of two core smart contracts:

### 1. Maintenance Escrow Contract
The escrow contract securely holds funds designated for contractor work until specified conditions are met. It manages the entire lifecycle of a maintenance job from initial funding through final payment release.

**Key Features:**
- Secure fund holding for maintenance jobs
- Multi-party agreement system (owner, contractor, verifier)
- Time-based expiration for dispute resolution
- Refund mechanisms for cancelled or disputed work
- Job status tracking and audit trail

### 2. Completion Verifier Contract
The verifier contract confirms work completion before releasing funds to service providers. It provides an independent verification layer that ensures quality control and proper job completion.

**Key Features:**
- Independent verification of work completion
- Multi-criteria verification checklist
- Photographic evidence support via IPFS hash storage
- Quality scoring system
- Verification history and reputation tracking

## How It Works

1. **Job Creation**: Property owner creates an escrow with job details and deposits funds
2. **Contractor Assignment**: A service provider accepts the job and commits to completion
3. **Work Completion**: Contractor marks job as complete and submits proof
4. **Verification**: Independent verifier inspects work and confirms completion
5. **Payment Release**: Upon verification, funds are automatically released to contractor

## Use Cases

- **Residential Maintenance**: HVAC repairs, plumbing, electrical work
- **Property Management**: Regular maintenance for rental properties
- **Commercial Property**: Facility maintenance and repairs
- **HOA Services**: Community property maintenance
- **Emergency Repairs**: Fast-tracked verification for urgent work

## Benefits

### For Property Owners
- Funds protected until work is verified
- Clear audit trail of all transactions
- Dispute resolution mechanisms
- Quality assurance through verification

### For Contractors
- Guaranteed payment upon completion
- Reduced payment disputes
- Transparent terms and conditions
- Reputation building through verified completions

### For Verifiers
- Earn fees for verification services
- Build reputation through accurate assessments
- Clear verification criteria
- Liability protection through on-chain records

## Technical Stack

- **Blockchain**: Stacks (Bitcoin Layer 2)
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Vitest
- **Storage**: On-chain data with IPFS integration for media

## Security Features

- **Access Control**: Role-based permissions for all operations
- **Fund Safety**: Multi-signature requirements for high-value jobs
- **Time Locks**: Automatic refund after expiration periods
- **Dispute Resolution**: Built-in arbitration mechanisms
- **Audit Trail**: Complete history of all transactions and state changes

## Project Structure

```
property-maintenance-escrow/
├── contracts/
│   ├── maintenance-escrow.clar
│   └── completion-verifier.clar
├── tests/
│   ├── maintenance-escrow.test.ts
│   └── completion-verifier.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
└── README.md
```

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js v16 or higher
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/Tonytonero-202/property-maintenance-escrow.git

# Navigate to project directory
cd property-maintenance-escrow

# Check contracts
clarinet check

# Run tests
npm test
```

### Development

```bash
# Create a new contract
clarinet contract new <contract-name>

# Check contract syntax
clarinet check

# Run the console
clarinet console

# Deploy to devnet
clarinet integrate
```

## Configuration

Edit `Clarinet.toml` to configure:
- Contract deployment order
- Network settings
- Account configurations

## Testing

Tests are located in the `tests/` directory and use Vitest:

```bash
# Run all tests
npm test

# Run specific test file
npm test maintenance-escrow.test.ts

# Run with coverage
npm run test:coverage
```

## Deployment

### Devnet
```bash
clarinet integrate
```

### Testnet
```bash
clarinet deployment generate --testnet
clarinet deployment apply -p <deployment-plan>
```

### Mainnet
```bash
clarinet deployment generate --mainnet
clarinet deployment apply -p <deployment-plan>
```

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License.

## Support

For questions or support, please open an issue in the GitHub repository.

## Roadmap

- [ ] Multi-signature support for large jobs
- [ ] Integration with popular property management platforms
- [ ] Mobile app for verifiers
- [ ] Automated dispute resolution via DAO
- [ ] Insurance integration for contractor bonds
- [ ] Recurring maintenance scheduling

## Acknowledgments

Built with Clarity on the Stacks blockchain, leveraging Bitcoin's security for property maintenance escrow.
