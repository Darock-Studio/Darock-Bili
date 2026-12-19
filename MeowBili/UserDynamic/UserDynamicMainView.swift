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

struct UserDynamicMainView: View {
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""
    @State private var dynamics = [[String: Any?]]()
    @State private var isSenderDetailsPresented = [Bool]()
    @State private var isLoaded = false
    @State private var nextLoadPage = 1
    @State private var isLoadingNew = false
    @State private var dynamicsGeneration = 0
    @State private var didFailLoading = false
    @State private var hasMore = true
    @State private var offsetCursor = ""
    @State private var loadedDynamicIDs = Set<String>()
    @State private var isDynamicSendPresented = false
    #if os(watchOS)
    @State private var isDynamicImagePresented = [[Bool]]()
    @State private var isTextExpanded = [Bool]()
    #endif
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
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    WebImage(url: URL(string: dynamics[i]["SenderPic"]! as! String + "@60w"))
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 35, height: 35)
                                        .clipShape(Circle())
                                    VStack {
                                        HStack {
                                            Text(dynamics[i]["SenderName"]! as! String)
                                                .font(.system(size: 14, weight: .bold))
                                                .lineLimit(1)
                                            Spacer()
                                        }
                                        HStack {
                                            Text(dynamics[i]["SendTimeStr"]! as! String + { () -> String in
                                                switch dynamics[i]["Type"]! as! BiliDynamicType {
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
                                    .navigationDestination(isPresented: $isSenderDetailsPresented[i], destination: { UserDetailView(uid: dynamics[i]["SenderID"]! as! String) })
                                    Spacer()
                                }
                                .onTapGesture {
                                    isSenderDetailsPresented[i] = true
                                }
                                if dynamics[i]["WithText"]! as! String != "" {
                                    #if os(watchOS)
                                    let text = dynamics[i]["WithText"]! as! String
                                    if isTextExpanded.count > i {
                                        WatchDynamicText(text: text, isExpanded: $isTextExpanded[i], dynamicDetails: dynamics[i])
                                    }
                                    #else
                                    NavigationLink(destination: { DynamicDetailView(dynamicDetails: dynamics[i]) }, label: {
                                        HStack {
                                            LinkDetectText(inputURL: Binding<String>(get: {
                                                dynamics[i]["WithText"]! as! String
                                            }, set: { _ in }))
                                            .font(.system(size: 16))
                                            .lineLimit(10)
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
                                        .wrapIf({ if #available(iOS 26.0, watchOS 26.0, *) { true } else { false } }()) { content in
                                            if #available(iOS 26.0, watchOS 26.0, *) {
                                                content
                                                    .buttonStyle(.glass)
                                            }
                                        }
                                        .buttonBorderShape(.roundedRectangle(radius: 14))
                                    }
                                } else if dynamics[i]["Type"]! as! BiliDynamicType == .forward {
                                    if let origData = dynamics[i]["Forward"] as? [String: Any?]? {
                                        if let orig = origData {
                                            NavigationLink(destination: { DynamicDetailView(dynamicDetails: orig) }, label: {
                                                VStack {
                                                    HStack {
                                                        WebImage(url: URL(string: dynamics[i]["SenderPic"]! as! String + "@60w"))
                                                            .resizable()
                                                            .scaledToFit()
                                                            .frame(width: 30, height: 30)
                                                            .clipShape(Circle())
                                                        VStack {
                                                            HStack {
                                                                Text(orig["SenderName"]! as! String)
                                                                    .font(.system(size: 14, weight: .bold))
                                                                    .lineLimit(1)
                                                                Spacer()
                                                            }
                                                            HStack {
                                                                Text(orig["SendTimeStr"]! as! String + { () -> String in
                                                                    switch orig["Type"]! as! BiliDynamicType {
                                                                    case .draw, .text:
                                                                        return ""
                                                                    case .video:
                                                                        return "投稿了视频"
                                                                    case .live:
                                                                        return "直播了"
                                                                    case .forward:
                                                                        return "转发动态"
                                                                    case .article:
                                                                        return "投稿了专栏"
                                                                    }
                                                                }())
                                                                .font(.system(size: 10))
                                                                .foregroundColor(.gray)
                                                                .lineLimit(1)
                                                                Spacer()
                                                            }
                                                        }
                                                        .navigationDestination(isPresented: $isSenderDetailsPresented[i]) {
                                                            UserDetailView(uid: orig["SenderID"]! as! String)
                                                        }
                                                        Spacer()
                                                    }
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
                                                            LazyVGrid(columns: [GridItem(.fixed(50)), GridItem(.fixed(50)), GridItem(.fixed(50))]) {
                                                                ForEach(0..<draws.count, id: \.self) { j in
                                                                    if isDynamicImagePresented[i].count > j {
                                                                        WatchDynamicThumb(url: draws[j]["Src"]!, isPresented: $isDynamicImagePresented[i][j])
                                                                    }
                                                                }
                                                            }
                                                            #endif
                                                        }
                                                    } else if orig["Type"]! as! BiliDynamicType == .video {
                                                        if let archive = orig["Archive"] as? [String: String] {
                                                            VideoCard(archive)
                                                                .disabled(true)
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
                                                            .wrapIf({ if #available(iOS 26.0, watchOS 26.0, *) { true } else { false } }()) { content in
                                                                if #available(iOS 26.0, watchOS 26.0, *) {
                                                                    content
                                                                        .buttonStyle(.glass)
                                                                }
                                                            }
                                                            .buttonBorderShape(.roundedRectangle(radius: 14))
                                                            .disabled(true)
                                                        }
                                                    }
                                                }
                                            })
                                            .wrapIf({ if #available(iOS 26.0, watchOS 26.0, *) { true } else { false } }()) { content in
                                                if #available(iOS 26.0, watchOS 26.0, *) {
                                                    content
                                                        .buttonStyle(.glass)
                                                }
                                            }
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
                        if hasMore {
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
                    } else {
                        if didFailLoading {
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
                }
                #if !os(watchOS)
                .padding()
                #endif
            }
            .navigationTitle("Moments")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                resetDynamicList()
                ContinueLoadDynamic(force: true)
            }
            .sheet(isPresented: $isDynamicSendPresented, content: { DynamicSendView() })
            .onAppear {
                if dynamics.isEmpty && !isLoadingNew {
                    ContinueLoadDynamic()
                }
            }
            #if os(watchOS)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: {
                        resetDynamicList()
                        ContinueLoadDynamic(force: true)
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
    
    func resetDynamicList() {
        dynamicsGeneration += 1
        offsetCursor = ""
        hasMore = true
        isLoaded = false
        nextLoadPage = 1
        didFailLoading = false
        dynamics.removeAll()
        isSenderDetailsPresented.removeAll()
        loadedDynamicIDs.removeAll()
        #if os(watchOS)
        isDynamicImagePresented.removeAll()
        isTextExpanded.removeAll()
        #endif
    }

    func ContinueLoadDynamic(retryCount: Int = 0, generation: Int? = nil, force: Bool = false) {
        // A refresh invalidates every request issued before it, so only the
        // newest request may mutate the list state, including delayed retries.
        let requestGeneration = generation ?? dynamicsGeneration
        guard requestGeneration == dynamicsGeneration else { return }
        if !force {
            guard !isLoadingNew else { return }
        }
        isLoadingNew = true
        didFailLoading = false
        let headers: HTTPHeaders = [
            "cookie": "SESSDATA=\(sessdata);",
            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
        ]
        var url = "https://api.bilibili.com/x/polymer/web-dynamic/v1/feed/all?type=all&page=\(nextLoadPage)"
        if !offsetCursor.isEmpty,
           let encodedOffset = offsetCursor.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            url += "&offset=\(encodedOffset)"
        }
        requestJSON(url, headers: headers) { respJson, isSuccess in
            DispatchQueue.main.async {
                guard requestGeneration == dynamicsGeneration else { return }
                let code = respJson["code"].int ?? -1
                // The feed is rate limited, retry a few times before giving up.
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
                for item in items {
                    let dynamicID = item.1["id_str"].string ?? ""
                    // Offset paging can overlap, skip the dynamics already on screen.
                    guard !dynamicID.isEmpty, !loadedDynamicIDs.contains(dynamicID) else { continue }
                    loadedDynamicIDs.insert(dynamicID)
                    isSenderDetailsPresented.append(false)
                    #if os(watchOS)
                    isDynamicImagePresented.append([])
                    isTextExpanded.append(false)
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
                        "SharedCount": String(item.1["modules"]["module_stat"]["forward"]["count"].int ?? -1),
                        "LikedCount": String(item.1["modules"]["module_stat"]["like"]["count"].int ?? -1),
                        "IsLiked": item.1["modules"]["module_stat"]["like"]["status"].bool ?? false,
                        "CommentCount": String(item.1["modules"]["module_stat"]["comment"]["count"].int ?? -1),
                        "DynamicID": item.1["id_str"].string ?? ""
                    ])
                }
                offsetCursor = respJson["data"]["offset"].string ?? ""
                let hasMoreJson = respJson["data"]["has_more"]
                hasMore = hasMoreJson.bool ?? hasMoreJson.int.map { $0 != 0 } ?? !offsetCursor.isEmpty
                nextLoadPage += 1
                isLoaded = true
                if items.count == 0 {
                    hasMore = false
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
