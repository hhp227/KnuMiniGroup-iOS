//
//  ImageLoader.swift
//  knu_minigroup
//
//  URL 이미지 로딩 + 메모리 캐시 (Android의 Glide 대응 최소 구현)
//

import UIKit

class ImageLoader {
    static let shared = ImageLoader()

    private let cache = NSCache<NSString, UIImage>()

    // 이미지 뷰마다 마지막으로 요청한 URL. 셀이 재사용된 뒤 늦게 도착한 이전 이미지를 버리는 데 쓴다
    private let requestedUrls = NSMapTable<UIImageView, NSString>.weakToStrongObjects()

    private init() {
    }

    // onLoaded: 이미지를 얻으면(캐시 포함) 메인 스레드에서 불린다
    // placeholder: 로딩중·로딩 실패 시 보여줄 이미지, emptyImage: 등록된 이미지가 없을(URL이 빈) 때 보여줄 이미지
    func load(_ urlString: String?, into imageView: UIImageView, placeholder: UIImage?, emptyImage: UIImage? = nil, onLoaded: ((UIImage) -> Void)? = nil) {
        requestedUrls.setObject(urlString as NSString?, forKey: imageView)
        guard let urlString = urlString, !urlString.isEmpty else {
            imageView.image = emptyImage ?? placeholder
            return
        }
        imageView.image = placeholder
        guard let url = URL(string: urlString) else {
            return
        }
        if let cached = cache.object(forKey: urlString as NSString) {
            imageView.image = cached
            onLoaded?(cached)
            return
        }
        URLSession.shared.dataTask(with: url) { [weak self, weak imageView] data, _, _ in
            guard let data = data, let image = UIImage(data: data) else {
                return
            }
            self?.cache.setObject(image, forKey: urlString as NSString)
            DispatchQueue.main.async {
                if let imageView = imageView, self?.requestedUrls.object(forKey: imageView) == urlString as NSString {
                    imageView.image = image
                }
                onLoaded?(image)
            }
        }.resume()
    }

    // 이미 받아 둔 이미지. 없으면 nil이다
    func cachedImage(for urlString: String) -> UIImage? {
        return cache.object(forKey: urlString as NSString)
    }

    // 같은 URL의 이미지가 바뀌었을 때 캐시와 이미 떠 있는 화면을 함께 바꾼다
    func replace(_ image: UIImage, for urlString: String) {
        cache.setObject(image, forKey: urlString as NSString)
        for case let imageView as UIImageView in requestedUrls.keyEnumerator() where requestedUrls.object(forKey: imageView) == urlString as NSString {
            imageView.image = image
        }
    }
}

extension UIImageView {
    func loadImage(_ urlString: String?, placeholder: UIImage? = UIImage(named: "image_placeholder"), emptyImage: UIImage? = nil, onLoaded: ((UIImage) -> Void)? = nil) {
        ImageLoader.shared.load(urlString, into: self, placeholder: placeholder, emptyImage: emptyImage, onLoaded: onLoaded)
    }
}
