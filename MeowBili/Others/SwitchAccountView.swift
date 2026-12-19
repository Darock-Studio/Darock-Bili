//
//
//  SwitchAccountView.swift
//  DarockBili
//
//  Created by linecom on 2024/7/16.
//
//===----------------------------------------------------------------------===//
//
// This source file is part of the MeowBili open source project
//
// Copyright (c) 2024 Darock Studio and the MeowBili project authors
// Licensed under GNU General Public License v3
//
// See https://darock.top/LICENSE.txt for license information
//
//===----------------------------------------------------------------------===//

import SwiftUI

struct SwitchAccountView: View {
    @AppStorage("DedeUserID") private var dedeUserID = ""
    @AppStorage("DedeUserID__ckMd5") private var dedeUserID__ckMd5 = ""
    @AppStorage("SESSDATA") private var sessdata = ""
    @AppStorage("bili_jct") private var biliJct = ""
    @State private var userList1: [Any] = []
    @State private var userList2: [Any] = []
    @State private var userList3: [Any] = []
    @State private var userList4: [Any] = []
    @State private var isLoginSheetPersented = false
    var body: some View {
        NavigationStack {
            List {
                #if !os(watchOS)
                NavigationLink(destination: {
                    LoginView()
                    }, label: {
                        Label("User.switch.add", systemImage: "plus")
                    })
                #endif
            }
            
            if userList1.isEmpty {
                Text("User.switch.none")
                    .bold()
                    .foregroundStyle(.secondary)
            } else {
                Section(content: {
                    ForEach(0..<userList1.count, id: \.self) { user in
                        Button(action: {
                            if let id = userList1[user] as? String { dedeUserID = id }
                            if let md5 = userList2[user] as? String { dedeUserID__ckMd5 = md5 }
                            if let sess = userList3[user] as? String { sessdata = sess }
                            if let jct = userList4[user] as? String { biliJct = jct }
                        }, label: {
                            Text((userList1[user] as? String) ?? "")
                        })
                    }
                    .onDelete(perform: { user in
                        guard user.allSatisfy({ $0 < userList1.count && $0 < userList2.count && $0 < userList3.count && $0 < userList4.count }) else { return }
                        let deletingCurrentAccount = user.contains { index in
                            (userList1[index] as? String) == dedeUserID
                        }
                        userList1.remove(atOffsets: user)
                        userList2.remove(atOffsets: user)
                        userList3.remove(atOffsets: user)
                        userList4.remove(atOffsets: user)
                        if deletingCurrentAccount {
                            dedeUserID = ""
                            dedeUserID__ckMd5 = ""
                            sessdata = ""
                            biliJct = ""
                        }
                        UserDefaults.standard.set(userList1, forKey: "userList1")
                        UserDefaults.standard.set(userList2, forKey: "userList2")
                        UserDefaults.standard.set(userList3, forKey: "userList3")
                        UserDefaults.standard.set(userList4, forKey: "userList4")
                    })
                    .onMove(perform: { users, user  in
                        userList1.move(fromOffsets: users, toOffset: user)
                        userList2.move(fromOffsets: users, toOffset: user)
                        userList3.move(fromOffsets: users, toOffset: user)
                        userList4.move(fromOffsets: users, toOffset: user)
                        UserDefaults.standard.set(userList1, forKey: "userList1")
                        UserDefaults.standard.set(userList2, forKey: "userList2")
                        UserDefaults.standard.set(userList3, forKey: "userList3")
                        UserDefaults.standard.set(userList4, forKey: "userList4")
                    })
                }, footer: {
                    Text("User.switch.description")
                    Text("User.switch.description.1")
                })
            }
        }
        #if os(watchOS)
        .toolbar {
            ToolbarItem(placement: .bottomBar) {
                HStack {
                    Spacer()
                    Button(action: {
                        isLoginSheetPersented = true
                    }, label: {
                        Image(systemName: "plus")
                    }).sheet(isPresented: $isLoginSheetPersented, content: { LoginView() })
                }
            }
        }
        #endif
        .onAppear {
            userList1 = UserDefaults.standard.array(forKey: "userList1") ?? []
            userList2 = UserDefaults.standard.array(forKey: "userList2") ?? []
            userList3 = UserDefaults.standard.array(forKey: "userList3") ?? []
            userList4 = UserDefaults.standard.array(forKey: "userList4") ?? []
        }
        .buttonBorderShape(.roundedRectangle(radius: 13))
    }
}

#Preview {
    SwitchAccountView()
}
