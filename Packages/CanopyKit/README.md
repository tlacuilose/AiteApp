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

## Collections driven by host records

Pass the complete current list, including records still in progress. The host supplies stable UUIDs, growth and membership. Keep the opaque snapshot in the same storage scope as the records.

```swift
let entries = records.map {
    GardenCollection.Entry(id: $0.id, growth: $0.progress, planted: $0.isComplete)
}
let collection = GardenCollection(entries, snapshot: savedData)
if let data = collection.snapshot, data != savedData { save(data) }
```

Use `collection.specimen(for: id)` for both previews and planted specimens. `PlantIcon(plant)` fits the visible artwork into a list cell. On iOS, `GardenPager(collection.garden, pageLabel: Text("Garden"))` adds paging when needed. Use `GardenBlend()` as its bottom overlay and `GardenBlend(backgroundTo: color)` behind adjacent content.

- New records reserve a species using the automatic planting mix in assignment order. Planting a preview preserves its species even when completion order differs. The visible plot mix can therefore differ from the automatic mix.
- Membership changes preserve the relative order of remaining plants. A record that leaves the garden keeps its assignment while present in the list. Omit a record only when it is deleted.
- To upgrade an existing collection, pass the old JSON array of UInt64 plant IDs as `legacyOrder`, or empty Data when the original host stored no order. This imports the original 15-species UUID mapping and landscape seed. A saved snapshot takes precedence. An unreadable or unsupported snapshot returns nil for persistence so the host can keep the original bytes.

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
2. **Reserve space before growth.** Reserve the potential pond and both trail widths, then place specimens in insertion order. Each plant tries 288 seeded positions, scoring depth, distance from water, shade, mature crown overlap, grouping and clear views of the bridge. Candidate sizes use species-specific widths with clearance for sway. The solver protects the central bridge span and future stream, balances foliage on either side, and scores root separation, crown overlap and trunk alignment separately. The renderer draws from back to front. Growth changes preserve positions. Appending plants preserves previous roots even if the dominant habitat changes. Removing, reordering or resizing can recompose the scene.
3. **Vary the site without asking for parameters.** Each garden has a random seed. It controls the bend of the path, waterline, clouds, ridge line, planting drifts and individual specimen seeds. Each plot gets a distinct landscape. The most common habitat leads, with ties retaining the previous leader.
4. **Reveal features in order.** Path, pond, stream, footbridge and water lilies appear at 1/3/5/7/9 plants for meadow, 2/3/4/6/8 for woodland, and 1/2/4/7/10 for bank. The renderer retains the highest stage across prefixes of the current collection. Removing a plant can lower that stage. These timings are artistic choices.
5. **Compose in the destination frame.** The old fixed scene and paired rows have been replaced. A tall frame puts the horizon at 32%, a near-square frame at 41%, and a wide frame at 48%. The extra space in portrait separates ground layers. The solver adjusts lateral spread independently of mature height. The same collection is shown in [portrait](Previews/Portrait.png), [square](Previews/Square.png) and [wide](Previews/Wide.png). The wide example matches the leftmost phone panel.

![Wide garden](Previews/Wide.png)

## Planting by species

The [New York Botanical Garden](https://www.nybg.org/garden/native-plant-garden/) organizes its Native Plant Garden around habitats. CanopyKit uses that approach at miniature scale. The species links describe real plants. Group sizes and offsets are illustration choices. A shrub goal creates its own bed with a soft planted boundary. Companion stems share the original goal's growth and never affect plot capacity, habitat or feature counts. Trees retain individual trunks. Placement preferences yield to clear paths, water and existing plants.

| Species and source | Gardening context | CanopyKit interpretation |
| --- | --- | --- |
| [Woodland crocus](https://plants.ces.ncsu.edu/plants/crocus-tommasinianus/common-name/woodland-crocus/) | Naturalizes in grass and works in masses beside walks. | Five low clumps near the path, with a loose edge. |
| [Snowdrop](https://plants.ces.ncsu.edu/plants/galanthus-nivalis/common-name/snowdrops/) | Spreads into clumps beneath deciduous trees and shrubs. | Five clumps toward the woodland edge, favoring a nearby tree. |
| [Marsh marigold](https://plants.ces.ncsu.edu/plants/caltha-palustris/common-name/cowslip/) | Thrives on constantly moist pond margins. | Three small clumps at the bank, clear of the water surface. |
| [Purple coneflower](https://plants.ces.ncsu.edu/plants/echinacea-purpurea/) | Often repeated in sunny meadow borders. | Three upright clumps along the path, set back from its edge. |
| [Bleeding heart](https://www.rhs.org.uk/plants/293049/lamprocapnos-spectabilis/details) | Suits woodland beds and partially shaded borders. | Three arching clumps toward a shaded edge. |
| [Yellow flag iris](https://plants.ces.ncsu.edu/plants/iris-pseudacorus/) | Spreads along wet margins and into shallow water. | Three upright fans by the bank. The illustration keeps the roots on land. |
| [Butterfly bush](https://www.rhs.org.uk/plants/buddleja/border) | Often anchors the back of a sunny pollinator border. | Three shrubs in one open bed, behind the low flowers when space allows. |
| [Oakleaf hydrangea](https://plants.ces.ncsu.edu/plants/hydrangea-quercifolia/common-name/oakleaf-hydrangea/) | Grows at woodland margins and can stand alone as an accent. | Five shrubs form a shaded bed with one dominant flowering plant. |
| [Red-osier dogwood](https://mortonarb.org/plant-and-protect/trees-and-plants/red-osier-dogwood/) | Forms spreading thickets in moist areas. | Five shrubs follow the bank in one informal thicket. |
| [Eastern redbud](https://plants.ces.ncsu.edu/plants/cercis-canadensis/) | A small flowering tree of woodland edges and openings. | One spreading tree in an open middle layer. |
| [Flowering dogwood](https://plants.ces.ncsu.edu/plants/cornus-florida/) | An understory tree found along woodland margins. | One tree near the woodland edge, below the canopy. |
| [Goat willow](https://woodlandwildlifetoolkit.sylva.org.uk/downloads/factsheets/Goat%20willow.pdf#page=1) | Occurs in woods, hedgerows and damp grassland. | One small tree near a wet edge, set back from the channel. |
| [White oak](https://plants.ces.ncsu.edu/plants/quercus-alba/common-name/eastern-white-oak/) | A large shade tree suited to parkland and open ground. | One tall tree on open lawn, with space between trunk and path. |
| [Southern magnolia](https://plants.ces.ncsu.edu/plants/magnolia-grandiflora/) | Often displayed as a specimen in a large garden or park. | One upright focal tree with room for its crown. |
| [Black alder](https://ati.woodlandtrust.org.uk/how-to-record/species-guides/alder/) | Grows by rivers and in wet woodland. | One tall tree on the rear bank, clear of the stream. |

## Mature height

Each identity selects a repeatable height in metres from its species range in `Planting.swift`. These are representative values for the illustration, not the complete span of possible garden sizes. The species links above describe natural sizes and uses. The smaller plants use a compressed scale so they remain visible. At equal depth, 18 m maps to half the plot height or 57% of its width, whichever is smaller. Relative height uses an exponent of 0.78 below 18 m and 0.48 above it, with a minimum for small flowers.

Only depth and growth modify this height within a plot. Crown width, lean and root spacing can adapt independently. The renderer measures each tree’s seeded branch skeleton and adjusts vertical branch growth to meet its target. A continuous canopy is expected in a mature grove.

## Occlusion rules

Draw surface textures on their supporting surface. Clip path grit to the walk, water glints and lilies to the pond, and root grass to dry soil. Paint the hedge over the path and stream at the horizon. The pond bank hides the inflow and the end of a path until the bridge appears. Then the path ends at the bridge landing. Draw the bridge after all water details, including live ripples. Keep specimens sorted by ground depth so nearer plants can hide farther ones.

## Studio and verification

Open CanopyStudio.xcodeproj and run CanopyStudio on My Mac or an iPhone simulator. The studio imports the local package. The studio opens in **Nursery** with one sample magnolia and a separate six-plant garden. Use **New plant** to create a specimen. Switch between drafts with the specimen picker. Choose a growth form and species, then try **New variation** for a different seed at the same growth. Drag the slider or use 0%, 25%, 50%, 75% and 100% presets.

**Plant in garden** moves the selected specimen into the garden at its current growth and shows its plot. Other drafts stay in the nursery. In **Garden**, compare frames, inspect the latest specimen, adjust its growth, or add an automatic planting. **Examples** can replace the garden with a new planting or an empty bed. A new plot opens on plant 11. State is session-only.

Run `swift test` for model and layout tests. Run `bash render.sh` on macOS to recreate the 2× PNGs. The preview tool selects the first seed representing each habitat for the comparison. The app uses an unconstrained random seed.

The layout uses approximate crown footprints. Some overlap is natural and crowded custom collections can hide details. The same five landscape features recur across plots. GardenView follows local civil time with stylized dawn at 06:00 and dusk at 18:00. These times are independent of latitude and season. Wind, drifting clouds, ripples and fireflies use a 15 fps ceiling while active. Reduce Motion freezes these effects and keeps minute-scale lighting changes. Garden.draw uses a reproducible noon scene. Profile target devices before using many live canvases in a scrolling list. For migration, preserve the encoded species and form integer values and version saved data in the host.
