// Writes a PNG without an alpha channel, as App Store Connect requires. Transparent pixels (a Mac window's
// rounded corners) take the colour of the pixel at X,Y, so they blend into the window instead of turning black.
// Usage: swift scripts/flatten-png.swift IN OUT [X Y]   (X Y default to 1,1, measured from the top left)
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count >= 3,
      let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: arguments[1]) as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
    print("usage: flatten-png.swift IN OUT [X Y]")
    exit(1)
}
let width = image.width, height = image.height
let sampleX = arguments.count > 4 ? Int(arguments[3]) ?? 1 : 1
let sampleY = arguments.count > 4 ? Int(arguments[4]) ?? 1 : 1
let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

// The sample pixel's colour, read from the image as drawn into a known RGBA layout.
var pixel = [UInt8](repeating: 0, count: 4)
if let probe = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
    probe.draw(image, in: CGRect(x: -sampleX, y: sampleY - height + 1, width: width, height: height))
}
let alpha = max(CGFloat(pixel[3]), 1)
let fill = CGColor(colorSpace: space, components: [CGFloat(pixel[0]) / alpha, CGFloat(pixel[1]) / alpha,
                                                   CGFloat(pixel[2]) / alpha, 1]) ?? CGColor(gray: 0, alpha: 1)

guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                              space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { exit(1) }
context.setFillColor(fill)
context.fill(CGRect(x: 0, y: 0, width: width, height: height))
context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
guard let flat = context.makeImage(),
      let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: arguments[2]) as CFURL,
                                                        UTType.png.identifier as CFString, 1, nil) else { exit(1) }
CGImageDestinationAddImage(destination, flat, nil)
exit(CGImageDestinationFinalize(destination) ? 0 : 1)
