//
//  RequestViewController.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2020/09/21.
//  Copyright © 2020 홍희표. All rights reserved.
//
//  가입 신청중인 소모임 (Android의 RequestActivity 대응) — 코드 기반 테이블
//

import UIKit
import Combine

class RequestViewController: UIViewController, UITableViewDelegate, UITableViewDataSource {
    private let tableView = UITableView()

    private let viewModel = InjectorUtils.provideRequestViewModel()

    private var cancellables = Set<AnyCancellable>()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "가입신청중인 소모임"
        view.backgroundColor = .systemBackground
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self

        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 104

        // Android는 Find와 동일한 group_list_item 행을 사용
        tableView.register(GroupTableViewCell.self, forCellReuseIdentifier: "requestCell")
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        observeViewModel()
        viewModel.fetchGroupList()
    }

    private func observeViewModel() {
        viewModel.$groupItemList
            .combineLatest(viewModel.$isLoading)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] groupItemList, isLoading in
                self?.tableView.backgroundView = groupItemList.isEmpty ? self?.makeBackgroundView(isLoading: isLoading) : nil
                self?.tableView.separatorStyle = groupItemList.isEmpty ? .none : .singleLine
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

    // 불러오는 동안에는 인디케이터를, 다 읽었는데 비어 있으면 안내를 보여준다
    private func makeBackgroundView(isLoading: Bool) -> UIView {
        if isLoading {
            let indicatorView = UIActivityIndicatorView(style: .medium)

            indicatorView.startAnimating()
            return indicatorView
        } else {
            let label = UILabel()
            let text = NSMutableAttributedString(string: "📭\n", attributes: [.font: UIFont.systemFont(ofSize: 48)])

            text.append(NSAttributedString(string: "가입신청중인 그룹이 없어요\n", attributes: [.font: UIFont.boldSystemFont(ofSize: 18), .foregroundColor: UIColor.label]))
            text.append(NSAttributedString(string: "그룹찾기에서 가입을 신청하면\n승인될 때까지 여기에서 볼 수 있어요", attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.secondaryLabel]))
            label.attributedText = text
            label.numberOfLines = 0
            label.textAlignment = .center
            return label
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return viewModel.groupItemList.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "requestCell", for: indexPath) as? GroupTableViewCell else {
            fatalError()
        }
        cell.bind(viewModel.groupItemList[indexPath.row].value)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let entry = viewModel.groupItemList[indexPath.row]
        let groupInfoViewController = GroupInfoViewController(groupItem: entry.value, key: entry.key, buttonType: GroupInfoViewModel.TYPE_CANCEL)

        groupInfoViewController.onRequestCanceled = { [weak self] in
            self?.viewModel.refresh()
        }
        present(groupInfoViewController, animated: true)
    }
}
