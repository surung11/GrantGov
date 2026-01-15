# GrantGov

Community-driven governance platform for decentralized fund management and grant approvals featuring application scoring and batched distribution mechanics.

## Overview

GrantGov is a comprehensive governance smart contract built on the Stacks blockchain using the Clarity programming language. It enables communities to collectively manage treasury funds, submit and review grant applications, and distribute funds through a transparent, decentralized process.

## Features

- **Grant Application System**: Users can submit grant applications with titles, descriptions, and requested funding amounts
- **Reviewer-Based Scoring**: Designated reviewers can score applications on a 0-100 scale with comments
- **Community Voting**: Token holders can vote for or against applications during the voting period
- **Automated Approval**: Applications are automatically approved or rejected based on score thresholds and vote outcomes
- **Batched Distribution**: Approved grants are organized into batches for efficient fund distribution
- **Treasury Management**: Built-in treasury system for depositing and tracking community funds
- **Role-Based Access Control**: Owner-managed reviewer system with activity tracking
- **Configurable Governance**: Adjustable voting periods and approval thresholds

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Clarity Version | 3 |
| Min Voting Period | 144 blocks (~1 day) |
| Max Voting Period | 4320 blocks (~30 days) |
| Default Voting Period | 1008 blocks (~7 days) |
| Score Range | 0-100 |
| Approval Threshold | 60% average score + 50% vote approval |

### Application Status Codes

| Status | Code | Description |
|--------|------|-------------|
| PENDING | 0 | Newly submitted application |
| UNDER_REVIEW | 1 | Application has received at least one review |
| APPROVED | 2 | Application passed review and voting |
| REJECTED | 3 | Application did not meet approval criteria |
| FUNDED | 4 | Grant funds have been claimed |

### Error Codes

| Error | Code | Description |
|-------|------|-------------|
| ERR-NOT-AUTHORIZED | u100 | Caller lacks permission for this action |
| ERR-ALREADY-INITIALIZED | u101 | Contract has already been initialized |
| ERR-NOT-INITIALIZED | u102 | Contract must be initialized first |
| ERR-INVALID-AMOUNT | u103 | Amount must be greater than zero |
| ERR-INSUFFICIENT-FUNDS | u104 | Treasury lacks sufficient funds |
| ERR-APPLICATION-NOT-FOUND | u105 | Application ID does not exist |
| ERR-INVALID-STATUS | u106 | Application is in wrong status for this action |
| ERR-ALREADY-VOTED | u107 | User has already voted/scored this application |
| ERR-VOTING-CLOSED | u108 | Voting period has ended |
| ERR-VOTING-OPEN | u109 | Voting period is still active |
| ERR-INVALID-SCORE | u110 | Score must be between 0 and 100 |
| ERR-NOT-REVIEWER | u111 | Caller is not an active reviewer |
| ERR-BATCH-NOT-FOUND | u112 | Batch ID does not exist |
| ERR-BATCH-ALREADY-DISTRIBUTED | u113 | Batch has already been distributed |
| ERR-APPLICATION-NOT-APPROVED | u114 | Application must be approved to claim |
| ERR-ALREADY-CLAIMED | u115 | Grant has already been claimed |
| ERR-INVALID-BATCH | u116 | Batch is not ready for claims |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher) - for testing
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/GrantGov.git
cd GrantGov
```

2. Install Clarinet if not already installed:
```bash
# macOS
brew install clarinet

# Linux/Windows
# Visit https://github.com/hirosystems/clarinet/releases
```

3. Verify installation:
```bash
cd GrantGov_contract
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Initialize the Contract (Owner Only)

```clarity
(contract-call? .GrantGov initialize)
```

### Deposit Funds to Treasury

```clarity
;; Deposit 1,000,000 microSTX (1 STX) to the treasury
(contract-call? .GrantGov deposit-funds u1000000)
```

### Submit a Grant Application

```clarity
(contract-call? .GrantGov submit-application
    u"Community Developer Portal"
    u"Building a comprehensive developer portal with documentation, tutorials, and interactive examples to help onboard new developers to our ecosystem."
    u5000000000)
```

### Add a Reviewer (Owner Only)

```clarity
(contract-call? .GrantGov add-reviewer 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9H6VN4)
```

### Score an Application (Reviewer Only)

```clarity
;; Score application #1 with 75/100 and a comment
(contract-call? .GrantGov score-application
    u1
    u75
    u"Strong proposal with clear deliverables. Recommend funding with milestone-based releases.")
```

### Vote on an Application

```clarity
;; Vote in favor of application #1
(contract-call? .GrantGov vote-on-application u1 true)

;; Vote against application #2
(contract-call? .GrantGov vote-on-application u2 false)
```

### Finalize Application Review

```clarity
;; Can only be called after voting period ends
(contract-call? .GrantGov finalize-application u1)
```

### Distribute a Batch (Owner Only)

```clarity
(contract-call? .GrantGov distribute-batch u1)
```

### Claim Approved Grant (Applicant Only)

```clarity
(contract-call? .GrantGov claim-grant u1)
```

### Query Application Status

```clarity
(contract-call? .GrantGov get-application u1)
(contract-call? .GrantGov get-vote-tally u1)
(contract-call? .GrantGov get-application-average-score u1)
(contract-call? .GrantGov is-voting-open u1)
```

## Contract Functions Documentation

### Administrative Functions

| Function | Access | Description |
|----------|--------|-------------|
| `initialize` | Owner | Initializes the contract and creates the first distribution batch |
| `add-reviewer (principal)` | Owner | Adds a new reviewer to the system |
| `remove-reviewer (principal)` | Owner | Deactivates a reviewer |
| `set-voting-period (uint)` | Owner | Updates the voting period (144-4320 blocks) |
| `transfer-ownership (principal)` | Owner | Transfers contract ownership to a new address |
| `create-new-batch` | Owner | Creates a new distribution batch |
| `distribute-batch (uint)` | Owner | Marks a batch as ready for claims |

### Grant Application Functions

| Function | Access | Description |
|----------|--------|-------------|
| `submit-application (title, description, amount)` | Public | Submit a new grant application |
| `score-application (id, score, comment)` | Reviewer | Score an application (0-100) |
| `vote-on-application (id, support)` | Public | Cast a vote for or against an application |
| `finalize-application (id)` | Public | Finalize review after voting ends |
| `claim-grant (id)` | Applicant | Claim funds for an approved application |

### Treasury Functions

| Function | Access | Description |
|----------|--------|-------------|
| `deposit-funds (amount)` | Public | Deposit STX into the treasury |

### Read-Only Functions

| Function | Returns | Description |
|----------|---------|-------------|
| `get-application (id)` | Optional tuple | Get application details |
| `get-application-score (id, reviewer)` | Optional tuple | Get a specific reviewer's score |
| `get-vote-tally (id)` | Optional tuple | Get vote counts for an application |
| `get-user-vote (id, voter)` | Optional tuple | Get a user's vote on an application |
| `get-batch (id)` | Optional tuple | Get distribution batch details |
| `get-batch-application (batch-id, app-id)` | Optional tuple | Get batch assignment details |
| `get-reviewer (principal)` | Optional tuple | Get reviewer status and stats |
| `get-treasury-balance` | uint | Current treasury balance |
| `get-total-distributed` | uint | Total funds distributed to date |
| `get-application-count` | uint | Total number of applications submitted |
| `get-current-batch-id` | uint | ID of the current active batch |
| `get-voting-period` | uint | Current voting period in blocks |
| `get-contract-owner` | principal | Current contract owner address |
| `is-contract-initialized` | bool | Whether contract has been initialized |
| `get-application-average-score (id)` | Response uint | Calculate average score for an application |
| `is-voting-open (id)` | Response bool | Check if voting is still open |

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
cd GrantGov_contract
clarinet console
```

2. Deploy and test interactively in the REPL.

### Testnet Deployment

1. Configure your deployment in `Clarinet.toml` or use the Clarinet deployment plan.

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet first.

2. Generate mainnet deployment:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully.

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

After deployment, the contract owner must:

1. **Initialize the contract**:
```clarity
(contract-call? .GrantGov initialize)
```

2. **Add initial reviewers**:
```clarity
(contract-call? .GrantGov add-reviewer 'REVIEWER_ADDRESS)
```

3. **Fund the treasury**:
```clarity
(contract-call? .GrantGov deposit-funds u<AMOUNT>)
```

## Security Notes

### Access Control

- Only the contract owner can initialize the contract, manage reviewers, create batches, and distribute funds
- Only active reviewers can score applications
- Only the original applicant can claim their approved grant funds
- Ownership can be transferred but this action is irreversible

### Voting Integrity

- Each address can only vote once per application
- Each reviewer can only score an application once
- Votes and scores cannot be changed after submission
- Voting is time-bound by block height

### Fund Safety

- Funds can only be distributed from batches that have been explicitly marked for distribution
- Claims require the batch to be distributed and the application to be approved
- Treasury balance is tracked internally and validated before transfers
- Double-claim protection prevents applicants from claiming multiple times

### Recommendations

1. **Multi-sig Ownership**: Consider using a multi-signature wallet as the contract owner for enhanced security
2. **Reviewer Vetting**: Carefully vet reviewers before adding them to the system
3. **Gradual Funding**: Start with smaller treasury deposits and increase as the system proves reliable
4. **Monitor Activity**: Regularly review voting patterns and reviewer scores for anomalies
5. **Audit**: Have the contract audited by a professional security firm before mainnet deployment

### Known Limitations

- Voting power is fixed at 1 per address (no token-weighted voting)
- Application titles limited to 100 UTF-8 characters
- Application descriptions limited to 500 UTF-8 characters
- Reviewer comments limited to 200 UTF-8 characters
- No built-in upgrade mechanism - deploy a new contract for upgrades

## Project Structure

```
GrantGov/
├── README.md
└── GrantGov_contract/
    ├── Clarinet.toml
    ├── contracts/
    │   └── GrantGov.clar
    └── tests/
        └── (test files)
```

## License

This project is open source. Please review the license file for terms and conditions.

## Contributing

Contributions are welcome. Please submit issues and pull requests to the project repository.
