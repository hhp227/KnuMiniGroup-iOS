//
//  ViewController.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2020/08/23.
//  Copyright © 2020 홍희표. All rights reserved.
//

import UIKit
import Combine

class LoginViewController: UIViewController, UITextFieldDelegate {
    @IBOutlet weak var idTextField: UITextField!

    @IBOutlet weak var passwordTextField: UITextField!

    private let viewModel = InjectorUtils.provideLoginViewModel()

    private var cancellables = Set<AnyCancellable>()

    private var isNavigated = false

    // 자동 로그인을 확인하는 동안 로그인 화면이 보이지 않도록 덮는 스플래시. 앱을 켰을 때 한 번만 쓴다
    private var splashView: UIView?

    override func viewDidLoad() {
        super.viewDidLoad()
        idTextField.delegate = self
        passwordTextField.delegate = self

        showSplash()
        observeViewModel()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // 로그아웃으로 드로어가 pop되어 돌아오면 다시 메인으로 이동할 수 있도록 리셋
        isNavigated = false
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // 자동 로그인 (Android의 SplashActivity 대응) — SSO 없이 Firebase 세션 확인
        viewModel.loginSilently()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // 메인 화면으로 완전히 넘어간 뒤에 걷어야 로그인 화면이 비치지 않는다
        splashView?.removeFromSuperview()
        splashView = nil
    }

    // 시스템이 띄운 LaunchScreen과 같은 화면이라 이어져 보인다
    private func showSplash() {
        if let splashView = UIStoryboard(name: "LaunchScreen", bundle: nil).instantiateInitialViewController()?.view {
            splashView.frame = view.bounds
            splashView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(splashView)
            self.splashView = splashView
        }
    }

    private func hideSplash() {
        if let splashView = splashView {
            self.splashView = nil
            UIView.animate(withDuration: 0.25, animations: {
                splashView.alpha = 0
            }, completion: { _ in
                splashView.removeFromSuperview()
            })
        }
    }

    @IBAction func loginClick(_ sender: UIButton) {
        guard let id = idTextField.text else { return }
        guard let password = passwordTextField.text else { return }

        viewModel.login(id: id, password: password)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if let nextField = textField.superview?.viewWithTag(textField.tag + 1) as? UITextField {
            nextField.becomeFirstResponder()
        } else {
            textField.resignFirstResponder()
        }
        return true
    }

    private func observeViewModel() {
        viewModel.$user
            .receive(on: DispatchQueue.main)
            .sink { [weak self] user in
                guard let self = self, user != nil else {
                    return
                }
                self.navigateToMain(animated: self.splashView == nil)
            }
            .store(in: &cancellables)
        viewModel.$autoLoginFailed
            .receive(on: DispatchQueue.main)
            .sink { [weak self] autoLoginFailed in
                if autoLoginFailed {
                    self?.hideSplash()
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
        viewModel.$emailError
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                if let error = error {
                    self?.view.makeToast(message: error)
                }
            }
            .store(in: &cancellables)
        viewModel.$passwordError
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                if let error = error {
                    self?.view.makeToast(message: error)
                }
            }
            .store(in: &cancellables)
    }

    private func navigateToMain(animated: Bool) {
        guard !isNavigated else {
            return
        }
        isNavigated = true
        let drawerController = storyboard?.instantiateViewController(withIdentifier: "DrawerController") as! DrawerController

        navigationController?.pushViewController(drawerController, animated: animated)
    }
}
