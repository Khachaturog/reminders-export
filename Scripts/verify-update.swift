import Foundation
import CryptoKit

guard CommandLine.arguments.count == 2,
      let keyB64 = ProcessInfo.processInfo.environment["SPARKLE_PUBLIC_KEY"],
      let sigB64 = ProcessInfo.processInfo.environment["UPDATE_SIGNATURE"],
      let keyData = Data(base64Encoded: keyB64),
      let signature = Data(base64Encoded: sigB64) else {
    fatalError("Missing or invalid verification inputs")
}
let key = try Curve25519.Signing.PublicKey(rawRepresentation: keyData)
let bytes = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]), options: .mappedIfSafe)
guard key.isValidSignature(signature, for: bytes) else {
    fatalError("Update signature does not match the configured public key")
}
print("Update signature verified against embedded public key")
