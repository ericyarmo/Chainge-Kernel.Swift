# Chainge Kernel for Swift

[![Swift 5.9+](https://img.shields.io/badge/Swift-5.9+-orange.svg)](https://swift.org)
[![Platform](https://img.shields.io/badge/Platform-iOS%2015%2B%20%7C%20macOS%2012%2B-blue.svg)](https://developer.apple.com)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

The official Swift implementation of the Chainge Kernel - a cryptographic primitive for creating tamper-proof, content-addressed receipts.

## Overview

The Chainge Kernel provides a universal format for **cryptographic receipts** - signed attestations that form an auditable, content-addressed DAG (Directed Acyclic Graph). Each receipt contains:

| Field | Description |
|-------|-------------|
| **Author** | Ed25519 public key (32 bytes) - who signed this |
| **Schema** | URI string (ASCII, max 256 bytes) - how to interpret the payload |
| **Refs** | Array of receipt IDs - causal references to other receipts |
| **Payload** | Opaque bytes (max 64KB) - the actual content |
| **Signature** | Ed25519 signature (64 bytes) - cryptographic proof |

## Features

- **Deterministic** - Same inputs always produce identical outputs across all implementations
- **Content-addressed** - Receipt IDs are SHA-256 hashes with domain separation
- **IPFS-compatible** - CIDv1 generation for decentralized storage
- **Canonical encoding** - DAG-CBOR with deterministic key ordering
- **Cross-platform** - Byte-for-byte compatible with Rust, TypeScript, Go, Kotlin, and Java implementations

## Installation

### Swift Package Manager

Add the following to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/ericyarmo/Chainge-Kernel.Swift.git", from: "1.0.0")
]
```

Then add `ChaingeKernel` to your target's dependencies:

```swift
targets: [
    .target(
        name: "YourTarget",
        dependencies: ["ChaingeKernel"]
    )
]
```

## Quick Start

```swift
import ChaingeKernel

// Create a keypair (random or from seed)
let keypair = Keypair()  // Random
// let keypair = Keypair(seed: your32ByteSeed)  // Deterministic

// Create a receipt
let receipt = try Receipt(
    keypair: keypair,
    schema: "example.attestation/v1",
    refs: [],  // References to other receipts
    payload: Data("Hello, World!".utf8)
)

// Get the receipt ID (content-addressed hash)
let receiptId = receipt.id()
print("Receipt ID: \(receiptId.hex)")

// Get CID for IPFS
print("CID: \(receipt.cid())")

// Verify the signature
try receipt.verify()

// Serialize to bytes
let bytes = receipt.toBytes()

// Deserialize and verify
let decoded = try Receipt.fromBytes(bytes)
```

## API Reference

### `Keypair`

Ed25519 keypair for signing receipts.

```swift
// Generate random keypair
let keypair = Keypair()

// Create from 32-byte seed (deterministic)
let keypair = Keypair(seed: seedData)

// Get the public key
let author: Author = keypair.author
```

### `Receipt`

Immutable, signed attestation.

```swift
// Create and sign
let receipt = try Receipt(
    keypair: Keypair,
    schema: String,      // ASCII, max 256 bytes
    refs: [ReceiptId],   // Auto-sorted, duplicates rejected
    payload: Data        // Max 64KB
)

// Properties
receipt.author      // Author (public key)
receipt.schema      // String
receipt.refs        // [ReceiptId] (sorted)
receipt.payload     // Data
receipt.signature   // Signature

// Methods
receipt.id()        // ReceiptId - content-addressed hash
receipt.cid()       // String - CIDv1 for IPFS
receipt.verify()    // throws if signature invalid
receipt.toBytes()   // Data - canonical CBOR encoding

// Decode
let receipt = try Receipt.fromBytes(data)  // Validates signature
```

### `ReceiptId`

32-byte content-addressed identifier.

```swift
let id = ReceiptId(bytes: data)
let id = ReceiptId(fromHex: "abcd...")
id.hex              // Hex string
id.bytes            // Raw Data
ReceiptId.zero      // All zeros
```

### `Author`

32-byte Ed25519 public key.

```swift
let author = Author(bytes: data)
let author = Author(fromHex: "abcd...")
author.hex          // Hex string
author.bytes        // Raw Data
try author.verify(message: data, signature: sigData)
```

## Canonical Format

Receipts use DAG-CBOR encoding with deterministic key ordering:

```
Receipt = {
    "refs": [bytes],      // Sorted array of 32-byte IDs
    "author": bytes,      // 32-byte public key
    "schema": text,       // ASCII string
    "payload": bytes,     // Opaque data
    "signature": bytes    // 64-byte Ed25519 signature
}
```

Keys are ordered by their CBOR-encoded byte representation (RFC 8949).

### Domain Separation

- **Signing**: `sha256("chainge/receipt-sig/v1" || content_cbor)`
- **Receipt ID**: `sha256("chainge/receipt-id/v1" || receipt_cbor)`

## Error Handling

```swift
public enum KernelError: Error {
    case schemaTooLong(Int)      // Schema exceeds 256 bytes
    case schemaNotAscii          // Schema contains non-ASCII
    case tooManyRefs(Int)        // More than 128 refs
    case refsDuplicate           // Duplicate ref IDs
    case refsNotSorted           // Refs not in canonical order (decode)
    case payloadTooLarge(Int)    // Payload exceeds 64KB
    case invalidSignature        // Signature verification failed
    case invalidPublicKey        // Malformed public key
    case malformedReceipt(String)// CBOR structure invalid
    case decodingError(String)   // CBOR parsing failed
}
```

## Cross-Platform Compatibility

This implementation passes the official Chainge Kernel golden vector test suite, ensuring byte-for-byte compatibility with:

- [Chainge-Kernel.Rust](https://github.com/chainge/kernel-rust) - Rust
- [Chainge-Kernel.TypeScript](https://github.com/chainge/kernel-typescript) - TypeScript/JavaScript
- [Chainge-Kernel.Go](https://github.com/chainge/kernel-go) - Go
- [Chainge-Kernel.Kotlin](https://github.com/chainge/kernel-kotlin) - Kotlin/Android
- [Chainge-Kernel.Java](https://github.com/chainge/kernel-java) - Java

## Use Cases

- **Supply Chain** - Track goods with signed attestations at each handoff
- **IoT Sensors** - Tamper-proof sensor readings with causal ordering
- **Digital Signatures** - Countersigning, multi-party agreements
- **Audit Logs** - Immutable, verifiable event sequences
- **Decentralized Identity** - Self-sovereign credential issuance

## Requirements

- Swift 5.9+
- iOS 15+ / macOS 12+

## Running Tests

```bash
swift test
```

The test suite includes:
- Unit tests for all public APIs
- Golden vector tests (10 vectors) for cross-platform compatibility

## License

MIT License - see [LICENSE](LICENSE) for details.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

---

**Part of the Chainge Kernel family** - Universal cryptographic receipts for every platform.
