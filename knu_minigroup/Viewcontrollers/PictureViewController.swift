//
//  PictureViewController.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2021/05/30.
//  Copyright © 2021 홍희표. All rights reserved.
//
//  이미지 크게 보기 (Android의 PictureActivity 대응) — 두 손가락으로 확대하고 두 번 탭하면 원래 크기로 돌아온다
//

import UIKit

class PictureViewController: UIViewController, UIScrollViewDelegate {
    private let imageUrl: String

    private let scrollView = UIScrollView()

    private let imageView = UIImageView()

    private let closeButton = UIButton(type: .system)

    override var prefersStatusBarHidden: Bool {
        return true
    }

    init(imageUrl: String) {
        self.imageUrl = imageUrl
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }

    required init?(coder: NSCoder) {
        self.imageUrl = ""
        super.init(coder: coder)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let doubleTapGestureRecognizer = UITapGestureRecognizer(target: self, action: #selector(resetZoom))

        doubleTapGestureRecognizer.numberOfTapsRequired = 2
        view.backgroundColor = .black
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.delegate = self
        scrollView.maximumZoomScale = 5
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.showsVerticalScrollIndicator = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.addGestureRecognizer(doubleTapGestureRecognizer)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFit
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)), for: .normal)
        closeButton.tintColor = .white
        closeButton.accessibilityLabel = "닫기"
        closeButton.addTarget(self, action: #selector(closeClick), for: .touchUpInside)
        view.addSubview(scrollView)
        scrollView.addSubview(imageView)
        view.addSubview(closeButton)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            imageView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            imageView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            imageView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),
            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            closeButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            closeButton.widthAnchor.constraint(equalToConstant: 48),
            closeButton.heightAnchor.constraint(equalToConstant: 48)
        ])
        imageView.loadImage(imageUrl)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        return imageView
    }

    @objc private func resetZoom() {
        scrollView.setZoomScale(1, animated: true)
    }

    @objc private func closeClick() {
        dismiss(animated: true)
    }
}
