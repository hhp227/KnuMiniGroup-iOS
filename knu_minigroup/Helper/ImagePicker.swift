//
//  ImagePicker.swift
//  knu_minigroup
//
//  갤러리나 카메라에서 사진 한 장을 고른다 — 프로필, 그룹 만들기, 모임정보 화면이 함께 쓴다
//

import UIKit

class ImagePicker: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    // Android BitmapUtil.bitmapResize(uri, 200) 대응
    private static let maxSize: CGFloat = 200

    private weak var viewController: UIViewController?

    private let onPick: (UIImage) -> Void

    init(viewController: UIViewController, onPick: @escaping (UIImage) -> Void) {
        self.viewController = viewController
        self.onPick = onPick
    }

    // onClear를 넘기면 "이미지 없음" 항목이 함께 나온다
    func show(title: String, sourceView: UIView, onClear: (() -> Void)? = nil) {
        let alert = UIAlertController(title: title, message: nil, preferredStyle: .actionSheet)

        alert.addAction(UIAlertAction(title: "갤러리", style: .default) { [weak self] _ in
            self?.pick(sourceType: .photoLibrary)
        })
        alert.addAction(UIAlertAction(title: "카메라", style: .default) { [weak self] _ in
            self?.pick(sourceType: .camera)
        })
        if let onClear = onClear {
            alert.addAction(UIAlertAction(title: "이미지 없음", style: .default) { _ in
                onClear()
            })
        }
        alert.addAction(UIAlertAction(title: "취소", style: .cancel))
        alert.popoverPresentationController?.sourceView = sourceView
        alert.popoverPresentationController?.sourceRect = sourceView.bounds
        viewController?.present(alert, animated: true)
    }

    private func pick(sourceType: UIImagePickerController.SourceType) {
        guard UIImagePickerController.isSourceTypeAvailable(sourceType) else {
            viewController?.view.makeToast(message: sourceType == .camera ? "카메라를 사용할 수 없습니다." : "갤러리를 사용할 수 없습니다.")
            return
        }
        let imagePickerController = UIImagePickerController()

        imagePickerController.sourceType = sourceType
        imagePickerController.delegate = self
        viewController?.present(imagePickerController, animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        if let image = info[.originalImage] as? UIImage {
            onPick(ImagePicker.resized(image))
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }

    // 다시 그리므로 사진의 회전 정보도 픽셀에 반영된다
    private static func resized(_ image: UIImage) -> UIImage {
        let pixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let ratio = min(1, maxSize / max(pixelSize.width, pixelSize.height))
        let targetSize = CGSize(width: pixelSize.width * ratio, height: pixelSize.height * ratio)
        let format = UIGraphicsImageRendererFormat.default()

        format.scale = 1
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}
