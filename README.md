# ResearchChoice

ResearchChoice is a peer-driven system for scientific funding decisions and investigation priorities built on the Stacks blockchain. This decentralized platform enables researchers to propose projects, stake tokens for voting, and collectively decide on funding allocation for scientific research through a transparent and democratic process.

## Features

- **Proposal Submission**: Researchers can submit funding proposals with detailed descriptions and requested amounts
- **Stake-Based Voting**: Community members vote on proposals by staking STX tokens, ensuring skin in the game
- **Democratic Decision Making**: Proposals are approved or rejected based on majority voting with economic participation
- **Transparent Funding**: Approved proposals receive funding through an immutable smart contract process
- **Stake Recovery**: Voters can withdraw their stakes after voting periods end
- **Time-Bounded Voting**: Each proposal has a defined voting period (default 24 hours)
- **Minimum Stake Requirements**: Ensures meaningful participation with configurable minimum stake amounts

## Technical Specifications

- **Blockchain**: Stacks (STX)
- **Smart Contract Language**: Clarity
- **Clarity Version**: 2
- **Epoch**: 2.5
- **Default Voting Period**: 144 blocks (~24 hours)
- **Default Minimum Stake**: 1,000,000 micro-STX (1 STX)

## Installation

### Prerequisites

- [Clarinet CLI](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)
- Stacks wallet for interaction

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ResearchChoice
```

2. Navigate to the contract directory:
```bash
cd ResearchChoice_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Deploying the Contract

```bash
clarinet deploy --testnet
```

### Submitting a Research Proposal

```clarity
(contract-call? .ResearchChoice submit-proposal
  "AI Safety Research"
  "Investigating alignment problems in large language models with focus on safety mechanisms and robustness testing"
  u50000000000) ;; 50,000 STX in micro-STX
```

### Voting on a Proposal

```clarity
;; Vote YES with 5 STX stake
(contract-call? .ResearchChoice vote-on-proposal
  u1 ;; proposal-id
  true ;; vote (true = yes, false = no)
  u5000000) ;; stake amount in micro-STX
```

### Finalizing a Proposal

```clarity
(contract-call? .ResearchChoice finalize-proposal u1)
```

### Withdrawing Stake After Voting

```clarity
(contract-call? .ResearchChoice withdraw-stake u1)
```

## Contract Functions Documentation

### Public Functions

#### `submit-proposal`
Submit a new research proposal for community voting.

**Parameters:**
- `title` (string-ascii 100): Proposal title
- `description` (string-ascii 500): Detailed description
- `funding-requested` (uint): Amount in micro-STX

**Returns:** `(response uint uint)` - Proposal ID on success

**Requirements:**
- Must stake minimum amount (default 1 STX)

#### `vote-on-proposal`
Vote on an active proposal with token stake.

**Parameters:**
- `proposal-id` (uint): ID of the proposal
- `vote` (bool): true for YES, false for NO
- `stake-amount` (uint): Amount to stake in micro-STX

**Returns:** `(response bool uint)`

**Requirements:**
- Voting period must be active
- User must not have voted already
- Must meet minimum stake requirement

#### `finalize-proposal`
Finalize voting and determine proposal outcome.

**Parameters:**
- `proposal-id` (uint): ID of the proposal to finalize

**Returns:** `(response (string-ascii 20) uint)` - Final status

**Requirements:**
- Voting period must have ended
- Proposal must be in "active" status

#### `fund-proposal`
Fund an approved proposal (owner only).

**Parameters:**
- `proposal-id` (uint): ID of approved proposal
- `amount` (uint): Funding amount in micro-STX

**Returns:** `(response bool uint)`

**Requirements:**
- Only contract owner can call
- Proposal must be approved
- Amount cannot exceed requested funding

#### `withdraw-stake`
Withdraw staked tokens after voting period ends.

**Parameters:**
- `proposal-id` (uint): ID of the proposal

**Returns:** `(response bool uint)`

**Requirements:**
- Voting period must have ended
- User must have voted on the proposal

### Read-Only Functions

#### `get-proposal`
Retrieve proposal details by ID.

#### `get-vote`
Get voting details for a specific voter and proposal.

#### `get-user-stakes`
Get total staked amount for a user.

#### `get-proposal-stakes`
Get total stakes for a specific proposal.

#### `get-next-proposal-id`
Get the next available proposal ID.

#### `get-min-stake-amount`
Get current minimum stake requirement.

#### `get-voting-period`
Get current voting period in blocks.

#### `is-proposal-active`
Check if a proposal is still accepting votes.

### Owner Functions

#### `set-min-stake-amount`
Update minimum stake requirement (owner only).

#### `set-voting-period`
Update voting period duration (owner only).

## Deployment Guide

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`
2. Ensure sufficient STX for deployment costs
3. Deploy using Clarinet:
```bash
clarinet deploy --mainnet
```

### Verification

After deployment, verify the contract using:
```bash
clarinet console
```

Test basic functions:
```clarity
(contract-call? .ResearchChoice get-min-stake-amount)
(contract-call? .ResearchChoice get-voting-period)
```

## Testing

Run the test suite:
```bash
npm test
```

Run tests with coverage:
```bash
npm run test:report
```

Watch mode for development:
```bash
npm run test:watch
```

## Security Notes

### Access Controls
- Only the contract owner can fund proposals and modify system parameters
- Proposal submission requires minimum stake to prevent spam
- Voting requires economic participation through staking

### Economic Security
- Stake-based voting aligns incentives with quality decision making
- Minimum stake requirements prevent low-effort participation
- Stakes are returned after voting periods to encourage participation

### Time-Based Security
- Fixed voting periods prevent indefinite proposal states
- Block height-based timing ensures predictable execution
- Voting finalization requires explicit action to prevent stale states

### Potential Risks
- **Whale Voting**: Large stake holders may have disproportionate influence
- **Coordination Attacks**: Coordinated voting groups could manipulate outcomes
- **Front-running**: Proposal visibility might enable strategic voting timing

### Recommendations
- Monitor voting patterns for unusual activity
- Consider implementing quadratic voting for more democratic participation
- Regular audits of funded proposals and outcomes
- Community governance for parameter updates

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | err-owner-only | Function restricted to contract owner |
| u101 | err-not-found | Requested resource not found |
| u102 | err-already-exists | Resource already exists or action already performed |
| u103 | err-insufficient-funds | Insufficient funds for operation |
| u104 | err-voting-closed | Voting period has ended |
| u105 | err-already-voted | User has already voted on this proposal |
| u106 | err-invalid-amount | Amount does not meet requirements |
| u107 | err-unauthorized | Action not authorized for current user |

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Run the test suite
6. Submit a pull request

## License

This project is licensed under the ISC License.

## Version

Current version: 1.0.0

For questions or support, please open an issue in the repository.