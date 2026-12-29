import SwiftUI
import Testing
@testable import Aite

struct HomeLayoutTests {
    @Test func sequenceBranchesMeetTileEdges() {
        let center = GoalRowLayout.tileSize / 2
        let indent = GoalRowLayout.followerIndent
        #expect(indent > center)
        for height in [CGFloat(70), 119] {
            let row = CGRect(x: 0, y: 0, width: indent, height: height)
            let head = SequenceConnector(follower: false, continues: true).path(in: row)
            #expect(head.boundingRect.minY == row.midY + center)
            #expect(head.currentPoint == CGPoint(x: center, y: height))
            for continues in [true, false] {
                let path = SequenceConnector(follower: true, continues: continues).path(in: row)
                #expect(path.currentPoint == CGPoint(x: indent, y: row.midY))
                #expect(path.boundingRect == CGRect(x: center, y: 0, width: indent - center,
                                                    height: continues ? height : row.midY))
            }
        }
    }

    @Test func usesSafeWidthAndKeepsArtworkFullBleed() {
        let phone = HomeLayout(size: CGSize(width: 734, height: 372),
                               insets: EdgeInsets(top: 0, leading: 59, bottom: 21, trailing: 59),
                               accessibility: false, division: nil)
        #expect(phone.columns)
        #expect(phone.garden == CGSize(width: 426, height: 393))
        let narrow = HomeLayout(size: CGSize(width: 540, height: 680),
                                insets: EdgeInsets(top: 24, leading: 0, bottom: 20, trailing: 0),
                                accessibility: false, division: nil)
        #expect(!narrow.columns)
        #expect(narrow.garden == CGSize(width: 540, height: 362))
    }

    @Test func resizingAndLargerText() {
        for width in [340, 599, 619, 620, 744, 820, 1366] {
            for large in [false, true] {
                let layout = HomeLayout(size: CGSize(width: width, height: 900), insets: .init(),
                                        accessibility: large, division: nil)
                #expect(layout.columns == (width >= (large ? 760 : 620)))
            }
        }
    }

    @Test func activeFoldOverridesWidth() {
        let size = CGSize(width: 800, height: 700)
        let horizontal = HomeLayout(size: size, insets: .init(), accessibility: false,
                                    division: CGRect(x: 0, y: 330, width: 800, height: 40))
        #expect(!horizontal.columns)
        #expect(horizontal.garden.height + horizontal.spacing == 370)
        let vertical = HomeLayout(size: size, insets: .init(), accessibility: false,
                                  division: CGRect(x: 378, y: 0, width: 44, height: 700))
        #expect(vertical.columns)
        #expect(vertical.garden.width + vertical.spacing == 422)
    }
}
