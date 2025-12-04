//
//  AppSettings.swift
//  Folder_Spacer
//
//  Extension과 메인 앱 간 공유 설정
//

import Combine
import Foundation
import SwiftUI

enum ViewMode: String, CaseIterable, Codable {
    case list = "목록형"
    case icon = "아이콘형"

    var systemImage: String {
        switch self {
        case .list: return "list.bullet"
        case .icon: return "square.grid.2x2"
        }
    }
}

enum SortMode: String, CaseIterable, Codable {
    case name = "이름"
    case date = "날짜"
    case size = "크기"
    case type = "타입"
}

enum FolderDisplayMode: String, CaseIterable, Codable {
    case single = "단일 레벨"
    case tree = "트리 뷰"
    case recursive = "전체 펼치기"
    case navigation = "네비게이션"

    var description: String {
        switch self {
        case .single: return "선택한 폴더의 내용만 표시"
        case .tree: return "하위 폴더를 펼쳐서 볼 수 있음"
        case .recursive: return "모든 하위 폴더를 자동으로 펼침"
        case .navigation: return "폴더를 클릭하여 이동"
        }
    }

    var systemImage: String {
        switch self {
        case .single: return "folder"
        case .tree: return "list.triangle"
        case .recursive: return "folder.badge.gearshape"
        case .navigation: return "arrow.right.circle"
        }
    }
}

class AppSettings: ObservableObject {
    static let shared = AppSettings()

    // App Group을 사용하여 Extension과 설정 공유
    private let defaults = UserDefaults(suiteName: "group.folder.spacer") ?? UserDefaults.standard

    @Published var viewMode: ViewMode {
        didSet {
            defaults.set(viewMode.rawValue, forKey: "viewMode")
        }
    }

    @Published var sortMode: SortMode {
        didSet {
            defaults.set(sortMode.rawValue, forKey: "sortMode")
        }
    }

    @Published var showHiddenFiles: Bool {
        didSet {
            defaults.set(showHiddenFiles, forKey: "showHiddenFiles")
        }
    }

    @Published var launchAtLogin: Bool {
        didSet {
            defaults.set(launchAtLogin, forKey: "launchAtLogin")
            updateLaunchAtLogin()
        }
    }

    @Published var showPathBar: Bool {
        didSet {
            defaults.set(showPathBar, forKey: "showPathBar")
        }
    }

    @Published var folderDisplayMode: FolderDisplayMode {
        didSet {
            defaults.set(folderDisplayMode.rawValue, forKey: "folderDisplayMode")
        }
    }

    private init() {
        self.viewMode = ViewMode(rawValue: defaults.string(forKey: "viewMode") ?? "") ?? .list
        self.sortMode = SortMode(rawValue: defaults.string(forKey: "sortMode") ?? "") ?? .name
        self.showHiddenFiles = defaults.bool(forKey: "showHiddenFiles")
        self.launchAtLogin = defaults.bool(forKey: "launchAtLogin")

        // 경로 바는 기본적으로 표시 (첫 실행 시)
        if defaults.object(forKey: "showPathBar") == nil {
            self.showPathBar = true
            defaults.set(true, forKey: "showPathBar")
        } else {
            self.showPathBar = defaults.bool(forKey: "showPathBar")
        }

        // 폴더 표시 모드는 기본적으로 단일 레벨
        self.folderDisplayMode =
            FolderDisplayMode(rawValue: defaults.string(forKey: "folderDisplayMode") ?? "")
            ?? .single
    }

    private func updateLaunchAtLogin() {
        #if DEBUG
            print("로그인 시 자동 실행: \(launchAtLogin)")
        #endif
        // macOS 13+ SMAppService API
        // 실제 구현은 프로덕션 빌드에서 필요
    }
}
