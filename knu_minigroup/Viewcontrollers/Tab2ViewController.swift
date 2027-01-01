//
//  Tab2ViewController.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2020/12/03.
//  Copyright © 2020 홍희표. All rights reserved.
//
//  일정 탭 — 그룹 일정과 학사일정 (Android의 Tab2Fragment 대응)
//  UITableView의 iOS 15 상단 여백 문제를 피해 Tab1과 동일한 UICollectionView 구성 사용
//

import UIKit
import Combine

class Tab2ViewController: TabViewController, UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    @IBOutlet weak var collectionView: UICollectionView!

    var groupKey = ""

    var isAdmin = false

    // 상단 헤더를 접는다 (Android의 appbarLayoutCollapse 대응)
    var onHeaderCollapse: (() -> Void)?

    private var viewModel: Tab2ViewModel!

    private var cancellables = Set<AnyCancellable>()

    override var contentScrollView: UIScrollView? {
        return collectionView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        viewModel = InjectorUtils.provideTab2ViewModel(groupKey: groupKey, isAdmin: isAdmin)
        collectionView.delegate = self
        collectionView.dataSource = self
        collectionView.contentInsetAdjustmentBehavior = .never

        collectionView.register(CalendarCollectionViewCell.self, forCellWithReuseIdentifier: "calendarCell")
        collectionView.register(ScheduleCollectionViewCell.self, forCellWithReuseIdentifier: "scheduleCell")
        observeViewModel()
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        collectionView?.collectionViewLayout.invalidateLayout()
    }

    // 등록 화면에서 돌아왔을 때 (Android의 onCreateScheduleActivityResult 대응)
    func onScheduleCreated(_ startDate: String) {
        viewModel?.selectMonth(startDate)
    }

    private func observeViewModel() {
        // Android Tab2Fragment처럼 calendar 관찰 → 해당 월 학사일정 요청 (최초 구독 시에도 1회 발화)
        viewModel.$calendar
            .receive(on: DispatchQueue.main)
            .sink { [weak self] calendar in
                self?.viewModel.fetchDataTask(calendar)
                self?.collectionView.reloadData()
            }
            .store(in: &cancellables)
        viewModel.$itemList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.collectionView.reloadData()
            }
            .store(in: &cancellables)
        viewModel.$selectedDate
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.collectionView.reloadData()
                self?.scrollToSelectedSchedule()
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

    private func isOnSelectedDate(_ item: [String: String]) -> Bool {
        return viewModel.selectedDate.map { DateUtil.isBetween($0, startDate: item["startDate"], endDate: item["endDate"]) } ?? false
    }

    // 고른 날짜가 포함된 첫 일정이 화면에 보이지 않을 때만, 달력이 최대한 남도록 보일 만큼만 스크롤한다
    private func scrollToSelectedSchedule() {
        collectionView.layoutIfNeeded()
        if let index = viewModel.itemList.firstIndex(where: isOnSelectedDate),
           let frame = collectionView.layoutAttributesForItem(at: IndexPath(item: index, section: 0))?.frame {
            // 추가 버튼(FAB)에 가리지 않게 아래에 여백을 둔다
            let targetRect = CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height + 80)
                .intersection(CGRect(origin: .zero, size: collectionView.contentSize))

            if !collectionView.bounds.contains(targetRect) {
                // 헤더를 접으면 목록이 길어지므로 먼저 접고 남은 만큼 스크롤한다
                onHeaderCollapse?()
                collectionView.scrollRectToVisible(targetRect, animated: true)
            }
        }
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return viewModel.itemList.count
    }

    // 첫 행은 캘린더 (Android CalendarAdapter의 TYPE_CALENDAR 대응 — itemList[0]은 빈 placeholder)
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        if indexPath.item == 0 {
            guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "calendarCell", for: indexPath) as? CalendarCollectionViewCell else {
                fatalError()
            }
            cell.onPrevClick = { [weak self] in
                self?.viewModel.previousMonth()
            }
            cell.onNextClick = { [weak self] in
                self?.viewModel.nextMonth()
            }
            cell.onDayClick = { [weak self] date in
                self?.viewModel.selectDate(date)
            }
            cell.bind(viewModel.calendar, scheduleList: viewModel.itemList, selectedDate: viewModel.selectedDate)
            return cell
        }
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "scheduleCell", for: indexPath) as? ScheduleCollectionViewCell else {
            fatalError()
        }
        let item = viewModel.itemList[indexPath.item]

        cell.bind(item, isOnSelectedDate: isOnSelectedDate(item))
        return cell
    }

    // 내가 등록했거나 그룹장이면 길게 눌러 삭제할 수 있다
    func collectionView(_ collectionView: UICollectionView, contextMenuConfigurationForItemAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration? {
        let item = viewModel.itemList[indexPath.item]

        if viewModel.canRemove(item) {
            return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
                UIMenu(title: "", children: [
                    UIAction(title: "일정 삭제", image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
                        self?.viewModel.removeSchedule(item)
                    }
                ])
            }
        } else {
            return nil
        }
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = collectionView.frame.width

        // Android header_calendar: ExtendedCalendarView 높이 266dp
        if indexPath.item == 0 {
            return CGSize(width: width, height: 266)
        }
        return CGSize(width: width, height: ScheduleCollectionViewCell.height(for: viewModel.itemList[indexPath.item], width: width))
    }
}

// Android schedule_item 대응 — 일정 행 (왼쪽 날짜 1 : 오른쪽 내용 2, 그룹 일정이면 내용 아래에 등록한 사람)
class ScheduleCollectionViewCell: UICollectionViewCell {
    private let dateLabel = UILabel()

    private let contentLabel = UILabel()

    private let authorLabel = UILabel()

    private static let dateFont = UIFont.systemFont(ofSize: 14)

    private static let contentFont = UIFont.systemFont(ofSize: 18)

    private static let authorFont = UIFont.systemFont(ofSize: 12)

    private static let verticalPadding: CGFloat = 10

    private static let datePadding: CGFloat = 3

    private static let contentPadding: CGFloat = 5

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        let textStackView = UIStackView(arrangedSubviews: [contentLabel, authorLabel])

        dateLabel.translatesAutoresizingMaskIntoConstraints = false
        dateLabel.font = Self.dateFont
        dateLabel.textColor = .secondaryLabel
        dateLabel.textAlignment = .center
        dateLabel.numberOfLines = 0
        contentLabel.font = Self.contentFont
        contentLabel.numberOfLines = 0
        authorLabel.font = Self.authorFont
        authorLabel.textColor = .colorPrimary
        authorLabel.numberOfLines = 0
        textStackView.translatesAutoresizingMaskIntoConstraints = false
        textStackView.axis = .vertical
        contentView.addSubview(dateLabel)
        contentView.addSubview(textStackView)
        NSLayoutConstraint.activate([
            dateLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: Self.datePadding),
            dateLabel.widthAnchor.constraint(equalTo: contentView.widthAnchor, multiplier: 1.0 / 3.0, constant: -Self.datePadding * 2),
            dateLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            textStackView.leadingAnchor.constraint(equalTo: dateLabel.trailingAnchor, constant: Self.datePadding + Self.contentPadding),
            textStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -Self.contentPadding),
            textStackView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
    }

    // 달력에서 고른 날짜가 포함된 일정이면 배경을 칠해 강조한다
    func bind(_ item: [String: String], isOnSelectedDate: Bool) {
        contentView.backgroundColor = isOnSelectedDate ? UIColor.colorPrimary.withAlphaComponent(0.15) : .clear
        dateLabel.text = item["날짜"]
        contentLabel.text = item["내용"]
        authorLabel.text = Self.authorText(for: item)
        authorLabel.isHidden = authorLabel.text == nil
    }

    // key는 그룹 일정에만 있다
    private static func authorText(for item: [String: String]) -> String? {
        return item["key"] != nil ? "그룹 일정 · \(item["name"] ?? "")" : nil
    }

    // sizeForItemAt에서 사용 — 셀 레이아웃과 동일 수치 유지
    static func height(for item: [String: String], width: CGFloat) -> CGFloat {
        let contentWidth = width * 2 / 3 - contentPadding * 2
        let dateHeight = textHeight(item["날짜"], font: dateFont, width: width / 3 - datePadding * 2)
        let contentHeight = textHeight(item["내용"], font: contentFont, width: contentWidth) + textHeight(authorText(for: item), font: authorFont, width: contentWidth)

        return max(dateHeight, contentHeight) + verticalPadding * 2
    }

    private static func textHeight(_ text: String?, font: UIFont, width: CGFloat) -> CGFloat {
        if let text = text, !text.isEmpty {
            return ceil((text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil).height)
        } else {
            return 0
        }
    }
}

// Android calendar.ExtendedCalendarView 대응 — 월 이동 바 + 요일/날짜 7열 그리드
class CalendarCollectionViewCell: UICollectionViewCell {
    var onPrevClick: (() -> Void)?

    var onNextClick: (() -> Void)?

    // 누른 날짜(yyyy-MM-dd)를 넘긴다
    var onDayClick: ((String) -> Void)?

    private var components = DateComponents()

    private let monthLabel = UILabel()

    private let prevButton = UIButton(type: .system)

    private let nextButton = UIButton(type: .system)

    private let gridStackView = UIStackView()

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()

        // Android: "2026 " + getDisplayName(MONTH, LONG) — ko 로케일이면 "2026 7월"
        // 앱에 한국어 리소스가 없어 기본 로케일은 영어가 되므로 Android처럼 기기 언어를 직접 쓴다
        formatter.locale = Locale(identifier: Locale.preferredLanguages.first ?? "ko_KR")
        formatter.dateFormat = "yyyy MMMM"
        return formatter
    }()

    // Android calendar_view 치수 — 주 수와 상관없이 행 높이가 고정이고 남는 공간은 달력 아래에 둔다
    private static let monthBarHeight: CGFloat = 36

    private static let weekRowHeight: CGFloat = 19

    private static let dayRowHeight: CGFloat = 34

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        let chevronConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)

        // 월 이동 바: 빨간 chevron(ic_navigate_before/next_red_36dp 대응) + 월 라벨 20pt
        prevButton.translatesAutoresizingMaskIntoConstraints = false
        prevButton.setImage(UIImage(systemName: "chevron.left", withConfiguration: chevronConfiguration), for: .normal)
        prevButton.tintColor = .red
        prevButton.addTarget(self, action: #selector(prevButtonTapped), for: .touchUpInside)
        nextButton.translatesAutoresizingMaskIntoConstraints = false
        nextButton.setImage(UIImage(systemName: "chevron.right", withConfiguration: chevronConfiguration), for: .normal)
        nextButton.tintColor = .red
        nextButton.addTarget(self, action: #selector(nextButtonTapped), for: .touchUpInside)
        monthLabel.translatesAutoresizingMaskIntoConstraints = false
        monthLabel.font = .systemFont(ofSize: 20)
        monthLabel.textColor = .secondaryLabel
        monthLabel.textAlignment = .center
        gridStackView.translatesAutoresizingMaskIntoConstraints = false
        gridStackView.axis = .vertical
        contentView.addSubview(prevButton)
        contentView.addSubview(monthLabel)
        contentView.addSubview(nextButton)
        contentView.addSubview(gridStackView)
        NSLayoutConstraint.activate([
            monthLabel.centerYAnchor.constraint(equalTo: contentView.topAnchor, constant: Self.monthBarHeight / 2),
            monthLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            prevButton.centerYAnchor.constraint(equalTo: monthLabel.centerYAnchor),
            prevButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 64),
            prevButton.widthAnchor.constraint(equalToConstant: 36),
            prevButton.heightAnchor.constraint(equalToConstant: 36),
            nextButton.centerYAnchor.constraint(equalTo: monthLabel.centerYAnchor),
            nextButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -64),
            nextButton.widthAnchor.constraint(equalToConstant: 36),
            nextButton.heightAnchor.constraint(equalToConstant: 36),
            gridStackView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: Self.monthBarHeight),
            gridStackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            gridStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor)
        ])
    }

    @objc private func prevButtonTapped() {
        onPrevClick?()
    }

    @objc private func nextButtonTapped() {
        onNextClick?()
    }

    @objc private func dayTapped(_ gestureRecognizer: UITapGestureRecognizer) {
        if let year = components.year, let month = components.month, let day = gestureRecognizer.view?.tag {
            onDayClick?(String(format: "%d-%02d-%02d", year, month, day))
        }
    }

    func bind(_ components: DateComponents, scheduleList: [[String: String]], selectedDate: String?) {
        guard let year = components.year, let month = components.month else {
            return
        }
        self.components = components
        var firstDayComponents = DateComponents()

        firstDayComponents.year = year
        firstDayComponents.month = month
        firstDayComponents.day = 1
        let calendar = Calendar.current

        guard let firstDate = calendar.date(from: firstDayComponents) else {
            return
        }
        let leadingBlankCount = calendar.component(.weekday, from: firstDate) - 1 // 일요일 시작
        let dayCount = calendar.range(of: .day, in: .month, for: firstDate)?.count ?? 30
        let today = calendar.dateComponents([.year, .month, .day], from: Date())

        monthLabel.text = Self.monthFormatter.string(from: firstDate)
        gridStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        gridStackView.addArrangedSubview(makeWeekRow(["일", "월", "화", "수", "목", "금", "토"].map(makeDayOfWeekLabel), height: Self.weekRowHeight))
        var dayCells = (0..<leadingBlankCount).map { _ in makeDayCell(nil, isToday: false) }

        for day in 1...dayCount {
            let isToday = today.year == year && today.month == month && today.day == day
            let date = String(format: "%d-%02d-%02d", year, month, day)
            let schedules = scheduleList.filter { DateUtil.isBetween(date, startDate: $0["startDate"], endDate: $0["endDate"]) }

            // key는 그룹 일정에만 있다
            dayCells.append(makeDayCell(day, isToday: isToday, isSelected: date == selectedDate, hasGroupSchedule: schedules.contains { $0["key"] != nil }, hasAcademicSchedule: schedules.contains { $0["key"] == nil }))
        }
        while dayCells.count % 7 != 0 {
            dayCells.append(makeDayCell(nil, isToday: false))
        }
        for weekStart in stride(from: 0, to: dayCells.count, by: 7) {
            gridStackView.addArrangedSubview(makeWeekRow(Array(dayCells[weekStart..<weekStart + 7]), height: Self.dayRowHeight))
        }
    }

    private func makeWeekRow(_ views: [UIView], height: CGFloat) -> UIStackView {
        let row = UIStackView(arrangedSubviews: views)

        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 1
        row.heightAnchor.constraint(equalToConstant: height).isActive = true
        return row
    }

    private func makeDayOfWeekLabel(_ text: String) -> UILabel {
        let label = UILabel()

        label.text = text
        label.font = .systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        return label
    }

    // Android calendar_day_item 대응 — 오늘이면 회색(#CBCBCB) 원(calendar_today) 배경, 일정이 있으면 숫자 아래에 점(그룹 일정은 빨강, 학사일정은 파랑)
    private func makeDayCell(_ day: Int?, isToday: Bool, isSelected: Bool = false, hasGroupSchedule: Bool = false, hasAcademicSchedule: Bool = false) -> UIView {
        let container = UIView()
        let label = UILabel()
        let dotStackView = UIStackView()

        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = day.map(String.init)
        label.font = .systemFont(ofSize: 14)
        label.textAlignment = .center
        label.layer.cornerRadius = 15
        label.clipsToBounds = true
        if isSelected {
            label.backgroundColor = UIColor(red: 64/255, green: 56/255, blue: 56/255, alpha: 1) // Android calendar_day_selected #403838
            label.textColor = .white
        } else if isToday {
            label.backgroundColor = UIColor(white: 203/255, alpha: 1) // #CBCBCB
        }
        if let day = day {
            container.tag = day
            container.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(dayTapped(_:))))
        }
        dotStackView.translatesAutoresizingMaskIntoConstraints = false
        dotStackView.spacing = 2
        if hasGroupSchedule {
            dotStackView.addArrangedSubview(makeDot(.systemRed))
        }
        if hasAcademicSchedule {
            dotStackView.addArrangedSubview(makeDot(.systemBlue))
        }
        container.addSubview(label)
        container.addSubview(dotStackView)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            label.widthAnchor.constraint(equalToConstant: 30),
            label.heightAnchor.constraint(equalToConstant: 30),
            dotStackView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            dotStackView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        return container
    }

    private func makeDot(_ color: UIColor) -> UIView {
        let dot = UIView()

        dot.backgroundColor = color
        dot.layer.cornerRadius = 2.5
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 5),
            dot.heightAnchor.constraint(equalToConstant: 5)
        ])
        return dot
    }
}
