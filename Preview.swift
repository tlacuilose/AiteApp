import CoreGraphics
import Foundation
import ImageIO

@main struct Preview {
  static func main() {
    for (name, w, h, cols) in [
      ("HalfPhone", 393, 426, 3), ("Wide", 844, 320, 1), ("Portrait", 393, 852, 1),
      ("Square", 360, 360, 1),
    ] {
      let ctx = CGContext(
        data: nil, width: w * cols * 2, height: h * 2, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      ctx.translateBy(x: 0, y: Double(h * 2))
      ctx.scaleBy(x: 2, y: -2)
      for i in 0..<cols {
        var g = Garden(seed: 0)
        for seed in 1...200 {
          g = Garden(seed: UInt64(seed))
          for _ in 0..<10 { g.plant() }
          if g.habitat.rawValue == i { break }
        }
        precondition(g.habitat.rawValue == i)
        print(name, g.habitat)
        g.draw(in: ctx, size: CGSize(width: w, height: h))
        ctx.translateBy(x: Double(w), y: 0)
      }
      let out = CGImageDestinationCreateWithURL(
        URL(fileURLWithPath: "Previews/" + name + ".png") as CFURL, "public.png" as CFString, 1, nil
      )!
      CGImageDestinationAddImage(out, ctx.makeImage()!, nil)
      precondition(CGImageDestinationFinalize(out))
    }
  }
}
