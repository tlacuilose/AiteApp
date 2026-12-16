# CanopyKit

A native Swift library for planting, growing and drawing small botanical collections. Swift 5.9, iOS 16+, macOS 13+. No third-party dependencies, network access, image assets or storage service. Canopy Studio is an independent client of the library and requires iOS 18.2+ or macOS 14+.

## Import

In Xcode, use File → Add Package Dependencies → Add Local and choose the folder containing this Package.swift. Add the CanopyKit library to your application target. For a sibling Swift package, use `.package(path: "../CanopyKit")` in dependencies and `.product(name: "CanopyKit", package: "CanopyKit")` in the consuming target.

```swift
import SwiftUI
import CanopyKit

struct GardenPanel: View {
    @State private var garden: Garden = {
        var bed = Garden()
        for _ in 0..<8 { bed.plant() }
        return bed
    }()

    var body: some View {
        GeometryReader { space in
            VStack {
                GardenView(garden, plot: garden.plotCount - 1)
                    .frame(height: space.size.height / 2)
                Button("Plant") { garden.plant() }
            }
        }
    }
}
```

Place GeometryReader in a bounded parent. Half height refers to that parent's available height, excluding any space already consumed by navigation and safe areas. For a scrolling feed, set an explicit frame or use a width-to-height ratio of 393/426. A full-width portrait phone panel is near square. Avoid forcing a landscape ratio onto it.

![Three automatic gardens, each 393 by 426 points](Previews/HalfPhone.png)

## Public model

```swift
var garden = Garden(seed: 98)
let first = garden.plant()                         // automatic form and species
var tree = garden.plant(.canopy, growth: 0.24)    // automatic species
tree.growth = 0.70
garden.plant(tree)                                 // update by ID
garden.plant(Plant(id: 42, species: .iris))
garden.remove(id: first.id)
let snapshot = try JSONEncoder().encode(garden)
let restored = try JSONDecoder().decode(Garden.self, from: snapshot)
```

- Use Garden() once per new collection. Persist the entire Codable value to preserve edits, membership and order. A seed alone reproduces the same sequence of automatic operations in this version. Generating a new garden inside a view body can change its appearance on redraw.
- Plant has an immutable UInt64 identity and Species. Supply a unique ID or accept the random default. Growth is a fraction from 0 through 1. Invalid nonfinite input becomes zero. A standalone PlantView(plant) fits a specimen to a transparent frame. Use the same plant when transplanting it into a garden.
- Species exposes name, latin, form and habitat. Garden exposes plants, habitat, features, plotCount and specimens(in:). Pages are zero-based, ten specimens each. A removal compacts later plots. Invalid plot indices show terrain only. Habitat and features belong to the whole garden.
- GardenView and PlantView are SwiftUI canvases. Garden.draw(in:size:plot:) and Plant.draw(in:size:) take a top-left origin CGContext in points. For individual interactions, pair the canvas with a list of specimens. Supply localized labels in the host as required. The studio uses English.
- The host decides when to plant and how to calculate growth. The package contains no external business rules. Garden development follows specimen count, independently of growth.

## Composition review

The [Botanischer Garten Frankfurt guide](https://www.palmengarten.de/de/botanischer-garten.html) describes transitions from beech to mixed oak and hornbeam woodland and wet streamside forest. It also describes sedges, yellow flag iris and white water lilies in different parts of the pond. The [RHS border guide](https://www.rhs.org.uk/garden-design/how-to-plan-a-border) recommends considering mature dimensions and site conditions. These inform the following design decisions.

1. **Build layers.** Fully automatic plots contain one canopy tree, two understory specimens, two shrubs, two taller perennials and three low flowering clumps. The first plant establishes structure. A weighted draw favors the leading habitat, leaving other species possible. Explicit choices override this mix. The 15 species represent visual roles across regions. This is an illustration, not a horticultural compatibility or flowering calendar model.
2. **Reserve space before growth.** Place larger forms first. Each plant tries 96 seeded positions, scoring depth, distance from water, shade, mature crown overlap, grouping and clear views of the bridge. The renderer draws from back to front. Growth changes preserve positions. Adding larger plants, changing habitat or resizing can recompose the scene.
3. **Vary the site without asking for parameters.** Each garden has a random seed. It controls the bend of the path, waterline, sun, ridge line, planting drifts and individual specimen seeds. Each plot gets a distinct landscape. The most common habitat leads, with ties retaining the previous leader.
4. **Reveal features in order.** Path, pond, stream, footbridge and water lilies appear at 1/3/5/7/9 plants for meadow, 2/3/4/6/8 for woodland, and 1/2/4/7/10 for bank. The renderer retains the highest stage across prefixes of the current collection. Removing a plant can lower that stage. These timings are artistic choices.
5. **Compose in the destination frame.** The old fixed scene and paired rows have been replaced. A tall frame puts the horizon at 32%, a near-square frame at 41%, and a wide frame at 48%. The extra space in portrait separates ground layers. Each plant uses one uniform scale. The same collection is shown in [portrait](Previews/Portrait.png), [square](Previews/Square.png) and [wide](Previews/Wide.png). The wide example matches the leftmost phone panel.

![Wide garden](Previews/Wide.png)

## Studio and verification

Open CanopyStudio.xcodeproj and run CanopyStudio on My Mac or an iPhone simulator. The studio imports the local package. The studio opens in **Nursery** with one sample magnolia and a separate six-plant garden. Use **New plant** to create a specimen. Switch between drafts with the specimen picker. Choose a growth form and species, then try **New variation** for a different seed at the same growth. Drag the slider or use 0%, 25%, 50%, 75% and 100% presets.

**Plant in garden** moves the selected specimen into the garden at its current growth and shows its plot. Other drafts stay in the nursery. In **Garden**, compare frames, inspect the latest specimen, adjust its growth, or add an automatic planting. **Examples** can replace the garden with a new planting or an empty bed. A new plot opens on plant 11. State is session-only.

Run `swift test` for model and layout tests. Run `bash render.sh` on macOS to recreate the 2× PNGs. The preview tool selects the first seed representing each habitat for the comparison. The app uses an unconstrained random seed.

The layout uses approximate crown footprints. Some overlap is natural and crowded custom collections can hide details. The same five landscape features recur across plots. This version redraws on state changes and does not continuously animate. Profile target devices before using many live canvases in a scrolling list. For migration, preserve the encoded species and form integer values and version saved data in the host.
