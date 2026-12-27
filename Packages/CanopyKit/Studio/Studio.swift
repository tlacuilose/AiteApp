import CanopyKit
import SwiftUI

@main struct CanopyStudio: App {
  var body: some Scene {
    WindowGroup {
      Studio()
        #if os(macOS)
          .frame(minWidth: 430, idealWidth: 640, minHeight: 680, idealHeight: 920)
        #endif
    }
  }
}

struct Studio: View {
  @State private var garden = examples()
  @State private var plot = 0
  @State private var framing = 0
  @State private var nursery = Nursery()
  @State private var editing = true
  @State private var focus = false
  private let forms = ["Low flowers", "Perennials", "Shrubs", "Small trees", "Canopy"]
  static func examples() -> Garden {
    var garden = Garden()
    for _ in 0..<6 { garden.plant() }
    return garden
  }
  static func example(_ habitat: Habitat, _ tier: GardenTier) -> Garden {
    var garden = Garden(seed: 42)
    for index in 0..<tier.rawValue {
      let remaining = tier.rawValue - garden.developmentPoints
      if remaining == 0 { break }
      let form = GrowthForm.allCases.last { $0.contribution <= min(remaining, index + 1) }!
      let species = Species.allCases.first { $0.form == form && $0.habitat == habitat }!
      garden.plant(Plant(id: UInt64(index + 1), species: species))
    }
    return garden
  }

  var body: some View {
    GeometryReader { geometry in
      let width = min(geometry.size.width, 800)
      let height = [geometry.size.height / 2, width * 0.44, width * 1.78, width][framing]
      ScrollView {
        VStack(alignment: .leading, spacing: 15) {
          HStack {
            Text("Canopy").font(.system(size: 30, weight: .medium, design: .serif))
            Spacer()
            Button {
              nursery.create()
              editing = true
            } label: {
              Label("New plant", systemImage: "plus")
            }
          }.padding(.horizontal)
          Picker("Workspace", selection: $editing) {
            Text("Nursery (\(nursery.plants.count))").tag(true)
            Text("Garden (\(garden.plants.count))").tag(false)
          }.pickerStyle(.segmented).padding(.horizontal)
          if editing {
            nurseryPanel(previewHeight: min(geometry.size.height * 0.35, width * 0.75))
          } else {
            Group {
              if focus, let last = garden.plants.last {
                PlantView(last).background(Color(red: 0.91, green: 0.94, blue: 0.83))
                  .frame(width: width, height: height)
              } else {
                Inspector(garden: $garden, plot: plot, size: CGSize(width: width, height: height))
              }
            }
            VStack(alignment: .leading, spacing: 12) {
              Picker("Frame", selection: $framing) {
                Text("Half height").tag(0)
                Text("Wide").tag(1)
                Text("Portrait").tag(2)
                Text("Square").tag(3)
              }.pickerStyle(.segmented)
              Text(
                "\(garden.district(in: plot).habitat.name)  ·  \(garden.plants.count) plants  ·  \(garden.tier.name) · \(garden.developmentPoints) points"
              ).font(.headline)
              if garden.plotCount > 1 {
                Stepper(
                  "Plot \(plot+1) of \(garden.plotCount)", value: $plot,
                  in: 0...(garden.plotCount - 1))
              }
              HStack {
                Button("Plant automatically") {
                  garden.plant()
                  plot = garden.plotCount - 1
                  focus = false
                }
                Spacer()
                Menu("Examples") {
                  Button("New planting") {
                    garden = Self.examples()
                    plot = 0
                    focus = false
                  }
                  ForEach(Habitat.allCases, id: \.self) { habitat in
                    Menu(habitat.name) {
                      ForEach(GardenTier.allCases, id: \.self) { tier in
                        Button(tier.name) {
                          garden = Self.example(habitat, tier)
                          plot = 0
                          focus = false
                        }
                      }
                    }
                  }
                  Button("Empty bed") {
                    garden = Garden()
                    plot = 0
                    focus = false
                  }
                }
              }
              if let last = garden.plants.last {
                Divider()
                Toggle("Inspect latest · " + last.species.name, isOn: $focus)
                Text(last.species.latin).italic()
                HStack {
                  Slider(
                    value: Binding(
                      get: { garden.plants.last?.growth ?? 0 },
                      set: { value in
                        guard var p = garden.plants.last else { return }
                        p.growth = value
                        garden.plant(p)
                        plot = garden.plotCount - 1
                      }), in: 0...1
                  ) { Text("Growth") }
                  Text(last.growth, format: .percent).monospacedDigit()
                }
                Button("Remove latest") {
                  garden.remove(id: last.id)
                  plot = garden.plotCount - 1
                  focus = false
                }
              }
            }.padding(.horizontal)
          }
        }.frame(width: width).padding(.vertical).frame(maxWidth: .infinity)
      }
    }.tint(Color(red: 0.13, green: 0.39, blue: 0.27)).preferredColorScheme(.light)
  }
}

extension Studio {
  @ViewBuilder func nurseryPanel(previewHeight: CGFloat) -> some View {
    if let p = nursery.current {
      VStack(alignment: .leading, spacing: 14) {
        if nursery.plants.count > 1 {
          Picker(
            "Specimen", selection: Binding(get: { nursery.selected }, set: { nursery.select($0) })
          ) {
            ForEach(Array(nursery.plants.enumerated()), id: \.element.id) { i, item in
              Text("\(i+1) · \(item.species.name)").tag(i)
            }
          }.pickerStyle(.menu)
        }
        PlantView(p)
          .frame(maxWidth: .infinity).frame(height: previewHeight)
          .background(
            LinearGradient(
              colors: [
                Color(red: 0.93, green: 0.96, blue: 0.87),
                Color(red: 0.83, green: 0.89, blue: 0.72),
              ], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 20))
        HStack {
          VStack(alignment: .leading) {
            Text(p.species.name).font(.title3.bold())
            Text(p.species.latin).italic().foregroundStyle(.secondary)
          }
          Spacer()
          Button("New variation") { nursery.vary() }
        }
        LabeledContent("Growth form") {
          Picker(
            "Growth form",
            selection: Binding(
              get: { p.species.form },
              set: { form in
                if let choice = Species.allCases.filter({ $0.form == form }).randomElement() {
                  nursery.change(to: choice)
                }
              })
          ) {
            ForEach(GrowthForm.allCases, id: \.self) { f in Text(forms[f.rawValue]).tag(f) }
          }.labelsHidden().pickerStyle(.menu)
        }
        LabeledContent("Species") {
          Picker("Species", selection: Binding(get: { p.species }, set: { nursery.change(to: $0) }))
          {
            ForEach(Species.allCases.filter { $0.form == p.species.form }, id: \.self) { s in
              Text(s.name).tag(s)
            }
          }.labelsHidden().pickerStyle(.menu)
        }
        Divider()
        HStack {
          Text("Growth").font(.headline)
          Spacer()
          Text(p.growth, format: .percent).monospacedDigit()
        }
        Slider(value: Binding(get: { p.growth }, set: { nursery.grow($0) }), in: 0...1, step: 0.01)
        { Text("Growth") }.labelsHidden()
        HStack {
          ForEach([0, 25, 50, 75, 100], id: \.self) { n in
            Button {
              nursery.grow(Double(n) / 100)
            } label: {
              Text("\(n)%").frame(maxWidth: .infinity)
            }.buttonStyle(.bordered).tint(
              Int((p.growth * 100).rounded()) == n ? Color.green : Color.secondary)
          }
        }
        Button {
          nursery.transplant(into: &garden)
          plot = garden.plotCount - 1
          focus = false
          editing = false
        } label: {
          Label("Plant in garden", systemImage: "leaf.fill").frame(maxWidth: .infinity)
        }.buttonStyle(.borderedProminent).controlSize(.large)
        Text("Plant at any stage. You can keep growing the latest specimen in the garden.").font(
          .footnote
        ).foregroundStyle(.secondary)
      }.padding(.horizontal)
    } else {
      ContentUnavailableView {
        Label("Empty nursery", systemImage: "leaf")
      } description: {
        Text("Create a plant to preview its growth before planting.")
      } actions: {
        Button("Create plant") { nursery.create() }.buttonStyle(.borderedProminent)
      }
    }
  }
}
