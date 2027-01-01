//
//  ChatViewController.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2021/06/04.
//  Copyright © 2021 홍희표. All rights reserved.
//
//  그룹 채팅 (Android의 ChatActivity 대응)
//

import Photos
import UIKit
import UniformTypeIdentifiers
import Combine

class ChatViewController: UIViewController, UITableViewDelegate, UITableViewDataSource, UIGestureRecognizerDelegate, UIDocumentPickerDelegate {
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

    // 입력창 위의 버튼 줄
    private let actionBarView = UIView()

    private let emojiButton = UIButton(type: .system)

    private let fileButton = UIButton(type: .system)

    private let imageButton = UIButton(type: .system)

    private let emojiSelectorView = EmojiSelectorView()

    private let imageSelectorView = ImageSelectorView()

    // 지금 떠 있는 키보드 높이. 아래 안전 영역은 뺀 값이다
    private var keyboardHeight: CGFloat = 0

    // 선택 칸은 마지막으로 뜬 키보드와 같은 높이로 연다
    private var selectorHeight: CGFloat = 320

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

    // 테이블에 그려진 목록. 뷰모델의 목록은 다시 그리기 전에 먼저 줄어들 수 있어 따로 둔다
    private var displayItemList = [(key: String, value: MessageItem)]()

    override func viewDidLoad() {
        super.viewDidLoad()
        viewModel = InjectorUtils.provideChatViewModel(receiver: receiver, isGroupChat: isGroupChat)
        title = chatName ?? "채팅"
        navigationItem.rightBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "ellipsis"), style: .plain, target: self, action: #selector(reportMenuClick))

        setupViews()
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillChangeFrame), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(willEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(didEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        let tapGestureRecognizer = UITapGestureRecognizer(target: self, action: #selector(tapGestureHandler))

        tapGestureRecognizer.delegate = self
        view.addGestureRecognizer(tapGestureRecognizer)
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
        setupActionBar()
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: actionBarView.topAnchor)
        ])
        // 툴바에 입력 필드 추가 (스토리보드 툴바 내 텍스트필드가 아웃렛 연결되어 있지 않아 코드로 구성)
        // Android 입력바: borderless EditText, 텍스트 #626262
        inputTextField.translatesAutoresizingMaskIntoConstraints = false
        inputTextField.placeholder = "메시지를 입력하세요."
        inputTextField.borderStyle = .none
        inputTextField.textColor = .chatInputText
        inputTextField.addTarget(self, action: #selector(textFieldDidChange), for: .editingChanged)
        inputTextField.addTarget(self, action: #selector(textFieldDidBeginEditing), for: .editingDidBegin)
        toolbarView.addSubview(inputTextField)
        NSLayoutConstraint.activate([
            inputTextField.leadingAnchor.constraint(equalTo: toolbarView.leadingAnchor, constant: 10),
            inputTextField.centerYAnchor.constraint(equalTo: toolbarView.centerYAnchor),
            inputTextField.trailingAnchor.constraint(equalTo: sendButton.leadingAnchor, constant: -5)
        ])
        updateSendButtonState()
        setupJumpToBottomButton()
    }

    private func setupActionBar() {
        let dividerView = UIView()

        actionBarView.translatesAutoresizingMaskIntoConstraints = false
        actionBarView.backgroundColor = .white
        setupActionButton(emojiButton, imageName: "face.smiling", label: "이모티콘", action: #selector(emojiButtonClick))
        setupActionButton(fileButton, imageName: "paperclip", label: "파일 첨부", action: #selector(fileButtonClick))
        setupActionButton(imageButton, imageName: "photo", label: "사진 선택", action: #selector(imageButtonClick))
        let buttonStackView = UIStackView(arrangedSubviews: [emojiButton, fileButton, imageButton])

        buttonStackView.translatesAutoresizingMaskIntoConstraints = false
        dividerView.translatesAutoresizingMaskIntoConstraints = false
        dividerView.backgroundColor = UIColor(white: 0, alpha: 0.12)
        emojiSelectorView.onSelect = { [weak self] emoji in
            self?.insertEmoji(emoji)
        }
        imageSelectorView.onSelect = { [weak self] image in
            self?.selectImage(image)
        }
        view.addSubview(actionBarView)
        actionBarView.addSubview(buttonStackView)
        actionBarView.addSubview(dividerView)
        actionBarView.addTopDivider()
        NSLayoutConstraint.activate([
            actionBarView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            actionBarView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            actionBarView.bottomAnchor.constraint(equalTo: toolbarView.topAnchor),
            actionBarView.heightAnchor.constraint(equalToConstant: 40),
            buttonStackView.leadingAnchor.constraint(equalTo: actionBarView.leadingAnchor, constant: 4),
            buttonStackView.centerYAnchor.constraint(equalTo: actionBarView.centerYAnchor),
            dividerView.leadingAnchor.constraint(equalTo: actionBarView.leadingAnchor),
            dividerView.trailingAnchor.constraint(equalTo: actionBarView.trailingAnchor),
            dividerView.bottomAnchor.constraint(equalTo: actionBarView.bottomAnchor),
            dividerView.heightAnchor.constraint(equalToConstant: 0.5)
        ])
        for selectorView in [emojiSelectorView, imageSelectorView] {
            selectorView.translatesAutoresizingMaskIntoConstraints = false
            selectorView.isHidden = true
            view.addSubview(selectorView)
            NSLayoutConstraint.activate([
                selectorView.topAnchor.constraint(equalTo: toolbarView.bottomAnchor),
                selectorView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                selectorView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                selectorView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
            ])
        }
    }

    private func setupActionButton(_ button: UIButton, imageName: String, label: String, action: Selector) {
        button.setImage(UIImage(systemName: imageName, withConfiguration: UIImage.SymbolConfiguration(pointSize: 20)), for: .normal)
        button.tintColor = .gray
        button.accessibilityLabel = label
        button.addTarget(self, action: action, for: .touchUpInside)
        button.widthAnchor.constraint(equalToConstant: 44).isActive = true
        button.heightAnchor.constraint(equalToConstant: 40).isActive = true
    }

    @objc private func emojiButtonClick() {
        viewModel.showEmojiSelector()
    }

    @objc private func fileButtonClick() {
        let documentPickerViewController = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: true)

        documentPickerViewController.delegate = self
        viewModel.hideSelector()
        present(documentPickerViewController, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        if let url = urls.first {
            viewModel.selectFile(url)
        }
    }

    private func insertEmoji(_ emoji: String) {
        inputTextField.text = (inputTextField.text ?? "") + emoji
        updateSendButtonState()
    }

    private func showSendFileAlert(_ file: LocalFile) {
        let size = ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file)
        let alert = UIAlertController(title: "파일 첨부", message: "\(file.name) (\(size))\n이 파일을 보낼까요?", preferredStyle: .alert)

        alert.addAction(UIAlertAction(title: "취소", style: .cancel) { [weak self] _ in
            self?.viewModel.cancelFile(file)
        })
        alert.addAction(UIAlertAction(title: "전송", style: .default) { [weak self] _ in
            self?.viewModel.sendFile(file)
        })
        presentWhenReady(alert)
    }

    // 파일 선택기가 닫히는 중에는 다른 창을 띄울 수 없어 다 닫힐 때까지 기다린다
    private func presentWhenReady(_ alert: UIAlertController) {
        if presentedViewController == nil {
            present(alert, animated: true)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.presentWhenReady(alert)
            }
        }
    }

    private func showOpenFileAlert(_ messageItem: MessageItem) {
        let alert = UIAlertController(title: "파일 받기", message: messageItem.fileOpenMessage, preferredStyle: .alert)

        alert.addAction(UIAlertAction(title: "취소", style: .cancel))
        alert.addAction(UIAlertAction(title: "받기", style: .default) { [weak self] _ in
            if let url = messageItem.downloadUrl {
                UIApplication.shared.open(url)
            } else {
                self?.view.makeToast(message: "파일을 열 수 없습니다.")
            }
        })
        present(alert, animated: true)
    }

    @objc private func imageButtonClick() {
        viewModel.showImageSelector()
    }

    @objc private func textFieldDidBeginEditing() {
        viewModel.hideSelector()
    }

    private func selectImage(_ image: PHAsset) {
        if let selectedImage = viewModel.selectedImage, selectedImage != image {
            let alert = UIAlertController(title: "안내", message: "1개만 선택할 수 있습니다.", preferredStyle: .alert)

            alert.addAction(UIAlertAction(title: "확인", style: .default))
            present(alert, animated: true)
        } else {
            viewModel.toggleImage(image)
        }
    }

    private func showPicture(imageUrl: String) {
        present(PictureViewController(imageUrl: imageUrl), animated: true)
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
            jumpToBottomButton.bottomAnchor.constraint(equalTo: actionBarView.topAnchor, constant: -16),
            jumpToBottomButton.widthAnchor.constraint(equalToConstant: 128),
            jumpToBottomButton.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    // 최신 메시지에서 멀어졌을 때만 버튼을 보인다 — 아래에 메시지가 5개 이상 남았거나 화면 높이보다 더 올라간 경우
    private func updateJumpToBottomButton() {
        let lastVisibleRow = tableView.indexPathsForVisibleRows?.last?.row ?? displayItemList.count - 1
        let itemsBelow = displayItemList.count - 1 - lastVisibleRow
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
        let lastRow = displayItemList.count - 1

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
        if !displayItemList.isEmpty {
            tableView.scrollToRow(at: IndexPath(row: displayItemList.count - 1, section: 0), at: .bottom, animated: false)
        }
    }

    // 내려가는 도중 사용자가 직접 스크롤하면 그 위치를 존중한다
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        isJumpingToBottom = false
    }

    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        if displayItemList.indices.contains(indexPath.row) {
            rowHeights[displayItemList[indexPath.row].key] = cell.bounds.height
            updateUnreadCount(cell, row: indexPath.row)
        }
    }

    private func updateUnreadCount(_ cell: UITableViewCell, row: Int) {
        let entry = displayItemList[row]

        (cell as? ChatMessageTableViewCell)?.setUnreadCount(viewModel.unreadCount(key: entry.key, messageItem: entry.value))
    }

    func tableView(_ tableView: UITableView, estimatedHeightForRowAt indexPath: IndexPath) -> CGFloat {
        guard displayItemList.indices.contains(indexPath.row) else {
            return tableView.estimatedRowHeight
        }
        return rowHeights[displayItemList[indexPath.row].key] ?? tableView.estimatedRowHeight
    }

    @objc private func textFieldDidChange() {
        updateSendButtonState()
    }

    private func updateSendButtonState() {
        let hasContent = !(inputTextField.text ?? "").isEmpty || viewModel.selectedImage != nil

        sendButton.applyChatSendButtonStyle(isActive: hasContent && !viewModel.isSending)
        sendButton.isEnabled = !viewModel.isSending
    }

    // 지금 보고 있는 메시지와 화면에서의 위치. 맨 위에 있던 메시지는 날짜와 이름이 사라져 높이가 바뀔 수 있으므로 그다음 메시지를 기준으로 삼는다
    private func scrollAnchor() -> (key: String, top: CGFloat)? {
        guard let firstVisibleRow = tableView.indexPathsForVisibleRows?.first?.row, displayItemList.indices.contains(firstVisibleRow + 1) else {
            return nil
        }
        let firstVisibleRect = tableView.rectForRow(at: IndexPath(row: firstVisibleRow, section: 0))

        return (displayItemList[firstVisibleRow + 1].key, firstVisibleRect.maxY - tableView.contentOffset.y)
    }

    private func restoreScrollPosition(_ scrollAnchor: (key: String, top: CGFloat)) {
        guard let row = displayItemList.firstIndex(where: { $0.key == scrollAnchor.key }) else {
            return
        }
        // 새로 보이는 행은 그려져야 실제 높이를 알 수 있으므로 위치가 맞을 때까지 몇 번 다시 맞춘다
        for _ in 0..<3 {
            let minOffset = -tableView.adjustedContentInset.top
            let maxOffset = max(minOffset, tableView.contentSize.height + tableView.adjustedContentInset.bottom - tableView.bounds.height)
            let offset = min(max(tableView.rectForRow(at: IndexPath(row: row, section: 0)).minY - scrollAnchor.top, minOffset), maxOffset)

            if abs(offset - tableView.contentOffset.y) < 0.5 {
                break
            }
            tableView.contentOffset.y = offset
            tableView.layoutIfNeeded()
        }
    }

    private func observeViewModel() {
        Publishers.CombineLatest(viewModel.$messageItemList, viewModel.$pendingItem)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self = self else {
                    return
                }
                let messageItemList = self.viewModel.displayItemList
                // 최초 로드/신규 메시지: 맨 아래로. 지난 메시지를 읽는 중이면 내가 보낸 메시지일 때만 내려간다
                let scrollsToBottom = !messageItemList.isEmpty && messageItemList.last?.key != self.renderedLastKey
                    && (!self.isJumpToBottomVisible || messageItemList.last?.value.from == self.viewModel.user?.uid)
                let scrollAnchor = self.scrollAnchor()

                self.displayItemList = messageItemList
                self.tableView.reloadData()
                if scrollsToBottom {
                    self.tableView.scrollToRow(at: IndexPath(row: messageItemList.count - 1, section: 0), at: .bottom, animated: false)
                } else if self.renderedCount > 0, messageItemList.first?.key != self.renderedFirstKey, messageItemList.count > self.renderedCount, let scrollAnchor = scrollAnchor {
                    // 이전 페이지 로드: 보고 있던 메시지가 화면 위치를 유지하도록
                    self.restoreScrollPosition(scrollAnchor)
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
                    for indexPath in self.tableView.indexPathsForVisibleRows ?? [] where self.displayItemList.indices.contains(indexPath.row) {
                        if let cell = self.tableView.cellForRow(at: indexPath) {
                            self.updateUnreadCount(cell, row: indexPath.row)
                        }
                    }
                }
            }
            .store(in: &cancellables)
        viewModel.$localImages
            .receive(on: DispatchQueue.main)
            .sink { [weak self] images in
                self?.imageSelectorView.images = images
            }
            .store(in: &cancellables)
        viewModel.$selectedImage
            .receive(on: DispatchQueue.main)
            .sink { [weak self] image in
                self?.imageSelectorView.selectedImage = image
                self?.imageButton.tintColor = image != nil ? .colorPrimary : .gray
                self?.updateSendButtonState()
            }
            .store(in: &cancellables)
        viewModel.$isSending
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateSendButtonState()
            }
            .store(in: &cancellables)
        viewModel.$selectedFile
            .receive(on: DispatchQueue.main)
            .sink { [weak self] file in
                if let file = file {
                    self?.showSendFileAlert(file)
                }
            }
            .store(in: &cancellables)
        viewModel.$inputSelector
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] inputSelector in
                self?.emojiSelectorView.isHidden = inputSelector != .emoji
                self?.imageSelectorView.isHidden = inputSelector != .image
                if inputSelector != .none {
                    self?.view.endEditing(true)
                }
                self?.updateBottomInset(duration: 0.25, options: .curveEaseInOut)
            }
            .store(in: &cancellables)
        viewModel.failedText
            .receive(on: DispatchQueue.main)
            .sink { [weak self] text in
                // 그사이 새로 쓴 글이 있으면 그대로 둔다
                if let self = self, (self.inputTextField.text ?? "").isEmpty {
                    self.inputTextField.text = text
                    self.updateSendButtonState()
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
        let duration = userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0.25
        let curve = userInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt ?? UInt(UIView.AnimationCurve.easeInOut.rawValue)

        keyboardHeight = max(0, view.bounds.height - endFrame.origin.y - view.safeAreaInsets.bottom)
        // 외장 키보드를 쓰면 도구 막대만 떠서 높이가 아주 작다
        if keyboardHeight > 150 {
            selectorHeight = keyboardHeight
        }
        updateBottomInset(duration: duration, options: UIView.AnimationOptions(rawValue: curve << 16))
    }

    // 입력창을 키보드나 선택 칸 바로 위에 둔다
    private func updateBottomInset(duration: TimeInterval, options: UIView.AnimationOptions) {
        let bottomInset = keyboardHeight > 0 ? keyboardHeight : viewModel.inputSelector != .none ? selectorHeight : 0
        // 위로 스크롤해 과거 메시지를 읽는 중이면 위치를 유지하고, 맨 아래 근처일 때만 최신 메시지를 따라간다
        let wasNearBottom = tableView.contentOffset.y >= tableView.contentSize.height - tableView.bounds.height - 100

        toolbarBottomConstraint?.constant = -bottomInset
        UIView.animate(withDuration: duration, delay: 0, options: options.union(.beginFromCurrentState)) {
            self.view.layoutIfNeeded()
            if bottomInset > 0, wasNearBottom, !self.displayItemList.isEmpty {
                self.tableView.scrollToRow(at: IndexPath(row: self.displayItemList.count - 1, section: 0), at: .bottom, animated: false)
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
        viewModel.hideSelector()
    }

    // 선택 칸을 누를 때는 키보드 내리기 제스처가 선택을 가로채지 않게 한다
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        return ![emojiSelectorView, imageSelectorView].contains { touch.view?.isDescendant(of: $0) == true }
    }

    @IBAction func actionSend(_ sender: UIButton) {
        let text = inputTextField.text ?? ""

        guard !viewModel.isSending, !text.isEmpty || viewModel.selectedImage != nil else {
            return
        }
        // 보낸 메시지는 실시간 구독(childAdded)으로 목록에 반영된다
        viewModel.sendMessage(text: text)
        inputTextField.text = ""
        updateSendButtonState()
    }

    // 상단 근처 도달 시 이전 메시지 페이지 로드 (Android ChatActivity onScroll 대응)
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView.contentOffset.y < 50, !viewModel.isLoading, viewModel.hasRequestMore, !displayItemList.isEmpty {
            viewModel.fetchMessageList()
        }
        updateJumpToBottomButton()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return displayItemList.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "messageCell", for: indexPath) as? ChatMessageTableViewCell else {
            fatalError()
        }
        let entries = displayItemList
        let messageItem = entries[indexPath.row].value
        let isMine = messageItem.from == PreferenceManager.shared.user?.uid
        let previousItem = indexPath.row > 0 ? entries[indexPath.row - 1].value : nil
        let nextItem = indexPath.row + 1 < entries.count ? entries[indexPath.row + 1].value : nil
        // 그날의 첫 메시지 위에 날짜를 표시한다
        let showsDate = previousItem.map { !Calendar.current.isDate($0.date, inSameDayAs: messageItem.date) } ?? true
        // Android 규칙: 같은 사람이 같은 분에 보낸 메시지는 한 묶음이다. 이름/아바타는 첫 메시지에만, 시간은 마지막 메시지에만 보인다
        let isContinuation = previousItem.map { $0.isSameGroup(as: messageItem) } ?? false
        let showsTime = nextItem.map { !$0.isSameGroup(as: messageItem) } ?? true

        cell.configure(item: messageItem, isMine: isMine, isContinuation: isContinuation, showsDate: showsDate, showsTime: showsTime)
        cell.onImageClick = { [weak self] in
            // 아직 올리지 못한 이미지는 크게 볼 수 없다
            if let imageUrl = messageItem.image {
                self?.showPicture(imageUrl: imageUrl)
            }
        }
        cell.onFileClick = { [weak self] in
            if messageItem.fileUrl != nil {
                self?.showOpenFileAlert(messageItem)
            }
        }
        return cell
    }
}

private extension MessageItem {
    var date: Date {
        return Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000)
    }

    // 같은 사람이 같은 분(날짜 포함)에 보낸 메시지인지
    func isSameGroup(as other: MessageItem) -> Bool {
        return from == other.from && Calendar.current.isDate(date, equalTo: other.date, toGranularity: .minute)
    }
}

// Android message_item_left/right 대응 말풍선 셀 — 좌우 전환식 단일 클래스
class ChatMessageTableViewCell: UITableViewCell {
    private let avatarImageView = UIImageView()

    private let nameLabel = UILabel()

    // 이미지, 파일, 말풍선을 위아래로 쌓는다. 없는 쪽은 숨기면 자리도 사라진다
    private let contentStackView = UIStackView()

    private let messageImageView = UIImageView()

    private let sendingView = UIView()

    private let sendingIndicatorView = UIActivityIndicatorView(style: .medium)

    private let fileView = UIView()

    private let fileNameLabel = UILabel()

    private let fileSizeLabel = UILabel()

    var onImageClick: (() -> Void)?

    var onFileClick: (() -> Void)?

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
        contentStackView.translatesAutoresizingMaskIntoConstraints = false
        contentStackView.axis = .vertical
        contentStackView.spacing = 4
        messageImageView.translatesAutoresizingMaskIntoConstraints = false
        messageImageView.contentMode = .scaleAspectFill
        messageImageView.clipsToBounds = true
        messageImageView.backgroundColor = UIColor.gray.withAlphaComponent(0.25)
        messageImageView.layer.cornerRadius = 10
        messageImageView.isUserInteractionEnabled = true
        messageImageView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(imageClick)))
        sendingView.translatesAutoresizingMaskIntoConstraints = false
        sendingView.backgroundColor = UIColor(white: 0, alpha: 0.28)
        sendingIndicatorView.translatesAutoresizingMaskIntoConstraints = false
        sendingIndicatorView.color = .white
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
        contentView.addSubview(contentStackView)
        contentStackView.addArrangedSubview(messageImageView)
        contentStackView.addArrangedSubview(fileView)
        contentStackView.addArrangedSubview(bubbleView)
        setupFileView()
        messageImageView.addSubview(sendingView)
        sendingView.addSubview(sendingIndicatorView)
        contentView.addSubview(timeLabel)
        contentView.addSubview(unreadCountLabel)
        bubbleView.addSubview(messageLabel)
        topPaddingConstraint = nameLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10)
        // 이미지나 말풍선을 숨길 때 스택 뷰가 거는 높이 0과 부딪치지 않도록 우선순위를 조금 낮춘다
        let messageLabelBottomConstraint = messageLabel.bottomAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: -9)
        let imageSizeConstraints = [
            messageImageView.widthAnchor.constraint(equalToConstant: 220),
            messageImageView.heightAnchor.constraint(equalToConstant: 220)
        ]

        imageSizeConstraints.forEach { $0.priority = UILayoutPriority(999) }
        messageLabelBottomConstraint.priority = UILayoutPriority(999)
        // 스택 뷰의 너비를 내용에 딱 맞춘다
        let contentWidthConstraint = contentStackView.widthAnchor.constraint(equalToConstant: 0)

        contentWidthConstraint.priority = UILayoutPriority(1)
        NSLayoutConstraint.activate(imageSizeConstraints + [contentWidthConstraint])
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
            contentStackView.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 2),
            bubbleView.widthAnchor.constraint(lessThanOrEqualTo: contentView.widthAnchor, multiplier: 0.65),
            contentStackView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -5),
            sendingView.topAnchor.constraint(equalTo: messageImageView.topAnchor),
            sendingView.leadingAnchor.constraint(equalTo: messageImageView.leadingAnchor),
            sendingView.trailingAnchor.constraint(equalTo: messageImageView.trailingAnchor),
            sendingView.bottomAnchor.constraint(equalTo: messageImageView.bottomAnchor),
            sendingIndicatorView.centerXAnchor.constraint(equalTo: sendingView.centerXAnchor),
            sendingIndicatorView.centerYAnchor.constraint(equalTo: sendingView.centerYAnchor),
            messageLabel.topAnchor.constraint(equalTo: bubbleView.topAnchor, constant: 9),
            messageLabel.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 9),
            messageLabel.trailingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: -9),
            messageLabelBottomConstraint,
            timeLabel.bottomAnchor.constraint(equalTo: contentStackView.bottomAnchor),
            unreadCountLabel.bottomAnchor.constraint(equalTo: timeLabel.topAnchor)
        ])
        leftConstraints = [
            contentStackView.leadingAnchor.constraint(equalTo: avatarImageView.trailingAnchor, constant: 8),
            timeLabel.leadingAnchor.constraint(equalTo: contentStackView.trailingAnchor, constant: 4),
            unreadCountLabel.leadingAnchor.constraint(equalTo: timeLabel.leadingAnchor)
        ]
        rightConstraints = [
            contentStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -5),
            timeLabel.trailingAnchor.constraint(equalTo: contentStackView.leadingAnchor, constant: -4),
            unreadCountLabel.trailingAnchor.constraint(equalTo: timeLabel.trailingAnchor)
        ]
        NSLayoutConstraint.activate(leftConstraints)
    }

    private func setupFileView() {
        let iconImageView = UIImageView(image: UIImage(systemName: "doc.fill"))
        let labelStackView = UIStackView(arrangedSubviews: [fileNameLabel, fileSizeLabel])
        let fileStackView = UIStackView(arrangedSubviews: [iconImageView, labelStackView])

        fileView.backgroundColor = .white
        fileView.layer.cornerRadius = 8
        fileView.layer.borderWidth = 1
        fileView.layer.borderColor = UIColor(white: 224/255, alpha: 1).cgColor
        fileView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(fileClick)))
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.tintColor = .gray
        fileNameLabel.font = .systemFont(ofSize: 14)
        fileNameLabel.textColor = .bubbleOtherText
        fileNameLabel.lineBreakMode = .byTruncatingMiddle
        fileSizeLabel.font = .systemFont(ofSize: 11)
        fileSizeLabel.textColor = .chatSenderName
        labelStackView.axis = .vertical
        fileStackView.translatesAutoresizingMaskIntoConstraints = false
        fileStackView.alignment = .center
        fileStackView.spacing = 8
        fileView.addSubview(fileStackView)
        let bottomConstraint = fileStackView.bottomAnchor.constraint(equalTo: fileView.bottomAnchor, constant: -10)

        bottomConstraint.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            iconImageView.widthAnchor.constraint(equalToConstant: 26),
            iconImageView.heightAnchor.constraint(equalToConstant: 26),
            fileNameLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 160),
            fileStackView.topAnchor.constraint(equalTo: fileView.topAnchor, constant: 10),
            fileStackView.leadingAnchor.constraint(equalTo: fileView.leadingAnchor, constant: 10),
            fileStackView.trailingAnchor.constraint(equalTo: fileView.trailingAnchor, constant: -12),
            bottomConstraint
        ])
    }

    @objc private func fileClick() {
        onFileClick?()
    }

    @objc private func imageClick() {
        onImageClick?()
    }

    // 안 읽은 사람 수. 모두 읽었으면 비운다
    func setUnreadCount(_ count: Int) {
        unreadCountLabel.text = count > 0 ? String(count) : nil
    }

    func configure(item: MessageItem, isMine: Bool, isContinuation: Bool, showsDate: Bool, showsTime: Bool) {
        messageLabel.text = item.displayMessage
        bubbleView.isHidden = !item.isBubbleVisible
        fileView.isHidden = !item.isFile
        fileView.alpha = item.isSending ? 0.75 : item.isFailed ? 0.45 : 1
        fileNameLabel.text = item.fileName
        fileSizeLabel.text = item.fileSizeText
        bubbleView.alpha = item.isSending ? 0.75 : item.isFailed ? 0.45 : 1
        messageImageView.isHidden = !item.isImage
        messageImageView.loadImage(item.image, placeholder: item.localImage)
        sendingView.isHidden = !item.isSending
        if item.isSending {
            sendingIndicatorView.startAnimating()
        } else {
            sendingIndicatorView.stopAnimating()
        }
        contentStackView.alignment = isMine ? .trailing : .leading
        if item.isSending {
            timeLabel.text = item.isFile ? "파일 전송중..." : "이미지 전송중..."
        } else if item.isFailed {
            timeLabel.text = "전송 실패"
        } else {
            timeLabel.text = showsTime && item.timestamp > 0 ? Self.timeFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(item.timestamp) / 1000)) : nil
        }
        timeLabel.textColor = item.isFailed ? .chatSendFailed : .gray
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
