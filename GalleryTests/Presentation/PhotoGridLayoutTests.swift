@testable import Gallery
import Testing
import UIKit

@Suite("PhotoGridLayout")
struct PhotoGridLayoutTests {
    @Test("the grid has three columns on a phone and gains one for every 130 points beyond that", arguments: [
        (320.0, 3),   // smallest phone
        (402.0, 3),   // iPhone, portrait
        (519.0, 3),
        (520.0, 4),
        (750.0, 5),   // iPhone, landscape
        (820.0, 6),   // iPad, portrait
        (1366.0, 10)  // largest iPad, landscape
    ])
    func choosesColumnCount(width: Double, columns: Int) {
        #expect(PhotoGridLayout.columnCount(forWidth: CGFloat(width)) == columns)
    }

    @MainActor
    @Test("cells are squares laid out side by side, with the same thin gap between columns and rows")
    func laysOutSquareCellsInRows() throws {
        let collectionView = UICollectionView(
            frame: CGRect(x: 0, y: 0, width: 402, height: 800),
            collectionViewLayout: PhotoGridLayout.make(hasFooter: true)
        )
        let registration = UICollectionView.CellRegistration<UICollectionViewCell, Int> { _, _, _ in }
        let dataSource = UICollectionViewDiffableDataSource<Int, Int>(
            collectionView: collectionView
        ) { view, indexPath, item in
            view.dequeueConfiguredReusableCell(using: registration, for: indexPath, item: item)
        }
        // The layout ends each section with a footer, so the grid must be able to supply one.
        let footerRegistration = UICollectionView.SupplementaryRegistration<UICollectionReusableView>(
            elementKind: UICollectionView.elementKindSectionFooter
        ) { _, _, _ in }
        dataSource.supplementaryViewProvider = { view, _, indexPath in
            view.dequeueConfiguredReusableSupplementary(using: footerRegistration, for: indexPath)
        }
        var snapshot = NSDiffableDataSourceSnapshot<Int, Int>()
        snapshot.appendSections([0])
        snapshot.appendItems(Array(0..<6))
        dataSource.applySnapshotUsingReloadData(snapshot)
        collectionView.layoutIfNeeded()

        let frames = try (0..<4).map { item in
            try #require(collectionView.layoutAttributesForItem(at: IndexPath(item: item, section: 0))).frame
        }

        // 402 points, three columns, two 2-point gaps: each cell is about 132.67 points wide.
        for frame in frames {
            #expect(abs(frame.width - 132.67) < 0.5)
            #expect(frame.width == frame.height)
        }
        #expect(frames[0].minX == 0)
        #expect(abs(frames[2].maxX - 402) < 0.5)
        #expect(frames[0].minY == frames[1].minY && frames[1].minY == frames[2].minY)
        #expect(abs(frames[1].minX - frames[0].maxX - 2) < 0.5)
        #expect(abs(frames[3].minY - frames[0].maxY - 2) < 0.01)
        #expect(frames[3].minX == 0)
    }
}
