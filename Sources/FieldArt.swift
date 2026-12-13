import SpriteKit
import UIKit

/// Small original sprites drawn in memory. No web textures or remote assets.
enum FieldArt {
    static func color(_ value: Int) -> UIColor {
        UIColor(red: CGFloat((value >> 16) & 255) / 255,
                green: CGFloat((value >> 8) & 255) / 255,
                blue: CGFloat(value & 255) / 255, alpha: 1)
    }
    static let gold = color(0xffcf51)
    static let paper = color(0xfffbe9)
    static let ink = color(0x101f36)

    static func bitmap(_ w: Int, _ h: Int, draw: (CGContext) -> Void) -> SKTexture {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let canvas = UIGraphicsImageRenderer(size: CGSize(width: CGFloat(w), height: CGFloat(h)), format: f)
        let picture = canvas.image { context in
            context.cgContext.setShouldAntialias(false)
            draw(context.cgContext)
        }
        let texture = SKTexture(image: picture)
        texture.filteringMode = .nearest
        return texture
    }

    static func athlete(home: Bool, stride: Int) -> SKTexture {
        var rows = [
            "...kkkkk....",
            "..khhwhhk...",
            ".khhhwhhhk..",
            ".khhhkkkkkk.",
            ".khhhksswsk.",
            "..khhksskkk.",
            "..kkkkksk...",
            ".khwwhhkk...",
            ".khhhkwhhk..",
            "kshhhksssk..",
            ".kkhhwhkk...",
            "..kwwwwwk...",
            "..kkwwkk...."
        ]
        switch stride {
        case 1: rows += ["..kwkkwwk...",".kwk..kkwk..","kssk...kssk.","kkk....kkkk."]
        case 2: rows += ["...kwwkk....","...kwwk.....","..ksskkk....","..kkkkkk...."]
        default: rows += ["..kwkkwk....","..kwkkwk....",".ksskkskk...",".kkkkkkkk..."]
        }
        let colors: [Character: UIColor] = [
            "k": ink, "h": home ? gold : color(0xea5140), "w": paper,
            "s": home ? color(0xc77d48) : color(0x985839)
        ]
        return bitmap(12, 17) { c in
            for (row, line) in rows.enumerated() {
                for (col, pixel) in line.enumerated() {
                    if let paint = colors[pixel] {
                        c.setFillColor(paint.cgColor)
                        c.fill(CGRect(x: col, y: row, width: 1, height: 1))
                    }
                }
            }
        }
    }

    static func football() -> SKTexture {
        bitmap(11, 7) { c in
            c.setFillColor(ink.cgColor)
            c.fillEllipse(in: CGRect(x: 0, y: 0, width: 11, height: 7))
            c.setFillColor(color(0xa4471f).cgColor)
            c.fillEllipse(in: CGRect(x: 1, y: 1, width: 9, height: 5))
            c.setFillColor(paper.cgColor)
            c.fill(CGRect(x: 3, y: 2, width: 5, height: 1))
            c.fill(CGRect(x: 5, y: 1, width: 1, height: 3))
        }
    }

    static func field() -> SKTexture {
        bitmap(480, 270) { c in
            func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ tint: Int) {
                c.setFillColor(color(tint).cgColor)
                c.fill(CGRect(x: x, y: y, width: w, height: h))
            }
            box(0,0,480,270,0x0a2340)
            box(0,29,480,212,0xd8e7cc)
            box(0,34,480,202,0x127453)
            for i in 0..<10 {
                let start = 73 + i * 33
                if i.isMultiple(of: 2) { box(start,34,33,202,0x187d57) }
            }
            for line in 0...8 {
                let x = 73 + (326 * line) / 8
                box(x,34,1,202,0x7eb791)
                if line < 8 {
                    for hash in 1...4 {
                        let xx = x + (hash * 326) / 40
                        for y in [35, 107, 159, 230] { box(xx,y,1,5,0x94c5a0) }
                    }
                }
            }
            box(399,34,81,202,0x104377)
            for row in stride(from: 36, to: 235, by: 12) {
                box(403,row,75,1,0x164c7e)
            }
            box(398,34,3,202,0xfffbe9)
            box(71,34,2,202,0x87def3)
            for y in [31, 232] { box(398,y,4,7,0xff791e) }
            for y in [26,241] {
                for i in 0..<120 {
                    let seats = [0x3073a6, 0xf8ca52, 0xeef6ec, 0x6173a1, 0xbe503b, 0x0a2340]
                    box(i*4,y,3,3,seats[(i*13 + i/3 + y) % seats.count])
                }
            }
        }
    }
}
