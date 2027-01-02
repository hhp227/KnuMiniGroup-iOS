//
//  ArticleViewController.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2021/03/08.
//  Copyright © 2021 홍희표. All rights reserved.
//
//  게시글 상세 + 댓글 (Android의 ArticleActivity 대응)
//

import UIKit
import Combine

class ArticleViewController: UIViewController {
    @IBOutlet weak var toolbarView: UIView!

    @IBOutlet weak var inputTextView: UITextViewExtension!

    @IBOutlet weak var collectionView: UICollectionView!

    @IBOutlet weak var sendButton: UIButton!

    @IBOutlet weak var toolbarBottomConstraint: NSLayoutConstraint!

    private let youTubePlayerView = YouTubePlayerView()

    private let pollView = PollView()

    private var viewModel: ArticleViewModel!

    private var cancellables = Set<AnyCancellable>()

    private var pendingGroupId = ""

    private var pendingGroupKey = ""

    private var pendingArticleKey = ""

    private var pendingArticleItem: ArticleItem?

    // 게시글 삭제/수정·댓글 수 변경 시 피드 갱신용 (Android의 ArticleActivity 결과 → refresh 대응)
    var onArticleChanged: (() -> Void)?

    // 목록의 "댓글"로 들어왔을 때 맨 아래에서 시작한다 (Android isbottom)
    var scrollsToBottom = false

    // 댓글 추가/삭제 후 성공 응답($replyItemList 갱신)이 오면 피드에 전파하기 위한 플래그
    private var hasReplyChanged = false

    // 첨부 이미지 URL별 세로/가로 비율 — 받은 이미지의 비율로 본문 높이를 정한다
    private var imageRatios = [String: CGFloat]()

    // 맨 아래로 내려간 뒤 사용자가 스크롤하기 전까지는, 이미지를 받아 본문이 길어져도 맨 아래에 머문다
    private var staysAtBottom = false

    override func viewDidLoad() {
        super.viewDidLoad()
        viewModel = InjectorUtils.provideArticleViewModel(groupId: pendingGroupId, groupKey: pendingGroupKey, articleKey: pendingArticleKey)
        collectionView.delegate = self
        collectionView.dataSource = self
        inputTextView.delegate = self
        inputTextView.translatesAutoresizingMaskIntoConstraints = false

        collectionView.register(ReplyCollectionViewCell.self, forCellWithReuseIdentifier: "replyCell")
        let tapGestureRecognizer = UITapGestureRecognizer(target: self, action: #selector(tapGestureHandler))

        tapGestureRecognizer.delegate = self
        view.addGestureRecognizer(tapGestureRecognizer)
        setupSendButton()
        setupAuthorMenuIfNeeded()
        pollView.onVote = { [weak self] optionIndex in
            self?.viewModel.vote(optionIndex: optionIndex)
        }
        pollView.onVotersClick = { [weak self] optionIndex in
            self?.viewModel.fetchVoters(optionIndex: optionIndex)
        }
        observeViewModel()
        viewModel.refresh()
    }

    // Android ArticleActivity 옵션 메뉴 대응 — 본인 글이면 우측 상단 더보기(수정하기/삭제하기), 아니면 신고하기
    private func setupAuthorMenuIfNeeded() {
        let isAuthor = currentArticleItem?.uid != nil && currentArticleItem?.uid == viewModel.user?.uid

        navigationItem.rightBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "ellipsis"), style: .plain, target: self, action: isAuthor ? #selector(authorMenuClick) : #selector(reportMenuClick))
    }

    @objc private func reportMenuClick() {
        let alert = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)

        alert.addAction(UIAlertAction(title: "신고하기", style: .destructive) { [weak self] _ in
            self?.reportArticle()
        })
        alert.addAction(UIAlertAction(title: "취소", style: .cancel))
        present(alert, animated: true)
    }

    private func reportArticle() {
        var details = "그룹: \(pendingGroupKey)\n게시글: \(pendingArticleKey)\n"

        if let item = currentArticleItem {
            details += "제목: \(item.title ?? "")\n작성자: \(item.name ?? "") (\(item.uid ?? ""))\n"
        }
        ReportHelper.report(from: self, target: "게시글", details: details)
    }

    private func reportReply(entry: (key: String, value: ReplyItem)) {
        var details = "그룹: \(pendingGroupKey)\n게시글: \(pendingArticleKey)\n댓글: \(entry.key)\n"

        details += "작성자: \(entry.value.name ?? "") (\(entry.value.uid ?? ""))\n"
        details += "내용: \(entry.value.reply ?? "")\n"

        ReportHelper.report(from: self, target: "댓글", details: details)
    }

    @objc private func authorMenuClick() {
        let alert = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)

        alert.addAction(UIAlertAction(title: "수정하기", style: .default) { [weak self] _ in
            self?.editArticle()
        })
        alert.addAction(UIAlertAction(title: "삭제하기", style: .destructive) { [weak self] _ in
            self?.confirmDelete(title: "게시글 삭제", message: "게시글을 삭제하시겠습니까?") { [weak self] in
                self?.viewModel.removeArticle()
            }
        })
        alert.addAction(UIAlertAction(title: "취소", style: .cancel))
        present(alert, animated: true)
    }

    // 삭제는 되돌릴 수 없으므로 확인을 받고 진행 (게시글·댓글 공용, Android showDeleteConfirmDialog 대응)
    private func confirmDelete(title: String, message: String, onConfirm: @escaping () -> Void) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)

        alert.addAction(UIAlertAction(title: "취소", style: .cancel))
        alert.addAction(UIAlertAction(title: "확인", style: .destructive) { _ in
            onConfirm()
        })
        present(alert, animated: true)
    }

    // 댓글 수정 — Android UpdateReplyActivity 대응 별도 화면으로 진입
    private func presentEditReply(entry: (key: String, value: ReplyItem)) {
        let updateReplyViewController = UpdateReplyViewController(articleKey: pendingArticleKey, replyKey: entry.key, reply: entry.value.reply ?? "")

        updateReplyViewController.onUpdated = { [weak self] in
            self?.viewModel.fetchReplyList()
        }
        navigationController?.pushViewController(updateReplyViewController, animated: true)
    }

    // Android: CreateArticleActivity에 제목/내용을 실어 수정 모드(type 1)로 진입
    private func editArticle() {
        guard let item = currentArticleItem,
              let writeViewController = storyboard?.instantiateViewController(withIdentifier: "WriteViewController") as? WriteViewController else {
            return
        }
        writeViewController.groupId = pendingGroupId
        writeViewController.groupKey = pendingGroupKey
        writeViewController.articleKey = pendingArticleKey
        writeViewController.contents = [WriteItem.TextItem(item.title ?? "", item.content ?? "")] + item.images.map { WriteItem.RemoteImageItem($0) }
        writeViewController.youTubeItem = item.youtube
        writeViewController.pollItem = viewModel.poll ?? item.poll
        writeViewController.onArticleChanged = { [weak self] in
            self?.viewModel.refresh()
            self?.onArticleChanged?()
        }
        navigationController?.pushViewController(writeViewController, animated: true)
    }

    private func setupSendButton() {
        toolbarView.addTopDivider()
        updateSendButtonState()
    }

    private func updateSendButtonState() {
        let hasText = !(inputTextView.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        sendButton.applyReplySendButtonStyle(isActive: hasText)
    }

    // 댓글 수정 등 다른 화면으로 push 후 돌아와도 키보드 노티가 다시 구독되도록 appear/disappear 쌍으로 관리
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillChangeFrame), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        scrollToBottomIfNeeded()
    }

    // 레이아웃이 잡힐 시간을 둔다 (Android setListViewBottom과 같은 0.5초). 댓글이 늦게 도착하면 한 번 더 내려간다
    private func scrollToBottomIfNeeded() {
        if scrollsToBottom {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                if let self = self, self.scrollsToBottom {
                    // 0번은 게시글 본문이라 항상 있고, 댓글은 그 뒤에 온다
                    let lastItem = self.collectionView.numberOfItems(inSection: 0) - 1

                    self.collectionView.scrollToItem(at: IndexPath(item: lastItem, section: 0), at: .bottom, animated: true)
                    self.staysAtBottom = true
                    if lastItem > 0 {
                        self.scrollsToBottom = false
                    }
                }
            }
        }
    }

    // 이미지를 받으면 본문 높이를 원본 비율에 맞춰 다시 잡는다. 재생 중인 영상이 끊기지 않도록 목록을 다시 읽지 않고 크기만 바꾼다
    private func updateImageRatio(_ image: UIImage, for urlString: String) {
        let ratio = ArticleDetailCollectionViewCell.ratio(of: image)

        if imageRatios[urlString] != ratio {
            imageRatios[urlString] = ratio
            collectionView.collectionViewLayout.invalidateLayout()
            if staysAtBottom {
                DispatchQueue.main.async { [weak self] in
                    if let self = self, self.staysAtBottom {
                        self.collectionView.layoutIfNeeded()
                        self.collectionView.scrollToItem(at: IndexPath(item: self.collectionView.numberOfItems(inSection: 0) - 1, section: 0), at: .bottom, animated: false)
                    }
                }
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        NotificationCenter.default.removeObserver(self)
    }

    @IBAction func actionSend(_ sender: UIButton) {
        guard let text = inputTextView.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        viewModel.addReply(text: text)
        hasReplyChanged = true
        inputTextView.text = ""
        updateSendButtonState()
        view.endEditing(true)
    }

    @objc func keyboardWillChangeFrame(_ notification: Notification) {
        if let endFrame = ((notification as NSNotification).userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue {
            toolbarBottomConstraint?.constant = {
                var keyboardHeight = view.bounds.height - endFrame.origin.y

                if keyboardHeight > 0 {
                    keyboardHeight -= view.safeAreaInsets.bottom
                }
                return -(keyboardHeight)
            }()
        }
        view.layoutIfNeeded()
    }

    @objc func tapGestureHandler() {
        view.endEditing(true)
    }

    func receiveItem(groupId: String, groupKey: String, articleKey: String, articleItem: ArticleItem) {
        pendingGroupId = groupId
        pendingGroupKey = groupKey
        pendingArticleKey = articleKey
        pendingArticleItem = articleItem
    }

    private func observeViewModel() {
        viewModel.$articleItem
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.collectionView.reloadData()
            }
            .store(in: &cancellables)
        viewModel.$replyItemList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.collectionView.reloadData()
                // 댓글 추가/삭제 성공으로 갱신된 경우 피드의 댓글 수도 새로고침
                if self?.hasReplyChanged == true {
                    self?.hasReplyChanged = false
                    self?.onArticleChanged?()
                }
                self?.scrollToBottomIfNeeded()
            }
            .store(in: &cancellables)
        viewModel.$poll
            .receive(on: DispatchQueue.main)
            .sink { [weak self] poll in
                self?.updatePoll(poll)
            }
            .store(in: &cancellables)
        // 목록으로 돌아가면 참여 인원이 맞도록 피드를 새로 읽는다
        viewModel.voteSucceeded
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in
                self?.onArticleChanged?()
            }
            .store(in: &cancellables)
        viewModel.voteFailed
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in
                self?.pollView.reset()
            }
            .store(in: &cancellables)
        viewModel.voters
            .receive(on: DispatchQueue.main)
            .sink { [weak self] voters in
                let alert = UIAlertController(title: "\(voters.option) (\(voters.names.count)명)", message: voters.names.joined(separator: "\n"), preferredStyle: .alert)

                alert.addAction(UIAlertAction(title: "확인", style: .default))
                self?.present(alert, animated: true)
            }
            .store(in: &cancellables)
        viewModel.$isArticleRemoved
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isRemoved in
                if isRemoved {
                    self?.onArticleChanged?()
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

    // 재생 중인 영상이 끊기지 않도록 목록을 다시 읽지 않고 투표 내용과 본문 높이만 바꾼다
    private func updatePoll(_ poll: PollItem?) {
        pollView.setPoll(poll, uid: viewModel.user?.uid)
        collectionView.collectionViewLayout.invalidateLayout()
        collectionView.cellForItem(at: IndexPath(item: 0, section: 0))?.setNeedsLayout()
    }

    private var currentArticleItem: ArticleItem? {
        return viewModel.articleItem ?? pendingArticleItem
    }
}

extension ArticleViewController: UIGestureRecognizerDelegate {
    // 영상과 투표 위의 터치는 키보드를 내리는 탭으로 가로채지 않는다
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        return touch.view?.isDescendant(of: youTubePlayerView) != true && touch.view?.isDescendant(of: pollView) != true
    }
}

extension ArticleViewController: UITextViewExtensionDelegate {
    func textViewDidChange(_ textView: UITextView) {
        updateSendButtonState()
    }

    private func increaseHeight(textView: UITextViewExtension, willChangeHeight height: CGFloat) {
        self.view.layoutIfNeeded()
    }
}

extension ArticleViewController: UICollectionViewDelegate {
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        staysAtBottom = false
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        // 댓글 롱탭 대응 — 본인 댓글은 삭제, 다른 사람 댓글은 신고 (Android의 컨텍스트 메뉴 대응)
        guard indexPath.row > 0 else {
            return
        }
        let entry = viewModel.replyItemList[indexPath.row - 1]
        let alert = UIAlertController(title: "댓글", message: nil, preferredStyle: .actionSheet)

        if entry.value.uid == viewModel.user?.uid {
            alert.addAction(UIAlertAction(title: "삭제", style: .destructive) { [weak self] _ in
                self?.confirmDelete(title: "댓글 삭제", message: "댓글을 삭제하시겠습니까?") { [weak self] in
                    self?.viewModel.removeReply(replyKey: entry.key)
                    self?.hasReplyChanged = true
                }
            })
        } else {
            alert.addAction(UIAlertAction(title: "댓글 신고", style: .destructive) { [weak self] _ in
                self?.reportReply(entry: entry)
            })
        }
        alert.addAction(UIAlertAction(title: "취소", style: .cancel))
        present(alert, animated: true)
    }
}

extension ArticleViewController: UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        if indexPath.row == 0 {
            guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "articleDetailCell", for: indexPath) as? ArticleDetailCollectionViewCell else {
                fatalError()
            }
            if let articleItem = currentArticleItem {
                cell.onImageLoaded = { [weak self] urlString, image in
                    self?.updateImageRatio(image, for: urlString)
                }
                cell.bind(articleItem, imageRatios: imageRatios, youTubePlayerView: youTubePlayerView, pollView: pollView)
            }
            return cell
        }
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "replyCell", for: indexPath) as? ReplyCollectionViewCell else {
            fatalError()
        }
        let entry = viewModel.replyItemList[indexPath.row - 1]

        // 본인 댓글은 스와이프로 수정/삭제 (Android 컨텍스트 메뉴의 댓글 수정/삭제 대응)
        cell.bind(entry.value, isMine: entry.value.uid == viewModel.user?.uid)
        cell.onEditClick = { [weak self] in
            self?.presentEditReply(entry: entry)
        }
        cell.onDeleteClick = { [weak self] in
            self?.confirmDelete(title: "댓글 삭제", message: "댓글을 삭제하시겠습니까?") { [weak self] in
                self?.viewModel.removeReply(replyKey: entry.key)
                self?.hasReplyChanged = true
            }
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return 1 + viewModel.replyItemList.count
    }
}

extension ArticleViewController: UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        guard let flowLayout = collectionViewLayout as? UICollectionViewFlowLayout else { return CGSize() }
        let width = collectionView.frame.width - (flowLayout.sectionInset.left + flowLayout.sectionInset.right)

        if indexPath.row == 0 {
            guard let item = currentArticleItem else {
                return CGSize(width: width, height: 220)
            }
            // Android article_detail처럼 본문(빈 값 숨김)+이미지 전부 나열 기준 가변 높이
            // 피드에서 이미 받아 둔 이미지는 처음부터 제 높이로 보여준다
            for urlString in item.images where imageRatios[urlString] == nil {
                imageRatios[urlString] = ImageLoader.shared.cachedImage(for: urlString).map(ArticleDetailCollectionViewCell.ratio(of:))
            }
            return CGSize(width: width, height: ArticleDetailCollectionViewCell.height(for: item, width: width, imageRatios: imageRatios, pollView: pollView))
        }
        // 댓글: 패딩 8 + 이름 18 + 본문 + 날짜 14 + 패딩 (ReplyCollectionViewCell 레이아웃과 동일 값)
        let reply = viewModel.replyItemList[indexPath.row - 1].value
        let replyHeight = heightForText(reply.reply, font: .systemFont(ofSize: 14), width: width - 69)
        return CGSize(width: width, height: max(61, 8 + 18 + 2 + replyHeight + 2 + 14 + 8))
    }

    private func heightForText(_ text: String?, font: UIFont, width: CGFloat) -> CGFloat {
        guard let text = text, !text.isEmpty else {
            return 0
        }
        let rect = (text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil)
        return ceil(rect.height)
    }
}

// Android UpdateReplyActivity 대응 — 댓글 수정 전용 화면 (pbxproj 미수정 방침으로 이 파일에 정의)
class UpdateReplyViewController: UIViewController {
    var onUpdated: (() -> Void)?

    private let viewModel: UpdateReplyViewModel

    private let replyTextView = UITextView()

    private let initialReply: String

    private var cancellables = Set<AnyCancellable>()

    init(articleKey: String, replyKey: String, reply: String) {
        self.viewModel = InjectorUtils.provideUpdateReplyViewModel(articleKey: articleKey, replyKey: replyKey)
        self.initialReply = reply
        super.init(nibName: nil, bundle: nil)
        title = "댓글 수정"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        // Android menu/write.xml: 우측 상단 "전송"
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "전송", style: .plain, target: self, action: #selector(actionSend))
        replyTextView.translatesAutoresizingMaskIntoConstraints = false
        replyTextView.font = .systemFont(ofSize: 16)
        replyTextView.textContainerInset = UIEdgeInsets(top: 10, left: 6, bottom: 10, right: 6)
        replyTextView.text = initialReply
        view.addSubview(replyTextView)
        NSLayoutConstraint.activate([
            replyTextView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            replyTextView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            replyTextView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            replyTextView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
        ])
        observeViewModel()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        replyTextView.becomeFirstResponder()
    }

    @objc private func actionSend() {
        viewModel.setReply(text: replyTextView.text ?? "")
    }

    private func observeViewModel() {
        viewModel.$updatedReply
            .receive(on: DispatchQueue.main)
            .sink { [weak self] updatedReply in
                if updatedReply != nil {
                    self?.onUpdated?()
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
}
