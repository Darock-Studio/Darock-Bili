//
//
//  VideoDetailView.swift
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

import UIKit
import AVKit
import SwiftUI
import EFQRCode
import DarockUI
import Alamofire
import SwiftyJSON
import MarqueeText
import AVFoundation
import DarockFoundation
import MobileCoreServices
import SDWebImageSwiftUI
#if os(watchOS)
import WatchKit
#endif

struct VideoDetailView: View {
    @State private var videoDetails: [String: String]
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""
    @AppStorage("VideoGetterSource") private var videoGetterSource = "official"
    @AppStorage("IsDanmakuEnabled") private var isDanmakuEnabled = true
    @AppStorage("IsUseExtHaptic") private var isUseExtHaptic = true
    #if os(watchOS)
    @AppStorage("RecordHistoryTime") private var recordHistoryTime = "into"
    @State private var isLoading = false
    #else
    @State private var isDecoded = false
    #endif
    @State private var isLiked = false
    @State private var isCoined = false
    @State private var isFavoured = false
    @State private var isCoinViewPresented = false
    @State private var videoPages = [[String: String]]()
    @State private var goodVideos = [[String: String]]()
    @State private var owner = [String: String]()
    @State private var staffMembers = [[String: String]]()
    @State private var stat = [String: String]()
    @State private var honors = [String]()
    @State private var tags = [String]()
    @State private var subTitles = [[String: String]]()
    @State private var ownerFansCount: Int64 = 0
    @State private var nowPlayingCount = "0"
    @State private var publishTime = ""
    @State private var videoDesc = ""
    @State private var backgroundPicOpacity = 0.0
    @State private var mainVerticalTabViewSelection = 1
    @State private var videoPartShouldShowDownloadTip = false
    @State private var isCoverImageViewPresented = false
    @State private var tagText = ""
    @State private var isFavoriteChoosePresented = false
    @State private var tagDisplayedNum = 0
    @State private var currentDetailSelection = 1
    @State private var playingPageIndex = 0
    @State private var playbackSourceGeneration = 0
    @State private var videoLink = ""
    @State private var videoBvid = ""
    @State private var videoCID: Int64 = 0
    @State private var isDescSelectPresented = false

    init(videoDetails: [String: String]) {
        _videoDetails = State(initialValue: videoDetails)
    }

    #if !os(watchOS)
    @State private var isMoreMenuPresented = false
    @State private var isDownloadPresented = false
    @State private var shouldPausePlayer = false
    @State private var danmakuSendCache = ""
    @State private var danmakuSendColor = Color(hex: 0xFFFFFF)
    @State private var currentPlayTime = 0.0
    @State private var danmakuSendFontSize = 25
    @State private var danmakuSendMode = 1
    @State private var willEnterGoodVideo = false
    @FocusState private var isEditingDanmaku: Bool
    #else
    @State private var isVideoPlayerPresented = false
    @State private var continueQr: CGImage?
    @State private var isFirstLoaded = false
    #endif
    var body: some View {
        Group {
            #if !os(watchOS)
            otherOSMainView
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: {
                            isMoreMenuPresented = true
                        }, label: {
                            Image(systemName: "ellipsis")
                        })
                    }
                }
                .sheet(isPresented: $isMoreMenuPresented) { videoContextActionMenuView }
                .userActivity("com.darock.DarockBili.video-play", element: videoDetails) { url, activity in // swiftlint:disable:this unused_closure_parameter
                    activity.addUserInfoEntries(from: videoDetails)
                }
            #else
            watchMainView
            #endif
        }
        .navigationTitle("Video")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.immediately)
        .onAppear {
            #if !os(watchOS)
            if isDecoded { return } // After user enter a new video then exit, this onAppear method will be re-call
            #else
            if isFirstLoaded { return }
            #endif
            
            let headers: HTTPHeaders = [
                "cookie": "SESSDATA=\(sessdata)",
                "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
            ]
            requestJSON("https://api.bilibili.com/x/web-interface/archive/has/like?bvid=\(videoDetails["BV"]!)", headers: headers) { respJson, isSuccess in
                if isSuccess {
                    if respJson["data"].int ?? 0 == 1 {
                        isLiked = true
                    }
                }
            }
            requestJSON("https://api.bilibili.com/x/web-interface/archive/coins?bvid=\(videoDetails["BV"]!)", headers: headers) { respJson, isSuccess in
                if isSuccess {
                    if respJson["data"]["multiply"].int ?? 0 != 0 {
                        isCoined = true
                    }
                }
            }
            requestJSON("https://api.bilibili.com/x/v2/fav/video/favoured?aid=\(videoDetails["BV"]!)", headers: headers) { respJson, isSuccess in
                if isSuccess {
                    if respJson["data"]["favoured"].bool ?? false == true {
                        isFavoured = true
                    }
                }
            }
            
            requestJSON("https://api.bilibili.com/x/web-interface/archive/related?bvid=\(videoDetails["BV"]!)", headers: headers) { respJson, isSuccess in
                if isSuccess {
                    let datas = respJson["data"]
                    for data in datas {
                        guard let bvid = data.1["bvid"].string, !bvid.isEmpty else { continue }
                        goodVideos.append(["Pic": data.1["pic"].string ?? "E", "Title": data.1["title"].string ?? "[加载失败]", "BV": bvid, "UP": data.1["owner"]["name"].string ?? "[加载失败]", "View": String(data.1["stat"]["view"].int ?? -1), "Danmaku": String(data.1["stat"]["danmaku"].int ?? -1)])
                    }
                }
            }
            requestJSON("https://api.bilibili.com/x/web-interface/view?bvid=\(videoDetails["BV"]!)", headers: headers) { respJson, isSuccess in
                if isSuccess {
                    #if DEBUG
                    debugPrint("----------Prints from VideoDetailView.onAppear.*.requsetJSON(*/view)----------")
                    #endif
                    #if DEBUG
                    debugPrint(respJson)
                    #endif
                    if !CheckBApiError(from: respJson) { return }
                    videoDetails.updateValue(respJson["data"]["title"].string ?? "[加载失败]", forKey: "Title")
                    videoDetails.updateValue(String(respJson["data"]["stat"]["view"].int ?? 0), forKey: "View")
                    videoDetails.updateValue(String(respJson["data"]["stat"]["danmaku"].int ?? 0), forKey: "Danmaku")
                    
                    owner = ["Name": respJson["data"]["owner"]["name"].string ?? "[加载失败]", "Face": respJson["data"]["owner"]["face"].string ?? "E", "ID": String(respJson["data"]["owner"]["mid"].int64 ?? -1)]
                    let ownerMID = respJson["data"]["owner"]["mid"].int64 ?? -1
                    staffMembers = respJson["data"]["staff"].arrayValue.compactMap { member in
                        guard let name = member["name"].string, !name.isEmpty else { return nil }
                        let memberMID = member["mid"].int64 ?? -1
                        // The owner already has the author card; only list co-creators here.
                        guard memberMID != ownerMID else { return nil }
                        return ["Name": name,
                                "Face": member["face"].string ?? "E",
                                "Title": member["title"].string ?? "",
                                "MID": String(memberMID)]
                    }
                    stat = ["Like": String(respJson["data"]["stat"]["like"].int ?? -1), "Coin": String(respJson["data"]["stat"]["coin"].int ?? -1), "Favorite": String(respJson["data"]["stat"]["favorite"].int ?? -1)]
                    videoDesc = respJson["data"]["desc"].string ?? "[加载失败]".replacingOccurrences(of: "\\n", with: "\n")

                    // Publish time calculation
                    let df = DateFormatter()
                    df.dateFormat = "yyyy-MM-dd HH:mm:ss"
                    let pubTimestamp = respJson["data"]["pubdate"].int ?? 1
                    publishTime = df.string(from: Date(timeIntervalSince1970: Double(pubTimestamp)))
                    
                    for _ in 1...4 {
                        honors.append("")
                    }
                    for honor in respJson["data"]["honor_reply"]["honor"] {
                        guard let typeInt = honor.1["type"].int, typeInt > 0 else { continue }
                        let typeIndex = typeInt - 1
                        if typeIndex >= 0 && typeIndex < honors.count {
                            honors[typeIndex] = honor.1["desc"].string ?? "[加载失败]"
                        }
                    }
                    for page in respJson["data"]["pages"] {
                        videoPages.append(["CID": String(page.1["cid"].int ?? 0), "Index": String(page.1["page"].int ?? 0), "Title": page.1["part"].string ?? "[加载失败]"])
                    }
                    if let mid = respJson["data"]["owner"]["mid"].int {
                        requestJSON("https://api.bilibili.com/x/relation/stat?vmid=\(mid)", headers: headers) { respJson, isSuccess in
                            if isSuccess {
                                ownerFansCount = respJson["data"]["follower"].int64 ?? -1
                            }
                        }
                    }
                    if let cid = respJson["data"]["pages"][0]["cid"].int {
                        requestJSON("https://api.bilibili.com/x/player/online/total?bvid=\(videoDetails["BV"]!)&cid=\(cid)", headers: headers) { respJson, isSuccess in
                            if isSuccess {
                                nowPlayingCount = respJson["data"]["total"].string ?? "[加载失败]"
                            }
                        }
                        requestJSON("https://api.bilibili.com/x/player/v2?bvid=\(videoDetails["BV"]!)&cid=\(cid)", headers: headers) { respJson, isSuccess in
                            if isSuccess {
                                #if DEBUG
                                debugPrint("----------Prints from VideoDetailView.onAppear.*.requsetJSON(*/player/v2)----------")
                                #endif
                                #if DEBUG
                                debugPrint(respJson)
                                #endif
                                if let subTitleUrl = respJson["data"]["subtitle"]["subtitles"][0]["subtitle_url"].string {
                                    requestJSON(subTitleUrl) { respJson, isSuccess in
                                        if isSuccess {
                                            let subTitles = respJson["body"]
                                            for subTitle in subTitles {
                                                if let from = subTitle.1["from"].double, let to = subTitle.1["to"].double, let content = subTitle.1["content"].string {
                                                    self.subTitles.append(["Start": String(from), "End": String(to), "Content": content])
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            requestJSON("https://api.bilibili.com/x/tag/archive/tags?bvid=\(videoDetails["BV"]!)", headers: headers) { respJson, isSuccess in
                if isSuccess {
                    #if DEBUG
                    debugPrint("----------Prints from VideoDetailView.onAppear.*.requsetJSON(*/tags)----------")
                    #endif
                    #if DEBUG
                    debugPrint(respJson)
                    #endif
                    for tag in respJson["data"] {
                        tags.append(tag.1["tag_name"].string ?? "[加载失败]")
                    }
                }
            }
            
            if let title = videoDetails["Title"], title.contains("<em class=\"keyword\">") {
                videoDetails["Title"] = title
                    .replacingOccurrences(of: "<em class=\"keyword\">", with: "")
                    .replacingOccurrences(of: "</em>", with: "")
            }
            
            #if !os(watchOS)
            decodeVideo()
            #else
            if recordHistoryTime == "into" {
                AF.request("https://api.bilibili.com/x/click-interface/web/heartbeat", method: .post, parameters: ["bvid": videoDetails["BV"]!, "mid": dedeUserID, "type": 3, "dt": 2, "play_type": 2, "csrf": biliJct], headers: headers).response { _ in }
            }
            
            isFirstLoaded = true
            #endif
        }
    }
    
    @ViewBuilder var watchMainView: some View {
        #if os(watchOS)
        TabView {
            ZStack {
                Group {
                    TabView(selection: $mainVerticalTabViewSelection) {
                        watchDetailFirstPage
                            .wrapIf({
                                #if targetEnvironment(simulator)
                                // The watchOS 26.0+ simulator reserves more space for the bottomBar
                                // than a real device does, shifting the whole page upward.
                                true
                                #else
                                if #unavailable(watchOS 26) { true } else { false }
                                #endif
                            }()) { content in
                                // The bottomBar of this view in watchOS older than 26.0 is placed at a place
                                // higher than expected, we have to add an offset manually.
                                content
                                    .offset(y: 16)
                            }
                            .toolbar {
                                ToolbarItem(placement: .topBarTrailing) {
                                    NavigationLink(destination: { videoContextActionMenuView }, label: {
                                        Image(systemName: "ellipsis")
                                    })
                                }
                                ToolbarItemGroup(placement: .bottomBar) {
                                    Button(action: {
                                        isLoading = true
                                        decodeVideo(isAudio: true)
                                    }, label: {
                                        Image(systemName: "waveform")
                                    })
                                    if videoPages.count <= 1 {
                                        Button(action: {
                                            isLoading = true
                                            #if DEBUG
                                            debugPrint(videoDetails["BV"]!)
                                            #endif
                                            decodeVideo()
                                        }, label: {
                                            Image(systemName: "play.fill")
                                        })
                                        
                                    } else {
                                        Button(action: {
                                            mainVerticalTabViewSelection = 3
                                        }, label: {
                                            Image(systemName: "rectangle.stack")
                                        })
                                    }
                                }
                            }
                            .tag(1)
                        watchDetailSecondPage
                            .tag(2)
                        if videoPages.count > 1 {
                            DetailViewVideoPartPageBase(videoDetails: $videoDetails, videoPages: $videoPages, isLoading: $isLoading, videoPartShouldShowDownloadTip: $videoPartShouldShowDownloadTip)
                                .tag(3)
                        }
                    }
                    .tabViewStyle(.verticalPage)
                }
                .blur(radius: isLoading ? 14 : 0)
                if isLoading {
                    Text("Video.analyzing")
                        .font(.title2)
                        .bold()
                }
            }
            .sheet(isPresented: $isVideoPlayerPresented, content: {
                VideoPlayerView(videoDetails: $videoDetails, videoLink: $videoLink, videoBvid: $videoBvid, videoCID: $videoCID)
                    .toolbar(.hidden)
            })
            .containerBackground(for: .navigation) {
                if !isInLowBatteryMode {
                    ZStack {
                        WebImage(url: boundedImageURL(videoDetails["Pic"] ?? "", width: 240))
                            .onSuccess { _, _, _ in
                                backgroundPicOpacity = 1.0
                            }
                            .resizable()
                            .blur(radius: 20)
                            .opacity(backgroundPicOpacity)
                            .animation(.easeOut(duration: 1.2), value: backgroundPicOpacity)
                        Color.black
                            .opacity(0.4)
                    }
                }
            }
            .tag(1)
            CommentsView(oid: String(videoDetails["BV"]!.dropFirst().dropFirst()))
                .containerBackground(for: .navigation) {
                    ZStack {
                        WebImage(url: boundedImageURL(videoDetails["Pic"] ?? "", width: 240))
                            .resizable()
                            .blur(radius: 20)
                        Color.black
                            .opacity(0.4)
                    }
                }
                .tag(2)
            if goodVideos.count != 0 {
                List {
                    ForEach(0...goodVideos.count - 1, id: \.self) { i in
                        VideoCard(goodVideos[i])
                    }
                }
                .tag(3)
            }
        }
        .accentColor(.white)
        .animation(.smooth, value: isLoading)
        #endif
    }
    @ViewBuilder var otherOSMainView: some View {
        #if !os(watchOS)
        VStack {
            if isDecoded {
                VideoPlayerView(videoDetails: $videoDetails, isDanmakuEnabled: $isDanmakuEnabled, videoLink: $videoLink, videoBvid: $videoBvid, videoCID: $videoCID, shouldPause: $shouldPausePlayer, currentPlayTime: $currentPlayTime, willEnterGoodVideo: $willEnterGoodVideo)
                    .frame(height: 240)
            } else {
                Rectangle()
                    .frame(height: 240)
                    .redacted(reason: .placeholder)
                    .accessibilityIdentifier("VideoNotLoadPlaceholder")
            }
            HStack {
                Spacer()
                TextField("发送弹幕", text: $danmakuSendCache) {
                    let headers: HTTPHeaders = [
                        "cookie": "SESSDATA=\(sessdata)",
                        "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                    ]
                    AF.request("https://api.bilibili.com/x/v2/dm/post", method: .post, parameters: ["type": 1, "oid": videoCID, "msg": danmakuSendCache, "bvid": videoDetails["BV"]!, "progress": Int(currentPlayTime * 1000), "color": { () -> Int in
                        var red: CGFloat = 0
                        var green: CGFloat = 0
                        var blue: CGFloat = 0
                        var alpha: CGFloat = 0
                        UIColor(danmakuSendColor).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
                        return (Int(red * 255) << 16) + (Int(green * 255) << 8) + Int(blue * 255)
                    }(), "fontsize": danmakuSendFontSize, "pool": 0, "mode": danmakuSendMode, "rnd": Date.now.timeStamp * 1000000, "csrf": biliJct], headers: headers).response { response in // swiftlint:disable:this collection_alignment
                        #if DEBUG
                        debugPrint(response)
                        #endif
                        danmakuSendCache = ""
                    }
                }
                .textFieldStyle(.roundedBorder)
                .submitLabel(.send)
                .focused($isEditingDanmaku)
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        ColorPicker("颜色", selection: $danmakuSendColor)
                        Picker("字号", selection: $danmakuSendFontSize) {
                            Text("极小").tag(12)
                            Text("超小").tag(16)
                            Text("小").tag(18)
                            Text("标准").tag(25)
                            Text("大").tag(36)
                            Text("超大").tag(45)
                            Text("极大").tag(64)
                        }
                        Picker("模式", selection: $danmakuSendMode) {
                            Text("普通").tag(1)
                            Text("顶部").tag(5)
                            Text("底部").tag(4)
                        }
                    }
                }
                .frame(width: isEditingDanmaku ? nil : 90)
                .animation(.easeOut(duration: 0.2), value: isEditingDanmaku)
                Button(action: {
                    isDanmakuEnabled.toggle()
                }, label: {
                    Text(isDanmakuEnabled ? "" : "")
                        .font(.custom("bilibili", size: 28))
                        .foregroundColor(isDanmakuEnabled ? .accentColor : .gray)
                })
            }
            .padding(.horizontal)
            VStack {
                Picker("", selection: $currentDetailSelection) {
                    Text("详情").tag(1)
                    Text("评论").tag(2)
                    if goodVideos.count != 0 {
                        Text("推荐").tag(3)
                    }
                }
                .accessibilityIdentifier("DetailSelectionPicker")
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .onChange(of: currentDetailSelection) {
                    if isUseExtHaptic {
                        playHaptic(sharpness: 0.05, intensity: 0.5)
                    }
                }
                if currentDetailSelection == 1 {
                    ScrollView {
                        VStack {
                            HStack {
                                if honors.count >= 4 {
                                    if honors[3] != "" {
                                        HStack {
                                            Image(systemName: "flame.fill")
                                            Text("Video.trending")
                                        }
                                        .font(.system(size: 11))
                                        .foregroundColor(.red)
                                        .padding(5)
                                        .background {
                                            Capsule()
                                                .fill(.white)
                                                .opacity(0.3)
                                        }
                                    }
                                }
                                MarqueeText(text: videoDetails["Title"]!, font: .systemFont(ofSize: 18, weight: .bold), leftFade: 5, rightFade: 5, startDelay: 1.5)
                                    .padding(.horizontal, 10)
                            }
                            Spacer()
                                .frame(height: 20)
                            if owner["ID"] != nil {
                                NavigationLink(destination: { UserDetailView(uid: owner["ID"]!) }, label: {
                                    HStack {
                                        WebImage(url: boundedImageURL(owner["Face"] ?? "", width: 80, height: 80), options: [.progressiveLoad, .scaleDownLargeImages])
                                            .resizable()
                                            .placeholder {
                                                Circle()
                                                    .frame(width: 40, height: 40)
                                                    .redacted(reason: .placeholder)
                                            }
                                            .clipShape(Circle())
                                            .frame(width: 40, height: 40)
                                        VStack {
                                            HStack {
                                                Text(owner["Name"]!)
                                                    .font(.system(size: 16, weight: .bold))
                                                    .lineLimit(1)
                                                    .minimumScaleFactor(0.1)
                                                    .foregroundColor(colorScheme == .dark ? .white : .black)
                                                Spacer()
                                            }
                                            HStack {
                                                Text("\(String(ownerFansCount).shorter()) 粉丝")
                                                    .font(.system(size: 11))
                                                    .lineLimit(1)
                                                    .foregroundColor(.gray)
                                                Spacer()
                                            }
                                        }
                                        Spacer()
                                    }
                                    .padding(5)
                                    .background(Color.gray.opacity(0.35))
                                    .cornerRadius(12)
                                })
                                .accessibilityIdentifier("OwnerDetailButton")
                                .onDrag {
                                    playHaptic(sharpness: 0.05, intensity: 0.5)
                                    let itemData = try? NSKeyedArchiver.archivedData(withRootObject: owner, requiringSecureCoding: false)
                                    let provider = NSItemProvider(item: itemData as NSSecureCoding?, typeIdentifier: UTType.data.identifier)
                                    return provider
                                }
                            }
                            if !staffMembers.isEmpty {
                                staffRow
                            }
                            VStack {
                                HStack {
                                    Button(action: {
                                        let headers: HTTPHeaders = [
                                            "cookie": "SESSDATA=\(sessdata); buvid3=\(globalBuvid3)",
                                            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                                        ]
                                        AF.request("https://api.bilibili.com/x/web-interface/archive/like", method: .post, parameters: ["bvid": videoDetails["BV"]!, "like": isLiked ? 2 : 1, "eab_x": 2, "ramval": 0, "source": "web_normal", "ga": 1, "csrf": biliJct], headers: headers).response { response in
                                            #if DEBUG
                                            debugPrint(response)
                                            #endif
                                            if isLiked {
                                                tipWithText(String(localized: "Video.action.canceled"), symbol: "checkmark.circle.fill")
                                            } else {
                                                tipWithText(String(localized: "Video.action.liked"), symbol: "checkmark.circle.fill")
                                            }
                                            isLiked.toggle()
                                        }
                                    }, label: {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 12)
                                                .foregroundStyle(isLiked ? Color(hex: 0xfa678e) : Color.gray.opacity(0.35))
                                            VStack {
                                                Text(isLiked ? "" : "")
                                                    .font(.custom("bilibili", size: 20))
                                                    .foregroundColor(isLiked ? .white : (colorScheme == .dark ? .white : .black))
                                                Text(stat["Like"]?.shorter() ?? "")
                                                    .font(.system(size: 11))
                                                    .foregroundColor(isLiked ? .white : (colorScheme == .dark ? .white : .black))
                                                    .opacity(isLiked ? 1 : 0.6)
                                                    .minimumScaleFactor(0.1)
                                                    .scaledToFit()
                                            }
                                            .padding(.vertical, 5)
                                        }
                                    })
                                    .onDrag {
                                        playHaptic(sharpness: 0.05, intensity: 0.5)
                                        let itemData = try? NSKeyedArchiver.archivedData(withRootObject: ["VideoAction": "Like"], requiringSecureCoding: false)
                                        let provider = NSItemProvider(item: itemData as NSSecureCoding?, typeIdentifier: UTType.data.identifier)
                                        return provider
                                    }
                                    Button(action: {
                                        if !isCoined {
                                            isCoinViewPresented = true
                                        } else {
                                            tipWithText("不能取消投币", symbol: "checkmark.circle.fill")
                                        }
                                    }, label: {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 12)
                                                .foregroundStyle(isCoined ? Color(hex: 0xfa678e) : Color.gray.opacity(0.35))
                                            VStack {
                                                Text(isCoined ? "" : "")
                                                    .font(.custom("bilibili", size: 20))
                                                    .foregroundColor(isCoined ? .white : (colorScheme == .dark ? .white : .black))
                                                Text(stat["Coin"]?.shorter() ?? "")
                                                    .font(.system(size: 11))
                                                    .foregroundColor(isCoined ? .white : (colorScheme == .dark ? .white : .black))
                                                    .opacity(isCoined ? 1 : 0.6)
                                                    .minimumScaleFactor(0.1)
                                                    .scaledToFit()
                                            }
                                            .padding(.vertical, 5)
                                        }
                                    })
                                    .sheet(isPresented: $isCoinViewPresented, content: {
                                        VideoThrowCoinView(bvid: videoDetails["BV"]!, isCoined: $isCoined)
                                            .presentationDetents([.medium])
                                    })
                                    .onDrag {
                                        playHaptic(sharpness: 0.05, intensity: 0.5)
                                        let itemData = try? NSKeyedArchiver.archivedData(withRootObject: ["VideoAction": "Coin"], requiringSecureCoding: false)
                                        let provider = NSItemProvider(item: itemData as NSSecureCoding?, typeIdentifier: UTType.data.identifier)
                                        return provider
                                    }
                                    Button(action: {
                                        isFavoriteChoosePresented = true
                                    }, label: {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 12)
                                                .foregroundStyle(isFavoured ? Color(hex: 0xfa678e) : Color.gray.opacity(0.35))
                                            VStack {
                                                Text(isFavoured ? "" : "")
                                                    .font(.custom("bilibili", size: 20))
                                                    .foregroundColor(isFavoured ? .white : (colorScheme == .dark ? .white : .black))
                                                Text(stat["Favorite"]?.shorter() ?? "")
                                                    .font(.system(size: 11))
                                                    .foregroundColor(isFavoured ? .white : (colorScheme == .dark ? .white : .black))
                                                    .opacity(isFavoured ? 1 : 0.6)
                                                    .minimumScaleFactor(0.1)
                                                    .scaledToFit()
                                            }
                                            .padding(.vertical, 5)
                                        }
                                    })
                                    .onDrag {
                                        playHaptic(sharpness: 0.05, intensity: 0.5)
                                        let itemData = try? NSKeyedArchiver.archivedData(withRootObject: ["VideoAction": "Favorite"], requiringSecureCoding: false)
                                        let provider = NSItemProvider(item: itemData as NSSecureCoding?, typeIdentifier: UTType.data.identifier)
                                        return provider
                                    }
                                }
                                .buttonBorderShape(.roundedRectangle(radius: 18))
                                .sheet(isPresented: $isFavoriteChoosePresented, content: { VideoFavoriteAddView(videoDetails: $videoDetails, isFavoured: $isFavoured) })
                                if videoPages.count > 1 {
                                    ScrollView(.horizontal) {
                                        HStack {
                                            ForEach(0..<videoPages.count, id: \.self) { i in
                                                Button(action: {
                                                    playbackSourceGeneration += 1
                                                    let generation = playbackSourceGeneration
                                                    if videoGetterSource == "official" {
                                                        let headers: HTTPHeaders = [
                                                            "cookie": "SESSDATA=\(sessdata)",
                                                            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                                                        ]
                                                        guard let cidString = videoPages[i]["CID"], let cidValue = Int64(cidString) else { return }
                                                        requestJSON("https://api.bilibili.com/x/player/playurl?bvid=\(videoDetails["BV"]!)&cid=\(cidString)&qn=\(sessdata == "" ? 64 : 80)", headers: headers) { respJson, isSuccess in
                                                            guard playbackSourceGeneration == generation else { return }
                                                            guard isSuccess, CheckBApiError(from: respJson),
                                                                  let playURL = respJson["data"]["durl"][0]["url"].string,
                                                                  applyPlaybackSource(playURL, cid: cidValue, pageIndex: i) else {
                                                                tipWithText("获取播放地址失败，请重试", symbol: "xmark.circle.fill")
                                                                return
                                                            }
                                                        }
                                                    } else if videoGetterSource == "injahow" {
                                                        requestString("https://api.injahow.cn/bparse/?bv=\(videoDetails["BV"]!.dropFirst().dropFirst())&p=\(i + 1)&type=video&q=32&format=mp4&otype=url") { respStr, isSuccess in
                                                            guard playbackSourceGeneration == generation else { return }
                                                            guard isSuccess, applyPlaybackSource(respStr, pageIndex: i) else {
                                                                tipWithText("获取播放地址失败，请重试", symbol: "xmark.circle.fill")
                                                                return
                                                            }
                                                        }
                                                    }
                                                }, label: {
                                                    HStack {
                                                        VStack {
                                                            Text(String(i + 1))
                                                                .foregroundColor(playingPageIndex == i ? .accentColor : (colorScheme == .dark ? .white : .black))
                                                            Spacer()
                                                        }
                                                        Text(videoPages[i]["Title"]!)
                                                            .lineLimit(2)
                                                            .foregroundColor(playingPageIndex == i ? .accentColor : (colorScheme == .dark ? .white : .black))
                                                    }
                                                    .font(.system(size: 14))
                                                })
                                                .buttonStyle(.bordered)
                                                .frame(height: 60)
                                                .frame(maxWidth: 160)
                                            }
                                        }
                                    }
                                    .scrollIndicators(.never)
                                }
                                Group {
                                    VStack {
                                        // !!!: 不要为了本地化将此处字符串内插值进行类型转换
                                        HStack {
                                            Image(systemName: "text.word.spacing")
                                            Text("\(videoDetails["Danmaku"]!.shorter()) 弹幕")
                                            Spacer()
                                        }
                                        HStack {
                                            Image(systemName: "person.2")
                                            Text("\(nowPlayingCount) 人在看")
                                            Spacer()
                                        }
                                        HStack {
                                            Image(systemName: "play.circle")
                                            Text("\(videoDetails["View"]!.shorter()) 播放")
                                                .offset(x: 1)
                                            Spacer()
                                        }
                                        HStack {
                                            Image(systemName: "clock")
                                            Text("发布于 \(publishTime)")
                                            Spacer()
                                        }
                                        HStack {
                                            Image(systemName: "movieclapper")
                                            Text(videoDetails["BV"]!)
                                            Spacer()
                                        }
                                    }
                                    .font(.system(size: 11))
                                    .opacity(0.6)
                                    Spacer()
                                        .frame(height: 5)
                                    CopyableView(videoDesc) {
                                        HStack {
                                            Image(systemName: "info.circle")
                                            Text(videoDesc)
                                            Spacer()
                                        }
                                        .font(.system(size: 12))
                                        .opacity(0.65)
                                    }
                                    HStack {
                                        VStack {
                                            Image(systemName: "tag")
                                            Spacer()
                                        }
                                        Text(tagText)
                                        Spacer()
                                    }
                                    .font(.system(size: 12))
                                    .opacity(0.65)
                                    .onAppear {
                                        tagDisplayedNum = 0
                                        tagText = ""
                                        for text in tags {
                                            tagDisplayedNum += 1
                                            if tagDisplayedNum == tags.count {
                                                tagText += text
                                            } else {
                                                tagText += text + " / "
                                            }
                                        }
                                    }
                                }
                                .padding(.vertical, 3)
                                .padding(.horizontal, 10)
                            }
                        }
                        .padding()
                    }
                } else if currentDetailSelection == 2 {
                    CommentsView(oid: String(videoDetails["BV"]!.dropFirst().dropFirst()))
                } else if currentDetailSelection == 3 {
                    if goodVideos.count != 0 {
                        List {
                            ForEach(0...goodVideos.count - 1, id: \.self) { i in
                                VideoCard(goodVideos[i]) {
                                    willEnterGoodVideo = true
                                }
                            }
                        }
                    }
                }
            }
        }
        #endif
    }
    @ViewBuilder var videoContextActionMenuView: some View {
        #if os(watchOS)
        List {
            if videoPages.count <= 1 {
                NavigationLink(destination: { VideoDownloadView(bvid: videoDetails["BV"]!, videoDetails: videoDetails) }, label: {
                    Label("Video.download", systemImage: "arrow.down.doc")
                })
            } else {
                Button(action: {
                    videoPartShouldShowDownloadTip = true
                    mainVerticalTabViewSelection = 3
                }, label: {
                    Label("Video.download", systemImage: "arrow.down.doc")
                })
            }
            Button(action: {
                let headers: HTTPHeaders = [
                    "cookie": "SESSDATA=\(sessdata)",
                    "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                ]
                AF.request("https://api.bilibili.com/x/v2/history/toview/add", method: .post, parameters: ["bvid": videoDetails["BV"]!, "csrf": biliJct], headers: headers).response { response in
                    do {
                        let json = try JSON(data: response.data ?? Data())
                        if let code = json["code"].int {
                            if code == 0 {
                                tipWithText(String(localized: "Video.added"), symbol: "checkmark.circle.fill")
                            } else {
                                tipWithText(json["message"].string ?? String(localized: "Video.unkonwn-error"), symbol: "xmark.circle.fill")
                            }
                        } else {
                            tipWithText(String(localized: "Video.unkonwn-error"), symbol: "xmark.circle.fill")
                        }
                    } catch {
                        tipWithText(String(localized: "Video.unkonwn-error"), symbol: "xmark.circle.fill")
                    }
                }
            }, label: {
                Label("Video.watch-later", systemImage: "memories.badge.plus")
            })
            ShareLink(item: URL(string: "https://bilibili.com/video/\(videoDetails["BV"]!)")!) {
                Label("分享", systemImage: "square.and.arrow.up")
            }
            NavigationLink(destination: {
                VStack {
                    if let qrImg = continueQr {
                        Image(uiImage: UIImage(cgImage: qrImg))
                            .resizable()
                            .frame(width: 130, height: 130)
                        Text("使用“相机”App")
                            .bold()
                    }
                }
                .onAppear {
                    var tmpStr = ""
                    for (key, value) in videoDetails {
                        tmpStr += "\(key)=\(value)&"
                    }
                    tmpStr.removeLast()
                    continueQr = EFQRCode.generate(for: "drkbili://withvideodetail/\(tmpStr)")
                }
            }, label: {
                Label("在iPhone上继续", systemImage: "iphone.and.arrow.forward")
            })
        }
        #else
        NavigationStack {
            List {
                Section {
                    Button(action: {
                        isDownloadPresented = true
                    }, label: {
                        Label("Video.download", systemImage: "arrow.down.doc")
                    })
                    .sheet(isPresented: $isDownloadPresented, content: { VideoDownloadView(bvid: videoDetails["BV"]!, videoDetails: videoDetails) })
                }
                Section {
                    Button(action: {
                        let headers: HTTPHeaders = [
                            "cookie": "SESSDATA=\(sessdata)",
                            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                        ]
                        AF.request("https://api.bilibili.com/x/v2/history/toview/add", method: .post, parameters: ["bvid": videoDetails["BV"]!, "csrf": biliJct], headers: headers).response { response in
                            do {
                                let json = try JSON(data: response.data ?? Data())
                                if let code = json["code"].int {
                                    if code == 0 {
                                        tipWithText(String(localized: "Video.added"), symbol: "checkmark.circle.fill")
                                    } else {
                                        tipWithText(json["message"].string ?? String(localized: "Video.unkonwn-error"), symbol: "xmark.circle.fill")
                                    }
                                } else {
                                    tipWithText(String(localized: "Video.unkonwn-error"), symbol: "xmark.circle.fill")
                                }
                            } catch {
                                tipWithText(String(localized: "Video.unkonwn-error"), symbol: "xmark.circle.fill")
                            }
                            isMoreMenuPresented = false
                        }
                    }, label: {
                        Label("Video.watch-later", systemImage: "memories.badge.plus")
                    })
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {
                        isMoreMenuPresented = false
                    }, label: {
                        Text("完成")
                    })
                }
            }
        }
        .presentationDetents([.medium, .large])
        #endif
    }
    @ViewBuilder var staffRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "person.2")
                Text("共创者")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(0..<staffMembers.count, id: \.self) { i in
                        NavigationLink(destination: { UserDetailView(uid: staffMembers[i]["MID"] ?? "") }, label: {
                            HStack(spacing: 6) {
                                WebImage(url: boundedImageURL(staffMembers[i]["Face"] ?? "", width: 72, height: 72), options: [.progressiveLoad, .scaleDownLargeImages])
                                    .resizable()
                                    .placeholder {
                                        Circle()
                                            .frame(width: 28, height: 28)
                                            .redacted(reason: .placeholder)
                                    }
                                    .clipShape(Circle())
                                    .frame(width: 28, height: 28)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(staffMembers[i]["Name"] ?? "")
                                        .font(.system(size: 12, weight: .medium))
                                        .lineLimit(1)
                                    Text(staffMembers[i]["Title"] ?? "")
                                        .font(.system(size: 10))
                                        .opacity(0.6)
                                        .lineLimit(1)
                                }
                            }
                            .padding(6)
                            .background(Color.gray.opacity(0.2))
                            .cornerRadius(10)
                        })
                    }
                }
            }
        }
        .padding(.horizontal, 10)
    }
    
    #if os(watchOS)
    @ViewBuilder var watchDetailFirstPage: some View {
        VStack {
            Spacer()
            WebImage(url: boundedImageURL(videoDetails["Pic"] ?? "", width: 240), options: [.progressiveLoad, .scaleDownLargeImages])
                .placeholder {
                    RoundedRectangle(cornerRadius: 14)
                        .frame(width: 120, height: 80)
                        .foregroundColor(Color(hex: 0x3D3D3D))
                        .redacted(reason: .placeholder)
                }
                .resizable()
                .cornerRadius(10)
                .scaledToFit()
                .frame(width: 120, height: 80)
                .shadow(color: .black.opacity(0.5), radius: 5, x: 1, y: 2)
                .offset(y: 8)
                .sheet(isPresented: $isCoverImageViewPresented, content: { ImageViewerView(url: videoDetails["Pic"]!) })
                .onTapGesture {
                    isCoverImageViewPresented = true
                }
            Spacer()
                .frame(height: 20)
            MarqueeText(text: videoDetails["Title"]!, font: .systemFont(ofSize: 12, weight: .bold), leftFade: 15, rightFade: 15, startDelay: 1.5, alignment: .center)
                .padding(.horizontal, 10)
            Text(videoDetails["UP"]!)
                .lineLimit(1)
                .font(.system(size: 12))
                .padding(.horizontal, 40)
                .padding(.vertical, 0)
                .opacity(0.65)
        }
    }
    @ViewBuilder var watchDetailSecondPage: some View {
        ScrollView {
            VStack {
                if owner["ID"] != nil {
                    NavigationLink(destination: { UserDetailView(uid: owner["ID"]!) }, label: {
                        HStack {
                            WebImage(url: boundedImageURL(owner["Face"] ?? "", width: 100, height: 100), options: [.progressiveLoad, .scaleDownLargeImages])
                                .resizable()
                                .placeholder {
                                    Circle()
                                        .redacted(reason: .placeholder)
                                }
                                .frame(width: 40, height: 40)
                                .clipShape(Circle())
                            VStack {
                                HStack {
                                    Text(owner["Name"]!)
                                        .font(.system(size: 16, weight: .bold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.1)
                                    Spacer()
                                }
                                HStack {
                                    Text("\(String(ownerFansCount).shorter())粉丝")
                                        .font(.system(size: 11))
                                        .lineLimit(1)
                                        .opacity(0.6)
                                    Spacer()
                                }
                            }
                            Spacer()
                        }
                    })
                    .wrapIf({ if #available(watchOS 26.0, *) { true } else { false } }()) { content in
                        if #available(watchOS 26.0, *) {
                            content
                                .buttonStyle(.glass)
                        }
                    }
                    .buttonBorderShape(.roundedRectangle(radius: 18))
                    .accessibilityIdentifier("AuthorDetailButton")
                }
                if !staffMembers.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 4) {
                            Image(systemName: "person.2")
                            Text("共创者")
                                .font(.system(size: 12, weight: .semibold))
                            Spacer()
                        }
                        ForEach(0..<staffMembers.count, id: \.self) { i in
                            NavigationLink(destination: { UserDetailView(uid: staffMembers[i]["MID"] ?? "") }, label: {
                                HStack(spacing: 8) {
                                    WebImage(url: boundedImageURL(staffMembers[i]["Face"] ?? "", width: 72, height: 72), options: [.progressiveLoad, .scaleDownLargeImages])
                                        .resizable()
                                        .placeholder {
                                            Circle()
                                                .frame(width: 28, height: 28)
                                                .redacted(reason: .placeholder)
                                        }
                                        .clipShape(Circle())
                                        .frame(width: 28, height: 28)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(staffMembers[i]["Name"] ?? "")
                                            .font(.system(size: 13, weight: .medium))
                                            .lineLimit(1)
                                        if let title = staffMembers[i]["Title"], !title.isEmpty {
                                            Text(title)
                                                .font(.system(size: 10))
                                                .opacity(0.6)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(6)
                                .background(Color.gray.opacity(0.2))
                                .cornerRadius(10)
                            })
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 10)
                }
                LazyVStack {
                    HStack {
                        Button(action: {
                            let headers: HTTPHeaders = [
                                "cookie": "SESSDATA=\(sessdata); buvid3=\(globalBuvid3)",
                                "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                            ]
                            AF.request("https://api.bilibili.com/x/web-interface/archive/like", method: .post, parameters: ["bvid": videoDetails["BV"]!, "like": isLiked ? 2 : 1, "eab_x": 2, "ramval": 0, "source": "web_normal", "ga": 1, "csrf": biliJct], headers: headers).response { response in
                                #if DEBUG
                                debugPrint(response)
                                #endif
                                if isLiked {
                                    tipWithText(String(localized: "Video.action.canceled"), symbol: "checkmark.circle.fill")
                                } else {
                                    tipWithText(String(localized: "Video.action.liked"), symbol: "checkmark.circle.fill")
                                }
                                isLiked.toggle()
                            }
                        }, label: {
                            VStack {
                                Image(systemName: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                                    .foregroundColor(isLiked ? Color(hex: 0xfa678e)  : .white)
                                Text(stat["Like"]?.shorter() ?? "")
                                    .font(.system(size: 11))
                                    .foregroundColor(isLiked ? Color(hex: 0xfa678e)  : .white)
                                    .opacity(isLiked ? 1 : 0.6)
                                    .minimumScaleFactor(0.1)
                                    .scaledToFit()
                            }
                        })
                        .buttonBorderShape(.roundedRectangle(radius: 18))
                        Button(action: {
                            if !isCoined {
                                isCoinViewPresented = true
                            }
                        }, label: {
                            VStack {
                                Image(systemName: isCoined ? "b.circle.fill" : "b.circle")
                                    .foregroundColor(isCoined ? Color(hex: 0xfa678e)  : .white)
                                    .bold()
                                Text(stat["Coin"]?.shorter() ?? "")
                                    .font(.system(size: 11))
                                    .foregroundColor(isCoined ? Color(hex: 0xfa678e)  : .white)
                                    .opacity(isCoined ? 1 : 0.6)
                                    .minimumScaleFactor(0.1)
                                    .scaledToFit()
                            }
                        })
                        .buttonBorderShape(.roundedRectangle(radius: 18))
                        .sheet(isPresented: $isCoinViewPresented, content: { VideoThrowCoinView(bvid: videoDetails["BV"]!, isCoined: $isCoined) })
                        Button(action: {
                            isFavoriteChoosePresented = true
                        }, label: {
                            VStack {
                                Image(systemName: isFavoured ? "star.fill" : "star")
                                    .foregroundColor(isFavoured ? Color(hex: 0xf9678f) : .white)
                                Text(stat["Favorite"]?.shorter() ?? "")
                                    .font(.system(size: 11))
                                    .foregroundColor(isFavoured ? Color(hex: 0xfa678e)  : .white)
                                    .opacity(isFavoured ? 1 : 0.6)
                                    .minimumScaleFactor(0.1)
                                    .scaledToFit()
                            }
                        })
                    }
                    .wrapIf({ if #available(watchOS 26.0, *) { true } else { false } }()) { content in
                        if #available(watchOS 26.0, *) {
                            content
                                .buttonStyle(.glass)
                        }
                    }
                    .buttonBorderShape(.roundedRectangle(radius: 18))
                    .sheet(isPresented: $isFavoriteChoosePresented, content: { VideoFavoriteAddView(videoDetails: $videoDetails, isFavoured: $isFavoured) })
                    Spacer()
                        .frame(height: 10)
                    VStack {
                        HStack {
                            Image(systemName: "text.word.spacing")
                            Text("\(videoDetails["Danmaku"]!.shorter()) 弹幕")
                            Spacer()
                        }
                        HStack {
                            Image(systemName: "person.2")
                            Text("\(nowPlayingCount) 人在看")
                                .offset(x: -1)
                            Spacer()
                        }
                        .offset(x: -2)
                        HStack {
                            Image(systemName: "play.circle")
                            Text("\(videoDetails["View"]!.shorter()) 播放")
                                .offset(x: 1)
                            Spacer()
                        }
                        HStack {
                            Image(systemName: "clock")
                            Text("发布于 \(publishTime)")
                            Spacer()
                        }
                        HStack {
                            Image(systemName: "movieclapper")
                            Text(videoDetails["BV"]!)
                            Spacer()
                        }
                        .offset(x: -1)
                    }
                    .font(.system(size: 11))
                    .opacity(0.6)
                    .padding(.horizontal, 10)
                    Spacer()
                        .frame(height: 5)
                    HStack {
                        VStack {
                            Image(systemName: "info.circle")
                            Spacer()
                        }
                        Text(videoDesc)
                        Spacer()
                    }
                    .font(.system(size: 12))
                    .opacity(0.65)
                    .padding(.horizontal, 8)
                    HStack {
                        VStack {
                            Image(systemName: "tag")
                            Spacer()
                        }
                        Text(tagText)
                        Spacer()
                    }
                    .font(.system(size: 12))
                    .opacity(0.65)
                    .padding(.horizontal, 8)
                    .onAppear {
                        tagDisplayedNum = 0
                        tagText = ""
                        for text in tags {
                            tagDisplayedNum += 1
                            if tagDisplayedNum == tags.count {
                                tagText += text
                            } else {
                                tagText += text + " / "
                            }
                        }
                    }
                }
            }
        }
    }
    #endif
    
    /// Applies a verified playback source atomically.
    /// The link, CID and selected part are updated together only when the URL is
    /// usable, so a failed playurl response can never leave the player pointing at
    /// another part while the old stream is still playing.
    @discardableResult
    func applyPlaybackSource(_ rawLink: String, cid: Int64? = nil, pageIndex: Int? = nil) -> Bool {
        let link = rawLink.replacingOccurrences(of: "\\u0026", with: "&")
        guard !link.isEmpty else { return false }
        videoLink = link
        if let cid { videoCID = cid }
        if let pageIndex { playingPageIndex = pageIndex }
        videoBvid = videoDetails["BV"] ?? videoBvid
        return true
    }

    @inline(__always)
    func decodeVideo(isAudio: Bool = false) {
        playbackSourceGeneration += 1
        let generation = playbackSourceGeneration
        let headers: HTTPHeaders = [
            "cookie": "SESSDATA=\(sessdata); buvid3=\(globalBuvid3); buvid4=\(globalBuvid4)",
            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
        ]
        if videoGetterSource == "official" || isAudio {
            requestJSON("https://api.bilibili.com/x/web-interface/view?bvid=\(videoDetails["BV"]!)", headers: headers) { respJson, isSuccess in
                guard playbackSourceGeneration == generation else { return }
                guard isSuccess, CheckBApiError(from: respJson),
                      let cid = respJson["data"]["pages"][0]["cid"].int64 else {
                    #if os(watchOS)
                    isLoading = false
                    #endif
                    return
                }
                requestJSON("https://api.bilibili.com/x/player/playurl?bvid=\(videoDetails["BV"]!)&cid=\(cid)&qn=\(sessdata == "" ? 64 : 80)", headers: headers) { respJson, isSuccess in
                    guard playbackSourceGeneration == generation else { return }
                    guard isSuccess, CheckBApiError(from: respJson),
                          let playURL = respJson["data"]["durl"][0]["url"].string,
                          applyPlaybackSource(playURL, cid: cid) else {
                        #if os(watchOS)
                        isLoading = false
                        #endif
                        tipWithText("获取播放地址失败，请重试", symbol: "xmark.circle.fill")
                        return
                    }
                    #if !os(watchOS)
                    isDecoded = true
                    #else
                    if !isAudio {
                        isVideoPlayerPresented = true
                    } else {
                        playAudio(url: videoLink, id: videoDetails["BV"]!)
                    }
                    isLoading = false
                    #endif
                }
            }
        } else if videoGetterSource == "injahow" {
            requestString("https://api.injahow.cn/bparse/?bv=\(videoDetails["BV"]!.dropFirst().dropFirst())&p=1&type=video&q=80&format=mp4&otype=url") { respStr, isSuccess in
                guard playbackSourceGeneration == generation else { return }
                guard isSuccess, applyPlaybackSource(respStr) else {
                    #if os(watchOS)
                    isLoading = false
                    #endif
                    tipWithText("获取播放地址失败，请重试", symbol: "xmark.circle.fill")
                    return
                }
                #if !os(watchOS)
                isDecoded = true
                #else
                isVideoPlayerPresented = true
                isLoading = false
                #endif
            }
        }
    }
    
    struct VideoFavoriteAddView: View {
        @Binding var videoDetails: [String: String]
        @Binding var isFavoured: Bool
        @Environment(\.dismiss) private var dismiss
        @AppStorage("DedeUserID") private var dedeUserID = ""
        @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
        @AppStorage("SESSDATA") private var sessdata = ""
        @AppStorage("bili_jct") private var biliJct = ""
        @State private var favoriteFolderList = [[String: String]]()
        @State private var isFavoriteTargetIn = [Bool]()
        @State private var isItemLoading = [Bool]()
        var body: some View {
            NavigationStack {
                List {
                    if isItemLoading.count != 0 {
                        ForEach(0..<favoriteFolderList.count, id: \.self) { i in
                            Button(action: {
                                isItemLoading[i] = true
                                let headers: HTTPHeaders = [
                                    "cookie": "SESSDATA=\(sessdata);",
                                    "referer": "https://www.bilibili.com/video/\(videoDetails["BV"]!)/",
                                    "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                                ]
                                let avid = bv2av(bvid: videoDetails["BV"]!)
                                AF.request("https://api.bilibili.com/x/v3/fav/resource/deal", method: .post, parameters: ["rid": avid, "type": 2, "\(isFavoriteTargetIn[i] ? "del" : "add")_media_ids": Int64(favoriteFolderList[i]["ID"]!)!, "csrf": biliJct], headers: headers).response { response in
                                    #if DEBUG
                                    debugPrint(response)
                                    #endif
                                    if let rpd = response.data {
                                        guard let parsedJson = try? JSON(data: rpd) else {
                                            isItemLoading[i] = false
                                            return
                                        }
                                        if !CheckBApiError(from: parsedJson) {
                                            isItemLoading[i] = false
                                            return
                                        }
                                        isFavoriteTargetIn[i].toggle()
                                        isFavoured = false
                                        for i in isFavoriteTargetIn {
                                            if i {
                                                isFavoured = true
                                                break
                                            }
                                        }
                                    }
                                    isItemLoading[i] = false
                                }
                            }, label: {
                                HStack {
                                    if !isItemLoading[i] {
                                        if isFavoriteTargetIn[i] {
                                            Image(systemName: "checkmark")
                                                .foregroundColor(Color.blue)
                                        }
                                        Text(favoriteFolderList[i]["Title"]!)
                                    } else {
                                        Spacer()
                                        ProgressView()
                                        Spacer()
                                    }
                                }
                            })
                        }
                    } else {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                    }
                }
                .navigationTitle(String(localized: "Video.add-to-favorites"))
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium, .large])
            .onAppear {
                let headers: HTTPHeaders = [
                    "cookie": "SESSDATA=\(sessdata);",
                    "User-Agent": "Mozilla/5.0"
                ]
                let avid = bv2av(bvid: videoDetails["BV"]!)
                requestJSON("https://api.bilibili.com/x/v3/fav/folder/created/list-all?type=2&rid=\(avid)&up_mid=\(dedeUserID)", headers: headers) { respJson, isSuccess in
                    if isSuccess {
                        if !CheckBApiError(from: respJson) { return }
                        for folder in respJson["data"]["list"] {
                            favoriteFolderList.append(["ID": String(folder.1["id"].int64 ?? 0), "Title": folder.1["title"].string ?? "", "Count": String(folder.1["media_count"].int ?? 0)])
                            isFavoriteTargetIn.append((folder.1["fav_state"].int ?? 0) == 0 ? false : true)
                            isItemLoading.append(false)
                        }
                    }
                }
            }
        }
    }
    
    #if os(watchOS)
    struct DetailViewVideoPartPageBase: View {
        @Binding var videoDetails: [String: String]
        @Binding var videoPages: [[String: String]]
        @Binding var isLoading: Bool
        @Binding var videoPartShouldShowDownloadTip: Bool
        @AppStorage("DedeUserID") private var dedeUserID = ""
        @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
        @AppStorage("SESSDATA") private var sessdata = ""
        @AppStorage("bili_jct") private var biliJct = ""
        @AppStorage("VideoGetterSource") private var videoGetterSource = "official"
        @State private var isVideoPlayerPresented = false
        @State private var downloadTipOffset: CGFloat = 0.0
        @State private var downloadTipOpacity: CGFloat = 1.0
        @State private var isDownloadPresented = false
        @State private var videoLink = ""
        @State private var videoBvid = ""
        @State private var videoCID: Int64 = 0
        @State private var playbackSourceGeneration = 0
        var body: some View {
            List {
                if videoPages.count != 0 {
                    ForEach(0..<videoPages.count, id: \.self) { i in
                        Button(action: {
                            isLoading = true
                            decodeVideo(forPageIndex: i)
                        }, label: {
                            ZStack {
                                HStack {
                                    Text(String(i + 1))
                                    Text(videoPages[i]["Title"]!)
                                    Spacer()
                                }
                                if videoPartShouldShowDownloadTip && i == 0 {
                                    HStack {
                                        Spacer()
                                        Image(systemName: "hand.point.up.left")
                                            .font(.system(size: 30))
                                            .offset(x: downloadTipOffset, y: 10)
                                            .opacity(downloadTipOpacity)
                                            .animation(.easeOut(duration: 2.0), value: downloadTipOffset)
                                            .animation(.easeIn(duration: 1.0), value: downloadTipOpacity)
                                            .onAppear {
                                                DispatchQueue(label: "com.darock.DarockBili.PartVideoDownloadTip", qos: .userInteractive).async {
                                                    downloadTipOffset = -40
                                                    sleep(3)
                                                    downloadTipOpacity = 0
                                                    sleep(1)
                                                    videoPartShouldShowDownloadTip = false
                                                }
                                            }
                                    }
                                }
                            }
                        })
                        .swipeActions {
                            Button(action: {
                                let headers: HTTPHeaders = [
                                    "cookie": "SESSDATA=\(sessdata); buvid3=\(globalBuvid3); buvid4=\(globalBuvid4)",
                                    "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                                ]
                                requestJSON("https://api.bilibili.com/x/web-interface/view?bvid=\(videoDetails["BV"]!)", headers: headers) { respJson, isSuccess in
                                    guard isSuccess, CheckBApiError(from: respJson),
                                          let cid = respJson["data"]["pages"][i]["cid"].int64 else { return }
                                    requestJSON("https://api.bilibili.com/x/player/playurl?bvid=\(videoDetails["BV"]!)&cid=\(cid)&qn=\(sessdata == "" ? 64 : 80)", headers: headers) { respJson, isSuccess in
                                        guard isSuccess, CheckBApiError(from: respJson),
                                              let playURL = respJson["data"]["durl"][0]["url"].string,
                                              !playURL.isEmpty else {
                                            tipWithText("获取播放地址失败，请重试", symbol: "xmark.circle.fill")
                                            return
                                        }
                                        VideoDownloadView.downloadLink = playURL.replacingOccurrences(of: "\\u0026", with: "&")
                                        VideoDownloadView.downloadCID = cid
                                        isDownloadPresented = true
                                    }
                                }
                            }, label: {
                                Image(systemName: "arrow.down.doc")
                            })
                        }
                    }
                }
            }
            .sheet(isPresented: $isDownloadPresented, content: { VideoDownloadView(bvid: videoDetails["BV"]!, videoDetails: videoDetails, isPaged: true) })
            .sheet(isPresented: $isVideoPlayerPresented, content: {
                VideoPlayerView(videoDetails: $videoDetails, videoLink: $videoLink, videoBvid: $videoBvid, videoCID: $videoCID)
                    .toolbar(.hidden)
            })
        }
        
        /// Same contract as `VideoDetailView.applyPlaybackSource`: the page's link and
        /// CID are committed together, and never when the response has no usable URL.
        @discardableResult
        func applyPlaybackSource(_ rawLink: String, cid: Int64? = nil) -> Bool {
            let link = rawLink.replacingOccurrences(of: "\\u0026", with: "&")
            guard !link.isEmpty else { return false }
            videoLink = link
            if let cid { videoCID = cid }
            videoBvid = videoDetails["BV"] ?? videoBvid
            return true
        }
        
        @inline(__always)
        func decodeVideo(forPageIndex pageIndex: Int? = nil) {
            playbackSourceGeneration += 1
            let generation = playbackSourceGeneration
            let headers: HTTPHeaders = [
                "cookie": "SESSDATA=\(sessdata); buvid3=\(globalBuvid3); buvid4=\(globalBuvid4)",
                "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
            ]
            if videoGetterSource == "official" {
                requestJSON("https://api.bilibili.com/x/web-interface/view?bvid=\(videoDetails["BV"]!)", headers: headers) { respJson, isSuccess in
                    guard playbackSourceGeneration == generation else { return }
                    guard isSuccess, CheckBApiError(from: respJson),
                          let cid = respJson["data"]["pages"][pageIndex ?? 0]["cid"].int64 else {
                        isLoading = false
                        tipWithText("获取视频信息失败", symbol: "xmark.circle.fill")
                        return
                    }
                    requestJSON("https://api.bilibili.com/x/player/playurl?bvid=\(videoDetails["BV"]!)&cid=\(cid)&qn=\(sessdata == "" ? 64 : 80)", headers: headers) { respJson, isSuccess in
                        guard playbackSourceGeneration == generation else { return }
                        guard isSuccess, CheckBApiError(from: respJson),
                              let playURL = respJson["data"]["durl"][0]["url"].string,
                              applyPlaybackSource(playURL, cid: cid) else {
                            isLoading = false
                            tipWithText("获取播放地址失败，请重试", symbol: "xmark.circle.fill")
                            return
                        }
                        isVideoPlayerPresented = true
                        isLoading = false
                    }
                }
            } else if videoGetterSource == "injahow" {
                requestString("https://api.injahow.cn/bparse/?bv=\(videoDetails["BV"]!.dropFirst().dropFirst())&p=\((pageIndex ?? 0) + 1)&type=video&q=80&format=mp4&otype=url") { respStr, isSuccess in
                    guard playbackSourceGeneration == generation else { return }
                    guard isSuccess, applyPlaybackSource(respStr) else {
                        isLoading = false
                        tipWithText("获取播放地址失败，请重试", symbol: "xmark.circle.fill")
                        return
                    }
                    isVideoPlayerPresented = true
                    isLoading = false
                }
            }
        }
    }
    #endif
}

private struct VideoThrowCoinView: View {
    var bvid: String
    @Binding var isCoined: Bool
    @Environment(\.dismiss) private var dismiss
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""
    @State private var choseCoin = 2
    var body: some View {
        VStack {
            Picker("Video.coin.throw", selection: $choseCoin) {
                Label("Video.coin.throw.1", systemImage: "circlebadge")
                    .tag(1)
                Label("Video.coin.throw.2", systemImage: "circlebadge.2")
                    .tag(2)
            }
            .pickerStyle(.wheel)
            Button(action: {
                let headers: HTTPHeaders = [
                    "cookie": "SESSDATA=\(sessdata); buvid3=\(globalBuvid3)",
                    "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                ]
                AF.request("https://api.bilibili.com/x/web-interface/coin/add", method: .post, parameters: BiliVideoCoin(bvid: bvid, multiply: choseCoin, csrf: biliJct), headers: headers).response { response in
                    #if DEBUG
                    debugPrint(response)
                    #endif
                    isCoined = true
                    tipWithText("已投币", symbol: "checkmark.circle.fill")
                    dismiss()
                }
            }, label: {
                Text("Video.coin.throw")
            })
        }
    }
}

struct BiliVideoLike: Codable {
    let bvid: String
    let like: Int
    let csrf: String
}
struct BiliVideoCoin: Codable {
    let bvid: String
    let multiply: Int
    var select_like: Int = 0
    let csrf: String
}
struct BiliVideoFavourite: Codable {
    let rid: UInt64
    var type: Int = 2
    var add_media_ids: Int?
    var del_media_ids: Int?
    let csrf: String
}

struct VideoDetailView_Previews: PreviewProvider {
    static var previews: some View {
        VideoDetailView(videoDetails: ["Pic": "http://i1.hdslb.com/bfs/archive/453a7f8deacb98c3b083ead733291f080383723a.jpg", "Title": "解压视频：20000个小球Marble run动画", "BV": "BV1PP41137Px", "UP": "小球模拟", "View": "114514", "Danmaku": "1919810"])
    }
}
