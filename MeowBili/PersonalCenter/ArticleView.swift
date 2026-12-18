//
//
//  ArticleView.swift
//  MeowBili
//
//  Created by memz233 on 2024/2/10.
//
//===----------------------------------------------------------------------===//
//
// This source file is part of the MeowBili open source project
//
//  Copyright (c) 2024 Darock Studio and the MeowBili project authors
// Licensed under GNU General Public License v3
//
// See https://darock.top/LICENSE.txt for license information
//
//===----------------------------------------------------------------------===//

import SwiftUI
import DarockUI
import Alamofire
import SwiftSoup
import SwiftyJSON
import DarockFoundation
import SDWebImageSwiftUI
#if !os(watchOS)
import WebKit
#endif

#if !os(watchOS)
struct ArticleView: View {
    var cvid: String
    var body: some View {
        WebView(url: ArticleViewURLHelper.articleURL(from: cvid))
    }
}

struct ArticleView_Previews: PreviewProvider {
    static var previews: some View {
        ArticleView(cvid: "24554473")
    }
}
#endif

private enum ArticleViewURLHelper {
    static func articleURL(from rawId: String) -> URL {
        let trimmed = rawId.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            let https = trimmed.hasPrefix("http://") ? "https://" + trimmed.dropFirst(7) : trimmed
            if let url = URL(string: https) {
                return url
            }
        }
        if trimmed.hasPrefix("opus:") {
            let opusId = trimmed.dropFirst(5)
            return URL(string: "https://www.bilibili.com/opus/\(opusId)")!
        }
        let cleanCv = trimmed.hasPrefix("cv") ? String(trimmed.dropFirst(2)) : trimmed
        return URL(string: "https://www.bilibili.com/read/cv\(cleanCv)/")!
    }

    static func normalizedImageURL(_ raw: String) -> String {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("//") {
            return "https:" + s
        } else if s.hasPrefix("http://") {
            return "https://" + s.dropFirst(7)
        }
        return s
    }
}

#if os(watchOS)
private struct ArticleBlock: Identifiable {
    enum Kind {
        case text(String, isBold: Bool)
        case quote(String)
        case image(String)
        case divider
    }
    let id = UUID()
    let kind: Kind
}

private struct IdentifiableImageURL: Identifiable {
    let id = UUID()
    let url: String
}

struct ArticleView: View {
    var cvid: String
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("CachedBiliTicket") private var cachedBiliTicket = ""
    @State private var title = ""
    @State private var authorName = ""
    @State private var publishTime = ""
    @State private var blocks = [ArticleBlock]()
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var isLoaded = false
    @State private var previewImage: IdentifiableImageURL?
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                } else if let errorMessage {
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.title3)
                            .foregroundColor(.orange)
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Button("重试") {
                            loadArticle()
                        }
                        .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 16)
                } else {
                    if !title.isEmpty {
                        Text(title)
                            .font(.system(size: 16, weight: .bold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !authorName.isEmpty || !publishTime.isEmpty {
                        Text([authorName, publishTime].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    Divider()
                    ForEach(blocks) { block in
                        switch block.kind {
                        case .text(let str, let isBold):
                            Text(str)
                                .font(.system(size: 14, weight: isBold ? .semibold : .regular))
                                .fixedSize(horizontal: false, vertical: true)
                        case .quote(let str):
                            Text(str)
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                                .padding(.leading, 8)
                                .overlay(alignment: .leading) {
                                    Rectangle()
                                        .fill(Color.accentColor.opacity(0.7))
                                        .frame(width: 2)
                                }
                                .fixedSize(horizontal: false, vertical: true)
                        case .image(let imgUrl):
                            WebImage(url: URL(string: imgUrl + "@300w"), options: [.progressiveLoad, .scaleDownLargeImages])
                                .resizable()
                                .placeholder {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color(hex: 0x3D3D3D))
                                        .frame(height: 80)
                                        .redacted(reason: .placeholder)
                                }
                                .scaledToFit()
                                .frame(maxWidth: .infinity)
                                .cornerRadius(8)
                                .onTapGesture {
                                    previewImage = IdentifiableImageURL(url: imgUrl)
                                }
                        case .divider:
                            Divider()
                        }
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 16)
        }
        .navigationTitle(title.isEmpty ? "专栏" : title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $previewImage) { item in
            ImageViewerView(url: item.url)
        }
        .onAppear {
            if !isLoaded {
                isLoaded = true
                loadArticle()
            }
        }
    }

    private func loadArticle() {
        isLoading = true
        errorMessage = nil
        let targetURL = ArticleViewURLHelper.articleURL(from: cvid)
        var cookieParts = [String]()
        if !sessdata.isEmpty { cookieParts.append("SESSDATA=\(sessdata)") }
        if !globalBuvid3.isEmpty { cookieParts.append("buvid3=\(globalBuvid3)") }
        if !globalBuvid4.isEmpty { cookieParts.append("buvid4=\(globalBuvid4)") }
        if !cachedBiliTicket.isEmpty { cookieParts.append("bili_ticket=\(cachedBiliTicket)") }
        let headers: HTTPHeaders = [
            "Cookie": cookieParts.joined(separator: "; "),
            "Referer": "https://www.bilibili.com/",
            "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
        ]
        AF.request(targetURL, headers: headers).responseString(encoding: .utf8) { response in
            switch response.result {
            case .success(let html):
                DispatchQueue.global(qos: .userInitiated).async {
                    let parsed = Self.parseArticleHTML(html)
                    DispatchQueue.main.async {
                        self.isLoading = false
                        if !parsed.title.isEmpty { self.title = parsed.title }
                        if !parsed.author.isEmpty { self.authorName = parsed.author }
                        if !parsed.pubTime.isEmpty { self.publishTime = parsed.pubTime }
                        if parsed.blocks.isEmpty {
                            self.blocks = []
                            self.errorMessage = "未能加载专栏正文内容，可能已被删除或触发校验"
                        } else {
                            self.blocks = parsed.blocks
                        }
                    }
                }
            case .failure:
                isLoading = false
                errorMessage = "网络请求失败，请检查网络连接"
            }
        }
    }

    private static func parseArticleHTML(_ html: String) -> (title: String, author: String, pubTime: String, blocks: [ArticleBlock]) {
        var bestTitle = ""
        var bestAuthor = ""
        var bestTime = ""

        // 1. 优先解析新版 B 站 Opus / 专栏内置的 window.__INITIAL_STATE__ JSON
        if let jsonString = extractInitialStateJSON(from: html),
           let data = jsonString.data(using: .utf8),
           let root = try? JSON(data: data) {
            if let modules = root["detail"]["modules"].array, !modules.isEmpty {
                let basicTitle = (root["detail"]["basic"]["title"].string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !basicTitle.isEmpty { bestTitle = basicTitle }
                var parsedBlocks = [ArticleBlock]()

                for module in modules {
                    switch module["module_type"].stringValue {
                    case "MODULE_TYPE_TITLE":
                        let t = module["module_title"]["text"].stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !t.isEmpty { bestTitle = t }
                    case "MODULE_TYPE_AUTHOR":
                        let author = module["module_author"]["name"].stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
                        let pubTime = module["module_author"]["pub_time"].stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !author.isEmpty { bestAuthor = author }
                        if !pubTime.isEmpty { bestTime = pubTime }
                    case "MODULE_TYPE_CONTENT":
                        for para in module["module_content"]["paragraphs"].arrayValue {
                            let paraType = para["para_type"].intValue
                            if paraType == 2 {
                                for pic in para["pic"]["pics"].arrayValue {
                                    let url = ArticleViewURLHelper.normalizedImageURL(pic["url"].stringValue)
                                    if !url.isEmpty {
                                        parsedBlocks.append(ArticleBlock(kind: .image(url)))
                                    }
                                }
                            } else if paraType == 3 {
                                parsedBlocks.append(ArticleBlock(kind: .divider))
                            } else if paraType == 5 {
                                for listItem in para["list"]["items"].arrayValue {
                                    let text = extractTextFromNodes(listItem["nodes"].arrayValue)
                                    if !text.isEmpty {
                                        parsedBlocks.append(ArticleBlock(kind: .text("• \(text)", isBold: false)))
                                    }
                                }
                            } else {
                                let text = extractTextFromNodes(para["text"]["nodes"].arrayValue)
                                if !text.isEmpty {
                                    if paraType == 4 {
                                        parsedBlocks.append(ArticleBlock(kind: .quote(text)))
                                    } else {
                                        let isHeading = para["heading_type"].intValue > 0
                                        parsedBlocks.append(ArticleBlock(kind: .text(text, isBold: isHeading)))
                                    }
                                }
                            }
                        }
                    default:
                        break
                    }
                }
                if !parsedBlocks.isEmpty {
                    return (bestTitle, bestAuthor, bestTime, parsedBlocks)
                }
            }

            // 兼容旧版专栏 readInfo.content HTML
            let legacyTitle = root["readInfo"]["title"].stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let legacyAuthor = root["readInfo"]["author"]["name"].stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if bestTitle.isEmpty && !legacyTitle.isEmpty { bestTitle = legacyTitle }
            if bestAuthor.isEmpty && !legacyAuthor.isEmpty { bestAuthor = legacyAuthor }
            let legacyContent = root["readInfo"]["content"].stringValue
            if !legacyContent.isEmpty {
                let legacyBlocks = parseHTMLBody(legacyContent)
                if !legacyBlocks.isEmpty {
                    return (bestTitle, bestAuthor, bestTime, legacyBlocks)
                }
            }
        }

        // 2. 回退到 SwiftSoup 解析 DOM（兼容 Opus DOM 与传统文章 DOM）
        do {
            let doc = try SwiftSoup.parse(html)
            let domTitle = (try? doc.select(".opus-module-title__text, .title, h1").first()?.text())?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let domAuthor = (try? doc.select(".opus-module-author__name, .author-name").first()?.text())?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if bestTitle.isEmpty && !domTitle.isEmpty { bestTitle = domTitle }
            if bestAuthor.isEmpty && !domAuthor.isEmpty { bestAuthor = domAuthor }
            if let container = try doc.select(".opus-module-content, .article-holder, #read-article-holder").first() {
                let blocks = parseContainerElements(container)
                if !blocks.isEmpty {
                    return (bestTitle, bestAuthor, bestTime, blocks)
                }
            }
            var fallbackBlocks = [ArticleBlock]()
            let ps = try doc.select("p")
            for p in ps.array() {
                let text = (try? p.text())?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if !text.isEmpty {
                    fallbackBlocks.append(ArticleBlock(kind: .text(text, isBold: false)))
                }
            }
            return (bestTitle, bestAuthor, bestTime, fallbackBlocks)
        } catch {
            debugPrint(error)
            return (bestTitle, bestAuthor, bestTime, [])
        }
    }

    private static func extractTextFromNodes(_ nodes: [JSON]) -> String {
        var result = ""
        for node in nodes {
            if let words = node["word"]["words"].string {
                result += words
            } else if let richText = node["rich"]["text"].string {
                result += richText
            } else if let linkText = node["link"]["show_text"].string {
                result += linkText
            } else if let formula = node["formula"]["latex_content"].string {
                result += formula
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func extractInitialStateJSON(from html: String) -> String? {
        let marker = "window.__INITIAL_STATE__="
        guard let markerRange = html.range(of: marker) else { return nil }
        let slice = html[markerRange.upperBound...]
        guard let firstBrace = slice.firstIndex(of: "{") else { return nil }
        var depth = 0
        var inString = false
        var escaped = false
        var idx = firstBrace
        while idx < slice.endIndex {
            let ch = slice[idx]
            if inString {
                if escaped {
                    escaped = false
                } else if ch == "\\" {
                    escaped = true
                } else if ch == "\"" {
                    inString = false
                }
            } else {
                if ch == "\"" {
                    inString = true
                } else if ch == "{" {
                    depth += 1
                } else if ch == "}" {
                    depth -= 1
                    if depth == 0 {
                        return String(slice[firstBrace...idx])
                    }
                }
            }
            idx = slice.index(after: idx)
        }
        return nil
    }

    private static func parseHTMLBody(_ htmlFragment: String) -> [ArticleBlock] {
        guard let doc = try? SwiftSoup.parseBodyFragment(htmlFragment),
              let body = doc.body() else {
            return []
        }
        return parseContainerElements(body)
    }

    private static func parseContainerElements(_ container: Element) -> [ArticleBlock] {
        var result = [ArticleBlock]()
        guard let elements = try? container.select("p, h1, h2, h3, h4, blockquote, img") else {
            return result
        }
        var seenImages = Set<String>()
        for el in elements.array() {
            let tag = el.tagName().lowercased()
            if tag == "img" {
                let rawSrc = (try? el.attr("data-src")).flatMap { $0.isEmpty ? nil : $0 }
                    ?? (try? el.attr("src")) ?? ""
                let normalized = ArticleViewURLHelper.normalizedImageURL(rawSrc)
                if !normalized.isEmpty && !seenImages.contains(normalized) {
                    seenImages.insert(normalized)
                    result.append(ArticleBlock(kind: .image(normalized)))
                }
            } else {
                let text = ((try? el.text()) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    if tag == "blockquote" {
                        result.append(ArticleBlock(kind: .quote(text)))
                    } else {
                        let isHeading = tag.hasPrefix("h")
                        result.append(ArticleBlock(kind: .text(text, isBold: isHeading)))
                    }
                }
            }
        }
        return result
    }
}
#endif
