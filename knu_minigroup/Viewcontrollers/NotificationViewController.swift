//
//  NotificationViewController.swift
//  knu_minigroup
//
//  Android의 activity.NotificationActivity 대응 — 알림 목록. 누르면 읽음 처리하고 채팅방/게시글로 이동한다
//

import UIKit
import Combine

class NotificationViewController: UIViewController, UITableViewDelegate, UITableViewDataSource {
    // 푸시를 눌러 모달로 띄운 경우 true — 뒤로 갈 화면이 없으므로 닫기 버튼을 보인다
    var showsCloseButton = false

    private let tableView = UITableView()

    private let viewModel = InjectorUtils.provideNotificationViewModel()

    private var cancellables = Set<AnyCancellable>()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "알림"
        view.backgroundColor = .white
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.backgroundColor = .white
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 80
        tableView.separatorInset = .zero
        tableView.separatorColor = UIColor(white: 0.96, alpha: 1)
        tableView.tableFooterView = UIView()

        tableView.register(NotificationTableViewCell.self, forCellReuseIdentifier: "notificationCell")
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        if showsCloseButton {
            navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .close, target: self, action: #selector(closeClick))
        }
        observeViewModel()
        viewModel.observeNotifications()
    }

    @objc private func closeClick() {
        dismiss(animated: true)
    }

    // 푸시를 눌러 들어온 경우에도 이 메소드로 해당 화면을 연다
    func openNotification(key: String, notificationItem: NotificationItem) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)

        if !notificationItem.read {
            viewModel.markAsRead(key: key)
        }
        NotificationHelper.shared.removeDeliveredNotification(key: key)
        switch notificationItem.type {
        case NotificationItem.typeChat:
            guard let chatViewController = storyboard.instantiateViewController(withIdentifier: "ChatViewController") as? ChatViewController else {
                return
            }
            chatViewController.receiver = notificationItem.targetId
            chatViewController.isGroupChat = notificationItem.groupChat
            chatViewController.chatName = notificationItem.groupChat ? notificationItem.groupName : notificationItem.fromUserName
            navigationController?.pushViewController(chatViewController, animated: true)
        case NotificationItem.typeReply:
            guard let articleViewController = storyboard.instantiateViewController(withIdentifier: "ArticleViewController") as? ArticleViewController else {
                return
            }
            var articleItem = ArticleItem()

            articleItem.uid = viewModel.user?.uid // 댓글 알림은 게시글 작성자에게만 온다
            articleViewController.receiveItem(groupId: "", groupKey: notificationItem.groupKey ?? "", articleKey: notificationItem.targetId, articleItem: articleItem)
            navigationController?.pushViewController(articleViewController, animated: true)
        default:
            break
        }
    }

    private func observeViewModel() {
        viewModel.$notificationItemList
            .combineLatest(viewModel.$isLoading)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notificationItemList, isLoading in
                self?.tableView.backgroundView = notificationItemList.isEmpty ? self?.makeBackgroundView(isLoading: isLoading) : nil
                self?.tableView.reloadData()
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

    private func makeBackgroundView(isLoading: Bool) -> UIView {
        if isLoading {
            let indicatorView = UIActivityIndicatorView(style: .medium)

            indicatorView.startAnimating()
            return indicatorView
        }
        let label = UILabel()
        let text = NSMutableAttributedString(string: "🔔\n", attributes: [.font: UIFont.systemFont(ofSize: 48)])

        text.append(NSAttributedString(string: "알림이 없어요\n", attributes: [.font: UIFont.boldSystemFont(ofSize: 18), .foregroundColor: UIColor(white: 0.2, alpha: 1)]))
        text.append(NSAttributedString(string: "내 게시글의 새 댓글과 새 채팅 메시지를\n여기에서 알려드릴게요", attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor(white: 0.4, alpha: 1)]))
        label.attributedText = text
        label.numberOfLines = 0
        label.textAlignment = .center
        return label
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return viewModel.notificationItemList.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "notificationCell", for: indexPath) as? NotificationTableViewCell else {
            fatalError()
        }
        cell.bind(viewModel.notificationItemList[indexPath.row].value)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let entry = viewModel.notificationItemList[indexPath.row]

        tableView.deselectRow(at: indexPath, animated: true)
        openNotification(key: entry.key, notificationItem: entry.value)
    }
}
