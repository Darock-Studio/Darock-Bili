//
//
//  UserDynamicListView.swift
//  MeowBili
//
//  Created by memz233 on 2024/2/14.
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

struct UserDynamicListView: View {
    var uid: String
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""
    @AppStorage("CachedBiliTicket") private var cachedBiliTicket = ""
    @State private var dynamics = [[String: Any?]]()
    @State private var isLoaded = false
    @State private var isLoadingNew = false
    @State private var dynamicsGeneration = 0
    @State private var didFailLoading = false
    @State private var hasMore = true
    @State private var offsetCursor = ""
    @State private var loadedDynamicIDs = Set<String>()
    @State private var didRetryEmptyPage = false
    #if os(watchOS)
    @State private var isDynamicImagePresented = [[Bool]]()
    @State private var isTextExpanded = [Bool]()
    @State private var isSenderDetailsPresented = [Bool]()
    #endif
    var body: some View {
        WatchFixedScroll {
            Section {
                if dynamics.isEmpty {
                    emptyStateView
                }
                ForEach(0..<dynamics.count, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 6) {
                        #if os(watchOS)
                        HStack {
                            WebImage(url: boundedImageURL(dynamics[i]["SenderPic"] as? String ?? "", width: 72, height: 72), options: [.progressiveLoad, .scaleDownLargeImages])
                                .resizable()
                                .frame(width: 35, height: 35)
                                .clipShape(Circle())
                            VStack(alignment: .leading) {
                                Text(dynamics[i]["SenderName"] as? String ?? "")
                                    .font(.system(size: 14, weight: .bold))
                                    .lineLimit(1)
                                HStack(spacing: 4) {
                                    if (dynamics[i]["TopTag"] as? String)?.isEmpty == false {
                                        Image(systemName: "pin.fill")
                                            .font(.system(size: 9))
                                            .foregroundColor(.accentColor)
                                        Text(dynamics[i]["TopTag"] as! String)
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(.accentColor)
                                    }
                                    Text(dynamics[i]["SendTimeStr"]! as! String)
                                        .font(.system(size: 10))
                                        .opacity(0.6)
                                }
                            }
                            .navigationDestination(isPresented: $isSenderDetailsPresented[i], destination: { UserDetailView(uid: dynamics[i]["SenderID"] as? String ?? "") })
                            Spacer()
                        }
                        .onTapGesture {
                            isSenderDetailsPresented[i] = true
                        }
                        #endif
                        if dynamics[i]["WithText"]! as! String != "" {
                            #if os(watchOS)
                            if isTextExpanded.count > i {
                                WatchDynamicText(text: dynamics[i]["WithText"]! as! String, isExpanded: $isTextExpanded[i], dynamicDetails: dynamics[i])
                            }
                            #else
                            NavigationLink(destination: { DynamicDetailView(dynamicDetails: dynamics[i]) }, label: {
                                HStack {
                                    LinkDetectText(inputURL: Binding<String>(get: {
                                        dynamics[i]["WithText"]! as! String
                                    }, set: { _ in }))
                                    .font(.system(size: 16))
                                    Spacer()
                                }
                            })
                            .buttonStyle(.plain)
                            #endif
                        }
                        if dynamics[i]["Type"]! as! BiliDynamicType == .draw {
                            if let draws = dynamics[i]["Draws"] as? [[String: String]] {
                                #if !os(watchOS)
                                LazyVGrid(columns: [GridItem(.fixed((UIScreen.main.bounds.width - 50) / 3)), GridItem(.fixed((UIScreen.main.bounds.width - 50) / 3)), GridItem(.fixed((UIScreen.main.bounds.width - 50) / 3))]) {
                                    ForEach(0..<draws.count, id: \.self) { j in
                                        VStack {
                                            NavigationLink(destination: { ImageViewerView(url: draws[j]["Src"]!) }) {
                                                WebImage(url: boundedImageURL(draws[j]["Src"] ?? "", width: 300), options: [.progressiveLoad, .scaleDownLargeImages])
                                                    .resizable()
                                                    .scaledToFit()
                                                    .cornerRadius(5)
                                            }
                                        }
                                    }
                                }
                                #else
                                if draws.count == 1 {
                                    if !isDynamicImagePresented[i].isEmpty {
                                        WatchDynamicLargePicture(url: draws[0]["Src"]!, isPresented: $isDynamicImagePresented[i][0])
                                    }
                                } else {
                                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                                        ForEach(0..<draws.count, id: \.self) { j in
                                            if isDynamicImagePresented[i].count > j {
                                                WatchDynamicThumb(url: draws[j]["Src"]!, isPresented: $isDynamicImagePresented[i][j], imageSpec: "@240w_240h_1c", side: 95, height: 95)
                                            }
                                        }
                                    }
                                }
                                #endif
                            }
                        } else if dynamics[i]["Type"]! as! BiliDynamicType == .video {
                            if let archive = dynamics[i]["Archive"] as? [String: String] {
                                #if os(watchOS)
                                VideoCard(archive, plain: true)
                                #else
                                VideoCard(archive)
                                #endif
                            }
                        } else if dynamics[i]["Type"]! as! BiliDynamicType == .live {
                            if let liveInfo = dynamics[i]["Live"] as? [String: String] {
                                NavigationLink(destination: { LiveDetailView(liveDetails: liveInfo) }, label: {
                                    VStack {
                                        HStack {
                                            WebImage(url: URL(string: liveInfo["Cover"]! + "@50w")!, options: [.progressiveLoad, .scaleDownLargeImages])
                                                .placeholder {
                                                    RoundedRectangle(cornerRadius: 7)
                                                        .frame(width: 50)
                                                        .foregroundColor(Color(hex: 0x3D3D3D))
                                                        .redacted(reason: .placeholder)
                                                }
                                                .cornerRadius(7)
                                            Text(liveInfo["Title"]!)
                                                .font(.system(size: 14, weight: .bold))
                                                .lineLimit(2)
                                            Spacer()
                                        }
                                        HStack {
                                            Text("\(liveInfo["Type"]!) · \(liveInfo["ViewStr"]!)")
                                            Spacer()
                                        }
                                        .lineLimit(1)
                                        .font(.system(size: 11))
                                        .foregroundColor(.gray)
                                    }
                                })
                                .buttonBorderShape(.roundedRectangle(radius: 14))
                            }
                        } else if dynamics[i]["Type"]! as! BiliDynamicType == .forward {
                            if let origData = dynamics[i]["Forward"] as? [String: Any?]? {
                                if let orig = origData {
                                    NavigationLink(destination: { DynamicDetailView(dynamicDetails: orig) }, label: {
                                        VStack {
                                            if orig["WithText"]! as! String != "" {
                                                HStack {
                                                    LinkDetectText(inputURL: Binding<String>(get: {
                                                        orig["WithText"]! as! String
                                                    }, set: { _ in }))
                                                    .font(.system(size: 16))
                                                    .lineLimit(5)
                                                    Spacer()
                                                }
                                            }
                                            if orig["Type"]! as! BiliDynamicType == .draw {
                                                if let draws = orig["Draws"] as? [[String: String]] {
                                                    #if !os(watchOS)
                                                    LazyVGrid(columns: [GridItem(.fixed((UIScreen.main.bounds.width - 50) / 3)), GridItem(.fixed((UIScreen.main.bounds.width - 50) / 3)), GridItem(.fixed((UIScreen.main.bounds.width - 50) / 3))]) {
                                                        ForEach(0..<draws.count, id: \.self) { j in
                                                            VStack {
                                                                NavigationLink(destination: { ImageViewerView(url: draws[j]["Src"]!) }) {
                                                                    WebImage(url: boundedImageURL(draws[j]["Src"] ?? "", width: 300), options: [.progressiveLoad, .scaleDownLargeImages])
                                                                        .resizable()
                                                                        .scaledToFit()
                                                                        .cornerRadius(5)
                                                                }
                                                            }
                                                        }
                                                    }
                                                    #else
                                                    if draws.count == 1 {
                                                        if !isDynamicImagePresented[i].isEmpty {
                                                            WatchDynamicLargePicture(url: draws[0]["Src"]!, isPresented: $isDynamicImagePresented[i][0])
                                                        }
                                                    } else {
                                                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                                                            ForEach(0..<draws.count, id: \.self) { j in
                                                                if isDynamicImagePresented[i].count > j {
                                                                    WatchDynamicThumb(url: draws[j]["Src"]!, isPresented: $isDynamicImagePresented[i][j], side: 80, height: 80)
                                                                }
                                                            }
                                                        }
                                                    }
                                                    #endif
                                                }
                                            } else if orig["Type"]! as! BiliDynamicType == .video {
                                                if let archive = orig["Archive"] as? [String: String] {
                                                    #if os(watchOS)
                                                    VideoCard(archive, plain: true)
                                                        .disabled(true)
                                                    #else
                                                    VideoCard(archive)
                                                        .disabled(true)
                                                    #endif
                                                }
                                            } else if orig["Type"]! as! BiliDynamicType == .live {
                                                if let liveInfo = orig["Live"] as? [String: String] {
                                                    NavigationLink(destination: { LiveDetailView(liveDetails: liveInfo) }, label: {
                                                        VStack {
                                                            HStack {
                                                                WebImage(url: URL(string: liveInfo["Cover"]! + "@50w")!, options: [.progressiveLoad, .scaleDownLargeImages])
                                                                    .placeholder {
                                                                        RoundedRectangle(cornerRadius: 7)
                                                                            .frame(width: 50)
                                                                            .foregroundColor(Color(hex: 0x3D3D3D))
                                                                            .redacted(reason: .placeholder)
                                                                    }
                                                                    .cornerRadius(7)
                                                                Text(liveInfo["Title"]!)
                                                                    .font(.system(size: 14, weight: .bold))
                                                                    .lineLimit(2)
                                                                Spacer()
                                                            }
                                                            HStack {
                                                                Text("\(liveInfo["Type"]!) · \(liveInfo["ViewStr"]!)")
                                                                Spacer()
                                                            }
                                                            .lineLimit(1)
                                                            .font(.system(size: 11))
                                                            .foregroundColor(.gray)
                                                        }
                                                    })
                                                    .buttonBorderShape(.roundedRectangle(radius: 14))
                                                    .disabled(true)
                                                }
                                            }
                                        }
                                    })
                                    .buttonBorderShape(.roundedRectangle(radius: 14))
                                }
                            }
                        }
                        #if !os(watchOS)
                        Divider()
                        #endif
                        #if os(watchOS)
                        WatchDynamicStats(likes: dynamics[i]["LikedCount"] as? String ?? "-1", comments: dynamics[i]["CommentCount"] as? String ?? "-1", isLiked: (dynamics[i]["IsLiked"] as? Bool) ?? false)
                        Divider()
                        #endif
                    }
                }
            }
            if !dynamics.isEmpty && hasMore {
                Section {
                    Button(action: {
                        ContinueLoadDynamic()
                    }, label: {
                        if !isLoadingNew {
                            Text("Home.more")
                                .bold()
                        } else {
                            ProgressView()
                        }
                    })
                    .disabled(isLoadingNew)
                }
            }
        }
        .navigationTitle("Moments")
        .navigationBarTitleDisplayMode(.large)
        .refreshable {
            resetDynamicList()
            ContinueLoadDynamic(force: true)
        }
        .onAppear {
            if dynamics.isEmpty && !isLoadingNew {
                ContinueLoadDynamic()
            }
        }
    }
    
    @ViewBuilder
    private var emptyStateView: some View {
        if isLoadingNew {
            ProgressView()
        } else if didFailLoading {
            VStack(spacing: 8) {
                Text("动态加载失败")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                Button("重试") {
                    ContinueLoadDynamic()
                }
            }
        } else if isLoaded {
            VStack(spacing: 8) {
                Text("暂无动态")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                Button("重试") {
                    ContinueLoadDynamic()
                }
            }
        } else {
            ProgressView()
        }
    }
    
    func resetDynamicList() {
        dynamicsGeneration += 1
        offsetCursor = ""
        hasMore = true
        isLoaded = false
        didFailLoading = false
        dynamics.removeAll()
        loadedDynamicIDs.removeAll()
        didRetryEmptyPage = false
        #if os(watchOS)
        isDynamicImagePresented.removeAll()
        isTextExpanded.removeAll()
        isSenderDetailsPresented.removeAll()
        #endif
    }
    
    func ContinueLoadDynamic(retryCount: Int = 0, waitCount: Int = 0, generation: Int? = nil, force: Bool = false) {
        // A refresh invalidates every request issued before it, so only the
        // newest request may mutate the list state, including delayed retries.
        let requestGeneration = generation ?? dynamicsGeneration
        guard requestGeneration == dynamicsGeneration else { return }
        if !force {
            guard !isLoadingNew else { return }
        }
        // The device fingerprint is fetched when the app becomes active, wait for it instead of
        // sending a made-up buvid3 which the server quietly answers with an empty list.
        if globalBuvid3.isEmpty && waitCount < 10 {
            isLoadingNew = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                guard requestGeneration == dynamicsGeneration else { return }
                isLoadingNew = false
                ContinueLoadDynamic(retryCount: retryCount, waitCount: waitCount + 1, generation: requestGeneration)
            }
            return
        }
        isLoadingNew = true
        didFailLoading = false
        let buvid3 = globalBuvid3.isEmpty ? UuidInfoc.gen() : globalBuvid3
        let buvid4 = globalBuvid4.isEmpty ? "buvid4-failed-1" : globalBuvid4
        let headers: HTTPHeaders = [
            "cookie": "SESSDATA=\(sessdata); buvid_fp=e651c1a382430ea93631e09474e0b395; buvid3=\(buvid3); buvid4=\(buvid4); b_nut=\(Date.now.timeStamp); _uuid=\(UuidInfoc.gen()); bili_ticket=\(cachedBiliTicket)",
            "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Safari/605.1.15",
            "Referer": "https://space.bilibili.com/\(uid)/dynamic",
            "Origin": "https://space.bilibili.com"
        ]
        var parameters = ["host_mid": uid,
                          "features": "itemOpusStyle",
                          "platform": "web",
                          "timezone_offset": "-480"]
        // The first page must not carry an empty `offset`, the server treats it as an invalid cursor.
        if !offsetCursor.isEmpty {
            parameters["offset"] = offsetCursor
        }
        // The space feed now requires a WBI signature, otherwise it answers -412/-352.
        biliWbiSign(parameters: parameters) { signed in
            guard let signed else {
                DispatchQueue.main.async {
                    guard requestGeneration == dynamicsGeneration else { return }
                    isLoadingNew = false
                    didFailLoading = true
                }
                return
            }
            requestJSON("https://api.bilibili.com/x/polymer/web-dynamic/v1/feed/space?\(signed)", headers: headers) { respJson, isSuccess in
                DispatchQueue.main.async {
                    guard requestGeneration == dynamicsGeneration else { return }
                    let code = respJson["code"].int ?? -1
                    // The space feed is rate limited aggressively, retry a few times before giving up.
                    if (!isSuccess || code == -352 || code == -412), retryCount < 3 {
                        isLoadingNew = false
                        let delay = 1.2 * Double(1 << retryCount)
                        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                            ContinueLoadDynamic(retryCount: retryCount + 1, generation: requestGeneration)
                        }
                        return
                    }
                    isLoadingNew = false
                    guard isSuccess, CheckBApiError(from: respJson) else {
                        didFailLoading = true
                        return
                    }
                    #if DEBUG
                    debugPrint(respJson)
                    #endif
                    let items = respJson["data"]["items"]
                    // Risk control sometimes answers an empty first page with code 0, retry once.
                    if items.count == 0 && dynamics.isEmpty && !didRetryEmptyPage {
                        didRetryEmptyPage = true
                        isLoadingNew = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            ContinueLoadDynamic(retryCount: 0, generation: requestGeneration)
                        }
                        return
                    }
                    for item in items {
                        let dynamicID = item.1["id_str"].string ?? ""
                        // Offset paging can overlap, skip the dynamics already on screen.
                        guard !dynamicID.isEmpty, !loadedDynamicIDs.contains(dynamicID) else { continue }
                        loadedDynamicIDs.insert(dynamicID)
                        #if os(watchOS)
                        isDynamicImagePresented.append([])
                        isTextExpanded.append(false)
                        isSenderDetailsPresented.append(false)
                        #endif
                        let itemForCount = dynamics.count
                        dynamics.append([
                            "WithText": { () -> String in
                                let module = item.1["modules"]["module_dynamic"]
                                let desc = module["desc"]["text"].string ?? ""
                                if !desc.isEmpty { return desc }
                                let major = module["major"]
                                if major["type"].string == "MAJOR_TYPE_OPUS" {
                                    return major["opus"]["summary"]["text"].string ?? ""
                                }
                                if major["type"].string == "MAJOR_TYPE_ARTICLE" {
                                    return major["article"]["title"].string ?? ""
                                }
                                return ""
                            }(),
                            "Type": BiliDynamicType(rawValue: item.1["type"].string ?? "DYNAMIC_TYPE_WORD") ?? .text,
                            "Draws": { () -> [[String: String]]? in
                                let major = item.1["modules"]["module_dynamic"]["major"]
                                // Newer image dynamics are returned as OPUS with the pictures under `major.opus`.
                                if major["type"].string == "MAJOR_TYPE_OPUS" {
                                    var dTmp = [[String: String]]()
                                    for pic in major["opus"]["pics"] {
                                        #if os(watchOS)
                                        isDynamicImagePresented[itemForCount].append(false)
                                        #endif
                                        dTmp.append(["Src": pic.1["url"].string ?? ""])
                                    }
                                    return dTmp
                                }
                                if BiliDynamicType(rawValue: item.1["type"].string ?? "DYNAMIC_TYPE_WORD") == .draw {
                                    var dTmp = [[String: String]]()
                                    for draw in major["draw"]["items"] {
                                        #if os(watchOS)
                                        isDynamicImagePresented[itemForCount].append(false)
                                        #endif
                                        dTmp.append(["Src": draw.1["src"].string ?? ""])
                                    }
                                    return dTmp
                                }
                                return nil
                            }(),
                            "Archive": { () -> [String: String]? in
                                if BiliDynamicType(rawValue: item.1["type"].string ?? "DYNAMIC_TYPE_WORD") == .video {
                                    let archive = item.1["modules"]["module_dynamic"]["major"]["archive"]
                                    return ["Pic": archive["cover"].string ?? "", "Title": archive["title"].string ?? "", "BV": archive["bvid"].string ?? "", "UP": item.1["modules"]["module_author"]["name"].string ?? "", "View": archive["stat"]["play"].string ?? "-1", "Danmaku": archive["stat"]["danmaku"].string ?? "-1"]
                                } else {
                                    return nil
                                }
                            }(),
                            "Live": { () -> [String: String]? in
                                if BiliDynamicType(rawValue: item.1["type"].string ?? "DYNAMIC_TYPE_WORD") == .live {
                                    do {
                                        let liveContentJson = try JSON(data: (item.1["modules"]["module_dynamic"]["major"]["live_rcmd"]["content"].string ?? "").data(using: .utf8) ?? Data())
                                        #if DEBUG
                                        debugPrint(liveContentJson)
                                        #endif
                                        return ["Cover": liveContentJson["live_play_info"]["cover"].string ?? "", "Title": liveContentJson["live_play_info"]["title"].string ?? "", "ID": String(liveContentJson["live_play_info"]["room_id"].int ?? 0), "Type": liveContentJson["live_play_info"]["area_name"].string ?? "", "ViewStr": liveContentJson["live_play_info"]["watched_show"]["text_large"].string ?? "-1"]
                                    } catch {
                                        return nil
                                    }
                                } else {
                                    return nil
                                }
                            }(),
                            "Forward": { () -> [String: Any?]? in
                                if BiliDynamicType(rawValue: item.1["type"].string ?? "DYNAMIC_TYPE_WORD") == .forward {
                                    let origData = item.1["orig"]
                                    return [
                                        "WithText": { () -> String in
                                            let module = origData["modules"]["module_dynamic"]
                                            let desc = module["desc"]["text"].string ?? ""
                                            if !desc.isEmpty { return desc }
                                            let major = module["major"]
                                            if major["type"].string == "MAJOR_TYPE_OPUS" {
                                                return major["opus"]["summary"]["text"].string ?? ""
                                            }
                                            if major["type"].string == "MAJOR_TYPE_ARTICLE" {
                                                return major["article"]["title"].string ?? ""
                                            }
                                            return ""
                                        }(),
                                        "Type": BiliDynamicType(rawValue: origData["type"].string ?? "DYNAMIC_TYPE_WORD") ?? .text,
                                        "Draws": { () -> [[String: String]]? in
                                            let major = origData["modules"]["module_dynamic"]["major"]
                                            if major["type"].string == "MAJOR_TYPE_OPUS" {
                                                var dTmp = [[String: String]]()
                                                for pic in major["opus"]["pics"] {
                                                    #if os(watchOS)
                                                    isDynamicImagePresented[itemForCount].append(false)
                                                    #endif
                                                    dTmp.append(["Src": pic.1["url"].string ?? ""])
                                                }
                                                return dTmp
                                            }
                                            if BiliDynamicType(rawValue: origData["type"].string ?? "DYNAMIC_TYPE_WORD") == .draw {
                                                var dTmp = [[String: String]]()
                                                for draw in major["draw"]["items"] {
                                                    #if os(watchOS)
                                                    isDynamicImagePresented[itemForCount].append(false)
                                                    #endif
                                                    dTmp.append(["Src": draw.1["src"].string ?? ""])
                                                }
                                                return dTmp
                                            } else {
                                                return nil
                                            }
                                        }(),
                                        "Archive": { () -> [String: String]? in
                                            if BiliDynamicType(rawValue: origData["type"].string ?? "DYNAMIC_TYPE_WORD") == .video {
                                                let archive = origData["modules"]["module_dynamic"]["major"]["archive"]
                                                return ["Pic": archive["cover"].string ?? "", "Title": archive["title"].string ?? "", "BV": archive["bvid"].string ?? "", "UP": origData["modules"]["module_author"]["name"].string ?? "", "View": archive["stat"]["play"].string ?? "-1", "Danmaku": archive["stat"]["danmaku"].string ?? "-1"]
                                            } else {
                                                return nil
                                            }
                                        }(),
                                        "Live": { () -> [String: String]? in
                                            if BiliDynamicType(rawValue: origData["type"].string ?? "DYNAMIC_TYPE_WORD") == .live {
                                                do {
                                                    let liveContentJson = try JSON(data: (origData["modules"]["module_dynamic"]["major"]["live_rcmd"]["content"].string ?? "").data(using: .utf8) ?? Data())
                                                    #if DEBUG
                                                    debugPrint(liveContentJson)
                                                    #endif
                                                    return ["Cover": liveContentJson["live_play_info"]["cover"].string ?? "", "Title": liveContentJson["live_play_info"]["title"].string ?? "", "ID": String(liveContentJson["live_play_info"]["room_id"].int ?? 0), "Type": liveContentJson["live_play_info"]["area_name"].string ?? "", "ViewStr": liveContentJson["live_play_info"]["watched_show"]["text_large"].string ?? "-1"]
                                                } catch {
                                                    return nil
                                                }
                                            } else {
                                                return nil
                                            }
                                        }(),
                                        "SenderPic": origData["modules"]["module_author"]["face"].string ?? "",
                                        "SenderName": origData["modules"]["module_author"]["name"].string ?? "",
                                        "SenderID": String(origData["modules"]["module_author"]["mid"].int ?? 0),
                                        "SendTimeStr": origData["modules"]["module_author"]["pub_time"].string ?? "0000/00/00",
                                        "SharedCount": String(origData["modules"]["module_stat"]["forward"]["count"].int ?? -1),
                                        "LikedCount": String(origData["modules"]["module_stat"]["like"]["count"].int ?? -1),
                                        "IsLiked": origData["modules"]["module_stat"]["like"]["status"].bool ?? false,
                                        "CommentCount": String(origData["modules"]["module_stat"]["comment"]["count"].int ?? -1),
                                        "DynamicID": origData["id_str"].string ?? ""
                                    ]
                                } else {
                                    return nil
                                }
                            }(),
                            "SenderPic": item.1["modules"]["module_author"]["face"].string ?? "",
                            "SenderName": item.1["modules"]["module_author"]["name"].string ?? "",
                            "SenderID": String(item.1["modules"]["module_author"]["mid"].int ?? 0),
                            "SendTimeStr": item.1["modules"]["module_author"]["pub_time"].string ?? "0000/00/00",
                            "TopTag": item.1["modules"]["module_tag"]["text"].string ?? "",
                            "SharedCount": String(item.1["modules"]["module_stat"]["forward"]["count"].int ?? -1),
                            "LikedCount": String(item.1["modules"]["module_stat"]["like"]["count"].int ?? -1),
                            "IsLiked": item.1["modules"]["module_stat"]["like"]["status"].bool ?? false,
                            "CommentCount": String(item.1["modules"]["module_stat"]["comment"]["count"].int ?? -1),
                            "DynamicID": item.1["id_str"].string ?? ""
                        ])
                    }
                    offsetCursor = respJson["data"]["offset"].string ?? ""
                    hasMore = respJson["data"]["has_more"].bool ?? !offsetCursor.isEmpty
                    isLoaded = true
                    if items.count == 0 {
                        hasMore = false
                    }
                }
            }
        }
    }
    @ViewBuilder
    func WatchFixedScroll(@ViewBuilder _ content: () -> some View) -> some View {
        ScrollView {
            LazyVStack {
                content()
            }
            #if !os(watchOS)
            .padding()
            #endif
        }
        #if os(watchOS)
        .scrollIndicators(.hidden)
        .padding(.top, 4)
        #endif
    }
}

#if os(watchOS)
/// Three line preview used by the card layout, the button expands the text in place.
struct WatchDynamicText: View {
    var text: String
    @Binding var isExpanded: Bool
    var collapseLength: Int = 38
    /// When provided, tapping the text body opens the dynamic detail page where the
    /// comments live; the fold button stays a sibling so both hit targets work alone.
    var dynamicDetails: [String: Any?]? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            textBody
            if showFoldButton {
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded.toggle()
                    }
                }, label: {
                    Text(isExpanded ? "收起" : "全文")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.accentColor)
                        .frame(maxWidth: .infinity, alignment: .leading)
                })
                .buttonStyle(.plain)
            }
        }
    }

    /// Only limit the lines when the fold button is offered; a short text that
    /// happens to wrap past three lines (e.g. one character per line) must stay
    /// fully visible instead of being cut without any way to expand it.
    private var showFoldButton: Bool { text.count > collapseLength }

    @ViewBuilder private var textBody: some View {
        let lineLimit: Int? = isExpanded || !showFoldButton ? nil : 4
        if let dynamicDetails {
            NavigationLink(destination: { DynamicDetailView(dynamicDetails: dynamicDetails) }, label: {
                HStack {
                    LinkDetectText(inputURL: Binding<String>(get: { text }, set: { _ in }))
                        .font(.system(size: 16, weight: .bold))
                        .lineLimit(lineLimit)
                    Spacer()
                }
            })
            .buttonStyle(.plain)
        } else {
            LinkDetectText(inputURL: Binding<String>(get: { text }, set: { _ in }))
                .font(.system(size: 16, weight: .bold))
                .lineLimit(lineLimit)
        }
    }
}

/// Fixed size thumbnail used by the dynamic grids on watchOS, the image keeps its layout slot
/// while it loads so a failed request does not collapse the whole row.
struct WatchDynamicThumb: View {
    var url: String
    @Binding var isPresented: Bool
    /// CDN resize spec matching the rendered size, e.g. square grids need a square crop.
    var imageSpec: String = "@60w_40h"
    var side: CGFloat = 50
    var height: CGFloat? = nil
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5)
                .fill(Color(hex: 0x3D3D3D))
            WebImage(url: URL(string: url + imageSpec), options: [.progressiveLoad])
                .resizable()
                .scaledToFill()
        }
        .frame(width: side, height: height ?? side * 0.8)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .onTapGesture {
            isPresented = true
        }
        .navigationDestination(isPresented: $isPresented) {
            ImageViewerView(url: url)
        }
    }
}

/// Single picture that keeps its aspect ratio within the comment-style 100pt
/// height cap; taller sources are letterboxed on the gray placeholder.
struct WatchDynamicLargePicture: View {
    var url: String
    @Binding var isPresented: Bool
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(hex: 0x3D3D3D))
            WebImage(url: boundedImageURL(url, width: 240), options: [.progressiveLoad, .scaleDownLargeImages])
                .resizable()
                .scaledToFill()
        }
        .frame(height: 100)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .contentShape(RoundedRectangle(cornerRadius: 10))
        .onTapGesture {
            isPresented = true
        }
        .navigationDestination(isPresented: $isPresented) {
            ImageViewerView(url: url)
        }
    }
}

/// Comment-style engagement footer: likes and comment count only, the share
/// count is dropped on watch.
struct WatchDynamicStats: View {
    var likes: String
    var comments: String
    var isLiked: Bool
    var body: some View {
        HStack(spacing: 10) {
            Label(likes, systemImage: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                .font(.system(size: 14))
                .foregroundColor(isLiked ? Color(hex: 0xF889BA) : .white)
                .lineLimit(1)
                .opacity(isLiked ? 1 : 0.6)
            Label(comments, systemImage: "bubble")
                .font(.system(size: 14))
                .foregroundColor(.white)
                .lineLimit(1)
                .opacity(0.6)
            Spacer()
        }
    }
}
#endif
