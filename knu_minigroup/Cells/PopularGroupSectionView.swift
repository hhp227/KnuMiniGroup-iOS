//
//  PopularGroupSectionView.swift
//  knu_minigroup
//
//  가입한 그룹이 없을 때 메인 헤더의 배너 아래에 붙는 인기 모임 섹션 — 코드 기반 UI
//  카드 페이저(GroupCardPagerView)는 "이런 모임은 어때요?" 섹션도 함께 쓴다
//  Android group_grid_header(섹션 타이틀) + group_grid_view_pager(카드 페이저) + group_pager_item(카드) 대응
//

import UIKit

class PopularGroupSectionView: UIView {
    // Android group_grid_header 높이 35 + view_pager paddingTop 10 + ViewPager 높이 200
    static let titleHeight: CGFloat = 35

    static let pagerTopSpacing: CGFloat = 10

    static var height: CGFloat {
        return titleHeight + pagerTopSpacing + GroupCardPagerView.height
    }

    var items = [GroupItem]() {
        didSet {
            pagerView.items = items
        }
    }

    var onSelect: ((Int) -> Void)?

    private let titleLabel = UILabel()

    private let pagerView = GroupCardPagerView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    // Android group_grid_header: 높이 35, bold 16, colorPrimary, marginStart 15
    private func setupViews() {
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "인기 모임"
        titleLabel.font = .boldSystemFont(ofSize: 16)
        titleLabel.textColor = .colorPrimary
        pagerView.translatesAutoresizingMaskIntoConstraints = false
        pagerView.onSelect = { [weak self] index in
            self?.onSelect?(index)
        }
        addSubview(titleLabel)
        addSubview(pagerView)
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: topAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 15),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -15),
            titleLabel.heightAnchor.constraint(equalToConstant: Self.titleHeight),
            pagerView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: Self.pagerTopSpacing),
            pagerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            pagerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            pagerView.heightAnchor.constraint(equalToConstant: GroupCardPagerView.height)
        ])
    }
}

// 좌우로 한 장씩 넘기는 모임 카드
class GroupCardPagerView: UIView {
    static let height: CGFloat = 200

    // 화면 폭에서 카드가 차지하는 비율 — Android ViewPager의 좌우 padding 120px을 폭 720px 기기에서 본 비율(480/720)
    private static let cardWidthRatio: CGFloat = 2 / 3

    // Android ViewPager의 pageMargin 30px에 대응하는 값 (px → pt)
    private static let spacing: CGFloat = 10

    // 첫 카드의 왼쪽과 마지막 카드의 오른쪽 여백 — 가입중인 그룹/새로운 소식 섹션의 좌우 여백(14)과 줄을 맞춘다
    private static let edgeInset: CGFloat = 14

    // 가운데 카드의 왼쪽 여백 (120px - 75px)
    private static let middleInset: CGFloat = 15

    // Android group_pager_item CardView의 상하 margin 10 — 카드는 페이저보다 20 낮다
    private static let cardVerticalMargin: CGFloat = 10

    var items = [GroupItem]() {
        didSet {
            collectionView.reloadData()
            // 화면에 돌아올 때마다 목록을 다시 읽으므로, 모임이 그대로면 보던 카드에 머문다
            if items.map({ $0.id }) != oldValue.map({ $0.id }) {
                collectionView.setContentOffset(.zero, animated: false)
            }
        }
    }

    // 지정하면 카드를 눌러 선택할 수 있다
    var onSelect: ((Int) -> Void)?

    private lazy var collectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()

        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = GroupCardPagerView.spacing
        layout.minimumInteritemSpacing = GroupCardPagerView.spacing
        layout.sectionInset = UIEdgeInsets(top: GroupCardPagerView.cardVerticalMargin, left: GroupCardPagerView.edgeInset, bottom: GroupCardPagerView.cardVerticalMargin, right: GroupCardPagerView.edgeInset)

        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)

        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.backgroundColor = .clear
        collectionView.clipsToBounds = false // 카드 그림자가 잘리지 않도록
        collectionView.decelerationRate = .fast
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(GroupCardCell.self, forCellWithReuseIdentifier: "groupCardCell")
        return collectionView
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let layout = collectionView.collectionViewLayout as? UICollectionViewFlowLayout else {
            return
        }
        let itemSize = CGSize(width: floor(bounds.width * Self.cardWidthRatio), height: Self.height - Self.cardVerticalMargin * 2)

        if layout.itemSize != itemSize {
            layout.itemSize = itemSize
            layout.invalidateLayout()
        }
    }

    // 좌우 여백이 있는 페이저는 isPagingEnabled를 쓸 수 없어 감속 지점을 카드 단위로 직접 맞춘다
    private var pageWidth: CGFloat {
        guard let layout = collectionView.collectionViewLayout as? UICollectionViewFlowLayout else {
            return 0
        }
        return layout.itemSize.width + Self.spacing
    }

    // 첫 카드는 왼쪽 끝, 마지막 카드는 오른쪽 끝에 붙고 가운데 카드는 앞 카드가 살짝 보이는 자리에 멈춘다
    private func contentOffsetX(forPage page: Int) -> CGFloat {
        if page <= 0 {
            return 0
        }
        let offsetX = CGFloat(page) * pageWidth

        if page >= items.count - 1 {
            return offsetX + Self.edgeInset * 2 + pageWidth - Self.spacing - bounds.width
        }
        return offsetX + Self.edgeInset - Self.middleInset
    }
}

extension GroupCardPagerView: UICollectionViewDataSource, UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "groupCardCell", for: indexPath)

        (cell as? GroupCardCell)?.bind(items[indexPath.item], isSelectable: onSelect != nil)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        onSelect?(indexPath.item)
    }

    func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) {
        guard pageWidth > 0, !items.isEmpty else {
            return
        }
        let targetX = targetContentOffset.pointee.x
        let offsets = items.indices.map { contentOffsetX(forPage: $0) }

        targetContentOffset.pointee.x = offsets.min { abs($0 - targetX) < abs($1 - targetX) } ?? 0
    }
}

// Android group_pager_item: 커버 꽉 채움 + 하단 그라데이션 + 흰색 굵은 이름 (좌하단)
private class GroupCardCell: UICollectionViewCell {
    private let groupImageView = UIImageView()

    private let gradientLayer = CAGradientLayer()

    private let nameLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        groupImageView.translatesAutoresizingMaskIntoConstraints = false
        groupImageView.contentMode = .scaleAspectFill
        groupImageView.clipsToBounds = true
        groupImageView.backgroundColor = .profileBg
        // bg_gradient_group: 위 절반은 투명, 아래로 갈수록 #80000000
        gradientLayer.colors = [UIColor.clear.cgColor, UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.5).cgColor]
        gradientLayer.locations = [0, 0.5, 1]
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .boldSystemFont(ofSize: 20)
        nameLabel.textColor = .white
        nameLabel.numberOfLines = 2
        contentView.addSubview(groupImageView)
        contentView.layer.addSublayer(gradientLayer)
        contentView.addSubview(nameLabel)
        // CardView cardCornerRadius 4 + elevation 3 — 모서리는 contentView가, 그림자는 셀이 그린다
        contentView.layer.cornerRadius = 4
        contentView.clipsToBounds = true
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.2
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowRadius = 3
        NSLayoutConstraint.activate([
            groupImageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            groupImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            groupImageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            groupImageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            nameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -20),
            nameLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -20)
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // CALayer는 오토레이아웃을 타지 않으므로 프레임을 직접 맞춘다.
        // 암시적 애니메이션을 끄지 않으면 셀 재사용 때 그라데이션이 밀려 들어오는 게 보인다.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradientLayer.frame = contentView.bounds
        CATransaction.commit()
    }

    func bind(_ groupItem: GroupItem, isSelectable: Bool) {
        isAccessibilityElement = true
        accessibilityTraits = isSelectable ? .button : .staticText
        accessibilityLabel = groupItem.name
        nameLabel.text = groupItem.name
        groupImageView.loadImage(groupItem.image, emptyImage: UIImage(named: "knu_minigroup"))
    }
}
