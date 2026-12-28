//
//  SettingsViewController.swift
//  knu_minigroup
//
//  Android의 activity.SettingsActivity 대응 — 회원관리/모임정보 두 탭으로 된 소모임 설정 화면
//

import UIKit

class SettingsViewController: UIViewController {
    // 모임정보를 수정하면 바뀐 이름과 커버를 넘긴다
    var onGroupChanged: ((GroupItem) -> Void)?

    private let memberManagementViewController: MemberManagementViewController

    private let defaultSettingViewController: DefaultSettingViewController

    private let tabStrip = DrawerSubTabStrip(titles: ["회원관리", "모임정보"])

    init(groupKey: String) {
        memberManagementViewController = MemberManagementViewController(groupKey: groupKey)
        defaultSettingViewController = DefaultSettingViewController(groupKey: groupKey)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "소모임 설정"
        view.backgroundColor = .systemBackground
        tabStrip.translatesAutoresizingMaskIntoConstraints = false
        tabStrip.onSelect = { [weak self] index in
            self?.showTab(index)
        }
        view.addSubview(tabStrip)
        NSLayoutConstraint.activate([
            tabStrip.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tabStrip.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabStrip.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabStrip.heightAnchor.constraint(equalToConstant: 44)
        ])
        addTab(memberManagementViewController)
        addTab(defaultSettingViewController)
        defaultSettingViewController.onGroupChanged = { [weak self] groupItem in
            self?.onGroupChanged?(groupItem)
            self?.navigationController?.popViewController(animated: true)
        }
        showTab(0)
    }

    private func addTab(_ viewController: UIViewController) {
        addChild(viewController)
        viewController.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(viewController.view)
        NSLayoutConstraint.activate([
            viewController.view.topAnchor.constraint(equalTo: tabStrip.bottomAnchor),
            viewController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            viewController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            viewController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        viewController.didMove(toParent: self)
    }

    // 저장 버튼은 모임정보 탭에서만 보인다
    private func showTab(_ index: Int) {
        view.endEditing(true)
        memberManagementViewController.view.isHidden = index != 0
        defaultSettingViewController.view.isHidden = index != 1
        navigationItem.rightBarButtonItem = index == 1 ? defaultSettingViewController.saveButton : nil
    }
}
