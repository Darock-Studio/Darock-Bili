//
//
//  CommentsView.swift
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

import OSLog
import SwiftUI
import DarockUI
import Alamofire
import SwiftyJSON
import DarockFoundation
import SDWebImageSwiftUI
import SDWebImage

struct CommentsView: View {
    var oid: String
    var type: Int = 1
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""
    @State private var id = ""
    @State private var comments = [[String: String]]()
    @State private var sepTexts = [[String]]()
    @State private var emojiUrls = [[String]]()
    @State private var isEmoted = [Bool]()
    @State private var commentReplies = [[[String: String]]]()
    @State private var nowPage = 1
    @State private var isSenderDetailsPresented = [Bool]()
    @State private var isSendCommentPresented = false
    @State private var isNoMore = false
    @State private var isLoadingPage = false
    @State private var didFailLoading = false
    @State private var loadedRpid = Set<String>()
    @State private var presentRepliesGoto = ""
    @State private var presentRepliesRootData = [String: String]()
    @State private var isCommentRepliesPresented = false
    @State private var presentImageItem: String?
    var body: some View {
        ScrollView {
            VStack {
                if comments.count != 0 {
                    ForEach(0...comments.count - 1, id: \.self) { i in
                        VStack {
                            HStack {
                                WebImage(url: boundedImageURL(comments[i]["SenderPic"] ?? "", width: 72, height: 72), options: [.progressiveLoad, .scaleDownLargeImages])
                                    .resizable()
                                    .frame(width: 35, height: 35)
                                    .clipShape(Circle())
                                VStack(alignment: .leading) {
                                    HStack {
                                        Text(comments[i]["Sender"]!)
                                            .font(.system(size: 14, weight: .bold))
                                            .lineLimit(1)
                                    }
                                    Text(comments[i]["IP"]!)
                                        .font(.system(size: 10))
                                        .lineLimit(1)
                                        .opacity(0.6)
                                }
                                .navigationDestination(isPresented: $isSenderDetailsPresented[i], destination: { UserDetailView(uid: comments[i]["SenderID"]!) })
                                Spacer()
                                if comments[i]["IsPinned"] == "true" {
                                    Image(systemName: "pin.fill")
                                        .foregroundStyle(.accent)
                                        .rotationEffect(.degrees(45))
                                }
                            }
                            .onTapGesture {
                                isSenderDetailsPresented[i] = true
                            }
                            HStack {
                                #if !os(watchOS)
                                CopyableView(comments[i]["Text"]!) {
                                    Text(comments[i]["Text"]!)
                                        .font(.system(size: 16, weight: .bold))
                                        .lineLimit((comments[i]["isFull"] ?? "false") == "true" ? 1000 : 8)
                                        .onTapGesture {
                                            comments[i].updateValue((comments[i]["isFull"] ?? "false") == "true" ? "false" : "true", forKey: "isFull")
                                        }
                                }
                                #else
                                Text(comments[i]["Text"]!)
                                    .font(.system(size: 16, weight: .bold))
                                    .lineLimit((comments[i]["isFull"] ?? "false") == "true" ? 1000 : 8)
                                    .onTapGesture {
                                        comments[i].updateValue((comments[i]["isFull"] ?? "false") == "true" ? "false" : "true", forKey: "isFull")
                                    }
                                #endif
                                Spacer()
                            }
                            if !comments[i]["Pictures"]!.isEmpty {
                                let picUrls = comments[i]["Pictures"]!.components(separatedBy: "|")
                                ForEach(0..<picUrls.count, id: \.self) { i in
                                    WebImage(url: boundedImageURL(picUrls[i], width: 240), options: [.progressiveLoad, .scaleDownLargeImages])
                                        .resizable()
                                        .scaledToFill()
                                        .frame(maxHeight: 100)
                                        .clipped()
                                        .cornerRadius(10)
                                        .contentShape(RoundedRectangle(cornerRadius: 10))
                                        .onTapGesture {
                                            presentImageItem = picUrls[i]
                                        }
                                }
                            }
                            if commentReplies[i].count != 0 {
                                VStack {
                                    #if os(watchOS)
                                    // Watch: preview at most two replies; a longer thread ends with
                                    // a total-count jump line instead of the third reply.
                                    ForEach(0..<(min(2, commentReplies[i].count)), id: \.self) { j in
                                        Button(action: {
                                            presentRepliesGoto = commentReplies[i][j]["Rpid"]!
                                            presentRepliesRootData = comments[i]
                                            isCommentRepliesPresented = true
                                        }, label: {
                                            HStack {
                                                Text("\(Text(commentReplies[i][j]["Sender"]! + ":").foregroundColor(.blue)) \(commentReplies[i][j]["Text"]!)")
                                                    .font(.system(size: 12))
                                                    .lineLimit(1)
                                                Spacer()
                                            }
                                        })
                                        .buttonStyle(.plain)
                                    }
                                    let totalReplyCount = Int(comments[i]["ReplyCount"] ?? "") ?? commentReplies[i].count
                                    if totalReplyCount > 3 {
                                        Button(action: {
                                            // Open the whole thread from the root comment, not
                                            // from the first reply.
                                            presentRepliesGoto = ""
                                            presentRepliesRootData = comments[i]
                                            isCommentRepliesPresented = true
                                        }, label: {
                                            HStack {
                                                Text("共\(totalReplyCount)条回复 >")
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundColor(.blue)
                                                Spacer()
                                            }
                                        })
                                        .buttonStyle(.plain)
                                    } else if commentReplies[i].count > 2 {
                                        Button(action: {
                                            presentRepliesGoto = commentReplies[i][2]["Rpid"]!
                                            presentRepliesRootData = comments[i]
                                            isCommentRepliesPresented = true
                                        }, label: {
                                            HStack {
                                                Text("\(Text(commentReplies[i][2]["Sender"]! + ":").foregroundColor(.blue)) \(commentReplies[i][2]["Text"]!)")
                                                    .font(.system(size: 12))
                                                    .lineLimit(1)
                                                Spacer()
                                            }
                                        })
                                        .buttonStyle(.plain)
                                    }
                                    #else
                                    ForEach(0...commentReplies[i].count - 1, id: \.self) { j in
                                        Button(action: {
                                            presentRepliesGoto = commentReplies[i][j]["Rpid"]!
                                            presentRepliesRootData = comments[i]
                                            isCommentRepliesPresented = true
                                        }, label: {
                                            HStack {
                                                Text("\(Text(commentReplies[i][j]["Sender"]! + ":").foregroundColor(.blue)) \(commentReplies[i][j]["Text"]!)")
                                                    .font(.system(size: 12))
                                                    .lineLimit(1)
                                                Spacer()
                                            }
                                        })
                                        .buttonStyle(.plain)
                                    }
                                    #endif
                                }
                                .padding()
                                .wrapIf({ if #available(iOS 26.0, watchOS 26.0, *) { true } else { false } }()) { content in
                                    if #available(iOS 26.0, watchOS 26.0, *) {
                                        content
                                            .glassEffect(in: RoundedRectangle(cornerRadius: 7))
                                    }
                                } else: { content in
                                    content
                                        .background {
                                            RoundedRectangle(cornerRadius: 7)
                                                .foregroundColor(.white)
                                                .opacity(0.5)
                                        }
                                }
                            }
                            HStack {
                                Label(comments[i]["Like"]!, systemImage: comments[i]["UserAction"]! == "1" ? "hand.thumbsup.fill" : "hand.thumbsup")
                                    .font(.system(size: 14))
                                    .foregroundColor(comments[i]["UserAction"]! == "1" ? Color(hex: 0xF889BA) : .white)
                                    .lineLimit(1)
                                    .opacity(comments[i]["UserAction"]! == "1" ? 1 : 0.6)
                                    .onTapGesture {
                                        let headers: HTTPHeaders = [
                                            "cookie": "SESSDATA=\(sessdata)",
                                            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                                        ]
                                        AF.request("https://api.bilibili.com/x/v2/reply/action", method: .post, parameters: BiliCommentLike(type: type, oid: id, rpid: Int64(comments[i]["Rpid"]!)!, action: comments[i]["UserAction"]! == "1" ? 0 : 1, csrf: biliJct), headers: headers).response { response in
                                            #if DEBUG
                                            debugPrint(response)
                                            #endif
                                            comments[i]["UserAction"]! = comments[i]["UserAction"]! == "1" ? "0" : "1"
                                        }
                                    }
                                Label("", systemImage: comments[i]["UserAction"]! == "2" ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                                    .font(.system(size: 14))
                                    .foregroundColor(comments[i]["UserAction"]! == "2" ? Color(hex: 0xF889BA) : .white)
                                    .lineLimit(1)
                                    .opacity(comments[i]["UserAction"]! == "2" ? 1 : 0.6)
                                    .onTapGesture {
                                        let headers: HTTPHeaders = [
                                            "cookie": "SESSDATA=\(sessdata)",
                                            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                                        ]
                                        AF.request("https://api.bilibili.com/x/v2/reply/hate", method: .post, parameters: BiliCommentLike(type: type, oid: id, rpid: Int64(comments[i]["Rpid"]!)!, action: comments[i]["UserAction"]! == "2" ? 0 : 1, csrf: biliJct), headers: headers).response { response in
                                            #if DEBUG
                                            debugPrint(response)
                                            #endif
                                            comments[i]["UserAction"]! = comments[i]["UserAction"]! == "2" ? "0" : "2"
                                        }
                                    }
                                Spacer()
                            }
                            Divider()
                        }
                        .padding(5)
                    }
                    if !isNoMore {
                        Button(action: {
                            ContinueLoadComment()
                        }, label: {
                            Text("Home.more")
                                .bold()
                        })
#if !os(watchOS)
                        .buttonStyle(.borderedProminent)
#endif
                    }
                } else {
                    if didFailLoading {
                        VStack(spacing: 8) {
                            Text("评论加载失败")
                                .font(.system(size: 14))
                                .foregroundColor(.secondary)
                            Button("重试") {
                                ContinueLoadComment()
                            }
                        }
                    } else if isNoMore {
                        Text("什么都木有")
                    } else {
                        ProgressView()
                    }
                }
            }
#if !os(watchOS)
            .padding(.horizontal)
#endif
            #if os(watchOS)
            .navigationDestination(isPresented: $isCommentRepliesPresented, destination: {
                CommentThreadView(avid: id, type: type, goto: presentRepliesGoto, rootData: presentRepliesRootData)
            })
            #else
            .sheet(isPresented: $isCommentRepliesPresented, content: { CommentRepliesView(avid: id, type: type, goto: $presentRepliesGoto, rootData: $presentRepliesRootData) })
            #endif
        }
        .sheet(item: $presentImageItem) { url in
            ImageViewerView(url: url)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: {
                    isSendCommentPresented = true
                }, label: {
                    Image(systemName: "square.and.pencil")
                })
                .sheet(isPresented: $isSendCommentPresented, content: { CommentSendView(oid: oid, type: type) })
            }
        }
        .onAppear {
            if comments.isEmpty && !isLoadingPage {
                ContinueLoadComment()
            }
        }
        .onDisappear {
            #if os(watchOS)
            // Release decoded avatars/pictures before the next heavy page (player).
            SDImageCache.shared.clearMemory()
            #endif
        }
    }
    
    func ContinueLoadComment() {
        guard !isLoadingPage else { return }
        isLoadingPage = true
        didFailLoading = false
        if Int(oid) == nil, type == 1 {
            id = String(bv2av(bvid: oid))
        } else {
            id = oid
        }
        #if DEBUG
        debugPrint(id)
        #endif
        let headers: HTTPHeaders = [
            "cookie": "SESSDATA=\(sessdata);",
            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
        ]
        let requestedPage = nowPage
        requestJSON("https://api.bilibili.com/x/v2/reply?type=\(type)&oid=\(id)&sort=1&ps=20&pn=\(requestedPage)", headers: headers) { respJson, isSuccess in
            DispatchQueue.main.async {
                isLoadingPage = false
                guard isSuccess, CheckBApiError(from: respJson) else {
                    if requestedPage == 1 {
                        didFailLoading = true
                    }
                    Logger().error("There is an error when request comments from Bilibili server")
                    return
                }
                let repliesJson = respJson["data"]["replies"]
                let pageSize = max(respJson["data"]["page"]["size"].int ?? 20, 1)
                let totalCount = respJson["data"]["page"]["count"].int ?? -1

                func makeComment(from reply: JSON, isPinned: Bool) -> [String: String] {
                    var pictures = [String]()
                    for pic in reply["content"]["pictures"].arrayValue {
                        pictures.append(pic["img_src"].string ?? "[加载失败]")
                    }
                    var emoteInfo = ""
                    for (emote, info) in reply["content"]["emote"].dictionaryValue {
                        emoteInfo += "|\(emote)::\(info["url"].stringValue)"
                    }
                    let text: String = reply["content"]["message"].string ?? "[加载失败]"
                    let sender: String = reply["member"]["uname"].string ?? "[加载失败]"
                    let senderPic: String = reply["member"]["avatar"].string ?? "E"
                    let senderID: String = reply["member"]["mid"].string ?? "E"
                    let location: String = reply["reply_control"]["location"].string ?? ""
                    let action: String = String(reply["action"].int ?? 0)
                    let rpid: String = reply["rpid_str"].string ?? "-1"
                    let like: String = String(reply["like"].int ?? -1)
                    let replyCount: String = String(reply["rcount"].int ?? 0)
                    var data: [String: String] = ["Text": text,
                                                  "Sender": sender,
                                                  "SenderPic": senderPic,
                                                  "SenderID": senderID,
                                                  "IP": location,
                                                  "UserAction": action,
                                                  "Rpid": rpid,
                                                  "Like": like,
                                                  "ReplyCount": replyCount,
                                                  "Pictures": pictures.joined(separator: "|"),
                                                  "EmoteInfo": emoteInfo]
                    if isPinned {
                        data.updateValue("true", forKey: "IsPinned")
                    }
                    return data
                }
                func makeReplies(from reply: JSON) -> [[String: String]] {
                    var replies = [[String: String]]()
                    for sigReply in reply["replies"] {
                        let text: String = sigReply.1["content"]["message"].string ?? "[加载失败]"
                        let sender: String = sigReply.1["member"]["uname"].string ?? "[加载失败]"
                        let senderPic: String = sigReply.1["member"]["avatar"].string ?? "E"
                        let senderID: String = sigReply.1["member"]["mid"].string ?? "E"
                        let location: String = sigReply.1["reply_control"]["location"].string ?? ""
                        let action: String = String(sigReply.1["action"].int ?? 0)
                        let rpid: String = String(sigReply.1["rpid"].int ?? -1)
                        let like: String = String(sigReply.1["like"].int ?? -1)
                        replies.append(["Text": text,
                                        "Sender": sender,
                                        "SenderPic": senderPic,
                                        "SenderID": senderID,
                                        "IP": location,
                                        "UserAction": action,
                                        "Rpid": rpid,
                                        "Like": like])
                    }
                    return replies
                }

                var newComments = [[String: String]]()
                var newReplies = [[[String: String]]]()
                var newPresentation = [Bool]()
                // The pinned comment is also included in `data.replies`, keep only the pinned copy.
                let pinnedComment: JSON? = requestedPage == 1 && respJson["data"]["upper"]["top"].null == nil
                    ? respJson["data"]["upper"]["top"] : nil
                let pinnedRpid = pinnedComment?["rpid_str"].string ?? ""
                for reply in repliesJson {
                    let rpid = reply.1["rpid_str"].string ?? "-1"
                    // The same reply can be returned again when new comments shift the pages.
                    guard !loadedRpid.contains(rpid), rpid != pinnedRpid else { continue }
                    loadedRpid.insert(rpid)
                    newComments.append(makeComment(from: reply.1, isPinned: false))
                    newReplies.append(makeReplies(from: reply.1))
                    newPresentation.append(false)
                }
                if let pinnedComment {
                    loadedRpid.insert(pinnedRpid)
                    newComments.insert(makeComment(from: pinnedComment, isPinned: true), at: 0)
                    newReplies.insert(makeReplies(from: pinnedComment), at: 0)
                    newPresentation.insert(false, at: 0)
                }
                comments.append(contentsOf: newComments)
                commentReplies.append(contentsOf: newReplies)
                isSenderDetailsPresented.append(contentsOf: newPresentation)
                nowPage = requestedPage + 1
                if repliesJson.count == 0 || (totalCount > 0 && requestedPage * pageSize >= totalCount) {
                    isNoMore = true
                }
            }
        }
    }
    
    struct CommentRepliesView: View {
        var avid: String
        var type: Int
        @Binding var goto: String
        @Binding var rootData: [String: String]
        @AppStorage("DedeUserID") private var dedeUserID = ""
        @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
        @AppStorage("SESSDATA") private var sessdata = ""
        @AppStorage("bili_jct") private var biliJct = ""
        @State private var replies = [[String: String]]()
        @State private var isSenderDetailsPresented = [Bool]()
        @State private var currentPresentationDetent = PresentationDetent.medium
        var body: some View {
            NavigationStack {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack {
                            if replies.count != 0 {
                                ForEach(0...replies.count - 1, id: \.self) { i in
                                    VStack {
                                        HStack {
                                            WebImage(url: boundedImageURL(replies[i]["SenderPic"] ?? "", width: 72, height: 72), options: [.progressiveLoad, .scaleDownLargeImages])
                                                .resizable()
                                                .frame(width: 35, height: 35)
                                                .clipShape(Circle())
                                            VStack(alignment: .leading) {
                                                HStack {
                                                    Text(replies[i]["Sender"]!)
                                                        .font(.system(size: 14, weight: .bold))
                                                        .lineLimit(1)
                                                }
                                                Text(replies[i]["IP"]!)
                                                    .font(.system(size: 10))
                                                    .lineLimit(1)
                                                    .opacity(0.6)
                                            }
                                            .navigationDestination(isPresented: $isSenderDetailsPresented[i], destination: { UserDetailView(uid: replies[i]["SenderID"]!) })
                                            Spacer()
                                        }
                                        .onTapGesture {
                                            isSenderDetailsPresented[i] = true
                                            currentPresentationDetent = .large
                                        }
                                        HStack {
                                            //                            Text({ () -> String in
                                            //                                var showText = comments[i]["Text"]!
                                            //                                if comments[i]["Text"]!.contains("[") && comments[i]["Text"]!.contains("]") {
                                            //                                    var emojiNames = [String]()
                                            //                                    let textSpd = comments[i]["Text"]!.split(separator: "[")
                                            //                                    for text in textSpd {
                                            //                                        emojiNames.append(String(text.split(separator: "]")[0]))
                                            //                                    }
                                            //                                    var emojiLinks = [String]()
                                            //                                    for name in emojiNames {
                                            //                                        emojiLinks.append(biliEmojiDictionary[name] ?? name)
                                            //                                    }
                                            //                                    for i in 0...emojiLinks.count - 1 {
                                            //                                        showText = showText.replacingOccurrences(of: "[\(emojiNames[i])]", with: "\(AsyncImage(url: URL(string: emojiLinks[i])))")
                                            //                                    }
                                            //                                }
                                            //                                return showText
                                            //                            }())
                                            Text(replies[i]["Text"]!)
                                                .font(.system(size: 16, weight: .bold))
                                                .lineLimit((replies[i]["isFull"] ?? "false") == "true" ? 1000 : 8)
                                                .onTapGesture {
                                                    replies[i].updateValue((replies[i]["isFull"] ?? "false") == "true" ? "false" : "true", forKey: "isFull")
                                                }
                                            Spacer()
                                        }
                                        HStack {
                                            Label(replies[i]["Like"]!, systemImage: replies[i]["UserAction"]! == "1" ? "hand.thumbsup.fill" : "hand.thumbsup")
                                                .font(.system(size: 14))
                                                .foregroundColor(replies[i]["UserAction"]! == "1" ? Color(hex: 0xF889BA) : .white)
                                                .lineLimit(1)
                                                .opacity(replies[i]["UserAction"]! == "1" ? 1 : 0.6)
                                                .onTapGesture {
                                                    let headers: HTTPHeaders = [
                                                        "cookie": "SESSDATA=\(sessdata)",
                                                        "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                                                    ]
                                                    AF.request("https://api.bilibili.com/x/v2/reply/action", method: .post, parameters: BiliCommentLike(type: type, oid: avid, rpid: Int64(replies[i]["Rpid"]!)!, action: replies[i]["UserAction"]! == "1" ? 0 : 1, csrf: biliJct), headers: headers).response { response in
                                                        #if DEBUG
                                                        debugPrint(response)
                                                        #endif
                                                        replies[i]["UserAction"]! = replies[i]["UserAction"]! == "1" ? "0" : "1"
                                                    }
                                                }
                                            Label("", systemImage: replies[i]["UserAction"]! == "2" ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                                                .font(.system(size: 14))
                                                .foregroundColor(replies[i]["UserAction"]! == "2" ? Color(hex: 0xF889BA) : .white)
                                                .lineLimit(1)
                                                .opacity(replies[i]["UserAction"]! == "2" ? 1 : 0.6)
                                                .onTapGesture {
                                                    let headers: HTTPHeaders = [
                                                        "cookie": "SESSDATA=\(sessdata)",
                                                        "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                                                    ]
                                                    AF.request("https://api.bilibili.com/x/v2/reply/hate", method: .post, parameters: BiliCommentLike(type: type, oid: avid, rpid: Int64(replies[i]["Rpid"]!)!, action: replies[i]["UserAction"]! == "2" ? 0 : 1, csrf: biliJct), headers: headers).response { response in
                                                        #if DEBUG
                                                        debugPrint(response)
                                                        #endif
                                                        replies[i]["UserAction"]! = replies[i]["UserAction"]! == "2" ? "0" : "2"
                                                    }
                                                }
                                            Spacer()
                                        }
                                        Divider()
                                    }
                                    .id(replies[i]["Rpid"]!)
                                    .padding(5)
                                }
                            } else {
                                ProgressView()
                            }
                        }
                    }
                    .onAppear {
                        let headers: HTTPHeaders = [
                            "cookie": "SESSDATA=\(sessdata);",
                            "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                        ]
                        #if DEBUG
                        debugPrint("https://api.bilibili.com/x/v2/reply/reply?type=\(type)&oid=\(avid)&root=\(rootData["Rpid"]!)")
                        #endif
                        requestJSON("https://api.bilibili.com/x/v2/reply/reply?type=\(type)&oid=\(avid)&root=\(rootData["Rpid"]!)", headers: headers) { respJson, isSuccess in
                            if isSuccess {
                                #if DEBUG
                                debugPrint(respJson)
                                #endif
                                if !CheckBApiError(from: respJson) { return }
                                for reply in respJson["data"]["replies"] {
                                    isSenderDetailsPresented.append(false)
                                    var emoteInfo = ""
                                    for (emote, info) in reply.1["content"]["emote"].dictionaryValue {
                                        emoteInfo += "|\(emote)::\(info["url"].stringValue)"
                                    }
                                    replies.append(["Text": reply.1["content"]["message"].string ?? "[加载失败]", "Sender": reply.1["member"]["uname"].string ?? "[加载失败]", "SenderPic": reply.1["member"]["avatar"].string ?? "E", "SenderID": reply.1["member"]["mid"].string ?? "E", "IP": reply.1["reply_control"]["location"].string ?? "", "UserAction": String(reply.1["action"].int ?? 0), "Rpid": reply.1["rpid_str"].string ?? "-1", "Like": String(reply.1["like"].int ?? -1), "EmoteInfo": emoteInfo])
                                }
                            }
                        }
                        
                        proxy.scrollTo(goto, anchor: .top)
                    }
                }
                .navigationTitle("评论回复")
            }
            .presentationDetents([.medium, .large], selection: $currentPresentationDetent)
        }
    }

    #if os(watchOS)
    /// Watch comment thread page: the root comment sits at the top and the replies
    /// below carry an accent connector line marking the hierarchy. Replaces the
    /// replies sheet on watch.
    struct CommentThreadView: View {
        var avid: String
        var type: Int
        var goto: String
        @AppStorage("DedeUserID") private var dedeUserID = ""
        @AppStorage("SESSDATA") private var sessdata = ""
        @AppStorage("bili_jct") private var biliJct = ""
        @State private var root: [String: String]
        @State private var rootLikeState: String
        @State private var replies = [[String: String]]()
        @State private var isSenderDetailsPresented = [Bool]()
        @State private var isRootSenderPresented = false
        @State private var presentImageItem: String?
        @State private var nextPage = 1
        @State private var totalReplies = -1
        @State private var isLoadingReplies = false
        @State private var loadedReplyIDs = Set<String>()
        @State private var didFailLoading = false

        init(avid: String, type: Int, goto: String, rootData: [String: String]) {
            self.avid = avid
            self.type = type
            self.goto = goto
            _root = State(initialValue: rootData)
            _rootLikeState = State(initialValue: rootData["UserAction"] ?? "0")
        }

        var body: some View {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                WebImage(url: boundedImageURL(root["SenderPic"] ?? "", width: 72, height: 72), options: [.progressiveLoad, .scaleDownLargeImages])
                                    .resizable()
                                    .frame(width: 35, height: 35)
                                    .clipShape(Circle())
                                VStack(alignment: .leading) {
                                    Text(root["Sender"] ?? "")
                                        .font(.system(size: 14, weight: .bold))
                                        .lineLimit(1)
                                    Text(root["IP"] ?? "")
                                        .font(.system(size: 10))
                                        .lineLimit(1)
                                        .opacity(0.6)
                                }
                                Spacer()
                            }
                            .onTapGesture {
                                isRootSenderPresented = true
                            }
                            HStack {
                                Text(root["Text"] ?? "")
                                    .font(.system(size: 16, weight: .bold))
                                    .lineLimit((root["isFull"] ?? "false") == "true" ? 1000 : 8)
                                Spacer()
                            }
                            .onTapGesture {
                                root.updateValue((root["isFull"] ?? "false") == "true" ? "false" : "true", forKey: "isFull")
                            }
                            if !(root["Pictures"] ?? "").isEmpty {
                                let picUrls = root["Pictures"]!.components(separatedBy: "|")
                                ForEach(0..<picUrls.count, id: \.self) { i in
                                    WebImage(url: boundedImageURL(picUrls[i], width: 240), options: [.progressiveLoad, .scaleDownLargeImages])
                                        .resizable()
                                        .scaledToFill()
                                        .frame(maxHeight: 100)
                                        .clipped()
                                        .cornerRadius(10)
                                        .contentShape(RoundedRectangle(cornerRadius: 10))
                                        .onTapGesture {
                                            presentImageItem = picUrls[i]
                                        }
                                }
                            }
                            HStack {
                                Label(root["Like"] ?? "0", systemImage: rootLikeState == "1" ? "hand.thumbsup.fill" : "hand.thumbsup")
                                    .font(.system(size: 14))
                                    .foregroundColor(rootLikeState == "1" ? Color(hex: 0xF889BA) : .white)
                                    .lineLimit(1)
                                    .opacity(rootLikeState == "1" ? 1 : 0.6)
                                    .onTapGesture {
                                        let wasLiked = rootLikeState == "1"
                                        performLike(rpid: root["Rpid"] ?? "0", currentState: wasLiked ? "1" : "0") { success in
                                            guard success else {
                                                tipWithText("点赞失败", symbol: "xmark.circle.fill")
                                                return
                                            }
                                            rootLikeState = wasLiked ? "0" : "1"
                                            if let count = Int(root["Like"] ?? "") {
                                                root["Like"] = String(max(0, count + (wasLiked ? -1 : 1)))
                                            }
                                        }
                                    }
                                Spacer()
                            }
                        }
                        .padding(5)
                        .navigationDestination(isPresented: $isRootSenderPresented, destination: { UserDetailView(uid: root["SenderID"] ?? "") })
                        Divider()
                        if replies.isEmpty {
                            if didFailLoading {
                                VStack(spacing: 8) {
                                    Text("评论加载失败")
                                        .font(.system(size: 14))
                                        .foregroundColor(.secondary)
                                    Button("重试") {
                                        loadReplies(page: 1, proxy: proxy)
                                    }
                                }
                                .padding(5)
                            } else {
                                ProgressView()
                                    .padding(5)
                            }
                        } else {
                            // One continuous connector line runs alongside every reply row.
                            HStack(alignment: .top, spacing: 8) {
                                Rectangle()
                                    .fill(Color.gray.opacity(0.5))
                                    .frame(width: 2)
                                    .padding(.top, 6)
                                VStack(spacing: 0) {
                                    ForEach(0...replies.count - 1, id: \.self) { i in
                                        replyRow(i)
                                            .id(replies[i]["Rpid"]!)
                                    }
                                }
                            }
                            .padding(.leading, 6)
                            if replies.count < totalReplies {
                                Button(action: {
                                    loadReplies(page: nextPage, proxy: proxy)
                                }, label: {
                                    if isLoadingReplies {
                                        ProgressView()
                                    } else {
                                        Text("Home.more")
                                            .bold()
                                    }
                                })
                                .disabled(isLoadingReplies)
                            }
                        }
                    }
                    .padding(5)
                    .onAppear {
                        guard replies.isEmpty, !isLoadingReplies else { return }
                        loadReplies(page: 1, proxy: proxy)
                    }
                }
                .navigationTitle("评论详情")
            }
            .sheet(item: $presentImageItem) { url in
                ImageViewerView(url: url)
            }
        }

        func loadReplies(page: Int, proxy: ScrollViewProxy) {
            guard !isLoadingReplies else { return }
            isLoadingReplies = true
            didFailLoading = false
            let headers: HTTPHeaders = [
                "cookie": "SESSDATA=\(sessdata);",
                "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
            ]
            requestJSON("https://api.bilibili.com/x/v2/reply/reply?type=\(type)&oid=\(avid)&root=\(root["Rpid"] ?? "0")&pn=\(page)&ps=20", headers: headers) { respJson, isSuccess in
                DispatchQueue.main.async {
                    isLoadingReplies = false
                    guard isSuccess, CheckBApiError(from: respJson) else {
                        if replies.isEmpty {
                            didFailLoading = true
                        }
                        return
                    }
                    let pageData = respJson["data"]["page"]
                    if let count = pageData["count"].int {
                        totalReplies = count
                    }
                    let pageReplies = respJson["data"]["replies"].arrayValue
                    for reply in pageReplies {
                        let rpid = reply["rpid_str"].string ?? "-1"
                        guard rpid != "-1", !loadedReplyIDs.contains(rpid) else { continue }
                        loadedReplyIDs.insert(rpid)
                        appendReply(reply)
                    }
                    nextPage = page + 1
                    // An empty page means the thread has no more replies even when the
                    // reported total is stale; never offer a button that loads nothing.
                    if pageReplies.isEmpty || totalReplies < replies.count {
                        totalReplies = replies.count
                    }
                    if page == 1, goto.isEmpty == false {
                        proxy.scrollTo(goto, anchor: .top)
                    }
                }
            }
        }

        func appendReply(_ reply: JSON) {
            isSenderDetailsPresented.append(false)
            var emoteInfo = ""
            for (emote, info) in reply["content"]["emote"].dictionaryValue {
                emoteInfo += "|\(emote)::\(info["url"].stringValue)"
            }
            replies.append(["Text": reply["content"]["message"].string ?? "[加载失败]",
                            "Sender": reply["member"]["uname"].string ?? "[加载失败]",
                            "SenderPic": reply["member"]["avatar"].string ?? "E",
                            "SenderID": String(reply["member"]["mid"].int ?? -1),
                            "IP": reply["reply_control"]["location"].string ?? "",
                            "UserAction": String(reply["action"].int ?? 0),
                            "Rpid": reply["rpid_str"].string ?? "-1",
                            "Like": String(reply["like"].int ?? -1),
                            "EmoteInfo": emoteInfo])
        }

        /// Sends the like/unlike request and reports success only after the network call
        /// succeeded and the server acknowledged it with code 0.
        func performLike(rpid: String, currentState: String, completion: @escaping (Bool) -> Void) {
            guard let rpidValue = Int64(rpid) else {
                completion(false)
                return
            }
            let headers: HTTPHeaders = [
                "cookie": "SESSDATA=\(sessdata)",
                "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
            ]
            AF.request("https://api.bilibili.com/x/v2/reply/action", method: .post, parameters: BiliCommentLike(type: type, oid: avid, rpid: rpidValue, action: currentState == "1" ? 0 : 1, csrf: biliJct), headers: headers).response { response in
                var succeeded = false
                if response.error == nil, let data = response.data, let json = try? JSON(data: data) {
                    succeeded = json["code"].int == 0
                }
                DispatchQueue.main.async {
                    completion(succeeded)
                }
            }
        }

        @ViewBuilder
        func replyRow(_ i: Int) -> some View {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    WebImage(url: boundedImageURL(replies[i]["SenderPic"] ?? "", width: 72, height: 72), options: [.progressiveLoad, .scaleDownLargeImages])
                        .resizable()
                        .frame(width: 35, height: 35)
                        .clipShape(Circle())
                    VStack(alignment: .leading) {
                        Text(replies[i]["Sender"]!)
                            .font(.system(size: 14, weight: .bold))
                            .lineLimit(1)
                        Text(replies[i]["IP"]!)
                            .font(.system(size: 10))
                            .lineLimit(1)
                            .opacity(0.6)
                    }
                    .navigationDestination(isPresented: $isSenderDetailsPresented[i], destination: { UserDetailView(uid: replies[i]["SenderID"]!) })
                    Spacer()
                }
                .onTapGesture {
                    isSenderDetailsPresented[i] = true
                }
                HStack {
                    Text(replies[i]["Text"]!)
                        .font(.system(size: 16, weight: .bold))
                        .lineLimit((replies[i]["isFull"] ?? "false") == "true" ? 1000 : 8)
                        .onTapGesture {
                            replies[i].updateValue((replies[i]["isFull"] ?? "false") == "true" ? "false" : "true", forKey: "isFull")
                        }
                    Spacer()
                }
                HStack {
                    Label(replies[i]["Like"]!, systemImage: replies[i]["UserAction"]! == "1" ? "hand.thumbsup.fill" : "hand.thumbsup")
                        .font(.system(size: 14))
                        .foregroundColor(replies[i]["UserAction"]! == "1" ? Color(hex: 0xF889BA) : .white)
                        .lineLimit(1)
                        .opacity(replies[i]["UserAction"]! == "1" ? 1 : 0.6)
                        .onTapGesture {
                            let wasLiked = replies[i]["UserAction"] == "1"
                            performLike(rpid: replies[i]["Rpid"]!, currentState: wasLiked ? "1" : "0") { success in
                                guard success else {
                                    tipWithText("点赞失败", symbol: "xmark.circle.fill")
                                    return
                                }
                                replies[i]["UserAction"] = wasLiked ? "0" : "1"
                                if let count = Int(replies[i]["Like"] ?? "") {
                                    replies[i]["Like"] = String(max(0, count + (wasLiked ? -1 : 1)))
                                }
                            }
                        }
                    Spacer()
                }
                Divider()
            }
            .padding(5)
        }
    }
    #endif

    struct CommentSendView: View {
        var oid: String
        var type: Int
        @Environment(\.dismiss) private var dismiss
        @AppStorage("DedeUserID") private var dedeUserID = ""
        @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
        @AppStorage("SESSDATA") private var sessdata = ""
        @AppStorage("bili_jct") private var biliJct = ""
        @State private var sendCommentCache = ""
        @State private var isSendingComment = false
        @State private var id = ""
        var body: some View {
            NavigationStack {
                VStack {
                    if !isSendingComment {
                        TextField("Comment.send", text: $sendCommentCache) {
                            if sendCommentCache != "" {
                                let headers: HTTPHeaders = [
                                    "cookie": "SESSDATA=\(sessdata)",
                                    "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                                ]
                                AF.request("https://api.bilibili.com/x/v2/reply/add", method: .post, parameters: BiliSubmitComment(type: type, oid: id, message: sendCommentCache, csrf: biliJct), headers: headers).response { response in
                                    sendCommentCache = ""
                                    #if DEBUG
                                    debugPrint(response)
                                    #endif
                                    isSendingComment = false
                                    dismiss()
                                }
                            }
                        }
                        #if !os(watchOS)
                            .textFieldStyle(.roundedBorder)
                        #endif
                            .submitLabel(.send)
                        Spacer()
                    } else {
                        ProgressView()
                    }
                }
                .navigationTitle("发送评论")
                .padding(.horizontal)
            }
            .onAppear {
                if Int(oid) == nil, type == 1 {
                    id = String(bv2av(bvid: oid))
                } else {
                    id = oid
                }
                #if DEBUG
                debugPrint(id)
                #endif
            }
        }
    }
}

struct BiliCommentLike: Codable {
    var type: Int
    let oid: String
    let rpid: Int64
    let action: Int
    let csrf: String
}

struct BiliSubmitComment: Codable {
    var type: Int
    let oid: String
    var root: Int?
    var parent: Int?
    let message: String
    let csrf: String
}

struct CommentsView_Previews: PreviewProvider {
    static var previews: some View {
        CommentsView(oid: "1tV4y1379v")
    }
}
