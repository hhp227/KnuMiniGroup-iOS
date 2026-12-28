//
//  ChatViewController.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2021/06/04.
//  Copyright © 2021 홍희표. All rights reserved.
//
//  그룹 채팅 (Android의 ChatActivity 대응)
//

import UIKit
import Combine

class ChatViewController: UIViewController, UITableViewDelegate, UITableViewDataSource {
    @IBOutlet weak var toolbarBottomConstraint: NSLayoutConstraint!

    @IBOutlet weak var toolbarView: UIView!

    @IBOutlet weak var sendButton: UIButton!

    var receiver = ""

    var isGroupChat = true

    // 1:1 채팅 진입 시 상대 이름 (Android ChatActivity의 chat_nm 대응)
    var chatName: String?

    private var viewModel: ChatViewModel!

    private var cancellables = Set<AnyCancellable>()

    private let tableView = UITableView()

    private let inputTextField = UITextField()

    private let jumpToBottomButton = UIButton(type: .system)

    private static let jumpToBottomItemThreshold = 4

    // 이보다 멀리 있으면 마지막 근처까지 먼저 건너뛴 뒤 부드럽게 내려간다
    private static let smoothScrollItemCount = 20

    private var isJumpToBottomVisible = false

    private var isJumpingToBottom = false

    // reloadData 후에도 읽던 위치가 흔들리지 않도록 실제 행 높이를 기억해 추정 높이로 쓴다
    private var rowHeights = [String: CGFloat]()

    // 스크롤 위치 판단용 — 직전 렌더링 시점의 목록 상태
    private var renderedFirstKey: String?

    private var renderedLastKey: String?

    private var renderedCount = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        viewModel = ChatViewModel(receiver: receiver, isGroupChat: isGroupChat)
        title = chatName ?? "채팅"
        navigationItem.rightBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "ellipsis"), style: .plain, target: self, action: #selector(reportMenuClick))

        setupViews()
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillChangeFrame), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(willEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(didEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapGestureHandler)))
        observeViewModel()
        viewModel.fetchMessageList()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        viewModel.enterChatRoom()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        viewModel.leaveChatRoom()
    }

    private func setupViews() {
        // Android activity_chat: 캔버스 #F4FAFF, 말풍선 셀
        view.backgroundColor = .chatCanvas
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.separatorStyle = .none
        tableView.backgroundColor = .chatCanvas
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60

        tableView.register(ChatMessageTableViewCell.self, forCellReuseIdentifier: "messageCell")
        view.insertSubview(tableView, belowSubview: toolbarView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: toolbarView.topAnchor)
        ])
        // 툴바에 입력 필드 추가 (스토리보드 툴바 내 텍스트필드가 아웃렛 연결되어 있지 않아 코드로 구성)
        // Android 입력바: borderless EditText, 텍스트 #626262
        inputTextField.translatesAutoresizingMaskIntoConstraints = false
        inputTextField.placeholder = "메시지를 입력하세요."
        inputTextField.borderStyle = .none
        inputTextField.textColor = .chatInputText
        inputTextField.addTarget(self, action: #selector(textFieldDidChange), for: .editingChanged)
        toolbarView.addSubview(inputTextField)
        NSLayoutConstraint.activate([
            inputTextField.leadingAnchor.constraint(equalTo: toolbarView.leadingAnchor, constant: 10),
            inputTextField.centerYAnchor.constraint(equalTo: toolbarView.centerYAnchor),
            inputTextField.trailingAnchor.constraint(equalTo: toolbarView.trailingAnchor, constant: -72)
        ])
        updateSendButtonState()
        setupJumpToBottomButton()
    }

    private func setupJumpToBottomButton() {
        jumpToBottomButton.translatesAutoresizingMaskIntoConstraints = false
        jumpToBottomButton.setImage(UIImage(systemName: "arrow.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)), for: .normal)
        jumpToBottomButton.setTitle(" 아래로 이동", for: .normal)
        jumpToBottomButton.titleLabel?.font = .boldSystemFont(ofSize: 14)
        jumpToBottomButton.tintColor = .colorPrimary
        jumpToBottomButton.backgroundColor = .white
        jumpToBottomButton.layer.cornerRadius = 18
        jumpToBottomButton.layer.shadowColor = UIColor.black.cgColor
        jumpToBottomButton.layer.shadowOpacity = 0.25
        jumpToBottomButton.layer.shadowRadius = 3
        jumpToBottomButton.layer.shadowOffset = CGSize(width: 0, height: 1)
        jumpToBottomButton.alpha = 0
        jumpToBottomButton.isHidden = true
        jumpToBottomButton.addTarget(self, action: #selector(jumpToBottomClick), for: .touchUpInside)
        view.insertSubview(jumpToBottomButton, aboveSubview: tableView)
        NSLayoutConstraint.activate([
            jumpToBottomButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            jumpToBottomButton.bottomAnchor.constraint(equalTo: toolbarView.topAnchor, constant: -16),
            jumpToBottomButton.widthAnchor.constraint(equalToConstant: 128),
            jumpToBottomButton.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    // 최신 메시지에서 멀어졌을 때만 버튼을 보인다 — 아래에 메시지가 5개 이상 남았거나 화면 높이보다 더 올라간 경우
    private func updateJumpToBottomButton() {
        let lastVisibleRow = tableView.indexPathsForVisibleRows?.last?.row ?? viewModel.messageItemList.count - 1
        let itemsBelow = viewModel.messageItemList.count - 1 - lastVisibleRow
        let remainingHeight = tableView.contentSize.height - tableView.contentOffset.y - tableView.bounds.height
        let isVisible = itemsBelow > 0 && (itemsBelow > Self.jumpToBottomItemThreshold || remainingHeight > tableView.bounds.height)

        guard isVisible != isJumpToBottomVisible else {
            return
        }
        isJumpToBottomVisible = isVisible
        jumpToBottomButton.isHidden = false
        UIView.animate(withDuration: 0.2, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: {
            self.jumpToBottomButton.alpha = isVisible ? 1 : 0
        }, completion: { _ in
            self.jumpToBottomButton.isHidden = !self.isJumpToBottomVisible
        })
    }

    @objc private func jumpToBottomClick() {
        let lastRow = viewModel.messageItemList.count - 1

        guard lastRow >= 0 else {
            return
        }
        if let lastVisibleRow = tableView.indexPathsForVisibleRows?.last?.row, lastRow - lastVisibleRow > Self.smoothScrollItemCount {
            tableView.scrollToRow(at: IndexPath(row: lastRow - Self.smoothScrollItemCount, section: 0), at: .bottom, animated: false)
            tableView.layoutIfNeeded()
        }
        isJumpingToBottom = true
        tableView.scrollToRow(at: IndexPath(row: lastRow, section: 0), at: .bottom, animated: true)
    }

    // 추정 높이 오차로 덜 내려갔을 수 있어 애니메이션이 끝나면 끝까지 맞춘다
    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        guard isJumpingToBottom else {
            return
        }
        isJumpingToBottom = false
        if !viewModel.messageItemList.isEmpty {
            tableView.scrollToRow(at: IndexPath(row: viewModel.messageItemList.count - 1, section: 0), at: .bottom, animated: false)
        }
    }

    // 내려가는 도중 사용자가 직접 스크롤하면 그 위치를 존중한다
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        isJumpingToBottom = false
    }

    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        if viewModel.messageItemList.indices.contains(indexPath.row) {
            rowHeights[viewModel.messageItemList[indexPath.row].key] = cell.bounds.height
            updateUnreadCount(cell, row: indexPath.row)
        }
    }

    private func updateUnreadCount(_ cell: UITableViewCell, row: Int) {
        let entry = viewModel.messageItemList[row]

        (cell as? ChatMessageTableViewCell)?.setUnreadCount(viewModel.unreadCount(key: entry.key, messageItem: entry.value))
    }

    func tableView(_ tableView: UITableView, estimatedHeightForRowAt indexPath: IndexPath) -> CGFloat {
        guard viewModel.messageItemList.indices.contains(indexPath.row) else {
            return tableView.estimatedRowHeight
        }
        return rowHeights[viewModel.messageItemList[indexPath.row].key] ?? tableView.estimatedRowHeight
    }

    @objc private func textFieldDidChange() {
        updateSendButtonState()
    }

    // 게시글 상세 댓글 전송 버튼과 동일 스타일 (UIButton.applySendButtonStyle 공용)
    private func updateSendButtonState() {
        let hasText = !(inputTextField.text ?? "").isEmpty

        sendButton.applySendButtonStyle(hasText: hasText)
    }

    private func observeViewModel() {
        viewModel.$messageItemList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] messageItemList in
                guard let self = self else {
                    return
                }
                self.tableView.reloadData()
                if !messageItemList.isEmpty, messageItemList.last?.key != self.renderedLastKey {
                    // 최초 로드/신규 메시지: 맨 아래로. 지난 메시지를 읽는 중이면 내가 보낸 메시지일 때만 내려간다
                    if !self.isJumpToBottomVisible || messageItemList.last?.value.from == self.viewModel.user?.uid {
                        self.tableView.scrollToRow(at: IndexPath(row: messageItemList.count - 1, section: 0), at: .bottom, animated: false)
                    }
                } else if self.renderedCount > 0, messageItemList.first?.key != self.renderedFirstKey, messageItemList.count > self.renderedCount {
                    // 이전 페이지 로드: 기존 첫 메시지가 화면 위치를 유지하도록
                    self.tableView.scrollToRow(at: IndexPath(row: messageItemList.count - self.renderedCount, section: 0), at: .top, animated: false)
                }
                self.renderedFirstKey = messageItemList.first?.key
                self.renderedLastKey = messageItemList.last?.key
                self.renderedCount = messageItemList.count
                self.updateJumpToBottomButton()
            }
            .store(in: &cancellables)
        // 행 높이는 그대로이므로 보이는 셀의 숫자만 바꾼다. 나머지는 화면에 나올 때(willDisplay) 채운다
        viewModel.$readStatus
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                if let self = self {
                    for indexPath in self.tableView.indexPathsForVisibleRows ?? [] where self.viewModel.messageItemList.indices.contains(indexPath.row) {
                        if let cell = self.tableView.cellForRow(at: indexPath) {
                            self.updateUnreadCount(cell, row: indexPath.row)
                        }
                    }
                }
            }
            .store(in: &cancellables)
        viewModel.$isLeft
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isLeft in
                if isLeft {
                    self?.navigationController?.popViewController(animated: true)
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

    @objc private func willEnterForeground() {
        viewModel.retryInitialPageIfNeeded()
        // 다른 화면에 가려져 있을 때는 채팅방을 보고 있는 것이 아니다
        if viewIfLoaded?.window != nil {
            viewModel.enterChatRoom()
        }
    }

    @objc private func didEnterBackground() {
        viewModel.leaveChatRoom()
    }

    @objc func keyboardWillChangeFrame(_ notification: Notification) {
        guard let userInfo = notification.userInfo, let endFrame = (userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else {
            return
        }
        var keyboardHeight = view.bounds.height - endFrame.origin.y

        if keyboardHeight > 0 {
            keyboardHeight -= view.safeAreaInsets.bottom
        }
        // 위로 스크롤해 과거 메시지를 읽는 중이면 위치를 유지하고, 맨 아래 근처일 때만 최신 메시지를 따라간다
        let wasNearBottom = tableView.contentOffset.y >= tableView.contentSize.height - tableView.bounds.height - 100
        let duration = userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0.25
        let curve = userInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt ?? UInt(UIView.AnimationCurve.easeInOut.rawValue)

        toolbarBottomConstraint?.constant = -(keyboardHeight)
        UIView.animate(withDuration: duration, delay: 0, options: UIView.AnimationOptions(rawValue: curve << 16)) {
            self.view.layoutIfNeeded()
            if keyboardHeight > 0, wasNearBottom, !self.viewModel.messageItemList.isEmpty {
                self.tableView.scrollToRow(at: IndexPath(row: self.viewModel.messageItemList.count - 1, section: 0), at: .bottom, animated: false)
            }
        }
    }

    // Android ChatActivity 옵션 메뉴 "신고하기" 대응
    @objc private func reportMenuClick() {
        let alert = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)

        alert.addAction(UIAlertAction(title: "신고하기", style: .destructive) { [weak self] _ in
            self?.reportChat()
        })
        // 그룹 채팅방은 그룹을 탈퇴하면 목록에서 빠지므로 1:1 채팅방에만 둔다
        if !isGroupChat {
            alert.addAction(UIAlertAction(title: "채팅방 나가기", style: .destructive) { [weak self] _ in
                self?.showLeaveAlert()
            })
        }
        alert.addAction(UIAlertAction(title: "취소", style: .cancel))
        present(alert, animated: true)
    }

    private func showLeaveAlert() {
        let alert = UIAlertController(title: "채팅방 나가기", message: "채팅방을 나가면 내 대화 내용이 모두 삭제되고 되돌릴 수 없습니다. 상대방의 대화 내용은 그대로 남습니다.", preferredStyle: .alert)

        alert.addAction(UIAlertAction(title: "취소", style: .cancel))
        alert.addAction(UIAlertAction(title: "나가기", style: .destructive) { [weak self] _ in
            self?.viewModel.deleteChatRoom()
        })
        present(alert, animated: true)
    }

    private func reportChat() {
        let chatLabel = isGroupChat ? "그룹 채팅방" : "1:1 채팅 상대"
        var details = "\(chatLabel): \(chatName ?? "") (\(receiver))\n"

        details += "신고자: \(viewModel.user?.uid ?? "")\n"
        details += "문제가 된 메시지의 내용과 보낸 시각을 사유에 함께 적어 주세요.\n"
        ReportHelper.report(from: self, target: "채팅방", details: details)
    }

    @objc func tapGestureHandler() {
        view.endEditing(true)
    }

    @IBAction func actionSend(_ sender: UIButton) {
        guard let text = inputTextField.text, !text.isEmpty else {
            return
        }
        // 보낸 메시지는 실시간 구독(childAdded)으로 목록에 반영된다
        viewModel.sendMessage(text: text)
        inputTextField.text = ""
        updateSendButtonState()
    }

    // 상단 근처 도달 시 이전 메시지 페이지 로드 (Android ChatActivity onScroll 대응)
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView.contentOffset.y < 50, !viewModel.isLoading, viewModel.hasRequestMore, !viewModel.messageItemList.isEmpty {
            viewModel.fetchMessageList()
        }
        updateJumpToBottomButton()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return viewModel.messageItemList.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "messageCell", for: indexPath) as? ChatMessageTableViewCell else {
            fatalError()
        }
        let entries = viewModel.messageItemList
        let messageItem = entries[indexPath.row].value
        let isMine = messageItem.from == PreferenceManager.shared.user?.uid
        // Android 규칙: 같은 발신자의 연속 메시지는 이름/아바타 생략 + 상단 여백 축소
        let previousItem = indexPath.row > 0 ? entries[indexPath.row - 1].value : nil
        // 그날의 첫 메시지 위에 날짜를 표시하고, 날짜가 바뀌면 이름/아바타를 다시 보여준다
        let showsDate = previousItem.map { !Calendar.current.isDate($0.date, inSameDayAs: messageItem.date) } ?? true
        let isContinuation = !showsDate && previousItem?.from == messageItem.from

        cell.configure(item: messageItem, isMine: isMine, isContinuation: isContinuation, showsDate: showsDate)
        return cell
    }
}

private extension MessageItem {
    var date: Date {
        return Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000)
    }
}

// Android message_item_left/right 대응 말풍선 셀 — 좌우 전환식 단일 클래스
class ChatMessageTableViewCell: UITableViewCell {
    private let avatarImageView = UIImageView()

    private let nameLabel = UILabel()

    private let bubbleView = UIView()

    private let messageLabel = UILabel()

    private let timeLabel = UILabel()

    private let unreadCountLabel = UILabel()

    private let dateChipView = UIView()

    private let dateLabel = UILabel()

    // 날짜 칩의 위 여백 8 + 높이 23 + 아래 여백 4
    private static let dateChipAreaHeight: CGFloat = 35

    private var topPaddingConstraint: NSLayoutConstraint!

    private var leftConstraints = [NSLayoutConstraint]()

    private var rightConstraints = [NSLayoutConstraint]()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()

        formatter.dateFormat = "a h:mm"
        return formatter
    }()

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()

        formatter.dateFormat = "yyyy.MM.dd"
        return formatter
    }()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        // 아바타 41(연속 메시지면 숨김), 이름 13 bold #777777, 말풍선 r3 패딩 9 텍스트 16, 시간 10
        avatarImageView.translatesAutoresizingMaskIntoConstraints = false
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.clipsToBounds = true
        avatarImageView.layer.cornerRadius = 20.5
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .boldSystemFont(ofSize: 13)
        nameLabel.textColor = .chatSenderName
        bubbleView.translatesAutoresizingMaskIntoConstraints = false
        bubbleView.layer.cornerRadius = 3
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.font = .systemFont(ofSize: 16)
        messageLabel.numberOfLines = 0
        timeLabel.translatesAutoresizingMaskIntoConstraints = false
        timeLabel.font = .systemFont(ofSize: 10)
        timeLabel.textColor = .gray
        unreadCountLabel.translatesAutoresizingMaskIntoConstraints = false
        unreadCountLabel.font = .boldSystemFont(ofSize: 10)
        unreadCountLabel.textColor = .colorPrimary
        dateChipView.translatesAutoresizingMaskIntoConstraints = false
        dateChipView.backgroundColor = UIColor(white: 0, alpha: 0.08)
        dateChipView.layer.cornerRadius = 11.5
        dateLabel.translatesAutoresizingMaskIntoConstraints = false
        dateLabel.font = .systemFont(ofSize: 12)
        dateLabel.textColor = UIColor(white: 0, alpha: 0.6)
        contentView.addSubview(dateChipView)
        dateChipView.addSubview(dateLabel)
        contentView.addSubview(avatarImageView)
        contentView.addSubview(nameLabel)
        contentView.addSubview(bubbleView)
        contentView.addSubview(timeLabel)
        contentView.addSubview(unreadCountLabel)
        bubbleView.addSubview(messageLabel)
        topPaddingConstraint = nameLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10)
        NSLayoutConstraint.activate([
            topPaddingConstraint,
            dateChipView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            dateChipView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            dateChipView.heightAnchor.constraint(equalToConstant: 23),
            dateLabel.leadingAnchor.constraint(equalTo: dateChipView.leadingAnchor, constant: 10),
            dateLabel.trailingAnchor.constraint(equalTo: dateChipView.trailingAnchor, constant: -10),
            dateLabel.centerYAnchor.constraint(equalTo: dateChipView.centerYAnchor),
            avatarImageView.topAnchor.constraint(equalTo: nameLabel.topAnchor),
            avatarImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 5),
            avatarImageView.widthAnchor.constraint(equalToConstant: 41),
            avatarImageView.heightAnchor.constraint(equalToConstant: 41),
            nameLabel.leadingAnchor.constraint(equalTo: avatarImageView.trailingAnchor, constant: 8),
            bubbleView.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 2),
            bubbleView.widthAnchor.constraint(lessThanOrEqualTo: contentView.widthAnchor, multiplier: 0.65),
            bubbleView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -5),
            messageLabel.topAnchor.constraint(equalTo: bubbleView.topAnchor, constant: 9),
            messageLabel.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 9),
            messageLabel.trailingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: -9),
            messageLabel.bottomAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: -9),
            timeLabel.bottomAnchor.constraint(equalTo: bubbleView.bottomAnchor),
            unreadCountLabel.bottomAnchor.constraint(equalTo: timeLabel.topAnchor)
        ])
        leftConstraints = [
            bubbleView.leadingAnchor.constraint(equalTo: avatarImageView.trailingAnchor, constant: 8),
            timeLabel.leadingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: 4),
            unreadCountLabel.leadingAnchor.constraint(equalTo: timeLabel.leadingAnchor)
        ]
        rightConstraints = [
            bubbleView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -5),
            timeLabel.trailingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: -4),
            unreadCountLabel.trailingAnchor.constraint(equalTo: timeLabel.trailingAnchor)
        ]
        NSLayoutConstraint.activate(leftConstraints)
    }

    // 안 읽은 사람 수. 모두 읽었으면 비운다
    func setUnreadCount(_ count: Int) {
        unreadCountLabel.text = count > 0 ? String(count) : nil
    }

    func configure(item: MessageItem, isMine: Bool, isContinuation: Bool, showsDate: Bool) {
        messageLabel.text = item.message
        timeLabel.text = item.timestamp > 0 ? Self.timeFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(item.timestamp) / 1000)) : nil
        dateChipView.isHidden = !showsDate
        dateLabel.text = showsDate ? Self.dateFormatter.string(from: item.date) : nil
        topPaddingConstraint.constant = (isContinuation ? 0 : 10) + (showsDate ? Self.dateChipAreaHeight : 0)
        NSLayoutConstraint.deactivate(leftConstraints + rightConstraints)
        NSLayoutConstraint.activate(isMine ? rightConstraints : leftConstraints)
        if isMine {
            bubbleView.backgroundColor = .bubbleMine
            messageLabel.textColor = .bubbleMineText
            avatarImageView.isHidden = true
            nameLabel.text = nil
        } else {
            bubbleView.backgroundColor = .bubbleOther
            messageLabel.textColor = .bubbleOtherText
            avatarImageView.isHidden = isContinuation
            nameLabel.text = isContinuation ? nil : item.name
            if !isContinuation {
                avatarImageView.loadImage(EndPoint.USER_IMAGE.replacingOccurrences(of: "{UID}", with: item.from ?? ""), placeholder: UIImage(named: "user_image_view_circle"))
            }
        }
    }
}
