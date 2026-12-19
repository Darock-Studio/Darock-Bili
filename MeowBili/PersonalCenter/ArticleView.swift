//
//
//  ArticleView.swift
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
import Alamofire
import SwiftSoup
import DarockFoundation
#if !os(watchOS)
import WebKit
#endif

#if !os(watchOS)
struct ArticleView: View {
    var cvid: String
    var body: some View {
        WebView(url: URL(string: "https://www.bilibili.com/read/cv\(cvid)")!)
    }
}

struct ArticleView_Previews: PreviewProvider {
    static var previews: some View {
        ArticleView(cvid: "24554473")
    }
}
#endif

#if os(watchOS)
struct ArticleView: View {
    var cvid: String
    @State private var title = ""
    @State private var content = ""
    var body: some View {
        ScrollView {
            VStack {
                Text(content)
            }
            
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .onAppear {
            requestString("https://www.bilibili.com/read/cv\(cvid)") { respStr, isSuccess in
                if isSuccess {
                    do {
                        let doc: Document = try SwiftSoup.parse(respStr)
                        let ps = try doc.select("p")
                        for i in 0..<ps.count {
                            if i == 0 {
                                title = try ps[i].text()
                            } else {
                                content += "\(try ps[i].text())\n\n"
                            }
                        }
                    } catch {
                        #if DEBUG
                        debugPrint(error)
                        #endif
                        
                    }
                }
            }
        }
    }
}
#endif
