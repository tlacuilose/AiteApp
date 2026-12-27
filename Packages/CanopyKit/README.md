# CanopyKit

A native Swift library for planting, growing and drawing small botanical collections. Swift 5.9, iOS 16+, macOS 13+. Rendering and identification work offline. The guide bundles credited species photographs and translations. Source and license links open externally. Canopy Studio is an independent client of the library and requires iOS 18.2+ or macOS 14+.

## Releases

[VERSION](VERSION) records the package version independently of Aite, the Swift tools version and saved garden formats. See the [release notes and migration guide](CHANGELOG.md).

Use [Semantic Versioning](https://semver.org/) in `MAJOR.MINOR.PATCH` form. During initial development, increment the minor version for new features or breaking changes and reserve patches for compatible fixes. Starting with 1.0.0, increment the major version for breaking changes, the minor version for compatible features and the patch version for compatible fixes.

For each release, update VERSION and move the unreleased notes into a matching dated section in CHANGELOG.md. After merge, tag the reviewed Aite commit with `canopykit/vMAJOR.MINOR.PATCH`. These tags identify the monorepo revision. Aite consumes CanopyKit as a local Swift package.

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
    GardenCollection.Entry(id: $0.id, progress: $0.progress, completed: $0.isComplete, durationInDays: $0.durationInDays)
}
let collection = GardenCollection(entries, snapshot: savedData)
if let data = collection.snapshot, data != savedData { save(data) }
```

Use `collection.icon(for: id)` for a scaled preview and `collection.specimen(for: id)` to inspect the underlying specimen. `PlantIcon(plant)` fits the visible artwork into a list cell. On iOS, `GardenPager(collection.garden, pageLabel: Text("Garden"))` adds paging when needed. Use `GardenBlend()` as its bottom overlay and `GardenBlend(backgroundTo: color)` behind adjacent content.

- New records reserve a species using the automatic planting mix in assignment order. Planting a preview preserves its species even when completion order differs. The visible plot mix can therefore differ from the automatic mix.
- Membership changes preserve the relative order of remaining plants. A record that leaves the garden keeps its assignment while present in the list. Omit a record only when it is deleted.
- To upgrade an existing collection, pass the old JSON array of UInt64 plant IDs as `legacyOrder`, or empty Data when the original host stored no order. A nonempty import restores the original 15-species UUID mapping and landscape seed. An empty initial collection with no saved order starts fresh. A saved snapshot takes precedence. An unreadable or unsupported snapshot returns nil for persistence so the host can keep the original bytes.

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
- Species exposes name, latin, form and habitat. Garden exposes plants, habitat, features, plotCount and specimens(in:). Pages are zero-based, ten specimens each. A removal compacts later plots. Invalid plot indices show terrain only. Use `district(in:)` for plot-specific habitat, points and eligible features. The habitat and features properties on Garden describe the first plot.
- GardenView and PlantView are SwiftUI canvases. Garden.draw(in:size:plot:) and Plant.draw(in:size:) take a top-left origin CGContext in points. For individual interactions, pair the canvas with a list of specimens. Supply localized labels in the host as required. The studio uses English.
- The host decides when to plant and how to calculate growth. The package contains no external business rules. The host can supply a full duration in days or use the existing growth, membership and optional form initializer.

## Development

Each ID earns a single award on first planting. A duration below 4 days gives groundcover (1 point), then 4 days gives a perennial (2), 14 a shrub (4), 60 a small tree (7) and 180 a canopy tree (12). Editing, removing or replanting the same ID never pays twice. Each award stays with its original plot when later specimens shift forward. Version 2 and later snapshots remember the opaque ID, plot and points after deletion. Versions without history start with their currently planted records. Hosts should reset the snapshot when erasing the whole collection.

The garden advances through clearing, garden, cultivated, botanical, established, grand and reserve at 0, 3, 10, 25, 50, 100 and 200 lifetime points. Each ten-place district starts with its own points. Once a district has earned 10 points, established gardens unlock local features through 18 and grand gardens through 28. This lets a full plot of small flowers keep developing.

| District | Local milestones |
| --- | --- |
| Meadow | Trail and flowers at 3, butterflies at 5, bench at 10, arbor at 18, birds at 28 |
| Woodland | Ferns at 3, trail at 5, birds at 8, bench at 12, butterflies at 18, pavilion at 28 |
| Stream bank | Pond at 3, trail and dragonflies at 5, stream at 8, viewing deck at 12, lilies and fish at 18, cascade at 28 |

Cultivated gardens gain fireflies in developed plots. Botanical gardens pave trails, established gardens add lanterns, grand meadows can host a glasshouse and reserves develop denser borders. Features are eligible for placement. The planner can choose a smaller structure or omit a visitor or structure if its entire footprint cannot fit.

## Idle motion

ScenePlan owns each flight envelope and scheduled light. Composition tries a shifted 100-unit bird corridor, then 70, then the original 44. Meadow butterflies prefer verified flower tips from the border generator. Fireflies share a slot only if their travel rectangles are disjoint. The five slots hold up to three lights apiece. Planner decisions and Studio outlines use swept bounds.

MotionFrame samples poses from active elapsed seconds and the landscape phase. Rooted wind uses separate responses for five growth forms. A hinged upper tree shares a raster with the stationary lower trunk. Pond motion stays under reeds, floating plants and decking. The selected page advances at up to 15 fps or 8 in Low Power Mode. Inactive pages pause. Reduce Motion uses a composed still pose with slow lighting updates.

In Studio open Scene inspector and enable Inspect motion to scrub a minute by day or night. Compare with full frame to check clearances. For repeatable exports use the same moment with both renderers.

```swift
let moment = GardenMoment(seconds: 3.25, hour: 20)
let preview = GardenView(garden, viewport: viewport).frozen(at: moment)
plan.draw(in: context, diagnostics: true, moment: moment)
```

## Scene generation

Use the same normalized viewport for a live view, a static export or a Studio comparison. Coordinates run from zero to one with the origin at top left.

```swift
let viewport = GardenViewport(exclusions: [titleBounds, controlBounds], quiet: [captionBounds])
let plan = garden.scene(size: frameSize, plot: 0, viewport: viewport)
plan.draw(in: context, diagnostics: true)
let live = GardenView(garden, viewport: viewport)
```

A host can mark foreground views with `gardenExclusion()` and attach `gardenBackground { viewport in ... }` to their common container. The library resolves bounds without writing transient view state. Exclusions constrain architecture, deck, flying visitors and fireflies. Quiet areas lower candidate scores. Land, plants and water remain continuous underneath host text. A blocked deck leaves a path that meets the pond. The landscape, roots and growth never depend on the host text.

1. A district provides eligible features. Species profiles supply stable storage IDs, names, form, habitat, preferences, group size and dimensions.
2. Site geometry reserves space for reachable surfaces at maturity. Structure candidates use fixed per-seed rankings and a shared approach rectangle for collision, drawing and soil clipping. Rejection counters identify blocked candidates. Buildings step down through smaller alternatives or can be omitted.
3. ScenePlan holds resolved terrain, planting, approaches, light and visitor envelopes, depth-sorted upright objects and placement decisions. The static and live backends share this solution. The live view caches plant art and applies time-dependent effects outside the solver. Decorative texture stays local to its supporting surface.
4. Snapshot schema 3 stores a separate layout version. Versions 1 and 2 migrate to legacy geometry and seed 42. Legacy Codable gardens keep their recorded seed. A fresh collection starts with a supplied seed, the first record’s stable key or a fresh seed for an empty garden. Persist the first snapshot before rebuilding. An unsupported snapshot returns nil for persistence. The legacy version protects terrain and roots, while visibility and decoration rules can improve across releases.

## Inspecting and measuring a scene

In Canopy Studio, choose Garden, then Scene inspector. Try a numeric seed, step to the next landscape, compare the full frame with a centered exclusion or a larger text preset, and inspect the footprint overlay. The Aite preset reproduces the original audit rectangle. Aite itself measures its foreground. The checker samples 24 consecutive landscape seeds without changing plant identity. Counts refer to accepted plans, before time-of-day effects.

Run the standalone audit from the package directory on macOS. It uses 360 deterministic ID sequences at six sizes and prints nonzero counters. Each pair uses the same collection with and without the centered exclusion. The left image uses the full frame. Shading on the right marks the reserved rectangle.

```sh
mkdir -p .build
swiftc -O -whole-module-optimization Sources/CanopyKit/*.swift Audit.swift -o .build/audit
(cd .build && ./audit legacy > legacy.log && ./audit > regional.log)
```

The legacy run imports the old seed and the regional run derives terrain from each collection. Compare them separately because they exercise different geography. Check visibility, substitution, continuity and collision rates alongside the PNGs. A valid rejection is better than an object without a usable location.

## Composition review

The [Botanischer Garten Frankfurt guide](https://www.palmengarten.de/de/botanischer-garten.html) describes transitions from beech to mixed oak and hornbeam woodland and wet streamside forest. It also describes sedges, yellow flag iris and white water lilies in different parts of the pond. The [RHS border guide](https://www.rhs.org.uk/garden-design/how-to-plan-a-border) recommends considering mature dimensions and site conditions. These inform the following design decisions.

1. **Build layers.** Fully automatic plots contain one canopy tree, two understory specimens, two shrubs, two taller perennials and three low flowering clumps. The first plant establishes structure. A weighted draw favors the leading habitat, leaving other species possible. Explicit choices override this mix. The 15 species represent visual roles across regions. This is an illustration, not a horticultural compatibility or flowering calendar model.
2. **Reserve space before growth.** Reserve the future pond and deck only on stream banks in regional layouts. Dry districts prefer to leave a courtyard near the walk. Legacy layouts retain both trail widths and the original water corridor. Place specimens in insertion order. Each plant tries 288 seeded positions, scoring depth, distance from water, shade, mature crown overlap, grouping and clear views of the viewing deck. Candidate sizes use species-specific widths with clearance for sway. The solver protects the central deck and future stream, balances foliage on either side, and scores root separation, crown overlap and trunk alignment separately. The renderer draws from back to front. Growth changes preserve positions. Appending plants preserves previous roots even if the dominant habitat changes. Removing, reordering or resizing can recompose the scene.
3. **Vary the site without asking for parameters.** Each garden has a random seed. It controls the bend of the path, waterline, clouds, ridge line, planting drifts and individual specimen seeds. Each plot gets a distinct landscape. The first planting establishes the district habitat. Consecutive repeats rotate to the next habitat.
4. **Fit structures after planting.** Search both sides of the path at three scales. Reject collisions with the walking surface, water, mature stems and crowns, nearby structures or the visible frame. Check the approach as well as the building. Reuse the same plan for animated and static rendering.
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

Draw surface textures on their supporting surface. Clip path grit to the walk, water glints and lilies to the pond, and root grass to dry soil. Paint the hedge over the path and stream at the horizon. The pond bank hides the inflow and the end of a path until the viewing deck appears. Then the path ends at the viewing deck landing. Draw the viewing deck after all water details, including live ripples. Keep specimens sorted by ground depth so nearer plants can hide farther ones.

## Studio and verification

Open CanopyStudio.xcodeproj and run CanopyStudio on My Mac or an iPhone simulator. The studio imports the local package. The studio opens in **Nursery** with one sample magnolia and a separate six-plant garden. Use **New plant** to create a specimen. Switch between drafts with the specimen picker. Choose a growth form and species, then try **New variation** for a different seed at the same growth. Drag the slider or use 0%, 25%, 50%, 75% and 100% presets.

**Plant in garden** moves the selected specimen into the garden at its current growth and shows its plot. Other drafts stay in the nursery. In **Garden**, compare frames, inspect the latest specimen, adjust its growth, or add an automatic planting. **Examples** includes seven tiers for each habitat, a new planting and an empty bed. A new plot opens on plant 11. State is session-only.

Run `swift test` for model and layout tests. Run `bash render.sh` on macOS to recreate the 2× PNGs. The preview tool selects the first seed representing each habitat for the comparison. A standalone garden defaults to a random seed. The collection persists its landscape seed and layout version.

The layout uses approximate crown footprints. Some overlap is natural and crowded custom collections can hide details. Architecture and wildlife yield to planting footprints. GardenView follows local civil time with stylized dawn at 06:00 and dusk at 18:00. These times are independent of latitude and season. Wind, drifting clouds, ripples and fireflies use a 15 fps ceiling while active. Reduce Motion freezes these effects and keeps minute-scale lighting changes. Garden.draw uses a reproducible noon scene. Profile target devices before using many live canvases in a scrolling list. For migration, preserve the encoded species and form integer values and version saved data in the host.

## Garden guide

Use the scene that was solved for the displayed plot. Its guide contains the garden tier, habitat, localized description and one entry per planted specimen ordered from left to right. Multiple specimens of the same species keep their identities. Decorative companions, previews and historical awards do not add entries.

```swift
let guide = garden.scene(size: frameSize, plot: index, viewport: viewport).guide(locale: .current)
let notes = Species.crocus.notes
```

On iOS, pass the same selection binding to GardenPager (selection) and GardenGuideView (plot), with matching frame and viewport. Each guide entry supplies the localized common name and description, Latin name, form, mature height range, relative location, original Plant and photograph. Species.notes supplies the English description and photo metadata directly. CanopyKit ships English and Spanish strings and the original photographs as SwiftPM resources. The standalone swiftc layout audit does not deploy resources.

Photographs and botanical references come from the [NC State Extension Plant Toolbox](https://plants.ces.ncsu.edu/). For each original JPEG, SpeciesNotes.swift records the source page, original caption, photographer and license. Preserve these credits when displaying the photos elsewhere. The guide links to the source and license and offers a full-frame view of each image. Photos represent the species and may show a cultivar or season different from the drawing. The photos retain their individual licenses.
