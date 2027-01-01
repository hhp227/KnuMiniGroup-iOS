//
//  ChatViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.ChatViewModel 대응 — 그룹 채팅/1:1 채팅
//

import Photos
import UIKit
import Combine

// 키보드 자리에 펼치는 선택 칸
enum InputSelector {
    case none

    case emoji

    case image
}

class ChatViewModel {
    private static let LIMIT = 20

    private static let imageFailureMessage = "이미지를 보내지 못했습니다."

    private static let fileFailureMessage = "파일을 보내지 못했습니다."

    @Published private(set) var isLoading = false

    @Published private(set) var messageItemList = [(key: String, value: MessageItem)]()

    // 업로드 중이거나 업로드에 실패한 이미지, 파일 메시지. 목록의 맨 아래에 보여준다
    @Published private(set) var pendingItem: (key: String, value: MessageItem)?

    @Published private(set) var localImages: PHFetchResult<PHAsset>?

    // 한 번에 한 장만 보낼 수 있다
    @Published private(set) var selectedImage: PHAsset?

    // 골랐지만 아직 보낼지 확인하지 않은 파일
    @Published private(set) var selectedFile: LocalFile?

    @Published private(set) var inputSelector = InputSelector.none

    @Published private(set) var isSending = false

    // 보내지 못한 이미지와 함께 썼던 글을 입력창에 되돌릴 때 보낸다
    let failedText = PassthroughSubject<String, Never>()

    @Published private(set) var message: String?

    @Published private(set) var isLeft = false

    @Published private(set) var readStatus: ReadStatus?

    let receiver: String

    let isGroupChat: Bool

    private(set) var hasRequestMore = true

    private var cursor: String?

    private var isInitialPageLoaded = false

    // 채팅방이 화면에 보이는 동안에만 읽은 것으로 처리한다
    private var isReading = false

    private var lastReadKey: String?

    private let chatRepository: ChatRepository

    private let imageRepository: ImageRepository

    private let fileRepository: FileRepository

    private let notificationRepository: NotificationRepository

    private let preferenceManager = PreferenceManager.shared

    var user: User? {
        return preferenceManager.user
    }

    var displayItemList: [(key: String, value: MessageItem)] {
        return messageItemList + (pendingItem.map { [$0] } ?? [])
    }

    init(receiver: String,
         isGroupChat: Bool,
         chatRepository: ChatRepository,
         imageRepository: ImageRepository,
         fileRepository: FileRepository,
         notificationRepository: NotificationRepository) {
        self.receiver = receiver
        self.isGroupChat = isGroupChat
        self.chatRepository = chatRepository
        self.imageRepository = imageRepository
        self.fileRepository = fileRepository
        self.notificationRepository = notificationRepository
        chatRepository.observeReadStatus(currentUserUid: user?.uid ?? "", receiver: receiver, isGroupChat: isGroupChat) { [weak self] readStatus in
            self?.readStatus = readStatus
        }
    }

    deinit {
        chatRepository.removeMessageObserver()
        chatRepository.removeReadStatusObserver()
        notificationRepository.removeObserver()
    }

    // 채팅방이 보이는 동안 이 방의 알림을 읽음으로 유지하고 푸시를 표시하지 않는다
    func enterChatRoom() {
        isReading = true
        markAsRead()
        if let uid = user?.uid {
            NotificationHelper.shared.enterChatRoom(receiver)
            notificationRepository.keepAsRead(uid: uid, key: NotificationHelper.chatKey(receiver: receiver))
        }
    }

    func leaveChatRoom() {
        isReading = false
        NotificationHelper.shared.leaveChatRoom(receiver)
        notificationRepository.removeObserver()
    }

    // 안 읽은 사람 수. 읽음 기록을 받지 못했으면 0
    func unreadCount(key: String, messageItem: MessageItem) -> Int {
        return key == pendingItem?.key || messageItem.isFailed ? 0 : readStatus?.unreadCount(key: key, from: messageItem.from, timestamp: messageItem.timestamp, currentUserUid: user?.uid) ?? 0
    }

    // 마지막 메시지까지 읽었다고 기록한다. 이미 기록한 위치보다 뒤로 돌아가지 않는다
    private func markAsRead() {
        if isReading, let uid = user?.uid, let key = messageItemList.last?.key, key > (lastReadKey ?? "") {
            lastReadKey = key
            chatRepository.markAsRead(currentUserUid: uid, receiver: receiver, isGroupChat: isGroupChat, messageKey: key)
        }
    }

    func fetchMessageList() {
        guard let uid = user?.uid, !isLoading, hasRequestMore else {
            return
        }
        let previousCursor = cursor

        chatRepository.fetchMessageList(currentUserUid: uid, receiver: receiver, isGroupChat: isGroupChat, cursor: previousCursor, limit: ChatViewModel.LIMIT) { [weak self] result in
            guard let self = self else {
                return
            }
            switch result {
            case .loading:
                self.isLoading = true
            case .success(let messageItemList):
                var newList = messageItemList

                self.isLoading = false
                // 페이지가 꽉 차지 않으면 더 이전 메시지 없음
                if messageItemList.count < ChatViewModel.LIMIT {
                    self.hasRequestMore = false
                }
                if previousCursor != nil && !newList.isEmpty {
                    newList.removeLast() // 커서와 중복되는 마지막 메시지 제거
                }
                if let firstKey = newList.first?.key {
                    self.cursor = firstKey
                }
                self.messageItemList = newList + self.messageItemList
                self.markAsRead()
                // 최초 로드 후 마지막 메시지 이후를 실시간 구독 (Android ChildEventListener 대응)
                if !self.isInitialPageLoaded {
                    self.isInitialPageLoaded = true
                    self.observeNewMessages()
                }
            case .failure(let error):
                self.isLoading = false
                self.message = error.localizedDescription
            }
        }
    }

    // 처음 불러오기에 실패하면 실시간 구독도 시작되지 않으므로, 화면에 돌아올 때 다시 시도한다
    func retryInitialPageIfNeeded() {
        if !isInitialPageLoaded {
            fetchMessageList()
        }
    }

    private func observeNewMessages() {
        guard let uid = user?.uid else {
            return
        }
        chatRepository.observeNewMessages(currentUserUid: uid, receiver: receiver, isGroupChat: isGroupChat, afterKey: messageItemList.last?.key) { [weak self] key, messageItem in
            guard let self = self, self.messageItemList.last?.key != key else {
                return
            }
            self.messageItemList.append((key, messageItem))
            self.markAsRead()
        }
    }

    func showEmojiSelector() {
        inputSelector = .emoji
    }

    // 열 때마다 새로 읽어 방금 찍은 사진도 보이게 한다
    func showImageSelector() {
        imageRepository.requestAuthorization { [weak self] isGranted in
            if isGranted {
                self?.inputSelector = .image
                self?.imageRepository.fetchImages { [weak self] images in
                    self?.localImages = images
                }
            } else {
                self?.message = "사진을 보내려면 설정에서 사진 접근을 허용해 주세요."
            }
        }
    }

    func hideSelector() {
        if inputSelector != .none {
            inputSelector = .none
        }
    }

    // 이미 선택한 사진이면 선택을 푼다
    func toggleImage(_ image: PHAsset) {
        selectedImage = image == selectedImage ? nil : image
    }

    func sendMessage(text: String) {
        guard let user = user, !isSending else {
            return
        }
        let trimmedMessage = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if let image = selectedImage {
            selectedImage = nil
            sendImage(image, text: trimmedMessage, user: user)
        } else if !trimmedMessage.isEmpty {
            // 전송에 실패해 남겨 둔 메시지는 다음 메시지를 보낼 때 치운다
            pendingItem = nil
            chatRepository.sendMessage(user: user, receiver: receiver, isGroupChat: isGroupChat, text: trimmedMessage)
        }
        hideSelector()
    }

    func selectFile(_ url: URL) {
        do {
            selectedFile = try fileRepository.getFile(url)
        } catch {
            message = error.localizedDescription
        }
    }

    func cancelFile(_ file: LocalFile) {
        selectedFile = nil
        fileRepository.removeFile(file)
    }

    // 전송 도중 화면을 나가도 끝까지 보내도록 콜백에서 self를 붙잡아 둔다
    func sendFile(_ file: LocalFile) {
        guard let user = user, !isSending else {
            message = "전송 중입니다. 잠시 후 다시 시도해 주세요."
            cancelFile(file)
            return
        }
        var messageItem = MessageItem(from: user.uid, name: user.name, message: MessageItem.fileMessage(fileName: file.name), type: "file", seen: false, timestamp: Int64(Date().timeIntervalSince1970 * 1000))

        messageItem.fileName = file.name
        messageItem.fileSize = file.size
        messageItem.isSending = true
        selectedFile = nil
        isSending = true
        pendingItem = (UUID().uuidString, messageItem)
        chatRepository.addChatFile(uid: user.uid ?? "", file: file) { result in
            switch result {
            case .loading:
                break
            case .success(let fileUrl):
                self.fileRepository.removeFile(file)
                self.sendFileMessage(file: file, fileUrl: fileUrl, user: user)
            case .failure:
                self.fileRepository.removeFile(file)
                self.onUploadFailure(text: "", message: ChatViewModel.fileFailureMessage)
            }
        }
    }

    // 전송 도중 화면을 나가도 끝까지 보내도록 여기서부터는 self를 붙잡아 둔다
    private func sendImage(_ image: PHAsset, text: String, user: User) {
        let key = UUID().uuidString
        var messageItem = MessageItem(from: user.uid, name: user.name, message: MessageItem.imageMessage(text: text), type: "image", seen: false, timestamp: Int64(Date().timeIntervalSince1970 * 1000))

        messageItem.isSending = true
        isSending = true
        pendingItem = (key, messageItem)
        imageRepository.requestThumbnail(image) { [weak self] thumbnail in
            if self?.pendingItem?.key == key {
                self?.pendingItem?.value.localImage = thumbnail
            }
        }
        imageRepository.compressImage(image) { result in
            switch result {
            case .success(let imageData):
                self.uploadImage(imageData, text: text, user: user)
            case .failure:
                self.onUploadFailure(text: text, message: ChatViewModel.imageFailureMessage)
            }
        }
    }

    private func uploadImage(_ imageData: Data, text: String, user: User) {
        chatRepository.addChatImage(uid: user.uid ?? "", imageData: imageData) { result in
            switch result {
            case .loading:
                break
            case .success(let imageUrl):
                if let image = UIImage(data: imageData) {
                    // 방금 올린 이미지를 다시 내려받지 않게 한다
                    ImageLoader.shared.replace(image, for: imageUrl)
                }
                self.sendImageMessage(imageUrl: imageUrl, text: text, user: user)
            case .failure:
                self.onUploadFailure(text: text, message: ChatViewModel.imageFailureMessage)
            }
        }
    }

    // 보낸 메시지는 실시간 구독으로 목록에 들어온다
    private func sendImageMessage(imageUrl: String, text: String, user: User) {
        var sentKey: String?

        isSending = false
        pendingItem = nil
        sentKey = chatRepository.sendImageMessage(user: user, receiver: receiver, isGroupChat: isGroupChat, text: MessageItem.imageMessage(text: text), imageUrl: imageUrl) { [weak self] _ in
            StorageCleaner.delete(imageUrl)
            self?.onMessageRejected(key: sentKey, text: text, message: ChatViewModel.imageFailureMessage)
        }
    }

    private func sendFileMessage(file: LocalFile, fileUrl: String, user: User) {
        var sentKey: String?

        isSending = false
        pendingItem = nil
        sentKey = chatRepository.sendFileMessage(user: user, receiver: receiver, isGroupChat: isGroupChat, text: MessageItem.fileMessage(fileName: file.name), file: file, fileUrl: fileUrl) { [weak self] _ in
            StorageCleaner.delete(fileUrl)
            self?.onMessageRejected(key: sentKey, text: "", message: ChatViewModel.fileFailureMessage)
        }
    }

    private func onMessageRejected(key: String?, text: String, message: String) {
        if let index = messageItemList.lastIndex(where: { $0.key == key }) {
            messageItemList[index].value.isFailed = true
        }
        notifySendFailure(text: text, message: message)
    }

    private func onUploadFailure(text: String, message: String) {
        isSending = false
        pendingItem?.value.isSending = false
        pendingItem?.value.isFailed = true
        notifySendFailure(text: text, message: message)
    }

    private func notifySendFailure(text: String, message: String) {
        failedText.send(text)
        self.message = message
    }

    // 1:1 채팅방 나가기 — 화면을 벗어날 때 부르는 leaveChatRoom()과 달리 내 대화 내용을 지운다
    func deleteChatRoom() {
        chatRepository.leaveChatRoom(currentUserUid: user?.uid ?? "", receiver: receiver) { [weak self] result in
            switch result {
            case .loading:
                break
            case .success:
                self?.isLeft = true
            case .failure:
                self?.message = "채팅방을 나가지 못했습니다."
            }
        }
    }
}
