# Contributing to Chainge Kernel for Swift

Thank you for your interest in contributing to the Chainge Kernel! This document provides guidelines for contributing to the Swift implementation.

## Code of Conduct

Be respectful, inclusive, and constructive. We're building infrastructure for trust - let's embody that in our community.

## Getting Started

1. Fork the repository
2. Clone your fork: `git clone https://github.com/YOUR_USERNAME/Chainge-Kernel.Swift.git`
3. Create a branch: `git checkout -b feature/your-feature`
4. Make your changes
5. Run tests: `swift test`
6. Commit with clear messages
7. Push and open a Pull Request

## Development Setup

```bash
# Clone
git clone https://github.com/ericyarmo/Chainge-Kernel.Swift.git
cd Chainge-Kernel.Swift

# Build
swift build

# Test
swift test

# Run example
swift run Runner
```

## Golden Vector Compatibility

**Critical**: All changes must maintain compatibility with the golden vector test suite. These vectors ensure byte-for-byte compatibility across all Chainge Kernel implementations (Rust, TypeScript, Go, etc.).

```bash
swift test --filter GoldenVectorTests
```

If golden tests fail, your changes break cross-platform compatibility and cannot be merged.

## What We're Looking For

### Good Contributions

- Bug fixes with test coverage
- Performance improvements (with benchmarks)
- Documentation improvements
- Additional test cases
- Platform support (watchOS, tvOS, visionOS)

### Before Adding Features

The Chainge Kernel is intentionally minimal. Before proposing new features:

1. Check if other implementations have the feature
2. Open an issue to discuss the design
3. Consider if it belongs in application code instead

## Pull Request Guidelines

### PR Checklist

- [ ] All tests pass (`swift test`)
- [ ] Golden vector tests pass
- [ ] Code follows Swift conventions
- [ ] Public APIs have documentation comments
- [ ] No unnecessary dependencies added
- [ ] Commit messages are clear and descriptive

### Commit Messages

```
feat: Add support for watchOS

- Add watchOS 8.0+ platform target
- Update Package.swift
- Verify all tests pass on watchOS simulator
```

Use prefixes: `feat:`, `fix:`, `docs:`, `test:`, `refactor:`, `perf:`

## Code Style

- Follow Swift API Design Guidelines
- Use meaningful variable names
- Document public APIs with `///` comments
- Keep functions focused and testable
- Prefer immutability (`let` over `var`)

## Testing

### Running Tests

```bash
# All tests
swift test

# Specific test
swift test --filter testCreateAndVerify

# Golden vectors only
swift test --filter GoldenVectorTests
```

### Writing Tests

```swift
func testYourFeature() throws {
    // Arrange
    let keypair = Keypair()

    // Act
    let receipt = try Receipt(
        keypair: keypair,
        schema: "test/v1",
        refs: [],
        payload: Data("test".utf8)
    )

    // Assert
    XCTAssertNoThrow(try receipt.verify())
}
```

## Security

If you discover a security vulnerability, please email security@chainge.io instead of opening a public issue.

## Questions?

- Open a GitHub Issue for bugs or feature discussions
- Check existing issues before creating new ones

## License

By contributing, you agree that your contributions will be licensed under the MIT License.

---

Thank you for helping make Chainge Kernel better!
