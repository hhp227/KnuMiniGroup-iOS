//
//  YoutubeSearchViewController.swift
//  knu_minigroup
//
//  Android의 activity.YoutubeSearchActivity 대응 — 글에 첨부할 유튜브 영상 검색
//

import UIKit
import Combine

class YoutubeSearchViewController: UIViewController {
    var onSelect: ((YouTubeItem) -> Void)?

    private let searchBar = UISearchBar()

    private let tableView = UITableView()

    private let activityIndicatorView = UIActivityIndicatorView(style: .large)

    private let viewModel = InjectorUtils.provideYoutubeSearchViewModel()

    private var cancellables = Set<AnyCancellable>()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "동영상 검색"
        view.backgroundColor = .systemBackground

        setupViews()
        observeViewModel()
        searchBar.becomeFirstResponder()
    }

    private func setupViews() {
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        searchBar.placeholder = "검색어를 입력하세요."
        searchBar.searchBarStyle = .minimal
        searchBar.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 110
        tableView.keyboardDismissMode = .onDrag
        tableView.tableFooterView = UIView()
        tableView.register(YoutubeSearchCell.self, forCellReuseIdentifier: "youtubeSearchCell")
        activityIndicatorView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(searchBar)
        view.addSubview(tableView)
        view.addSubview(activityIndicatorView)
        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.topAnchor.constraint(equalTo: searchBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            activityIndicatorView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicatorView.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    private func observeViewModel() {
        viewModel.$isLoading
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isLoading in
                if isLoading {
                    self?.activityIndicatorView.startAnimating()
                } else {
                    self?.activityIndicatorView.stopAnimating()
                }
            }
            .store(in: &cancellables)
        viewModel.$youTubeItemList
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
}

extension YoutubeSearchViewController: UISearchBarDelegate {
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        viewModel.search(query: searchBar.text ?? "")
    }
}

extension YoutubeSearchViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return viewModel.youTubeItemList.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "youtubeSearchCell", for: indexPath)

        (cell as? YoutubeSearchCell)?.bind(viewModel.youTubeItemList[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard indexPath.row < viewModel.youTubeItemList.count else {
            return
        }
        onSelect?(viewModel.youTubeItemList[indexPath.row])
        navigationController?.popViewController(animated: true)
    }
}

private class YoutubeSearchCell: UITableViewCell {
    private let thumbnailImageView = UIImageView()

    private let titleLabel = UILabel()

    private let channelLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        let textStackView = UIStackView(arrangedSubviews: [titleLabel, channelLabel])

        thumbnailImageView.translatesAutoresizingMaskIntoConstraints = false
        thumbnailImageView.contentMode = .scaleAspectFill
        thumbnailImageView.clipsToBounds = true
        thumbnailImageView.backgroundColor = .profileBg
        titleLabel.font = .boldSystemFont(ofSize: 15)
        titleLabel.numberOfLines = 3
        channelLabel.font = .systemFont(ofSize: 12)
        channelLabel.textColor = .secondaryLabel
        textStackView.translatesAutoresizingMaskIntoConstraints = false
        textStackView.axis = .vertical
        textStackView.spacing = 5
        contentView.addSubview(thumbnailImageView)
        contentView.addSubview(textStackView)
        NSLayoutConstraint.activate([
            thumbnailImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            thumbnailImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 10),
            thumbnailImageView.widthAnchor.constraint(equalToConstant: 160),
            thumbnailImageView.heightAnchor.constraint(equalToConstant: 90),
            textStackView.topAnchor.constraint(equalTo: thumbnailImageView.topAnchor),
            textStackView.leadingAnchor.constraint(equalTo: thumbnailImageView.trailingAnchor, constant: 10),
            textStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -10),
            textStackView.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -10)
        ])
    }

    func bind(_ youTubeItem: YouTubeItem) {
        titleLabel.text = youTubeItem.title
        channelLabel.text = youTubeItem.channelTitle
        thumbnailImageView.loadImage(youTubeItem.thumbnail)
    }
}
