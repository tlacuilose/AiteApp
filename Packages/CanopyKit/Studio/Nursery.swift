import CanopyKit

struct Nursery {
  private(set) var plants = [Plant(species: .magnolia, growth: 0.65)]
  private(set) var selected = 0
  var current: Plant? { plants.indices.contains(selected) ? plants[selected] : nil }

  mutating func select(_ index: Int) {
    guard plants.indices.contains(index) else { return }
    selected = index
  }
  mutating func create() {
    plants.append(Plant(species: Species.allCases.randomElement()!, growth: 0.25))
    selected = plants.count - 1
  }
  mutating func change(to species: Species) {
    guard let p = current else { return }
    plants[selected] = Plant(id: p.id, species: species, growth: p.growth)
  }
  mutating func vary() {
    guard let p = current else { return }
    plants[selected] = Plant(species: p.species, growth: p.growth)
  }
  mutating func grow(_ value: Double) {
    guard current != nil else { return }
    plants[selected].growth = value
  }
  mutating func transplant(into garden: inout Garden) {
    guard let p = current else { return }
    garden.plant(p)
    plants.remove(at: selected)
    selected = max(0, min(selected, plants.count - 1))
  }
}
