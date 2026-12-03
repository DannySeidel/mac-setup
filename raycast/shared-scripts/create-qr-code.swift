#!/usr/bin/swift

// Required parameters:
// @raycast.schemaVersion 1
// @raycast.title Create QR Code
// @raycast.mode compact
// @raycast.packageName Utilities
//
// Optional parameters:
// @raycast.icon qrcode
//
// Arguments:
// @raycast.argument1 { "type": "text", "placeholder": "Content" }
//
// Documentation:
// @raycast.author DannySeidel
// @raycast.authorURL https://raycast.com/DannySeidel

import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import ImageIO

guard CommandLine.arguments.count > 1 else {
    fatalError("Content is required")
}

let payload = CommandLine.arguments[1]
guard let downloadsDirectory = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first else {
    fatalError("Could not locate the Downloads folder")
}
let outputURL = downloadsDirectory.appendingPathComponent("qr-code.png")
let filter = CIFilter.qrCodeGenerator()
filter.message = Data(payload.utf8)
filter.correctionLevel = "M"
guard let outputImage = filter.outputImage else {
    fatalError("Could not generate QR code")
}
let scale = 12.0
let scaledImage = outputImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
let context = CIContext()
guard let pngData = context.pngRepresentation(
    of: scaledImage,
    format: .RGBA8,
    colorSpace: CGColorSpaceCreateDeviceRGB()
) else {
    fatalError("Could not encode QR code as PNG")
}
try pngData.write(to: outputURL)

print("Created QR code at \(outputURL.path)")
