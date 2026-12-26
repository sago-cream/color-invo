import PhotosUI
import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @StateObject private var model: CarrierEditorModel
    @FocusState private var carrierFieldFocused: Bool

    private var carrierSuffixBinding: Binding<String> {
        Binding(
            get: { model.carrierSuffix },
            set: { value in
                model.updateCarrierSuffix(value)
            }
        )
    }

    init(model: CarrierEditorModel = CarrierEditorModel()) {
        _model = StateObject(wrappedValue: model)
    }

#if DEBUG
    private var opensWidgetScreenshot: Bool {
        ProcessInfo.processInfo.environment["COLORINVO_SCREENSHOT_TARGET"] == "widget"
            || ProcessInfo.processInfo.arguments.contains("--screenshot-widget")
    }
#endif

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    scrollContentSections
                }
                .padding(.horizontal, 24)
                .padding(.top, 28)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .scrollDismissesKeyboard(.interactively)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(ColorInvoColor.background.ignoresSafeArea())
#if DEBUG
            .onAppear {
                guard opensWidgetScreenshot else {
                    return
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    scrollProxy.scrollTo(Self.widgetScreenshotSectionID, anchor: .top)
                }
            }
#endif
        }
        .preferredColorScheme(.light)
        .tint(ColorInvoColor.primary)
        .task {
            await model.start()
        }
    }

    private static let widgetScreenshotSectionID = "colorinvo-widget-screenshot-section"

    @ViewBuilder
    private var scrollContentSections: some View {
#if DEBUG
        if opensWidgetScreenshot {
            widgetSection
                .id(Self.widgetScreenshotSectionID)

            Color.clear
                .frame(height: 520)
        } else {
            editorSections
        }
#else
        editorSections
#endif
    }

    @ViewBuilder
    private var editorSections: some View {
        widgetSection
        carrierSection
        themeSection
    }

    private var carrierSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    Text("手機載具")
                        .colorInvoText(.heading)

                    validationBadge
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("手機載具")
                        .colorInvoText(.heading)

                    Spacer()

                    validationBadge
                }
            }

            HStack(spacing: 0) {
                Text("/")
                    .colorInvoText(.code)
                    .padding(.leading, 16)

                TextField("ABC1234", text: carrierSuffixBinding)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .keyboardType(.asciiCapable)
                    .submitLabel(.done)
                    .focused($carrierFieldFocused)
                    .colorInvoText(.code)
                    .tint(ColorInvoColor.primary)
                    .padding(.leading, 2)
                    .padding(.trailing, 16)
                    .padding(.vertical, 10)
                    .onSubmit {
                        carrierFieldFocused = false
                    }
            }
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(ColorInvoColor.surface)
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(
                                model.isValid ? ColorInvoColor.primary : ColorInvoColor.hairline,
                                lineWidth: 1
                            )
                    }
            }
        }
    }

    @ViewBuilder
    private var validationBadge: some View {
        if let validationText = model.validationText {
            HeaderStatusLabel(
                validationText,
                tone: model.isValid ? .success : .warning
            )
        }
    }

    private var themeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    Text("自由條色")
                        .colorInvoText(.heading)

                    scanReadinessStatus
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("自由條色")
                        .colorInvoText(.heading)

                    Spacer()

                    scanReadinessStatus
                }
            }

            wallpaperColorSection
            wallpaperPaletteChoices
            paletteFineTuningSection
        }
    }

    private var wallpaperColorSection: some View {
        PhotosPicker(
            selection: $model.wallpaperPickerItem,
            matching: .images,
            photoLibrary: .shared()
        ) {
            Label("匯入桌布", systemImage: "photo.on.rectangle")
                .colorInvoText(.control)
                .foregroundStyle(ColorInvoColor.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(ColorInvoColor.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(model.isAnalyzingWallpaper)
        .colorInvoDisabledState(model.isAnalyzingWallpaper)
        .onChange(of: model.wallpaperPickerItem) { _, item in
            model.loadWallpaperPalettes(from: item)
        }
    }

    private var wallpaperPaletteChoices: some View {
        VStack(alignment: .leading, spacing: 8) {
            paletteStatus
            paletteButtonRow(model.wallpaperPalettes)
        }
    }

    @ViewBuilder
    private var paletteStatus: some View {
        if model.isAnalyzingWallpaper {
            Label("正在分析桌布…", systemImage: "sparkles")
                .colorInvoText(.secondary)
                .frame(minHeight: 40, alignment: .leading)
        } else if let wallpaperStatusText = model.wallpaperStatusText {
            Text(wallpaperStatusText)
                .colorInvoText(.secondary)
                .frame(minHeight: 40, alignment: .leading)
        }
    }

    private func paletteButtonRow(_ palettes: [BarcodePalette]) -> some View {
        let isDisabled = !model.hasWallpaperColors || model.isAnalyzingWallpaper

        return HStack(spacing: 12) {
            Text("桌布配色")
                .colorInvoText(.secondary)

            Spacer()

            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { index in
                    let palette = palettes.indices.contains(index) ? palettes[index] : nil
                    let isSelected = index == model.selectedWallpaperPaletteIndex

                    Button {
                        if let palette {
                            model.selectPalette(palette)
                        }
                    } label: {
                        PaletteColorDot(
                            palette: palette,
                            isSelected: isSelected
                        )
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .buttonStyle(.plain)
                    .disabled(
                        palette == nil
                            || isDisabled
                    )
                    .colorInvoDisabledState(palette == nil && !isDisabled)
                    .accessibilityLabel(
                        palette == nil
                            ? "條碼配色 \(index + 1)，尚未產生"
                            : "條碼配色 \(index + 1)"
                    )
                    .accessibilityValue(isSelected ? "selected" : "not selected")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityIdentifier("wallpaperPaletteOption.\(index)")
                }
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .frame(maxWidth: .infinity)
        .frame(height: 44)
        .background(ColorInvoColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(ColorInvoColor.hairline, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .colorInvoDisabledState(isDisabled)
    }

    private var paletteFineTuningSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Text("手動微調")
                    .colorInvoText(.secondary)

                Spacer()

                Button {
                    model.resetPaletteToWallpaper()
                } label: {
                    Label("重設", systemImage: "arrow.counterclockwise")
                        .colorInvoText(.control)
                        .foregroundStyle(ColorInvoColor.primary)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .disabled(!model.canResetWallpaperPalette)
                .colorInvoDisabledState(!model.canResetWallpaperPalette)
                .accessibilityIdentifier("resetWallpaperPaletteButton")
            }

            customColorSection
        }
    }

    private var customColorSection: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 8) {
                    backgroundColorPicker
                    barColorPicker
                }
            } else {
                HStack(spacing: 8) {
                    backgroundColorPicker
                    barColorPicker
                }
            }
        }
    }

    private var backgroundColorPicker: some View {
        compactColorPicker(
            title: "背景",
            color: Binding(
                get: { model.draftPalette.backgroundColor.color },
                set: { color in
                    model.updateBackgroundColor(color)
                }
            )
        )
    }

    private var barColorPicker: some View {
        compactColorPicker(
            title: "條碼",
            color: Binding(
                get: { model.draftPalette.barColor.color },
                set: { color in
                    model.updateBarColor(color)
                }
            )
        )
    }

    private func compactColorPicker(
        title: String,
        color: Binding<Color>
    ) -> some View {
        let identifier = title == "背景" ? "backgroundColorPicker" : "barColorPicker"

        return ColorPicker(title, selection: color, supportsOpacity: false)
            .colorInvoText(.control)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .background(ColorInvoColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(ColorInvoColor.hairline, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .accessibilityIdentifier(identifier)
    }

    private var showsBarcodeValueBinding: Binding<Bool> {
        Binding(
            get: { model.showsBarcodeValue },
            set: { model.setShowsBarcodeValue($0) }
        )
    }

    private var decorationBinding: Binding<CarrierDecoration> {
        Binding(
            get: { model.decoration },
            set: { model.setDecoration($0) }
        )
    }

    private var scanReadinessStatus: some View {
        HeaderStatusLabel(
            model.draftPalette.meetsCommercialGuidance ? "適合掃描" : "對比不足",
            tone: model.draftPalette.meetsCommercialGuidance ? .success : .warning,
            accessibilityLabel: model.draftPalette.standardMessage
        )
    }

    private var widgetSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    Text("載具小工具")
                        .colorInvoText(.heading)

                    widgetSaveStatus
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("載具小工具")
                        .colorInvoText(.heading)

                    Spacer()

                    widgetSaveStatus
                }
            }

            Picker("小工具樣式", selection: decorationBinding) {
                Text("貓貓").tag(CarrierDecoration.cat)
                Text("顏料").tag(CarrierDecoration.wave)
                Text("極簡").tag(CarrierDecoration.none)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(minHeight: 44)
            .accessibilityLabel("小工具樣式")
            .accessibilityIdentifier("decorationPicker")

            ZStack {
                WallpaperPreviewBackground(preview: model.wallpaperPreviewImage)

                CarrierWidgetContentView(
                    carrierCode: model.previewCode,
                    palette: model.draftPalette,
                    dominantColors: model.wallpaperDominantColors,
                    waveColor: model.selectedWaveColor,
                    showsWave: model.decoration.showsWave,
                    showsBarcodeValue: model.showsBarcodeValue,
                    showsCat: model.decoration.showsCat,
                    emptyStateText: "輸入載具即可預覽"
                )
                .aspectRatio(329 / 155, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: .black.opacity(0.16), radius: 12, x: 0, y: 8)
                .padding(16)
            }
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(.black.opacity(0.10), lineWidth: 1)
            }

            Toggle(isOn: showsBarcodeValueBinding) {
                Text("顯示載具文字")
                    .colorInvoText(.control)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 52)
            .background(ColorInvoColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(ColorInvoColor.hairline, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .accessibilityIdentifier("showsBarcodeValueToggle")
        }
    }

    private var widgetSaveStatus: some View {
        HeaderStatusLabel(
            model.widgetStatusText,
            tone: model.isSavingSettings ? .neutral : .success,
            systemImage: model.isSavingSettings ? "arrow.triangle.2.circlepath" : nil
        )
    }
}

private enum HeaderStatusTone {
    case success
    case warning
    case neutral

    var color: Color {
        switch self {
        case .success:
            ColorInvoColor.success
        case .warning:
            ColorInvoColor.warning
        case .neutral:
            ColorInvoColor.muted
        }
    }

    var systemImage: String {
        switch self {
        case .success:
            "checkmark.circle.fill"
        case .warning:
            "exclamationmark.triangle.fill"
        case .neutral:
            "clock"
        }
    }
}

private struct HeaderStatusLabel: View {
    let text: String
    let tone: HeaderStatusTone
    let systemImage: String
    let accessibilityText: String

    init(
        _ text: String,
        tone: HeaderStatusTone,
        systemImage: String? = nil,
        accessibilityLabel: String? = nil
    ) {
        self.text = text
        self.tone = tone
        self.systemImage = systemImage ?? tone.systemImage
        accessibilityText = accessibilityLabel ?? text
    }

    var body: some View {
        Label {
            Text(text)
                .colorInvoText(.secondary)
                .foregroundStyle(tone.color)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .font(.callout)
                .foregroundStyle(tone.color)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }
}

private struct PaletteColorDot: View {
    let palette: BarcodePalette?
    let isSelected: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(isSelected ? ColorInvoColor.primarySoft : ColorInvoColor.surface)
                .frame(width: 40, height: 40)

            ZStack {
                Circle()
                    .fill(palette?.backgroundColor.color ?? ColorInvoColor.surface)

                HStack(spacing: 0) {
                    Rectangle()
                        .fill(palette?.barColor.color ?? ColorInvoColor.primarySoft)

                    Color.clear
                }
            }
            .frame(width: 28, height: 28)
            .clipShape(Circle())
            .overlay {
                Circle()
                    .strokeBorder(ColorInvoColor.hairline, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .overlay {
                Circle()
                    .strokeBorder(
                        isSelected ? ColorInvoColor.primary : .clear,
                        lineWidth: 4
                    )
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .topTrailing) {
            if isSelected {
                SelectionCheckmark()
            }
        }
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
    }
}

private struct SelectionCheckmark: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(ColorInvoColor.primary)

            Image(systemName: "checkmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    }
}

private struct WallpaperPreviewBackground: View {
    let preview: WallpaperPreviewImage?

    var body: some View {
        ZStack {
            if let preview {
                Image(uiImage: preview.image)
                    .resizable()
                    .scaledToFill()

                Color.white.opacity(0.52)
            } else {
                ColorInvoColor.primarySoft
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private enum ColorInvoTextStyle {
    case heading
    case control
    case secondary
    case code
}

private struct ColorInvoTextStyleModifier: ViewModifier {
    let style: ColorInvoTextStyle

    func body(content: Content) -> some View {
        switch style {
        case .heading:
            content
                .font(.headline)
                .foregroundStyle(ColorInvoColor.text)
        case .control:
            content
                .font(.callout.weight(.semibold))
                .foregroundStyle(ColorInvoColor.text)
        case .secondary:
            content
                .font(.callout.weight(.semibold))
                .foregroundStyle(ColorInvoColor.muted)
        case .code:
            content
                .font(.system(.body, design: .monospaced, weight: .semibold))
                .foregroundStyle(ColorInvoColor.text)
        }
    }
}

private extension View {
    nonisolated func colorInvoText(_ style: ColorInvoTextStyle) -> some View {
        modifier(ColorInvoTextStyleModifier(style: style))
    }

    nonisolated func colorInvoDisabledState(_ isDisabled: Bool) -> some View {
        opacity(isDisabled ? ColorInvoControlState.disabledOpacity : 1)
    }
}

private enum ColorInvoControlState {
    static let disabledOpacity = 0.44
}

private enum ColorInvoColor {
    static let primary = Color(red: 0 / 255, green: 126 / 255, blue: 168 / 255)
    static let attention = Color(red: 180 / 255, green: 98 / 255, blue: 20 / 255)
    static let background = Color.white
    static let surface = Color.white
    static let primarySoft = Color(red: 234 / 255, green: 248 / 255, blue: 255 / 255)
    static let hairline = Color(red: 216 / 255, green: 230 / 255, blue: 238 / 255)
    static let text = Color(red: 17 / 255, green: 24 / 255, blue: 39 / 255)
    static let muted = Color(red: 82 / 255, green: 96 / 255, blue: 106 / 255)
    static let success = primary
    static let warning = attention
}

#Preview {
    ContentView()
}
