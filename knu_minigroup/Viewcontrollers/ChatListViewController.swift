//
//  ChatListViewController.swift
//  knu_minigroup
//
//  Android의 fragment.ChatListFragment 대응 — 드로어 "채팅 목록". 누르면 채팅방으로 이동한다
//

import UIKit
import Combine

class ChatListViewController: UIViewController, UITableViewDelegate, UITableViewDataSource {
    private let tableView = UITableView()

    private let viewModel = InjectorUtils.provideChatListViewModel()

    private var cancellables = Set<AnyCancellable>()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "채팅 목록"
        view.backgroundColor = .white
        navigationItem.leftBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "line.3.horizontal"), style: .plain, target: self, action: #selector(openDrawer))
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.backgroundColor = .white
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 80
        tableView.separatorInset = .zero
        tableView.separatorColor = UIColor(white: 0.96, alpha: 1)
        tableView.tableFooterView = UIView()

        tableView.register(ChatRoomTableViewCell.self, forCellReuseIdentifier: "chatRoomCell")
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        addRefreshControl()
        observeViewModel()
    }

    // 화면이 보이는 동안에는 새 메시지가 오면 목록이 바로 갱신된다
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        viewModel.fetchChatRoomList()
        viewModel.observeChatRoomList()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        viewModel.removeChatRoomListObserver()
    }

    @objc private func openDrawer() {
        if let drawerController = navigationController?.parent as? DrawerController {
            drawerController.setDrawerState(.opened, animated: true)
        }
    }

    @objc private func refreshControlDidChangeValue(refreshControl: UIRefreshControl) {
        viewModel.fetchChatRoomList()
        refreshControl.endRefreshing()
    }

    private func addRefreshControl() {
        let refreshControl = UIRefreshControl()

        refreshControl.addTarget(self, action: #selector(refreshControlDidChangeValue), for: .valueChanged)
        tableView.refreshControl = refreshControl
    }

    private func observeViewModel() {
        viewModel.$chatRoomItemList
            .combineLatest(viewModel.$isLoading)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] chatRoomItemList, isLoading in
                self?.tableView.backgroundView = chatRoomItemList.isEmpty ? self?.makeBackgroundView(isLoading: isLoading) : nil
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
        } else {
            let label = UILabel()
            let text = NSMutableAttributedString(string: "💬\n", attributes: [.font: UIFont.systemFont(ofSize: 48)])

            text.append(NSAttributedString(string: "채팅이 없어요\n", attributes: [.font: UIFont.boldSystemFont(ofSize: 18), .foregroundColor: UIColor(white: 0.2, alpha: 1)]))
            text.append(NSAttributedString(string: "그룹에 가입하거나 1:1 채팅을 시작하면\n여기에서 볼 수 있어요", attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor(white: 0.4, alpha: 1)]))
            label.attributedText = text
            label.numberOfLines = 0
            label.textAlignment = .center
            return label
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return viewModel.chatRoomItemList.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "chatRoomCell", for: indexPath) as? ChatRoomTableViewCell else {
            fatalError()
        }
        cell.bind(viewModel.chatRoomItemList[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let chatRoomItem = viewModel.chatRoomItemList[indexPath.row]

        tableView.deselectRow(at: indexPath, animated: true)
        if let chatViewController = UIStoryboard(name: "Main", bundle: nil).instantiateViewController(withIdentifier: "ChatViewController") as? ChatViewController {
            chatViewController.receiver = chatRoomItem.receiver
            chatViewController.isGroupChat = chatRoomItem.isGroupChat
            chatViewController.chatName = chatRoomItem.name
            navigationController?.pushViewController(chatViewController, animated: true)
        }
    }
}
