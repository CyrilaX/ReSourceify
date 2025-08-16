# ReSourceify
### Resource Market Smart Contract

A decentralized marketplace for trading industrial waste and byproducts built on the Stacks blockchain. This smart contract enables businesses to efficiently monetize their waste materials while helping other companies find sustainable raw materials.

## Overview

The Resource Market contract facilitates peer-to-peer trading of industrial waste materials using STX tokens. Sellers can list their waste materials with detailed specifications, and buyers can purchase them directly through the blockchain, promoting circular economy principles and reducing industrial waste.

## Features

- **Decentralized Listings**: Create and manage waste material listings
- **Secure Transactions**: STX-based payments with escrow functionality
- **Market Fees**: 2% transaction fee for marketplace sustainability
- **Emergency Controls**: Contract pause functionality for admin emergencies
- **Inventory Management**: Update listing quantities for partial fulfillment
- **Transparent Pricing**: Public cost calculation and fee structure
- **Event Logging**: Comprehensive transaction history and audit trails

## Contract Architecture

### Constants
- `CONTRACT-OWNER`: The deployer of the contract
- `MARKET-FEE-PERCENT`: 2% fee on all transactions
- Error codes for various failure scenarios

### Data Structures

#### Listings Map
```clarity
{
    seller: principal,
    material-type: (string-ascii 40),
    description-url: (string-ascii 256),
    quantity-kg: uint,
    price-ustx-per-kg: uint,
    is-active: bool
}
```

### Core Functions

## Public Functions

### `create-listing`
Creates a new listing for waste materials.

**Parameters:**
- `material-type` (string-ascii 40): Type of waste material
- `description-url` (string-ascii 256): URL to detailed specifications
- `quantity-kg` (uint): Available quantity in kilograms  
- `price-ustx-per-kg` (uint): Price per kilogram in micro-STX

**Returns:** `(response uint uint)` - New listing ID on success

**Example:**
```clarity
(contract-call? .resource-market-v1 create-listing 
    "Steel Scrap" 
    "https://example.com/steel-specs" 
    u1000 
    u50000)
```

### `purchase-listing`
Purchase an active waste material listing.

**Parameters:**
- `id` (uint): Listing ID to purchase

**Returns:** `(response bool uint)` - Success confirmation

**Process:**
1. Validates listing exists and is active
2. Transfers payment from buyer to escrow
3. Distributes payment (98% to seller, 2% market fee)
4. Deactivates the listing
5. Emits purchase event

### `deactivate-listing`
Deactivates a listing (seller only).

**Parameters:**
- `id` (uint): Listing ID to deactivate

**Returns:** `(response bool uint)`

### `update-listing-quantity`
Updates the available quantity for partial fulfillment.

**Parameters:**
- `id` (uint): Listing ID
- `new-quantity-kg` (uint): Updated quantity

**Returns:** `(response bool uint)`

## Read-Only Functions

### `get-listing-details`
Retrieves complete listing information.

**Parameters:**
- `id` (uint): Listing ID

**Returns:** `(optional listing-data)`

### `calculate-purchase-cost`
Calculates total costs for a purchase.

**Parameters:**
- `id` (uint): Listing ID

**Returns:** 
```clarity
(response {
    total-cost: uint,
    market-fee: uint,
    seller-proceeds: uint
} uint)
```

### `get-listing-count`
Returns total number of listings created.

**Returns:** `(response uint uint)`

### `is-listing-active`
Checks if a listing is active and purchasable.

**Parameters:**
- `id` (uint): Listing ID

**Returns:** `bool`

### `is-contract-paused`
Returns current contract pause status.

**Returns:** `bool`

### `get-market-fee-percent`
Returns current market fee percentage.

**Returns:** `(response uint uint)`

### `get-contract-owner`
Returns the contract owner principal.

**Returns:** `principal`

## Admin Functions

### `toggle-contract-pause`
Emergency function to pause/unpause all contract operations (owner only).

**Returns:** `(response bool uint)` - New pause status

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | `ERR-NOT-AUTHORIZED` | Unauthorized access attempt |
| 101 | `ERR-LISTING-NOT-FOUND` | Listing ID does not exist |
| 102 | `ERR-LISTING-INACTIVE` | Listing is no longer active |
| 103 | `ERR-INSUFFICIENT-FUNDS` | Buyer lacks sufficient STX |
| 104 | `ERR-SELLER-CANNOT-BE-BUYER` | Seller cannot purchase own listing |
| 105 | `ERR-INVALID-QUANTITY` | Invalid quantity parameter |
| 106 | `ERR-INVALID-PRICE` | Invalid price parameter |
| 107 | `ERR-INVALID-STRING` | Invalid string parameter |
| 503 | `ERR-CONTRACT-PAUSED` | Contract is paused |

## Events

The contract emits events for important operations:

### Listing Created
```clarity
{
    type: "listing_created",
    listing-id: uint,
    seller: principal,
    material: string
}
```

### Listing Purchased
```clarity
{
    type: "listing_purchased",
    listing-id: uint,
    buyer: principal,
    seller: principal,
    amount-ustx: uint,
    market-fee: uint
}
```

### Listing Deactivated
```clarity
{
    type: "listing_deactivated",
    listing-id: uint,
    seller: principal
}
```

### Quantity Updated
```clarity
{
    type: "listing_quantity_updated",
    listing-id: uint,
    seller: principal,
    new-quantity: uint
}
```

## Deployment & Testing

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) v0.31.1 or compatible
- Stacks blockchain testnet/mainnet access

### Setup
1. Clone the repository
2. Install Clarinet
3. Initialize project: `clarinet new resource-market`
4. Add contract to `contracts/` directory
5. Update `Clarinet.toml` configuration

### Testing
```bash
# Check contract syntax and warnings
clarinet check

# Run unit tests
clarinet test

# Console testing
clarinet console
```

### Deployment
```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet (requires mainnet configuration)
clarinet deploy --mainnet
```

## Usage Examples

### Creating a Listing
```clarity
;; Create steel scrap listing
(contract-call? .resource-market-v1 create-listing 
    "Steel Scrap Type A" 
    "https://materials.example.com/steel-a-specs.json" 
    u5000  ;; 5000 kg
    u45000) ;; 0.45 STX per kg
```

### Purchasing Materials
```clarity
;; Purchase listing ID 1
(contract-call? .resource-market-v1 purchase-listing u1)
```

### Checking Costs
```clarity
;; Calculate purchase cost for listing 1
(contract-call? .resource-market-v1 calculate-purchase-cost u1)
;; Returns: {total-cost: u225000000, market-fee: u4500000, seller-proceeds: u220500000}
```

## Security Considerations

1. **Input Validation**: All parameters are validated before processing
2. **Access Control**: Only authorized users can modify their listings
3. **Balance Verification**: Buyer balance is checked before transfers
4. **Escrow Pattern**: Payments held in contract before distribution
5. **Emergency Controls**: Admin can pause contract in emergencies
6. **No Reentrancy**: Functions are designed to prevent reentrancy attacks

## Economic Model

- **Market Fee**: 2% of transaction value goes to contract owner
- **Direct Payments**: 98% goes directly to material seller
- **Gas Costs**: Standard Stacks transaction fees apply
- **Price Discovery**: Free market pricing by material sellers

## Future Enhancements

- Multi-token support (SIP-010 tokens)
- Reputation system for sellers/buyers
- Escrow dispute resolution
- Batch purchasing capabilities
- Material certification integration
- Geographic filtering
- Automated pricing algorithms

## Contributing

1. Fork the repository
2. Create feature branch: `git checkout -b feature-name`
3. Run tests: `clarinet test`
4. Submit pull request

## License

This project is licensed under the MIT License. See LICENSE file for details.

## Support

For issues, questions, or contributions:
- Create GitHub issues for bugs/features
- Join Stacks Discord for community support
- Review Clarity documentation for development help

---

**⚠️ Important**: This is experimental software. Test thoroughly on testnet before mainnet deployment. Users are responsible for their own due diligence when trading materials.