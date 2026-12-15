import UIKit

/// The photo grid: square cells with thin gaps, in as many columns as fit. The look of the Photos app.
/// Shared by every screen that shows photos as a grid.
enum PhotoGridLayout {
    static let spacing: CGFloat = 2
    /// A column is added for every this many points of width.
    static let minimumCellWidth: CGFloat = 130
    static let minimumColumnCount = 3

    /// Decided from the width the grid really has, never from device type or orientation,
    /// so it stays right in split view, on a resized window and on screens that do not exist yet.
    static func columnCount(forWidth width: CGFloat) -> Int {
        max(minimumColumnCount, Int(width / minimumCellWidth))
    }

    /// - Parameters:
    ///   - hasHeader: Whether the grid starts with a header, such as a row of filters.
    ///   - hasFooter: Whether the grid ends in a footer, for a list that loads page by page.
    ///
    /// A grid that declares a header or a footer must also supply one.
    @MainActor
    static func make(hasHeader: Bool = false, hasFooter: Bool) -> UICollectionViewCompositionalLayout {
        UICollectionViewCompositionalLayout { _, environment in
            let width = environment.container.effectiveContentSize.width
            let columns = columnCount(forWidth: width)
            // Rounded down to a whole pixel, so the last cell of a row can never be pushed out by a rounding error.
            let scale = max(1, environment.traitCollection.displayScale)
            let exactCellWidth = (width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
            let cellWidth = max(1, (exactCellWidth * scale).rounded(.down) / scale)

            let fullWidth = NSCollectionLayoutDimension.fractionalWidth(1)
            let cellSize = NSCollectionLayoutDimension.absolute(cellWidth)
            let item = NSCollectionLayoutItem(
                layoutSize: NSCollectionLayoutSize(widthDimension: cellSize, heightDimension: cellSize)
            )
            let row = NSCollectionLayoutGroup.horizontal(
                layoutSize: NSCollectionLayoutSize(widthDimension: fullWidth, heightDimension: cellSize),
                repeatingSubitem: item,
                count: columns
            )
            // Flexible, so the fraction of a point lost to rounding is shared between the gaps.
            row.interItemSpacing = .flexible(spacing)

            let section = NSCollectionLayoutSection(group: row)
            section.interGroupSpacing = spacing
            // Both as tall as their content asks; the numbers are only a first guess.
            if hasHeader {
                section.boundarySupplementaryItems.append(
                    NSCollectionLayoutBoundarySupplementaryItem(
                        layoutSize: NSCollectionLayoutSize(widthDimension: fullWidth, heightDimension: .estimated(50)),
                        elementKind: UICollectionView.elementKindSectionHeader,
                        alignment: .top
                    )
                )
            }
            if hasFooter {
                section.boundarySupplementaryItems.append(
                    NSCollectionLayoutBoundarySupplementaryItem(
                        layoutSize: NSCollectionLayoutSize(widthDimension: fullWidth, heightDimension: .estimated(64)),
                        elementKind: UICollectionView.elementKindSectionFooter,
                        alignment: .bottom
                    )
                )
            }
            return section
        }
    }
}
