import XCTest
@testable import ChaingeKernel

final class ChaingeKernelTests: XCTestCase {

    // MARK: - Basic Receipt Tests

    func testCreateAndVerify() throws {
        let keypair = Keypair()
        let receipt = try Receipt(
            keypair: keypair,
            schema: "test/v1",
            refs: [],
            payload: Data("hello".utf8)
        )

        XCTAssertNoThrow(try receipt.verify())
        XCTAssertEqual(receipt.author, keypair.author)
        XCTAssertEqual(receipt.schema, "test/v1")
        XCTAssert(receipt.refs.isEmpty)
        XCTAssertEqual(receipt.payload, Data("hello".utf8))
    }

    func testIdDeterministic() throws {
        let seed = Data(repeating: 0x42, count: 32)
        let keypair = Keypair(seed: seed)
        let receipt = try Receipt(
            keypair: keypair,
            schema: "test/v1",
            refs: [],
            payload: Data("hello".utf8)
        )

        let id1 = receipt.id()
        let id2 = receipt.id()
        XCTAssertEqual(id1, id2)
    }

    func testRoundtrip() throws {
        let keypair = Keypair()
        let original = try Receipt(
            keypair: keypair,
            schema: "test/v1",
            refs: [ReceiptId(bytes: Data(repeating: 0xab, count: 32))],
            payload: Data("hello world".utf8)
        )

        let bytes = original.toBytes()
        let decoded = try Receipt.fromBytes(bytes)

        XCTAssertEqual(original.id(), decoded.id())
        XCTAssertEqual(original.author, decoded.author)
        XCTAssertEqual(original.schema, decoded.schema)
        XCTAssertEqual(original.refs, decoded.refs)
        XCTAssertEqual(original.payload, decoded.payload)
    }

    func testRefsAutoSorted() throws {
        let keypair = Keypair()
        let ref1 = ReceiptId(bytes: Data(repeating: 0xaa, count: 32))
        let ref2 = ReceiptId(bytes: Data(repeating: 0xbb, count: 32))

        // Wrong order - should be auto-sorted
        let receipt = try Receipt(
            keypair: keypair,
            schema: "test/v1",
            refs: [ref2, ref1],
            payload: Data("payload".utf8)
        )

        // Verify refs are now sorted
        XCTAssertEqual(receipt.refs, [ref1, ref2])
    }

    func testRefsMustBeUnique() throws {
        let keypair = Keypair()
        let ref1 = ReceiptId(bytes: Data(repeating: 0xaa, count: 32))

        // Duplicate refs must be rejected
        XCTAssertThrowsError(try Receipt(
            keypair: keypair,
            schema: "test/v1",
            refs: [ref1, ref1],
            payload: Data("payload".utf8)
        )) { error in
            XCTAssertEqual(error as? KernelError, KernelError.refsDuplicate)
        }
    }

    func testSchemaMustBeAscii() throws {
        let keypair = Keypair()

        // ASCII schema should work
        XCTAssertNoThrow(try Receipt(
            keypair: keypair,
            schema: "test/v1",
            refs: [],
            payload: Data("hello".utf8)
        ))

        // Non-ASCII schema must be rejected
        XCTAssertThrowsError(try Receipt(
            keypair: keypair,
            schema: "test/v1/😀",
            refs: [],
            payload: Data("hello".utf8)
        )) { error in
            XCTAssertEqual(error as? KernelError, KernelError.schemaNotAscii)
        }
    }

    func testSchemaTooLong() throws {
        let keypair = Keypair()
        let longSchema = String(repeating: "x", count: maxSchemaLen + 1)

        XCTAssertThrowsError(try Receipt(
            keypair: keypair,
            schema: longSchema,
            refs: [],
            payload: Data()
        )) { error in
            if case KernelError.schemaTooLong = error {
                // expected
            } else {
                XCTFail("Expected schemaTooLong error")
            }
        }
    }

    func testTooManyRefs() throws {
        let keypair = Keypair()
        let refs = (0..<(maxRefs + 1)).map { i in
            ReceiptId(bytes: Data(repeating: UInt8(i % 256), count: 32))
        }

        XCTAssertThrowsError(try Receipt(
            keypair: keypair,
            schema: "test/v1",
            refs: refs,
            payload: Data()
        )) { error in
            if case KernelError.tooManyRefs = error {
                // expected
            } else {
                XCTFail("Expected tooManyRefs error")
            }
        }
    }

    func testPayloadTooLarge() throws {
        let keypair = Keypair()
        let payload = Data(repeating: 0, count: maxPayloadLen + 1)

        XCTAssertThrowsError(try Receipt(
            keypair: keypair,
            schema: "test/v1",
            refs: [],
            payload: payload
        )) { error in
            if case KernelError.payloadTooLarge = error {
                // expected
            } else {
                XCTFail("Expected payloadTooLarge error")
            }
        }
    }

    func testCidFormat() throws {
        // Step 1: Create seed
        let seed = Data(repeating: 0x42, count: 32)
        print("DEBUG: Created seed with \(seed.count) bytes")

        // Step 2: Create keypair
        let keypair = Keypair(seed: seed)
        print("DEBUG: Created keypair, author has \(keypair.author.bytes.count) bytes")

        // Step 3: Create receipt
        let receipt = try Receipt(
            keypair: keypair,
            schema: "test/v1",
            refs: [],
            payload: Data("hello".utf8)
        )
        print("DEBUG: Created receipt")

        // Step 4: Get CID
        let cid = receipt.cid()
        print("DEBUG: Got CID: \(cid)")

        // CID should start with 'b' (base32 multibase prefix)
        XCTAssert(cid.hasPrefix("b"))
        // Should be lowercase
        XCTAssertEqual(cid, cid.lowercased())
    }

    func testDomainPrefixExactBytes() {
        XCTAssertEqual(signDomain, Data("chainge/receipt-sig/v1".utf8))
        XCTAssertEqual(signDomain.count, 22)

        XCTAssertEqual(idDomain, Data("chainge/receipt-id/v1".utf8))
        XCTAssertEqual(idDomain.count, 21)
    }

    // MARK: - Hex Encoding Tests

    func testHexRoundtrip() {
        let original = Data([0x00, 0x01, 0x0f, 0x10, 0xff])
        let hex = original.hexString
        XCTAssertEqual(hex, "00010f10ff")

        let decoded = Data(hexString: hex)
        XCTAssertEqual(decoded, original)
    }

    // MARK: - Base32 Tests

    func testBase32Encode() {
        // Test vectors from RFC 4648
        XCTAssertEqual(base32Encode(Data()), "")
        XCTAssertEqual(base32Encode(Data("f".utf8)), "my")
        XCTAssertEqual(base32Encode(Data("fo".utf8)), "mzxq")
        XCTAssertEqual(base32Encode(Data("foo".utf8)), "mzxw6")
        XCTAssertEqual(base32Encode(Data("foob".utf8)), "mzxw6yq")
        XCTAssertEqual(base32Encode(Data("fooba".utf8)), "mzxw6ytb")
        XCTAssertEqual(base32Encode(Data("foobar".utf8)), "mzxw6ytboi")
    }
}

// MARK: - Golden Vector Tests

final class GoldenVectorTests: XCTestCase {

    struct GoldenVector: Codable {
        let name: String
        let description: String
        let author_seed: String
        let author_pk: String
        let schema: String
        let refs: [String]
        let payload: String
        let content_bytes: String
        let signed_message: String
        let signature: String
        let receipt_bytes: String
        let receipt_id: String
        let cid: String
    }

    struct VectorFile: Codable {
        let version: String
        let description: String
        let domain_sign: String
        let domain_id: String
        let vectors: [GoldenVector]
    }

    var vectors: [GoldenVector] = []

    override func setUp() {
        super.setUp()
        // Load golden vectors from JSON
        guard let url = Bundle.module.url(forResource: "golden_vectors", withExtension: "json") else {
            XCTFail("Could not find golden_vectors.json")
            return
        }

        do {
            let data = try Data(contentsOf: url)
            let file = try JSONDecoder().decode(VectorFile.self, from: data)
            vectors = file.vectors
        } catch {
            XCTFail("Failed to load golden vectors: \(error)")
        }
    }

    func testVectorCount() {
        XCTAssertEqual(vectors.count, 10, "Expected 10 golden vectors")
    }

    func testAllVectors() throws {
        for vector in vectors {
            try runVector(vector)
        }
    }

    func runVector(_ v: GoldenVector) throws {
        // Parse inputs
        guard let seed = Data(hexString: v.author_seed) else {
            XCTFail("\(v.name): invalid seed hex")
            return
        }

        let keypair = Keypair(seed: seed)

        // Verify author matches
        XCTAssertEqual(keypair.author.hex, v.author_pk, "\(v.name): author mismatch")

        // Parse refs
        let refs = v.refs.compactMap { hex -> ReceiptId? in
            guard let data = Data(hexString: hex) else { return nil }
            return ReceiptId(bytes: data)
        }
        XCTAssertEqual(refs.count, v.refs.count, "\(v.name): failed to parse refs")

        // Parse payload
        guard let payload = Data(hexString: v.payload) else {
            XCTFail("\(v.name): invalid payload hex")
            return
        }

        // Test canonical content
        let contentBytes = canonicalContent(
            author: keypair.author.bytes,
            schema: v.schema,
            refs: refs.map { $0.bytes },
            payload: payload
        )
        XCTAssertEqual(contentBytes.hexString, v.content_bytes, "\(v.name): content_bytes mismatch")

        // Test signed message
        let signMsg = signMessage(contentBytes)
        XCTAssertEqual(signMsg.hexString, v.signed_message, "\(v.name): signed_message mismatch")

        // Create receipt
        let receipt = try Receipt(
            keypair: keypair,
            schema: v.schema,
            refs: refs,
            payload: payload
        )

        // Test signature (note: Ed25519 signatures should be deterministic in CryptoKit)
        XCTAssertEqual(receipt.signature.hex, v.signature, "\(v.name): signature mismatch")

        // Test receipt bytes
        XCTAssertEqual(receipt.toBytes().hexString, v.receipt_bytes, "\(v.name): receipt_bytes mismatch")

        // Test receipt ID
        XCTAssertEqual(receipt.id().hex, v.receipt_id, "\(v.name): receipt_id mismatch")

        // Test CID
        XCTAssertEqual(receipt.cid(), v.cid, "\(v.name): cid mismatch")

        // Test verification
        XCTAssertNoThrow(try receipt.verify(), "\(v.name): verification failed")

        // Test roundtrip
        let decoded = try Receipt.fromBytes(receipt.toBytes())
        XCTAssertEqual(decoded.id(), receipt.id(), "\(v.name): roundtrip failed")
    }
}
