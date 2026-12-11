//
//
//  LoginView.swift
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
import DarockUI
import EFQRCode
import Alamofire
import SwiftyJSON
import DarockFoundation
import AuthenticationServices

struct LoginView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""
    //Captcha
    @State private var loginToken = ""
    @State private var challenge = ""
    @State private var gt = ""
    @State private var validate = ""
    @State private var seccode = ""
    @State private var isAuthenticatingCaptcha = false
    //Bili Returns
    @State private var salt = ""
    @State private var publicKey = ""
    //User Input
    @State private var accountInput = ""
    @State private var passwdInput = ""
    //---QR Login---
    @State private var qrImage: CGImage?
    @State private var qrKey = ""
    @State private var isScanned = false
    @State private var qrTimer: Timer?
    
    @State private var smsLoginToken = ""
    
    @State private var countryCode = "86"
    @State private var PhoneFormat = ""
    @State private var displayCC = ""
    
    @State private var userList1: [Any] = []
    @State private var userList2: [Any] = []
    @State private var userList3: [Any] = []
    @State private var userList4: [Any] = []
    @State private var currentStep = 1
    var body: some View {
        TabView {
            //--QR Login--
            #if os(watchOS)
            ScrollView {
                if qrImage != nil {
                    ZStack {
                        VStack {
                            Image(uiImage: UIImage(cgImage: qrImage!))
                                .resizable()
                                .frame(width: 140, height: 140)
                                .blur(radius: isScanned ? 8 : 0)
                            Text("Login.scan")
                                .bold()
                        }
                        if isScanned {
                            Text("Login.scanned")
                                .font(.title2)
                            //.foregroundColor(.white)
                        }
                    }
                } else {
                    ProgressView()
                }
            }
            .tag(0)
            .onAppear {
                userList1 = UserDefaults.standard.array(forKey: "userList1") ?? []
                userList2 = UserDefaults.standard.array(forKey: "userList2") ?? []
                userList3 = UserDefaults.standard.array(forKey: "userList3") ?? []
                userList4 = UserDefaults.standard.array(forKey: "userList4") ?? []
                let headers: HTTPHeaders = [
                    "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                ]
                requestJSON("https://passport.bilibili.com/x/passport-login/web/qrcode/generate", headers: headers) { respJson, isSuccess in
                    if isSuccess {
                        guard let rawUrl = respJson["data"]["url"].string,
                              let rawQrKey = respJson["data"]["qrcode_key"].string else { return }
                        let qrUrl = rawUrl.replacingOccurrences(of: "\\u0026", with: "&")
                        if let image = EFQRCode.generate(for: qrUrl) {
                            qrImage = image
                        }
                        qrKey = rawQrKey
                        Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { timer in
                            qrTimer = timer
                            AF.request("https://passport.bilibili.com/x/passport-login/web/qrcode/poll?qrcode_key=\(qrKey)", headers: headers).response { response in
                        if let data = response.data, let respJson = try? JSON(data: data) {
                            if respJson["data"]["code"].int == 86090 {
                                isScanned = true
                            } else if respJson["data"]["code"].int == 0 {
                                timer.invalidate()
                                guard let setCookie = response.response?.headers.value(for: "Set-Cookie") else { return }
                                let separatedCookies = setCookie.split(separator: ", ")
                                    .compactMap { $0.split(separator: ";").first }
                                guard let duid = separatedCookies.first(where: { $0.hasPrefix("DedeUserID=") }),
                                      let duidMd5 = separatedCookies.first(where: { $0.hasPrefix("DedeUserID__ckMd5=") }),
                                      let sess = separatedCookies.first(where: { $0.hasPrefix("SESSDATA=") }),
                                      let jct = separatedCookies.first(where: { $0.hasPrefix("bili_jct=") }) else { return }
                                dedeUserID = String(duid.dropFirst("DedeUserID=".count))
                                dedeUserID__ckMd5 = String(duidMd5.dropFirst("DedeUserID__ckMd5=".count))
                                sessdata = String(sess.dropFirst("SESSDATA=".count))
                                biliJct = String(jct.dropFirst("bili_jct=".count))
                                userList1.append(dedeUserID)
                                userList2.append(dedeUserID__ckMd5)
                                userList3.append(sessdata)
                                userList4.append(biliJct)
                                UserDefaults.standard.set(userList1, forKey: "userList1")
                                UserDefaults.standard.set(userList2, forKey: "userList2")
                                UserDefaults.standard.set(userList3, forKey: "userList3")
                                UserDefaults.standard.set(userList4, forKey: "userList4")
                                updateBiliTicket(csrf: biliJct)
                                dismiss()
                            }
                        }
                            }
                        }
                    }
                }
            }
            .onDisappear {
                if qrTimer != nil {
                    qrTimer!.invalidate()
                }
            }
            #endif
            //--SMS Login--
            ScrollView {
                VStack {
                    SupportedGroupBox {
                        VStack(alignment: .leading) {
                            Label("Login.step1.title", systemImage: "1.circle")
                                .bold()
                            //  .foregroundStyle(currentStep == 1 ? Color.accentColor : Color.primary)
                                Picker("", selection: $countryCode) {
                                    Text("🇨🇳 中国大陆 86").tag("86")
                                    Text("🇭🇰 中国香港 852").tag("852")
                                    Text("🇲🇴 中国澳门 853").tag("853")
                                    Text("🇹🇼 中国台湾 886").tag("886")
                                    Text("🇺🇸 美国 1").tag("us")
                                    Text("🇧🇪 比利时 32").tag("32")
                                    Text("🇦🇺 澳大利亚 61").tag("61")
                                    Text("🇫🇷 法国 33").tag("33")
                                    Text("🇨🇦 加拿大 1").tag("ca")
                                    Text("🇯🇵 日本 81").tag("81")
                                    Text("🇸🇬 新加坡 65").tag("65")
                                    Text("🇰🇷 韩国 82").tag("82")
                                    Text("🇲🇾 马来西亚 60").tag("60")
                                    Text("🇬🇧 英国 44").tag("44")
                                    Text("🇮🇹 意大利 39").tag("39")
                                    Text("🇩🇪 德国 49").tag("49")
                                    Text("🇷🇺 俄罗斯 7").tag("7")
                                    Text("🇳🇿 新西兰 64").tag("64")
                                    Text("🇼🇫 瓦利斯群岛和富图纳群岛 1681").tag("1681")
                                    Text("🇵🇹 葡萄牙 351").tag("351")
                                    Text("🇵🇼 帕劳 680").tag("680")
                                    Text("🇳🇫 诺福克岛 672").tag("672")
                                    Text("🇳🇴 挪威 47").tag("47")
                                    Text("🇳🇺 纽埃岛 683").tag("683")
                                    Text("🇳🇬 尼日利亚 234").tag("234")
                                    Text("🇳🇪 尼日尔 227").tag("227")
                                    Text("🇳🇮 尼加拉瓜 505").tag("505")
                                    Text("🇳🇵 尼泊尔 977").tag("977")
                                    Text("🇳🇷 瑙鲁 674").tag("674")
                                    Text("🇬🇪 格鲁吉亚 995").tag("995")
                                    Text("🇸🇪 瑞典 46").tag("46")
                                    Text("🇸🇦 沙特阿拉伯 966").tag("966")
                                    Text("🇹🇿 桑给巴尔岛 259").tag("259")
                                    Text("🇸🇨 塞舌尔共和国 248").tag("248")
                                    Text("🇨🇾 塞浦路斯 357").tag("357")
                                    Text("🇸🇳 塞内加尔 221").tag("221")
                                    Text("🇸🇱 塞拉利昂 232").tag("232")
                                    Text("🇼🇸 萨摩亚，东部 684").tag("684")
                                    Text("🇼🇸 萨摩亚，西部 685").tag("685")
                                    Text("🇸🇻 萨尔瓦多 503").tag("503")
                                    Text("🇨🇭 瑞士 41").tag("41")
                                    Text("🇸🇹 圣多美和普林西比 239").tag("239")
                                    Text("🇷🇸 塞尔维亚 381").tag("381")
                                    Text("🇿🇦 南非 27").tag("27")
                                    Text("🇲🇷 毛里塔尼亚 222").tag("222")
                                    Text("🇲🇺 毛里求斯 230").tag("230")
                                    Text("🇲🇭 马歇尔岛 692").tag("692")
                                    Text("🇲🇶 马提尼克岛 596").tag("596")
                                    Text("🇲🇰 马其顿 389").tag("389")
                                    Text("🇲🇵 马里亚纳岛 1670").tag("1670")
                                    Text("🇲🇱 马里 223").tag("223")
                                    Text("🇲🇼 马拉维 265").tag("265")
                                    Text("🇲🇹 马耳他 356").tag("356")
                                    Text("🇲🇻 马尔代夫 960").tag("960")
                                    Text("🇲🇳 蒙古 976").tag("976")
                                    Text("🇲🇸 蒙特塞拉特岛 1664").tag("1664")
                                    Text("🇳🇦 纳米比亚 264").tag("264")
                                    Text("🇲🇽 墨西哥 52").tag("52")
                                    Text("🇲🇿 莫桑比克 258").tag("258")
                                    Text("🇲🇨 摩纳哥 377").tag("377")
                                    Text("🇲🇦 摩洛哥 212").tag("212")
                                    Text("🇲🇩 摩尔多瓦 373").tag("373")
                                    Text("🇲🇲 缅甸 95").tag("95")
                                    Text("🇫🇲 密克罗尼西亚 691").tag("691")
                                    Text("🇵🇪 秘鲁 51").tag("51")
                                    Text("🇧🇩 孟加拉国 880").tag("880")
                                    Text("🇲🇬 马达加斯加 261").tag("261")
                                    Text("🇱🇨 圣卢西亚 1784").tag("1784")
                                    Text("🇨🇱 智利 56").tag("56")
                                    Text("🇯🇲 牙买加 1876").tag("1876")
                                    Text("🇸🇾 叙利亚 963").tag("963")
                                    Text("🇭🇺 匈牙利 36").tag("36")
                                    Text("🇨🇮 科特迪瓦 225").tag("225")
                                    Text("🇬🇷 希腊 30").tag("30")
                                    Text("🇪🇸 西班牙 34").tag("34")
                                    Text("🇺🇿 乌兹别克斯坦 998").tag("998")
                                    Text("🇺🇾 乌拉圭 598").tag("598")
                                    Text("🇺🇦 乌克兰 380").tag("380")
                                    Text("🇺🇬 乌干达 256").tag("256")
                                    Text("🇦🇲 亚美尼亚 374").tag("374")
                                    Text("🇾🇪 也门 967").tag("967")
                                    Text("🇬🇮 直布罗陀 350").tag("350")
                                    Text("🇹🇩 乍得 235").tag("235")
                                    Text("🇿🇲 赞比亚 260").tag("260")
                                    Text("🇻🇳 越南 84").tag("84")
                                    Text("🇯🇴 约旦 962").tag("962")
                                    Text("🇮🇩 印尼 62").tag("62")
                                    Text("🇮🇳 印度 91").tag("91")
                                    Text("🇮🇱 以色列 972").tag("972")
                                    Text("🇮🇷 伊朗 98").tag("98")
                                    Text("🇮🇶 伊拉克 964").tag("964")
                                    Text("🇧🇳 文莱 673").tag("673")
                                    Text("🇻🇪 委内瑞拉 58").tag("58")
                                    Text("🇻🇬 维珍群岛(英属) 1284").tag("1284")
                                    Text("🇹🇭 泰国 66").tag("66")
                                    Text("🇸🇴 索马里 252").tag("252")
                                    Text("🇸🇧 所罗门群岛 677").tag("677")
                                    Text("🇸🇷 苏里南 597").tag("597")
                                    Text("🇸🇩 苏丹 249").tag("249")
                                    Text("🇸🇿 斯威士兰 268").tag("268")
                                    Text("🇸🇮 斯洛文尼亚 386").tag("386")
                                    Text("🇸🇰 斯洛伐克 421").tag("421")
                                    Text("🇱🇰 斯里兰卡 94").tag("94")
                                    Text("🇵🇲 圣皮埃尔和密克隆群岛 508").tag("508")
                                    Text("🇹🇿 坦桑尼亚 255").tag("255")
                                    Text("🇹🇴 汤加 676").tag("676")
                                    Text("🇻🇮 维珍群岛(美属) 1340").tag("1340")
                                    Text("🇻🇺 瓦努阿图 678").tag("678")
                                    Text("🇹🇰 托克劳岛 690").tag("690")
                                    Text("🇹🇲 土库曼斯坦 993").tag("993")
                                    Text("🇹🇷 土耳其 90").tag("90")
                                    Text("🇹🇻 图瓦卢 688").tag("688")
                                    Text("🇹🇳 突尼斯 216").tag("216")
                                    Text("🇦🇨 阿森松岛 247").tag("247")
                                    Text("🇹🇹 特立尼达和多巴哥 1868").tag("1868")
                                    Text("🇹🇨 特克斯和凯科斯 1649").tag("1649")
                                    Text("🇸🇲 圣马力诺 378").tag("378")
                                    Text("🇬🇫 法属圭亚那 594").tag("594")
                                    Text("🇧🇹 不丹 975").tag("975")
                                    Text("🇧🇼 博茨瓦纳 267").tag("267")
                                    Text("🇧🇿 伯利兹 501").tag("501")
                                    Text("🇧🇴 玻利维亚 591").tag("591")
                                    Text("🇵🇱 波兰 48").tag("48")
                                    Text("🇧🇦 波黑 387").tag("387")
                                    Text("🇵🇷 波多黎各 1787").tag("1787")
                                    Text("🇮🇸 冰岛 354").tag("354")
                                    Text("🇧🇯 贝宁 229").tag("229")
                                    Text("🇧🇬 保加利亚 359").tag("359")
                                    Text("🇧🇫 布基纳法索 226").tag("226")
                                    Text("🇧🇮 布隆迪 257").tag("257")
                                    Text("🇵🇫 法属波利尼西亚 689").tag("689")
                                    Text("🇫🇴 法罗岛 298").tag("298")
                                    Text("🇪🇷 厄立特里亚 291").tag("291")
                                    Text("🇪🇨 厄瓜多尔 593").tag("593")
                                    Text("🇩🇲 多米尼加代表 1809").tag("1809")
                                    Text("🇩🇲 多米尼加 1767").tag("1767")
                                    Text("🇹🇬 多哥 228").tag("228")
                                    Text("🇩🇬 迪戈加西亚岛 246").tag("246")
                                    Text("🇩🇰 丹麦 45").tag("45")
                                    Text("🇬🇶 赤道几内亚 240").tag("240")
                                }
#if os(watchOS)
                                .frame(height: 50)
#endif
                            HStack {
//                                Picker("\(phoneCode)", selection: $phoneCode) {
//                                    ForEach(callNations.indices) { codeIndex in
//                                        Text(callNations[codeIndex]).tag(callCodes[codeIndex])
//                                    }
//                                }
                                //Text("86")
                                #if !os(watchOS)
                                TextField("", text: $displayCC).frame(width: 40)
                                #endif
                                TextField("\(PhoneFormat)", text: $accountInput)
                                #if !os(watchOS)
                                    .keyboardType(.phonePad)
                                #endif
                                    .onChange(of: accountInput) {
                                        if !passwdInput.isEmpty {
                                            currentStep = 3
                                        } else if !accountInput.isEmpty {
                                            currentStep = 2
                                        } else {
                                            currentStep = 1
                                        }
                                    }
                                    .onChange(of: countryCode) {
                                        PhoneFormat = phoneFormatter(region: countryCode)
                                        if countryCode == "us" || countryCode == "ca" {
                                            displayCC = "1"
                                        } else {
                                            displayCC = countryCode
                                        }
                                    }
                                    .onChange(of: displayCC) {
                                        if displayCC == "1" {
                                            countryCode = "us"
                                        } else {
                                            countryCode = displayCC
                                        }
                                    }
                            }
                        }
                    }
                    SupportedGroupBox {
                        VStack(alignment: .leading) {
                            Label("Login.step2.title", systemImage: "2.circle")
                                .bold()
                            //  .foregroundStyle(currentStep == 2 ? Color.accentColor : Color.primary)
                            HStack {
                                TextField(validate.isEmpty ? "Login.step2.captcha-first" : "Login.step2.code", text: $passwdInput)
                                    .disabled(validate.isEmpty)
                                #if !os(watchOS)
                                    .keyboardType(.numberPad)
                                #endif
                                    .onChange(of: passwdInput) {
                                        if !passwdInput.isEmpty {
                                            currentStep = 3
                                        } else if !accountInput.isEmpty {
                                            currentStep = 2
                                        } else {
                                            currentStep = 1
                                        }
                                        print(currentStep)
                                    }
                                Button(action: {
                                    let isValidPhone = validatePhoneNumber(num: accountInput, cc: displayCC)
                                    if !accountInput.contains(" ") && isValidPhone {
                                        if validate.isEmpty {
                                            isAuthenticatingCaptcha = true
                                        } else {
                                            let headers: HTTPHeaders = [
                                                "accept": "*/*",
                                                "accept-encoding": "gzip, deflate, br",
                                                "accept-language": "zh-CN,zh;q=0.9",
                                                "Host": "passport.bilibili.com",
                                                "Origin": "https://www.bilibili.com",
                                                "Referer": "https://www.bilibili.com/",
                                                "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15",
                                                "Cookie": "buvid_fp=e651c1a382430ea93631e09474e0b395; buvid3=\(UuidInfoc.gen()); buvid4=buvid4-failed-1"
                                            ]
                                            AF.request("https://passport.bilibili.com/x/passport-login/web/sms/send", method: .post, parameters: BiliSmsCodePost(cid: Int(displayCC) ?? 86, tel: Int(accountInput) ?? 0, token: loginToken, challenge: challenge, validate: validate, seccode: seccode), headers: headers).response { response in
                                                debugPrint(response)
                                                if let _data = response.data,
                                                   let json = try? JSON(data: _data),
                                                   let token = json["data"]["captcha_key"].string {
                                                    smsLoginToken = token
                                                } else {
                                                    tipWithText("获取出错", symbol: "xmark.circle.fill")
                                                }
                                            }
                                        }
                                    } else {
                                        tipWithText("手机号错误", symbol: "xmark.circle.fill")
                                    }
                                }, label: {
                                    if validate.isEmpty {
                                        Text("Login.step2.CAPTCHA")
                                            .foregroundStyle(!validate.isEmpty && accountInput.isEmpty ? Color.secondary : Color.accentColor)
                                    } else if smsLoginToken.isEmpty {
                                        if accountInput.isEmpty {
                                            Text("Login.step2.code.empty")
                                                .foregroundStyle(.secondary)
                                        } else {
                                            Text("Login.step2.code.get")
                                                .foregroundStyle(Color.accentColor)
                                        }
                                    } else {
                                        Text("Login.step2.code.sent")
                                            .foregroundStyle(.secondary)
                                    }
                                })
                                .disabled(
                                    isAuthenticatingCaptcha
                                        || (validate.isEmpty && (gt.isEmpty || challenge.isEmpty || loginToken.isEmpty))
                                        || (!validate.isEmpty && accountInput.isEmpty)
                                )
                            }
                        }
                    }
                    .disabled(currentStep < 2)
                    .foregroundStyle(currentStep >= 2 ? Color.primary : Color.secondary)
                    Button(action: {
                        AF.request("https://passport.bilibili.com/x/passport-login/web/login/sms", method: .post, parameters: BiliLoginPost(cid: Int(displayCC) ?? 86, tel: Int(accountInput) ?? 0, code: Int(passwdInput) ?? 0, captcha_key: smsLoginToken)).response { response in
                            let data = response.data
                            if data != nil {
                                let json = try? JSON(data: data!)
                                debugPrint(json ?? "parse error")
                                if let json, json["code"].int == 0 {
                                    if json["data"]["status"].int == 0 {
                                        if let setCookie = response.response?.headers["Set-Cookie"] {
                                            // Parse DedeUserID
                                            if let duidPart = setCookie.components(separatedBy: "DedeUserID=").last,
                                               let duidEnd = duidPart.firstIndex(of: ";") {
                                                dedeUserID = String(duidPart[duidPart.startIndex..<duidEnd])
                                            }
                                            // Parse DedeUserID__ckMd5
                                            if let duidMd5Part = setCookie.components(separatedBy: "DedeUserID__ckMd5=").last,
                                               let duidMd5End = duidMd5Part.firstIndex(of: ";") {
                                                dedeUserID__ckMd5 = String(duidMd5Part[duidMd5Part.startIndex..<duidMd5End])
                                            }
                                            // Parse SESSDATA (may be at start or later in the string)
                                            if let sessPart = setCookie.components(separatedBy: "SESSDATA=").last,
                                               let sessEnd = sessPart.firstIndex(of: ";") {
                                                sessdata = String(sessPart[sessPart.startIndex..<sessEnd])
                                            }
                                            // Parse bili_jct
                                            if let jctPart = setCookie.components(separatedBy: "bili_jct=").last,
                                               let jctEnd = jctPart.firstIndex(of: ";") {
                                                biliJct = String(jctPart[jctPart.startIndex..<jctEnd])
                                            }
                                        }
                                        updateBiliTicket(csrf: biliJct)
                                        dismiss()
                                    } else if json["data"]["status"].int == 1006 {
                                        
                                    } else if json["data"]["status"].int == 1007 {
                                        
                                    }
                                }
                            }
                        }
                    }, label: {
                        SupportedGroupBox {
                            HStack {
                                Label("Login.step3.title", systemImage: "3.circle")
                                    .bold()
                                    //.foregroundStyle(currentStep == 3 ? Color.accentColor : Color.primary)
                                Spacer()
                                Image(systemName: "arrow.up.right.square")
                            }
                        }
                    })
                    .disabled(currentStep < 3)
                    .foregroundStyle(currentStep >= 3 ? Color.primary : Color.secondary)
                }
            }
            .navigationTitle("Login")
            #if !os(watchOS)
            .padding()
            #endif
            .tag(1)
            .task(id: isAuthenticatingCaptcha) {
                if isAuthenticatingCaptcha {
                    await authenticateCaptcha()
                }
            }
            .onAppear {
                let headers: HTTPHeaders = [
                    "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
                ]
                requestJSON("https://passport.bilibili.com/x/passport-login/captcha?source=main_web", headers: headers) { respJson, isSuccess in
                    if isSuccess {
                        challenge = respJson["data"]["geetest"]["challenge"].string!
                        gt = respJson["data"]["geetest"]["gt"].string!
                        loginToken = respJson["data"]["token"].string!
                    }
                }
                PhoneFormat = phoneFormatter(region: countryCode)
                if countryCode == "us" || countryCode == "ca" {
                    displayCC = "1"
                } else {
                    displayCC = countryCode
                }
                if displayCC == "1" {
                    countryCode = "us"
                } else {
                    countryCode = displayCC
                }
            }
        }
    }
    
    @MainActor
    private func authenticateCaptcha() async {
        defer { isAuthenticatingCaptcha = false }
        var components = URLComponents(string: "https://darock.top/geetest")!
        components.queryItems = [
            .init(name: "gt", value: gt),
            .init(name: "challenge", value: challenge)
        ]
        guard let url = components.url else {
            tipWithText("验证出错，请重试", symbol: "xmark.circle.fill")
            return
        }
        
        do {
            let callbackURL = try await webAuthenticationSession.authenticate(
                using: url,
                callbackURLScheme: "drkbili",
                preferredBrowserSession: .ephemeral
            )
            try Task.checkCancellation()
            guard let callback = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false),
                  callback.scheme == "drkbili",
                  callback.host == "logincap",
                  let query = callback.percentEncodedQuery else {
                tipWithText("验证出错，请重试", symbol: "xmark.circle.fill")
                return
            }
            let values = query.split(separator: "&", omittingEmptySubsequences: false)
            guard values.count == 2,
                  let validation = String(values[0]).removingPercentEncoding,
                  let securityCode = String(values[1]).removingPercentEncoding,
                  !validation.isEmpty, !securityCode.isEmpty else {
                tipWithText("验证出错，请重试", symbol: "xmark.circle.fill")
                return
            }
            validate = validation
            seccode = securityCode
        } catch ASWebAuthenticationSessionError.canceledLogin {
        } catch is CancellationError {
        } catch {
            tipWithText("验证出错，请重试", symbol: "xmark.circle.fill")
        }
    }
    
    struct BiliLoginPost: Codable {
        let cid: Int
        let tel: Int
        let code: Int
        var source: String = "main_web"
        let captcha_key: String
        var keep: Bool = true
    }
    struct BiliSmsCodePost: Codable {
        let cid: Int
        let tel: Int
        var source: String = "main_web"
        let token: String
        let challenge: String
        let validate: String
        let seccode: String
    }
    
    @ViewBuilder
    func SupportedGroupBox(_ content: () -> some View) -> some View {
        #if !os(watchOS)
        GroupBox {
            content()
        }
        #else
        content()
        #endif
    }
}

#Preview {
    LoginView()
}
