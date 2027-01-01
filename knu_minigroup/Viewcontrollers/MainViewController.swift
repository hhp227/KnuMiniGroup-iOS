//
//  MainController.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2020/08/30.
//  Copyright © 2020 홍희표. All rights reserved.
//

import UIKit
import Combine

// 메인 컬렉션뷰의 섹션 구성 — 새로운 소식과 추천 모임은 가입중인 그룹이 있을 때만 보인다
private enum MainSection: Int, CaseIterable {
    case groups
    case recentArticles
    case recommendedGroups
}

class MainViewController: UIViewController, UITabBarDelegate, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {
    @IBOutlet var tabBar: UITabBar!

    @IBOutlet var findTabBarItem: UITabBarItem!

    @IBOutlet var requestTabBarItem: UITabBarItem!

    @IBOutlet var createTabBarItem: UITabBarItem!

    @IBOutlet var collectionView: UICollectionView!

    var estimateWidth = 160.0

    var cellMarginSize = 16.0

    private let viewModel = InjectorUtils.provideMainViewModel()

    private let notificationViewModel = InjectorUtils.provideNotificationViewModel()

    private let notificationButton = UIButton(type: .system)

    private let notificationBadgeView = UIView()

    private var cancellables = Set<AnyCancellable>()

    override func viewDidLoad() {
        super.viewDidLoad()
        tabBar.delegate = self
        collectionView.delegate = self
        collectionView.dataSource = self

        setupTabBar()
        setupNotificationButton()
        setupCollectionView()
        collectionView.register(MainCollectionReusableView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "GroupCollectionViewHeader")
        collectionView.register(MainSectionHeaderView.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "MainSectionHeader")
        collectionView.register(NativeAdCollectionViewCell.self, forCellWithReuseIdentifier: "nativeAdCell")
        collectionView.register(RecentArticleCell.self, forCellWithReuseIdentifier: "recentArticleCell")
        collectionView.register(RecommendedGroupListCell.self, forCellWithReuseIdentifier: "recommendedGroupListCell")
        addRefreshControl()
        observeViewModel()
        notificationViewModel.observeNotifications()
        viewModel.fetchGroupList()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        setupCollectionView()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        viewModel.fetchGroupList()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        showUpdateAlertIfNeeded()
    }

    @IBAction func barButtonItemClick(_ sender: UIBarButtonItem) {
        if let drawerController = navigationController?.parent as? DrawerController {
            drawerController.setDrawerState(.opened, animated: true)
        }
    }

    @objc func refreshControlDidChangeValue(refreshControl: UIRefreshControl) {
        viewModel.fetchGroupList()
        refreshControl.endRefreshing()
    }

    // Android fragment_group_main: 2열 그리드, 가로 간격 14, 세로 간격 10
    func setupCollectionView() {
        let flow = collectionView.collectionViewLayout as! UICollectionViewFlowLayout
        flow.minimumInteritemSpacing = 14
        flow.minimumLineSpacing = 10
        flow.sectionInset = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
    }

    // Android BottomNavigationView 스타일: 흰 배경, 회색 아이템(선택 시 colorPrimary)
    private func setupTabBar() {
        let tabAppearance = UITabBarAppearance()

        tabAppearance.configureWithOpaqueBackground()
        tabAppearance.backgroundColor = .white
        // 라벨은 appearance 파이프라인으로만 조정 가능(실기기 확인) — 기본 10pt → 12pt
        let titleFont = UIFont.systemFont(ofSize: 12)

        [tabAppearance.stackedLayoutAppearance, tabAppearance.inlineLayoutAppearance, tabAppearance.compactInlineLayoutAppearance].forEach {
            $0.normal.iconColor = .gray
            $0.normal.titleTextAttributes = [.foregroundColor: UIColor.gray, .font: titleFont]
            $0.normal.titlePositionAdjustment = UIOffset(horizontal: 0, vertical: -10)
            $0.selected.iconColor = .colorPrimary
            $0.selected.titleTextAttributes = [.foregroundColor: UIColor.colorPrimary, .font: titleFont]
            $0.selected.titlePositionAdjustment = UIOffset(horizontal: 0, vertical: -10)
        }
        tabBar.standardAppearance = tabAppearance
        tabBar.scrollEdgeAppearance = tabAppearance
        // 탭바가 아이콘 이미지를 항상 중앙에 고정하므로, 이미지 하단에 투명 여백을 구워 넣어
        // 보이는 글리프만 위로 올린다 (인셋/appearance API와 무관하게 확실히 동작)
        // 심볼 스케일 한 단계 업(.large) — Android itemIconSize 36dp 대응
        tabBar.items?.forEach {
            let enlarged = $0.image?.applyingSymbolConfiguration(UIImage.SymbolConfiguration(scale: .large)) ?? $0.image

            $0.image = raisedImage(enlarged, by: 4)
        }
    }

    // Android 툴바 우측 알림 아이콘(notification_action_view) 대응 — 안 읽은 알림이 있으면 채운 종 + 점
    private func setupNotificationButton() {
        notificationButton.accessibilityLabel = "알림"
        notificationButton.tintColor = .white
        // 아이콘을 버튼 가운데에 두면 터치 영역의 빈 폭만큼 안쪽으로 들어가므로, 왼쪽 메뉴 아이콘과 여백이 같도록 오른쪽 끝에 붙인다
        notificationButton.contentHorizontalAlignment = .right
        notificationButton.addTarget(self, action: #selector(notificationButtonClick), for: .touchUpInside)
        notificationBadgeView.translatesAutoresizingMaskIntoConstraints = false
        notificationBadgeView.backgroundColor = .systemYellow
        notificationBadgeView.layer.cornerRadius = 5
        notificationBadgeView.layer.borderWidth = 1
        notificationBadgeView.layer.borderColor = UIColor.colorPrimary.cgColor
        notificationBadgeView.isUserInteractionEnabled = false
        notificationButton.addSubview(notificationBadgeView)
        NSLayoutConstraint.activate([
            notificationButton.widthAnchor.constraint(equalToConstant: 44),
            notificationButton.heightAnchor.constraint(equalToConstant: 44),
            notificationBadgeView.widthAnchor.constraint(equalToConstant: 10),
            notificationBadgeView.heightAnchor.constraint(equalToConstant: 10),
            notificationBadgeView.centerXAnchor.constraint(equalTo: notificationButton.trailingAnchor, constant: -2),
            notificationBadgeView.centerYAnchor.constraint(equalTo: notificationButton.centerYAnchor, constant: -8)
        ])
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: notificationButton)
    }

    @objc private func notificationButtonClick() {
        navigationController?.pushViewController(NotificationViewController(), animated: true)
    }

    // 글리프를 offset만큼 올린 이미지 생성 — 캔버스를 아래로 offset*2 늘리고 원본을 상단에 그린다
    private func raisedImage(_ image: UIImage?, by offset: CGFloat) -> UIImage? {
        guard let image = image else {
            return nil
        }
        let format = UIGraphicsImageRendererFormat()

        format.scale = image.scale
        let size = CGSize(width: image.size.width, height: image.size.height + offset * 2)
        let raised = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(at: .zero)
        }

        return raised.withRenderingMode(.alwaysTemplate)
    }

    func addRefreshControl() {
        let refreshControl = UIRefreshControl()

        refreshControl.addTarget(self, action: #selector(refreshControlDidChangeValue), for: .valueChanged)
        collectionView.refreshControl = refreshControl
    }

    // 다른 화면이나 창이 떠 있으면 알림창을 띄울 수 없으므로 이 화면으로 돌아왔을 때 다시 시도한다
    private func showUpdateAlertIfNeeded() {
        guard let update = viewModel.availableUpdate, viewIfLoaded?.window != nil, presentedViewController == nil else {
            return
        }
        let alertController = UIAlertController(title: "업데이트 안내", message: "새로운 버전이 나왔습니다.\n지금 업데이트하시겠습니까?", preferredStyle: .alert)
        let updateAction = UIAlertAction(title: "업데이트", style: .default) { [weak self] _ in
            self?.viewModel.clearAvailableUpdate()
            UIApplication.shared.open(update.storeURL)
        }

        alertController.addAction(UIAlertAction(title: "나중에", style: .cancel) { [weak self] _ in
            self?.viewModel.postponeUpdate(update)
        })
        alertController.addAction(updateAction)
        alertController.preferredAction = updateAction
        present(alertController, animated: true)
    }

    private func observeViewModel() {
        notificationViewModel.$notificationItemList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notificationItemList in
                let hasUnread = notificationItemList.contains { !$0.value.read }

                self?.notificationButton.setImage(UIImage(systemName: hasUnread ? "bell.fill" : "bell"), for: .normal)
                self?.notificationButton.accessibilityValue = hasUnread ? "읽지 않은 알림 있음" : nil
                self?.notificationBadgeView.isHidden = !hasUnread
            }
            .store(in: &cancellables)
        viewModel.$groupItemList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.collectionView.reloadData()
                self?.viewModel.fetchNativeAd()
            }
            .store(in: &cancellables)
        viewModel.$nativeAd
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.collectionView.reloadData()
            }
            .store(in: &cancellables)
        viewModel.$popularItemList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.collectionView.reloadData()
            }
            .store(in: &cancellables)
        viewModel.$recentArticleItemList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.collectionView.reloadData()
            }
            .store(in: &cancellables)
        viewModel.$recommendedItemList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.collectionView.reloadData()
            }
            .store(in: &cancellables)
        viewModel.$availableUpdate
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.showUpdateAlertIfNeeded()
            }
            .store(in: &cancellables)
        viewModel.$message
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in
                if let message = message {
                    self?.view.makeToast(message: message)
                }
            }
            .store(in: &cancellables)
    }

    func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
        switch item {
        case findTabBarItem:
            performSegue(withIdentifier: "findGroup", sender: item)
        case requestTabBarItem:
            performSegue(withIdentifier: "requestJoin", sender: item)
        case createTabBarItem:
            performSegue(withIdentifier: "createGroup", sender: item)
        default:
            break
        }
    }

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        return MainSection.allCases.count
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return itemCount(in: section)
    }

    private func itemCount(in section: Int) -> Int {
        guard !viewModel.groupItemList.isEmpty else {
            return 0
        }
        switch MainSection(rawValue: section) {
        case .groups:
            return viewModel.groupItemList.count + (viewModel.hasAdvertisement ? 1 : 0)
        case .recentArticles:
            // 글이 없으면 섹션(헤더 포함)을 숨긴다
            return viewModel.recentArticleItemList?.count ?? 0
        case .recommendedGroups:
            return viewModel.recommendedItemList.isEmpty ? 0 : 1
        case .none:
            return 0
        }
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        switch MainSection(rawValue: indexPath.section) {
        case .groups:
            // 마지막 칸이 광고면 누른 것은 광고 SDK가 처리한다
            if indexPath.item < viewModel.groupItemList.count {
                openGroup(viewModel.groupItemList[indexPath.item])
            }
        case .recentArticles:
            if let recentArticleItemList = viewModel.recentArticleItemList, indexPath.item < recentArticleItemList.count {
                openArticle(recentArticleItemList[indexPath.item])
            }
        default:
            break
        }
    }

    private func openGroup(_ entry: (key: String, value: GroupItem)) {
        guard let tabHostViewController = storyboard?.instantiateViewController(withIdentifier: "TabHostViewController") as? TabHostViewController else {
            return
        }
        tabHostViewController.groupId = entry.value.id ?? ""
        tabHostViewController.groupKey = entry.key
        tabHostViewController.groupName = entry.value.name ?? ""
        tabHostViewController.groupImage = entry.value.image
        tabHostViewController.isAdmin = entry.value.authorUid == viewModel.user?.uid
        navigationController?.pushViewController(tabHostViewController, animated: true)
    }

    // 돌아오면 viewWillAppear가 목록을 다시 읽으므로 변경 콜백은 필요 없다
    private func openArticle(_ item: RecentArticleItem) {
        guard let articleViewController = storyboard?.instantiateViewController(withIdentifier: "ArticleViewController") as? ArticleViewController else {
            return
        }
        articleViewController.receiveItem(groupId: item.group.id ?? "", groupKey: item.groupKey, articleKey: item.articleKey, articleItem: item.article)
        navigationController?.pushViewController(articleViewController, animated: true)
    }

    // 추천 모임과 인기 모임이 함께 쓴다. 인기 모임에는 가입 신청중인 그룹도 있으므로 그때는 신청을 취소할 수 있게 한다
    private func showGroupInfo(at index: Int, in groupItemList: [(key: String, value: GroupItem)]) {
        guard index < groupItemList.count else {
            return
        }
        let entry = groupItemList[index]
        let isPending = entry.value.members?[viewModel.user?.uid ?? ""] == false
        let groupInfoViewController = GroupInfoViewController(groupItem: entry.value, key: entry.key, buttonType: isPending ? GroupInfoViewModel.TYPE_CANCEL : GroupInfoViewModel.TYPE_REQUEST)

        groupInfoViewController.onRequestSent = { [weak self] in
            self?.viewModel.fetchGroupList()
        }
        groupInfoViewController.onRequestCanceled = { [weak self] in
            self?.viewModel.fetchGroupList()
        }
        present(groupInfoViewController, animated: true)
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        switch MainSection(rawValue: indexPath.section) {
        case .recentArticles:
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "recentArticleCell", for: indexPath)

            if let recentArticleItemList = viewModel.recentArticleItemList, indexPath.item < recentArticleItemList.count {
                (cell as? RecentArticleCell)?.bind(recentArticleItemList[indexPath.item], isFirst: indexPath.item == 0, isLast: indexPath.item == recentArticleItemList.count - 1)
            }
            return cell
        case .recommendedGroups:
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "recommendedGroupListCell", for: indexPath)

            (cell as? RecommendedGroupListCell)?.bind(viewModel.recommendedItemList.map { $0.value })
            (cell as? RecommendedGroupListCell)?.onSelect = { [weak self] index in
                guard let self = self else {
                    return
                }
                self.showGroupInfo(at: index, in: self.viewModel.recommendedItemList)
            }
            return cell
        default:
            guard indexPath.item < viewModel.groupItemList.count else {
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "nativeAdCell", for: indexPath)

                (cell as? NativeAdCollectionViewCell)?.bind(viewModel.nativeAd, rootViewController: self)
                return cell
            }
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "cell", for: indexPath)

            (cell as? MainCollectionViewCell)?.bind(viewModel.groupItemList[indexPath.item].value)
            return cell
        }
    }

    func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String, at indexPath: IndexPath) -> UICollectionReusableView {
        if indexPath.section != MainSection.groups.rawValue {
            let header = collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: "MainSectionHeader", for: indexPath)

            if let sectionHeader = header as? MainSectionHeaderView {
                if indexPath.section == MainSection.recommendedGroups.rawValue {
                    sectionHeader.titleLabel.text = "이런 모임은 어때요?"
                    sectionHeader.onMore = { [weak self] in
                        self?.performSegue(withIdentifier: "findGroup", sender: nil)
                    }
                } else {
                    sectionHeader.titleLabel.text = "새로운 소식"
                    sectionHeader.onMore = nil
                }
            }
            return header
        } else {
            let header = collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: "GroupCollectionViewHeader", for: indexPath) as? MainCollectionReusableView
            header?.headerLabel.text = "가입중인 그룹"
            header?.popularItems = viewModel.popularItemList.map { $0.value }
            header?.onSelectPopularGroup = { [weak self] index in
                guard let self = self else {
                    return
                }
                self.showGroupInfo(at: index, in: self.viewModel.popularItemList)
            }
            header?.showsBanner = viewModel.showsEmptyBanner
            header?.onFindGroup = { [weak self] in
                self?.performSegue(withIdentifier: "findGroup", sender: nil)
            }
            header?.onCreateGroup = { [weak self] in
                self?.performSegue(withIdentifier: "createGroup", sender: nil)
            }
            return header!
        }
    }

    // Android group_grid_item: 이미지 100 + 타이틀 영역 65 = 높이 165, 2열
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        switch MainSection(rawValue: indexPath.section) {
        case .recentArticles:
            return CGSize(width: collectionView.frame.width - 14 * 2, height: RecentArticleCell.height)
        case .recommendedGroups:
            return CGSize(width: collectionView.frame.width, height: RecommendedGroupListCell.height)
        default:
            let width = (collectionView.frame.width - 14 * 3) / 2

            return CGSize(width: width, height: 165)
        }
    }

    // 새로운 소식은 게시글들이 카드 한 장으로 이어진다 (Android group_grid_feed)
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumLineSpacingForSectionAt section: Int) -> CGFloat {
        return section == MainSection.recentArticles.rawValue ? 0 : 10
    }

    // 추천 모임은 화면 끝까지 스크롤되도록 좌우 여백을 안쪽 컬렉션뷰가 갖는다
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, insetForSectionAt section: Int) -> UIEdgeInsets {
        switch MainSection(rawValue: section) {
        case .recentArticles:
            return itemCount(in: section) > 0 ? UIEdgeInsets(top: 4, left: 14, bottom: 10, right: 14) : .zero
        case .recommendedGroups:
            return itemCount(in: section) > 0 ? UIEdgeInsets(top: 0, left: 0, bottom: 14, right: 0) : .zero
        default:
            return UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
        }
    }

    // 배너와 인기 모임은 로딩 완료 후 가입중인 그룹이 없다고 확정된 경우에만 노출 — 최초 로딩 중에는 헤더를 그리지 않는다 (Android 대응)
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, referenceSizeForHeaderInSection section: Int) -> CGSize {
        guard section == MainSection.groups.rawValue else {
            return CGSize(width: collectionView.frame.width, height: itemCount(in: section) > 0 ? MainSectionHeaderView.height : 0)
        }
        let height = !viewModel.groupItemList.isEmpty ? MainCollectionReusableView.titleHeight
            : viewModel.showsEmptyBanner ? MainCollectionReusableView.emptyStateHeight : 0
        return CGSize(width: collectionView.frame.width, height: height)
    }
}

// 메인 하단 내비 전용 탭바 — iOS 15에서 UITabBarAppearance가 설정되면 per-item imageInsets가
// 무시되어 아이콘을 움직일 수 없으므로, 버튼 자체를 transform으로 올려 63pt 바의 하단(표준
// 49pt 슬롯)에 붙는 콘텐츠를 수직 중앙으로 이동시킨다 (Android BottomNavigationView 대응)
class MainTabBar: UITabBar {
    override func layoutSubviews() {
        super.layoutSubviews()
        let shift = max(0, (bounds.height - 49) / 2)

        for case let button as UIControl in subviews {
            button.transform = CGAffineTransform(translationX: 0, y: -shift)
        }
    }
}
