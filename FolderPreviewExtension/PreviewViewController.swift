//
//  PreviewViewController.swift
//  FolderPreviewExtension
//
//  폴더 내용을 Quick Look으로 미리보기 (설정 적용)
//

import Cocoa
import Combine
import Foundation
import ImageIO
import Quartz
import QuickLookThumbnailing
import SwiftUI

class PreviewViewController: NSViewController, QLPreviewingController {

    override var nibName: NSNib.Name? {
        return NSNib.Name("PreviewViewController")
    }

    override func loadView() {
        self.view = NSView()
        self.view.wantsLayer = true
    }

    func preparePreviewOfFile(at url: URL) async throws {
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)

        guard exists && isDirectory.boolValue else {
            throw NSError(
                domain: "FolderPreview", code: -1,
                userInfo: [
                    NSLocalizedDescriptionKey: "선택한 항목이 폴더가 아닙니다"
                ])
        }

        await MainActor.run {
            let folderView = FolderContentView(folderURL: url)
            let hostingView = NSHostingView(rootView: folderView)

            hostingView.frame = NSRect(x: 0, y: 0, width: 600, height: 500)
            hostingView.autoresizingMask = [.width, .height]

            self.view.subviews.forEach { $0.removeFromSuperview() }
            self.view.addSubview(hostingView)

            hostingView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                hostingView.topAnchor.constraint(equalTo: self.view.topAnchor),
                hostingView.bottomAnchor.constraint(equalTo: self.view.bottomAnchor),
                hostingView.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
                hostingView.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
            ])
        }
    }
}

struct FolderContentView: View {
    let folderURL: URL
    @State private var items: [FileItem] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    // 설정 읽기
    @ObservedObject private var settings = ExtensionSettings.shared

    var body: some View {
        VStack(spacing: 0) {
            contentView
            Divider()
            footerView
        }
        .background(Color(NSColor.windowBackgroundColor))
        .onAppear {
            settings.reloadSettings()  // 최신 설정값 로드
            loadFolderContents()
        }
        .onChange(of: settings.sortMode) {
            // 정렬 방식이 변경되면 현재 items를 다시 정렬
            items = sortItems(items, by: settings.sortMode)
        }
    }

    private var footerView: some View {
        Group {
            if settings.showPathBar {
                PathBarView(folderURL: folderURL, itemCount: items.count)
            }
        }
    }

    @ViewBuilder
    private var contentView: some View {
        if isLoading {
            loadingView
        } else if let error = errorMessage {
            errorView(error)
        } else if items.isEmpty {
            emptyView
        } else {
            // 폴더 표시 모드에 따라 분기
            switch settings.folderDisplayMode {
            case .single:
                // 단일 레벨: viewMode에 따라
                if settings.viewMode == .list {
                    listView
                } else {
                    iconGridView
                }
            case .tree, .recursive, .navigation:
                // 계층 모드: viewMode에 따라
                if settings.viewMode == .list {
                    // 목록형: 각 모드의 전용 뷰 사용
                    switch settings.folderDisplayMode {
                    case .tree:
                        treeView
                    case .recursive:
                        recursiveView
                    case .navigation:
                        navigationView
                    default:
                        listView
                    }
                } else {
                    // 아이콘형: 모두 네비게이션 방식의 아이콘 그리드
                    navigationIconView
                }
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
                .scaleEffect(1.2)
            Text("불러오는 중...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func errorView(_ error: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 48))
                .foregroundColor(.orange)
            Text(error)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyView: some View {
        VStack(spacing: 16) {
            Image(systemName: "folder.badge.questionmark")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            Text("빈 폴더")
                .font(.body)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // 목록형 뷰
    private var listView: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(items) { item in
                    FileItemRow(item: item)
                    if item.id != items.last?.id {
                        Divider()
                            .padding(.leading, 60)
                    }
                }
            }
            .padding(.vertical, 8)
        }
    }

    // 아이콘형 뷰
    private var iconGridView: some View {
        ScrollView {
            LazyVGrid(
                columns: [
                    GridItem(.adaptive(minimum: 100, maximum: 120), spacing: 16)
                ], spacing: 20
            ) {
                ForEach(items) { item in
                    FileIconItem(item: item)
                }
            }
            .padding(16)
        }
    }

    // 트리 뷰: 확장/축소 가능
    private var treeView: some View {
        TreeFolderView(rootURL: folderURL, settings: settings)
    }

    // 재귀 탐색: 모든 하위 폴더 표시
    private var recursiveView: some View {
        RecursiveFolderView(rootURL: folderURL, settings: settings)
    }

    // 네비게이션: 폴더 클릭으로 이동
    private var navigationView: some View {
        NavigationFolderView(rootURL: folderURL, settings: settings)
    }

    // 네비게이션 아이콘 모드: 아이콘 그리드로 표시
    private var navigationIconView: some View {
        NavigationIconGridView(rootURL: folderURL, settings: settings)
    }

    private func loadFolderContents() {
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let options: FileManager.DirectoryEnumerationOptions =
                    settings.showHiddenFiles ? [] : [.skipsHiddenFiles]

                let fileURLs = try FileManager.default.contentsOfDirectory(
                    at: folderURL,
                    includingPropertiesForKeys: [
                        .isDirectoryKey, .contentModificationDateKey, .fileSizeKey,
                    ],
                    options: options
                )

                let fileItems = fileURLs.compactMap { url -> FileItem? in
                    let resourceValues = try? url.resourceValues(forKeys: [
                        .isDirectoryKey, .contentModificationDateKey, .fileSizeKey,
                    ])

                    return FileItem(
                        url: url,
                        name: url.lastPathComponent,
                        isDirectory: resourceValues?.isDirectory ?? false,
                        modificationDate: resourceValues?.contentModificationDate,
                        fileSize: resourceValues?.fileSize
                    )
                }

                // 정렬 적용
                let sorted = sortItems(fileItems, by: settings.sortMode)

                DispatchQueue.main.async {
                    self.items = sorted
                    self.isLoading = false
                }
            } catch {
                DispatchQueue.main.async {
                    self.errorMessage = "폴더를 읽을 수 없습니다\n\(error.localizedDescription)"
                    self.isLoading = false
                }
            }
        }
    }

    private func sortItems(_ items: [FileItem], by mode: ExtensionSortMode) -> [FileItem] {
        switch mode {
        case .name:
            return items.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .date:
            return items.sorted {
                ($0.modificationDate ?? Date.distantPast)
                    > ($1.modificationDate ?? Date.distantPast)
            }
        case .size:
            return items.sorted { ($0.fileSize ?? 0) > ($1.fileSize ?? 0) }
        case .type:
            return items.sorted {
                // 폴더 우선
                if $0.isDirectory && !$1.isDirectory {
                    return true
                } else if !$0.isDirectory && $1.isDirectory {
                    return false
                }

                // 같은 타입끼리는 확장자 또는 이름으로 정렬
                if $0.isDirectory && $1.isDirectory {
                    return $0.name.localizedStandardCompare($1.name) == .orderedAscending
                } else {
                    let ext1 = $0.url.pathExtension.lowercased()
                    let ext2 = $1.url.pathExtension.lowercased()
                    if ext1 == ext2 {
                        return $0.name.localizedStandardCompare($1.name) == .orderedAscending
                    }
                    return ext1.localizedStandardCompare(ext2) == .orderedAscending
                }
            }
        }
    }
}

// MARK: - macOS 스타일 경로 바
struct PathBarView: View {
    let folderURL: URL
    let itemCount: Int

    var body: some View {
        HStack(spacing: 8) {
            // 경로 구성 요소들
            HStack(spacing: 4) {
                ForEach(pathComponents, id: \.self) { component in
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(.secondary.opacity(0.5))

                        HStack(spacing: 6) {
                            if component.isHome {
                                Image(systemName: "house.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(.blue)
                            } else if component.isFinal {
                                Image(systemName: "folder.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(.blue)
                            }

                            Text(component.displayName)
                                .font(
                                    .system(
                                        size: 12, weight: component.isFinal ? .semibold : .regular)
                                )
                                .foregroundColor(component.isFinal ? .primary : .secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 4)
                                .fill(component.isFinal ? Color.blue.opacity(0.1) : Color.clear)
                        )
                    }
                }
            }

            Spacer()

            // 항목 개수
            Text("\(itemCount)개 항목")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color(NSColor.controlBackgroundColor))
                )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(NSColor.windowBackgroundColor).opacity(0.5))
        .overlay(
            Rectangle()
                .frame(height: 0.5)
                .foregroundColor(Color.gray.opacity(0.2)),
            alignment: .bottom
        )
    }

    private var pathComponents: [PathComponent] {
        var components: [PathComponent] = []
        let homeDir = FileManager.default.homeDirectoryForCurrentUser.path
        let fullPath = folderURL.path

        // 홈 디렉토리를 기준으로 상대 경로 생성
        var displayPath = fullPath
        var includeHome = false

        if fullPath.hasPrefix(homeDir) {
            displayPath = String(fullPath.dropFirst(homeDir.count))
            includeHome = true
        }

        let parts = displayPath.split(separator: "/").map(String.init)

        // 홈 추가
        if includeHome {
            components.append(
                PathComponent(displayName: NSUserName(), isHome: true, isFinal: false))
        }

        // 중간 경로들 (너무 많으면 일부 생략)
        let maxMiddleComponents = 3
        if parts.count > maxMiddleComponents + 1 {
            // 처음 일부만 표시
            for (index, part) in parts.enumerated() {
                if index < 2 {
                    components.append(
                        PathComponent(displayName: part, isHome: false, isFinal: false))
                } else if index == 2 {
                    components.append(
                        PathComponent(displayName: "...", isHome: false, isFinal: false))
                    break
                }
            }
            // 마지막 폴더
            if let lastPart = parts.last {
                components.append(
                    PathComponent(displayName: lastPart, isHome: false, isFinal: true))
            }
        } else {
            // 모든 경로 표시
            for (index, part) in parts.enumerated() {
                let isFinal = index == parts.count - 1
                components.append(PathComponent(displayName: part, isHome: false, isFinal: isFinal))
            }
        }

        return components
    }

    struct PathComponent: Hashable {
        let displayName: String
        let isHome: Bool
        let isFinal: Bool
    }
}

// 목록형 아이템
struct FileItemRow: View {
    let item: FileItem
    @State private var icon: NSImage?

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let icon = icon {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                        .font(.title2)
                        .foregroundColor(item.isDirectory ? .blue : .secondary)
                }
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.system(size: 13))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    if item.isDirectory {
                        Text("폴더")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    } else {
                        if !item.url.pathExtension.isEmpty {
                            Text(item.url.pathExtension.uppercased())
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }

                        if let size = item.fileSize {
                            Text("•")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Text(formatFileSize(size))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }

                    if let date = item.modificationDate {
                        Text("•")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Text(formatDate(date))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onAppear {
            loadIcon()
        }
    }

    private func loadIcon() {
        // 캐시 확인
        if let cached = ThumbnailCache.shared.get(item.url) {
            self.icon = cached
            return
        }

        // 이미지 파일은 썸네일 로드 시도
        let ext = item.url.pathExtension.lowercased()
        if ["png", "jpg", "jpeg", "gif", "heic", "webp", "bmp", "tiff", "pdf"].contains(ext) {
            ThumbnailLoader.shared.loadThumbnail(for: item.url, size: 128) { thumbnail in
                DispatchQueue.main.async {
                    if let thumbnail = thumbnail {
                        self.icon = thumbnail
                        ThumbnailCache.shared.set(item.url, image: thumbnail)
                    } else {
                        // 썸네일 로드 실패 시 시스템 아이콘
                        self.icon = NSWorkspace.shared.icon(
                            forFile: self.item.url.path(percentEncoded: false))
                    }
                }
            }
        } else {
            // 이미지가 아닌 파일은 시스템 아이콘 즉시 로드
            DispatchQueue.global(qos: .utility).async {
                let icon = NSWorkspace.shared.icon(
                    forFile: self.item.url.path(percentEncoded: false))
                DispatchQueue.main.async {
                    self.icon = icon
                    ThumbnailCache.shared.set(self.item.url, image: icon)
                }
            }
        }
    }

    private func formatFileSize(_ bytes: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}

// 아이콘형 아이템
struct FileIconItem: View {
    let item: FileItem
    @State private var icon: NSImage?

    var body: some View {
        VStack(spacing: 8) {
            Group {
                if let icon = icon {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                        .font(.system(size: 48))
                        .foregroundColor(item.isDirectory ? .blue : .secondary)
                }
            }
            .frame(width: 64, height: 64)

            Text(item.name)
                .font(.caption)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: 100)
        }
        .frame(width: 110, height: 100)
        .onAppear {
            loadIcon()
        }
    }

    private func loadIcon() {
        // 캐시 확인
        if let cached = ThumbnailCache.shared.get(item.url) {
            self.icon = cached
            return
        }

        // 백그라운드에서 로드 (동시성 제한 적용)
        ThumbnailLoader.shared.loadThumbnail(for: item.url, size: 192) { thumbnail in
            DispatchQueue.main.async {
                if let thumbnail = thumbnail {
                    self.icon = thumbnail
                } else {
                    // 실패하거나 이미지가 아닌 경우 시스템 아이콘 사용
                    self.icon = NSWorkspace.shared.icon(
                        forFile: self.item.url.path(percentEncoded: false))
                }
            }
        }
    }
}

struct FileItem: Identifiable {
    let id = UUID()
    let url: URL
    let name: String
    let isDirectory: Bool
    let modificationDate: Date?
    let fileSize: Int?
}

// MARK: - 정렬 헬퍼
extension Array where Element == URL {
    func sortedByMode(_ mode: ExtensionSortMode, fileManager: FileManager = .default) -> [URL] {
        switch mode {
        case .name:
            return sorted {
                $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent)
                    == .orderedAscending
            }
        case .date:
            return sorted {
                let date1 =
                    (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate ?? .distantPast
                let date2 =
                    (try? $1.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate ?? .distantPast
                return date1 > date2
            }
        case .size:
            return sorted {
                let size1 = (try? $0.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
                let size2 = (try? $1.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
                return size1 > size2
            }
        case .type:
            return sorted {
                let isDir1 =
                    (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
                let isDir2 =
                    (try? $1.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false

                // 폴더 우선
                if isDir1 && !isDir2 {
                    return true
                } else if !isDir1 && isDir2 {
                    return false
                }

                // 같은 타입끼리는 확장자 또는 이름으로 정렬
                if isDir1 && isDir2 {
                    return $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent)
                        == .orderedAscending
                } else {
                    let ext1 = $0.pathExtension.lowercased()
                    let ext2 = $1.pathExtension.lowercased()
                    if ext1 == ext2 {
                        return $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent)
                            == .orderedAscending
                    }
                    return ext1.localizedStandardCompare(ext2) == .orderedAscending
                }
            }
        }
    }
}

// MARK: - 트리 뷰 (확장/축소 가능)
struct TreeFolderView: View {
    let rootURL: URL
    let settings: ExtensionSettings
    @State private var items: [TreeItem] = []

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(items) { item in
                    TreeItemRow(item: item, settings: settings)
                }
            }
            .padding(.vertical, 8)
        }
        .onAppear {
            loadItems()
        }
    }

    private func loadItems() {
        DispatchQueue.global(qos: .userInitiated).async {
            let treeItems = buildTreeItems(for: rootURL, depth: 0)
            DispatchQueue.main.async {
                self.items = treeItems
            }
        }
    }

    private func buildTreeItems(for url: URL, depth: Int) -> [TreeItem] {
        let options: FileManager.DirectoryEnumerationOptions =
            settings.showHiddenFiles ? [] : [.skipsHiddenFiles]

        guard
            let fileURLs = try? FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [
                    .isDirectoryKey, .contentModificationDateKey, .fileSizeKey,
                ],
                options: options
            )
        else { return [] }

        // 정렬 적용
        let sortedURLs = fileURLs.sortedByMode(settings.sortMode)

        return sortedURLs.compactMap { fileURL -> TreeItem? in
            let resourceValues = try? fileURL.resourceValues(forKeys: [.isDirectoryKey])
            let isDirectory = resourceValues?.isDirectory ?? false

            return TreeItem(
                url: fileURL,
                name: fileURL.lastPathComponent,
                isDirectory: isDirectory,
                depth: depth
            )
        }
    }
}

struct TreeItem: Identifiable {
    let id = UUID()
    let url: URL
    let name: String
    let isDirectory: Bool
    let depth: Int
}

struct TreeItemRow: View {
    let item: TreeItem
    let settings: ExtensionSettings
    @State private var isExpanded = false
    @State private var children: [TreeItem] = []
    @State private var icon: NSImage?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                // 들여쓰기
                ForEach(0..<item.depth, id: \.self) { _ in
                    Color.clear.frame(width: 20)
                }

                // 확장/축소 버튼 (폴더만)
                if item.isDirectory {
                    Button(action: {
                        isExpanded.toggle()
                        if isExpanded && children.isEmpty {
                            loadChildren()
                        }
                    }) {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                            .frame(width: 24, height: 24)  // 클릭 영역 확대
                            .contentShape(Rectangle())  // 전체 영역 클릭 가능
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear.frame(width: 24)  // 버튼 크기에 맞춤
                }

                // 아이콘
                Group {
                    if let icon = icon {
                        Image(nsImage: icon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    } else {
                        Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                            .font(.body)
                            .foregroundColor(item.isDirectory ? .blue : .secondary)
                    }
                }
                .frame(width: 20, height: 20)

                Text(item.name)
                    .font(.system(size: 13))
                    .lineLimit(1)

                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .contentShape(Rectangle())

            // 하위 항목들
            if isExpanded {
                ForEach(children) { child in
                    TreeItemRow(item: child, settings: settings)
                }
            }
        }
        .onAppear {
            loadIcon()
        }
    }

    private func loadChildren() {
        DispatchQueue.global(qos: .userInitiated).async {
            let options: FileManager.DirectoryEnumerationOptions =
                settings.showHiddenFiles ? [] : [.skipsHiddenFiles]

            guard
                let fileURLs = try? FileManager.default.contentsOfDirectory(
                    at: item.url,
                    includingPropertiesForKeys: [
                        .isDirectoryKey, .contentModificationDateKey, .fileSizeKey,
                    ],
                    options: options
                )
            else { return }

            // 정렬 적용
            let sortedURLs = fileURLs.sortedByMode(settings.sortMode)

            let childItems = sortedURLs.compactMap { fileURL -> TreeItem? in
                let resourceValues = try? fileURL.resourceValues(forKeys: [.isDirectoryKey])
                let isDirectory = resourceValues?.isDirectory ?? false

                return TreeItem(
                    url: fileURL,
                    name: fileURL.lastPathComponent,
                    isDirectory: isDirectory,
                    depth: item.depth + 1
                )
            }

            DispatchQueue.main.async {
                self.children = childItems
            }
        }
    }

    private func loadIcon() {
        // 캐시 확인
        if let cached = ThumbnailCache.shared.get(item.url) {
            self.icon = cached
            return
        }

        // 썸네일 로드 시도
        ThumbnailLoader.shared.loadThumbnail(for: item.url, size: 64) { thumbnail in
            DispatchQueue.main.async {
                if let thumbnail = thumbnail {
                    self.icon = thumbnail
                    ThumbnailCache.shared.set(item.url, image: thumbnail)
                } else {
                    // 실패 시 시스템 아이콘
                    self.icon = NSWorkspace.shared.icon(
                        forFile: item.url.path(percentEncoded: false))
                }
            }
        }
    }
}

// MARK: - 재귀 탐색 뷰 (모든 하위 폴더 자동 펼침)
struct RecursiveFolderView: View {
    let rootURL: URL
    let settings: ExtensionSettings
    @State private var allItems: [RecursiveItem] = []
    @State private var isLoading = true

    var body: some View {
        Group {
            if isLoading {
                ProgressView("모든 하위 항목 검색 중...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(allItems) { item in
                            RecursiveItemRow(item: item)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
        }
        .onAppear {
            loadAllItems()
        }
        .onChange(of: settings.sortMode) {
            loadAllItems()
        }
    }

    private func loadAllItems() {
        DispatchQueue.global(qos: .userInitiated).async {
            var result: [RecursiveItem] = []
            collectAllItems(from: rootURL, depth: 0, into: &result)

            DispatchQueue.main.async {
                self.allItems = result
                self.isLoading = false
            }
        }
    }

    private func collectAllItems(from url: URL, depth: Int, into result: inout [RecursiveItem]) {
        // 최대 깊이 제한 (성능 보호)
        if depth > 5 { return }

        let options: FileManager.DirectoryEnumerationOptions =
            settings.showHiddenFiles ? [] : [.skipsHiddenFiles]

        guard
            let fileURLs = try? FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [
                    .isDirectoryKey, .contentModificationDateKey, .fileSizeKey,
                ],
                options: options
            )
        else { return }

        // 정렬 적용
        let sorted = fileURLs.sortedByMode(settings.sortMode)

        for fileURL in sorted {
            let resourceValues = try? fileURL.resourceValues(forKeys: [.isDirectoryKey])
            let isDirectory = resourceValues?.isDirectory ?? false

            result.append(
                RecursiveItem(
                    url: fileURL,
                    name: fileURL.lastPathComponent,
                    isDirectory: isDirectory,
                    depth: depth
                ))

            // 폴더면 재귀적으로 탐색 (최대 깊이 5까지만)
            if isDirectory && depth < 5 {
                collectAllItems(from: fileURL, depth: depth + 1, into: &result)
            }
        }
    }
}

struct RecursiveItem: Identifiable {
    let id = UUID()
    let url: URL
    let name: String
    let isDirectory: Bool
    let depth: Int
}

struct RecursiveItemRow: View {
    let item: RecursiveItem
    @State private var icon: NSImage?

    var body: some View {
        HStack(spacing: 8) {
            // 들여쓰기
            ForEach(0..<item.depth, id: \.self) { _ in
                Color.clear.frame(width: 20)
            }

            // 아이콘
            Group {
                if let icon = icon {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                        .font(.body)
                        .foregroundColor(item.isDirectory ? .blue : .secondary)
                }
            }
            .frame(width: 20, height: 20)

            Text(item.name)
                .font(.system(size: 13))
                .lineLimit(1)

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .onAppear {
            loadIcon()
        }
    }

    private func loadIcon() {
        // 캐시 확인
        if let cached = ThumbnailCache.shared.get(item.url) {
            self.icon = cached
            return
        }

        // 썸네일 로드 시도
        ThumbnailLoader.shared.loadThumbnail(for: item.url, size: 64) { thumbnail in
            DispatchQueue.main.async {
                if let thumbnail = thumbnail {
                    self.icon = thumbnail
                    ThumbnailCache.shared.set(item.url, image: thumbnail)
                } else {
                    // 실패 시 시스템 아이콘
                    self.icon = NSWorkspace.shared.icon(
                        forFile: item.url.path(percentEncoded: false))
                }
            }
        }
    }
}

// MARK: - 네비게이션 뷰 (폴더 클릭으로 이동)
struct NavigationFolderView: View {
    let rootURL: URL
    let settings: ExtensionSettings
    @State private var currentURL: URL
    @State private var navigationStack: [URL] = []
    @State private var forwardStack: [URL] = []  // 앞으로가기 스택
    @State private var items: [FileItem] = []

    init(rootURL: URL, settings: ExtensionSettings) {
        self.rootURL = rootURL
        self.settings = settings
        _currentURL = State(initialValue: rootURL)
        _navigationStack = State(initialValue: [rootURL])
    }

    var body: some View {
        VStack(spacing: 0) {
            // 네비게이션 바
            navigationBar

            Divider()

            // 파일 목록
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(items) { item in
                        NavigationItemRow(
                            item: item,
                            onNavigate: {
                                navigateTo(item.url)
                            }
                        )
                        if item.id != items.last?.id {
                            Divider()
                                .padding(.leading, 60)
                        }
                    }
                }
                .padding(.vertical, 8)
            }
        }
        .onAppear {
            loadItems()
        }
    }

    private var navigationBar: some View {
        HStack(spacing: 8) {
            // 뒤로 버튼
            Button(action: goBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(navigationStack.count > 1 ? .blue : .gray)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(navigationStack.count <= 1)

            // 앞으로 버튼
            Button(action: goForward) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(!forwardStack.isEmpty ? .blue : .gray)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(forwardStack.isEmpty)

            // 현재 경로
            HStack(spacing: 4) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 12))
                    .foregroundColor(.blue)
                Text(currentURL.lastPathComponent)
                    .font(.system(size: 13, weight: .medium))
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
    }

    private func navigateTo(_ url: URL) {
        forwardStack.removeAll()  // 새로 이동하면 앞으로가기 스택 초기화
        currentURL = url
        navigationStack.append(url)
        loadItems()
    }

    private func goBack() {
        guard navigationStack.count > 1 else { return }
        let current = navigationStack.removeLast()
        forwardStack.append(current)  // 현재 위치를 앞으로 스택에 저장
        currentURL = navigationStack.last!
        loadItems()
    }

    private func goForward() {
        guard !forwardStack.isEmpty else { return }
        let next = forwardStack.removeLast()
        navigationStack.append(next)
        currentURL = next
        loadItems()
    }

    private func loadItems() {
        DispatchQueue.global(qos: .userInitiated).async {
            let options: FileManager.DirectoryEnumerationOptions =
                settings.showHiddenFiles ? [] : [.skipsHiddenFiles]

            guard
                let fileURLs = try? FileManager.default.contentsOfDirectory(
                    at: currentURL,
                    includingPropertiesForKeys: [
                        .isDirectoryKey, .contentModificationDateKey, .fileSizeKey,
                    ],
                    options: options
                )
            else { return }

            // 정렬 적용
            let sortedURLs = fileURLs.sortedByMode(settings.sortMode)

            let fileItems = sortedURLs.compactMap { url -> FileItem? in
                let resourceValues = try? url.resourceValues(forKeys: [
                    .isDirectoryKey, .contentModificationDateKey, .fileSizeKey,
                ])

                return FileItem(
                    url: url,
                    name: url.lastPathComponent,
                    isDirectory: resourceValues?.isDirectory ?? false,
                    modificationDate: resourceValues?.contentModificationDate,
                    fileSize: resourceValues?.fileSize
                )
            }

            DispatchQueue.main.async {
                self.items = fileItems
            }
        }
    }
}

struct NavigationItemRow: View {
    let item: FileItem
    let onNavigate: () -> Void
    @State private var icon: NSImage?

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let icon = icon {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                        .font(.title2)
                        .foregroundColor(item.isDirectory ? .blue : .secondary)
                }
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.system(size: 13))
                    .lineLimit(1)

                if !item.isDirectory {
                    HStack(spacing: 6) {
                        if !item.url.pathExtension.isEmpty {
                            Text(item.url.pathExtension.uppercased())
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }

                        if let size = item.fileSize {
                            Text("•")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Text(
                                ByteCountFormatter.string(
                                    fromByteCount: Int64(size), countStyle: .file)
                            )
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        }
                    }
                }
            }

            Spacer()

            if item.isDirectory {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture {
            if item.isDirectory {
                onNavigate()
            }
        }
        .onAppear {
            loadIcon()
        }
    }

    private func loadIcon() {
        // 캐시 확인
        if let cached = ThumbnailCache.shared.get(item.url) {
            self.icon = cached
            return
        }

        // 썸네일 로드 시도
        ThumbnailLoader.shared.loadThumbnail(for: item.url, size: 64) { thumbnail in
            DispatchQueue.main.async {
                if let thumbnail = thumbnail {
                    self.icon = thumbnail
                    ThumbnailCache.shared.set(item.url, image: thumbnail)
                } else {
                    // 실패 시 시스템 아이콘
                    self.icon = NSWorkspace.shared.icon(
                        forFile: item.url.path(percentEncoded: false))
                }
            }
        }
    }
}

// MARK: - 네비게이션 아이콘 그리드 (아이콘 모드 전용)
struct NavigationIconGridView: View {
    let rootURL: URL
    let settings: ExtensionSettings
    @State private var currentURL: URL
    @State private var navigationStack: [URL] = []
    @State private var forwardStack: [URL] = []  // 앞으로가기 스택
    @State private var items: [FileItem] = []

    init(rootURL: URL, settings: ExtensionSettings) {
        self.rootURL = rootURL
        self.settings = settings
        _currentURL = State(initialValue: rootURL)
        _navigationStack = State(initialValue: [rootURL])
    }

    var body: some View {
        VStack(spacing: 0) {
            // 네비게이션 바
            navigationBar

            Divider()

            // 아이콘 그리드
            ScrollView {
                LazyVGrid(
                    columns: [
                        GridItem(.adaptive(minimum: 100, maximum: 120), spacing: 16)
                    ], spacing: 20
                ) {
                    ForEach(items) { item in
                        NavigationIconItem(
                            item: item,
                            onNavigate: {
                                navigateTo(item.url)
                            }
                        )
                    }
                }
                .padding(16)
            }
        }
        .onAppear {
            loadItems()
        }
    }

    private var navigationBar: some View {
        HStack(spacing: 8) {
            // 뒤로 버튼
            Button(action: goBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(navigationStack.count > 1 ? .blue : .gray)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(navigationStack.count <= 1)

            // 앞으로 버튼
            Button(action: goForward) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(!forwardStack.isEmpty ? .blue : .gray)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(forwardStack.isEmpty)

            // 현재 경로
            HStack(spacing: 4) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 12))
                    .foregroundColor(.blue)
                Text(currentURL.lastPathComponent)
                    .font(.system(size: 13, weight: .medium))
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
    }

    private func navigateTo(_ url: URL) {
        forwardStack.removeAll()  // 새로 이동하면 앞으로가기 스택 초기화
        currentURL = url
        navigationStack.append(url)
        loadItems()
    }

    private func goBack() {
        guard navigationStack.count > 1 else { return }
        let current = navigationStack.removeLast()
        forwardStack.append(current)  // 현재 위치를 앞으로 스택에 저장
        currentURL = navigationStack.last!
        loadItems()
    }

    private func goForward() {
        guard !forwardStack.isEmpty else { return }
        let next = forwardStack.removeLast()
        navigationStack.append(next)
        currentURL = next
        loadItems()
    }

    private func loadItems() {
        DispatchQueue.global(qos: .userInitiated).async {
            let options: FileManager.DirectoryEnumerationOptions =
                settings.showHiddenFiles ? [] : [.skipsHiddenFiles]

            guard
                let fileURLs = try? FileManager.default.contentsOfDirectory(
                    at: currentURL,
                    includingPropertiesForKeys: [
                        .isDirectoryKey, .contentModificationDateKey, .fileSizeKey,
                    ],
                    options: options
                )
            else { return }

            // 정렬 적용
            let sortedURLs = fileURLs.sortedByMode(settings.sortMode)

            let fileItems = sortedURLs.compactMap { url -> FileItem? in
                let resourceValues = try? url.resourceValues(forKeys: [
                    .isDirectoryKey, .contentModificationDateKey, .fileSizeKey,
                ])

                return FileItem(
                    url: url,
                    name: url.lastPathComponent,
                    isDirectory: resourceValues?.isDirectory ?? false,
                    modificationDate: resourceValues?.contentModificationDate,
                    fileSize: resourceValues?.fileSize
                )
            }

            DispatchQueue.main.async {
                self.items = fileItems
            }
        }
    }
}

struct NavigationIconItem: View {
    let item: FileItem
    let onNavigate: () -> Void
    @State private var icon: NSImage?

    var body: some View {
        VStack(spacing: 8) {
            Group {
                if let icon = icon {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                        .font(.system(size: 48))
                        .foregroundColor(item.isDirectory ? .blue : .secondary)
                }
            }
            .frame(width: 64, height: 64)

            Text(item.name)
                .font(.caption)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: 100)
        }
        .frame(width: 110, height: 100)
        .contentShape(Rectangle())
        .onTapGesture {
            if item.isDirectory {
                onNavigate()
            }
        }
        .onAppear {
            loadIcon()
        }
    }

    private func loadIcon() {
        if let cached = ThumbnailCache.shared.get(item.url) {
            self.icon = cached
            return
        }

        ThumbnailLoader.shared.loadThumbnail(for: item.url, size: 192) { thumbnail in
            DispatchQueue.main.async {
                if let thumbnail = thumbnail {
                    self.icon = thumbnail
                } else {
                    self.icon = NSWorkspace.shared.icon(
                        forFile: self.item.url.path(percentEncoded: false))
                }
            }
        }
    }
}

// MARK: - 썸네일 캐시
class ThumbnailCache {
    static let shared = ThumbnailCache()
    private var cache = NSCache<NSURL, NSImage>()

    private init() {
        cache.countLimit = 100  // 최대 100개 캐시
        cache.totalCostLimit = 50 * 1024 * 1024  // 최대 50MB
    }

    func get(_ url: URL) -> NSImage? {
        return cache.object(forKey: url as NSURL)
    }

    func set(_ url: URL, image: NSImage) {
        cache.setObject(image, forKey: url as NSURL)
    }
}

// MARK: - 썸네일 로더 (동시성 제어)
class ThumbnailLoader {
    static let shared = ThumbnailLoader()

    private init() {}

    func loadThumbnail(for url: URL, size: Int, completion: @escaping (NSImage?) -> Void) {
        let ext = url.pathExtension.lowercased()

        // 이미지 파일은 ImageIO 사용 (빠르고 확실함)
        if ["png", "jpg", "jpeg", "gif", "heic", "webp", "bmp", "tiff"].contains(ext) {
            DispatchQueue.global(qos: .userInitiated).async {
                // 파일 데이터를 먼저 읽음 (샌드박스 권한 문제 방지)
                guard let data = try? Data(contentsOf: url) else {
                    completion(nil)
                    return
                }

                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: size,
                    kCGImageSourceShouldCache: false,
                ]

                if let source = CGImageSourceCreateWithData(data as CFData, nil),
                    let cgImage = CGImageSourceCreateThumbnailAtIndex(
                        source, 0, options as CFDictionary)
                {
                    let thumbnail = NSImage(
                        cgImage: cgImage,
                        size: NSSize(width: CGFloat(cgImage.width), height: CGFloat(cgImage.height))
                    )
                    completion(thumbnail)
                } else {
                    // ImageIO 실패 시 nil
                    completion(nil)
                }
            }
            return  // 이미지 파일은 여기서 함수 종료!
        }

        // 비이미지 파일은 QuickLook 사용 (PDF, 비디오 등)
        let cgSize = CGFloat(size)
        let scale = NSScreen.main?.backingScaleFactor ?? 2.0

        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: CGSize(width: cgSize, height: cgSize),
            scale: scale,
            representationTypes: .thumbnail
        )

        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { (thumbnail, error) in
            if let thumbnail = thumbnail {
                completion(thumbnail.nsImage)
            } else {
                completion(nil)
            }
        }
    }
}

// MARK: - Extension 전용 설정 모델 (충돌 방지)

enum ExtensionViewMode: String, CaseIterable, Codable {
    case list = "목록형"
    case icon = "아이콘형"
}

enum ExtensionSortMode: String, CaseIterable, Codable {
    case name = "이름"
    case date = "날짜"
    case size = "크기"
    case type = "타입"
}

enum ExtensionFolderDisplayMode: String, CaseIterable, Codable {
    case single = "단일 레벨"
    case tree = "트리 뷰"
    case recursive = "전체 펼치기"
    case navigation = "네비게이션"
}

class ExtensionSettings: ObservableObject {
    static let shared = ExtensionSettings()

    private let defaults = UserDefaults(suiteName: "group.folder.spacer") ?? UserDefaults.standard

    @Published var viewMode: ExtensionViewMode
    @Published var sortMode: ExtensionSortMode
    @Published var showHiddenFiles: Bool
    @Published var showPathBar: Bool
    @Published var folderDisplayMode: ExtensionFolderDisplayMode

    private init() {
        // 메인 앱의 설정값(String)을 읽어서 Extension 전용 Enum으로 변환
        let viewModeString = defaults.string(forKey: "viewMode") ?? ""
        self.viewMode = ExtensionViewMode(rawValue: viewModeString) ?? .list

        let sortModeString = defaults.string(forKey: "sortMode") ?? ""
        self.sortMode = ExtensionSortMode(rawValue: sortModeString) ?? .name

        self.showHiddenFiles = defaults.bool(forKey: "showHiddenFiles")

        // 경로 바는 기본적으로 표시 (첫 실행 시)
        if defaults.object(forKey: "showPathBar") == nil {
            self.showPathBar = true
        } else {
            self.showPathBar = defaults.bool(forKey: "showPathBar")
        }

        // 폴더 표시 모드
        let displayModeString = defaults.string(forKey: "folderDisplayMode") ?? ""
        self.folderDisplayMode = ExtensionFolderDisplayMode(rawValue: displayModeString) ?? .single
    }

    // 설정값 새로고침 (메인 앱에서 변경된 설정 반영)
    func reloadSettings() {
        let viewModeString = defaults.string(forKey: "viewMode") ?? ""
        if let newViewMode = ExtensionViewMode(rawValue: viewModeString) {
            self.viewMode = newViewMode
        }

        let sortModeString = defaults.string(forKey: "sortMode") ?? ""
        if let newSortMode = ExtensionSortMode(rawValue: sortModeString) {
            self.sortMode = newSortMode
        }

        self.showHiddenFiles = defaults.bool(forKey: "showHiddenFiles")

        if defaults.object(forKey: "showPathBar") != nil {
            self.showPathBar = defaults.bool(forKey: "showPathBar")
        }

        let displayModeString = defaults.string(forKey: "folderDisplayMode") ?? ""
        if let newDisplayMode = ExtensionFolderDisplayMode(rawValue: displayModeString) {
            self.folderDisplayMode = newDisplayMode
        }
    }
}
