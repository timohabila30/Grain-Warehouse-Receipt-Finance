# 🌾 Grain Warehouse Receipt Finance

A Clarity smart contract that enables farmers to use warehouse receipts as collateral for instant loans from local lenders. Built for the Stacks blockchain to provide liquidity solutions for agricultural communities.

## 🚀 Features

- **Digital Warehouse Receipts**: Issue on-chain receipts for grain deposits
- **Collateral-Based Loans**: Use receipts as collateral for STX loans
- **Automated Liquidation**: Smart contract enforces collateral rules
- **Auction System**: Defaulted collateral goes to public auction
- **Quality Tracking**: Grade-based grain quality assessment

## 📋 Contract Functions

### 🏪 Warehouse Operations
- `issue-receipt` - Create a warehouse receipt for grain deposits
- `get-receipt` - View receipt details
- `calculate-collateral-value` - Get collateral value for a receipt

### 💰 Loan Management
- `create-loan` - Request a loan using warehouse receipt as collateral
- `repay-loan` - Repay loan with interest to release collateral
- `get-loan` - View loan details
- `is-loan-overdue` - Check if a loan has exceeded its due date

### 🔨 Liquidation & Auctions
- `liquidate-loan` - Liquidate overdue loans (lender only)
- `place-bid` - Bid on auctioned collateral
- `close-auction` - Finalize completed auctions
- `get-auction` - View auction details

## 🛠️ Usage

### Issue a Warehouse Receipt
```clarity
(contract-call? .grain-warehouse-receipt-finance issue-receipt
  "wheat" u1000 u5 u1)
```

### Create a Loan
```clarity
(contract-call? .grain-warehouse-receipt-finance create-loan
  'SP1234567890 u500000 u1 u1000 u144)
```

### Repay Loan
```clarity
(contract-call? .grain-warehouse-receipt-finance repay-loan u1)
```

### Place Auction Bid
```clarity
(contract-call? .grain-warehouse-receipt-finance place-bid u1 u600000)
```

## 📊 Data Structures

### Warehouse Receipt
- **farmer**: Receipt owner
- **grain-type**: Type of grain stored  
- **quantity**: Amount in storage units
- **quality-grade**: Grade from 1-10
- **issue-date**: Block height when issued
- **warehouse-id**: Warehouse facility identifier

### Loan
- **borrower/lender**: Loan parties
- **amount**: Loan amount in microSTX
- **collateral-id**: Associated receipt ID
- **interest-rate**: Rate in basis points (e.g., 1000 = 10%)
- **due-date**: Block height deadline
- **status**: "active", "repaid", or "defaulted"

## ⚖️ Collateral Rules

- Minimum 2:1 collateral ratio (receipt value must be 2x loan amount)
- Collateral value calculated as `quantity × 1000` microSTX
- Loans default if not repaid by due date
- Defaulted collateral goes to 24-hour auction (144 blocks)

## 🎯 Example Workflow

1. 👨‍🌾 **Farmer** deposits 1000 units of wheat, gets receipt #1
2. 💳 **Farmer** requests 500,000 μSTX loan using receipt as collateral  
3. 🏦 **Lender** approves and loan is created automatically
4. ⏰ **Farmer** repays loan + interest before due date, or...
5. 🔨 **Lender** liquidates overdue loan, starting auction
6. 🏆 **Highest bidder** wins grain ownership after auction closes

## 🔐 Security Features

- Owner-only receipt operations
- Borrower/lender authorization checks
- Collateral ratio enforcement
- Time-locked auction periods
- Automatic fund transfers

## 🏗️ Development

Built with [Clarinet](https://github.com/hirosystems/clarinet) for the Stacks blockchain.

```bash
# Test the contract
clarinet test

# Deploy to devnet
clarinet deploy --devnet
```

## 📄 License

MIT License - Built for agricultural financial inclusion.
