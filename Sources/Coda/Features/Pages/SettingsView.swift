import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsManager
    @EnvironmentObject private var account: AccountStore
    @StateObject private var accountsPresentation = MusicAccountsPresentation()
    @Environment(\.openDestination) private var openDestination
    @StateObject private var storageModel = StorageSpaceModel()
    @State private var pendingStorageDeletion: StorageItem?
    @State private var automaticCacheLimitMB: Int?
    @State private var showsDisclaimer = false
    @StateObject private var customSourcesPresentation = CustomSourcesPresentation()
    @StateObject private var fileImporter = FilePicker()
    #if os(iOS)
    /// Edit mode for the whole Form; only the custom-source section turns it on, to reorder.
    @State private var editMode: EditMode = .inactive
    #endif

    /// iPhone presents settings in a sheet with its own stack; Mac and iPad
    /// show them in the main content column and push shared destinations.
    private enum SettingsPage: Hashable {
        case licenses
    }

    private var usesMainColumn: Bool {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .pad
        #else
        true
        #endif
    }

    var body: some View {
        // Login and custom-source sheets hang off this plain container, not the Form:
        // a sheet on the Form is rebuilt when iOS snapshots the app on the way to
        // the background, which reset a QR login the user was scanning elsewhere.
        VStack(spacing: 0) {
            settingsForm
                .accessibilityIdentifier("settingsForm")
        }
        .modifier(MusicAccountsPresenter(presentation: accountsPresentation))
        .modifier(CustomSourcesPresenter(presentation: customSourcesPresentation))
    }

    private var settingsForm: some View {
        Form {
            Group {
                MusicAccountsSection(presentation: accountsPresentation)
                #if os(macOS)

                AutoMixSettingsSection()
                #endif

                CustomSourcesSection(presentation: customSourcesPresentation)

                Section {
                    Toggle(isOn: $settings.autoPreferSource) {
                        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                            Text("播放时自动优选音源")
                            Text("每首歌开始时比对官方音源与自定义音源，能提供更高音质就自动切换")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityLabel("播放时自动优选音源")
                    Picker(selection: $settings.audioQuality) {
                        ForEach(AudioQuality.allCases) { quality in
                            Text(quality.displayName).tag(quality)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                            Text("音质")
                            Text("官方音源请求的音质档位")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Toggle(isOn: $settings.alwaysHighestAudioQuality) {
                        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                            Text("总是最高音质")
                            Text("每首歌都请求当前音源能给出的最高档位")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityLabel("总是最高音质")
                } header: {
                    Text("音源与音质")
                } footer: {
                    Text("手动挑选某个音源：在播放页底部工具栏点「音源」按钮，可看到官方各档音质与每个自定义音源的结果。")
                }

                #if os(iOS)
                Section("杂项") {
                    Picker("主题", selection: $settings.appearance) {
                        ForEach(AppAppearance.allCases) { appearance in
                            Text(appearance.displayName).tag(appearance)
                        }
                    }
                    Toggle(isOn: $settings.keepNowPlayingAwake) {
                        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                            Text("播放页常亮")
                            Text("停留在播放页时屏幕不会自动锁定")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityLabel("播放页常亮")
                    .accessibilityHint("停留在播放页时屏幕不会自动锁定")
                    Toggle(isOn: $settings.mixWithOtherApps) {
                        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                            Text("允许与其他应用同时播放")
                            Text("锁屏、控制中心与车载将不显示播放的歌曲")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityLabel("允许与其他应用同时播放")
                    .accessibilityHint("锁屏、控制中心与车载将不显示播放的歌曲")
                    Toggle(isOn: $settings.lockScreenLyrics) {
                        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                            Text("锁屏歌词")
                            Text("把当前歌词显示在锁屏和车载屏幕上，第二行为「歌名 - 歌手」")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityLabel("锁屏歌词")
                    .accessibilityHint("把当前歌词显示在锁屏和车载屏幕上")
                    Toggle(isOn: $settings.lyricsLiveActivity) {
                        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                            Text("锁屏实时活动")
                            Text("在锁屏和灵动岛显示一张小卡片，点击卡片可打开 Coda")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityLabel("锁屏实时活动")
                    .accessibilityHint("在锁屏和灵动岛显示可点击的卡片")
                    if settings.lyricsLiveActivity {
                        TextField("左侧图标（SF Symbol 名称）", text: $settings.liveActivityIcon)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityLabel("左侧图标名称")
                        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                            Text("填 SF Symbol 名称，例如 music.note、car.fill、waveform")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                        TextField("右侧文字", text: $settings.liveActivityText)
                            .accessibilityLabel("右侧文字")
                    }
                    if UIDevice.current.userInterfaceIdiom == .phone {
                        Toggle(isOn: $settings.shakeToRotate) {
                            VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                                Text("摇一摇切换横竖屏")
                                Text("开启系统竖排方向锁定时也可切换")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityLabel("摇一摇切换横竖屏")
                        .accessibilityHint("开启系统竖排方向锁定时也可切换")
                    }
                }
                #endif

                #if os(macOS)
                Section("外观") {
                    Picker("主题", selection: $settings.appearance) {
                        ForEach(AppAppearance.allCases) { appearance in
                            Text(appearance.displayName).tag(appearance)
                        }
                    }
                    Toggle("桌面歌词", isOn: $settings.showDesktopLyrics)
                    if settings.showDesktopLyrics {
                        Toggle("桌面歌词水平居中", isOn: $settings.desktopLyricsCentered)
                    }
                    Text("在屏幕上悬浮显示当前歌词，可拖动调整位置")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                #endif

                // On iPhone the sheet's openDestination closes settings first.
                StorageSpaceSections(model: storageModel, pendingDeletion: $pendingStorageDeletion,
                                     automaticLimitMB: automaticCacheLimitMB) {
                    openDestination(.downloaded)
                }

                #if os(macOS)
                Section("通用") {
                    NavigationLink(value: Destination.shortcuts) {
                        Label("快捷键", systemImage: "keyboard")
                    }
                    .pageFormNavigationRow()
                }
                #endif

                if account.provider == .netease { SyncSettingsSection() }

                if usesMainColumn {
                    AboutSections(licensesRoute: Destination.openSourceLicenses, showsDisclaimer: $showsDisclaimer)
                } else {
                    AboutSections(licensesRoute: SettingsPage.licenses, showsDisclaimer: $showsDisclaimer)
                }
            }
            .pageFormRows()
        }
        .pageFormStyle()
        .nativeTabBarScrolling()
        .filePickerHost(fileImporter)
        #if os(iOS)
        // Only while reordering accounts or custom sources: native grips, as in the play queue.
        .environment(\.editMode, $editMode)
        #endif
        // Leaving settings ends any reordering; the edit mode above resets with the page.
        .onDisappear { SettingsReordering.shared.target = nil }
        .storageSpaceHost(model: storageModel, pendingDeletion: $pendingStorageDeletion,
                          automaticLimitMB: $automaticCacheLimitMB)
        .sheet(isPresented: $showsDisclaimer) { DisclaimerView() }
        .navigationDestination(for: SettingsPage.self) { page in
            switch page {
            case .licenses:
                OpenSourceLicensesView()
            }
        }
    }

}
