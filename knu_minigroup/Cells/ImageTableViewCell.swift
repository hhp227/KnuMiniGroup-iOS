//
//  ImageTableViewCell.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2021/04/04.
//  Copyright © 2021 홍희표. All rights reserved.
//

import UIKit

class ImageTableViewCell: UITableViewCell {
    @IBOutlet weak var contentImageView: UIImageView!

    // 유튜브 썸네일이면 가운데에 재생 표시를 얹는다
    var isVideo = false {
        didSet {
            videoMarkImageView.isHidden = !isVideo
        }
    }

    private let videoMarkImageView = UIImageView(image: UIImage(named: "video_mark"))
    
    override func awakeFromNib() {
        super.awakeFromNib()
        videoMarkImageView.translatesAutoresizingMaskIntoConstraints = false
        videoMarkImageView.contentMode = .scaleAspectFit
        videoMarkImageView.isHidden = true
        contentView.addSubview(videoMarkImageView)
        NSLayoutConstraint.activate([
            videoMarkImageView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            videoMarkImageView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            videoMarkImageView.widthAnchor.constraint(equalToConstant: 60),
            videoMarkImageView.heightAnchor.constraint(equalToConstant: 60)
        ])
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)
    }
}
