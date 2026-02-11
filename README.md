
PackFi is a blockchain-based system that rewards sustainable packaging practices through recycling credits. The platform enables manufacturers, recyclers, and consumers to participate in a circular economy by tokenizing packaging recycling efforts.

## Key Features

- **Credit Issuance**: Authorized issuers can mint recycling credits for verified packaging recycling activities
- **Credit Trading**: Users can transfer credits to incentivize sustainable behavior
- **Credit Redemption**: Credits can be redeemed for rewards or burned when packaging materials are properly recycled
- **Packaging Registration**: Track different types of packaging materials with associated credit values
- **User Management**: Role-based system for issuers, recyclers, and participants
- **Transparency**: All transactions and credit movements are recorded on-chain
- **Reporting**: Track recycling statistics and credit circulation

## Smart Contract Functions

### Administrative Functions
- `initialize`: Set up the contract with admin address
- `register-issuer`: Add authorized credit issuers
- `register-packaging-type`: Define new packaging categories with credit values
- `update-packaging-credit-value`: Adjust credit values for packaging types

### Credit Operations
- `issue-credits`: Mint new credits for verified recycling activities
- `transfer-credits`: Send credits between users
- `redeem-credits`: Burn credits when claiming rewards
- `batch-issue-credits`: Issue credits to multiple recipients efficiently

### Query Functions
- `get-balance`: Check user's credit balance
- `get-packaging-info`: View packaging type details
- `get-total-supply`: See total credits in circulation
- `get-user-stats`: View individual recycling statistics

## Use Cases

1. **Manufacturers**: Register packaging types and track their recyclability
2. **Recycling Centers**: Issue credits to individuals who bring in recyclable packaging
3. **Consumers**: Earn credits for proper recycling and redeem for rewards
4. **Municipalities**: Track recycling rates and incentivize participation

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Installation

```bash
cd packfi
clarinet check
npm install
```

### Running Tests

```bash
clarinet test
```

### Deployment

Configure your deployment settings in `settings/` directory for different networks (Mainnet, Testnet, Devnet).

## Technical Details

- Built with Clarity smart contract language
- Designed for Stacks blockchain
- No cross-contract calls or trait dependencies
- Simple, clean, and efficient implementation

## License

MIT

## Contributing

Contributions are welcome! Please ensure all changes pass `clarinet check` before submitting.
