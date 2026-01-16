import Foundation

// MARK: - Receipt ID

/// A 32-byte receipt identifier, computed as SHA256(domain || receipt_bytes).
public struct ReceiptId: Equatable, Hashable, Comparable {
    public let bytes: Data

    public init(bytes: Data) {
        precondition(bytes.count == 32, "ReceiptId must be 32 bytes")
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

    public static let zero = ReceiptId(bytes: Data(repeating: 0, count: 32))

    public static func < (lhs: ReceiptId, rhs: ReceiptId) -> Bool {
        lhs.bytes.lexicographicallyPrecedes(rhs.bytes)
    }
}

// MARK: - Receipt

/// A receipt: immutable, signed attestation.
///
/// A receipt is an immutable, signed attestation with 4 semantic fields:
/// - `author`: Who created this (Ed25519 public key)
/// - `schema`: How to interpret the payload (URI, ASCII only)
/// - `refs`: Causal references to other receipts (sorted, no duplicates)
/// - `payload`: The actual content (opaque bytes, ≤64KB)
public struct Receipt: Equatable {
    /// The author's public key (who signed this).
    public let author: Author

    /// Schema URI (how to interpret the payload). ASCII only, max 256 bytes.
    public let schema: String

    /// Causal references to other receipts (sorted, no duplicates).
    public let refs: [ReceiptId]

    /// The payload (opaque to the kernel). Max 64KB.
    public let payload: Data

    /// Ed25519 signature over canonical content with domain separation.
    public let signature: Signature

    /// Create and sign a new receipt.
    ///
    /// **Auto-normalization**: Refs are automatically sorted. Duplicate refs
    /// are rejected with an error.
    public init(
        keypair: Keypair,
        schema: String,
        refs: [ReceiptId],
        payload: Data
    ) throws {
        // Validate schema
        guard schema.count <= maxSchemaLen else {
            throw KernelError.schemaTooLong(schema.count)
        }
        guard schema.allSatisfy({ $0.isASCII }) else {
            throw KernelError.schemaNotAscii
        }

        // Validate refs count
        guard refs.count <= maxRefs else {
            throw KernelError.tooManyRefs(refs.count)
        }

        // Normalize refs: sort and reject duplicates
        let sortedRefs = try Self.normalizeRefs(refs)

        // Validate payload
        guard payload.count <= maxPayloadLen else {
            throw KernelError.payloadTooLarge(payload.count)
        }

        let author = keypair.author

        let contentBytes = canonicalContent(
            author: author.bytes,
            schema: schema,
            refs: sortedRefs.map { $0.bytes },
            payload: payload
        )

        let signMsg = signMessage(contentBytes)
        let signature = try keypair.sign(signMsg)

        self.author = author
        self.schema = schema
        self.refs = sortedRefs
        self.payload = payload
        self.signature = signature
    }

    /// Internal initializer for decoding (no signing).
    private init(
        author: Author,
        schema: String,
        refs: [ReceiptId],
        payload: Data,
        signature: Signature
    ) {
        self.author = author
        self.schema = schema
        self.refs = refs
        self.payload = payload
        self.signature = signature
    }

    /// Compute the receipt ID (content-addressed SHA-256 hash with domain separation).
    ///
    /// `receipt_id = sha256("chainge/receipt-id/v1" || receipt_bytes)`
    public func id() -> ReceiptId {
        let receiptBytes = toBytes()

        // Hash with domain separation
        var toHash = Data(capacity: idDomain.count + receiptBytes.count)
        toHash.append(idDomain)
        toHash.append(receiptBytes)

        return ReceiptId(bytes: sha256(toHash))
    }

    /// Compute the CIDv1 for IPFS interoperability.
    ///
    /// `cid = CIDv1(dag-cbor, sha2-256(receipt_bytes))`
    ///
    /// **Note**: This is a derived value for external systems. Use `id()`
    /// for internal references (including `refs`). CID uses raw hash (no domain
    /// separation) per IPFS spec; `receipt_id` includes domain separation.
    public func cid() -> String {
        let receiptBytes = toBytes()
        let hash = sha256(receiptBytes)
        return hashToCid(hash)
    }

    /// Verify the signature with domain separation.
    public func verify() throws {
        let contentBytes = canonicalContent(
            author: author.bytes,
            schema: schema,
            refs: refs.map { $0.bytes },
            payload: payload
        )
        let signMsg = signMessage(contentBytes)
        try author.verify(message: signMsg, signature: signature.bytes)
    }

    /// Encode to canonical CBOR bytes.
    public func toBytes() -> Data {
        canonicalReceipt(
            author: author.bytes,
            schema: schema,
            refs: refs.map { $0.bytes },
            payload: payload,
            signature: signature.bytes
        )
    }

    /// Decode from canonical CBOR bytes.
    ///
    /// Validates signature and refs ordering.
    public static func fromBytes(_ bytes: Data) throws -> Receipt {
        let (authorData, schema, refsData, payload, signatureData) = try decodeReceipt(bytes)

        // Validate schema is ASCII
        guard schema.allSatisfy({ $0.isASCII }) else {
            throw KernelError.schemaNotAscii
        }

        // Convert refs
        let refs = refsData.map { ReceiptId(bytes: $0) }

        // Validate refs are sorted and unique (strict on decode - must be canonical)
        try validateRefsSorted(refs)

        let receipt = Receipt(
            author: Author(bytes: authorData),
            schema: schema,
            refs: refs,
            payload: payload,
            signature: Signature(bytes: signatureData)
        )

        // Verify signature on decode
        try receipt.verify()

        return receipt
    }

    /// Check if this receipt references another.
    public func references(_ receiptId: ReceiptId) -> Bool {
        refs.contains(receiptId)
    }

    // MARK: - Private Helpers

    /// Normalize refs: sort and check for duplicates.
    private static func normalizeRefs(_ refs: [ReceiptId]) throws -> [ReceiptId] {
        guard refs.count > 1 else {
            return refs
        }

        let sorted = refs.sorted()

        // Check for duplicates (adjacent after sort)
        for i in 1..<sorted.count {
            if sorted[i] == sorted[i - 1] {
                throw KernelError.refsDuplicate
            }
        }

        return sorted
    }

    /// Validate that refs are sorted and contain no duplicates (for decode path).
    private static func validateRefsSorted(_ refs: [ReceiptId]) throws {
        guard refs.count > 1 else {
            return
        }

        for i in 1..<refs.count {
            if refs[i] < refs[i - 1] {
                throw KernelError.refsNotSorted
            } else if refs[i] == refs[i - 1] {
                throw KernelError.refsDuplicate
            }
        }
    }
}
