# CanopyKit release notes

Changes since the last package release are grouped by impact. Dates use YYYY-MM-DD.

## Unreleased

## 0.2.0 — 2026-12-26

### Added

- Seven garden tiers and three district types. Each specimen earns points once, and removing it preserves the garden’s development history.
- A shared scene plan for live views, static drawing and inspection. Hosts can reserve areas for text and controls. The planner checks footprints, approaches and motion bounds before placing structures and wildlife.
- An English and Spanish garden guide with a scene description and one entry per planted specimen. All 15 species include an offline photograph, attribution, scientific name, identifying traits and mature height range.
- Seeded wind, bird flight, flower visits, hovering dragonflies, moving water, fish and fireflies. Hidden pages pause. Reduce Motion provides a still pose and Low Power Mode reduces the animation rate.
- Studio tools for comparing viewports, inspecting placement decisions and sampling motion by time of day. A standalone audit exercises multiple seeds and screen sizes.

### Changed

- Growth form follows the full target duration. Targets under 4 days use ground cover. Perennials, shrubs, understory trees and canopy trees start at 4, 14, 60 and 180 days respectively. Aite supplies duration and completion data, and CanopyKit chooses the plants and renders the icons.
- Each plot retains its founding habitat. Shared depth ordering and surface geometry keep plants, paths and structures connected. Decorations can move, shrink or disappear when space is limited.

### Breaking changes and migration

- Replace `Habitat.stages` with `garden.district(in: plot)` and read its points, tier and eligible features. Use `garden.scene(size:plot:viewport:)` for the actual composition. Garden-level habitat and features refer to plot zero.
- Update exhaustive switches over `GardenFeature`. The former `.footbridge` case is gone. A stream bank may include a `.viewingDeck`. Check the scene’s `deckBounds` for visibility.
- Keep existing plant IDs and saved data. Older Codable gardens retain their seed. GardenCollection snapshots 1 and 2 migrate to schema 3 using legacy geometry. Persist the returned snapshot only when non-nil. New gardens persist their own landscape seed and layout version.
- Include the SwiftPM resource bundle for photographs and translations. The guide links to each original source and license. Photograph licenses remain separate from the code.

## 0.1.0 — 2026-12-16

Originally tagged locally as `canopykit/v0.1` at `a4b98af`. The three-part version above normalizes the historical label.

- Introduced the Swift package, procedural planting and drawing, saved gardens and the standalone Canopy Studio nursery.
