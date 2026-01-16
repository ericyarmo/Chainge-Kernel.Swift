//
//  ChaingeKernel.swift
//  ChaingeKernel
//
//  The Chainge Kernel - cryptographic receipts for verifiable computation.
//
//  A receipt is an immutable, signed attestation with four semantic fields:
//  - Author: Who created this (Ed25519 public key)
//  - Schema: How to interpret the payload (URI string)
//  - Refs: Causal references to other receipts (content-addressed)
//  - Payload: The actual content (opaque bytes)
//
//  Receipts form a DAG (Directed Acyclic Graph) enabling:
//  - Tamper-proof audit trails
//  - Causal ordering of events
//  - Cross-platform verification
//  - Content-addressed storage (IPFS-compatible)
//
//  Copyright (c) 2025 Chainge. MIT License.
//

import Foundation

/// Chainge Kernel version.
///
/// This version must match across all language implementations
/// to ensure golden vector compatibility.
public let kernelVersion = "1.0.0"
