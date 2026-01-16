import Foundation

// MARK: - Constants

/// Domain separation prefix for signing.
public let signDomain = Data("chainge/receipt-sig/v1".utf8)

/// Domain separation prefix for receipt ID.
public let idDomain = Data("chainge/receipt-id/v1".utf8)

/// Maximum schema length in bytes.
public let maxSchemaLen = 256

/// Maximum number of refs.
public let maxRefs = 128

/// Maximum payload length in bytes.
public let maxPayloadLen = 65536

// MARK: - CBOR Keys (sorted by encoded bytes)

private enum Keys {
    static let refs = "refs"        // 4 chars
    static let author = "author"    // 6 chars
    static let schema = "schema"    // 6 chars (but 's' > 'a')
    static let payload = "payload"  // 7 chars
    static let signature = "signature" // 9 chars
}

// MARK: - Canonical CBOR Encoding

/// Encode receipt content to canonical CBOR bytes (for signing).
///
/// Keys are sorted by CBOR-encoded bytes (RFC 8949 canonical):
/// "refs" (4) < "author" (6) < "schema" (6, 's' > 'a') < "payload" (7)
public func canonicalContent(
    author: Data,
    schema: String,
    refs: [Data],
    payload: Data
) -> Data {
    var buf = Data()

    // Map with 4 entries
    encodeMapHeader(&buf, count: 4)

    // Key order: refs, author, schema, payload (sorted by CBOR-encoded key bytes)

    // refs
    encodeText(&buf, Keys.refs)
    encodeArray(&buf, refs.map { encodeBytes($0) })

    // author
    encodeText(&buf, Keys.author)
    encodeBytes(&buf, author)

    // schema
    encodeText(&buf, Keys.schema)
    encodeText(&buf, schema)

    // payload
    encodeText(&buf, Keys.payload)
    encodeBytes(&buf, payload)

    return buf
}

/// Build the message to sign (with domain separation).
public func signMessage(_ contentBytes: Data) -> Data {
    var msg = Data(capacity: signDomain.count + contentBytes.count)
    msg.append(signDomain)
    msg.append(contentBytes)
    return msg
}

/// Encode full receipt to canonical CBOR bytes.
///
/// Keys are sorted by CBOR-encoded bytes:
/// "refs" (4) < "author" (6) < "schema" (6) < "payload" (7) < "signature" (9)
public func canonicalReceipt(
    author: Data,
    schema: String,
    refs: [Data],
    payload: Data,
    signature: Data
) -> Data {
    var buf = Data()

    // Map with 5 entries
    encodeMapHeader(&buf, count: 5)

    // Key order: refs, author, schema, payload, signature

    // refs
    encodeText(&buf, Keys.refs)
    encodeArray(&buf, refs.map { encodeBytes($0) })

    // author
    encodeText(&buf, Keys.author)
    encodeBytes(&buf, author)

    // schema
    encodeText(&buf, Keys.schema)
    encodeText(&buf, schema)

    // payload
    encodeText(&buf, Keys.payload)
    encodeBytes(&buf, payload)

    // signature
    encodeText(&buf, Keys.signature)
    encodeBytes(&buf, signature)

    return buf
}

// MARK: - CBOR Primitives

private func encodeUint(_ buf: inout Data, major: UInt8, _ n: UInt64) {
    let mt = major << 5
    if n < 24 {
        buf.append(mt | UInt8(n))
    } else if n <= 0xff {
        buf.append(mt | 24)
        buf.append(UInt8(n))
    } else if n <= 0xffff {
        buf.append(mt | 25)
        buf.append(contentsOf: withUnsafeBytes(of: UInt16(n).bigEndian) { Array($0) })
    } else if n <= 0xffffffff {
        buf.append(mt | 26)
        buf.append(contentsOf: withUnsafeBytes(of: UInt32(n).bigEndian) { Array($0) })
    } else {
        buf.append(mt | 27)
        buf.append(contentsOf: withUnsafeBytes(of: n.bigEndian) { Array($0) })
    }
}

private func encodeBytes(_ buf: inout Data, _ bytes: Data) {
    encodeUint(&buf, major: 2, UInt64(bytes.count))
    buf.append(bytes)
}

/// Encode bytes and return the result.
private func encodeBytes(_ bytes: Data) -> Data {
    var buf = Data()
    encodeBytes(&buf, bytes)
    return buf
}

private func encodeText(_ buf: inout Data, _ s: String) {
    let utf8 = Data(s.utf8)
    encodeUint(&buf, major: 3, UInt64(utf8.count))
    buf.append(utf8)
}

private func encodeMapHeader(_ buf: inout Data, count: Int) {
    encodeUint(&buf, major: 5, UInt64(count))
}

private func encodeArray(_ buf: inout Data, _ items: [Data]) {
    encodeUint(&buf, major: 4, UInt64(items.count))
    for item in items {
        buf.append(item)
    }
}

// MARK: - CBOR Decoding

/// Decode a receipt from canonical CBOR bytes.
public func decodeReceipt(_ bytes: Data) throws -> (
    author: Data,
    schema: String,
    refs: [Data],
    payload: Data,
    signature: Data
) {
    var offset = 0

    // Read map header
    guard bytes.count > 0 else {
        throw KernelError.decodingError("empty input")
    }

    let (mapLen, _) = try readMapHeader(bytes, at: &offset)
    guard mapLen == 5 else {
        throw KernelError.malformedReceipt("expected 5 fields, got \(mapLen)")
    }

    var author: Data?
    var schema: String?
    var refs: [Data]?
    var payload: Data?
    var signature: Data?

    for _ in 0..<5 {
        let key = try readText(bytes, at: &offset)

        switch key {
        case Keys.author:
            author = try readBytes(bytes, at: &offset)
        case Keys.schema:
            schema = try readText(bytes, at: &offset)
        case Keys.refs:
            refs = try readRefArray(bytes, at: &offset)
        case Keys.payload:
            payload = try readBytes(bytes, at: &offset)
        case Keys.signature:
            signature = try readBytes(bytes, at: &offset)
        default:
            throw KernelError.malformedReceipt("unknown key: \(key)")
        }
    }

    guard let a = author, a.count == 32 else {
        throw KernelError.malformedReceipt("invalid author")
    }
    guard let s = schema else {
        throw KernelError.malformedReceipt("missing schema")
    }
    guard let r = refs else {
        throw KernelError.malformedReceipt("missing refs")
    }
    guard let p = payload else {
        throw KernelError.malformedReceipt("missing payload")
    }
    guard let sig = signature, sig.count == 64 else {
        throw KernelError.malformedReceipt("invalid signature")
    }

    return (a, s, r, p, sig)
}

// MARK: - CBOR Reading Helpers

private func readMapHeader(_ data: Data, at offset: inout Int) throws -> (count: Int, majorType: UInt8) {
    guard offset < data.count else {
        throw KernelError.decodingError("unexpected end of input")
    }

    let initial = data[offset]
    let majorType = initial >> 5
    let additionalInfo = initial & 0x1f
    offset += 1

    guard majorType == 5 else {
        throw KernelError.malformedReceipt("expected map, got major type \(majorType)")
    }

    let count = try readLength(data, at: &offset, additionalInfo: additionalInfo)
    return (count, majorType)
}

private func readLength(_ data: Data, at offset: inout Int, additionalInfo: UInt8) throws -> Int {
    if additionalInfo < 24 {
        return Int(additionalInfo)
    } else if additionalInfo == 24 {
        guard offset < data.count else {
            throw KernelError.decodingError("unexpected end of input")
        }
        let len = Int(data[offset])
        offset += 1
        return len
    } else if additionalInfo == 25 {
        guard offset + 2 <= data.count else {
            throw KernelError.decodingError("unexpected end of input")
        }
        let len = Int(UInt16(data[offset]) << 8 | UInt16(data[offset + 1]))
        offset += 2
        return len
    } else if additionalInfo == 26 {
        guard offset + 4 <= data.count else {
            throw KernelError.decodingError("unexpected end of input")
        }
        var len: UInt32 = 0
        for i in 0..<4 {
            len = len << 8 | UInt32(data[offset + i])
        }
        offset += 4
        return Int(len)
    } else {
        throw KernelError.decodingError("unsupported length encoding")
    }
}

private func readText(_ data: Data, at offset: inout Int) throws -> String {
    guard offset < data.count else {
        throw KernelError.decodingError("unexpected end of input")
    }

    let initial = data[offset]
    let majorType = initial >> 5
    let additionalInfo = initial & 0x1f
    offset += 1

    guard majorType == 3 else {
        throw KernelError.decodingError("expected text string, got major type \(majorType)")
    }

    let len = try readLength(data, at: &offset, additionalInfo: additionalInfo)
    guard offset + len <= data.count else {
        throw KernelError.decodingError("unexpected end of input")
    }

    let textData = data[offset..<(offset + len)]
    offset += len

    guard let text = String(data: textData, encoding: .utf8) else {
        throw KernelError.decodingError("invalid UTF-8 in text string")
    }

    return text
}

private func readBytes(_ data: Data, at offset: inout Int) throws -> Data {
    guard offset < data.count else {
        throw KernelError.decodingError("unexpected end of input")
    }

    let initial = data[offset]
    let majorType = initial >> 5
    let additionalInfo = initial & 0x1f
    offset += 1

    guard majorType == 2 else {
        throw KernelError.decodingError("expected byte string, got major type \(majorType)")
    }

    let len = try readLength(data, at: &offset, additionalInfo: additionalInfo)
    guard offset + len <= data.count else {
        throw KernelError.decodingError("unexpected end of input")
    }

    let result = Data(data[offset..<(offset + len)])
    offset += len
    return result
}

private func readRefArray(_ data: Data, at offset: inout Int) throws -> [Data] {
    guard offset < data.count else {
        throw KernelError.decodingError("unexpected end of input")
    }

    let initial = data[offset]
    let majorType = initial >> 5
    let additionalInfo = initial & 0x1f
    offset += 1

    guard majorType == 4 else {
        throw KernelError.decodingError("expected array, got major type \(majorType)")
    }

    let count = try readLength(data, at: &offset, additionalInfo: additionalInfo)
    var refs: [Data] = []
    refs.reserveCapacity(count)

    for _ in 0..<count {
        let refBytes = try readBytes(data, at: &offset)
        guard refBytes.count == 32 else {
            throw KernelError.malformedReceipt("ref must be 32 bytes")
        }
        refs.append(refBytes)
    }

    return refs
}
