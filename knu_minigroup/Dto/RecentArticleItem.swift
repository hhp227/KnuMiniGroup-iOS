//
//  RecentArticleItem.swift
//  knu_minigroup
//
//  Android의 dto.RecentArticleItem 대응 — 메인화면 "새로운 소식"의 한 줄 (게시글 + 올라온 그룹)
//

import Foundation

struct RecentArticleItem {
    let groupKey: String

    let group: GroupItem

    let articleKey: String

    var article: ArticleItem
}
