import Foundation

public struct SpeciesPhotograph: Sendable {
  let file: String
  public let title, author, license: String
  public let licenseURL: URL
  public var source: URL { URL(string: "https://plants.ces.ncsu.edu/plants/\(file)/")! }
  public var url: URL? { guideBundle.url(forResource: file, withExtension: "jpg") }
}

public struct SpeciesNotes: Sendable {
  public let description: String
  public let photograph: SpeciesPhotograph
}

extension Species {
  public var notes: SpeciesNotes {
    switch self {
    case .crocus:
      return SpeciesNotes(
        description:
          "One of the first flowers of the year, this little crocus opens its lilac cups in the sun. Over time it can spread through a lawn in drifts.",
        photograph: SpeciesPhotograph(
          file: "crocus-tommasinianus", title: "Flower (Wake County, NC)-Late Winter",
          author: "Cathy Dewitt", license: "CC BY 4.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/4.0/")!))
    case .snowdrop:
      return SpeciesNotes(
        description:
          "A white bell hangs from each slender stem. Look for a green mark on the shorter petals inside the bell.",
        photograph: SpeciesPhotograph(
          file: "galanthus-nivalis", title: "Flower", author: "André Karwath", license: "CC0",
          licenseURL: URL(string: "https://creativecommons.org/publicdomain/zero/1.0/")!))
    case .marigold:
      return SpeciesNotes(
        description:
          "This relative of the buttercup grows along wet banks. Its glossy yellow flowers rise above rounded, heart-shaped leaves.",
        photograph: SpeciesPhotograph(
          file: "caltha-palustris", title: "Caltha palustris Whole plant", author: "Michael Gäbler",
          license: "CC BY 3.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/3.0/")!))
    case .coneflower:
      return SpeciesNotes(
        description:
          "The prickly orange cone at the center is a cluster of tiny flowers. Purple rays curve down around it, leaving the cone easy for bees to reach.",
        photograph: SpeciesPhotograph(
          file: "echinacea-purpurea", title: "Flowers (Wake County, NC)", author: "Cathy Dewitt",
          license: "CC BY 4.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/4.0/")!))
    case .heart:
      return SpeciesNotes(
        description:
          "Rows of pink hearts dangle from arching stems in spring. In summer heat this woodland perennial may disappear underground until the next spring.",
        photograph: SpeciesPhotograph(
          file: "lamprocapnos-spectabilis", title: "Flower and leaves", author: "OliBac",
          license: "CC BY 2.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!))
    case .iris:
      return SpeciesNotes(
        description:
          "Fans of sword-shaped leaves mark the water’s edge. The bright yellow flowers have three large outer segments that fold down.",
        photograph: SpeciesPhotograph(
          file: "iris-pseudacorus", title: "Leaf and flower closeup", author: "DEZALB",
          license: "CC0 1.0",
          licenseURL: URL(string: "https://creativecommons.org/publicdomain/zero/1.0/")!))
    case .butterfly:
      return SpeciesNotes(
        description:
          "Long clusters of fragrant flowers weigh down the tips of arching branches. Each tiny bloom has a bright orange eye that draws pollinators.",
        photograph: SpeciesPhotograph(
          file: "buddleja-davidii", title: "Flower panicle detail", author: "Jim, the Photographer",
          license: "CC BY 2.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!))
    case .hydrangea:
      return SpeciesNotes(
        description:
          "This woodland shrub takes its name from its deeply lobed leaves. The white flower clusters often turn pink as they age.",
        photograph: SpeciesPhotograph(
          file: "hydrangea-quercifolia", title: "Bloom detail", author: "Debbie Roos",
          license: "CC BY 2.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!))
    case .osier:
      return SpeciesNotes(
        description:
          "This shrub spreads into thickets on moist ground. Its young stems turn vivid red and stand out once the leaves fall.",
        photograph: SpeciesPhotograph(
          file: "cornus-sericea", title: "Cornus sericea red stem", author: "Peter Stevens",
          license: "CC BY 2.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!))
    case .redbud:
      return SpeciesNotes(
        description:
          "Small pink flowers open on bare branches before the leaves appear. Some even grow directly from the trunk.",
        photograph: SpeciesPhotograph(
          file: "cercis-canadensis", title: "Cercis canadensis tree form with pink blooms",
          author: "Dcrjsr", license: "CC BY 3.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/3.0/")!))
    case .dogwood:
      return SpeciesNotes(
        description:
          "Four large leaflike bracts surround a cluster of tiny flowers. Their pale color makes this small tree easy to spot beneath taller trees.",
        photograph: SpeciesPhotograph(
          file: "cornus-florida", title: "Flowers (Warren County, NC)", author: "Cathy Dewitt",
          license: "CC BY 4.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/4.0/")!))
    case .willow:
      return SpeciesNotes(
        description:
          "The soft silver tufts on the branches are clusters of flowers called catkins. They open early, before the leaves unfurl.",
        photograph: SpeciesPhotograph(
          file: "salix-caprea", title: "Fuzzy buds", author: "Phil Sellens", license: "CC BY 2.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!))
    case .oak:
      return SpeciesNotes(
        description:
          "This slow-growing oak can spread a broad crown in open ground. Its leaves have rounded lobes, and its acorns feed woodland animals.",
        photograph: SpeciesPhotograph(
          file: "quercus-alba", title: "Leaves", author: "Wendy Cutler", license: "CC BY 2.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!))
    case .magnolia:
      return SpeciesNotes(
        description:
          "This evergreen has thick, glossy leaves. Its large white flowers release a sweet scent, and the fruits open to reveal red seeds.",
        photograph: SpeciesPhotograph(
          file: "magnolia-grandiflora", title: "Flower and Leaves (Wake County, NC)-Summer",
          author: "Cathy Dewitt", license: "CC BY 4.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/4.0/")!))
    case .alder:
      return SpeciesNotes(
        description:
          "Often found along streams, this tree carries both dangling catkins and small woody fruits that resemble cones. The fruits can stay on the branches through winter.",
        photograph: SpeciesPhotograph(
          file: "alnus-glutinosa", title: "Winter form", author: "fdecomite", license: "CC BY 2.0",
          licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!))
    }
  }
}
