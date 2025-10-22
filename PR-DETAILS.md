## Overview

This PR implements a complete blockchain-based marketplace for carbon credits, SAF certificates, and RECs. The system provides tamper-proof issuance, trading, and retirement of sustainability instruments with cryptographically linked MRV (Measurement, Reporting, and Verification) data for airlines and logistics firms.

## Smart Contracts Implemented

### carbon-credit.clar (246 lines)
Manages fungible and non-fungible sustainability tokens with comprehensive batch tracking:
- Mints batches with metadata, verifier signatures, and vintage information
- Supports both fungible (FT) and non-fungible (NFT) instrument modes
- Handles transfers with balance tracking and provenance
- Implements authorization controls for issuers and verifiers
- Provides batch revocation with audit trail

**Key Functions:**
- `mint-batch` - Issue new sustainability instrument batches
- `transfer-credits` - Transfer fungible credits between parties
- `mint-nft-token` - Create unique certificate tokens
- `revoke-batch` - Invalidate compromised batches with reason codes

### offset-transaction.clar (273 lines)
Records all purchase, transfer, and retirement transactions with emissions claim linkage:
- Tracks transaction history with complete provenance
- Links retirements to specific emissions claims
- Manages claim coverage requirements and validation
- Supports partial retirements against claims
- Provides immutable retirement proofs

**Key Functions:**
- `record-purchase` - Log credit purchases
- `record-transfer` - Track ownership transfers
- `retire-against-claim` - Retire credits to cover emissions
- `initialize-claim` - Set up emission claim requirements

### emissions-oracle.clar (296 lines)
Anchors hashed MRV data with third-party verifier attestations:
- Stores emissions claims with fuel burn, distance, and emission factors
- Accepts and validates verifier attestations
- Links MRV data to retirement transactions
- Manages methodology versions and emission factors
- Prevents double-claiming through status locking

**Key Functions:**
- `submit-claim` - Operators submit emission claims
- `submit-attestation` - Verifiers attest to claim accuracy
- `lock-claim` - Lock claims when matched to retirements
- `update-methodology-factor` - Update emission calculation factors

### registry-index.clar (310 lines)
Provides comprehensive indexing and statistics for all instruments:
- Indexes batches by issuer, buyer, vintage, project, region, and standard
- Aggregates statistics for reporting and compliance
- Creates public proof records for auditors
- Tracks retirement quantities and coverage
- Supports query operations for regulatory exports

**Key Functions:**
- `index-batch` - Add batch to searchable indices
- `index-retirement` - Record retirement in statistics
- Query functions for all index dimensions
- Statistics getters for compliance reporting

### governance-dao.clar (349 lines)
Manages allowlists, policies, and standards through decentralized governance:
- Controls issuer and verifier authorizations
- Manages accepted sustainability standards (CORSIA, Verra, Gold Standard, I-REC)
- Handles methodology policies and verification thresholds
- Implements proposal-based voting system
- Sets fee schedules and disclosure rules

**Key Functions:**
- `create-proposal` - Submit governance proposals
- `vote` - Cast weighted votes on proposals
- `execute-proposal` - Execute passed proposals
- `accept-standard` - Add approved sustainability standards
- `update-methodology-policy` - Set methodology requirements

## Technical Details

**Total Lines of Code:** 1,474 lines of Clarity smart contracts

**Standards Compliance:**
- CORSIA (Carbon Offsetting and Reduction Scheme for International Aviation)
- Verra Verified Carbon Standard (VCS)
- Gold Standard for the Global Goals
- I-REC International REC Standard

**Security Features:**
- All MRV documents SHA-256 hashed
- Authorization controls on all privileged operations
- Append-only transaction history
- Status-based state machine for claims and batches
- Revocation mechanisms with audit trail

**Data Privacy:**
- On-chain: Hashes, metadata, quantities, timestamps
- Off-chain: Detailed MRV data, commercial agreements (IPFS/Filecoin)
- Selective disclosure through hash verification

## Testing

All contracts successfully pass `clarinet check` with valid Clarity syntax. The implementation includes:
- Input validation on all public functions
- Authorization checks for restricted operations
- State consistency enforcement
- Event emission for audit trails

## Integration Points

The contracts are designed to work together:
1. **carbon-credit** issues instruments
2. **offset-transaction** records all movements
3. **emissions-oracle** validates emissions claims
4. **registry-index** aggregates for reporting
5. **governance-dao** controls system parameters

## Use Cases

**For Airlines/Logistics:**
- Purchase verified carbon credits and SAF certificates
- Retire instruments against emissions claims
- Generate compliance reports for regulators

**For Project Developers:**
- Mint sustainability instruments with verifier attestations
- Track instrument lifecycle and retirement status

**For Verifiers:**
- Attest to MRV data accuracy
- Validate project methodologies

**For Regulators:**
- Query public proofs and retirement records
- Export compliance data for audits
- Verify instrument provenance

## Next Steps

After merge:
- Deploy to testnet for integration testing
- Conduct security audit
- Build off-chain indexing service
- Develop operator dashboard UI
- Integrate with MRV data providers
