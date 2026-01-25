# Kernel (Swift)

Cryptographic receipts for portable, verifiable memory.

## What It Is

A receipt is a signed attestation:

```swift
struct Receipt {
    let author: Data      // Ed25519 public key (32 bytes)
    let schema: String    // Payload type identifier (≤256 bytes)
    let refs: [Data]      // Links to other receipts (sorted, ≤128)
    let payload: Data     // Opaque content (≤64KB)
    let signature: Data   // Ed25519 signature (64 bytes)
}
```

Properties:
- **Signed** - Cryptographic proof of authorship
- **Immutable** - Content-addressed, can't be changed
- **Linkable** - Refs create DAGs (chains, merges, witnesses)
- **Portable** - Verify anywhere, no network required

## Install

```swift
// Package.swift
dependencies: [
    .package(url: "https://github.com/ericyarmo/ChaingeKernelSwift.git", from: "1.0.0")
]
```

## Usage

```swift
import ChaingeKernel

// Create keypair
let keypair = Keypair()  // random
// let keypair = Keypair(seed: seedData)  // deterministic

// Create receipt
let receipt = try Receipt(
    keypair: keypair,
    schema: "example/v1",
    refs: [],
    payload: Data("hello".utf8)
)

// Verify
try receipt.verify()

// Serialize
let bytes = receipt.toBytes()
let decoded = try Receipt.fromBytes(bytes)

// Get IDs
let receiptId = receipt.id()  // 32-byte hash
let cid = receipt.cid()       // IPFS CIDv1
```

## Encoding

DAG-CBOR with deterministic key ordering:
- Keys: `refs` < `author` < `schema` < `payload` < `signature`
- Refs sorted lexicographically, no duplicates

Domain separation:
- Signing: `sha256("chainge/receipt-sig/v1" || content_cbor)`
- Receipt ID: `sha256("chainge/receipt-id/v1" || receipt_cbor)`

## Test Vectors

`Tests/golden_vectors.json` contains 10 vectors. Any implementation producing identical outputs is compatible.

```bash
swift test
```

## Other Implementations

| Language | Repository |
|----------|------------|
| Rust | [github.com/ericyarmo/Chainge-Kernel](https://github.com/ericyarmo/Chainge-Kernel) |
| TypeScript | [github.com/ericyarmo/ChaingeKernelTS](https://github.com/ericyarmo/ChaingeKernelTS) |
| Go | [github.com/ericyarmo/ChaingeKernelGo](https://github.com/ericyarmo/ChaingeKernelGo) |
| Kotlin | [github.com/ericyarmo/ChaingeKernelKotlin](https://github.com/ericyarmo/ChaingeKernelKotlin) |
| Java | [github.com/ericyarmo/ChaingeKernelJava](https://github.com/ericyarmo/ChaingeKernelJava) |
| Python | [github.com/ericyarmo/ChaingeKernelPy](https://github.com/ericyarmo/ChaingeKernelPy) |
| C# | [github.com/ericyarmo/ChaingeKernelCSharp](https://github.com/ericyarmo/ChaingeKernelCSharp) |
| JavaScript | [github.com/ericyarmo/ChaingeKernelJS](https://github.com/ericyarmo/ChaingeKernelJS) |
| R | [github.com/ericyarmo/ChaingeKernelR](https://github.com/ericyarmo/ChaingeKernelR) |

## Requirements

- Swift 5.9+
- iOS 15+ / macOS 12+

## License

MIT

## Contact

chaingestl@gmail.com
