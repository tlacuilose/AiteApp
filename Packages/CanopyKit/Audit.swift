import CoreGraphics
import Foundation
import ImageIO

@main struct Audit {
  static func main() {
    let legacy = CommandLine.arguments.contains("legacy")
    let canvas = CGContext(
      data: nil, width: 810, height: 1302, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    canvas.translateBy(x: 0, y: 1302)
    canvas.scaleBy(x: 1, y: -1)
    canvas.setFillColor(rgb(0xf4f1e7))
    canvas.fill(CGRect(x: 0, y: 0, width: 810, height: 1302))
    var shown = Set<Habitat>()
    for (w, h) in [(393.0, 426.0), (320, 284), (402, 437), (440, 478), (393, 852), (844, 320)] {
      let size = CGSize(width: w, height: h)
      let overlay = CGRect(x: w * 0.12, y: h * 0.32, width: w * 0.76, height: h * 0.35)
      let empty = Data(#"{"version":1,"order":[],"assignments":[]}"#.utf8)
      var totals = [String: Int]()
      func count(_ s: String, _ n: Int = 1) { totals[s, default: 0] += n }
      let types: [GardenFeature] = [.glasshouse, .pavilion, .arbor, .bench]
      for seed in 1...360 {
        var d = Dice(seed: UInt64(seed))
        let records = (0..<22).map { i -> GardenCollection.Entry in
          let id = UUID(
            uuidString: String(
              format: "%08X-%04X-4%03X-A%03X-%012llX", Int(d.next() % 4_294_967_296),
              Int(d.next() % 65536), Int(d.next() % 4096), Int(d.next() % 4096),
              d.next() % 281_474_976_710_656))!
          return .init(
            id: id, progress: 1, completed: true,
            durationInDays: [1, 7, 2, 12, 20, 65, 30, 3, 180, 85, 180][min(i, 10)])
        }
        let g = GardenCollection(records, snapshot: legacy ? empty : nil).garden
        let s = g.site(size, 0)
        let h = String(describing: s.habitat)
        count(h)
        let q = s.layout(g.specimens(in: 0))
        let a = g.scene(size: size, viewport: .centered)
        let b = g.scene(size: size)
        let row = s.habitat.rawValue
        if w == 393 && size.height == 426 && !shown.contains(s.habitat) && seed == [5, 6, 2][row] {
          shown.insert(s.habitat)
          count("example ID sequence " + h + " #" + String(seed))
          for (col, plan) in [b, a].enumerated() {
            canvas.saveGState()
            canvas.translateBy(x: CGFloat(col * 402 + 7), y: CGFloat(row * 435 + 3))
            canvas.clip(to: CGRect(origin: .zero, size: size))
            plan.draw(in: canvas)
            if col == 1 {
              canvas.setFillColor(rgb(0x202039, 0.28))
              canvas.fill(overlay)
              canvas.setStrokeColor(rgb(0xfffadd))
              canvas.setLineDash(phase: 0, lengths: [5, 3])
              canvas.stroke(overlay, width: 1.6)
            }
            canvas.restoreGState()
          }
        }
        if a.structures != b.structures { count("changed structures") }
        if a.visitors != b.visitors { count("changed visitors") }
        if s.features.contains(.viewingDeck) {
          if let box = a.deckBounds {
            count("deck visible")
            if overlay.intersects(box) { count("deck overlaps exclusion") }
          }
          if b.visitors.contains(where: { $0.kind == .dragonflies }) { count("plain dragonfly") }
          if a.visitors.contains(where: { $0.kind == .dragonflies }) { count("dragonfly") }
        }
        if let main = types.first(where: s.features.contains) {
          count("eligible \(main)")
          for (label, plan) in [("app", a), ("plain", b)] {
            count(
              "\(h) \(label) \(plan.structures.first(where:{types.contains($0.kind)})?.kind.rawValue ?? "none")"
            )
          }
        }
        if a.structures.contains(where: { $0.kind == .lanterns }) { count("lantern") }
        if seed <= 90 && w == 393 && size.height == 426 {
          var last: [Site.Placement] = []
          var prior: [ScenePlan.Accent] = []
          var prev: Site?
          var growing = Garden(seed: g.seed, layoutVersion: g.layoutVersion)
          for p in g.specimens(in: 0) {
            growing.plant(p)
            let u = growing.site(size, 0)
            let z = u.layout(growing.plants)
            for old in last {
              count("root checks")
              if !z.contains(old) { count("shifted") }
            }
            let next = u.plan(z, avoiding: overlay).structures
            for prop in prior where prev?.features == u.features {
              count("unchanged eligibility")
              if !next.contains(prop) {
                count("moved or lost")
                if !next.contains(where: { $0.kind == prop.kind }) { count("lost") }
              }
            }
            prev = u
            prior = next
            last = z
          }
        }
      }
      print("size", w, h)
      for (k, v) in totals.sorted(by: { $0.key < $1.key }) { print(k, v) }
    }

    let out = CGImageDestinationCreateWithURL(
      URL(fileURLWithPath: legacy ? "legacy.png" : "regional.png") as CFURL,
      "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(out, canvas.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(out))
  }
}
