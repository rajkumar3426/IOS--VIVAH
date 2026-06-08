import SwiftUI

extension Color {
    static let primaryBlue  = Color(red: 0x09 / 255.0, green: 0x86 / 255.0, blue: 0xC5 / 255.0)
    static let darkBlue     = Color(red: 0x31 / 255.0, green: 0x30 / 255.0, blue: 0x83 / 255.0)
    static let grayLight    = Color(red: 0x87 / 255.0, green: 0x98 / 255.0, blue: 0xA3 / 255.0)

    static let successGreen = Color.primaryBlue
}

extension LinearGradient {
    static let primaryHorizontal = LinearGradient(
        colors: [.primaryBlue, .darkBlue],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let primaryVertical = LinearGradient(
        colors: [.primaryBlue, .darkBlue],
        startPoint: .top,
        endPoint: .bottom
    )

    static let darkBackground = LinearGradient(
        colors: [Color(red: 0x1A / 255.0, green: 0x1A / 255.0, blue: 0x1A / 255.0), .black],
        startPoint: .top,
        endPoint: .bottom
    )
}
