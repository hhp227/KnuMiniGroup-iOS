//
//  Tab1ViewController.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2020/12/03.
//  Copyright © 2020 홍희표. All rights reserved.
//
//  소모임 게시판 탭 (Android의 Tab1Fragment 대응)
//

import UIKit
import Combine

// 게시글 상세로 넘기는 값. scrollsToBottom은 "댓글"을 눌러 들어갈 때 true (Android isbottom)
struct ArticleDetailRequest {
    let indexPath: IndexPath

    let scrollsToBottom: Bool
}

class Tab1ViewController: TabViewController, UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    @IBOutlet weak var collectionView: UICollectionView!

    var groupId = ""

    var groupKey = ""

    var data = [ArticleItem]()

    private(set) var viewModel: Tab1ViewModel!

    private var cancellables = Set<AnyCancellable>()

    private let actionBottomSpacing: CGFloat = 16

    private let refreshTimeout: TimeInterval = 10

    override var contentScrollView: UIScrollView? {
        return collectionView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        viewModel = InjectorUtils.provideTab1ViewModel(groupId: groupId, groupKey: groupKey)
        collectionView.delegate = self
        collectionView.dataSource = self
        collectionView.contentInsetAdjustmentBehavior = .never
        // 글이 없거나 적어도 당겨서 새로고침할 수 있게 한다
        collectionView.alwaysBounceVertical = true

        addRefreshControl()
        observeViewModel()
        viewModel.fetchNextPage()
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        collectionView?.collectionViewLayout.invalidateLayout()
    }

    @objc func refreshControlDidChangeValue(refreshControl: UIRefreshControl) {
        viewModel.refresh()
        // 다 불러오면 observeViewModel에서 멈춘다. 인터넷이 끊겨 있으면 응답이 오지 않으므로 시간을 제한한다
        DispatchQueue.main.asyncAfter(deadline: .now() + refreshTimeout) { [weak refreshControl] in
            refreshControl?.endRefreshing()
        }
    }

    func addRefreshControl() {
        let refreshControl = UIRefreshControl()

        refreshControl.addTarget(self, action: #selector(refreshControlDidChangeValue), for: .valueChanged)
        collectionView.refreshControl = refreshControl
    }

    func refresh() {
        viewModel.refresh()
    }

    func scrollToTop() {
        collectionView.setContentOffset(CGPoint(x: 0, y: -collectionView.adjustedContentInset.top), animated: false)
    }

    var articleEntries: [(key: String, value: ArticleItem)] {
        return viewModel.articleItemList
    }

    private func observeViewModel() {
        viewModel.$articleItemList
            .receive(on: DispatchQueue.main)
            .sink { [weak self] articleItemList in
                self?.data = articleItemList.map { $0.value }

                self?.updateBackgroundView()
                self?.collectionView.reloadData()
            }
            .store(in: &cancellables)
        viewModel.$isLoading
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isLoading in
                if !isLoading {
                    self?.collectionView.refreshControl?.endRefreshing()
                }
                self?.updateBackgroundView()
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

    // 글이 없을 때: 불러오는 중이면 로딩 표시, 다 불러왔으면 안내. 당겨서 새로고침 중에는 보이던 안내를 그대로 둔다
    private func updateBackgroundView() {
        if !viewModel.articleItemList.isEmpty {
            collectionView.backgroundView = nil
        } else if !viewModel.isLoading {
            collectionView.backgroundView = makeEmptyStateView()
        } else if collectionView.refreshControl?.isRefreshing != true {
            let indicatorView = UIActivityIndicatorView(style: .medium)

            indicatorView.startAnimating()
            collectionView.backgroundView = indicatorView
        }
    }

    @objc private func emptyStateTapped() {
        segueDelegateFunc?("writeArticle", self)
    }

    // Android fragment_tab1 rl_write: 아이콘 + "등록된 글이 없습니다.", 누르면 글 작성 화면을 연다
    private func makeEmptyStateView() -> UIView {
        let container = UIView()
        let imageView = UIImageView(image: UIImage(systemName: "plus.square.fill.on.square.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 60, weight: .regular)))
        let label = UILabel()

        imageView.tintColor = UIColor.label.withAlphaComponent(0.74) // #424242
        label.text = "등록된 글이 없습니다.\n게시글을 작성하세요."
        label.font = .systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        label.numberOfLines = 2

        let stackView = UIStackView(arrangedSubviews: [imageView, label])

        stackView.axis = .vertical
        stackView.alignment = .center
        stackView.spacing = 20
        stackView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(emptyStateTapped)))
        stackView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stackView)
        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            stackView.centerYAnchor.constraint(equalTo: container.centerYAnchor)
        ])
        return container
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "articleCell", for: indexPath) as? ArticleCollectionViewCell else {
            fatalError()
        }
        let articleItem = data[indexPath.row]

        cell.bind(articleItem)
        cell.onShareClick = { [weak self] sourceView in
            self?.shareArticle(articleItem, sourceView: sourceView)
        }
        cell.onReplyClick = { [weak self] in
            self?.openArticle(at: indexPath, scrollsToBottom: true)
        }
        cell.onHeightChange = { [weak self] in
            self?.collectionView.collectionViewLayout.invalidateLayout()
        }
        return cell
    }

    private func shareArticle(_ articleItem: ArticleItem, sourceView: UIView) {
        let activityViewController = UIActivityViewController(activityItems: [viewModel.shareText(for: articleItem)], applicationActivities: nil)

        // iPad는 팝오버로 떠서 기준 뷰가 없으면 크래시한다
        activityViewController.popoverPresentationController?.sourceView = sourceView
        activityViewController.popoverPresentationController?.sourceRect = sourceView.bounds
        present(activityViewController, animated: true)
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return data.count
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        openArticle(at: indexPath, scrollsToBottom: false)
    }

    private func openArticle(at indexPath: IndexPath, scrollsToBottom: Bool) {
        segueDelegateFunc?("articleDetail", ArticleDetailRequest(indexPath: indexPath, scrollsToBottom: scrollsToBottom))
    }

    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        // 마지막 셀 근처에서 다음 페이지 로드
        if indexPath.row == data.count - 1 && viewModel.hasRequestMore && !viewModel.isLoading {
            viewModel.fetchNextPage()
        }
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        guard let flowLayout = collectionViewLayout as? UICollectionViewFlowLayout else { return CGSize() }
        let bottomSafeArea = max(view.safeAreaInsets.bottom, view.window?.safeAreaInsets.bottom ?? 0)
        let safeAreaPadding = indexPath.item == data.count - 1 ? bottomSafeArea + actionBottomSpacing : 0
        let width = collectionView.frame.width - (flowLayout.sectionInset.left + flowLayout.sectionInset.right)

        // Android처럼 카드 높이는 내용(본문 최대 4줄+더보기, 이미지 유무)에 따라 가변
        return CGSize(width: width, height: ArticleCollectionViewCell.height(for: data[indexPath.item], width: width) + safeAreaPadding)
    }
}
