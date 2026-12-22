#if canImport(CryptoKit)
import CatalogUpdate
import CryptoKit
import Foundation

/// Production Apple `CryptoKit` Ed25519 (`Curve25519.Signing`) signature verifier
/// conforming to `CatalogSignatureVerifier`.
/// Fails closed on unknown key IDs, malformed Base64/raw keys, or invalid signatures.
/// Zero hardcoded dev-bypass.
public struct CryptoKitCatalogVerifier: CatalogSignatureVerifier, Sendable {
    private let pinnedPublicKeysByID: [String: Data]

    /// Initializes the verifier with pinned raw 32-byte Ed25519 public keys keyed by `signingKeyId`.
    public init(pinnedPublicKeysByID: [String: Data]) {
        self.pinnedPublicKeysByID = pinnedPublicKeysByID
    }

    /// Convenience initializer accepting Base64-encoded raw 32-byte Ed25519 public keys.
    public init(pinnedBase64PublicKeysByID: [String: String]) throws {
        var decoded: [String: Data] = [:]
        for (keyID, b64) in pinnedBase64PublicKeysByID {
            let trimmed = b64.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let raw = Data(base64Encoded: trimmed), raw.count == 32 else {
                throw CatalogUpdateError.invalidManifest(
                    "Pinned Ed25519 public key for '\(keyID)' must be valid Base64 encoding of 32 raw bytes."
                )
            }
            decoded[keyID] = raw
        }
        self.pinnedPublicKeysByID = decoded
    }

    public func verifySignature(
        manifestCanonicalJSON: Data,
        signatureBase64: String,
        signingKeyId: String
    ) -> Bool {
        guard let rawPublicKey = pinnedPublicKeysByID[signingKeyId],
              rawPublicKey.count == 32,
              let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: rawPublicKey)
        else {
            return false
        }

        let trimmedSig = signatureBase64.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let signatureData = Data(base64Encoded: trimmedSig), signatureData.count == 64 else {
            return false
        }

        return publicKey.isValidSignature(signatureData, for: manifestCanonicalJSON)
    }
}
#endif
