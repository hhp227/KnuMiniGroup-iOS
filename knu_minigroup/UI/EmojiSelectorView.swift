//
//  EmojiSelectorView.swift
//  knu_minigroup
//
//  채팅 입력창 아래, 키보드 자리에 펼치는 이모티콘 선택 칸 (Android EmojiListAdapter 대응)
//

import UIKit

class EmojiSelectorView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    private static let columnCount: CGFloat = 8

    private static let padding: CGFloat = 4

    private static let emojis = [
        "😀", "😁", "😂", "😃", "😄", "😅", "😆", "😉",
        "😊", "😋", "😎", "😍", "😘", "😗", "😙", "😚",
        "☺️", "🙂", "🤗", "😇", "🤓", "🤔", "😐", "😑",
        "😶", "🙄", "😏", "😣", "😥", "😮", "🤐", "😯",
        "😪", "😫", "😴", "😌", "😛", "😜", "😝", "😒",
        "😓", "😔", "😕", "🙃", "🤑", "😲", "😷", "🤒",
        "🤕", "☹️", "🙁", "😖", "😞", "😟", "😤", "😢",
        "😭", "😦", "😧", "😨", "😩", "😬", "😰", "😱",
        "😳", "😵", "😡", "😠", "😈", "👿", "👹", "👺",
        "💀", "👻", "👽", "🤖", "💩", "😺", "😸", "😹",
        "😻", "😼", "😽", "🙀", "😿", "😾", "👦", "👧",
        "👨", "👩", "👴", "👵", "👶", "👱", "👮", "👲",
        "👳", "👷", "⛑️", "👸", "💂", "🕵", "🎅", "👰",
        "👼", "💆", "💇", "🙍", "🙎", "🙅", "🙆", "💁",
        "🙋", "🙇", "🙌", "🙏", "🗣", "👤", "👥", "🚶",
        "🏃", "👯", "💃", "🕴", "👫", "👬", "👭", "💏"
    ]

    var onSelect: ((String) -> Void)?

    private let collectionView = UICollectionView(frame: .zero, collectionViewLayout: UICollectionViewFlowLayout())

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        backgroundColor = .secondarySystemBackground
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.alwaysBounceVertical = true
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(EmojiCell.self, forCellWithReuseIdentifier: "emojiCell")
        addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return Self.emojis.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "emojiCell", for: indexPath)

        (cell as? EmojiCell)?.label.text = Self.emojis[indexPath.item]
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        onSelect?(Self.emojis[indexPath.item])
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        return CGSize(width: max(1, floor((collectionView.bounds.width - Self.padding * 2) / Self.columnCount)), height: 48)
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, insetForSectionAt section: Int) -> UIEdgeInsets {
        return UIEdgeInsets(top: Self.padding, left: Self.padding, bottom: Self.padding, right: Self.padding)
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumLineSpacingForSectionAt section: Int) -> CGFloat {
        return 0
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumInteritemSpacingForSectionAt section: Int) -> CGFloat {
        return 0
    }
}

private class EmojiCell: UICollectionViewCell {
    let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        label.font = .systemFont(ofSize: 26)
        label.textAlignment = .center
        label.frame = contentView.bounds
        label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(label)
    }
}
