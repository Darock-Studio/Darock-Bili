//
//
//  SkinDownloadView.swift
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
import ZipArchive

struct SkinDownloadView: View {
    @Environment(\.dismiss) private var dismiss
    var name: String
    var link: String
    @State private var downloadProgress = 0.0
    @State private var isUnzipping = false
    var body: some View {
        VStack {
            Text(isUnzipping ? "Skin.unzipping" : "Skin.downloading")
                .font(.system(size: 18, weight: .bold))
            ProgressView(value: downloadProgress, total: 1.0)
        }
        .onAppear {
            let destination: DownloadRequest.Destination = { _, _ in
                let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let fileURL = documentsURL.appendingPathComponent("skin/package.zip")
                return (fileURL, [.removePreviousFile, .createIntermediateDirectories])
            }
            AF.download(link, to: destination)
                .downloadProgress { p in
                    downloadProgress = p.fractionCompleted
                }
                .response { r in
                    if r.error == nil, let filePath = r.fileURL?.path {
                        #if DEBUG
                        debugPrint(filePath)
                        #endif
                        isUnzipping = true
                        do {
                            try SSZipArchive.unzipFile(atPath: filePath, toDestination: filePath.replacingOccurrences(of: "package.zip", with: "") + name, overwrite: true, password: nil)
                            isUnzipping = false
                            dismiss()
                        } catch {
                            isUnzipping = false
                            tipWithText("解压失败", symbol: "xmark.circle.fill")
                            #if DEBUG
                            debugPrint(error.localizedDescription)
                            #endif
                        }
                    } else {
                        #if DEBUG
                        debugPrint(r.error as Any)
                        #endif
                    }
                }
        }
    }
}

struct SkinDownloadView_Previews: PreviewProvider {
    static var previews: some View {
        SkinDownloadView(name: "", link: "")
    }
}
