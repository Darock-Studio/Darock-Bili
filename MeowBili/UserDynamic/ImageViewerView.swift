//
//
//  ImageViewerView.swift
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
import SDWebImageSwiftUI

struct ImageViewerView: View {
    var url: String
    private var displayURL: URL? {
        #if os(watchOS)
        // The watch screen is ~396px wide; loading the original full-resolution
        // picture would spike memory for no visible gain.
        return boundedImageURL(url, width: 480)
        #else
        return URL(string: url)
        #endif
    }
    var body: some View {
        WebImage(url: displayURL, options: [.progressiveLoad], isAnimating: .constant(true))
            .resizable()
        #if !os(watchOS)
            .transition(.fade(duration: 0.5))
            .scaledToFit()
            .frame(alignment: .center)
            .modifier(Zoomable())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {
                        guard let imageURL = URL(string: url) else {
                            tipWithText("保存失败", symbol: "xmark.circle.fill")
                            return
                        }
                        // The original picture can be several MB; download it off the main
                        // thread so saving never freezes the interface.
                        URLSession.shared.dataTask(with: imageURL) { data, _, _ in
                            guard let data, let img = UIImage(data: data) else {
                                DispatchQueue.main.async {
                                    tipWithText("保存失败", symbol: "xmark.circle.fill")
                                }
                                return
                            }
                            DispatchQueue.main.async {
                                UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
                                tipWithText("已保存到相册", symbol: "checkmark.circle.fill")
                            }
                        }.resume()
                    }, label: {
                        Image(systemName: "square.and.arrow.down")
                    })
                }
            }
        #else
            .indicator(.activity)
            .transition(.fade(duration: 0.5))
            .scaledToFit()
            .frame(width: CGFloat(100), height: CGFloat(100), alignment: .center)
            .modifier(Zoomable())
        #endif
    }
}

struct ImageViewerView_Previews: PreviewProvider {
    static var previews: some View {
        ImageViewerView(url: "")
    }
}
