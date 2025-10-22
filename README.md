# Proof-of-Sustainability Marketplace

A Stacks blockchain-based marketplace and registry for carbon credits, sustainable aviation fuel (SAF) certificates, and renewable energy certificates (RECs). This system provides tamper-proof issuance, trading, and retirement of sustainability instruments with cryptographically linked offsets to measured emissions (MRV) for airlines and logistics firms.

## Overview

The Proof-of-Sustainability Marketplace creates an immutable audit trail for sustainability instruments and their retirements, enabling transparent procurement for airlines/logistics and independent verification by auditors and regulators. All claims are supported by on-chain cryptographic proofs while maintaining commercial confidentiality through strategic hashing and selective disclosure.

## Key Features

- **Immutable Provenance**: Complete audit trail from issuance through retirement
- **Multi-Standard Support**: Compatible with CORSIA, Verra, Gold Standard, and I-REC standards
- **MRV Integration**: Links offsets to verifiable measurement, reporting, and verification data
- **Public Verifiability**: Transparent proofs without exposing sensitive commercial data
- **Governance Framework**: DAO-controlled allowlists, policies, and standards
- **Compliance Ready**: Machine-readable exports for regulatory reporting

## System Architecture

### Core Smart Contracts

1. **carbon-credit** - Mints and manages fungible/non-fungible sustainability tokens (tCO2e, SAF certificates, RECs) with batch metadata, verifier signatures, and vintage information

2. **offset-transaction** - Records purchases, transfers, and retirements of sustainability tokens; links each offset to emissions claims for traceability

3. **emissions-oracle** - Anchors hashed MRV data (fuel burn, distance, emission factors) and verifier attestations to validate claimed emissions and offsets

4. **registry-index** - Aggregates instruments by issuer, buyer, batch, vintage, and retirement status; supports public proofs and compliance exports

5. **governance-dao** - Controls allowlists (issuers/verifiers), methodology policies, accepted standards, and disclosure rules

## Roles & Participants

- **Issuer**: Project developers and registries that mint sustainability instruments
- **Verifier**: Third-party auditors who attest to MRV data and project validity
- **Operator**: Airlines and logistics firms that buy, retire, and claim coverage
- **Auditor/Regulator**: Government and regulatory bodies that verify claims
- **DAO Member**: Governance participants who set policies and standards

## Key Workflows

### Instrument Issuance
1. Issuer prepares batch metadata and documentation
2. Verifier provides attestation signature
3. Instrument minted on-chain with metadata hash and verifier signature
4. Batch recorded in registry with status "issued"

### Purchase & Transfer
1. Buyer reviews available instruments in marketplace
2. Transaction recorded on-chain with full provenance
3. Ownership transfers atomically
4. Registry index updated

### Emissions Claim & Retirement
1. Operator submits hashed MRV data to emissions oracle
2. Verifier attests to claim accuracy
3. Operator retires instruments against specific claim
4. System validates quantity coverage and methodology compatibility
5. Immutable retirement proof created linking instruments to claim

## Data Privacy

The system balances transparency with confidentiality:
- **On-chain**: Hashes, public metadata, quantities, timestamps, status
- **Off-chain**: Detailed MRV data, commercial agreements, project documentation
- **Storage**: IPFS/Filecoin for decentralized off-chain storage

## Standards Compliance

Supports multiple sustainability standards:
- **CORSIA** - Carbon Offsetting and Reduction Scheme for International Aviation
- **Verra** - Verified Carbon Standard (VCS)
- **Gold Standard** - Gold Standard for the Global Goals
- **I-REC** - International REC Standard for renewable energy

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm
- Stacks wallet for deployment

### Installation

```bash
# Clone the repository
git clone https://github.com/chibundance/proof-of-sustainability-marketplace.git
cd proof-of-sustainability-marketplace

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Development

```bash
# Create new contract
clarinet contract new <contract-name>

# Run local devnet
clarinet integrate

# Deploy to testnet
clarinet deploy --testnet
```

## Testing

The project includes comprehensive unit tests for all smart contracts:

```bash
# Run all tests
npm test

# Run specific contract tests
npm test -- carbon-credit
```

## Governance

The system is governed by a DAO that controls:
- Issuer and verifier allowlists
- Accepted sustainability standards and methodologies
- Disclosure requirements and policies
- Fee schedules and treasury management
- Slashing and denylist mechanisms

## Security Considerations

- All MRV and instrument documents are SHA-256 hashed
- Issuer and verifier key rotation supported
- All contracts undergo security audits before mainnet deployment
- Append-only history ensures data integrity
- Retirement transactions are immutable

## Roadmap

- **Phase 1**: Core contracts and marketplace functionality
- **Phase 2**: Advanced MRV oracle integration
- **Phase 3**: ZK proofs for privacy-preserving coverage verification
- **Phase 4**: Automated procurement via flight telemetry oracles
- **Phase 5**: SAF blend tracking with per-flight allocation

## Contributing

Contributions are welcome! Please read our contributing guidelines and submit pull requests for any enhancements.

## License

MIT License - see LICENSE file for details

## Contact

For questions, issues, or collaboration:
- GitHub: [@chibundance](https://github.com/chibundance)
- Project Issues: [GitHub Issues](https://github.com/chibundance/proof-of-sustainability-marketplace/issues)

## Acknowledgments

Built with Clarity smart contracts on the Stacks blockchain, leveraging Bitcoin's security for sustainability tracking and verification.

---

**Note**: This is an active development project. Smart contracts should be thoroughly audited before production use.
