/// Errors that can occur during kernel operations.
public enum KernelError: Error, Equatable {
    case schemaTooLong(Int)
    case schemaNotAscii
    case tooManyRefs(Int)
    case refsDuplicate
    case refsNotSorted
    case payloadTooLarge(Int)
    case invalidSignature
    case invalidPublicKey
    case malformedReceipt(String)
    case decodingError(String)
}

extension KernelError: CustomStringConvertible {
    public var description: String {
        switch self {
        case .schemaTooLong(let len):
            return "schema too long: \(len) bytes (max 256)"
        case .schemaNotAscii:
            return "schema must be ASCII"
        case .tooManyRefs(let count):
            return "too many refs: \(count) (max 128)"
        case .refsDuplicate:
            return "refs contain duplicates"
        case .refsNotSorted:
            return "refs not sorted"
        case .payloadTooLarge(let len):
            return "payload too large: \(len) bytes (max 65536)"
        case .invalidSignature:
            return "invalid signature"
        case .invalidPublicKey:
            return "invalid public key"
        case .malformedReceipt(let msg):
            return "malformed receipt: \(msg)"
        case .decodingError(let msg):
            return "decoding error: \(msg)"
        }
    }
}
