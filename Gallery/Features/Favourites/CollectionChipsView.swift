import UIKit

/// The row of collections above the favourites grid: "All", one chip per collection, and "+".
///
/// A tap on a chip chooses it. A long press on a collection's chip offers to rename or delete it.
/// The row scrolls sideways when the chips do not fit.
final class CollectionChipsView: UICollectionReusableView {
    private enum Layout {
        static let edge: CGFloat = 16
        static let aboveAndBelow: CGFloat = 8
        static let betweenChips: CGFloat = 8
        /// A long name is cut off here, so one chip cannot push the others off the screen.
        static let widestChip: CGFloat = 220
    }

    /// Called with the id of the chosen collection, or `nil` for "All".
    var onSelect: ((PhotoCollection.ID?) -> Void)?
    var onAdd: (() -> Void)?
    var onRename: ((PhotoCollection) -> Void)?
    var onDelete: ((PhotoCollection) -> Void)?

    /// The chips, in the order they are shown: "All", the collections, "+".
    private(set) var chips: [UIButton] = []

    private let scrollView = UIScrollView()
    private let stack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)

        scrollView.showsHorizontalScrollIndicator = false
        scrollView.alwaysBounceHorizontal = true
        // A tap on the status bar is for the grid to answer.
        scrollView.scrollsToTop = false
        stack.axis = .horizontal
        stack.spacing = Layout.betweenChips
        stack.alignment = .center

        addSubview(scrollView)
        scrollView.addSubview(stack)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        stack.translatesAutoresizingMaskIntoConstraints = false

        let content = scrollView.contentLayoutGuide
        // Below required: the grid first lays the row out at a guessed height, then asks for the real one.
        let bottom = scrollView.bottomAnchor.constraint(equalTo: bottomAnchor)
        bottom.priority = .init(999)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            bottom,
            // As tall as its chips: the row scrolls sideways only.
            scrollView.frameLayoutGuide.heightAnchor.constraint(equalTo: content.heightAnchor),

            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: Layout.aboveAndBelow),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -Layout.aboveAndBelow),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: Layout.edge),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -Layout.edge)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable: this view is built in code")
    }

    func show(_ bar: FavouriteCollectionsBar) {
        chips.forEach { $0.removeFromSuperview() }

        let all = makeChip(title: String(localized: "All"), isSelected: bar.selected == nil)
        all.addAction(UIAction { [weak self] _ in self?.onSelect?(nil) }, for: .primaryActionTriggered)

        let collections = bar.collections.map { collection in
            let chip = makeChip(title: collection.name, isSelected: collection.id == bar.selectedID)
            chip.addAction(
                UIAction { [weak self] _ in self?.onSelect?(collection.id) },
                for: .primaryActionTriggered
            )
            // With a tap already spoken for, the button shows its menu on a long press.
            chip.menu = makeMenu(for: collection)
            return chip
        }

        let add = makeChip(image: UIImage(systemName: "plus"), isSelected: false)
        add.accessibilityLabel = String(localized: "New Collection")
        add.addAction(UIAction { [weak self] _ in self?.onAdd?() }, for: .primaryActionTriggered)

        chips = [all] + collections + [add]
        chips.forEach(stack.addArrangedSubview)
    }

    private func makeMenu(for collection: PhotoCollection) -> UIMenu {
        UIMenu(children: [
            UIAction(title: String(localized: "Rename"), image: UIImage(systemName: "pencil")) { [weak self] _ in
                self?.onRename?(collection)
            },
            UIAction(
                title: String(localized: "Delete Collection"),
                image: UIImage(systemName: "trash"),
                attributes: .destructive
            ) { [weak self] _ in
                self?.onDelete?(collection)
            }
        ])
    }

    private func makeChip(title: String? = nil, image: UIImage? = nil, isSelected: Bool) -> UIButton {
        // The app's accent is monochrome: the chosen chip is the label colour, filled.
        var configuration: UIButton.Configuration = isSelected ? .filled() : .gray()
        configuration.title = title
        configuration.image = image
        configuration.cornerStyle = .capsule
        configuration.baseBackgroundColor = isSelected ? .label : nil
        configuration.baseForegroundColor = isSelected ? .systemBackground : .label
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 7, leading: 14, bottom: 7, trailing: 14)
        configuration.titleLineBreakMode = .byTruncatingTail
        configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(textStyle: .subheadline)
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.preferredFont(forTextStyle: .subheadline)
            return outgoing
        }

        let chip = UIButton(configuration: configuration)
        chip.widthAnchor.constraint(lessThanOrEqualToConstant: Layout.widestChip).isActive = true
        if isSelected {
            chip.accessibilityTraits.insert(.selected)
        }
        return chip
    }
}
