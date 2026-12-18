//
//
//  MainView.swift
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
import Dynamic
import Alamofire
import SwiftyJSON
import DarockFoundation
import SDWebImageSwiftUI

struct MainView: View {
    @Binding var mainTabSelection: Int
    @Namespace public var imageAnimation
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""
    @AppStorage("CachedBiliTicket") private var cachedBiliTicket = ""
    @AppStorage("IsShowNetworkFixing") private var isShowNetworkFixing = true
    @State private var userFaceUrl = ""
    @State private var username = ""
    @State private var userSign = ""
    @State private var isNetworkFixPresented = false
    @State private var isLoginPresented = false
    @State private var userList1: [Any] = []
    @State private var userList2: [Any] = []
    @State private var userList3: [Any] = []
    @State private var userList4: [Any] = []
    @State private var isNewUserPresenting = false
    @State private var festivalType = FestivalType.normal
    var body: some View {
        #if !os(watchOS)
        MainViewMain()
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $isNetworkFixPresented, content: { NetworkFixView() })
            .sheet(isPresented: $isLoginPresented, content: { LoginView() })
            .sheet(isPresented: $isNewUserPresenting, content: { LoginView() })
        #else
        MainViewMain()
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $isNetworkFixPresented, content: { NetworkFixView() })
            .sheet(isPresented: $isLoginPresented, content: { LoginView() })
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink(destination: { SearchMainView() }, label: {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.accentColor)
                    })
                    .accessibilityIdentifier("SearchButton")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Group {
                        switch festivalType {
                        case .normal:
                            Button(action: {
                                mainTabSelection = 2
                            }, label: {
                                if dedeUserID != "" && userFaceUrl != "" {
                                    WebImage(url: URL(string: userFaceUrl + "@60w"))
                                        .resizable()
                                        .frame(width: 30)
                                        .clipShape(Circle())
                                } else {
                                    Image(systemName: "person")
                                        .foregroundColor(.accentColor)
                                }
                            })
                            .buttonStyle(.borderless)
                        case .darockc:
                            NavigationLink(destination: {
                                Text("🎉🎉🎉\n今天是 Darock 周年庆\n到我们群 937980534 参加活动吧！")
                            }, label: {
                                Text("🎉")
                            })
                        case .fools:
                            NavigationLink(destination: {
                                Text("🤡\n愚人节快乐！")
                            }, label: {
                                Text("🤡")
                            })
                        case .newyr:
                            NavigationLink(destination: {
                                Text("Darock 祝您新年快乐！")
                            }, label: {
                                Text("🧨")
                            })
                        case .birthday:
                            NavigationLink(destination: {
                                Text("生日快乐，\(username)！")
                            }, label: {
                                Text("🎂")
                            })
                        }
                    }
                }
            }
            .sheet(isPresented: $isNewUserPresenting, content: { LoginView() })
            .onAppear {
                if username == "" && dedeUserID != "" {
                    Task {
                        if let info = await BiliAPI.shared.userInfo() {
                            username = info.name
                            userSign = info.sign
                            userFaceUrl = info.face
                            let bd = info.birthday
                            if let mo = bd.split(separator: "-")[from: 0], let d = bd.split(separator: "-")[from: 1] {
                                if let imo = Int(mo), let id = Int(d), imo == Date.now.month && id == Date.now.day {
                                    festivalType = .birthday
                                }
                            }
                        }
                    }
                }
                if Date.now.month == 4 && Date.now.day == 1 {
                    festivalType = .fools
                } else if Date.now.month == 1 && Date.now.day == 24 {
                    festivalType = .darockc
                } else if (Date.now.month == 1 && Date.now.day == 1) || todayIsChineseNewYear() {
                    festivalType = .newyr
                } else {
                    festivalType = .normal
                }
                
                func todayIsChineseNewYear() -> Bool {
                    let today = Date()
                    let chineseCalendar = Calendar(identifier: .chinese)
                    let components = chineseCalendar.dateComponents([.month, .day], from: today)
                    return components.month == 1 && components.day == 1
                }
            }
        #endif
    }
    struct MainViewMain: View {
        @AppStorage("DedeUserID") private var dedeUserID = ""
        @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
        @AppStorage("SESSDATA") private var sessdata = ""
        @AppStorage("bili_jct") private var biliJct = ""
        @AppStorage("UpdateTipIgnoreVersion") private var updateTipIgnoreVersion = ""
        @AppStorage("IsShowNetworkFixing") private var isShowNetworkFixing = true
        @AppStorage("IsShowVideoSuggestionsFromDarock") private var isShowVideoSuggestionsFromDarock = true
        @AppStorage("IsTipDarockSuggestions") private var isTipDarockSuggestions = true
        @AppStorage("IsLargeSuggestionStyle") private var isLargeSuggestionStyle = false
        @State private var videos = [[String: String]]()
        @State private var notice = ""
        @State private var isNetworkFixPresented = false
        @State private var isFirstLoaded = false
        @State private var newMajorVer = ""
        @State private var isNewVerAvailable = false
        @State private var isShowDisableNewVerTip = false
        @State private var isLoadingNew = false
        @State private var isFailedToLoad = false
        @State private var isAppendFailed = false
        @State private var emptyAppendExhausted = false
        @State private var loadGeneration = 0
        @State private var showedAvidList = [UInt64]()
        @State private var seenBvids = Set<String>()
        @State private var freshCount = 1
        @State private var darockSuggestions = [[String: String]]()
        @State private var isShowingAudioController = false
        @State private var audioCheckTimer: Timer?
        var body: some View {
            ZStack {
                LargeFixedForm {
                    List {
                        Section {
                            if debug {
                                Button(action: {
                                    tipWithText("Test")
                                }, label: {
                                    Text("Home.debug")
                                })
                            }
                            if notice != "" {
                                NavigationLink(destination: { NoticeView() }, label: {
                                    Text(notice)
                                        .bold()
                                })
                            }
                            if newMajorVer != "" && isNewVerAvailable && updateTipIgnoreVersion != newMajorVer {
                                VStack {
                                    Text("版本 \(newMajorVer) 现已可用")
                                    if isShowDisableNewVerTip {
                                        Text("Home.update.skip")
                                            .font(.system(size: 12))
                                            .foregroundColor(.gray)
                                    }
                                }
                                .onTapGesture {
                                    if isShowDisableNewVerTip {
                                        updateTipIgnoreVersion = newMajorVer
                                    } else {
                                        isShowDisableNewVerTip = true
                                    }
                                }
                            }
                        }
                        #if os(watchOS)
                        if isShowingAudioController {
                            Section {
                                Button(action: {
                                    pShouldPresentAudioController = true
                                }, label: {
                                    HStack {
                                        Spacer()
                                        AudioVisualizerView()
                                        Text("播放中")
                                        Spacer()
                                    }
                                })
                            }
                        }
                        #endif
                        if isShowVideoSuggestionsFromDarock && !darockSuggestions.isEmpty {
                            Section {
                                ForEach(0..<darockSuggestions.count, id: \.self) { i in
                                    VideoCard(darockSuggestions[i])
                                }
                            } header: {
                                Text("来自 Darock 的推荐")
                                    .textCase(nil)
                            } footer: {
                                if isTipDarockSuggestions {
                                    NavigationLink(destination: { NetworkSettingsView().navigationTitle("互联网") }, label: {
                                        Text("如不希望显示来自 Darock 的推荐，可前往\(Text("设置").foregroundColor(Color.blue).bold())关闭")
                                    })
                                    .buttonStyle(.plain)
                                    .onDisappear {
                                        isTipDarockSuggestions = false
                                    }
                                }
                            }
                        }
                        if videos.count != 0 {
                            Section {
                                ForEach(Array(videos.enumerated()), id: \.element["BV"]) { i, video in
                                    if !isLargeSuggestionStyle {
                                        VideoCard(video)
                                            .accessibilityIdentifier("SuggestedVideo\(i)")
                                            .onAppear {
                                                if i >= videos.count - 2 && !isLoadingNew {
                                                    LoadNewVideos()
                                                }
                                            }
                                    } else {
                                        LargeVideoCard(video)
                                            .accessibilityIdentifier("SuggestedVideo\(i)")
                                            .onAppear {
                                                if i >= videos.count - 2 && !isLoadingNew {
                                                    LoadNewVideos()
                                                }
                                            }
                                    }
                                }
                            }
                            Section {
                                if isLoadingNew {
                                    ProgressView()
                                        .centerAligned()
                                } else if emptyAppendExhausted || isAppendFailed {
                                    Button {
                                        emptyAppendExhausted = false
                                        isAppendFailed = false
                                        LoadNewVideos()
                                    } label: {
                                        Label(isAppendFailed ? "Home.more.error" : "Home.more", systemImage: "arrow.clockwise")
                                            .centerAligned()
                                    }
                                }
                            }
                        } else if isFailedToLoad {
                            Button {
                                LoadNewVideos()
                            } label: {
                                Label("Home.more.error", systemImage: "wifi.exclamationmark")
                            }
                            Text("Home.no-internet")
                        } else {
                            ProgressView()
                                .centerAligned()
                        }
                    }
                    .scrollIndicators(.never)
                }
                if debugBuild {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Text("喵哩喵哩\n调试构建。 Build \(Bundle.main.infoDictionary?["CFBundleVersion"] as! String).xc_verd.\(Text({ () -> String in let df = DateFormatter(); df.dateFormat = "yyMMdd-hhmm"; return df.string(from: Date(timeIntervalSince1970: TimeInterval(CodingTime.getCodingTimestamp()))) }()))")
                                .font(.system(size: 7))
                                .multilineTextAlignment(.trailing)
                            Spacer()
                                .frame(width: 10)
                        }
                        Spacer()
                            .frame(height: 10)
                    }
                    .allowsHitTesting(false)
                    .ignoresSafeArea()
                }
            }
            .navigationTitle("Home")
            .refreshable {
                LoadNewVideos(clearWhenFinish: true)
            }
            .onAppear {
                #if os(watchOS)
                if isShowingAudioController != pIsAudioControllerAvailable {
                    isShowingAudioController = pIsAudioControllerAvailable
                }
                if audioCheckTimer == nil {
                    audioCheckTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
                        if isShowingAudioController != pIsAudioControllerAvailable {
                            isShowingAudioController = pIsAudioControllerAvailable
                        }
                    }
                }
                #endif
                if !isFirstLoaded {
                    isFirstLoaded = true
                    LoadDarockSuggestions()
                    LoadNewVideos()
                    requestAPI("/bili/notice") { respStr, isSuccess in
                        if isSuccess {
                            notice = respStr.apiFixed()
                        }
                    }
                    requestAPI("/bili/newver") { respStr, isSuccess in
                        if isSuccess {
                            let spdVer = respStr.apiFixed().split(separator: ".")
                            if 3...4 ~= spdVer.count {
                                newMajorVer = respStr.apiFixed()
                                if let x = Int(spdVer[0]), let y = Int(spdVer[1]), let z = Int(spdVer[2]) {
                                    if let _url = Bundle.main.url(forResource: "SemanticVersion", withExtension: "drkdatas"),
                                       let currVerSpd = (try? String(contentsOf: _url))?.split(separator: "\n")[from: 0]?.split(separator: "."),
                                       3...4 ~= currVerSpd.count {
                                        if let cx = Int(currVerSpd[0]), let cy = Int(currVerSpd[1]), let cz = Int(currVerSpd[2]) {
                                            if x > cx {
                                                isNewVerAvailable = true
                                            } else if x == cx && y > cy {
                                                isNewVerAvailable = true
                                            } else if x == cx && y == cy && z > cz {
                                                isNewVerAvailable = true
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .onDisappear {
                audioCheckTimer?.invalidate()
                audioCheckTimer = nil
            }
            .sheet(isPresented: $isNetworkFixPresented, content: { NetworkFixView() })
        }
        
        func LoadNewVideos(clearWhenFinish: Bool = false, emptyRetryCount: Int = 0) {
            if clearWhenFinish {
                loadGeneration += 1
                emptyAppendExhausted = false
                isAppendFailed = false
            } else if emptyRetryCount == 0 {
                if isLoadingNew { return }
                emptyAppendExhausted = false
                isAppendFailed = false
            }
            isLoadingNew = true
            isFailedToLoad = false
            let requestGeneration = loadGeneration
            let currentFreshIdx = freshCount
            freshCount += 1

            var cookieParts = [String]()
            if !sessdata.isEmpty { cookieParts.append("SESSDATA=\(sessdata)") }
            if !globalBuvid3.isEmpty { cookieParts.append("buvid3=\(globalBuvid3)") }
            if !globalBuvid4.isEmpty { cookieParts.append("buvid4=\(globalBuvid4)") }
            let headers: HTTPHeaders = [
                "cookie": cookieParts.joined(separator: "; "),
                "Referer": "https://www.bilibili.com/",
                "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
            ]
            var params: [String: String] = [
                "y_num": "5",
                "fresh_type": clearWhenFinish ? "3" : "4",
                "feed_version": "V_FAVOR_WATCH_LATER",
                "fresh_idx_1h": String(currentFreshIdx),
                "fetch_row": String(max(1, currentFreshIdx * 3)),
                "fresh_idx": String(currentFreshIdx),
                "brush": "4",
                "homepage_ver": "1",
                "ps": "15",
                "last_y_num": "5",
                "screen": "2353-686",
                "seo_info": ""
            ]
            if !showedAvidList.isEmpty {
                params["last_showlist"] = showedAvidList.suffix(30).map { "av_\($0)" }.joined(separator: ",")
            }
            biliWbiSign(parameters: params) { signed in
                guard requestGeneration == loadGeneration else { return }
                guard let signed else {
                    isLoadingNew = false
                    isFailedToLoad = videos.isEmpty
                    isAppendFailed = !videos.isEmpty
                    if isShowNetworkFixing {
                        isNetworkFixPresented = true
                    }
                    return
                }
                requestJSON("https://api.bilibili.com/x/web-interface/wbi/index/top/feed/rcmd?\(signed)", headers: headers) { respJson, isSuccess in
                    guard requestGeneration == loadGeneration else { return }
                    if isSuccess {
                        if !CheckBApiError(from: respJson) {
                            isLoadingNew = false
                            isFailedToLoad = videos.isEmpty
                            isAppendFailed = !videos.isEmpty
                            return
                        }
                        let datas = respJson["data"]["item"]
                        if clearWhenFinish {
                            videos.removeAll()
                            if seenBvids.count > 200 {
                                seenBvids.removeAll()
                            }
                        }
                        var batch = [[String: String]]()
                        var fallbackBatch = [[String: String]]()
                        var batchSeen = Set<String>()
                        for videoInfo in datas {
                            // Bilibili inserts ADVERTISEMENTS here directly. Ads don't have bvid, filter them.
                            guard let bvid = videoInfo.1["bvid"].string, !bvid.isEmpty else { continue }
                            guard !batchSeen.contains(bvid) else { continue }
                            batchSeen.insert(bvid)
                            let item: [String: String] = [
                                "Pic": videoInfo.1["pic"].string ?? "E",
                                "Title": videoInfo.1["title"].string ?? "[加载失败]",
                                "BV": bvid,
                                "UP": videoInfo.1["owner"]["name"].string ?? "[加载失败]",
                                "View": String(videoInfo.1["stat"]["view"].int ?? -1),
                                "Danmaku": String(videoInfo.1["stat"]["danmaku"].int ?? -1)
                            ]
                            fallbackBatch.append(item)
                            if !seenBvids.contains(bvid) {
                                batch.append(item)
                            }
                        }
                        let toAppend: [[String: String]]
                        if batch.isEmpty && clearWhenFinish && !fallbackBatch.isEmpty {
                            seenBvids.removeAll()
                            toAppend = fallbackBatch
                        } else {
                            toAppend = batch
                        }
                        if !clearWhenFinish && toAppend.isEmpty {
                            if emptyRetryCount < 2 {
                                LoadNewVideos(clearWhenFinish: false, emptyRetryCount: emptyRetryCount + 1)
                            } else {
                                emptyAppendExhausted = true
                                isLoadingNew = false
                            }
                            return
                        }
                        for item in toAppend {
                            if let bvid = item["BV"] {
                                seenBvids.insert(bvid)
                                showedAvidList.append(bv2av(bvid: bvid))
                            }
                            videos.append(item)
                        }
                        if showedAvidList.count > 60 {
                            showedAvidList.removeFirst(showedAvidList.count - 60)
                        }
                        emptyAppendExhausted = false
                        isAppendFailed = false
                        isLoadingNew = false
                    } else {
                        isLoadingNew = false
                        isFailedToLoad = videos.isEmpty
                        isAppendFailed = !videos.isEmpty
                        if isShowNetworkFixing {
                            isNetworkFixPresented = true
                        }
                    }
                }
            }
        }
        func LoadDarockSuggestions() {
            requestAPI("/bili/sgsfrmdrk") { respStr, isSuccess in
                if isSuccess {
                    if !respStr.apiFixed().hasPrefix("BV") { return }
                    let bvs = respStr.apiFixed().split(separator: "|").map { String($0) }
                    let headers: HTTPHeaders = [
                        "cookie": "SESSDATA=\(sessdata)",
                        "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                    ]
                    var suggestions = [[String: String]]()
                    Task {
                        for bvid in bvs {
                            let result = await requestJSON("https://api.bilibili.com/x/web-interface/view?bvid=\(bvid)", headers: headers)
                            if case let .success(respJson) = result {
                                if !CheckBApiError(from: respJson) { return }
                                var vd = ["BV": bvid]
                                vd.updateValue(respJson["data"]["title"].string ?? "[加载失败]", forKey: "Title")
                                vd.updateValue(String(respJson["data"]["stat"]["view"].int ?? 0), forKey: "View")
                                vd.updateValue(String(respJson["data"]["stat"]["danmaku"].int ?? 0), forKey: "Danmaku")
                                vd.updateValue(respJson["data"]["pic"].string ?? "[加载失败]", forKey: "Pic")
                                vd.updateValue(respJson["data"]["owner"]["name"].string ?? "[加载失败]", forKey: "UP")
                                suggestions.append(vd)
                            }
                        }
                        darockSuggestions = suggestions
                    }
                }
            }
        }
        
        @ViewBuilder
        func LargeFixedForm(@ViewBuilder _ content: () -> some View) -> some View {
            #if os(watchOS)
            if isLargeSuggestionStyle {
                Form {
                    content()
                }
                .scrollIndicators(.never)
            } else {
                content()
            }
            #else
            content()
            #endif
        }
    }
    
    enum FestivalType {
        case normal
        case darockc
        case fools
        case newyr
        case birthday
    }
}
