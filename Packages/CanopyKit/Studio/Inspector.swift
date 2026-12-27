import CanopyKit
import SwiftUI

private enum ViewportPreset: String, CaseIterable {
  case full = "Full"
  case centered = "Aite"
  case large = "Large text"
  var viewport: GardenViewport {
    switch self {
    case .full: .full
    case .centered: .centered
    case .large:
      GardenViewport(exclusions: [
        CGRect(x: 0.05, y: 0.25, width: 0.9, height: 0.5),
        CGRect(x: 0.79, y: 0.09, width: 0.19, height: 0.15),
      ])
    }
  }
}

struct Inspector: View {
  @Binding var garden: Garden
  let plot: Int
  let size: CGSize
  @State private var preset = ViewportPreset.full
  @State private var frozen = false
  @State private var seconds = 0.0
  @State private var night = false
  @State private var debug = false
  @State private var compare = false
  @State private var showOptions = false
  @State private var seedText = ""
  @State private var batch: String?
  @State private var run: Int = 0

  var body: some View {
    VStack(spacing: 10) {
      if compare {
        HStack(spacing: 4) {
          panel(.full, factor: 0.49)
          panel(preset == .full ? .centered : preset.viewport, factor: 0.49)
        }
      } else {
        panel(preset.viewport, factor: 1)
      }
      DisclosureGroup("Scene inspector", isExpanded: $showOptions) {
        VStack(alignment: .leading, spacing: 10) {
          Picker("Viewport", selection: $preset) {
            ForEach(ViewportPreset.allCases, id: \.self) { Text($0.rawValue) }
          }.pickerStyle(.segmented)
          Toggle("Compare with full frame", isOn: $compare)
          Toggle("Show placement bounds", isOn: $debug)
          Toggle("Inspect motion", isOn: $frozen)
          if frozen {
            Toggle("Night", isOn: $night)
            HStack {
              Slider(value: $seconds, in: 0...60, step: 0.05)
              Text("\(seconds, specifier: "%.2f") s").monospacedDigit()
            }
          }
          if debug {
            Text(
              "Pink marks exclusions, green marks plants, gold marks features and pale yellow marks fireflies."
            )
            .font(.caption)
          }
          HStack {
            TextField("Landscape seed", text: $seedText).textFieldStyle(.roundedBorder)
            Button("Apply") {
              if let seed = UInt64(seedText) { garden = garden.reseeded(seed) }
            }.disabled(UInt64(seedText) == nil)
            Button("Next") { garden = garden.reseeded(garden.seed &+ 1) }
          }
          if compare {
            Text("Left shows the full frame. Right uses the selected exclusions.").font(.caption)
          }
          decisions
        }.padding(.top, 8)
      }.padding(.horizontal)
    }
    .onAppear { seedText = String(garden.seed) }
    .onChange(of: garden.seed) { _, seed in seedText = String(seed) }
  }

  // Render at the original point size and scale for comparison. Reflowing at half
  // width would change the very geometry being compared.
  private func panel(_ viewport: GardenViewport, factor: CGFloat) -> some View {
    GardenView(garden, plot: plot, viewport: viewport, diagnostics: debug)
      .frozen(at: frozen ? GardenMoment(seconds: seconds, hour: night ? 20 : 12) : nil)
      .frame(width: size.width, height: size.height)
      .scaleEffect(factor)
      .frame(width: size.width * factor, height: size.height * factor)
  }

  private struct Sample: Equatable {
    let garden: Garden
    let plot: Int
    let size: CGSize
    let viewport: GardenViewport
    let run: Int
  }

  private var decisions: some View {
    let viewport: GardenViewport = compare && preset == .full ? .centered : preset.viewport
    let scene = garden.scene(size: size, plot: plot, viewport: viewport)
    let sample = Sample(garden: garden, plot: plot, size: size, viewport: viewport, run: run)
    return VStack(alignment: .leading, spacing: 6) {
      ForEach(scene.decisions, id: \.feature) { result in
        let reasons = PlacementRejection.allCases.compactMap { reason in
          result.rejected[reason].map { "\(reason.rawValue) \($0)" }
        }
        Text("\(result.feature.rawValue) · \(result.placed ? "placed" : "omitted")")
          .font(.caption.bold())
        if !reasons.isEmpty { Text(reasons.joined(separator: " · ")).font(.caption2) }
      }
      Button("Check 24 consecutive seeds") { run += 1 }
      if let batch { Text(batch).font(.caption.monospacedDigit()) }
    }
    .task(id: sample) {
      batch = nil
      guard run > 0 else { return }
      let result = await Self.coverage(sample)
      if !Task.isCancelled { batch = result }
    }
  }

  nonisolated private static func coverage(_ sample: Sample) async -> String {
    var counts: [GardenFeature: Int] = [:]
    for i in 0..<24 {
      if Task.isCancelled { return "" }
      let garden = sample.garden.reseeded(sample.garden.seed &+ UInt64(i))
      let plan = garden.scene(size: sample.size, plot: sample.plot, viewport: sample.viewport)
      for decision in plan.decisions {
        counts[decision.feature, default: 0] += decision.placed ? 1 : 0
      }
    }
    if counts.isEmpty { return "No optional features at this stage." }
    return GardenFeature.allCases.compactMap { kind in
      counts[kind].map { "\(kind.rawValue) \($0)/24" }
    }.joined(separator: " · ")
  }
}
