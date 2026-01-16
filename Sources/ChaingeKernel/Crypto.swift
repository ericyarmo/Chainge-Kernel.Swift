import Foundation
import CryptoKit
import ed25519swift
import Security

// MARK: - SHA-256 Hashing

/// Compute SHA-256 hash of data.
public func sha256(_ data: Data) -> Data {
    let digest = SHA256.hash(data: data)
    return Data(digest)
}

/// Compute SHA-512 hash of data.
private func sha512(_ data: Data) -> Data {
    let digest = SHA512.hash(data: data)
    return Data(digest)
}

/// Convert a SHA-256 hash to CIDv1 (dag-cbor, base32lower).
///
/// Format: `b` + base32lower(0x01 || 0x71 || 0x12 || 0x20 || hash)
public func hashToCid(_ hash: Data) -> String {
    var cidBytes = Data(capacity: 36)
    cidBytes.append(0x01) // CIDv1
    cidBytes.append(0x71) // dag-cbor codec
    cidBytes.append(0x12) // sha2-256 multihash
    cidBytes.append(0x20) // 32 bytes
    cidBytes.append(hash)
    return "b" + base32Encode(cidBytes)
}

// MARK: - Ed25519

/// A 32-byte Ed25519 public key (the author of a receipt).
public struct Author: Equatable, Hashable {
    public let bytes: Data

    public init(bytes: Data) {
        precondition(bytes.count == 32, "Author must be 32 bytes")
        self.bytes = bytes
    }

    public init?(fromHex hex: String) {
        guard let data = Data(hexString: hex), data.count == 32 else {
            return nil
        }
        self.bytes = data
    }

    public var hex: String {
        bytes.hexString
    }

    /// Verify a signature over a message.
    public func verify(message: Data, signature: Data) throws {
        guard signature.count == 64 else {
            throw KernelError.invalidSignature
        }
        guard bytes.count == 32 else {
            throw KernelError.invalidPublicKey
        }

        // Use ed25519swift for verification
        let isValid = Ed25519.verify(
            signature: [UInt8](signature),
            message: [UInt8](message),
            publicKey: [UInt8](bytes)
        )
        guard isValid else {
            throw KernelError.invalidSignature
        }
    }
}

/// A 64-byte Ed25519 signature.
public struct Signature: Equatable {
    public let bytes: Data

    public init(bytes: Data) {
        precondition(bytes.count == 64, "Signature must be 64 bytes")
        self.bytes = bytes
    }

    public init?(fromHex hex: String) {
        guard let data = Data(hexString: hex), data.count == 64 else {
            return nil
        }
        self.bytes = data
    }

    public var hex: String {
        bytes.hexString
    }
}

/// A keypair for signing receipts.
///
/// This implements Ed25519 signing compatible with the Rust ed25519-dalek library.
/// Uses ed25519swift for deterministic signatures matching RFC 8032.
public struct Keypair {
    /// The 32-byte seed used to generate this keypair.
    private let seed: Data
    /// The public key derived from the seed.
    private let publicKey: Data

    /// Generate a new random keypair.
    public init() {
        // Use ed25519swift to generate a random keypair
        let (pubKey, secretKey) = Ed25519.generateKeyPair()
        self.seed = Data(secretKey)  // secretKey is the 32-byte seed
        self.publicKey = Data(pubKey)
    }

    /// Create from a 32-byte seed.
    ///
    /// This matches the ed25519-dalek `SigningKey::from_bytes` behavior.
    public init(seed: Data) {
        precondition(seed.count == 32, "Seed must be 32 bytes")
        self.seed = seed

        // Use ed25519swift to derive the public key from seed
        let pubKey = Ed25519.calcPublicKey(secretKey: [UInt8](seed))
        self.publicKey = Data(pubKey)
    }

    /// Get the public key (author).
    public var author: Author {
        Author(bytes: publicKey)
    }

    /// Sign a message using Ed25519.
    ///
    /// This produces deterministic signatures matching RFC 8032 and ed25519-dalek.
    public func sign(_ message: Data) throws -> Signature {
        // Use ed25519swift for deterministic signing
        // secretKey parameter is the 32-byte seed
        let signature = Ed25519.sign(message: [UInt8](message), secretKey: [UInt8](seed))
        return Signature(bytes: Data(signature))
    }
}

// MARK: - Base32 Encoding (RFC 4648, lowercase, no padding)

private let base32Alphabet = Array("abcdefghijklmnopqrstuvwxyz234567".utf8)

func base32Encode(_ data: Data) -> String {
    var result = ""
    var buffer: UInt64 = 0
    var bitsInBuffer = 0

    for byte in data {
        buffer = (buffer << 8) | UInt64(byte)
        bitsInBuffer += 8

        while bitsInBuffer >= 5 {
            bitsInBuffer -= 5
            let index = Int((buffer >> bitsInBuffer) & 0x1f)
            result.append(Character(UnicodeScalar(base32Alphabet[index])))
        }
    }

    if bitsInBuffer > 0 {
        let index = Int((buffer << (5 - bitsInBuffer)) & 0x1f)
        result.append(Character(UnicodeScalar(base32Alphabet[index])))
    }

    return result
}

// MARK: - Hex Encoding/Decoding

extension Data {
    /// Initialize from hex string.
    public init?(hexString: String) {
        let hex = hexString.lowercased()
        guard hex.count % 2 == 0 else { return nil }

        var data = Data(capacity: hex.count / 2)
        var index = hex.startIndex

        while index < hex.endIndex {
            let nextIndex = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<nextIndex], radix: 16) else {
                return nil
            }
            data.append(byte)
            index = nextIndex
        }

        self = data
    }

    /// Convert to hex string.
    public var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}
