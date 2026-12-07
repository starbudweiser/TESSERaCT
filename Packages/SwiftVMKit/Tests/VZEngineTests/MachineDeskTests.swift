import CoreGraphics
import Foundation
import ImageIO
import Testing
import VMCore
@testable import VZEngine

@Suite struct MachineDeskTests {
    @Test func aPictureOfTheDisplayKeepsItsColors() throws {
        // Two pixels as a display's surface has them: blue first, then green, red, and a byte that
        // says nothing. A red one and a blue one, in a row that is longer than its pixels.
        let frame = ScreenFrame(width: 2, height: 1, bytesPerRow: 12, pixels: Data([0, 0, 255, 0, 255, 0, 0, 0, 9, 9, 9, 9]))
        let png = try #require(frame.png())

        let source = try #require(CGImageSourceCreateWithData(png as CFData, nil))
        let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(image.width == 2 && image.height == 1)
        var pixels = [UInt8](repeating: 0, count: 8)
        let context = try #require(CGContext(
            data: &pixels, width: 2, height: 1, bitsPerComponent: 8, bytesPerRow: 8, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: 2, height: 1))
        #expect(Array(pixels[0..<3]) == [255, 0, 0])
        #expect(Array(pixels[4..<7]) == [0, 0, 255])
    }

    @Test func aPlaceIsCountedWithinThePictureAndNotItsBars() {
        // A 16:9 display in a 16:10 view is shown 1280 by 720, with a bar of 40 above and below.
        let view = CGRect(x: 0, y: 0, width: 1280, height: 800)
        let top = MachineDesk.point(0, 0, of: (1920, 1080), in: view)
        let bottom = MachineDesk.point(1919, 1079, of: (1920, 1080), in: view)
        #expect(abs(top.x - 1.0 / 3) < 0.001 && abs(top.y - (760 - 1.0 / 3)) < 0.001)
        #expect(abs(bottom.x - (1280 - 1.0 / 3)) < 0.001 && abs(bottom.y - (40 + 1.0 / 3)) < 0.001)
        // A narrower display has its bars at the sides.
        let narrow = MachineDesk.point(0, 0, of: (1024, 768), in: view)
        #expect(abs(narrow.x - (640.0 - 1024 * 800 / 768 / 2 + 800.0 / 768 / 2)) < 0.001)
    }
}
