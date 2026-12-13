import UIKit

extension UIColor {
    /// Creates a colour from text such as `#d9d9d9`. Returns `nil` for anything else.
    convenience init?(hexString: String) {
        let digits = hexString.dropFirst()
        // The digits are checked one by one because `UInt32(_:radix:)` also accepts a leading "+".
        guard
            hexString.hasPrefix("#"),
            digits.count == 6,
            digits.allSatisfy(\.isHexDigit),
            let value = UInt32(digits, radix: 16)
        else {
            return nil
        }

        self.init(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }
}
