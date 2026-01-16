import Foundation
import ChaingeKernel

// Create a keypair from a seed
let seed = Data(repeating: 0x42, count: 32)
let keypair = Keypair(seed: seed)
print("Author: \(keypair.author.hex)")

// Create a receipt
let receipt = try Receipt(
    keypair: keypair,
    schema: "test/v1",
    refs: [],
    payload: Data("hello world".utf8)
)

print("Receipt ID: \(receipt.id().hex)")
print("Receipt CID: \(receipt.cid())")

// Verify the receipt
try receipt.verify()
print("Signature verified!")

// Roundtrip test
let bytes = receipt.toBytes()
let decoded = try Receipt.fromBytes(bytes)
print("Roundtrip: \(receipt.id() == decoded.id() ? "OK" : "FAILED")")
