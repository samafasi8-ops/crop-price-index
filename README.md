A decentralized oracle network for tracking real-time commodity prices on the blockchain. This smart contract system enables trusted price reporters to submit and verify agricultural commodity prices, creating a transparent and immutable record of market data.

## Overview

The Crop Price Index smart contract provides a reliable infrastructure for recording and querying crop prices across multiple commodities. Price reporters can submit verified price data, while farmers, traders, and market participants can access historical and current pricing information.

## Key Features

- **Multi-Commodity Support**: Track prices for wheat, corn, rice, soybeans, cotton, coffee, and more
- **Trusted Oracle Network**: Only authorized price reporters can submit data
- **Historical Price Tracking**: Complete price history with timestamps
- **Price Statistics**: Calculate average prices over time periods
- **Reporter Management**: Admin controls for adding/removing trusted sources
- **Price Validation**: Ensures data integrity with timestamp verification

## Core Functionality

### Price Submission
Authorized reporters submit price updates with:
- Commodity identifier
- Price per unit (in micro-units for precision)
- Location/region information
- Timestamp verification

### Price Queries
Users can:
- Get current prices for any commodity
- Retrieve historical price data
- Calculate average prices over periods
- View price reporter information

### Access Control
- Contract owner manages oracle network
- Add or remove price reporters
- Pause/unpause price submissions
- Update contract parameters

## Data Structure

Prices are stored with:
- Commodity name and ID
- Price value (6 decimal precision)
- Reporter principal
- Block height and timestamp
- Region/market identifier

## Use Cases

1. **Agricultural Trading**: Real-time price discovery for farmers and buyers
2. **Supply Chain Finance**: Price-based smart contract triggers
3. **Market Analysis**: Historical data for trend analysis
4. **Insurance Products**: Weather and price-indexed crop insurance
5. **Commodity Derivatives**: Transparent price feeds for DeFi products

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
clarinet check
clarinet test
```

### Usage Example

Query current wheat price:
```clarity
(contract-call? .crop-price-index get-current-price "WHEAT")
```

Submit new price (reporters only):
```clarity
(contract-call? .crop-price-index submit-price "WHEAT" u450000 "US-MIDWEST")
```

## Security Considerations

- Only authorized reporters can submit prices
- Timestamp validation prevents backdating
- Admin functions protected by contract owner checks
- Price bounds validation to prevent erroneous data

## Contract Architecture

The system uses a single, self-contained contract with:
- Maps for price storage and reporter registry
- Public functions for price submission and queries
- Read-only functions for data retrieval
- Admin functions for network management

## Testing

Run the test suite:
```bash
clarinet test
```

## License

MIT License
