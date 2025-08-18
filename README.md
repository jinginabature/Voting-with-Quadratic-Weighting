# 🗳️ Voting with Quadratic Weighting

> 🐋 **Prevent whales from dominating governance** with quadratic voting mechanics

## 📋 Overview

This smart contract implements a quadratic voting system on the Stacks blockchain where the cost of votes increases quadratically with the number of votes cast. This prevents wealthy participants from overwhelming governance decisions while still allowing proportional influence.

## 🔥 Key Features

- **🧮 Quadratic Cost Function**: Vote cost = (number of votes)²
- **⚖️ Fair Governance**: Reduces whale dominance in voting
- **💰 STX Burning**: Votes cost STX tokens that are burned
- **⏰ Time-bounded Proposals**: Configurable voting periods
- **📊 Transparent Results**: Public vote tallies and outcomes

## 🛠️ How It Works

### Voting Power Calculation
```
Max Votes = √(STX Balance)
Vote Cost = (Vote Weight)²
```

**Example**: With 10,000 STX balance:
- Max voting power: 100 votes
- 1 vote costs: 1 STX
- 10 votes cost: 100 STX  
- 100 votes cost: 10,000 STX

## 📖 Usage Instructions

### 🏗️ Creating a Proposal
```clarity
(contract-call? .voting-with-quadratic-weighting create-proposal 
  "Proposal Title" 
  "Detailed description of the proposal" 
  u1440) ;; Voting period in blocks (~10 days)
```

### 🗳️ Casting Votes
```clarity
;; Vote YES with weight of 5 (costs 25 STX)
(contract-call? .voting-with-quadratic-weighting vote 
  u1          ;; proposal-id
  true        ;; vote choice (true = yes, false = no)
  u5)         ;; vote weight
```

### 🔍 Checking Voting Power
```clarity
(contract-call? .voting-with-quadratic-weighting get-voting-power 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### 📊 Getting Results
```clarity
(contract-call? .voting-with-quadratic-weighting get-proposal-result u1)
```

## 🎯 Functions

### Public Functions
- `create-proposal` - Create a new governance proposal
- `vote` - Cast weighted votes on a proposal  
- `finalize-proposal` - Finalize voting after period ends

### Read-Only Functions
- `get-proposal` - Get proposal details
- `get-vote` - Get specific vote information
- `get-voting-power` - Calculate max voting power for an address
- `get-vote-cost` - Calculate cost for a given vote weight
- `is-voting-active` - Check if voting is currently active

## 💡 Benefits

- **🛡️ Whale Protection**: Quadratic costs prevent dominance
- **🤝 Democratic**: More balanced representation  
- **💸 Economic Incentive**: STX burning creates real cost
- **🔒 Transparent**: All votes and results on-chain
- **⚡ Efficient**: Optimized Clarity implementation

## 🚀 Deployment

1. Deploy using Clarinet:
```bash
clarinet deploy
```

2. Interact via Clarinet console or integrate with your dApp

## 📈 Example Scenarios

### Scenario 1: Large Holder
- Balance: 1,000,000 STX
- Max votes: 1,000
- Cost for 100 votes: 10,000 STX
- Cost for 1,000 votes: 1,000,000 STX (entire balance!)

### Scenario 2: Small Holder  
- Balance: 100 STX
- Max votes: 10
- Cost for 5 votes: 25 STX
- Cost for 10 votes: 100 STX (entire balance!)

## 🔐 Security Features

- ✅ Prevents double voting beyond weight limits
- ✅ Time-bounded voting periods
- ✅ Owner-only proposal finalization
- ✅ STX burning prevents spam
- ✅ Comprehensive error handling

---

Built with ❤️ for fair governance on Stacks 🔥
