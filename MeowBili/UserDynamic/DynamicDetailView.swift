//
//
//  DynamicDetailView.swift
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
import DarockFoundation
import SDWebImageSwiftUI

struct DynamicDetailView: View {
    var dynamicDetails: [String: Any?]
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""
    @State private var previewImage: DynamicPreviewImage?
    @State private var isCommentsAvailable = false
    var body: some View {
        let dynType = (dynamicDetails["Type"] as? BiliDynamicType) ?? .text
        let senderID = (dynamicDetails["SenderID"] as? String) ?? ""
        let senderPic = (dynamicDetails["SenderPic"] as? String) ?? ""
        let senderName = (dynamicDetails["SenderName"] as? String) ?? ""
        let sendTimeStr = (dynamicDetails["SendTimeStr"] as? String) ?? ""
        let withText = (dynamicDetails["WithText"] as? String) ?? ""
        let dynamicID = (dynamicDetails["DynamicID"] as? String) ?? ""
        TabView {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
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
                        HStack {
                            LinkDetectText(inputURL: Binding<String>(get: {
                                withText
                            }, set: { _ in }))
                            .font(.system(size: 15))
                            Spacer()
                        }
                    }
                    if let draws = dynamicDetails["Draws"] as? [[String: String]], !draws.isEmpty, dynType != .article {
                        DynamicImagesGrid(draws: draws) { src in
                            previewImage = DynamicPreviewImage(url: src)
                        }
                    }
                    if dynType == .article {
                        if let article = dynamicDetails["Article"] as? [String: String] {
                            DynamicArticleCard(article)
                        }
                    } else if dynType == .video {
                        if let archive = dynamicDetails["Archive"] as? [String: String] {
                            VideoCard(archive)
                        }
                    } else if dynType == .live {
                        if let liveInfo = dynamicDetails["Live"] as? [String: String] {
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
                        if let orig = dynamicDetails["Forward"] as? [String: Any?] {
                            let origType = (orig["Type"] as? BiliDynamicType) ?? .text
                            let origPic = (orig["SenderPic"] as? String) ?? ""
                            let origName = (orig["SenderName"] as? String) ?? ""
                            let origTime = (orig["SendTimeStr"] as? String) ?? ""
                            let origText = (orig["WithText"] as? String) ?? ""
                            VStack(alignment: .leading, spacing: 6) {
                                NavigationLink(destination: { DynamicDetailView(dynamicDetails: orig) }, label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            WebImage(url: URL(string: origPic + "@60w"), options: [.progressiveLoad])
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
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 12)
            }
            .navigationTitle("动态详情")
            .navigationBarTitleDisplayMode(.inline)
            .tag(1)
            .tabItem {
                Label("内容", systemImage: "shippingbox.fill")
            }
            if isCommentsAvailable {
                CommentsView(oid: dynamicID, type: dynType == .draw ? 11 : 17)
                    .navigationTitle("动态评论")
                    .navigationBarTitleDisplayMode(.inline)
                    .tag(2)
                    .tabItem {
                        Label("评论", systemImage: "bubble.left.and.text.bubble.right.fill")
                    }
            }
        }
        .sheet(item: $previewImage) { img in
            ImageViewerView(url: img.url)
        }
        .onAppear {
            guard !dynamicID.isEmpty else { return }
            let headers: HTTPHeaders = [
                "cookie": "SESSDATA=\(sessdata); buvid3=\(globalBuvid3); buvid4=\(globalBuvid4)",
                "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
            ]
            requestJSON("https://api.bilibili.com/x/v2/reply?type=\(dynType == .draw ? 11 : 17)&oid=\(dynamicID)&sort=1&ps=20&pn=1", headers: headers) { respJson, isSuccess in
                if isSuccess {
                    if CheckBApiError(from: respJson, noTip: true) {
                        isCommentsAvailable = true
                    }
                }
            }
        }
    }
}
