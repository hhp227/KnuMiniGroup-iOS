//
//  MemberManagementViewController.swift
//  knu_minigroup
//
//  Android의 fragment.MemberManagementFragment 대응 — 소모임 설정의 회원관리 탭.
//  가입대기 중인 회원을 누르면 승인하거나 거절할 수 있다.
//

import UIKit
import Combine

class MemberManagementViewController: UIViewController {
    private let tableView = UITableView()

    private let headerStackView = UIStackView()

    private let viewModel: MemberManagementViewModel

    private var cancellables = Set<AnyCancellable>()

    init(groupKey: String) {
        viewModel = InjectorUtils.provideMemberManagementViewModel(groupKey: groupKey)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        setupViews()
        observeViewModel()
        viewModel.fetchMemberList()
    }

    private func setupViews() {
        let refreshControl = UIRefreshControl()
        let separator = UIView()

        // Android fragment_member: 4칸 균등 폭 제목 행
        for title in ["프로필", "이메일", "회원 구분", "가입 일시"] {
            let label = UILabel()

            label.text = title
            label.font = .systemFont(ofSize: 13)
            label.textAlignment = .center
            headerStackView.addArrangedSubview(label)
        }
        headerStackView.translatesAutoresizingMaskIntoConstraints = false
        headerStackView.distribution = .fillEqually
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.backgroundColor = .systemGray4
        refreshControl.addTarget(self, action: #selector(refreshControlDidChangeValue), for: .valueChanged)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 104
        tableView.separatorInset = .zero
        tableView.tableFooterView = UIView()
        tableView.refreshControl = refreshControl
        tableView.register(MemberManagementCell.self, forCellReuseIdentifier: "memberManagementCell")
        view.addSubview(headerStackView)
        view.addSubview(separator)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            headerStackView.topAnchor.constraint(equalTo: view.topAnchor),
            headerStackView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerStackView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            headerStackView.heightAnchor.constraint(equalToConstant: 32),
            separator.topAnchor.constraint(equalTo: headerStackView.bottomAnchor),
            separator.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5),
            tableView.topAnchor.constraint(equalTo: separator.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func observeViewModel() {
        viewModel.$isLoading
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isLoading in
                if !isLoading {
                    self?.tableView.refreshControl?.endRefreshing()
                }
            }
            .store(in: &cancellables)
        viewModel.$memberItemList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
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

    @objc private func refreshControlDidChangeValue() {
        viewModel.fetchMemberList()
    }

    private func showJoinRequest(_ memberItem: MemberItem) {
        let alert = UIAlertController(title: "가입 신청", message: "\(memberItem.name ?? "")님의 가입 신청을 승인하시겠습니까?", preferredStyle: .alert)

        alert.addAction(UIAlertAction(title: "승인", style: .default) { [weak self] _ in
            self?.viewModel.approveMember(memberItem)
        })
        alert.addAction(UIAlertAction(title: "거절", style: .destructive) { [weak self] _ in
            self?.viewModel.rejectMember(memberItem)
        })
        alert.addAction(UIAlertAction(title: "취소", style: .cancel))
        present(alert, animated: true)
    }
}

extension MemberManagementViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return viewModel.memberItemList.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "memberManagementCell", for: indexPath)

        (cell as? MemberManagementCell)?.bind(viewModel.memberItemList[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.row < viewModel.memberItemList.count, viewModel.memberItemList[indexPath.row].isPending {
            showJoinRequest(viewModel.memberItemList[indexPath.row])
        }
    }
}

// Android member_list_item: 프로필(사진 65 + 이름) / 이메일 / 회원 구분 / 가입 일시
private class MemberManagementCell: UITableViewCell {
    private let profileImageView = UIImageView()

    private let nameLabel = UILabel()

    private let emailLabel = UILabel()

    private let divisionLabel = UILabel()

    private let dateLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        let profileStackView = UIStackView(arrangedSubviews: [profileImageView, nameLabel])
        let rowStackView = UIStackView(arrangedSubviews: [profileStackView, emailLabel, divisionLabel, dateLabel])

        profileImageView.contentMode = .scaleAspectFill
        profileImageView.clipsToBounds = true
        profileImageView.layer.cornerRadius = 32.5
        profileImageView.backgroundColor = .profileBg
        for label in [nameLabel, emailLabel, divisionLabel, dateLabel] {
            label.font = .systemFont(ofSize: 13)
            label.textAlignment = .center
            label.numberOfLines = 0
        }
        profileStackView.axis = .vertical
        profileStackView.alignment = .center
        profileStackView.spacing = 4
        rowStackView.translatesAutoresizingMaskIntoConstraints = false
        rowStackView.alignment = .center
        rowStackView.distribution = .fillEqually
        contentView.addSubview(rowStackView)
        NSLayoutConstraint.activate([
            profileImageView.widthAnchor.constraint(equalToConstant: 65),
            profileImageView.heightAnchor.constraint(equalToConstant: 65),
            rowStackView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 7),
            rowStackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            rowStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            rowStackView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -7)
        ])
    }

    func bind(_ memberItem: MemberItem) {
        nameLabel.text = memberItem.name
        emailLabel.text = memberItem.dept
        divisionLabel.text = memberItem.div
        divisionLabel.textColor = memberItem.isPending ? .colorPrimary : .label
        dateLabel.text = memberItem.regDate
        selectionStyle = memberItem.isPending ? .default : .none
        profileImageView.loadImage(EndPoint.USER_IMAGE.replacingOccurrences(of: "{UID}", with: memberItem.uid ?? ""), placeholder: UIImage(named: "profile_img_square"))
    }
}
