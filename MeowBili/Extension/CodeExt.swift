//
//
//  CodeExt.swift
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
import Dynamic
import CryptoKit
import Alamofire
import SwiftyJSON
import Foundation
import AVFoundation
import CommonCrypto
import DarockFoundation

extension String {
    func shorter() -> String {
        let intData = Int(self)
        if intData != nil {
            if intData! >= 10000 {
                let thined = Double(intData!) / 10000.0
                let toThinStr = String(format: "%.1f", thined)
                if toThinStr.hasSuffix(".0") {
                    return String(toThinStr.split(separator: ".")[0]) + " 万"
                } else {
                    return toThinStr + " 万"
                }
            } else {
                return self
            }
        } else {
            Logger().error("转换数据时错误：无法将 String 转为 Int")
            return self
        }
    }
    
    /// MD5加密类型
    enum MD5EncryptType {
        /// 32位小写
        case lowercase32
        /// 32位大写
        case uppercase32
        /// 16位小写
        case lowercase16
        /// 16位大写
        case uppercase16
    }
    /// MD5加密 默认是32位小写加密
    /// - Parameter type: 加密类型
    /// - Returns: 加密字符串
    func DDMD5Encrypt(_ md5Type: MD5EncryptType = .lowercase32) -> String {
        guard self.count > 0 else {
            print("⚠️⚠️⚠️md5加密无效的字符串⚠️⚠️⚠️")
            return ""
        }
        // 1.把待加密的字符串转成char类型数据 因为MD5加密是C语言加密
        let cCharArray = self.cString(using: .utf8)
        // 2.创建一个字符串数组接受MD5的值
        var uint8Array = [UInt8](repeating: 0, count: Int(CC_MD5_DIGEST_LENGTH))
        // 3.计算MD5的值
//      第一个参数:要加密的字符串
//      第二个参数: 获取要加密字符串的长度
//      第三个参数: 接收结果的数组
        CC_MD5(cCharArray, CC_LONG(cCharArray!.count - 1), &uint8Array)
        
        switch md5Type {
            /// 32位小写
        case .lowercase32:
            return uint8Array.reduce("") { $0 + String(format: "%02x", $1) }
            /// 32位大写
        case .uppercase32:
            return uint8Array.reduce("") { $0 + String(format: "%02X", $1) }
            /// 16位小写
        case .lowercase16:
            //let tempStr = uint8Array.reduce("") { $0 + String(format: "%02x", $1)}
            return ""
            //            tempStr.getString(startIndex: 8, endIndex: 24)
            /// 16位大写
        case .uppercase16:
            //let tempStr = uint8Array.reduce("") { $0 + String(format: "%02X", $1)}
            return ""
            //            tempStr.getString(startIndex: 8, endIndex: 24)
        }
    }
}

extension Date {
    /// 获取当前 秒级 时间戳 - 10位
    var timeStamp: Int {
        let timeInterval: TimeInterval = self.timeIntervalSince1970
        let timeStamp = Int(timeInterval)
        return timeStamp
    }

/// 获取当前 毫秒级 时间戳 - 13位
    var milliStamp: String {
        let timeInterval: TimeInterval = self.timeIntervalSince1970
        let millisecond = CLongLong(round(timeInterval*1000))
        return "\(millisecond)"
    }
}


@discardableResult
public func getMemory() -> Float {
    var taskInfo = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info>.size) / 4
    let result: kern_return_t = withUnsafeMutablePointer(to: &taskInfo) {
        $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }
    let usedMb = Float(taskInfo.phys_footprint) / 1048576.0
    let totalMb = Float(ProcessInfo.processInfo.physicalMemory) / 1048576.0
    if result != KERN_SUCCESS {
        #if DEBUG
        debugPrint("Memory used: ? of \(totalMb)")
        #endif
    } else {
        #if DEBUG
        debugPrint("Memory used: \(usedMb) of \(totalMb)")
        #endif
    }
    return usedMb
}

/// 切换时间显示
/// - Parameter b: 是否显示
public func hideDigitalTime(_ b: Bool) {
    let app = Dynamic.PUICApplication.sharedPUICApplication()
    app._setStatusBarTimeHidden(b, animated: true, completion: nil)
}

// MARK: Networking
public func autoRetryRequestApi(_ url: String, headers: HTTPHeaders?, maxReqCount: Int = 10, callback: @escaping (JSON, Bool) -> Void) {
    var retryCount = 0
    DispatchQueue.global().async {
        sigReq(url, headers: headers, maxReqCount: maxReqCount, callback: callback)
    }

    func sigReq(_ url: String, headers: HTTPHeaders?, maxReqCount: Int = 10, callback: @escaping (JSON, Bool) -> Void) {
        requestJSON(url, headers: headers) { respJson, isSuccess in
            if isSuccess {
                if CheckBApiError(from: respJson, noTip: true) { // Requesting succeed
                    callback(respJson, true)
                } else if retryCount < maxReqCount { // Failed but can retry
                    retryCount++
                    sigReq(url, headers: headers, maxReqCount: maxReqCount, callback: callback)
                } else { // Failed and not able to retry, callback json for next level code processing error.
                    callback(respJson, true)
                }
            } else {
                callback(respJson, isSuccess)
            }
        }
    }
}

func biliWbiSign(paramEncoded: String, completion: @escaping (String?) -> Void) {
    guard let query = paramEncoded.base64Decoded() else {
        completion(nil)
        return
    }
    var parameters = [String: String]()
    for pair in query.split(separator: "&") {
        let components = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
        guard components.count == 2 else {
            completion(nil)
            return
        }
        parameters[String(components[0])] = String(components[1])
    }
    biliWbiSign(parameters: parameters, completion: completion)
}

private let wbiKeyCacheLock = NSLock()
private var wbiKeyCache: (imgKey: String, subKey: String, fetchedAt: Date)?

/// WBI keys are valid for a whole day, reusing them avoids a `nav` round trip per request and
/// keeps consecutive signed requests from looking like a burst to the risk control.
private func cachedWbiKeys() -> (imgKey: String, subKey: String)? {
    wbiKeyCacheLock.lock()
    defer { wbiKeyCacheLock.unlock() }
    guard let cache = wbiKeyCache, Date().timeIntervalSince(cache.fetchedAt) < 600 else { return nil }
    return (cache.imgKey, cache.subKey)
}

private func storeWbiKeys(imgKey: String, subKey: String) {
    wbiKeyCacheLock.lock()
    wbiKeyCache = (imgKey, subKey, Date())
    wbiKeyCacheLock.unlock()
}

func biliWbiSign(parameters: [String: String], completion: @escaping (String?) -> Void) {
    if let keys = cachedWbiKeys(),
       let query = biliWbiSignedQuery(parameters: parameters,
                                      imgKey: keys.imgKey,
                                      subKey: keys.subKey,
                                      timestamp: Int(Date().timeIntervalSince1970.rounded())) {
        completion(query)
        return
    }
    let headers: HTTPHeaders = [
        "User-Agent": "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
        "Referer": "https://www.bilibili.com/"
    ]
    requestJSON("https://api.bilibili.com/x/web-interface/nav", headers: headers) { json, isSuccess in
        guard isSuccess,
              let imgURL = json["data"]["wbi_img"]["img_url"].string.flatMap(URL.init(string:)),
              let subURL = json["data"]["wbi_img"]["sub_url"].string.flatMap(URL.init(string:)) else {
            completion(nil)
            return
        }
        storeWbiKeys(imgKey: imgURL.deletingPathExtension().lastPathComponent,
                     subKey: subURL.deletingPathExtension().lastPathComponent)
        completion(biliWbiSignedQuery(
            parameters: parameters,
            imgKey: imgURL.deletingPathExtension().lastPathComponent,
            subKey: subURL.deletingPathExtension().lastPathComponent,
            timestamp: Int(Date().timeIntervalSince1970.rounded())
        ))
    }
}

func biliWbiSignedQuery(
    parameters: [String: String],
    imgKey: String,
    subKey: String,
    timestamp: Int
) -> String? {
    let isValidKey: (String) -> Bool = { key in
        key.utf8.count == 32 && key.utf8.allSatisfy {
            (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0)
        }
    }
    guard isValidKey(imgKey), isValidKey(subKey) else { return nil }
    let mixinKeyEncTab = [
        46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35, 27, 43, 5, 49,
        33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13, 37, 48, 7, 16, 24, 55, 40,
        61, 26, 17, 0, 1, 60, 51, 30, 4, 22, 25, 54, 21, 56, 59, 6, 63, 57, 62, 11,
        36, 20, 34, 44, 52
    ]
    let rawKey = Array((imgKey + subKey).utf8)
    let mixinKey = String(decoding: mixinKeyEncTab.prefix(32).map { rawKey[$0] }, as: UTF8.self)
    let allowedCharacters = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
    var parameters = parameters
    parameters.removeValue(forKey: "w_rid")
    parameters["wts"] = String(timestamp)
    let query = parameters.sorted { $0.key < $1.key }.map { key, value in
        let filteredValue = String(value.filter { !"!'()*".contains($0) })
        let encodedKey = key.addingPercentEncoding(withAllowedCharacters: allowedCharacters)!
        let encodedValue = filteredValue.addingPercentEncoding(withAllowedCharacters: allowedCharacters)!
        return "\(encodedKey)=\(encodedValue)"
    }.joined(separator: "&")
    let signature = Insecure.MD5.hash(data: Data((query + mixinKey).utf8))
        .map { String(format: "%02x", $0) }.joined()
    return query + "&w_rid=\(signature)"
}

// AV & BV ID Convert Logic
fileprivate let XOR_CODE: UInt64 = 23442827791579
fileprivate let MASK_CODE: UInt64 = 2251799813685247
fileprivate let MAX_AID: UInt64 = 1 << 51

fileprivate let data: [UInt8] = [70, 99, 119, 65, 80, 78, 75, 84, 77, 117, 103, 51, 71, 86, 53, 76, 106, 55, 69, 74, 110, 72, 112, 87, 115, 120, 52, 116, 98, 56, 104, 97, 89, 101, 118, 105, 113, 66, 122, 54, 114, 107, 67, 121, 49, 50, 109, 85, 83, 68, 81, 88, 57, 82, 100, 111, 90, 102]

fileprivate let BASE: UInt64 = 58
fileprivate let BV_LEN: Int = 12
fileprivate let PREFIX: String = "BV1"

func av2bv(avid: UInt64) -> String {
    var bytes: [UInt8] = [66, 86, 49, 48, 48, 48, 48, 48, 48, 48, 48, 48]
    var bvIdx = BV_LEN - 1
    var tmp = (MAX_AID | avid) ^ XOR_CODE
    
    while tmp != 0 {
        bytes[bvIdx] = data[Int(tmp % BASE)]
        tmp /= BASE
        bvIdx -= 1
    }
    
    bytes.swapAt(3, 9)
    bytes.swapAt(4, 7)
    
    return String(decoding: bytes, as: UTF8.self)
}

func bv2av(bvid: String) -> UInt64 {
    let fixedBvid: String
    if bvid.hasPrefix("BV") {
        fixedBvid = bvid
    } else {
        fixedBvid = "BV" + bvid
    }
    guard fixedBvid.utf8.count >= 12 else { return 0 }
    var bvidArray = Array(fixedBvid.utf8)
    
    bvidArray.swapAt(3, 9)
    bvidArray.swapAt(4, 7)
    
    let trimmedBvid = String(decoding: bvidArray[3...], as: UTF8.self)
    
    var tmp: UInt64 = 0
    
    for char in trimmedBvid {
        if let idx = data.firstIndex(of: char.utf8.first!) {
            tmp = tmp * BASE + UInt64(idx)
        }
    }
    
    return (tmp & MASK_CODE) ^ XOR_CODE
}

// MARK: Get buvid_fp cookie
enum BuvidFpError: Error {
    case readError
}

struct BuvidFp {
    static func gen(key: String, seed: UInt32) throws -> String {
        let m = try murmur3_x64_128(key: key, seed: seed)
        return String(format: "%016llx%016llx", m.low, m.high)
    }
    
    private static func murmur3_x64_128(key: String, seed: UInt32) throws -> UInt128 {
        let C1: UInt64 = 0x87c3_7b91_1142_53d5
        let C2: UInt64 = 0x4cf5_ad43_2745_937f
        let C3: UInt64 = 0x52dc_e729
        let C4: UInt64 = 0x3849_5ab5
        let R1: UInt32 = 27
        let R2: UInt32 = 31
        let R3: UInt32 = 33
        let M: UInt64 = 5
        
        var h1: UInt64 = UInt64(seed)
        var h2: UInt64 = UInt64(seed)
        var processed: Int = 0
        var index = key.startIndex
        
        var buf = [UInt8](repeating: 0, count: 16)
        
        while index < key.endIndex {
            let remaining = key.distance(from: index, to: key.endIndex)
            let read = min(remaining, 16)
            
            _ = key.withCString { cString in
                // Using withCString to convert the Swift String to a C-style string
                memcpy(&buf, cString + index.utf16Offset(in: key), read)
            }
            
            processed += read
            if read == 16 {
                let k1 = UInt64(bitPattern: Int64(littleEndianBytes: buf[0..<8]))
                let k2 = UInt64(bitPattern: Int64(littleEndianBytes: buf[8..<16]))
                
                h1 ^= k1.multipliedFullWidth(by: C1).high &<< R2
                h1 = h1 &<< R1 &+ h2 &* M &+ C3
                h2 ^= k2.multipliedFullWidth(by: C2).high &<< R3
                h2 = h2 &<< R2 &+ h1 &* M &+ C4
            } else if read == 0 {
                h1 ^= UInt64(processed)
                h2 ^= UInt64(processed)
                h1 = h1 &+ h2
                h2 = h2 &+ h1
                h1 = fmix64(k: h1)
                h2 = fmix64(k: h2)
                h1 = h1 &+ h2
                h2 = h2 &+ h1
                
                let x: UInt128 = UInt128(high: h2, low: h1)
                return x
            } else {
                var k1: UInt64 = 0
                var k2: UInt64 = 0
                
                if read >= 15 { k2 ^= UInt64(buf[14]) &<< 48 }
                if read >= 14 { k2 ^= UInt64(buf[13]) &<< 40 }
                if read >= 13 { k2 ^= UInt64(buf[12]) &<< 32 }
                if read >= 12 { k2 ^= UInt64(buf[11]) &<< 24 }
                if read >= 11 { k2 ^= UInt64(buf[10]) &<< 16 }
                if read >= 10 { k2 ^= UInt64(buf[9]) &<< 8 }
                if read >= 9 {
                    k2 ^= UInt64(buf[8])
                    k2 = k2.multipliedFullWidth(by: C2).high &<< 33
                    k2 = k2.multipliedFullWidth(by: C1).high &<< 32
                    h2 ^= k2
                }
                if read >= 8 { k1 ^= UInt64(buf[7]) &<< 56 }
                if read >= 7 { k1 ^= UInt64(buf[6]) &<< 48 }
                if read >= 6 { k1 ^= UInt64(buf[5]) &<< 40 }
                if read >= 5 { k1 ^= UInt64(buf[4]) &<< 32 }
                if read >= 4 { k1 ^= UInt64(buf[3]) &<< 24 }
                if read >= 3 { k1 ^= UInt64(buf[2]) &<< 16 }
                if read >= 2 { k1 ^= UInt64(buf[1]) &<< 8 }
                if read >= 1 { k1 ^= UInt64(buf[0]) }
                
                k1 = k1.multipliedFullWidth(by: C1).high &<< 31
                k1 = k1.multipliedFullWidth(by: C2).high &<< 32
                h1 ^= k1
            }
            
            index = key.index(index, offsetBy: read)
        }
        
        throw BuvidFpError.readError
    }
    
    private static func fmix64(k: UInt64) -> UInt64 {
        let C1: UInt64 = 0xff51_afd7_ed55_8ccd
        let C2: UInt64 = 0xc4ce_b9fe_1a85_ec53
        let R: UInt32 = 33
        var tmp = k
        tmp ^= tmp &>> R
        tmp = tmp.multipliedFullWidth(by: C1).high
        tmp ^= tmp &>> R
        tmp = tmp.multipliedFullWidth(by: C2).high
        tmp ^= tmp &>> R
        return tmp
    }
}

extension Int64 {
    init(littleEndianBytes bytes: ArraySlice<UInt8>) {
        self = Int64(bitPattern: UInt64(littleEndianBytes: bytes))
    }
}

extension UInt64 {
    init(littleEndianBytes bytes: ArraySlice<UInt8>) {
        var value: UInt64 = 0
        withUnsafeMutableBytes(of: &value) { buffer in
            for (index, byte) in bytes.enumerated() {
                buffer[index] = byte
            }
        }
        self = UInt64(littleEndian: value)
    }
}

struct UInt128 {
    let low: UInt64
    let high: UInt64
    
    init(high: UInt64, low: UInt64) {
        self.high = high
        self.low = low
    }
    
    static func &<< (lhs: UInt128, rhs: UInt64) -> UInt128 {
        if rhs == 0 {
            return lhs
        } else if rhs < 64 {
            return UInt128(high: lhs.high << rhs | lhs.low >> (64 - rhs), low: lhs.low << rhs)
        } else if rhs < 128 {
            return UInt128(high: lhs.low << (rhs - 64), low: 0)
        } else {
            return UInt128(high: 0, low: 0)
        }
    }
}

// MARK: Get _uuid cookie
struct UuidInfoc {
    @_effects(readonly)
    static func gen() -> String {
        let digitMap: [String] = [
            "1", "2", "3", "4", "5", "6", "7", "8", "9", "A", "B", "C", "D", "E", "F", "10"
        ]
        let t = Int64(Date().timeIntervalSince1970 * 1000) % 100_000

        return randomChoice(range: [8, 4, 4, 4, 12], separator: "-", choices: digitMap) + String(format: "%05d", t) + "infoc"
    }
}

func randomChoice(range: [Int], separator: String, choices: [String]) -> String {
    var result = ""

    for r in range {
        for _ in 0..<r {
            let randomIndex = Int.random(in: 0..<choices.count)
            result += choices[randomIndex]
        }
        result += separator
    }

    result.removeLast(separator.count)
    return result
}

// swiftlint:disable colon
public func getBuvid(url: String, callback: @escaping (String, String, String, String) -> Void) {
    let _uuid = UuidInfoc.gen()
    let postParams: [String: Any] = [
        "3064":1, // ptype, mobile => 2, others => 1
        "5062":Date.now.milliStamp, // timestamp
        "03bf":url, // url accessed
        "39c8":"333.1007.fp.risk", // spm_id,
        "34f1":"", // target_url, default empty now
        "d402":"", // screenx, default empty
        "654a":"", // screeny, default empty
        "6e7c":"3440x1440", // browser_resolution, window.innerWidth || document.body && document.body.clientWidth + "x" + window.innerHeight || document.body && document.body.clientHeight
        "3c43":[ // 3c43 => msg
            "2673":1, // hasLiedResolution, window.screen.width < window.screen.availWidth || window.screen.height < window.screen.availHeight
            "5766":24, // colorDepth, window.screen.colorDepth
            "6527":0, // addBehavior, !!window.HTMLElement.prototype.addBehavior, html5 api
            "7003":1, // indexedDb, !!window.indexedDB, html5 api
            "807e":1, // cookieEnabled, navigator.cookieEnabled
            "b8ce":"Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebK…KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36", // ua
            "641c":0, // webdriver, navigator.webdriver, like Selenium
            "07a4":"zh-CN", // language
            "1c57":4, // deviceMemory in GB, navigator.deviceMemory
            "0bd0":4, // hardwareConcurrency, navigator.hardwareConcurrency
            "748e":[
                3440, // window.screen.width
                1440  // window.screen.height
            ], // screenResolution
            "d61f":[
                3440, // window.screen.availWidth
                1440  // window.screen.availHeight
            ], // availableScreenResolution
            "fc9d":-480, // timezoneOffset, (new Date).getTimezoneOffset()
            "6aa9":"Asia/Shanghai", // timezone, (new window.Intl.DateTimeFormat).resolvedOptions().timeZone
            "75b8":1, // sessionStorage, window.sessionStorage, html5 api
            "3b21":1, // localStorage, window.localStorage, html5 api
            "8a1c":0, // openDatabase, window.openDatabase, html5 api
            "d52f":"not available", // cpuClass, navigator.cpuClass
            "adca":"Win32", // platform, navigator.platform
            "80c9":[
                [
                    "PDF Viewer",
                    "Portable Document Format",
                    [
                        [
                            "application/pdf",
                            "pdf"
                        ],
                        [
                            "text/pdf",
                            "pdf"
                        ]
                    ]
                ],
                [
                    "Chrome PDF Viewer",
                    "Portable Document Format",
                    [
                        [
                            "application/pdf",
                            "pdf"
                        ],
                        [
                            "text/pdf",
                            "pdf"
                        ]
                    ]
                ],
                [
                    "Chromium PDF Viewer",
                    "Portable Document Format",
                    [
                        [
                            "application/pdf",
                            "pdf"
                        ],
                        [
                            "text/pdf",
                            "pdf"
                        ]
                    ]
                ],
                [
                    "Microsoft Edge PDF Viewer",
                    "Portable Document Format",
                    [
                        [
                            "application/pdf",
                            "pdf"
                        ],
                        [
                            "text/pdf",
                            "pdf"
                        ]
                    ]
                ],
                [
                    "WebKit built-in PDF",
                    "Portable Document Format",
                    [
                        [
                            "application/pdf",
                            "pdf"
                        ],
                        [
                            "text/pdf",
                            "pdf"
                        ]
                    ]
                ]
            ], // plugins
            "13ab":"mTUAAAAASUVORK5CYII=", // canvas fingerprint
            "bfe9":"aTot0S1jJ7Ws0JC6QkvAL/A4H1PbV+/QA3AAAAAElFTkSuQmCC", // webgl_str
            "a3c1":[], // webgl_params, cab be set to [] if webgl is not supported
            "6bc5":"Broadcom~V3D 4.2", // webglVendorAndRenderer
            "ed31":0, // hasLiedLanguages
            "72bd":0, // hasLiedOs
            "097b":0, // hasLiedBrowser
            "52cd":[
                0, // void 0 !== navigator.maxTouchPoints ? t = navigator.maxTouchPoints : void 0 !== navigator.msMaxTouchPoints && (t = navigator.msMaxTouchPoints);
                0, // document.createEvent("TouchEvent"), if succeed 1 else 0
                0 // "ontouchstart" in window ? 1 : 0
            ], // touch support
            "a658":[
                "Arial",
                "Courier",
                "Courier New",
                "Helvetica",
                "Times",
                "Times New Roman"
            ], // font details. see https://github.com/fingerprintjs/fingerprintjs for implementation details
            "d02f":"124.04347527516074" // audio fingerprint. see https://github.com/fingerprintjs/fingerprintjs for implementation details
        ],
        "54ef":"{\"b_ut\":\"7\",\"home_version\":\"V8\",\"i-wanna-go-back\":\"-1\",\"in_new_ab\":true,\"ab_version\":{\"for_ai_home_version\":\"V8\",\"tianma_banner_inline\":\"CONTROL\",\"enable_web_push\":\"DISABLE\"},\"ab_split_num\":{\"for_ai_home_version\":54,\"tianma_banner_inline\":54,\"enable_web_push\":10}}", // abtest info, embedded in html
        "8b94":"", // refer_url, document.referrer ? encodeURIComponent(document.referrer).substr(0, 1e3) : ""
        "df35":_uuid, // _uuid, set from cookie, generated by client side(algorithm remains unknown)
        "07a4":"zh-CN", // language
        "5f45":0, // laboratory, set from cookie, null if empty, source remains unknown
        "db46":0 // is_selfdef, default 0
    ]
    requestJSON("https://api.bilibili.com/x/frontend/finger/spi") { respJson, isSuccess in
        if isSuccess {
            let buvid3 = respJson["data"]["b_3"].string ?? ""
            let buvid4 = respJson["data"]["b_4"].string ?? ""
            let postHeaders: HTTPHeaders = [
                "cookie": "innersign=0; buvid3=\(buvid3); b_nut=\(Date.now.timeStamp); i-wanna-go-back=-1; b_ut=7; b_lsid=9910433CB_18CF260AB89; _uuid=\(_uuid); enable_web_push=DISABLE; header_theme_version=undefined; home_feed_column=4; browser_resolution=3440-1440; buvid4=\(buvid4); buvid_fp=e651c1a382430ea93631e09474e0b395"
            ]
            AF.request("https://api.bilibili.com/x/internal/gaia-gateway/ExClimbWuzhi", method: .post, parameters: postParams, encoding: JSONEncoding.default, headers: postHeaders).response { response in
                callback(buvid3, buvid4, _uuid, response.debugDescription)
            }
        }
    }
}
// swiftlint:enable colon

private func hmacSHA256(key: String, message: String) -> String? {
    guard let keyData = key.data(using: .utf8), let messageData = message.data(using: .utf8) else {
        return nil
    }
    var hmac = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
    keyData.withUnsafeBytes { keyBytes in
        messageData.withUnsafeBytes { messageBytes in
            CCHmac(CCHmacAlgorithm(kCCHmacAlgSHA256), keyBytes.baseAddress, keyData.count, messageBytes.baseAddress, messageData.count, &hmac)
        }
    }
    let hmacData = Data(hmac)
    return hmacData.map { String(format: "%02hhx", $0) }.joined()
}
func updateBiliTicket(csrf: String) {
    let key = "XgwSnGZ1p"
    let timestamp = Int(Date.now.timeIntervalSince1970)
    let message = "ts\(timestamp)"
    guard let hexSign = hmacSHA256(key: key, message: message) else {
        return
    }
    let url = "https://api.bilibili.com/bapis/bilibili.api.ticket.v1.Ticket/GenWebTicket"
    let headers: HTTPHeaders = [
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36 Edg/120.0.0.0"
    ]
    requestJSON("\(url)?key_id=ec02&hexsign=\(hexSign)&context[ts]=\(timestamp)&csrf=\(csrf)", method: .post, headers: headers) { respJson, isSuccess in
        if isSuccess {
            if let ticket = respJson["data"]["ticket"].string {
                UserDefaults.standard.set(ticket, forKey: "CachedBiliTicket")
            }
        }
    }
}

postfix operator /
extension String? {
    static postfix func / (lhs: String?) -> String {
        lhs ?? "[加载失败]"
    }
}

// MARK: - App Lock

/// Stores only salted hashes of the app lock password / recovery code.
/// The legacy plaintext keys are migrated and removed.
enum AppLock {
    private static let passwordHashKey = "FileLockerPasswordHash"
    private static let saltKey = "FileLockerSalt"
    private static let recoveryCodeHashKey = "FileLockerRecoverCodeHash"

    static var isEnabled: Bool {
        UserDefaults.standard.string(forKey: passwordHashKey) != nil
    }

    static func setPassword(_ password: String, recoveryCode: String) {
        // The legacy lock treated an empty password as "disabled".
        guard !password.isEmpty else { return }
        let salt = UUID().uuidString
        UserDefaults.standard.set(salt, forKey: saltKey)
        UserDefaults.standard.set(hash(normalized(password) + salt), forKey: passwordHashKey)
        UserDefaults.standard.set(hash(normalized(recoveryCode) + salt), forKey: recoveryCodeHashKey)
        UserDefaults.standard.removeObject(forKey: "FileLockerPassword")
        UserDefaults.standard.removeObject(forKey: "FileLockerRecoverCode")
    }

    static func verifyPassword(_ password: String) -> Bool {
        guard let salt = UserDefaults.standard.string(forKey: saltKey),
              let storedHash = UserDefaults.standard.string(forKey: passwordHashKey) else { return false }
        return hash(normalized(password) + salt) == storedHash
    }

    static func verifyRecoveryCode(_ code: String) -> Bool {
        guard let salt = UserDefaults.standard.string(forKey: saltKey),
              let storedHash = UserDefaults.standard.string(forKey: recoveryCodeHashKey) else { return false }
        return hash(normalized(code) + salt) == storedHash
    }

    /// Mirrors the legacy behavior: the lock was enabled iff the saved plaintext
    /// password was non-empty, and passwords compared with `String ==`
    /// (canonical Unicode equivalence).
    static func migrateLegacyIfNeeded() {
        let defaults = UserDefaults.standard
        guard let legacyPassword = defaults.string(forKey: "FileLockerPassword") else { return }
        defer {
            defaults.removeObject(forKey: "FileLockerPassword")
            defaults.removeObject(forKey: "FileLockerRecoverCode")
        }
        // An empty legacy password meant "lock disabled"; never turn it on.
        guard !legacyPassword.isEmpty else { return }
        guard defaults.string(forKey: passwordHashKey) == nil else { return }
        setPassword(legacyPassword, recoveryCode: defaults.string(forKey: "FileLockerRecoverCode") ?? "")
    }

    static func disable() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: passwordHashKey)
        defaults.removeObject(forKey: saltKey)
        defaults.removeObject(forKey: recoveryCodeHashKey)
        defaults.removeObject(forKey: "FileLockerPassword")
        defaults.removeObject(forKey: "FileLockerRecoverCode")
    }

    /// Canonical (NFC) form so canonically equivalent input keeps matching,
    /// like the legacy `String ==` comparison.
    private static func normalized(_ value: String) -> String {
        value.precomposedStringWithCanonicalMapping
    }

    private static func hash(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Saved accounts

private let savedAccountListKeys = ["userList1", "userList2", "userList3", "userList4"]

/// The four saved-account arrays are stored as parallel columns; load them together
/// so every mutation can preserve the "one row per UID" invariant.
private func loadSavedAccountLists() -> [[String]] {
    savedAccountListKeys.map { key in
        UserDefaults.standard.stringArray(forKey: key)
            ?? (UserDefaults.standard.array(forKey: key) as? [String])
            ?? []
    }
}

private func storeSavedAccountLists(_ lists: [[String]]) {
    for (index, key) in savedAccountListKeys.enumerated() where index < lists.count {
        UserDefaults.standard.set(lists[index], forKey: key)
    }
}

/// Adds the account or refreshes the existing row, collapsing any legacy duplicates.
func upsertCurrentAccountInSavedList(id: String, md5: String, sessdata: String, biliJct: String) {
    guard !id.isEmpty else { return }
    var lists = loadSavedAccountLists()
    let values = [id, md5, sessdata, biliJct]
    let matches = lists[0].indices.filter { lists[0][$0] == id }
    if let firstMatch = matches.first {
        for column in lists.indices where firstMatch < lists[column].count {
            lists[column][firstMatch] = values[column]
        }
        for duplicate in matches.dropFirst().reversed() {
            for column in lists.indices where duplicate < lists[column].count {
                lists[column].remove(at: duplicate)
            }
        }
    } else {
        for column in lists.indices {
            lists[column].append(values[column])
        }
    }
    storeSavedAccountLists(lists)
}

/// Removes every saved row for the UID (old versions could store duplicates).
func removeCurrentAccountFromSavedList(_ uid: String) {
    guard !uid.isEmpty else { return }
    var lists = loadSavedAccountLists()
    let removedIndices = Set(lists[0].indices.filter { lists[0][$0] == uid })
    guard !removedIndices.isEmpty else { return }
    for column in lists.indices {
        lists[column] = lists[column].enumerated()
            .filter { !removedIndices.contains($0.offset) }
            .map { $0.element }
    }
    storeSavedAccountLists(lists)
}

/// Constrains a Bilibili image URL to the requested pixel size.
///
/// Bilibili serves originals (up to 1920×1080 covers and 1000+² avatars); decoding
/// them for a 35 pt view burns tens of MB. That alone can cross the watchOS 300 MB
/// jetsam limit, so every remote image is requested at its display size.
func boundedImageURL(_ rawURL: String, width: Int, height: Int? = nil) -> URL? {
    guard !rawURL.isEmpty else { return nil }
    // Respect a size/format suffix the caller already chose.
    guard !rawURL.contains("@") else { return URL(string: rawURL) }
    guard rawURL.contains("hdslb.com") || rawURL.contains("biliimg.com") else {
        return URL(string: rawURL)
    }
    let suffix = height.map { "@\(width)w_\($0)h_1c" } ?? "@\(width)w"
    return URL(string: rawURL + suffix)
}

var appSemanticVersion: String {
    guard let url = Bundle.main.url(forResource: "SemanticVersion", withExtension: "drkdatas"),
          let content = try? String(contentsOf: url),
          let firstLine = content.split(separator: "\n").first else {
        return "Unknown"
    }
    return String(firstLine)
}

var appCurrentChannel: String {
    guard let url = Bundle.main.url(forResource: "CurrentChannel", withExtension: "drkdatac"),
          let content = try? String(contentsOf: url),
          let firstLine = content.split(separator: "\n").first else {
        return "Unknown"
    }
    return String(firstLine)
}
