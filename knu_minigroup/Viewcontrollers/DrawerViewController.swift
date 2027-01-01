//
//  DrawerViewController.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2020/09/13.
//  Copyright © 2020 홍희표. All rights reserved.
//
//  네비게이션 드로어 (Android의 activity_main_drawer.xml 대응)
//  ⚠️ 도서관 좌석/통학버스/식단표 화면은 pbxproj 미수정 방침으로 새 파일 대신 이 파일에 정의
//

import UIKit
import Combine

class DrawerViewController: UITableViewController {
    @IBOutlet var drawerTableView: UITableView!

    // Android activity_main_drawer.xml: 메인화면/본관게시판/시간표/도서관 좌석/통학버스 시간표/식단표/채팅 목록/로그아웃
    var menus = ["메인화면", "본관게시판", "시간표", "도서관 좌석", "통학버스 시간표", "식단표", "채팅 목록", "로그아웃"]

    // "chair"는 iOS 16(SF Symbols 4)부터라 iOS 15에선 미표시 — 도서관 좌석은 studentdesk 사용
    var menuIcons = ["house", "doc.text", "clock", "studentdesk", "bus", "fork.knife", "bubble.left.and.bubble.right", "rectangle.portrait.and.arrow.right"]

    // 지금 보고 있는 화면의 메뉴. 처음에는 메인화면이다
    private var selectedRow = 0

    private var cancellables = Set<AnyCancellable>()

    override func viewDidLoad() {
        super.viewDidLoad()
        clearsSelectionOnViewWillAppear = false
        // Android DrawerLayout처럼 헤더의 레드 배경이 상태바 뒤 최상단까지 차도록
        tableView.contentInsetAdjustmentBehavior = .never
        // iOS 15가 섹션 헤더 위에 넣는 기본 패딩 제거 — 프로필 헤더 위 흰 띠의 원인
        tableView.sectionHeaderTopPadding = 0
        // 드로어는 로그인한 동안 항상 있으므로 어느 메뉴를 보고 있든 여기에서 푸시를 처리한다
        NotificationHelper.shared.register()
        NotificationHelper.shared.$pushedNotification
            .delay(for: .seconds(0.5), scheduler: DispatchQueue.main) // 화면 전환이 끝난 뒤에 연다
            .sink { [weak self] _ in
                self?.presentPushedNotification()
            }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: PreferenceManager.userDidChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.reloadMenu()
            }
            .store(in: &cancellables)
    }

    private func presentPushedNotification() {
        guard var topViewController = view.window?.rootViewController, let entry = NotificationHelper.shared.takePushedNotification() else {
            return
        }
        while let presentedViewController = topViewController.presentedViewController, !presentedViewController.isBeingDismissed {
            topViewController = presentedViewController
        }
        let notificationViewController = NotificationViewController()
        let navigationController = UINavigationController(rootViewController: notificationViewController)

        notificationViewController.showsCloseButton = true
        navigationController.modalPresentationStyle = .fullScreen
        topViewController.present(navigationController, animated: true) {
            notificationViewController.openNotification(key: entry.key, notificationItem: entry.value)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // 로그인 직후에도 프로필 헤더가 현재 사용자로 갱신되도록
        reloadMenu()
    }

    // reloadData는 선택 표시를 지우므로 다시 선택한다
    private func reloadMenu() {
        tableView.reloadData()
        tableView.selectRow(at: IndexPath(row: selectedRow, section: 0), animated: false, scrollPosition: .none)
    }

    // MARK: - Table view data source

    override func numberOfSections(in tableView: UITableView) -> Int {
        return 1
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return menus.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "item", for: indexPath)

        cell.textLabel?.text = menus[indexPath.row]
        // Android 드로어 아이콘(ic_*_gray_24dp) 대응
        cell.imageView?.image = UIImage(systemName: menuIcons[indexPath.row])
        cell.imageView?.tintColor = .gray
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard let drawerController = parent as? DrawerController else { return }

        // 이미 보고 있는 메뉴면 다시 불러오지 않는다. 그 안에서 연 화면이 있으면 첫 화면으로 돌아간다
        if indexPath.row == selectedRow {
            (drawerController.mainViewController as? UINavigationController)?.popToRootViewController(animated: false)
            drawerController.setDrawerState(.closed, animated: true)
            return
        }
        selectedRow = indexPath.row
        switch indexPath.row {
        case 0:
            drawerController.mainViewController = storyboard?.instantiateViewController(withIdentifier: "mainNav") as! UINavigationController

            drawerController.setDrawerState(.closed, animated: true)
        case 1:
            drawerController.mainViewController = storyboard?.instantiateViewController(withIdentifier: "univNoticeNav") as! UINavigationController

            drawerController.setDrawerState(.closed, animated: true)
        case 2:
            drawerController.mainViewController = storyboard?.instantiateViewController(withIdentifier: "timetableNav") as! UINavigationController

            drawerController.setDrawerState(.closed, animated: true)
        case 3:
            drawerController.mainViewController = UINavigationController(rootViewController: SeatViewController())

            drawerController.setDrawerState(.closed, animated: true)
        case 4:
            drawerController.mainViewController = UINavigationController(rootViewController: BusViewController())

            drawerController.setDrawerState(.closed, animated: true)
        case 5:
            drawerController.mainViewController = UINavigationController(rootViewController: MealViewController())

            drawerController.setDrawerState(.closed, animated: true)
        case 6:
            drawerController.mainViewController = UINavigationController(rootViewController: ChatListViewController())

            drawerController.setDrawerState(.closed, animated: true)
        case 7:
            // Android MainActivity.logout 대응 — Firebase signOut + 사용자 정보 삭제 (자격증명 Keychain은 비밀번호 동기화용으로 유지)
            AuthRepository().logout()
            navigationController?.popViewController(animated: true)
            dismiss(animated: false, completion: nil)
        default:
            break
        }
    }

    // Android nav_header_main.xml 대응 — colorPrimary 배경 240dp, 하단 정렬: 프로필 75 + 이름(+아이디)
    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let headerView = UIView()
        let avatarImageView = UIImageView()
        let nameLabel = UILabel()
        let idLabel = UILabel()
        let user = PreferenceManager.shared.user

        headerView.backgroundColor = .colorPrimary
        avatarImageView.translatesAutoresizingMaskIntoConstraints = false
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.clipsToBounds = true
        avatarImageView.layer.cornerRadius = 37.5 // 75pt 원형 — Android userImageUrl의 circleCrop 대응
        avatarImageView.image = UIImage(named: "user_image_view_circle")
        // Android onProfileImageClick 대응 — 탭하면 프로필 화면으로
        avatarImageView.isUserInteractionEnabled = true
        avatarImageView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(profileImageClick)))
        if let uid = user?.uid {
            avatarImageView.loadImage(EndPoint.USER_IMAGE.replacingOccurrences(of: "{UID}", with: uid), placeholder: UIImage(named: "user_image_view_circle"))
        }
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.text = user?.name
        nameLabel.font = .systemFont(ofSize: 18) // TextAppearance.AppCompat.Medium
        nameLabel.textColor = .white
        idLabel.translatesAutoresizingMaskIntoConstraints = false
        idLabel.text = user?.userId
        idLabel.font = .systemFont(ofSize: 14)
        idLabel.textColor = UIColor.white.withAlphaComponent(0.8)
        headerView.addSubview(avatarImageView)
        headerView.addSubview(nameLabel)
        headerView.addSubview(idLabel)
        NSLayoutConstraint.activate([
            // Android: padding 16 + 이미지 marginStart 10
            idLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 26),
            idLabel.trailingAnchor.constraint(lessThanOrEqualTo: headerView.trailingAnchor, constant: -16),
            idLabel.bottomAnchor.constraint(equalTo: headerView.bottomAnchor, constant: -16),
            nameLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 26),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: headerView.trailingAnchor, constant: -16),
            nameLabel.bottomAnchor.constraint(equalTo: idLabel.topAnchor, constant: -2),
            avatarImageView.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 26),
            avatarImageView.bottomAnchor.constraint(equalTo: nameLabel.topAnchor, constant: -16),
            avatarImageView.widthAnchor.constraint(equalToConstant: 75),
            avatarImageView.heightAnchor.constraint(equalToConstant: 75)
        ])
        return headerView
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return 240
    }

    // Android MainActivity.onProfileImageClick 대응 — 드로어 닫고 프로필 화면 push
    @objc private func profileImageClick() {
        guard let drawerController = parent as? DrawerController else {
            return
        }
        (drawerController.mainViewController as? UINavigationController)?.pushViewController(ProfileViewController(), animated: true)
        drawerController.setDrawerState(.closed, animated: true)
    }

}

// MARK: - 드로어 하위 화면 공통 (Android fragment_tabs: Toolbar + TabLayout + ViewPager 대응)

// Android TabLayout 대응 — 레드 배경 + 흰 라벨 + 흰 하단 인디케이터, 탭이 많으면 가로 스크롤
class DrawerSubTabStrip: UIView {
    var onSelect: ((Int) -> Void)?

    private(set) var selectedIndex = 0

    private let scrollView = UIScrollView()

    private let stackView = UIStackView()

    private let indicatorView = UIView()

    private var buttons = [UIButton]()

    init(titles: [String]) {
        super.init(frame: .zero)
        backgroundColor = .colorPrimary
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsHorizontalScrollIndicator = false
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .horizontal
        indicatorView.backgroundColor = .white
        addSubview(scrollView)
        scrollView.addSubview(stackView)
        scrollView.addSubview(indicatorView)
        for (index, title) in titles.enumerated() {
            let button = UIButton(type: .system)

            button.setTitle(title, for: .normal)
            button.setTitleColor(.white, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
            button.contentEdgeInsets = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
            button.tag = index
            button.addTarget(self, action: #selector(buttonTapped), for: .touchUpInside)
            buttons.append(button)
            stackView.addArrangedSubview(button)
        }
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stackView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor)
        ])
        // 탭이 적으면 Android tabMode="fixed"처럼 전체 폭 균등 분할
        if titles.count <= 3 {
            stackView.distribution = .fillEqually
            stackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor).isActive = true
        }
        updateSelectionAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateIndicatorFrame()
    }

    @objc private func buttonTapped(_ sender: UIButton) {
        select(sender.tag)
        onSelect?(sender.tag)
    }

    func select(_ index: Int) {
        guard index >= 0, index < buttons.count else {
            return
        }
        selectedIndex = index

        updateSelectionAppearance()
        UIView.animate(withDuration: 0.2) {
            self.updateIndicatorFrame()
        }
        scrollView.scrollRectToVisible(buttons[index].frame.insetBy(dx: -16, dy: 0), animated: true)
    }

    private func updateSelectionAppearance() {
        for (index, button) in buttons.enumerated() {
            button.alpha = index == selectedIndex ? 1 : 0.7
        }
    }

    private func updateIndicatorFrame() {
        guard selectedIndex < buttons.count else {
            return
        }
        let buttonFrame = buttons[selectedIndex].frame

        indicatorView.frame = CGRect(x: buttonFrame.minX, y: bounds.height - 2, width: buttonFrame.width, height: 2)
    }
}

// 레드 탭 스트립 + 테이블 구성의 드로어 하위 화면 베이스
class DrawerTabsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    let tableView = UITableView(frame: .zero, style: .grouped)

    private(set) var tabStrip: DrawerSubTabStrip!

    private let tabTitles: [String]

    var cancellables = Set<AnyCancellable>()

    init(navTitle: String, tabTitles: [String]) {
        self.tabTitles = tabTitles
        super.init(nibName: nil, bundle: nil)
        title = navTitle
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.leftBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "line.3.horizontal"), style: .plain, target: self, action: #selector(openDrawer))
        tabStrip = DrawerSubTabStrip(titles: tabTitles)
        tabStrip.translatesAutoresizingMaskIntoConstraints = false
        tabStrip.onSelect = { [weak self] index in
            self?.didSelectTab(index)
        }
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        view.addSubview(tabStrip)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tabStrip.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tabStrip.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabStrip.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabStrip.heightAnchor.constraint(equalToConstant: 44),
            tableView.topAnchor.constraint(equalTo: tabStrip.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        didSelectTab(0)
    }

    @objc private func openDrawer() {
        if let drawerController = navigationController?.parent as? DrawerController {
            drawerController.setDrawerState(.opened, animated: true)
        }
    }

    // 서브클래스에서 탭 전환/데이터 로드 처리
    func didSelectTab(_ index: Int) {
    }

    // subtitle 스타일 셀 재사용 (스토리보드 프로토타입 없이 코드로 생성)
    func dequeueSubtitleCell() -> UITableViewCell {
        return tableView.dequeueReusableCell(withIdentifier: "subtitleCell") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "subtitleCell")
    }

    func showToastIfNeeded(_ message: String?) {
        if let message = message {
            view.makeToast(message: message)
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return 0
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        return dequeueSubtitleCell()
    }
}

// MARK: - 도서관 좌석 (Android의 SeatFragment + Daegu/SangjuSeatFragment 대응)

// Android의 viewmodel.DaeguSeatViewModel/SangjuSeatViewModel 공통 구현
class LibrarySeatViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var itemList = [SeatItem]()

    @Published private(set) var message: String?

    private let campusId: String

    private let seatRepository: SeatRepository

    init(campusId: String, seatRepository: SeatRepository) {
        self.campusId = campusId
        self.seatRepository = seatRepository
    }

    func fetchDataTask() {
        seatRepository.getSeatList(campusId: campusId) { [weak self] result in
            switch result {
            case .loading:
                self?.isLoading = true
            case .success(let seatItemList):
                self?.isLoading = false
                self?.itemList = seatItemList
            case .failure(let error):
                self?.isLoading = false
                self?.message = error.localizedDescription
            }
        }
    }
}

class DaeguSeatViewModel: LibrarySeatViewModel {
    init(seatRepository: SeatRepository) {
        super.init(campusId: "1", seatRepository: seatRepository)
    }
}

class SangjuSeatViewModel: LibrarySeatViewModel {
    init(seatRepository: SeatRepository) {
        super.init(campusId: "2", seatRepository: seatRepository)
    }
}

class SeatViewController: DrawerTabsViewController {
    private let viewModels: [LibrarySeatViewModel] = [InjectorUtils.provideDaeguSeatViewModel(), InjectorUtils.provideSangjuSeatViewModel()]

    init() {
        super.init(navTitle: "도서관 좌석", tabTitles: ["대구 열람실", "상주 열람실"])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        for viewModel in viewModels {
            viewModel.$itemList
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in
                    self?.tableView.reloadData()
                }
                .store(in: &cancellables)
            viewModel.$message
                .receive(on: DispatchQueue.main)
                .sink { [weak self] message in
                    self?.showToastIfNeeded(message)
                }
                .store(in: &cancellables)
        }
    }

    override func didSelectTab(_ index: Int) {
        if viewModels[index].itemList.isEmpty {
            viewModels[index].fetchDataTask()
        }
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return viewModels[tabStrip.selectedIndex].itemList.count
    }

    // Android seat_item: 열람실명 + (사용중 좌석 또는 이용 불가) [사용/전체]
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = dequeueSubtitleCell()
        let item = viewModels[tabStrip.selectedIndex].itemList[indexPath.row]

        cell.selectionStyle = .none
        cell.textLabel?.font = .systemFont(ofSize: 18)
        cell.textLabel?.text = item.name
        cell.detailTextLabel?.font = .systemFont(ofSize: 14)
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.detailTextLabel?.text = "\(item.isActive ? "사용중 좌석" : "이용 불가") [\(item.occupied)/\(item.total)]"
        return cell
    }
}

// MARK: - 통학버스 시간표 (Android의 BusFragment + DC/SCShuttleScheduleFragment 대응)

class BusViewController: DrawerTabsViewController {
    private let dcViewModel = InjectorUtils.provideDCShuttleScheduleViewModel()

    private let scViewModel = InjectorUtils.provideSCShuttleScheduleViewModel()

    init() {
        super.init(navTitle: "통학버스 시간표", tabTitles: ["학교(대구)", "학교(상주)"])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        dcViewModel.$shuttleList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.tableView.reloadData()
            }
            .store(in: &cancellables)
        dcViewModel.$message
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in
                self?.showToastIfNeeded(message)
            }
            .store(in: &cancellables)
        scViewModel.$shuttleList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.tableView.reloadData()
            }
            .store(in: &cancellables)
        scViewModel.$message
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in
                self?.showToastIfNeeded(message)
            }
            .store(in: &cancellables)
    }

    override func didSelectTab(_ index: Int) {
        if index == 0, dcViewModel.shuttleList.isEmpty {
            dcViewModel.fetchShuttleSchedule()
        }
        if index == 1, scViewModel.shuttleList.isEmpty {
            scViewModel.fetchShuttleSchedule()
        }
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return tabStrip.selectedIndex == 0 ? dcViewModel.shuttleList.count : scViewModel.shuttleList.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = dequeueSubtitleCell()

        cell.selectionStyle = .none
        cell.textLabel?.numberOfLines = 0
        cell.detailTextLabel?.numberOfLines = 0
        cell.detailTextLabel?.font = .systemFont(ofSize: 14)
        cell.detailTextLabel?.textColor = .secondaryLabel
        if tabStrip.selectedIndex == 0 {
            // Android shuttle_item: 구분(col1) + 시간(col2)
            let item = dcViewModel.shuttleList[indexPath.row]

            cell.textLabel?.font = item["col2"] == nil ? .boldSystemFont(ofSize: 16) : .systemFont(ofSize: 15)
            cell.textLabel?.text = item["col1"]
            cell.detailTextLabel?.text = item["col2"]
        } else {
            // Android shuttle_sc_item: 회차(col1) + 컬럼별 시간 — 헤더 라벨과 짝지어 표기
            let item = scViewModel.shuttleList[indexPath.row]
            let headers = scViewModel.headers

            cell.textLabel?.font = .boldSystemFont(ofSize: 15)
            cell.textLabel?.text = headers.first.map { "\($0) \(item["col1"] ?? "")" } ?? item["col1"]
            cell.detailTextLabel?.text = (2...7).compactMap { column -> String? in
                guard let value = item["col\(column)"], !value.isEmpty else {
                    return nil
                }
                let label = column - 1 < headers.count ? headers[column - 1] : "col\(column)"

                return "\(label): \(value)"
            }.joined(separator: "\n")
        }
        return cell
    }
}

// MARK: - 식단표 (Android의 MealFragment 대응)

class MealViewController: DrawerTabsViewController {
    // Android MealViewModel의 학생식당 페이지 목록과 동일
    private static let studentPages: [(title: String, id: Int)] = [
        ("GP감꽃푸드코트", 46),
        ("GP일청담", 57),
        ("공학관 교직원식당", 85),
        ("공학관 학생식당", 86),
        ("복지관 교직원식당", 36),
        ("복지관 학생식당", 37),
        ("복현회관 교직원식당", 39),
        ("복현회관 학생식당", 56),
        ("정보센터", 35),
        ("상주 학식", 49)
    ]

    private let studentViewModel = InjectorUtils.provideStudentMealViewModel()

    private let dormViewModels = DormMealType.allCases.map { InjectorUtils.provideDormMealViewModel(type: $0) }

    // 기숙사 탭을 보고 있을 때만 값이 있다
    private var selectedDormViewModel: DormMealViewModel?

    init() {
        super.init(navTitle: "식단표", tabTitles: Self.studentPages.map { $0.title } + DormMealType.allCases.map { $0.title })
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        studentViewModel.$mealList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.tableView.reloadData()
            }
            .store(in: &cancellables)
        studentViewModel.$message
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in
                self?.showToastIfNeeded(message)
            }
            .store(in: &cancellables)
        for dormViewModel in dormViewModels {
            dormViewModel.$mealList
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in
                    self?.tableView.reloadData()
                }
                .store(in: &cancellables)
            dormViewModel.$message
                .receive(on: DispatchQueue.main)
                .sink { [weak self] message in
                    self?.showToastIfNeeded(message)
                }
                .store(in: &cancellables)
        }
    }

    override func didSelectTab(_ index: Int) {
        if index >= Self.studentPages.count {
            let dormViewModel = dormViewModels[index - Self.studentPages.count]

            selectedDormViewModel = dormViewModel
            dormViewModel.fetchMealList()
        } else {
            selectedDormViewModel = nil
            studentViewModel.fetchMealList(id: Self.studentPages[index].id)
        }
        tableView.reloadData()
    }

    // 아침/점심/저녁 3섹션 (기숙사 응답이 3건이 아니면 단일 섹션)
    private func hasMealTimeSections(_ dormViewModel: DormMealViewModel) -> Bool {
        return dormViewModel.mealList.count == 3
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        if let dormViewModel = selectedDormViewModel {
            return hasMealTimeSections(dormViewModel) ? 3 : 1
        }
        return studentViewModel.mealList.isEmpty ? 0 : 3
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if let dormViewModel = selectedDormViewModel {
            return hasMealTimeSections(dormViewModel) ? ["아침", "점심", "저녁"][section] : nil
        }
        return ["아침", "점심", "저녁"][section]
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if let dormViewModel = selectedDormViewModel {
            return hasMealTimeSections(dormViewModel) ? 1 : dormViewModel.mealList.count
        }
        return sectionMeals(section).count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = dequeueSubtitleCell()

        cell.selectionStyle = .none
        cell.textLabel?.font = .systemFont(ofSize: 14)
        cell.textLabel?.numberOfLines = 0
        cell.detailTextLabel?.text = nil
        if let dormViewModel = selectedDormViewModel {
            cell.textLabel?.text = hasMealTimeSections(dormViewModel) ? dormViewModel.mealList[indexPath.section] : dormViewModel.mealList[indexPath.row]
        } else {
            cell.textLabel?.text = sectionMeals(indexPath.section)[indexPath.row]
        }
        return cell
    }

    private func sectionMeals(_ section: Int) -> [String] {
        let key = [MealRepository.KEY_BREAKFAST, MealRepository.KEY_LAUNCH, MealRepository.KEY_DINNER][section]

        return studentViewModel.mealList.filter { $0.key == key }.map { $0.value }
    }
}

// MARK: - 프로필 (Android의 ProfileActivity 대응 — 조회 전용, 이미지 변경/동기화는 LMS 폐쇄로 미지원)

class ProfileViewController: UIViewController {
    private let scrollView = UIScrollView()

    private let profileImageView = UIImageView()

    private let cardView = UIView()

    private let cardStackView = UIStackView()

    private let activityIndicatorView = UIActivityIndicatorView(style: .large)

    private let departmentSwitch = UISwitch()

    private let userNumberSwitch = UISwitch()

    private let viewModel = InjectorUtils.provideProfileViewModel()

    private lazy var applyButton = UIBarButtonItem(title: "적용", style: .plain, target: self, action: #selector(applyClick))

    private lazy var imagePicker = ImagePicker(viewController: self) { [weak self] image in
        self?.viewModel.setImage(image)
    }

    private var cancellables = Set<AnyCancellable>()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "프로필"
        // Android activity_profile: #EEEEEE 배경 + 흰 정보 카드 + 카드 위에 겹치는 프로필 이미지
        view.backgroundColor = .profileBg
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = .systemBackground
        cardStackView.translatesAutoresizingMaskIntoConstraints = false
        cardStackView.axis = .vertical
        profileImageView.translatesAutoresizingMaskIntoConstraints = false
        profileImageView.contentMode = .scaleAspectFill
        profileImageView.clipsToBounds = true
        profileImageView.layer.cornerRadius = 50
        profileImageView.backgroundColor = .systemGray5
        profileImageView.isUserInteractionEnabled = true
        profileImageView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(profileImageClick)))
        departmentSwitch.onTintColor = .colorPrimary
        departmentSwitch.addTarget(self, action: #selector(departmentSwitchChange), for: .valueChanged)
        userNumberSwitch.onTintColor = .colorPrimary
        userNumberSwitch.addTarget(self, action: #selector(userNumberSwitchChange), for: .valueChanged)
        activityIndicatorView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        view.addSubview(activityIndicatorView)
        scrollView.addSubview(cardView)
        scrollView.addSubview(profileImageView)
        cardView.addSubview(cardStackView)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            profileImageView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 20),
            profileImageView.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
            profileImageView.widthAnchor.constraint(equalToConstant: 100),
            profileImageView.heightAnchor.constraint(equalToConstant: 100),
            cardView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 70),
            cardView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            cardView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -20),
            cardStackView.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 60),
            cardStackView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 20),
            cardStackView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -20),
            cardStackView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -20),
            activityIndicatorView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicatorView.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
        observeViewModel()
    }

    private func observeViewModel() {
        viewModel.$user
            .receive(on: DispatchQueue.main)
            .sink { [weak self] user in
                self?.bind(user)
            }
            .store(in: &cancellables)
        // 고른 사진은 적용하기 전까지 미리보기로만 보인다
        viewModel.$image
            .receive(on: DispatchQueue.main)
            .sink { [weak self] image in
                if let image = image {
                    self?.profileImageView.image = image
                }
                self?.navigationItem.rightBarButtonItem = image != nil ? self?.applyButton : nil
            }
            .store(in: &cancellables)
        viewModel.$visibility
            .receive(on: DispatchQueue.main)
            .sink { [weak self] visibility in
                self?.departmentSwitch.isEnabled = visibility != nil
                self?.departmentSwitch.setOn(visibility?.isDepartmentPublic == true, animated: true)
                self?.userNumberSwitch.isEnabled = visibility != nil
                self?.userNumberSwitch.setOn(visibility?.isUserNumberPublic == true, animated: true)
            }
            .store(in: &cancellables)
        viewModel.$isLoading
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isLoading in
                self?.view.isUserInteractionEnabled = !isLoading
                self?.applyButton.isEnabled = !isLoading
                if isLoading {
                    self?.activityIndicatorView.startAnimating()
                } else {
                    self?.activityIndicatorView.stopAnimating()
                }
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

    private func bind(_ user: User?) {
        if viewModel.image == nil, let uid = user?.uid {
            profileImageView.loadImage(EndPoint.USER_IMAGE.replacingOccurrences(of: "{UID}", with: uid), placeholder: UIImage(named: "user_image_view_circle"))
        }
        cardStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        cardStackView.addArrangedSubview(makeInfoRow(label: "아이디", value: user?.userId))
        cardStackView.addArrangedSubview(makeRowDivider())
        cardStackView.addArrangedSubview(makeInfoRow(label: "캠퍼스", value: user?.campus))
        cardStackView.addArrangedSubview(makeCaption("기본 정보"))
        cardStackView.addArrangedSubview(makeInfoRow(label: "이름", value: user?.name))
        cardStackView.addArrangedSubview(makeRowDivider())
        cardStackView.addArrangedSubview(makeInfoRow(label: "소속", value: user?.department))
        cardStackView.addArrangedSubview(makeRowDivider())
        cardStackView.addArrangedSubview(makeInfoRow(label: "학번", value: user?.number))
        cardStackView.addArrangedSubview(makeRowDivider())
        cardStackView.addArrangedSubview(makeInfoRow(label: "학년", value: user?.grade))
        cardStackView.addArrangedSubview(makeCaption("추가 정보"))
        cardStackView.addArrangedSubview(makeInfoRow(label: "이메일", value: user?.email))
        cardStackView.addArrangedSubview(makeRowDivider())
        cardStackView.addArrangedSubview(makeInfoRow(label: "연락처", value: user?.phoneNumber))
        cardStackView.addArrangedSubview(makeCaption("멤버 정보 공개 설정"))
        cardStackView.addArrangedSubview(makeSwitchRow(label: "학과 공개", switchView: departmentSwitch))
        cardStackView.addArrangedSubview(makeRowDivider())
        cardStackView.addArrangedSubview(makeSwitchRow(label: "학번 공개", switchView: userNumberSwitch))
        cardStackView.addArrangedSubview(makeDescription("소모임의 멤버 정보 창에서 다른 사람에게 보여줄지 정합니다. 학번은 입학년도만 보이며(예: 21학번), 내 프로필에는 항상 표시됩니다."))
        cardStackView.setCustomSpacing(20, after: cardStackView.arrangedSubviews[cardStackView.arrangedSubviews.count - 1])
        cardStackView.addArrangedSubview(makeSyncButton())
    }

    @objc private func profileImageClick() {
        imagePicker.show(title: "프로필 이미지 변경", sourceView: profileImageView)
    }

    @objc private func applyClick() {
        viewModel.uploadImage()
    }

    @objc private func departmentSwitchChange() {
        viewModel.setDepartmentPublic(departmentSwitch.isOn)
    }

    @objc private func userNumberSwitchChange() {
        viewModel.setUserNumberPublic(userNumberSwitch.isOn)
    }

    @objc private func syncClick() {
        viewModel.sync()
    }

    // Android b_sync 대응 — 학교에서 정보를 다시 받아온다
    private func makeSyncButton() -> UIView {
        let button = UIButton(type: .system)

        button.setTitle("동기화", for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = .boldSystemFont(ofSize: 15)
        button.backgroundColor = .colorPrimary
        button.layer.cornerRadius = 4
        button.heightAnchor.constraint(equalToConstant: 44).isActive = true
        button.addTarget(self, action: #selector(syncClick), for: .touchUpInside)
        return button
    }

    private func makeInfoRow(label: String, value: String?) -> UIView {
        let row = UIView()
        let labelView = UILabel()
        let valueView = UILabel()

        row.translatesAutoresizingMaskIntoConstraints = false
        labelView.translatesAutoresizingMaskIntoConstraints = false
        labelView.font = .systemFont(ofSize: 13)
        labelView.textColor = .secondaryLabel
        labelView.text = label
        valueView.translatesAutoresizingMaskIntoConstraints = false
        valueView.font = .systemFont(ofSize: 14)
        valueView.text = value
        row.addSubview(labelView)
        row.addSubview(valueView)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 35),
            labelView.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            labelView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            labelView.widthAnchor.constraint(equalToConstant: 80),
            valueView.leadingAnchor.constraint(equalTo: labelView.trailingAnchor),
            valueView.trailingAnchor.constraint(lessThanOrEqualTo: row.trailingAnchor),
            valueView.centerYAnchor.constraint(equalTo: row.centerYAnchor)
        ])
        return row
    }

    private func makeSwitchRow(label: String, switchView: UISwitch) -> UIView {
        let labelView = UILabel()
        let row = UIStackView(arrangedSubviews: [labelView, switchView])

        labelView.font = .systemFont(ofSize: 14)
        labelView.text = label
        switchView.accessibilityLabel = label
        row.alignment = .center
        row.heightAnchor.constraint(equalToConstant: 44).isActive = true
        return row
    }

    private func makeDescription(_ text: String) -> UIView {
        let label = UILabel()

        label.font = .systemFont(ofSize: 12)
        label.textColor = .secondaryLabel
        label.numberOfLines = 0
        label.text = text
        return label
    }

    private func makeCaption(_ text: String) -> UIView {
        let row = UIView()
        let label = UILabel()

        row.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .boldSystemFont(ofSize: 14)
        label.text = text
        row.addSubview(label)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 40),
            label.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            label.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -4)
        ])
        return row
    }

    private func makeRowDivider() -> UIView {
        let divider = UIView()

        divider.translatesAutoresizingMaskIntoConstraints = false
        divider.backgroundColor = .systemGray5
        divider.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        return divider
    }
}
