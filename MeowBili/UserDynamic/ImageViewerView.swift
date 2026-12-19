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
#if os(watchOS)
import WatchKit
#endif

struct ImageViewerView: View {
    var url: String
    #if os(watchOS)
    @State private var zoomScale: Double = 1.0
    @State private var dragOffset: CGSize = .zero
    @State private var lastDragOffset: CGSize = .zero
    #endif

    private var normalizedURL: URL? {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("//") {
            return URL(string: "https:" + trimmed)
        } else if trimmed.hasPrefix("http://") {
            return URL(string: "https://" + trimmed.dropFirst(7))
        }
        return URL(string: trimmed)
    }

    var body: some View {
        #if !os(watchOS)
        WebImage(url: normalizedURL, options: [.progressiveLoad], isAnimating: .constant(true))
            .resizable()
            .transition(.fade(duration: 0.5))
            .scaledToFit()
            .frame(alignment: .center)
            .modifier(Zoomable())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {
                        if let targetURL = normalizedURL,
                           let data = try? Data(contentsOf: targetURL),
                           let img = UIImage(data: data) {
                            UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
                            tipWithText("已保存到相册", symbol: "checkmark.circle.fill")
                        }
                    }, label: {
                        Image(systemName: "square.and.arrow.down")
                    })
                }
            }
        #else
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()
                if let imageURL = normalizedURL {
                    WebImage(url: imageURL, options: [.progressiveLoad, .scaleDownLargeImages], isAnimating: .constant(true))
                        .resizable()
                        .indicator(.activity)
                        .transition(.fade(duration: 0.25))
                        .scaledToFit()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(CGFloat(zoomScale))
                        .offset(dragOffset)
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    guard zoomScale > 1.05 else { return }
                                    dragOffset = CGSize(
                                        width: lastDragOffset.width + value.translation.width,
                                        height: lastDragOffset.height + value.translation.height
                                    )
                                }
                                .onEnded { _ in
                                    lastDragOffset = dragOffset
                                }
                        )
                        .onTapGesture(count: 2) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                if zoomScale > 1.1 {
                                    zoomScale = 1.0
                                    dragOffset = .zero
                                    lastDragOffset = .zero
                                } else {
                                    zoomScale = 2.0
                                }
                            }
                        }
                        .focusable(true)
                        .digitalCrownRotation(
                            $zoomScale,
                            from: 1.0,
                            through: 4.0,
                            by: 0.2,
                            sensitivity: .medium,
                            isContinuous: false,
                            isHapticFeedbackEnabled: false
                        )
                        .onChange(of: zoomScale) {
                            if zoomScale <= 1.05 {
                                dragOffset = .zero
                                lastDragOffset = .zero
                            }
                        }
                } else {
                    Text("图片地址无效")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
        }
        .ignoresSafeArea(edges: .bottom)
        #endif
    }
}

struct ImageViewerView_Previews: PreviewProvider {
    static var previews: some View {
        ImageViewerView(url: "")
    }
}
