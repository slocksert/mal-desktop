import Foundation
import Security

public enum PKCE {
    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    public static func makeVerifier() -> String { random(length: 128) }

    public static func makeState() -> String { random(length: 32) }

    private static func random(length: Int) -> String {
        let limit = UInt8(256 - 256 % alphabet.count)
        var result: [Character] = []
        result.reserveCapacity(length)
        while result.count < length {
            var bytes = [UInt8](repeating: 0, count: length)
            precondition(SecRandomCopyBytes(kSecRandomDefault, length, &bytes) == errSecSuccess, "no system randomness")
            for byte in bytes where byte < limit && result.count < length {
                result.append(alphabet[Int(byte) % alphabet.count])
            }
        }
        return String(result)
    }
}
