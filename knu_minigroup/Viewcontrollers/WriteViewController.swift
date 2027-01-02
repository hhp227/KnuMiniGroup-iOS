//
//  WriteViewController.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2021/03/19.
//  Copyright © 2021 홍희표. All rights reserved.
//

import UIKit
import MobileCoreServices
import Combine

class WriteViewController: UIViewController, UITableViewDelegate, UITableViewDataSource, UIImagePickerControllerDelegate & UINavigationControllerDelegate {
    @IBOutlet weak var tableView: UITableView!

    @IBOutlet weak var toolBarStackView: UIStackView!

    @IBOutlet weak var stackViewBottomConstraint: NSLayoutConstraint!

    var contents: Array<WriteItem> = [WriteItem.TextItem("", "")]

    var groupId = ""

    var groupKey = ""

    // 수정 모드일 경우에만 값이 있음
    var articleKey: String?

    // 수정할 글에 첨부된 유튜브 영상. 넘기지 않으면 저장할 때 영상이 지워진다. 화면이 열리면 contents로 옮겨진다
    var youTubeItem: YouTubeItem?

    // 수정할 글에 첨부된 투표. 넘기지 않으면 저장할 때 투표가 지워진다. 화면이 열리면 contents로 옮겨진다
    var pollItem: PollItem?

    // 작성/수정 완료 시 피드 갱신용 (Android의 CreateArticleActivity 결과 → refresh 대응)
    var onArticleChanged: (() -> Void)?

    // 수정 모드 프리필은 최초 표시 때 한 번만 — 이후 reload에서 사용자가 입력 중인 텍스트를 덮어쓰지 않도록
    private var hasBoundInitialText = false

    // 첨부 이미지를 보느라 입력 셀이 화면 밖으로 밀려나도 전송할 때 글을 읽을 수 있도록 잡아 둔다
    private var inputTextCell: WriteInputTextTableViewCell?

    private var viewModel: CreateArticleViewModel!

    private var cancellables = Set<AnyCancellable>()

    override func viewDidLoad() {
        super.viewDidLoad()
        viewModel = InjectorUtils.provideCreateArticleViewModel(groupId: groupId, groupKey: groupKey, articleKey: articleKey)
        // 글 항목 다음부터가 첨부이므로, 저장된 위치(앞에 있는 이미지 수)에 하나를 더한 자리에 넣는다
        if let youTubeItem = youTubeItem {
            contents.insert(WriteItem.VideoItem(youTubeItem), at: min(max(youTubeItem.position, 0) + 1, contents.count))
        }
        if let pollItem = pollItem {
            contents.append(WriteItem.PollAttachment(pollItem))
        }
        tableView.delegate = self
        tableView.dataSource = self

        NotificationCenter.default.addObserver(self, selector: #selector(handleKeyboardNotification(_:)), name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleKeyboardNotification(_:)), name: UIResponder.keyboardWillHideNotification, object: nil)
        addToolBarTopSeparator()
        observeViewModel()
    }

    // Android 작성 화면과 동일하게 첨부 툴바 위에 구분선을 둔다 (스토리보드 제약은 건드리지 않고 얹기만 한다)
    private func addToolBarTopSeparator() {
        let separator = UIView()

        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.backgroundColor = .opaqueSeparator
        view.addSubview(separator)
        NSLayoutConstraint.activate([
            separator.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: toolBarStackView.topAnchor),
            separator.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale)
        ])
    }

    private func observeViewModel() {
        viewModel.$isDone
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isDone in
                if isDone {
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
    
    /*override func viewDidAppear(_ animated: Bool) {
        if let selectedIndexPath = tableView.indexPathForSelectedRow {
            tableView.reloadRows(at: [selectedIndexPath], with: .automatic)
        }
    }*/
    
    override func viewWillDisappear(_ animated: Bool) {
        NotificationCenter.default.removeObserver(self, name: UIResponder.keyboardWillShowNotification, object: view.window)
        NotificationCenter.default.removeObserver(self, name: UIResponder.keyboardWillHideNotification, object: view.window)
    }
    
    @IBAction func actionSend(_ sender: UIBarButtonItem) {
        if let textInputCell = inputTextCell {
            guard !textInputCell.inputTitleTextView.text.isEmpty else {
                view.makeToast(message: "제목을 입력하세요.")
                return
            }
            guard !textInputCell.inputContentTextView.text.isEmpty || hasVideo || pollIndex != nil else {
                view.makeToast(message: "내용을 입력하세요.")
                return
            }
            viewModel.actionSend(title: textInputCell.inputTitleTextView.text, content: textInputCell.inputContentTextView.text, contents: contents)
        }
    }
    
    @IBAction func actionImage(_ sender: UIButton) {
        let imagePicker = UIImagePickerController()
        let galleryAction = UIAlertAction(title: "갤러리", style: UIAlertAction.Style.default) { _ in
            if UIImagePickerController.isSourceTypeAvailable(.photoLibrary) {
                imagePicker.delegate = self
                imagePicker.sourceType = .photoLibrary
                imagePicker.mediaTypes = [kUTTypeImage as String]
                imagePicker.allowsEditing = true
                
                self.present(imagePicker, animated: true, completion: nil)
            } else {
                self.showAlert(title: "카메라 접근 불가", style: UIAlertController.Style.alert, UIAlertAction(title: "확인", style: UIAlertAction.Style.default, handler: nil))
            }
        }
        let cameraAction = UIAlertAction(title: "카메라", style: UIAlertAction.Style.default) { _ in
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                imagePicker.delegate = self
                imagePicker.sourceType = .camera
                imagePicker.mediaTypes = [kUTTypeImage as String]
                imagePicker.allowsEditing = true
                
                self.present(imagePicker, animated: true, completion: nil)
            } else {
                self.showAlert(title: "카메라 접근 불가", style: UIAlertController.Style.alert, UIAlertAction(title: "확인", style: UIAlertAction.Style.default, handler: nil))
            }
        }
        let cancelAction = UIAlertAction(title: "취소", style: UIAlertAction.Style.cancel, handler: nil)
        
        showAlert(title: "이미지 선택", style: UIAlertController.Style.actionSheet, galleryAction, cameraAction, cancelAction)
    }
    
    private var hasVideo: Bool {
        return contents.contains {
            if case .VideoItem = $0 {
                return true
            } else {
                return false
            }
        }
    }

    private var pollIndex: Int? {
        return contents.firstIndex {
            if case .PollAttachment = $0 {
                return true
            } else {
                return false
            }
        }
    }

    @IBAction func actionPoll(_ sender: UIButton) {
        if pollIndex != nil {
            view.makeToast(message: "투표는 하나만 첨부 할수 있습니다.")
        } else {
            presentPollEditor(nil)
        }
    }

    private func presentPollEditor(_ pollItem: PollItem?) {
        let pollEditViewController = PollEditViewController(pollItem: pollItem)

        pollEditViewController.onEdited = { [weak self] pollItem in
            self?.setPoll(pollItem)
        }
        present(UINavigationController(rootViewController: pollEditViewController), animated: true)
    }

    // 투표는 글에 하나만 첨부하므로 이미 있으면 그 자리에서 바꾼다
    private func setPoll(_ pollItem: PollItem) {
        if let pollIndex = pollIndex {
            contents[pollIndex] = WriteItem.PollAttachment(pollItem)
            tableView.reloadRows(at: [IndexPath(row: pollIndex, section: 0)], with: .automatic)
        } else {
            contents.append(WriteItem.PollAttachment(pollItem))
            tableView.insertRows(at: [IndexPath(row: contents.count - 1, section: 0)], with: .automatic)
        }
    }

    private func editPoll(_ pollItem: PollItem) {
        if pollItem.totalVoteCount > 0 {
            view.makeToast(message: "이미 투표한 사람이 있어 투표를 수정할 수 없습니다.")
        } else {
            presentPollEditor(pollItem)
        }
    }

    private func makePollCell(_ pollItem: PollItem) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "poll") ?? UITableViewCell(style: .default, reuseIdentifier: "poll")
        let lines = ["[투표] \(pollItem.question)"] + pollItem.options.map { "○ \($0)" } + [pollItem.anonymous ? "익명 투표" : "공개 투표"]

        cell.textLabel?.text = lines.joined(separator: "\n")
        cell.textLabel?.font = .systemFont(ofSize: 14)
        cell.textLabel?.numberOfLines = 0
        cell.backgroundColor = .secondarySystemBackground
        return cell
    }

    private func searchVideo() {
        guard !hasVideo else {
            view.makeToast(message: "동영상은 하나만 첨부 할수 있습니다.")
            return
        }
        let youtubeSearchViewController = YoutubeSearchViewController()

        youtubeSearchViewController.onSelect = { [weak self] youTubeItem in
            self?.appendVideo(youTubeItem)
        }
        navigationController?.pushViewController(youtubeSearchViewController, animated: true)
    }

    private func appendVideo(_ youTubeItem: YouTubeItem) {
        contents.append(WriteItem.VideoItem(youTubeItem))
        tableView.insertRows(at: [IndexPath(row: contents.count - 1, section: 0)], with: .automatic)
    }

    @IBAction func actionVideo(_ sender: UIButton) {
        let youTubeAction = UIAlertAction(title: "유튜브", style: UIAlertAction.Style.default) { [weak self] _ in
            self?.searchVideo()
        }

        showAlert(title: "동영상 선택", style: UIAlertController.Style.actionSheet, youTubeAction, UIAlertAction(title: "취소", style: UIAlertAction.Style.cancel, handler: nil))
    }
    
    /*
    // MARK: - Navigation

    // In a storyboard-based application, you will often want to do a little preparation before navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        // Get the new view controller using segue.destination.
        // Pass the selected object to the new view controller.
    }
    */
    
    @objc func handleKeyboardNotification(_ notification: NSNotification) {
        if let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue {
            let keyboardRectangle = keyboardFrame.cgRectValue
            let isKeyboardShowing = notification.name == UIResponder.keyboardWillShowNotification
            
            UIView.animate(withDuration: 0, delay: 0, options: UIView.AnimationOptions.curveEaseOut, animations: {
                self.stackViewBottomConstraint.constant = isKeyboardShowing ? -keyboardRectangle.height : 0
                
                self.excludeBottomPadding { isKeyboardShowing ? $0 + $1 : $0 * $1 }
                self.view.layoutIfNeeded()
            }, completion: { (completed) in
                /*if isKeyboardShowing {
                    let indexPath = IndexPath(item: self.data.count - 1, section: 0)
                    
                    print("Keyboard Showing")
                    self.tableView.scrollToRow(at: indexPath, at: .bottom, animated: true)
                }*/
            })
        }
    }
    
    /*@objc private func keyboardWillShow(_ notification: Notification) {
        if let keyboardFrame: NSValue = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue {
            let keyboardRectangle = keyboardFrame.cgRectValue
            let keyboardHeight = keyboardRectangle.height
            toolBarStackView.frame.origin.y -= keyboardHeight
            
            excludeBottomPadding { $0 + $1 }
        }
        print("show")
        print({ () -> Bool in
            guard let keyboardWindowClass = NSClassFromString("UIRemoteKeyboardWindow") else {
                return false
            }
                return UIApplication.shared.windows.contains(where: { $0.isKind(of: keyboardWindowClass) })
            }())
    }
    
    @objc private func keyboardWillHide(_ notification: Notification) {
        if let keyboardFrame: NSValue = notification.userInfo?[UIResponder.keyboardFrameBeginUserInfoKey] as? NSValue {
            let keyboardRectangle = keyboardFrame.cgRectValue
            let keyboardHeight = keyboardRectangle.height
            toolBarStackView.frame.origin.y += keyboardHeight
            
            excludeBottomPadding { $0 - $1 }
        }
        print("hide")
        print({ () -> Bool in
            guard let keyboardWindowClass = NSClassFromString("UIRemoteKeyboardWindow") else {
                return false
            }
                return UIApplication.shared.windows.contains(where: { $0.isKind(of: keyboardWindowClass) })
            }())
    }
    
    private func excludeBottomPadding(function: (CGFloat, CGFloat) -> CGFloat) {
        if #available(iOS 11.0, *) {
            let window = UIApplication.shared.windows.first { $0.isKeyWindow }
            let bottomPadding = window?.safeAreaInsets.bottom
            toolBarStackView.frame.origin.y = function(toolBarStackView.frame.origin.y, bottomPadding!)
        }
    }*/
    
    private func excludeBottomPadding(function: (CGFloat, CGFloat) -> CGFloat) {
        if #available(iOS 11.0, *) {
            let window = UIApplication.shared.windows.first { $0.isKeyWindow }
            
            if let bottomPadding = window?.safeAreaInsets.bottom {
                stackViewBottomConstraint.constant = function(stackViewBottomConstraint.constant, bottomPadding)
            }
        }
    }
    
    private func showAlert(title: String?, message: String? = nil, style: UIAlertController.Style, _ actions: UIAlertAction...) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: style)
        
        actions.forEach(alert.addAction)
        present(alert, animated: true, completion: nil)
    }
    
    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        if case let .ImageItem(imageContent) = contents[indexPath.row] {
            let imageCrop = imageContent.size.width / imageContent.size.height
            return tableView.frame.width / imageCrop
        } else if case .RemoteImageItem = contents[indexPath.row] {
            // 받기 전에는 원본 비율을 알 수 없어 상세 화면처럼 16:9로 둔다
            return tableView.frame.width * 9 / 16
        } else if case .VideoItem = contents[indexPath.row] {
            return tableView.frame.width * 9 / 16
        } else {
            return UITableView.automaticDimension
        }
    }
    
    func tableView(_ tableView: UITableView, willSelectRowAt indexPath: IndexPath) -> IndexPath? {
        return indexPath.row != 0 ? indexPath : nil
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let deleteAction = UIAlertAction(title: "삭제", style: UIAlertAction.Style.default, handler: { _ in
            self.contents.remove(at: indexPath.row)
            tableView.deleteRows(at: [indexPath], with: UITableView.RowAnimation.automatic)
        })
        let cancelAction = UIAlertAction(title: "취소", style: UIAlertAction.Style.cancel, handler: nil)

        if case let .PollAttachment(pollItem) = contents[indexPath.row] {
            showAlert(title: "작업선택", style: UIAlertController.Style.actionSheet, UIAlertAction(title: "수정", style: UIAlertAction.Style.default, handler: { [weak self] _ in
                self?.editPoll(pollItem)
            }), deleteAction, cancelAction)
        } else if tableView.cellForRow(at: indexPath) is ImageTableViewCell {
            showAlert(title: "작업선택", style: UIAlertController.Style.actionSheet, deleteAction, cancelAction)
        }
        tableView.deselectRow(at: indexPath, animated: true)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return contents.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if case let .TextItem(title, content) = contents[indexPath.row], let inputTextCell = tableView.dequeueReusableCell(withIdentifier: "inputText", for: indexPath) as? WriteInputTextTableViewCell {
            if !hasBoundInitialText {
                hasBoundInitialText = true

                inputTextCell.setText(title: title, content: content)
            } else if let previousCell = self.inputTextCell, previousCell !== inputTextCell {
                // 재사용 셀이 새로 만들어졌으면 입력하던 글을 옮긴다
                inputTextCell.setText(title: previousCell.inputTitleTextView.text, content: previousCell.inputContentTextView.text)
            }
            self.inputTextCell = inputTextCell
            inputTextCell.heightDelegateFunc = { (cell, textView) -> Void in
                let size = textView.bounds.size
                let newSize = tableView.sizeThatFits(CGSize(width: size.width, height: CGFloat.greatestFiniteMagnitude))
                
                if size.height != newSize.height {
                    UIView.setAnimationsEnabled(false)
                    tableView.beginUpdates()
                    tableView.endUpdates()
                    UIView.setAnimationsEnabled(true)
                    if let thisIndexPath = tableView.indexPath(for: cell) {
                        tableView.scrollToRow(at: thisIndexPath, at: .bottom, animated: false)
                    }
                }
            }
            return inputTextCell
        } else if case let .PollAttachment(pollItem) = contents[indexPath.row] {
            return makePollCell(pollItem)
        } else {
            let cell = tableView.dequeueReusableCell(withIdentifier: "image", for: indexPath) as? ImageTableViewCell
            
            cell?.isVideo = false
            if case let .ImageItem(imageContent) = contents[indexPath.row] {
                cell?.contentImageView.loadImage(nil, emptyImage: imageContent)
            } else if case let .RemoteImageItem(imageUrl) = contents[indexPath.row] {
                cell?.contentImageView.loadImage(imageUrl)
            } else if case let .VideoItem(youTubeItem) = contents[indexPath.row] {
                cell?.isVideo = true
                cell?.contentImageView.loadImage(youTubeItem.thumbnail)
            }
            return cell!
        }
    }
    
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        let mediaType = info[UIImagePickerController.InfoKey.mediaType] as! NSString
        
        if mediaType.isEqual(to: kUTTypeImage as NSString as String) {
            let originalImage = info[UIImagePickerController.InfoKey.originalImage] as? UIImage
            let editedImage = info[UIImagePickerController.InfoKey.editedImage] as? UIImage
            
            // TODO if flagImageSave {} 작성해줘야함 아마 카메라로 찍었을때 찍은 사진이 포토갤러리에 저장되게 하는 내용을 작성할 예정
            contents.append(WriteItem.ImageItem(editedImage!))
            tableView.insertRows(at: [IndexPath.init(row: contents.count - 1, section: 0)], with: UITableView.RowAnimation.automatic)
        }
        dismiss(animated: true, completion: nil)
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        dismiss(animated: true, completion: nil)
    }
}
