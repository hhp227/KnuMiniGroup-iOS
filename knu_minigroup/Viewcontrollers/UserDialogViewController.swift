//
//  UserDialogViewController.swift
//  knu_minigroup
//
//  멤버 정보 + 메시지 보내기 (Android의 UserDialogFragment 대응) — 코드 기반 UI
//

import UIKit
import Combine

class UserDialogViewController: UIViewController {
    private let viewModel: UserViewModel

    private var cancellables = Set<AnyCancellable>()

    private let profileImageView = UIImageView()

    private let nameLabel = UILabel()

    private let roleLabel = UILabel()

    private let roleView = UIView()

    private let schoolInfoLabel = UILabel()

    private let joinDateLabel = UILabel()

    // 창이 닫힌 다음에 호출 — 호스트가 채팅 화면을 연다
    var onSendMessage: (() -> Void)?

    init(member: MemberItem, groupKey: String) {
        self.viewModel = InjectorUtils.provideUserViewModel(member: member, groupKey: groupKey)
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            sheet.detents = [.medium()]
            sheet.prefersGrabberVisible = true
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        setupViews()
        observeViewModel()
    }

    private func setupViews() {
        let titleLabel = UILabel()
        let nameStackView = UIStackView(arrangedSubviews: [nameLabel, roleView])
        let infoStackView = UIStackView(arrangedSubviews: [nameStackView, schoolInfoLabel, joinDateLabel])
        let profileStackView = UIStackView(arrangedSubviews: [profileImageView, infoStackView])
        let separatorView = UIView()
        let sendButton = makeButton(title: "메시지 보내기", action: #selector(sendButtonClick))
        let closeButton = makeButton(title: "닫기", action: #selector(closeButtonClick))
        let buttonStackView = UIStackView(arrangedSubviews: [sendButton, closeButton])

        titleLabel.text = "멤버 정보"
        titleLabel.font = .boldSystemFont(ofSize: 18)
        profileImageView.contentMode = .scaleAspectFill
        profileImageView.clipsToBounds = true
        profileImageView.layer.cornerRadius = 36
        profileImageView.backgroundColor = .profileBg
        profileImageView.loadImage(EndPoint.USER_IMAGE.replacingOccurrences(of: "{UID}", with: viewModel.member.uid ?? ""), placeholder: UIImage(named: "profile_img_square"))
        nameLabel.font = .systemFont(ofSize: 17)
        nameLabel.text = viewModel.member.name
        roleLabel.font = .systemFont(ofSize: 11)
        roleLabel.textColor = .white
        roleLabel.translatesAutoresizingMaskIntoConstraints = false
        roleView.backgroundColor = .colorPrimary
        roleView.layer.cornerRadius = 8
        roleView.addSubview(roleLabel)
        roleView.setContentCompressionResistancePriority(.required, for: .horizontal)
        roleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        nameStackView.alignment = .center
        nameStackView.spacing = 6
        for label in [schoolInfoLabel, joinDateLabel] {
            label.font = .systemFont(ofSize: 13)
            label.textColor = .secondaryLabel
            label.numberOfLines = 0
        }
        infoStackView.axis = .vertical
        infoStackView.alignment = .leading
        infoStackView.spacing = 4
        profileStackView.alignment = .center
        profileStackView.spacing = 14
        separatorView.backgroundColor = .systemGray4
        sendButton.isHidden = viewModel.isAuth
        buttonStackView.distribution = .fillEqually
        buttonStackView.spacing = 0.5
        for subview in [titleLabel, profileStackView, separatorView, buttonStackView] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 28),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            profileStackView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 20),
            profileStackView.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            profileStackView.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            profileImageView.widthAnchor.constraint(equalToConstant: 72),
            profileImageView.heightAnchor.constraint(equalToConstant: 72),
            roleLabel.topAnchor.constraint(equalTo: roleView.topAnchor, constant: 2),
            roleLabel.bottomAnchor.constraint(equalTo: roleView.bottomAnchor, constant: -2),
            roleLabel.leadingAnchor.constraint(equalTo: roleView.leadingAnchor, constant: 6),
            roleLabel.trailingAnchor.constraint(equalTo: roleView.trailingAnchor, constant: -6),
            separatorView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            separatorView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            separatorView.heightAnchor.constraint(equalToConstant: 0.5),
            separatorView.bottomAnchor.constraint(equalTo: buttonStackView.topAnchor),
            buttonStackView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            buttonStackView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            buttonStackView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            buttonStackView.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    // GroupInfoViewController의 버튼과 같은 모양
    private func makeButton(title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)

        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 14)
        button.setBackgroundImage(UIImage(color: .buttonNormalBg), for: .normal)
        button.setBackgroundImage(UIImage(color: .colorAccent), for: .highlighted)
        button.setTitleColor(.black, for: .normal)
        button.clipsToBounds = true
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    @objc private func sendButtonClick() {
        dismiss(animated: true, completion: onSendMessage)
    }

    @objc private func closeButtonClick() {
        dismiss(animated: true)
    }

    // 모르는 값은 줄째로 숨긴다
    private func observeViewModel() {
        viewModel.$memberInfo
            .receive(on: DispatchQueue.main)
            .sink { [weak self] memberInfo in
                let schoolInfo = memberInfo?.schoolInfo ?? ""

                self?.roleLabel.text = memberInfo?.div
                self?.roleView.isHidden = memberInfo?.div == nil
                self?.schoolInfoLabel.text = schoolInfo
                self?.schoolInfoLabel.isHidden = schoolInfo.isEmpty
                self?.joinDateLabel.text = memberInfo?.regDate.map { "\($0) 가입" }
                self?.joinDateLabel.isHidden = memberInfo?.regDate == nil
            }
            .store(in: &cancellables)
    }
}
