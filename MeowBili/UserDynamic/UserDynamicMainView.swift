//
//
//  UserDynamicMainView.swift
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
import Alamofire
import SwiftyJSON
import DarockFoundation
import SDWebImageSwiftUI

struct DynamicPreviewImage: Identifiable {
    let id = UUID()
    let url: String
}

enum BiliDynamicParser {
    static func normalizedURL(_ raw: String) -> String {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("//") {
            return "https:" + s
        } else if s.hasPrefix("http://") {
            return "https://" + s.dropFirst(7)
        }
        return s
    }

    static func parseItem(_ item: JSON) -> [String: Any?] {
        let rawType = item["type"].string ?? "DYNAMIC_TYPE_WORD"
        let dynType = BiliDynamicType(rawValue: rawType) ?? .text
        let major = item["modules"]["module_dynamic"]["major"]
        let descText = item["modules"]["module_dynamic"]["desc"]["text"].string ?? ""
        let opusSummaryText = major["opus"]["summary"]["text"].string ?? ""
        let withText = descText.isEmpty ? opusSummaryText : descText

        let draws: [[String: String]]? = {
            var dTmp = [[String: String]]()
            for draw in major["draw"]["items"].arrayValue {
                let src = normalizedURL(draw["src"].stringValue)
                if !src.isEmpty {
                    dTmp.append(["Src": src])
                }
            }
            if dTmp.isEmpty {
                for pic in major["opus"]["pics"].arrayValue {
                    let src = normalizedURL(pic["url"].stringValue)
                    if !src.isEmpty {
                        dTmp.append(["Src": src])
                    }
                }
            }
            return dTmp.isEmpty ? nil : dTmp
        }()

        let article: [String: String]? = {
            if dynType == .article {
                let art = major["article"]
                if art.exists() && art["id"].intValue > 0 {
                    let cover = normalizedURL(art["covers"][0].stringValue)
                    return [
                        "CV": String(art["id"].intValue),
                        "Title": art["title"].string ?? "[专栏]",
                        "Summary": art["desc"].string ?? "",
                        "Pic": cover,
                        "Label": art["label"].string ?? ""
                    ]
                }
                let opus = major["opus"]
                if opus.exists() {
                    let jumpUrl = opus["jump_url"].stringValue
                    var cvOrOpus = "opus:\(item["id_str"].stringValue)"
                    if let cvRange = jumpUrl.range(of: "cv") {
                        let digits = jumpUrl[cvRange.upperBound...].prefix { $0.isNumber }
                        if !digits.isEmpty {
                            cvOrOpus = String(digits)
                        }
                    } else if !jumpUrl.isEmpty {
                        cvOrOpus = normalizedURL(jumpUrl)
                    }
                    let cover = normalizedURL(opus["pics"][0]["url"].stringValue)
                    return [
                        "CV": cvOrOpus,
                        "Title": opus["title"].string ?? "[专栏]",
                        "Summary": opus["summary"]["text"].string ?? "",
                        "Pic": cover,
                        "Label": ""
                    ]
                }
            }
            return nil
        }()

        let archive: [String: String]? = {
            if dynType == .video {
                let arc = major["archive"]
                return [
                    "Pic": normalizedURL(arc["cover"].string ?? ""),
                    "Title": arc["title"].string ?? "",
                    "BV": arc["bvid"].string ?? "",
                    "UP": item["modules"]["module_author"]["name"].string ?? "",
                    "View": arc["stat"]["play"].string ?? "-1",
                    "Danmaku": arc["stat"]["danmaku"].string ?? "-1"
                ]
            }
            return nil
        }()

        let live: [String: String]? = {
            if dynType == .live {
                do {
                    let liveContentJson = try JSON(data: (major["live_rcmd"]["content"].string ?? "").data(using: .utf8) ?? Data())
                    return [
                        "Cover": normalizedURL(liveContentJson["live_play_info"]["cover"].string ?? ""),
                        "Title": liveContentJson["live_play_info"]["title"].string ?? "",
                        "ID": String(liveContentJson["live_play_info"]["room_id"].int ?? 0),
                        "Type": liveContentJson["live_play_info"]["area_name"].string ?? "",
                        "ViewStr": liveContentJson["live_play_info"]["watched_show"]["text_large"].string ?? "-1"
                    ]
                } catch {
                    return nil
                }
            }
            return nil
        }()

        let forward: [String: Any?]? = {
            if dynType == .forward && item["orig"].exists() {
                return parseItem(item["orig"])
            }
            return nil
        }()

        return [
            "WithText": withText,
            "Type": dynType,
            "Draws": draws,
            "Article": article,
            "Archive": archive,
            "Live": live,
            "Forward": forward,
            "SenderPic": normalizedURL(item["modules"]["module_author"]["face"].string ?? ""),
            "SenderName": item["modules"]["module_author"]["name"].string ?? "",
            "SenderID": String(item["modules"]["module_author"]["mid"].int64 ?? 0),
            "SendTimeStr": item["modules"]["module_author"]["pub_time"].string ?? "0000/00/00",
            "SharedCount": String(item["modules"]["module_stat"]["forward"]["count"].int ?? -1),
            "LikedCount": String(item["modules"]["module_stat"]["like"]["count"].int ?? -1),
            "IsLiked": item["modules"]["module_stat"]["like"]["status"].bool ?? false,
            "CommentCount": String(item["modules"]["module_stat"]["comment"]["count"].int ?? -1),
            "DynamicID": item["id_str"].string ?? ""
        ]
    }
}

@ViewBuilder
func DynamicArticleCard(_ article: [String: String]) -> some View {
    NavigationLink(destination: { ArticleView(cvid: article["CV"] ?? "") }, label: {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 6) {
                if let pic = article["Pic"], !pic.isEmpty, let picURL = URL(string: pic + "@120w") {
                    WebImage(url: picURL, options: [.progressiveLoad, .scaleDownLargeImages])
                        .resizable()
                        .placeholder {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(hex: 0x3D3D3D))
                                .frame(width: 48, height: 34)
                                .redacted(reason: .placeholder)
                        }
                        .scaledToFill()
                        .frame(width: 48, height: 34)
                        .clipped()
                        .cornerRadius(6)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(article["Title"] ?? "[专栏]")
                        .font(.system(size: 13, weight: .bold))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if let summary = article["Summary"], !summary.isEmpty {
                        Text(summary)
                            .font(.system(size: 11))
                            .foregroundColor(.gray)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 4) {
                Image(systemName: "doc.richtext")
                Text(article["Label"]?.isEmpty == false ? article["Label"]! : "专栏文章")
                Spacer()
            }
            .font(.system(size: 10))
            .foregroundColor(.gray)
        }
        #if os(watchOS)
        .padding(8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        #endif
    })
    #if os(watchOS)
    .buttonStyle(.plain)
    #else
    .buttonBorderShape(.roundedRectangle(radius: 14))
    #endif
}

@ViewBuilder
func DynamicImagesGrid(draws: [[String: String]], onTapImage: @escaping (String) -> Void) -> some View {
    #if !os(watchOS)
    LazyVGrid(columns: [GridItem(.fixed((UIScreen.main.bounds.width - 50) / 3)), GridItem(.fixed((UIScreen.main.bounds.width - 50) / 3)), GridItem(.fixed((UIScreen.main.bounds.width - 50) / 3))]) {
        ForEach(0..<draws.count, id: \.self) { j in
            if let src = draws[j]["Src"], !src.isEmpty {
                NavigationLink(destination: { ImageViewerView(url: src) }) {
                    WebImage(url: URL(string: src), options: [.progressiveLoad])
                        .resizable()
                        .scaledToFit()
                        .cornerRadius(5)
                }
            }
        }
    }
    #else
    let cols = draws.count == 1 ? [GridItem(.flexible())] : (draws.count == 2 ? [GridItem(.flexible()), GridItem(.flexible())] : [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())])
    LazyVGrid(columns: cols, spacing: 4) {
        ForEach(0..<draws.count, id: \.self) { j in
            if let src = draws[j]["Src"], !src.isEmpty {
                let thumbSuffix = draws.count == 1 ? "@240w" : "@120w_120h_1c"
                Button(action: {
                    onTapImage(src)
                }, label: {
                    WebImage(url: URL(string: src + thumbSuffix), options: [.progressiveLoad, .scaleDownLargeImages])
                        .resizable()
                        .placeholder {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(hex: 0x3D3D3D))
                                .frame(height: draws.count == 1 ? 85 : 48)
                                .redacted(reason: .placeholder)
                        }
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: draws.count == 1 ? 85 : 48)
                        .clipped()
                        .cornerRadius(6)
                })
                .buttonStyle(.plain)
            }
        }
    }
    #endif
}

struct UserDynamicMainView: View {
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""
    @State private var dynamics = [[String: Any?]]()
    @State private var seenDynamicIDs = Set<String>()
    @State private var isLoaded = false
    @State private var nextLoadPage = 1
    @State private var lastDynamicID = ""
    @State private var isLoadingNew = false
    @State private var loadGeneration = 0
    @State private var isDynamicSendPresented = false
    @State private var previewImage: DynamicPreviewImage?
    var body: some View {
        if sessdata != "" {
            ScrollView {
                LazyVStack {
                    if dynamics.count != 0 {
                        #if !os(watchOS)
                        Button(action: {
                            isDynamicSendPresented = true
                        }, label: {
                            Label("发送动态", systemImage: "square.and.pencil")
                        })
                        .buttonStyle(.borderedProminent)
                        #endif
                        ForEach(0..<dynamics.count, id: \.self) { i in
                            let item = dynamics[i]
                            let dynType = (item["Type"] as? BiliDynamicType) ?? .text
                            let senderID = (item["SenderID"] as? String) ?? ""
                            let senderPic = (item["SenderPic"] as? String) ?? ""
                            let senderName = (item["SenderName"] as? String) ?? ""
                            let sendTimeStr = (item["SendTimeStr"] as? String) ?? ""
                            let withText = (item["WithText"] as? String) ?? ""
                            VStack(alignment: .leading, spacing: 6) {
                                NavigationLink(destination: { UserDetailView(uid: senderID) }, label: {
                                    HStack {
                                        WebImage(url: URL(string: senderPic + "@60w"))
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 30, height: 30)
                                            .clipShape(Circle())
                                        VStack {
                                            HStack {
                                                Text(senderName)
                                                    .font(.system(size: 14, weight: .bold))
                                                    .lineLimit(1)
                                                Spacer()
                                            }
                                            HStack {
                                                Text(sendTimeStr + { () -> String in
                                                    switch dynType {
                                                    case .draw, .text:
                                                        return ""
                                                    case .video:
                                                        return " · 投稿了视频"
                                                    case .live:
                                                        return "直播了"
                                                    case .forward:
                                                        return " · 转发动态"
                                                    case .article:
                                                        return " · 投稿了专栏"
                                                    }
                                                }())
                                                .font(.system(size: 10))
                                                .foregroundColor(.gray)
                                                .lineLimit(1)
                                                Spacer()
                                            }
                                        }
                                        Spacer()
                                    }
                                })
                                .buttonStyle(.plain)
                                if withText != "" {
                                    NavigationLink(destination: { DynamicDetailView(dynamicDetails: item) }, label: {
                                        HStack {
                                            LinkDetectText(inputURL: Binding<String>(get: {
                                                withText
                                            }, set: { _ in }))
                                            .font(.system(size: 15))
                                            .lineLimit(10)
                                            Spacer()
                                        }
                                    })
                                    .buttonStyle(.plain)
                                }
                                if let draws = item["Draws"] as? [[String: String]], !draws.isEmpty, dynType != .article {
                                    DynamicImagesGrid(draws: draws) { src in
                                        previewImage = DynamicPreviewImage(url: src)
                                    }
                                }
                                if dynType == .article {
                                    if let article = item["Article"] as? [String: String] {
                                        DynamicArticleCard(article)
                                    }
                                } else if dynType == .video {
                                    if let archive = item["Archive"] as? [String: String] {
                                        VideoCard(archive)
                                    }
                                } else if dynType == .live {
                                    if let liveInfo = item["Live"] as? [String: String] {
                                        NavigationLink(destination: { LiveDetailView(liveDetails: liveInfo) }, label: {
                                            VStack {
                                                HStack {
                                                    WebImage(url: URL(string: (liveInfo["Cover"] ?? "") + "@50w"), options: [.progressiveLoad, .scaleDownLargeImages])
                                                        .placeholder {
                                                            RoundedRectangle(cornerRadius: 7)
                                                                .frame(width: 50)
                                                                .foregroundColor(Color(hex: 0x3D3D3D))
                                                                .redacted(reason: .placeholder)
                                                        }
                                                        .cornerRadius(7)
                                                    Text(liveInfo["Title"] ?? "")
                                                        .font(.system(size: 14, weight: .bold))
                                                        .lineLimit(2)
                                                    Spacer()
                                                }
                                                HStack {
                                                    Text("\(liveInfo["Type"] ?? "") · \(liveInfo["ViewStr"] ?? "")")
                                                    Spacer()
                                                }
                                                .lineLimit(1)
                                                .font(.system(size: 11))
                                                .foregroundColor(.gray)
                                            }
                                            #if os(watchOS)
                                            .padding(8)
                                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                                            #endif
                                        })
                                        #if os(watchOS)
                                        .buttonStyle(.plain)
                                        #else
                                        .buttonBorderShape(.roundedRectangle(radius: 14))
                                        #endif
                                    }
                                } else if dynType == .forward {
                                    if let orig = item["Forward"] as? [String: Any?] {
                                        let origType = (orig["Type"] as? BiliDynamicType) ?? .text
                                        let origPic = (orig["SenderPic"] as? String) ?? ""
                                        let origName = (orig["SenderName"] as? String) ?? ""
                                        let origTime = (orig["SendTimeStr"] as? String) ?? ""
                                        let origText = (orig["WithText"] as? String) ?? ""
                                        VStack(alignment: .leading, spacing: 6) {
                                            NavigationLink(destination: { DynamicDetailView(dynamicDetails: orig) }, label: {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    HStack {
                                                        WebImage(url: URL(string: origPic + "@60w"))
                                                            .resizable()
                                                            .scaledToFit()
                                                            .frame(width: 24, height: 24)
                                                            .clipShape(Circle())
                                                        VStack(alignment: .leading) {
                                                            Text(origName)
                                                                .font(.system(size: 13, weight: .bold))
                                                                .lineLimit(1)
                                                            Text(origTime + { () -> String in
                                                                switch origType {
                                                                case .draw, .text:
                                                                    return ""
                                                                case .video:
                                                                    return " · 投稿了视频"
                                                                case .live:
                                                                    return " · 直播了"
                                                                case .forward:
                                                                    return " · 转发动态"
                                                                case .article:
                                                                    return " · 投稿了专栏"
                                                                }
                                                            }())
                                                            .font(.system(size: 10))
                                                            .foregroundColor(.gray)
                                                            .lineLimit(1)
                                                        }
                                                        Spacer()
                                                    }
                                                    if origText != "" {
                                                        Text(origText)
                                                            .font(.system(size: 14))
                                                            .lineLimit(5)
                                                            .multilineTextAlignment(.leading)
                                                    }
                                                }
                                            })
                                            .buttonStyle(.plain)
                                            if let draws = orig["Draws"] as? [[String: String]], !draws.isEmpty, origType != .article {
                                                DynamicImagesGrid(draws: draws) { src in
                                                    previewImage = DynamicPreviewImage(url: src)
                                                }
                                            }
                                            if origType == .article, let article = orig["Article"] as? [String: String] {
                                                DynamicArticleCard(article)
                                            } else if origType == .video, let archive = orig["Archive"] as? [String: String] {
                                                VideoCard(archive)
                                            } else if origType == .live, let liveInfo = orig["Live"] as? [String: String] {
                                                NavigationLink(destination: { LiveDetailView(liveDetails: liveInfo) }, label: {
                                                    HStack {
                                                        WebImage(url: URL(string: (liveInfo["Cover"] ?? "") + "@50w"), options: [.progressiveLoad, .scaleDownLargeImages])
                                                            .resizable()
                                                            .scaledToFit()
                                                            .frame(width: 44)
                                                            .cornerRadius(6)
                                                        Text(liveInfo["Title"] ?? "")
                                                            .font(.system(size: 13, weight: .bold))
                                                            .lineLimit(2)
                                                        Spacer()
                                                    }
                                                })
                                                .buttonStyle(.plain)
                                            }
                                        }
                                        .padding(8)
                                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                                    }
                                }
                                Divider()
                            }
                        }
                        Button(action: {
                            ContinueLoadDynamic()
                        }, label: {
                            if !isLoadingNew {
                                Text("Home.more")
                                    .font(.system(size: 18, weight: .bold))
                            } else {
                                ProgressView()
                            }
                        })
                        .buttonStyle(.borderedProminent)
                    } else {
                        ProgressView()
                    }
                }
                #if !os(watchOS)
                .padding()
                #endif
            }
            .navigationTitle("Moments")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                resetAndReload()
            }
            .sheet(isPresented: $isDynamicSendPresented, content: { DynamicSendView() })
            .sheet(item: $previewImage) { img in
                ImageViewerView(url: img.url)
            }
            .onAppear {
                if !isLoaded {
                    ContinueLoadDynamic()
                    isLoaded = true
                }
            }
            #if os(watchOS)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: {
                        resetAndReload()
                    }, label: {
                        Image(systemName: "arrow.clockwise")
                            .foregroundColor(.accentColor)
                    })
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(destination: { DynamicSendView() }, label: {
                        Image(systemName: "square.and.pencil")
                    })
                }
            }
            #endif
        } else {
            Text("Moments.requires-login")
                .navigationTitle("Moments")
        }
    }

    private func resetAndReload() {
        loadGeneration += 1
        lastDynamicID = ""
        nextLoadPage = 1
        seenDynamicIDs.removeAll()
        dynamics.removeAll()
        isLoadingNew = false
        ContinueLoadDynamic(force: true)
    }
    
    func ContinueLoadDynamic(force: Bool = false) {
        guard force || !isLoadingNew else { return }
        isLoadingNew = true
        let requestGeneration = loadGeneration
        var cookieParts = ["SESSDATA=\(sessdata)"]
        if !globalBuvid3.isEmpty { cookieParts.append("buvid3=\(globalBuvid3)") }
        if !globalBuvid4.isEmpty { cookieParts.append("buvid4=\(globalBuvid4)") }
        let headers: HTTPHeaders = [
            "cookie": cookieParts.joined(separator: "; "),
            "Referer": "https://t.bilibili.com/",
            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
        ]
        let offsetParam = lastDynamicID.isEmpty ? "" : "&offset=\(lastDynamicID)"
        requestJSON("https://api.bilibili.com/x/polymer/web-dynamic/v1/feed/all?type=all\(offsetParam)&page=\(nextLoadPage)&features=itemOpusStyle", headers: headers) { respJson, isSuccess in
            guard requestGeneration == loadGeneration else { return }
            defer { isLoadingNew = false }
            if isSuccess {
                if !CheckBApiError(from: respJson) { return }
                let items = respJson["data"]["items"].arrayValue
                for item in items {
                    let dynID = item["id_str"].stringValue
                    if !dynID.isEmpty && seenDynamicIDs.contains(dynID) { continue }
                    if !dynID.isEmpty { seenDynamicIDs.insert(dynID) }
                    dynamics.append(BiliDynamicParser.parseItem(item))
                }
                let nextOffset = respJson["data"]["offset"].stringValue
                if !nextOffset.isEmpty {
                    lastDynamicID = nextOffset
                    nextLoadPage += 1
                } else if let dynamicLast = dynamics.last?["DynamicID"] as? String, !dynamicLast.isEmpty {
                    lastDynamicID = dynamicLast
                    nextLoadPage += 1
                }
            }
        }
    }
}

enum BiliDynamicType: String {
    case forward = "DYNAMIC_TYPE_FORWARD" // 转发
    case video = "DYNAMIC_TYPE_AV" // 投稿视频
    case text = "DYNAMIC_TYPE_WORD" // 纯文本
    case draw = "DYNAMIC_TYPE_DRAW" // 带图
    case article = "DYNAMIC_TYPE_ARTICLE" // 专栏
    case live = "DYNAMIC_TYPE_LIVE_RCMD" // 直播开播
}

struct UserDynamicMainView_Previews: PreviewProvider {
    static var previews: some View {
        UserDynamicMainView()
    }
}
