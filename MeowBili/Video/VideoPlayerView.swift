//
//
//  VideoPlayerView.swift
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

import AVKit
import Network
import SwiftUI
import Dynamic
import Combine
import DarockUI
import Alamofire
import AVFoundation
import DarockFoundation
#if !os(watchOS)
import AZVideoPlayer
#else
import WatchKit
#endif

private struct ParsedDanmaku: Identifiable {
    let id: Int
    let appear: Double
    let type: Int
    let color: Int
    let text: String
}

/// watchOS 原生本地回环流媒体代理（127.0.0.1）：
/// 自动为 B 站在线视频流注入 Referer / User-Agent / Origin 并在 302 跳转时保留请求头与 Range 分片，
/// 解决 watchOS 上 AVAssetResourceLoader 不可用及 AVPlayer 直连 B 站 CDN 返回 HTTP 403 的问题。
final class BiliLocalStreamProxy: NSObject, URLSessionDataDelegate {
    private final class ProxySession {
        let connection: NWConnection
        var task: URLSessionDataTask?
        var rangeHeader: String?
        var isHeadRequest = false
        var headersSent = false
        var requestBuffer = Data()
        var isClosed = false

        init(connection: NWConnection) {
            self.connection = connection
        }
    }

    private let originalURL: URL
    private let headers: [String: String]
    private let queue = DispatchQueue(label: "com.darock.DarockBili.LocalStreamProxy")
    private var listener: NWListener?
    private var sessionsByTaskId = [Int: ProxySession]()
    private var activeConnections = [ObjectIdentifier: ProxySession]()
    private var didFinishStart = false

    private lazy var urlSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 300
        let delegateQueue = OperationQueue()
        delegateQueue.underlyingQueue = queue
        delegateQueue.maxConcurrentOperationCount = 1
        return URLSession(configuration: config, delegate: self, delegateQueue: delegateQueue)
    }()

    init(originalURL: URL, headers: [String: String]) {
        self.originalURL = originalURL
        self.headers = headers
        super.init()
    }

    func start(completion: @escaping (URL?) -> Void) {
        queue.async { [weak self] in
            guard let self else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            do {
                let params = NWParameters.tcp
                params.allowLocalEndpointReuse = true
                params.requiredLocalEndpoint = NWEndpoint.hostPort(host: NWEndpoint.Host("127.0.0.1"), port: .any)
                let listener = try NWListener(using: params)
                self.listener = listener

                listener.stateUpdateHandler = { [weak self] state in
                    guard let self else { return }
                    switch state {
                    case .ready:
                        if !self.didFinishStart {
                            self.didFinishStart = true
                            if let port = listener.port?.rawValue,
                               let localURL = URL(string: "http://127.0.0.1:\(port)/video.mp4") {
                                DispatchQueue.main.async { completion(localURL) }
                            } else {
                                DispatchQueue.main.async { completion(nil) }
                            }
                        }
                    case .failed, .cancelled:
                        if !self.didFinishStart {
                            self.didFinishStart = true
                            DispatchQueue.main.async { completion(nil) }
                        }
                    default:
                        break
                    }
                }

                listener.newConnectionHandler = { [weak self] connection in
                    self?.handleNewConnection(connection)
                }

                listener.start(queue: self.queue)
            } catch {
                if !self.didFinishStart {
                    self.didFinishStart = true
                    DispatchQueue.main.async { completion(nil) }
                }
            }
        }
    }

    func invalidate() {
        queue.async { [weak self] in
            guard let self else { return }
            self.listener?.cancel()
            self.listener = nil
            for (_, session) in self.activeConnections {
                session.isClosed = true
                session.task?.cancel()
                session.connection.cancel()
            }
            self.activeConnections.removeAll()
            self.sessionsByTaskId.removeAll()
            self.urlSession.invalidateAndCancel()
        }
    }

    private func handleNewConnection(_ connection: NWConnection) {
        let proxySession = ProxySession(connection: connection)
        let key = ObjectIdentifier(connection)
        activeConnections[key] = proxySession

        connection.stateUpdateHandler = { [weak self, weak proxySession] state in
            guard let self, let proxySession else { return }
            switch state {
            case .failed, .cancelled:
                self.cleanupSession(proxySession)
            default:
                break
            }
        }

        connection.start(queue: queue)
        receiveRequestHeaders(for: proxySession)
    }

    private func receiveRequestHeaders(for proxySession: ProxySession) {
        proxySession.connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, isComplete, error in
            guard let self, !proxySession.isClosed else { return }
            if let data, !data.isEmpty {
                proxySession.requestBuffer.append(data)
            }
            if let headerEnd = proxySession.requestBuffer.range(of: Data("\r\n\r\n".utf8)) {
                let headerData = proxySession.requestBuffer.subdata(in: 0..<headerEnd.lowerBound)
                self.startUpstreamRequest(for: proxySession, rawHeaderData: headerData)
                return
            }
            if error != nil || isComplete || proxySession.requestBuffer.count > 32768 {
                self.cleanupSession(proxySession)
                return
            }
            self.receiveRequestHeaders(for: proxySession)
        }
    }

    private func startUpstreamRequest(for proxySession: ProxySession, rawHeaderData: Data) {
        let headerString = String(data: rawHeaderData, encoding: .utf8) ?? ""
        let lines = headerString.components(separatedBy: "\r\n")
        let requestLine = lines.first ?? "GET / HTTP/1.1"
        proxySession.isHeadRequest = requestLine.uppercased().hasPrefix("HEAD ")

        var rangeHeader: String?
        for line in lines.dropFirst() {
            if let colonIdx = line.firstIndex(of: ":") {
                let name = line[..<colonIdx].trimmingCharacters(in: .whitespaces).lowercased()
                let value = line[line.index(after: colonIdx)...].trimmingCharacters(in: .whitespaces)
                if name == "range" && !value.isEmpty {
                    rangeHeader = value
                }
            }
        }
        proxySession.rangeHeader = rangeHeader

        var request = URLRequest(url: originalURL)
        request.httpMethod = proxySession.isHeadRequest ? "HEAD" : "GET"
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        if let rangeHeader {
            request.setValue(rangeHeader, forHTTPHeaderField: "Range")
        }

        let task = urlSession.dataTask(with: request)
        proxySession.task = task
        sessionsByTaskId[task.taskIdentifier] = proxySession
        task.resume()
    }

    private func cleanupSession(_ proxySession: ProxySession) {
        if proxySession.isClosed { return }
        proxySession.isClosed = true
        if let task = proxySession.task {
            sessionsByTaskId.removeValue(forKey: task.taskIdentifier)
            task.cancel()
            proxySession.task = nil
        }
        activeConnections.removeValue(forKey: ObjectIdentifier(proxySession.connection))
        proxySession.connection.cancel()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        var redirected = request
        for (key, value) in headers {
            redirected.setValue(value, forHTTPHeaderField: key)
        }
        if let proxySession = sessionsByTaskId[task.taskIdentifier],
           let rangeHeader = proxySession.rangeHeader {
            redirected.setValue(rangeHeader, forHTTPHeaderField: "Range")
        }
        completionHandler(redirected)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard let proxySession = sessionsByTaskId[dataTask.taskIdentifier], !proxySession.isClosed else {
            completionHandler(.cancel)
            return
        }
        guard let httpResp = response as? HTTPURLResponse else {
            cleanupSession(proxySession)
            completionHandler(.cancel)
            return
        }
        let statusCode = httpResp.statusCode
        let statusText: String
        switch statusCode {
        case 200: statusText = "OK"
        case 206: statusText = "Partial Content"
        case 403: statusText = "Forbidden"
        case 404: statusText = "Not Found"
        case 416: statusText = "Range Not Satisfiable"
        default: statusText = HTTPURLResponse.localizedString(forStatusCode: statusCode)
        }

        var responseLines = [
            "HTTP/1.1 \(statusCode) \(statusText)",
            "Content-Type: \(httpResp.value(forHTTPHeaderField: "Content-Type") ?? "video/mp4")",
            "Accept-Ranges: bytes",
            "Connection: close"
        ]
        if let contentLength = httpResp.value(forHTTPHeaderField: "Content-Length") {
            responseLines.append("Content-Length: \(contentLength)")
        } else if httpResp.expectedContentLength >= 0 {
            responseLines.append("Content-Length: \(httpResp.expectedContentLength)")
        }
        if let contentRange = httpResp.value(forHTTPHeaderField: "Content-Range") {
            responseLines.append("Content-Range: \(contentRange)")
        }

        let headerPayload = Data((responseLines.joined(separator: "\r\n") + "\r\n\r\n").utf8)
        proxySession.headersSent = true
        let isHead = proxySession.isHeadRequest
        proxySession.connection.send(content: headerPayload, isComplete: isHead, completion: .contentProcessed { [weak self, weak proxySession] error in
            guard let self, let proxySession else { return }
            if error != nil || isHead {
                self.cleanupSession(proxySession)
            }
        })
        completionHandler(isHead ? .cancel : .allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let proxySession = sessionsByTaskId[dataTask.taskIdentifier], !proxySession.isClosed else { return }
        proxySession.connection.send(content: data, completion: .contentProcessed { [weak self, weak proxySession] error in
            guard let self, let proxySession else { return }
            if error != nil {
                self.cleanupSession(proxySession)
            }
        })
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let proxySession = sessionsByTaskId.removeValue(forKey: task.taskIdentifier) else { return }
        proxySession.task = nil
        if proxySession.isClosed { return }
        if !proxySession.headersSent {
            let errResp = Data("HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8)
            proxySession.connection.send(content: errResp, isComplete: true, completion: .contentProcessed { [weak self, weak proxySession] _ in
                if let proxySession { self?.cleanupSession(proxySession) }
            })
        } else {
            proxySession.connection.send(content: nil, isComplete: true, completion: .contentProcessed { [weak self, weak proxySession] _ in
                if let proxySession { self?.cleanupSession(proxySession) }
            })
        }
    }
}

#if os(watchOS)
private struct WatchDanmakuOverlayView: View {
    let danmakus: [ParsedDanmaku]
    let currentTime: Double
    let isShowNormal: Bool
    let isShowTop: Bool
    let isShowBottom: Bool

    var body: some View {
        let screenWidth = WKInterfaceDevice.current().screenBounds.width
        let visibleScroll = isShowNormal ? danmakus.filter {
            ($0.type == 1 || $0.type == 2 || $0.type == 3)
                && $0.appear <= currentTime + 0.5
                && $0.appear + 8.0 > currentTime
        } : []
        ZStack {
            if isShowNormal {
                VStack(spacing: 2) {
                    ForEach(0..<4, id: \.self) { track in
                        ZStack(alignment: .leading) {
                            ForEach(visibleScroll.filter { $0.id % 4 == track }) { dm in
                                let progress = (currentTime - dm.appear) / 8.0
                                Text(dm.text)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(Color(hex: dm.color))
                                    .lineLimit(1)
                                    .fixedSize()
                                    .offset(x: screenWidth - CGFloat(progress) * (screenWidth + 180))
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 15, maxHeight: 15, alignment: .leading)
                    }
                    Spacer()
                }
                .clipped()
            }
            VStack {
                if isShowTop {
                    ForEach(danmakus.filter { $0.type == 5 && $0.appear <= currentTime && $0.appear + 4.0 > currentTime }) { dm in
                        Text(dm.text)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Color(hex: dm.color))
                            .lineLimit(1)
                    }
                }
                Spacer()
                if isShowBottom {
                    ForEach(danmakus.filter { $0.type == 4 && $0.appear <= currentTime && $0.appear + 4.0 > currentTime }) { dm in
                        Text(dm.text)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Color(hex: dm.color))
                            .lineLimit(1)
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}
#endif

struct VideoPlayerView: View {
    @Binding var videoDetails: [String: String]
    #if !os(watchOS)
    @Binding var isDanmakuEnabled: Bool
    #endif
    @Binding var videoLink: String
    @Binding var videoBvid: String
    @Binding var videoCID: Int64
    #if !os(watchOS)
    @Binding var shouldPause: Bool
    @Binding var currentPlayTime: Double
    @Binding var willEnterGoodVideo: Bool
    #endif
    #if os(watchOS)
    @Environment(\.dismiss) private var dismiss
    #endif
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""
    @AppStorage("IsShowNormalDanmaku") private var isShowNormalDanmaku = true
    @AppStorage("IsShowTopDanmaku") private var isShowTopDanmaku = true
    @AppStorage("IsShowBottomDanmaku") private var isShowBottomDanmaku = true
    #if !os(watchOS)
    @AppStorage("IsRecordHistory") private var isRecordHistory = true
    #else
    @AppStorage("RecordHistoryTime") private var recordHistoryTime = "into"
    @AppStorage("IsDanmakuEnabled") private var isDanmakuEnabled = true
    @AppStorage("IsVideoPlayerGestureEnabled") private var isVideoPlayerGestureEnabled = true
    @AppStorage("VideoPlayerGestureBehavior") private var videoPlayerGestureBehavior = "Play/Pause"
    @AppStorage("ExternalSound") private var externalSound = false
    @State private var tabviewChoseTab = 1
    @State private var isFullScreen = false
    @State private var playbackSpeed = 1.0
    @State private var jumpToInput = ""
    @State private var playerScale: CGFloat = 1.0
    @State private var cachedPlayerTimeControlStatus = AVPlayer.TimeControlStatus.paused
    #endif
    @State private var currentTime: Double = 0.0
    @State private var playerTimer: Timer?
    @State private var playProgressTimer: Timer?
    @State private var player = AVPlayer()
    @State private var streamProxy: BiliLocalStreamProxy?
    @State private var itemStatusCancellable: AnyCancellable?
    @State private var isPlaybackErrorPresented = false
    @State private var playbackErrorMessage = "播放地址无效，请返回重试或更换解析源。"
    @State private var isFinishedInit = false
    @State private var hasReportedInitialPlay = false
    @State private var danmakuRequestID = 0
    @State private var willBeginFullScreenPresentation = false
    @State private var showDanmakus = [ParsedDanmaku]()
    @State private var danmakuOffset: CGFloat = 0
    @State private var didEnterGoodVideo = false
    var body: some View {
        Group {
            #if !os(watchOS)
            AZVideoPlayer(player: player, willBeginFullScreenPresentationWithAnimationCoordinator: willBeginFullScreen, willEndFullScreenPresentationWithAnimationCoordinator: willEndFullScreen, pausesWhenFullScreenPlaybackEnds: false)
                .overlay {
                    ZStack {
                        if isDanmakuEnabled {
                            if isShowNormalDanmaku {
                                VStack {
                                    ForEach(0...4, id: \.self) { i in
                                        ZStack {
                                            ForEach(showDanmakus.filter { $0.id % 5 == i && ($0.type == 1 || $0.type == 2 || $0.type == 3) && $0.appear < currentTime + 10 && $0.appear + 10 > currentTime }) { dm in
                                                Text(dm.text)
                                                    .font(.system(size: 14))
                                                    .foregroundColor(Color(hex: dm.color))
                                                    .frame(maxWidth: .infinity)
                                                    .offset(x: dm.appear * 50)
                                            }
                                        }
                                    }
                                    Spacer()
                                }
                                .allowsHitTesting(false)
                                .offset(x: UIScreen.main.bounds.width / 2)
                                .offset(x: -danmakuOffset)
                                .animation(.linear(duration: 0.5), value: danmakuOffset)
                            }
                            VStack {
                                if isShowTopDanmaku {
                                    ForEach(showDanmakus.filter { $0.type == 5 && $0.appear < currentTime + 5 && $0.appear + 5 > currentTime }) { dm in
                                        Text(dm.text)
                                            .font(.system(size: 14))
                                            .foregroundColor(Color(hex: dm.color))
                                    }
                                }
                                Spacer()
                                if isShowBottomDanmaku {
                                    ForEach(showDanmakus.filter { $0.type == 4 && $0.appear < currentTime + 5 && $0.appear + 5 > currentTime }) { dm in
                                        Text(dm.text)
                                            .font(.system(size: 14))
                                            .foregroundColor(Color(hex: dm.color))
                                    }
                                }
                            }
                            .allowsHitTesting(false)
                        }
                    }
                }
            #else
            TabView(selection: $tabviewChoseTab) {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
                    .overlay {
                        if isDanmakuEnabled && !showDanmakus.isEmpty {
                            WatchDanmakuOverlayView(
                                danmakus: showDanmakus,
                                currentTime: currentTime,
                                isShowNormal: isShowNormalDanmaku,
                                isShowTop: isShowTopDanmaku,
                                isShowBottom: isShowBottomDanmaku
                            )
                        }
                    }
                    .rotationEffect(.degrees(isFullScreen ? (WKInterfaceDevice.current().wristLocation == .left ? 90 : -90) : 0))
                    .frame(
                        width: isFullScreen ? WKInterfaceDevice.current().screenBounds.height : nil,
                        height: isFullScreen ? WKInterfaceDevice.current().screenBounds.width : nil
                    )
                    .offset(y: isFullScreen ? 19 : 0)
                    .scaleEffect(playerScale)
                    .ignoresSafeArea()
                    ._statusBarHidden(true)
                    .tag(1)
                List {
                    Section {
                        Button(action: {
                            isFullScreen.toggle()
                            tabviewChoseTab = 1
                        }, label: {
                            Label(
                                isFullScreen ? "恢复" : "全屏",
                                systemImage: isFullScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.down.left.and.arrow.up.right"
                            )
                        })
                        Picker("画面缩放", selection: $playerScale) {
                            Text("1.0x").tag(CGFloat(1.0))
                            Text("1.25x").tag(CGFloat(1.25))
                            Text("1.5x").tag(CGFloat(1.5))
                        }
                    } header: {
                        Text("画面")
                    }
                    Section {
                        Toggle(isOn: $isDanmakuEnabled) { Text("启用") }
                    } header: {
                        Text("弹幕")
                    }
                    Section {
                        HStack {
                            VolumeControlView()
                            Text("轻触后滑动数码表冠")
                        }
                        .listRowBackground(Color.clear)
                    } header: {
                        Text("声音")
                    }
                    Section {
                        Picker("播放倍速", selection: $playbackSpeed) {
                            Text("0.5x").tag(0.5)
                            Text("0.75x").tag(0.75)
                            Text("1x").tag(1.0)
                            Text("1.5x").tag(1.5)
                            Text("2x").tag(2.0)
                            Text("3x").tag(3.0)
                            Text("5x").tag(5.0)
                        }
                        .onChange(of: playbackSpeed) {
                            player.rate = Float(playbackSpeed)
                        }
                        TextField("跳转到...(秒)", text: $jumpToInput) {
                            if let jt = Double(jumpToInput) {
                                player.seek(to: CMTime(seconds: jt, preferredTimescale: 1))
                            }
                            jumpToInput = ""
                        }
                        Button(action: {
                            player.seek(to: CMTime(seconds: currentTime + 10, preferredTimescale: 60000))
                        }, label: {
                            Label("快进 10 秒", systemImage: "goforward.10")
                        })
                        Button(action: {
                            player.seek(to: CMTime(seconds: max(0, currentTime - 10), preferredTimescale: 60000))
                        }, label: {
                            Label("快退 10 秒", systemImage: "gobackward.10")
                        })
                    } header: {
                        Text("播放")
                    }
                }
                .tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: cachedPlayerTimeControlStatus != .playing ? .always : .never))
            .toolbar(.hidden, for: .navigationBar)
            .ignoresSafeArea()
            .accessibilityQuickAction(style: .prompt) {
                if isVideoPlayerGestureEnabled {
                    Button(action: {
                        switch videoPlayerGestureBehavior {
                        case "Play/Pause":
                            if player.timeControlStatus == .playing {
                                player.pause()
                            } else if player.timeControlStatus == .paused {
                                player.play()
                            }
                        case "Pause/Exit":
                            if player.timeControlStatus == .playing {
                                player.pause()
                            } else if player.timeControlStatus == .paused {
                                dismiss()
                            }
                        case "Exit":
                            player.pause()
                            dismiss()
                        case "Exit App":
                            exit(0)
                        default:
                            break
                        }
                    }, label: {
                        Text("PlayerGesture")
                    })
                }
            }
            .onReceive(player.publisher(for: \.timeControlStatus)) { status in
                if _slowPath(status != cachedPlayerTimeControlStatus) {
                    if status == .playing {
                        player.rate = Float(playbackSpeed)
                    }
                    cachedPlayerTimeControlStatus = status
                }
            }
            #endif
        }
        .onAppear {
            #if !os(watchOS)
            if didEnterGoodVideo {
                didEnterGoodVideo = false
            }
            #endif
            if !isFinishedInit {
                guard let url = VideoPlaybackURL.parse(videoLink) else {
                    playbackErrorMessage = "播放地址无效，请返回重试或更换解析源。"
                    isPlaybackErrorPresented = true
                    return
                }
                isFinishedInit = true
                
                #if os(watchOS)
                let audioSession = AVAudioSession.sharedInstance()
                do {
                    try audioSession.setCategory(.playback, mode: .moviePlayback, options: [])
                    try audioSession.setActive(true)
                } catch {
                    print("Failed to configure AVAudioSession: \(error)")
                }
                #endif
                
                loadPlayerItem(url: url)
                
                let headers: HTTPHeaders = [
                    "cookie": "SESSDATA=\(sessdata)"
                ]
                
                #if !os(watchOS)
                if isRecordHistory {
                    if !hasReportedInitialPlay {
                        hasReportedInitialPlay = true
                        AF.request("https://api.bilibili.com/x/click-interface/web/heartbeat", method: .post, parameters: ["bvid": videoBvid, "mid": dedeUserID, "type": 3, "dt": 2, "play_type": 2, "csrf": biliJct], headers: headers).response { _ in }
                    }
                    playerTimer?.invalidate()
                    playerTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { _ in
                        let headers: HTTPHeaders = [
                            "cookie": "SESSDATA=\(sessdata)"
                        ]
                        AF.request("https://api.bilibili.com/x/click-interface/web/heartbeat", method: .post, parameters: ["bvid": videoBvid, "mid": dedeUserID, "played_time": Int(player.currentTime().seconds), "type": 3, "dt": 2, "play_type": 0, "csrf": biliJct], headers: headers).response { _ in }
                    }
                }
                #else
                if recordHistoryTime == "play" && !hasReportedInitialPlay {
                    hasReportedInitialPlay = true
                    AF.request("https://api.bilibili.com/x/click-interface/web/heartbeat", method: .post, parameters: ["bvid": videoBvid, "mid": dedeUserID, "type": 3, "dt": 2, "play_type": 2, "csrf": biliJct], headers: headers).response { _ in }
                }
                #endif
                
                if showDanmakus.isEmpty {
                    UpdateDanmaku()
                }
                
                playProgressTimer?.invalidate()
                playProgressTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { _ in
                    guard player.timeControlStatus == .playing else { return }
                    let current = player.currentTime().seconds
                    let duration = player.currentItem?.duration.seconds ?? 0
                    guard current.isFinite, duration.isFinite, duration > 0 else { return }
                    if duration - current > 10 {
                        UserDefaults.standard.set(current, forKey: "\(videoBvid)\(videoCID)PlayTime")
                    } else {
                        UserDefaults.standard.removeObject(forKey: "\(videoBvid)\(videoCID)PlayTime")
                    }
                }
            }
        }
        .onDisappear {
            #if !os(watchOS)
            guard !willBeginFullScreenPresentation else {
                willBeginFullScreenPresentation = false
                return
            }
            if willEnterGoodVideo {
                didEnterGoodVideo = true
                willEnterGoodVideo = false
                player.pause()
                return
            }
            #endif
            playerTimer?.invalidate()
            playerTimer = nil
            playProgressTimer?.invalidate()
            playProgressTimer = nil
            itemStatusCancellable?.cancel()
            itemStatusCancellable = nil
            danmakuRequestID += 1
            player.pause()
            let current = player.currentTime().seconds
            let duration = player.currentItem?.duration.seconds ?? 0
            if current.isFinite && duration.isFinite && duration > 0 {
                if duration - current > 10 {
                    UserDefaults.standard.set(current, forKey: "\(videoBvid)\(videoCID)PlayTime")
                } else {
                    UserDefaults.standard.removeObject(forKey: "\(videoBvid)\(videoCID)PlayTime")
                }
            }
            player.replaceCurrentItem(with: nil)
            streamProxy?.invalidate()
            streamProxy = nil
            isFinishedInit = false
        }
        .onChange(of: videoLink) {
            danmakuRequestID += 1
            guard let url = VideoPlaybackURL.parse(videoLink) else {
                player.pause()
                playbackErrorMessage = "播放地址无效，请返回重试或更换解析源。"
                isPlaybackErrorPresented = true
                return
            }
            isPlaybackErrorPresented = false
            loadPlayerItem(url: url)
            showDanmakus.removeAll()
            danmakuOffset = 0
            UpdateDanmaku()
        }
        .onReceive(player.periodicTimePublisher()) { time in
            let secs = time.seconds
            guard secs.isFinite else { return }
            #if !os(watchOS)
            danmakuOffset = secs * 50
            currentPlayTime = secs
            #endif
            currentTime = secs
        }
        #if !os(watchOS)
        .onChange(of: shouldPause) {
            if shouldPause {
                player.pause()
                shouldPause = false
            }
        }
        #endif
        .alert("无法播放视频", isPresented: $isPlaybackErrorPresented) {
            Button("好", role: .cancel) {}
        } message: {
            Text(playbackErrorMessage)
        }
    }

    private func loadPlayerItem(url: URL) {
        itemStatusCancellable?.cancel()
        streamProxy?.invalidate()
        streamProxy = nil

        let streamHeaders: [String: String] = [
            "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15",
            "Referer": "https://www.bilibili.com/",
            "Origin": "https://www.bilibili.com"
        ]
        let attachAsset: (AVURLAsset) -> Void = { asset in
            let item = AVPlayerItem(asset: asset)
            item.preferredForwardBufferDuration = 10

            itemStatusCancellable = item.publisher(for: \.status)
                .receive(on: DispatchQueue.main)
                .sink { status in
                    if status == .failed {
                        let desc = item.error?.localizedDescription ?? "视频流加载失败，请重试"
                        playbackErrorMessage = desc
                        isPlaybackErrorPresented = true
                    }
                }

            player.replaceCurrentItem(with: item)
            let savedTime = UserDefaults.standard.double(forKey: "\(videoBvid)\(videoCID)PlayTime")
            if savedTime > 1 {
                player.seek(to: CMTime(seconds: savedTime, preferredTimescale: 1))
            }
            player.play()
        }

        #if os(watchOS)
        let proxy = BiliLocalStreamProxy(originalURL: url, headers: streamHeaders)
        streamProxy = proxy
        proxy.start { localURL in
            guard streamProxy === proxy else { return }
            if let localURL {
                attachAsset(AVURLAsset(url: localURL))
            } else {
                attachAsset(AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": streamHeaders]))
            }
        }
        #else
        attachAsset(AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": streamHeaders]))
        #endif
    }
    
    func UpdateDanmaku() {
        danmakuRequestID += 1
        let requestID = danmakuRequestID
        let targetCID = videoCID
        guard targetCID > 0 else { return }
        AF.request("https://api.bilibili.com/x/v1/dm/list.so?oid=\(targetCID)").response { response in
            guard self.danmakuRequestID == requestID, self.videoCID == targetCID else { return }
            guard let respData = response.data else { return }
            DispatchQueue.global(qos: .utility).async {
                guard let danmakus = String(data: respData, encoding: .utf8),
                      danmakus.contains("<d p=\""),
                      let sourceEnd = danmakus.range(of: "</source>"),
                      let endTag = danmakus.range(of: "</i>", range: sourceEnd.upperBound..<danmakus.endIndex) else {
                    return
                }
                let danmakuOnly = danmakus[sourceEnd.upperBound..<endTag.lowerBound]
                let danmakuSpd = danmakuOnly.split(separator: "</d>")
                var parsed = [ParsedDanmaku]()
                parsed.reserveCapacity(min(danmakuSpd.count, 500))
                var idx = 0
                for singleDanmaku in danmakuSpd {
                    guard let pStart = singleDanmaku.range(of: "<d p=\""),
                          let attrEnd = singleDanmaku.range(of: "\">", range: pStart.upperBound..<singleDanmaku.endIndex) else {
                        continue
                    }
                    let attrStr = singleDanmaku[pStart.upperBound..<attrEnd.lowerBound]
                    let parts = attrStr.split(separator: ",")
                    guard parts.count >= 6, parts[5] == "0",
                          let appear = Double(parts[0]),
                          let type = Int(parts[1]),
                          let color = Int(parts[3]) else {
                        continue
                    }
                    let text = String(singleDanmaku[attrEnd.upperBound...])
                    if !text.isEmpty {
                        parsed.append(ParsedDanmaku(id: idx, appear: appear, type: type, color: color, text: text))
                        idx += 1
                    }
                }
                parsed.sort { $0.appear < $1.appear }

                var filtered = [ParsedDanmaku]()
                var lastScrollTime: Double = -10
                var lastTopTime: Double = -10
                var lastBottomTime: Double = -10
                for dm in parsed {
                    if dm.type == 5 {
                        if dm.appear - lastTopTime < 5 { continue }
                        lastTopTime = dm.appear
                    } else if dm.type == 4 {
                        if dm.appear - lastBottomTime < 5 { continue }
                        lastBottomTime = dm.appear
                    } else {
                        if dm.appear - lastScrollTime < 0.8 { continue }
                        lastScrollTime = dm.appear
                    }
                    filtered.append(dm)
                }

                #if os(watchOS)
                let maxCount = 150
                #else
                let maxCount = 400
                #endif
                if filtered.count > maxCount {
                    let step = Double(filtered.count) / Double(maxCount)
                    var sampled = [ParsedDanmaku]()
                    sampled.reserveCapacity(maxCount)
                    for i in 0..<maxCount {
                        sampled.append(filtered[Int(Double(i) * step)])
                    }
                    filtered = sampled
                }

                DispatchQueue.main.async {
                    guard self.danmakuRequestID == requestID, self.videoCID == targetCID else { return }
                    self.showDanmakus = filtered
                }
            }
        }
    }
    
    #if !os(watchOS)
    func willBeginFullScreen(_ playerViewController: AVPlayerViewController, _ coordinator: UIViewControllerTransitionCoordinator) {
        willBeginFullScreenPresentation = true
    }
    func willEndFullScreen(_ playerViewController: AVPlayerViewController, _ coordinator: UIViewControllerTransitionCoordinator) {
        
    }
    
    struct StrokeText: View {
        let text: String
        let width: CGFloat
        let color: Color

        var body: some View {
            ZStack {
                ZStack {
                    Text(text).offset(x: width, y: width)
                    Text(text).offset(x: -width, y: -width)
                    Text(text).offset(x: -width, y: width)
                    Text(text).offset(x: width, y: -width)
                }
                .foregroundColor(color)
                Text(text)
            }
        }
    }
    #endif
}

// Extensions for periodicTimePublisher
extension AVPlayer {
    func periodicTimePublisher(forInterval interval: CMTime = CMTime(seconds: 0.5,
                                                                     preferredTimescale: CMTimeScale(NSEC_PER_SEC))) -> AnyPublisher<CMTime, Never> {
        Publisher(self, forInterval: interval)
            .eraseToAnyPublisher()
    }
}
fileprivate extension AVPlayer {
    private struct Publisher: Combine.Publisher {
        typealias Output = CMTime
        typealias Failure = Never
        
        var player: AVPlayer
        var interval: CMTime
        
        init(_ player: AVPlayer, forInterval interval: CMTime) {
            self.player = player
            self.interval = interval
        }
        
        func receive<S>(subscriber: S) where S: Subscriber, Publisher.Failure == S.Failure, Publisher.Output == S.Input {
            let subscription = CMTime.Subscription(subscriber: subscriber, player: player, forInterval: interval)
            subscriber.receive(subscription: subscription)
        }
    }
}
fileprivate extension CMTime {
    final class Subscription<SubscriberType: Subscriber>: Combine.Subscription where SubscriberType.Input == CMTime, SubscriberType.Failure == Never {
        var player: AVPlayer?
        var observer: Any?
        
        init(subscriber: SubscriberType, player: AVPlayer, forInterval interval: CMTime) {
            self.player = player
            observer = player.addPeriodicTimeObserver(forInterval: interval, queue: nil) { time in
                _ = subscriber.receive(time)
            }
        }
        
        func request(_ demand: Subscribers.Demand) {
            // We do nothing here as we only want to send events when they occur.
            // See, for more info: https://developer.apple.com/documentation/combine/subscribers/demand
        }
        
        func cancel() {
            if let observer = observer {
                player?.removeTimeObserver(observer)
            }
            observer = nil
            player = nil
        }
    }
}
