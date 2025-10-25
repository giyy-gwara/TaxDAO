# TaxDAO

A decentralized property assessment dispute resolution system built on the Stacks blockchain. TaxDAO enables property owners to challenge tax assessments through transparent citizen consensus voting.

## Overview

TaxDAO provides a transparent, decentralized mechanism for resolving property tax assessment disputes. Property owners can submit disputes when they believe their property has been incorrectly assessed, and registered citizens vote to determine whether the proposed reassessment is justified. This creates a fair, community-driven process that replaces traditional bureaucratic appeals.

## Features

- **Citizen Registration**: Open registration system for voters (configurable for production environments)
- **Property Registration**: Administrative function to register properties with initial assessments
- **Dispute Submission**: Property owners can challenge their assessments with detailed reasoning
- **Democratic Voting**: Registered citizens vote on disputes during a defined voting period
- **Automatic Finalization**: Disputes are resolved based on quorum requirements and approval thresholds
- **Transparent Process**: All votes and outcomes are recorded on-chain
- **Time-Bound Voting**: Fixed voting periods ensure timely resolution
- **Quorum Requirements**: Minimum participation thresholds prevent low-quality decisions

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 3
- **Contract Version**: 1.0.0
- **Epoch**: Latest

### Voting Parameters

- **Voting Period**: 144 blocks (~24 hours, assuming 10-minute blocks)
- **Minimum Quorum**: 3 votes required to finalize a dispute
- **Approval Threshold**: 60% approval rate needed for dispute acceptance

### Error Codes

- `ERR_UNAUTHORIZED (u100)`: Caller lacks required permissions
- `ERR_NOT_FOUND (u101)`: Requested resource does not exist
- `ERR_ALREADY_EXISTS (u102)`: Resource already exists
- `ERR_INVALID_AMOUNT (u103)`: Invalid assessment amount provided
- `ERR_DISPUTE_CLOSED (u104)`: Dispute is no longer accepting votes
- `ERR_ALREADY_VOTED (u105)`: Voter has already cast their vote
- `ERR_NOT_CITIZEN (u106)`: Caller is not a registered citizen
- `ERR_INVALID_STATUS (u107)`: Dispute status is invalid for operation
- `ERR_VOTING_PERIOD_ACTIVE (u108)`: Voting period has not ended

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://docs.stacks.co/docs/write-smart-contracts/cli-installation) (optional)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd TaxDAO
```

2. Install Clarinet (if not already installed):
```bash
# macOS
brew install clarinet

# Other platforms - see https://github.com/hirosystems/clarinet
```

3. Verify installation:
```bash
cd TaxDAO_contract
clarinet --version
```

4. Run tests:
```bash
clarinet test
```

5. Start local development environment:
```bash
clarinet console
```

## Usage Examples

### Register as a Citizen Voter

```clarity
(contract-call? .TaxDAO register-citizen)
```

### Register a Property (Admin Only)

```clarity
(contract-call? .TaxDAO register-property
    "PROP-001"
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    u500000)
```

### Submit a Dispute

```clarity
(contract-call? .TaxDAO submit-dispute
    "PROP-001"
    u450000
    u"Property value decreased due to structural issues")
```

### Vote on a Dispute

```clarity
;; Vote in favor
(contract-call? .TaxDAO vote-on-dispute u0 true)

;; Vote against
(contract-call? .TaxDAO vote-on-dispute u0 false)
```

### Finalize a Dispute

```clarity
(contract-call? .TaxDAO finalize-dispute u0)
```

### Query Functions

```clarity
;; Check citizen status
(contract-call? .TaxDAO is-citizen 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get property assessment
(contract-call? .TaxDAO get-property-assessment "PROP-001")

;; Get dispute details
(contract-call? .TaxDAO get-dispute u0)

;; Check if voting is active
(contract-call? .TaxDAO is-voting-active u0)

;; Get approval rate
(contract-call? .TaxDAO get-approval-rate u0)

;; Get statistics
(contract-call? .TaxDAO get-dispute-count)
(contract-call? .TaxDAO get-citizen-count)
```

## Contract Functions Documentation

### Public Functions

#### `register-citizen`
Registers the caller as a citizen voter eligible to vote on disputes.

- **Parameters**: None
- **Returns**: `(ok true)` on success
- **Access**: Public
- **Errors**: `ERR_ALREADY_EXISTS` if already registered

#### `register-property`
Registers a property with its initial assessment value.

- **Parameters**:
  - `property-id`: Unique property identifier (string-ascii 64)
  - `owner`: Principal address of the property owner
  - `assessed-value`: Initial assessment value in microSTX (uint)
- **Returns**: `(ok true)` on success
- **Access**: Contract owner only
- **Errors**: `ERR_UNAUTHORIZED`, `ERR_INVALID_AMOUNT`

#### `submit-dispute`
Allows a property owner to dispute their current assessment.

- **Parameters**:
  - `property-id`: Property identifier (string-ascii 64)
  - `proposed-assessment`: Proposed new assessment value (uint)
  - `reason`: Explanation for the dispute (string-utf8 500)
- **Returns**: `(ok dispute-id)` with the new dispute ID
- **Access**: Property owner only
- **Errors**: `ERR_NOT_FOUND`, `ERR_UNAUTHORIZED`, `ERR_INVALID_AMOUNT`

#### `vote-on-dispute`
Allows registered citizens to vote on an active dispute.

- **Parameters**:
  - `dispute-id`: ID of the dispute (uint)
  - `vote-for`: True to approve, false to reject (bool)
- **Returns**: `(ok true)` on success
- **Access**: Registered citizens only
- **Errors**: `ERR_NOT_FOUND`, `ERR_NOT_CITIZEN`, `ERR_DISPUTE_CLOSED`, `ERR_ALREADY_VOTED`

#### `finalize-dispute`
Finalizes a dispute after the voting period ends, applying the result.

- **Parameters**:
  - `dispute-id`: ID of the dispute to finalize (uint)
- **Returns**: `(ok true)` if approved, `(ok false)` if rejected
- **Access**: Public (anyone can trigger after voting period)
- **Errors**: `ERR_NOT_FOUND`, `ERR_INVALID_STATUS`, `ERR_VOTING_PERIOD_ACTIVE`
- **Requirements**: Voting period must be ended, minimum quorum must be met

### Read-Only Functions

#### `is-citizen`
Checks if an address is a registered citizen.

- **Parameters**: `address` (principal)
- **Returns**: `(ok bool)`

#### `get-property-assessment`
Retrieves property assessment details.

- **Parameters**: `property-id` (string-ascii 64)
- **Returns**: `(ok (optional {...}))` containing owner, assessed-value, last-update

#### `get-dispute`
Retrieves dispute details.

- **Parameters**: `dispute-id` (uint)
- **Returns**: `(ok (optional {...}))` containing all dispute information

#### `get-vote`
Retrieves a specific voter's vote on a dispute.

- **Parameters**: `dispute-id` (uint), `voter` (principal)
- **Returns**: `(ok (optional {...}))` containing vote and voted-at

#### `is-voting-active`
Checks if a dispute is currently accepting votes.

- **Parameters**: `dispute-id` (uint)
- **Returns**: `(ok bool)`

#### `get-dispute-count`
Returns the total number of disputes created.

- **Returns**: `(ok uint)`

#### `get-citizen-count`
Returns the total number of registered citizens.

- **Returns**: `(ok uint)`

#### `get-approval-rate`
Calculates the approval percentage for a dispute.

- **Parameters**: `dispute-id` (uint)
- **Returns**: `(ok uint)` - percentage (0-100)

## Deployment Guide

### Local Testnet Deployment

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy_contract TaxDAO
```

### Testnet Deployment

1. Configure your deployment settings in `TaxDAO_contract/settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `TaxDAO_contract/settings/Mainnet.toml`

2. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

**Important**: Review and test thoroughly before mainnet deployment. Consider professional security audits for production use.

## Workflow

### Complete Dispute Resolution Process

1. **Setup Phase**:
   - Contract owner registers properties with initial assessments
   - Citizens register as voters

2. **Dispute Submission**:
   - Property owner identifies an incorrect assessment
   - Owner submits dispute with proposed value and reasoning
   - Dispute enters "active" status
   - Voting period of 144 blocks (~24 hours) begins

3. **Voting Phase**:
   - Registered citizens review dispute details
   - Each citizen casts one vote (for or against)
   - Votes are recorded immutably on-chain

4. **Finalization**:
   - After voting period expires, anyone can trigger finalization
   - System checks minimum quorum (3 votes)
   - Calculates approval rate
   - If >= 60% approval: dispute is approved, assessment is updated
   - If < 60% approval: dispute is rejected, assessment remains unchanged
   - Dispute status changes to "approved" or "rejected"

## Security Notes

### Current Implementation

- **Citizen Registration**: Currently open to anyone for demonstration purposes
- **Property Registration**: Restricted to contract owner
- **Dispute Submission**: Restricted to property owners only
- **Voting**: Restricted to registered citizens
- **One Vote Per Citizen**: Enforced through dispute-votes mapping
- **Time-Locked Voting**: Disputes can only be finalized after voting period ends
- **Immutable Votes**: Once cast, votes cannot be changed

### Production Considerations

1. **Citizen Verification**: Implement real-world identity verification before allowing citizen registration. Consider integrating with existing identity systems or using Stacks naming system (BNS).

2. **Property Verification**: Enhance property registration with additional validation and metadata (location, property type, square footage, etc.).

3. **Sybil Resistance**: The current implementation allows unlimited citizen registration. Production systems should implement:
   - Identity verification requirements
   - Staking mechanisms
   - Reputation systems
   - Cooldown periods between registrations

4. **Governance**: Consider implementing:
   - Upgradeable parameters (voting period, quorum, thresholds)
   - Multi-signature control for administrative functions
   - Emergency pause functionality

5. **Economic Security**: Add mechanisms to prevent spam:
   - Require STX deposits for dispute submission (refunded if approved)
   - Implement dispute submission fees
   - Reward accurate voters

6. **Audit Requirements**: Before mainnet deployment:
   - Conduct professional security audit
   - Perform extensive testing with edge cases
   - Test with realistic voting scenarios
   - Verify integer overflow protection

7. **Privacy Considerations**: All votes and dispute details are public on-chain. Consider if this transparency level is appropriate for your use case.

8. **Data Integrity**: Property IDs are user-provided strings. In production:
   - Use standardized property identification systems
   - Validate format and uniqueness
   - Consider using hash-based identifiers

## Contributing

Contributions are welcome. Please ensure all tests pass and follow Clarity best practices.

## License

Specify your license here.

## Contact

For questions, issues, or suggestions, please open an issue in the repository.
