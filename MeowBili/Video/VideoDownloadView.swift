//
//
//  VideoDownloadView.swift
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

struct VideoDownloadView: View {
    var bvid: String
    var videoDetails: [String: String]
    var isPaged = false
    public static var downloadLink: String?
    public static var downloadCID: Int64?
    @Environment(\.dismiss) private var dismiss
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""

    /// The sheet has exactly three outcomes: preparing, ready to expose the task list,
    /// or failed with a retryable message. Two booleans previously let "not loading"
    /// render as success and left a missing play URL loading forever.
    private enum LoadState: Equatable {
        case loading
        case failed(String)
        case ready
    }

    @State private var loadState: LoadState = .loading
    @State private var hasStarted = false

    var body: some View {
        NavigationStack {
            List {
                switch loadState {
                case .loading:
                    Text("Download.preloading...")
                        .bold()
                case .failed(let message):
                    Section {
                        HStack {
                            Spacer()
                            Label(message, systemImage: "xmark.circle.fill")
                            Spacer()
                        }
                        Button("重试") {
                            startLoading()
                        }
                    }
                case .ready:
                    Section {
                        HStack {
                            Spacer()
                            Label("Download.task-created", systemImage: "checkmark.circle.fill")
                                .bold()
                            Spacer()
                        }
                    }
                    Section {
                        NavigationLink(destination: { DownloadingListView() }, label: {
                            HStack {
                                Text("Download.title")
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .opacity(0.65)
                            }
                        })
                    }
                }
            }
        }
        .onAppear {
            if !hasStarted {
                hasStarted = true
                startLoading()
            }
        }
    }

    private func startLoading() {
        loadState = .loading
        // A preset source means the caller already resolved this exact part. Never
        // re-resolve page 1 here, otherwise the selected part is saved under part 1's
        // CID (or the wrong file name).
        let presetLink = VideoDownloadView.downloadLink
        let presetCID = VideoDownloadView.downloadCID
        VideoDownloadView.downloadLink = nil
        VideoDownloadView.downloadCID = nil
        if let presetLink, !presetLink.isEmpty {
            beginDownload(link: presetLink, cid: presetCID)
            return
        }
        let headers: HTTPHeaders = [
            "cookie": "SESSDATA=\(sessdata)",
            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
        ]
        AF.request("https://api.bilibili.com/x/web-interface/view?bvid=\(bvid)").response { response in
            guard let viewJson = response.data.flatMap({ try? JSON(data: $0) }),
                  let cid = viewJson["data"]["pages"][0]["cid"].int64 else {
                fail("获取视频信息失败")
                return
            }
            AF.request("https://api.bilibili.com/x/player/playurl?platform=html5&bvid=\(bvid)&cid=\(cid)", headers: headers).response { response in
                guard let playJson = response.data.flatMap({ try? JSON(data: $0) }),
                      let link = playJson["data"]["durl"][0]["url"].string,
                      !link.isEmpty else {
                    fail("获取播放地址失败")
                    return
                }
                beginDownload(link: link, cid: cid)
            }
        }
    }

    private func fail(_ message: String) {
        loadState = .failed(message)
        tipWithText(message, symbol: "xmark.circle.fill")
    }

    private func beginDownload(link: String, cid: Int64?) {
        let headers: HTTPHeaders = [
            "accept": "text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.9",
            "accept-encoding": "gzip, deflate, br",
            "accept-language": "zh-CN,zh;q=0.9,en;q=0.8,en-GB;q=0.7,en-US;q=0.6",
            "cookie": "",
            "user-agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/84.0.4147.30 Safari/537.36 Edg/84.0.522.11",
            "sec-fetch-dest": "document",
            "sec-fetch-mode": "navigate",
            "sec-fetch-site": "none",
            "sec-fetch-user": "?1",
            "upgrade-insecure-requests": "1",
            "referer": "https://www.bilibili.com/"
        ]
        // The CID used for the file name is the one this request resolved, not a
        // global that another part selection may have overwritten meanwhile.
        let resolvedCID = String(cid ?? 0)
        let destination: DownloadRequest.Destination = { _, _ in
            let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let fileURL = documentsURL.appendingPathComponent("dlds/\(bvid)\(isPaged ? resolvedCID : "").mp4")

            return (fileURL, [.removePreviousFile, .createIntermediateDirectories])
        }
        downloadingProgressDataList.append((.init(), false))
        let currentDownloadingIndex = downloadingProgressDataList.count - 1
        videoDownloadRequests.append(
            AF.download(link, headers: headers, to: destination)
                .downloadProgress { p in
                    downloadingProgressDataList[currentDownloadingIndex].pts.send(.init(data: .init(progress: p.fractionCompleted, currentSize: p.completedUnitCount, totalSize: p.totalUnitCount), videoDetails: videoDetails))
                }
                .response { r in
                    if r.error == nil, let filePath = r.fileURL?.path {
                        #if DEBUG
                        debugPrint(filePath)
                        #endif
                        #if DEBUG
                        debugPrint(bvid)
                        #endif
                        var detTmp = videoDetails
                        detTmp.updateValue(filePath, forKey: "Path")
                        detTmp.updateValue(String(Date.now.timeIntervalSince1970), forKey: "Time")
                        UserDefaults.standard.set(detTmp, forKey: "\(bvid)\(isPaged ? resolvedCID : "")")
                        downloadingProgressDataList[currentDownloadingIndex].isFinished = true
                    } else {
                        if FileManager.default.fileExists(atPath: NSHomeDirectory() + "/tmp/VideoDownloadResumeData\(currentDownloadingIndex).drkdatav") {
                            try? FileManager.default.removeItem(atPath: NSHomeDirectory() + "/tmp/VideoDownloadResumeData\(currentDownloadingIndex).drkdatav")
                        }
                        try? r.resumeData?.write(to: URL(filePath: NSHomeDirectory() + "/tmp/VideoDownloadResumeData\(currentDownloadingIndex).drkdatav"))
                        var detTmp = videoDetails
                        detTmp.updateValue("\(bvid)\(isPaged ? resolvedCID : "")", forKey: "SetKey")
                        downloadResumeDatas.updateValue(detTmp, forKey: currentDownloadingIndex)
                        failedDownloadTasks.append(currentDownloadingIndex)
                        #if DEBUG
                        debugPrint(r.error as Any)
                        #endif
                    }
                }
        )
        loadState = .ready
    }
}
