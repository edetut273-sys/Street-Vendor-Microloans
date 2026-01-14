# Street Vendor Microloans

A decentralized microloan system designed for informal economy workers, enabling access to capital through flexible group guarantee structures and peer-based accountability.

## Overview

Street Vendor Microloans provides small business loans to street vendors and informal economy workers who typically lack access to traditional banking services. The system leverages blockchain technology to create transparent, trustless lending mechanisms with community-based guarantees.

## Core Features

### Group Guarantee Structure
- Peer-based lending model where groups of vendors support each other
- Collective liability reduces individual risk
- Community accountability improves repayment rates

### Dynamic Interest Rates
- Interest rates adjust based on group performance
- Historical repayment data influences future terms
- Rewards groups with strong payment records

### Transparent Tracking
- All loan disbursements recorded on-chain
- Real-time payment monitoring
- Immutable repayment history

## Smart Contracts

### loan-disburser
Issues microloans to street vendors with dynamic interest calculation based on:
- Individual borrower history
- Group repayment performance
- Loan amount and duration
- Risk assessment factors

**Key Functions:**
- Create new loan applications
- Disburse approved loans
- Calculate dynamic interest rates
- Track loan status and balances
- Process repayments

### peer-guarantee-monitor
Manages the group guarantee mechanism and tracks collective liability:
- Monitors group member payments
- Calculates collective liability across group members
- Manages default scenarios
- Distributes guarantee obligations

**Key Functions:**
- Register guarantee groups
- Add/remove group members
- Track individual member payments
- Calculate group performance metrics
- Handle defaults and redistribute obligations

## Use Cases

### Street Vendors
Individual vendors can access working capital to:
- Purchase inventory
- Upgrade equipment
- Expand business operations
- Handle emergency expenses

### Vendor Groups
Communities of vendors can:
- Form mutual guarantee groups
- Access better interest rates through collective performance
- Support members during financial hardship
- Build creditworthiness together

## Benefits

### For Borrowers
- **Access**: Loans without traditional credit requirements
- **Flexibility**: Repayment terms adapted to informal income streams
- **Community**: Peer support and shared responsibility
- **Growth**: Capital for business expansion

### For Lenders
- **Risk Mitigation**: Group guarantees reduce default risk
- **Transparency**: All transactions visible on blockchain
- **Performance Data**: Historical data for informed decisions
- **Social Impact**: Support informal economy development

## Technical Architecture

Built on the Stacks blockchain using Clarity smart contracts:
- **Clarity**: Smart contract language with decidability guarantees
- **Stacks**: Bitcoin-secured Layer 1 blockchain
- **No Cross-Contract Calls**: Self-contained contract design
- **Deterministic**: Predictable execution and gas costs

## Getting Started

### Prerequisites
- Clarinet installed
- Node.js and npm
- Git

### Installation
```bash
# Clone the repository
git clone <repository-url>
cd Street-Vendor-Microloans

# Install dependencies
npm install

# Check contracts
clarinet check

# Run tests
npm test
```

### Development
```bash
# Create new contract
clarinet contract new <contract-name>

# Test in console
clarinet console

# Deploy to testnet
clarinet deploy --testnet
```

## Project Structure

```
Street-Vendor-Microloans/
├── contracts/           # Clarity smart contracts
├── tests/              # Contract test files
├── settings/           # Network configurations
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml       # Project configuration
└── package.json        # Dependencies
```

## Configuration

Edit `Clarinet.toml` to configure:
- Contract deployments
- Network settings
- Account configurations

## Testing

Run comprehensive test suite:
```bash
npm test
```

Tests cover:
- Loan creation and disbursement
- Interest rate calculations
- Group guarantee mechanics
- Payment tracking
- Default handling

## Security Considerations

- **Input Validation**: All parameters validated before execution
- **Access Control**: Proper authorization checks
- **Overflow Protection**: Safe arithmetic operations
- **Reentrancy**: Not applicable in Clarity
- **Determinism**: Predictable contract behavior

## Roadmap

- [ ] Launch on testnet
- [ ] Community testing phase
- [ ] Mainnet deployment
- [ ] Mobile application interface
- [ ] Integration with payment providers
- [ ] Multi-currency support

## Contributing

Contributions welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request

## License

MIT License - See LICENSE file for details

## Contact

For questions or support, please open an issue on GitHub.

## Acknowledgments

Built to empower informal economy workers and street vendors worldwide through accessible financial services.
