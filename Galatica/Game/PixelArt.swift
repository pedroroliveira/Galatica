import AppKit
import SpriteKit

/// Original, local pixel artwork. No downloaded artwork, fonts or network resources.
final class PixelArt {
    static let shared = PixelArt()
    private var cache: [String: SKTexture] = [:]
    private let palette: [Character: NSColor] = [
        "W": .init(white: 0.96, alpha: 1), "R": .init(srgbRed: 1, green: 0.20, blue: 0.27, alpha: 1),
        "Y": .init(srgbRed: 1, green: 0.83, blue: 0.20, alpha: 1), "B": .init(srgbRed: 0.19, green: 0.40, blue: 1, alpha: 1),
        "C": .init(srgbRed: 0.35, green: 0.94, blue: 1, alpha: 1), "G": .init(srgbRed: 0.24, green: 0.94, blue: 0.48, alpha: 1),
        "P": .init(srgbRed: 0.82, green: 0.35, blue: 1, alpha: 1), "O": .init(srgbRed: 1, green: 0.46, blue: 0.18, alpha: 1)
    ]
    func texture(_ name: String, frame: Int = 0) -> SKTexture {
        let key = "\(name)-\(frame % 2)"
        if let found = cache[key] { return found }
        let pixels: [String]
        switch name {
        case "player", "captive":
            pixels = [".......W.......", "......WWW......", "......WCW......", "......WCW......", "...W..WWW..W...", "...W..WRW..W...", "...WWWWRWWWW...", ".W.WWWWRWWWW.W.", ".WWWWWWRWWWWWW.", "WWWWWWWRWWWWWWW", "WWWBBWWWWWBBWWW", "WWBBBWWWWWBBBWW", "W.BB.WWWWW.BB.W", ".....R...R.....", ".....Y...Y....."]
        case "bee":
            pixels = frame % 2 == 0 ? ["Y............Y", ".Y...RRRR...Y.", "..Y.RYYYYR.Y..", "...YYYYYYYY...", "YY.YYRYYRYY.YY", ".YYYYYYYYYYYY.", "..YYYYRRYYYY..", "...YYRRRRYY...", "...YYRYYRYY...", "..YY..YY..YY..", ".YY...YY...YY.", "Y.....RR.....Y"] : ["..............", ".....RRRR.....", "Y...RYYYYR...Y", ".Y.YYYYYYYY.Y.", "..YYYRYYRYYY..", "..YYYYYYYYYY..", ".YYYYYRRYYYYY.", "Y..YYRRRRYY..Y", "...YYRYYRYY...", "...Y..YY..Y...", "..Y...YY...Y..", ".Y....RR....Y."]
        case "butterfly":
            pixels = frame % 2 == 0 ? ["BB..........BB", "BCB...RR...BCB", "BCCB.RYYR.BCCB", "BCCCBBYYBBCCCB", ".BCCCBBBBCCCB.", "..BCCRYYRCCB..", "...BBYYYYBB...", "..BCCBYYBCCB..", ".BCCCBYYBCCCB.", "BCCCBBYYBBCCCB", "BCCB..RR..BCCB", ".BB........BB."] : ["..............", ".BB...RR...BB.", ".BCB.RYYR.BCB.", "..BCBBYYBBCB..", "..BCCBBBBCCB..", "...BCRYYRCB...", "...BBYYYYBB...", "...BCBYYBCB...", "..BCCBYYBCCB..", "..BCBBYYBBCB..", ".BCB..RR..BCB.", ".BB........BB."]
        default:
            let color = name == "damaged" ? "B" : "G"
            let base = frame % 2 == 0 ? ["...GG......GG...", "..GYYG....GYYG..", ".GGYYGGGGGGYYGG.", "GGGYYGGGGGGYYGGG", "GYYYYGGRRGYYYYG", "GYYGGGGRRGGGYYG", ".GGGGYYYYYYGGGG.", "..GGYYRYYRYYGG..", "..GGYYYYYYYYGG..", ".GGGGYYYYYYGGGG.", "GGG..GGYYGG..GGG", "GG....GYYG....GG", ".G....GRRG....G.", "......G..G......"] : ["................", "...GG......GG...", "..GYYGGGGGGYYG..", ".GGYYGGGGGGYYGG.", ".GYYYGGRRGYYYG.", "..YGGGGRRGGGY..", "..GGGYYYYYYGGG..", "..GGYYRYYRYYGG..", "..GGYYYYYYYYGG..", "..GGGYYYYYYGGG..", ".GG..GGYYGG..GG.", ".G....GYYG....G.", "......GRRG......", "......G..G......"]
            pixels = base.map { $0.replacingOccurrences(of: "G", with: color) }
        }
        let texture = makeTexture(pixels)
        cache[key] = texture
        return texture
    }
    private func makeTexture(_ rows: [String]) -> SKTexture {
        let width = rows.map(\.count).max()!, height = rows.count
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: width * 4, bitsPerPixel: 32)!
        let bytes = rep.bitmapData!
        bytes.initialize(repeating: 0, count: rep.bytesPerRow * height)
        for (y, row) in rows.enumerated() {
            for (x, pixel) in row.enumerated() {
                guard let color = palette[pixel]?.usingColorSpace(.deviceRGB) else { continue }
                let offset = y * rep.bytesPerRow + x * 4
                bytes[offset] = UInt8(color.redComponent * 255)
                bytes[offset + 1] = UInt8(color.greenComponent * 255)
                bytes[offset + 2] = UInt8(color.blueComponent * 255)
                bytes[offset + 3] = 255
            }
        }
        let bitmap = NSImage(size: NSSize(width: width, height: height))
        bitmap.addRepresentation(rep)
        let texture = SKTexture(image: bitmap)
        texture.filteringMode = .nearest
        return texture
    }
}

extension SKColor {
    static let arcadeCyan = SKColor(srgbRed: 0.35, green: 0.94, blue: 1, alpha: 1)
    static let arcadeRed = SKColor(srgbRed: 1, green: 0.28, blue: 0.35, alpha: 1)
    static let arcadeGold = SKColor(srgbRed: 1, green: 0.83, blue: 0.25, alpha: 1)
}
