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
    @State private var dynamics = [[String: Any?]]()
    @State private var seenDynamicIDs = Set<String>()
    @State private var isLoaded = false
    @State private var lastDynamicID = ""
    @State private var isLoadingNew = false
    @State private var loadGeneration = 0
    @State private var previewImage: DynamicPreviewImage?
    var body: some View {
        WatchFixedScroll {
            Section {
                ForEach(0..<dynamics.count, id: \.self) { i in
                    let item = dynamics[i]
                    let dynType = (item["Type"] as? BiliDynamicType) ?? .text
                    let withText = (item["WithText"] as? String) ?? ""
                    VStack(alignment: .leading, spacing: 6) {
                        if withText != "" {
                            NavigationLink(destination: { DynamicDetailView(dynamicDetails: item) }, label: {
                                HStack {
                                    LinkDetectText(inputURL: Binding<String>(get: {
                                        withText
                                    }, set: { _ in }))
                                    .font(.system(size: 15))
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
                                let origText = (orig["WithText"] as? String) ?? ""
                                VStack(alignment: .leading, spacing: 6) {
                                    NavigationLink(destination: { DynamicDetailView(dynamicDetails: orig) }, label: {
                                        if origText != "" {
                                            HStack {
                                                Text(origText)
                                                    .font(.system(size: 14))
                                                    .lineLimit(5)
                                                    .multilineTextAlignment(.leading)
                                                Spacer()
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
            }
            Section {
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
            }
        }
        .navigationTitle("Moments")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $previewImage) { img in
            ImageViewerView(url: img.url)
        }
        .refreshable {
            loadGeneration += 1
            lastDynamicID = ""
            seenDynamicIDs.removeAll()
            dynamics.removeAll()
            isLoadingNew = false
            ContinueLoadDynamic(force: true)
        }
        .onAppear {
            if !isLoaded {
                ContinueLoadDynamic()
                isLoaded = true
            }
        }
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
            "Referer": "https://space.bilibili.com/\(uid)/dynamic",
            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
        ]
        let offsetParam = lastDynamicID.isEmpty ? "" : "&offset=\(lastDynamicID)"
        requestJSON("https://api.bilibili.com/x/polymer/web-dynamic/v1/feed/space?host_mid=\(uid)\(offsetParam)&features=itemOpusStyle", headers: headers) { respJson, isSuccess in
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
                } else if let lastId = dynamics.last?["DynamicID"] as? String, !lastId.isEmpty {
                    lastDynamicID = lastId
                }
            }
        }
    }
    @ViewBuilder
    func WatchFixedScroll(@ViewBuilder _ content: () -> some View) -> some View {
        #if os(watchOS)
        content()
        #else
        ScrollView {
            LazyVStack {
                content()
            }
            .padding()
        }
        #endif
    }
}
