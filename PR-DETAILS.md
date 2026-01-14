## Overview

This pull request implements the core smart contracts for the Street Vendor Microloans platform, enabling decentralized microlending with group guarantee mechanisms and dynamic interest rates.

## Changes

### New Contracts

#### loan-disburser.clar (356 lines)
Complete implementation of the loan disbursement system with the following features:

**Core Functionality:**
- Loan application creation with dynamic interest rate calculation
- Loan disbursement by contract owner
- Payment processing with automatic status updates
- Default handling and tracking
- Group performance-based interest rate adjustments

**Key Features:**
- Dynamic interest rates (3-15%) based on group success rates
- Borrower history tracking across multiple loans
- Group performance metrics integration
- Comprehensive loan lifecycle management
- Contract balance management and funding

**Public Functions:**
- `create-loan-application` - Apply for a new loan
- `disburse-loan` - Release funds to approved borrower
- `make-payment` - Process loan repayments
- `mark-default` - Handle defaulted loans
- `fund-contract` - Add liquidity to contract
- `initialize-group` - Set up new guarantee group

**Read-Only Functions:**
- `get-loan` - Retrieve loan details
- `get-borrower-history` - View borrower track record
- `get-group-performance` - Check group metrics
- `calculate-total-due` - Calculate total repayment amount
- `get-contract-stats` - View system-wide statistics

#### peer-guarantee-monitor.clar (445 lines)
Complete implementation of the group guarantee tracking system:

**Core Functionality:**
- Guarantee group creation and management
- Member enrollment with guarantee commitments
- Payment tracking across group members
- Default obligation calculation and distribution
- Collective liability management

**Key Features:**
- Groups support 3-10 members
- Automatic shared obligation calculation on defaults
- Member activity and payment history tracking
- Group performance metrics
- Guarantee pool management

**Public Functions:**
- `create-guarantee-group` - Start a new group
- `join-group` - Add member with guarantee amount
- `record-loan-disbursement` - Track new group loan
- `record-payment` - Log member payments
- `record-loan-completion` - Update on loan closure
- `handle-default` - Distribute default obligations
- `settle-guarantee-obligation` - Process guarantee payments
- `remove-member` - Remove inactive member
- `update-guarantee-amount` - Adjust member guarantee

**Read-Only Functions:**
- `get-group` - Retrieve group details
- `get-member` - View member information
- `get-member-groups` - Check member's group memberships
- `calculate-member-liability` - Compute current liability
- `get-group-performance-metrics` - View group statistics
- `get-system-stats` - System-wide metrics

### Data Structures

**loan-disburser:**
- Loans map with complete loan lifecycle data
- Borrower history tracking defaults and repayments
- Group performance metrics for interest calculation

**peer-guarantee-monitor:**
- Guarantee groups with member counts and pool tracking
- Group members with individual payment history
- Payment records with timestamps and loan references
- Default obligations with shared liability calculations

## Technical Details

**Language:** Clarity smart contracts  
**Lines of Code:** 801 (combined)  
**Validation:** All contracts pass `clarinet check` ✓  
**Standards:** No cross-contract calls, self-contained design

## Interest Rate Algorithm

The system uses a sophisticated dynamic interest rate calculation:

- **Base Rate:** 5% (500 basis points)
- **Range:** 3-15% based on performance
- **Group Success > 80%:** Rate reduction of 1%
- **Group Success < 50%:** Rate increase of 3%
- Considers individual borrower default history
- Rewards strong group performance with better rates

## Security Considerations

- Authorization checks on all administrative functions
- Input validation on amounts and parameters
- Safe arithmetic to prevent overflows
- Status checks before state transitions
- Principal-based access control

## Testing

Contracts validated with `clarinet check`:
- ✓ 2 contracts checked
- ✓ Syntax validation passed
- 22 warnings (standard untrusted input advisories)

## Benefits

### For Borrowers
- Access to capital without traditional credit requirements
- Lower interest rates through group performance
- Transparent terms and tracking

### For Groups
- Collective liability spreads risk
- Performance-based incentives
- Community-driven accountability

### For System
- Automated interest rate adjustments
- Comprehensive tracking and metrics
- Scalable group-based model

## Deployment Notes

Both contracts are ready for deployment to devnet/testnet. The system requires:
1. Contract owner initialization
2. Initial funding via `fund-contract`
3. Group creation before loan applications
4. Member enrollment in guarantee groups

## Next Steps

- Deploy contracts to testnet
- Integrate with frontend application
- Implement comprehensive test suite
- Add monitoring and analytics
- Community testing and feedback
