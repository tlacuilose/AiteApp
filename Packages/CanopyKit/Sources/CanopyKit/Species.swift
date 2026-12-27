import Foundation

/// The persisted ID never encodes taxonomy or presentation.
public enum Species: Int, CaseIterable, Codable, Sendable {
  case crocus = 0
  case snowdrop = 1
  case marigold = 2
  case coneflower = 3
  case heart = 4
  case iris = 5
  case butterfly = 6
  case hydrangea = 7
  case osier = 8
  case redbud = 9
  case dogwood = 10
  case willow = 11
  case oak = 12
  case magnolia = 13
  case alder = 14

  struct Profile {
    let name, latin: String
    let form: GrowthForm
    let habitat: Habitat
    let planting: Planting
    let matureMetres: ClosedRange<Double>
    let drawingHeight, spread: Double
  }

  var profile: Profile {
    switch self {
    case .crocus:
      return Profile(
        name: "Woodland crocus", latin: "Crocus tommasinianus", form: .groundcover,
        habitat: .meadow, planting: Planting(.path, 0.82, 5), matureMetres: 0.10...0.15,
        drawingHeight: 410, spread: 290)
    case .snowdrop:
      return Profile(
        name: "Snowdrop", latin: "Galanthus nivalis", form: .groundcover, habitat: .woodland,
        planting: Planting(.shade, 0.70, 5), matureMetres: 0.12...0.24, drawingHeight: 360,
        spread: 290)
    case .marigold:
      return Profile(
        name: "Marsh marigold", latin: "Caltha palustris", form: .groundcover, habitat: .bank,
        planting: Planting(.water, 0.37, 3), matureMetres: 0.30...0.55, drawingHeight: 390,
        spread: 290)
    case .coneflower:
      return Profile(
        name: "Purple coneflower", latin: "Echinacea purpurea", form: .perennial, habitat: .meadow,
        planting: Planting(.path, 0.69, 3), matureMetres: 0.9...1.2, drawingHeight: 360, spread: 290
      )
    case .heart:
      return Profile(
        name: "Bleeding heart", latin: "Lamprocapnos spectabilis", form: .perennial,
        habitat: .woodland, planting: Planting(.shade, 0.60, 3), matureMetres: 0.6...0.9,
        drawingHeight: 360, spread: 395)
    case .iris:
      return Profile(
        name: "Yellow flag iris", latin: "Iris pseudacorus", form: .perennial, habitat: .bank,
        planting: Planting(.water, 0.32, 3), matureMetres: 0.7...1.0, drawingHeight: 410,
        spread: 335)
    case .butterfly:
      return Profile(
        name: "Butterfly bush", latin: "Buddleja davidii", form: .shrub, habitat: .meadow,
        planting: Planting(.open, 0.55, 3), matureMetres: 1.9...3.5, drawingHeight: 390, spread: 290
      )
    case .hydrangea:
      return Profile(
        name: "Oakleaf hydrangea", latin: "Hydrangea quercifolia", form: .shrub, habitat: .woodland,
        planting: Planting(.shade, 0.52, 5), matureMetres: 1.3...2.4, drawingHeight: 390,
        spread: 290)
    case .osier:
      return Profile(
        name: "Red-osier dogwood", latin: "Cornus sericea", form: .shrub, habitat: .bank,
        planting: Planting(.water, 0.33, 5), matureMetres: 1.6...2.7, drawingHeight: 390,
        spread: 290)
    case .redbud:
      return Profile(
        name: "Eastern redbud", latin: "Cercis canadensis", form: .understory, habitat: .meadow,
        planting: Planting(.open, 0.38), matureMetres: 6.1...9.1, drawingHeight: 390, spread: 335)
    case .dogwood:
      return Profile(
        name: "Flowering dogwood", latin: "Cornus florida", form: .understory, habitat: .woodland,
        planting: Planting(.shade, 0.34), matureMetres: 4.6...7.6, drawingHeight: 370, spread: 335)
    case .willow:
      return Profile(
        name: "Goat willow", latin: "Salix caprea", form: .understory, habitat: .bank,
        planting: Planting(.water, 0.28), matureMetres: 7...10, drawingHeight: 340, spread: 315)
    case .oak:
      return Profile(
        name: "White oak", latin: "Quercus alba", form: .canopy, habitat: .meadow,
        planting: Planting(.lawn, 0.26), matureMetres: 21...29, drawingHeight: 625, spread: 350)
    case .magnolia:
      return Profile(
        name: "Southern magnolia", latin: "Magnolia grandiflora", form: .canopy, habitat: .woodland,
        planting: Planting(.lawn, 0.30), matureMetres: 18.5...24, drawingHeight: 640, spread: 335)
    case .alder:
      return Profile(
        name: "Black alder", latin: "Alnus glutinosa", form: .canopy, habitat: .bank,
        planting: Planting(.water, 0.19), matureMetres: 15.5...18.2, drawingHeight: 660, spread: 315
      )
    }
  }
  public var name: String { profile.name }
  public var latin: String { profile.latin }
  public var form: GrowthForm { profile.form }
  public var habitat: Habitat { profile.habitat }
  var planting: Planting { profile.planting }
  var matureMetres: ClosedRange<Double> { profile.matureMetres }
  var drawingHeight: Double { profile.drawingHeight }

  func variant(for form: GrowthForm, id: UInt64) -> Species {
    guard self.form != form else { return self }
    let choices = Species.allCases.filter { $0.form == form && $0.habitat == habitat }
    guard !choices.isEmpty else { return self }
    return choices[Int(id % UInt64(choices.count))]
  }
}

extension GrowthForm {
  var traits: (size: Double, contribution: Int, quota: Int) {
    switch self {
    case .groundcover: (0.32, 1, 3)
    case .perennial: (0.46, 2, 2)
    case .shrub: (0.61, 4, 2)
    case .understory: (0.78, 7, 2)
    case .canopy: (1, 12, 1)
    }
  }
}
