# Reading growth in a goal row

The 15 links below point to NC State Extension's Plant Toolbox. The identifying
traits come from those species profiles. The timing and proportions are design
choices. We compress years of growth and sometimes different seasons into one
sequence. A young leafy tree can become an early spring flowering tree. The art
doesn't predict when a real plant flowers, sets fruit or goes dormant.

## Visual mapping

- 0–20% shows a shoot, first leaves or sapling. A visible plant at zero identifies the goal.
- 20–55% extends stems, adds canes and opens forks. The branching tree keeps its seeded skeleton.
- 55–80% builds buds on herbs and shrubs and fills out tree crowns.
- Above 80% buds gain color and tree tips develop. Early bloomers lose foliage to expose their branches.
- Exactly 100% opens flowers or shows mature catkins or fruit. A full plant can represent a Ready goal. Garden membership still comes from the host.

Fitting every silhouette to the same frame made tiny seedlings look full size.
Uniformly scaling a mature specimen would leave flowers visible at zero.
Instead, the renderer measures the live silhouette without its shadow, fits it
to 34–76% of its frame, then allows 90% at maturity. The host's 48 pt slot and
60–100% duration scaling remain. Compare growth **within** a species. A mature
crocus can still be smaller than a developing oak. Stable random streams let
later stems keep their positions when an earlier stem flowers.

## Field notes and revisions

Read each row from left to right. The last column records what was hard to see,
the revision and the remaining limit at row size. Names link to botanical sources.

| Row and species | Early growth | Developing and near target | At target | Review notes |
|---|---|---|---|---|
| 1 [Crocus tommasinianus][1] | Narrow basal blades | Upright tapered lilac buds | Wide lilac cups with orange centers | Broadened overlapping petals to separate cups from dots. Centers are tiny. |
| 2 [Galanthus nivalis][2] | Slim basal leaves | Hooked stems and hanging buds | Three spreading white outer segments | White vanished on white. Green edges define the bells. Inner markings remain subtle. |
| 3 [Caltha palustris][3] | Rounded basal leaves | Round gold buds on tall stems | Five bright yellow sepals | Replaced grass silhouette and enlarged gold disks. Leaf notches are abstracted. |
| 4 [Echinacea purpurea][4] | Long broad basal leaves | Raised compact heads | Orange cones and drooping pink rays | Enlarged the cone above the rays. Individual florets are omitted. |
| 5 [Lamprocapnos spectabilis][5] | Divided leaves | Arching sprays with pink drops | Paired heart lobes with pale tips | Shortened outer reach and deepened hanging hearts. Adjacent hearts can join visually. |
| 6 [Iris pseudacorus][6] | Tall sword fan | Narrow pointed buds | Yellow standards and falling segments | Widened falls to break up the yellow spikes. Markings need magnification. |
| 7 [Buddleja davidii][7] | Narrow paired leaves | Arching canes and slim purple tips | Tapered violet panicles | Increased cluster width over the buds. Dense tips can coalesce. |
| 8 [Hydrangea quercifolia][8] | Broad lobed foliage | Upright shoots with green tips | Cream pyramidal panicles | Added shaded backing for pale blooms. Lobes simplify to fans. |
| 9 [Cornus sericea][9] | Red canes | Opposite leaves and pale clusters | White drupes above red twigs | Initially reversed 99 and 100. Grouped and outlined larger fruit. Red cane contrast varies with background. |
| 10 [Cercis canadensis][10] | Small leafy crown | Forking wood with pink buds | Rose clusters on exposed wood | Thinned leaf masses and grouped flowers at joints. Some foliage remains as a stylization. |
| 11 [Cornus florida][11] | Low spreading forks | Flat green tiers and small buds | Four white bracts per head | Enlarged bracts above foliage. The actual central flowers read as one dot. |
| 12 [Salix caprea][12] | Small rounded crown | Exposed twigs and compact buds | Tall pale catkins | Dark rims separate tufts from a light surface. Early spring leaf loss is approximate. |
| 13 [Quercus alba][13] | Thick leader | Broad spreading crown | Capped amber acorns | Previously green at both endpoints. Enlarged fruit and cap. Lobed leaves resolve as masses. |
| 14 [Magnolia grandiflora][14] | Upright evergreen | Dense dark crown and pale buds | Large ivory blooms | Enlarged broad flowers against dark leaves. Gloss is suggested by highlights. |
| 15 [Alnus glutinosa][15] | Narrow leader | Exposed forks then upright crown | Hanging gold catkins with woody cones | First revision hid young forks. Reduced foliage around 45%. Cones are less prominent than catkins. |

## Simulator comparison protocol

Use the same Plant ID for each row and vary growth across 0, 20, 45, 70, 99
and 100%. Render PlantIcon at 48 × 48 pt with the exact collection scale,
shuffle each row separately and hide all progress labels and fills. Record
column order, rough percentages and the completed column before revealing the
key. Repeat for other IDs. GrowthTests checks the rendered extent at 2×,
determinism and the boundary immediately below 1 for IDs 17, 63 and 241.

On iOS 18.3 the original seed 17 had nearly identical endpoints throughout.
The first SE pass (63) ordered 14/15 rows correctly, missing red-osier fruit.
After the fruit and contrast pass, the 16 Plus (241) ordered 14/15 correctly,
swapping alder at 20 and 45%. After exposing its forks, fresh shuffles on the
SE (17, dark) and Plus (241, light) gave 15/15 correct orders each, including
the last pair in every row. Seed 63 was also inspected in light mode.

These are developer visual checks with prior knowledge of the stages and
repeated seeds. They assess relative order, not whether someone seeing an
isolated icon will estimate a percentage accurately. Exact progress remains
available in the row accessibility value. Independent review and human
calibration remain open for every species.

[1]: https://plants.ces.ncsu.edu/plants/crocus-tommasinianus/
[2]: https://plants.ces.ncsu.edu/plants/galanthus-nivalis/
[3]: https://plants.ces.ncsu.edu/plants/caltha-palustris/
[4]: https://plants.ces.ncsu.edu/plants/echinacea-purpurea/
[5]: https://plants.ces.ncsu.edu/plants/lamprocapnos-spectabilis/
[6]: https://plants.ces.ncsu.edu/plants/iris-pseudacorus/
[7]: https://plants.ces.ncsu.edu/plants/buddleja-davidii/
[8]: https://plants.ces.ncsu.edu/plants/hydrangea-quercifolia/
[9]: https://plants.ces.ncsu.edu/plants/cornus-sericea/
[10]: https://plants.ces.ncsu.edu/plants/cercis-canadensis/
[11]: https://plants.ces.ncsu.edu/plants/cornus-florida/
[12]: https://plants.ces.ncsu.edu/plants/salix-caprea/
[13]: https://plants.ces.ncsu.edu/plants/quercus-alba/
[14]: https://plants.ces.ncsu.edu/plants/magnolia-grandiflora/
[15]: https://plants.ces.ncsu.edu/plants/alnus-glutinosa/
