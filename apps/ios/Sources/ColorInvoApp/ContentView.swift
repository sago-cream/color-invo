import PhotosUI
import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var model: CarrierEditorModel
    @FocusState private var carrierFieldFocused: Bool
    @State private var carrierFieldBounds = CGRect.zero
    @State private var panel: Panel = .carrier
    @State private var showingGuide = false
    @State private var loaded = false
    private enum PaletteSource: String { case featured, wallpaper, custom = "saved" }
    @State private var paletteSource: PaletteSource = .featured
    @State private var selectedCard: BarcodePalette?
    @State private var namingPalette = false
    @State private var deletingPalette = false
    @State private var paletteName = ""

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
        Group {
#if DEBUG
            if opensWidgetScreenshot {
                // The App Store composer crops this centered, full-width artwork.
                scaledWidgetArtwork(model.decoration)
                    .aspectRatio(329 / 155, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
            } else {
                editor
            }
#else
            editor
#endif
        }
        .tint(ColorInvoColor.primary)
        .task {
            guard !loaded else { return }
            await model.start()
            panel = model.isValid ? (model.canCreateSettings ? .style : .colors) : .carrier
            paletteSource = model.draftPalette.meetsCommercialGuidance ? (model.hasWallpaperColors ? .wallpaper : .featured) : .custom
            loaded = true
        }
        .onChange(of: model.draftSettings) { _, _ in model.persistDraft() }
        .onChange(of: panel) { _, _ in
            carrierFieldFocused = false
            selectedCard = nil
        }
        .onChange(of: paletteSource) { _, _ in selectedCard = nil }
        .onChange(of: model.draftPalette) { _, palette in
            if selectedCard?.hasSameColors(as: palette) != true { selectedCard = nil }
        }
        .alert(model.currentSavedPalette == nil ? "另存配色" : "重新命名", isPresented: $namingPalette) {
            TextField("配色名稱", text: $paletteName)
            Button("取消", role: .cancel) {}
            Button("儲存") {
                model.savePalette(named: paletteName)
            }
            .disabled(paletteName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .sheet(isPresented: $showingGuide) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack {
                        Text("加入主畫面").font(.title2.bold())
                        Spacer()
                        Button("完成") { showingGuide = false }
                            .buttonStyle(EditorLinkStyle())
                            .accessibilityIdentifier("closeGuide")
                    }
                    installInstruction(number: 1, text: "長按主畫面空白處。")
                    installInstruction(number: 2, text: "點選「編輯」或「＋」，再選擇「加入小工具」。")
                    installInstruction(number: 3, text: "搜尋「條色盤」，加入後點選「完成」。")
                }.padding(24)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private var editor: some View {
        GeometryReader { proxy in
            VStack(spacing: 8) {
                HStack {
                    HStack(spacing: 8) {
                        if !dynamicTypeSize.isAccessibilitySize {
                            Image("BrandIcon").resizable().frame(width: 32, height: 32)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .accessibilityHidden(true)
                        }
                        Text("app.title").font(.system(.title2, design: .rounded, weight: .bold))
                            .tracking(-0.7).foregroundStyle(ColorInvoColor.text)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if !carrierFieldFocused && model.hasEdits {
                        widgetActions
                    }
                    Button {
                        carrierFieldFocused = false
                        showingGuide = true
                    } label: {
                        Image(systemName: "questionmark.circle").font(.title2)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("加入主畫面")
                    .accessibilityIdentifier("widgetHelp")
                }
                if model.isValid {
                    // Keep the preview fixed unless the keyboard leaves too little room for entry.
                    let preferred = min(192, proxy.size.width * 0.44)
                    let reserve: CGFloat = dynamicTypeSize.isAccessibilitySize ? 328 : 268
                    widgetPreview(height: min(preferred, max(88, proxy.size.height - reserve)))
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        switch panel {
                        case .carrier: carrierSection
                        case .style: widgetSection
                        case .colors: themeSection
                        }
                    }
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                }
                .id(panel)
                .scrollDismissesKeyboard(.interactively)
                if carrierFieldFocused {
                    Button { carrierFieldFocused = false } label: {
                        Image(systemName: "keyboard.chevron.compact.down")
                            .font(.title3)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("收起鍵盤")
                    .accessibilityIdentifier("dismissCarrierKeyboard")
                    .frame(maxWidth: .infinity, alignment: .trailing)
                } else {
                    bottomControls
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .background(ColorInvoColor.background.ignoresSafeArea())
            .coordinateSpace(name: "editor")
            .contentShape(Rectangle())
            .simultaneousGesture(SpatialTapGesture(coordinateSpace: .named("editor")).onEnded { tap in
                if carrierFieldFocused && !carrierFieldBounds.contains(tap.location) {
                    carrierFieldFocused = false
                }
            })
            .disabled(!loaded)
        }
    }

    private var panelPicker: some View {
        HStack(spacing: 0) {
            ForEach(Panel.allCases, id: \.self) { item in
                let selected = panel == item
                Button { panel = item } label: {
                    Text(item.label)
                        .font(.subheadline.weight(selected ? .bold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(ColorInvoColor.text)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(ColorInvoColor.text.opacity(selected ? 0.10 : 0), in: Capsule())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("panel.\(item.rawValue)")
            }
        }
        .padding(2)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .floatingSurface()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("我的小工具")
    }

    private func installInstruction(number: Int, text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .colorInvoText(.control)
                .foregroundStyle(ColorInvoColor.primary)
                .frame(width: 28, height: 28)
                .background(ColorInvoColor.primarySoft, in: Circle())
            Text(text)
                .font(.body)
                .foregroundStyle(ColorInvoColor.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var sampleCode: String { model.isValid ? model.previewCode : "/ABC1234" }

    private var carrierSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("手機載具").colorInvoText(.heading)
                Spacer()
                if !model.isValid && !model.hasCarrierError {
                    Text("\(model.carrierSuffix.count) / 7")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(ColorInvoColor.muted)
                        .accessibilityIdentifier("carrierProgress")
                }
            }
            HStack(spacing: 0) {
                Text("/")
                    .colorInvoText(.code)
                    .padding(.leading, 16)

                TextField("ABC1234", text: carrierSuffixBinding)
                    .accessibilityLabel("手機載具")
                    .accessibilityIdentifier("carrierCodeField")
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .keyboardType(.asciiCapable)
                    .submitLabel(model.isValid ? .next : .done)
                    .focused($carrierFieldFocused)
                    .colorInvoText(.code)
                    .tracking(3)
                    .tint(ColorInvoColor.primary)
                    .padding(.leading, 2)
                    .padding(.trailing, 16)
                    .padding(.vertical, 12)
                    .onSubmit {
                        carrierFieldFocused = false
                        if model.isValid { panel = .style }
                    }
            }
            .contentShape(Rectangle())
            .onTapGesture { carrierFieldFocused = true }
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .named("editor"))
            } action: { carrierFieldBounds = $0 }
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(ColorInvoColor.surface)
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(
                                model.hasCarrierError ? ColorInvoColor.warning : carrierFieldFocused ? ColorInvoColor.primary : ColorInvoColor.hairline,
                                lineWidth: 1
                            )
                    }
            }
            if model.hasCarrierError {
                Text("請輸入 7 碼，可用英文字母、數字或符號（+、-、.）。")
                    .font(.callout).foregroundStyle(ColorInvoColor.warning)
            }
        }
        .padding(20)
        .background(ColorInvoColor.surface, in: RoundedRectangle(cornerRadius: 24))
        .shadow(color: Color.black.opacity(0.06), radius: 10, y: 4)
    }

    private func sourceTab(_ title: LocalizedStringKey, _ source: PaletteSource) -> some View {
        let selected = source == paletteSource
        return Button { paletteSource = source } label: {
            Text(title).font(.body.weight(.semibold))
                .foregroundStyle(selected ? ColorInvoColor.text : ColorInvoColor.muted)
                .frame(minWidth: 44, minHeight: 44)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(selected ? ColorInvoColor.text : .clear).frame(height: 2)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var themeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 20) {
                sourceTab("精選", .featured)
                sourceTab("桌布", .wallpaper)
                sourceTab("自訂", .custom)
            }
            switch paletteSource {
            case .featured:
                Text("精選配色").font(.headline)
                paletteGrid(BarcodePalette.featured, source: .featured)
            case .wallpaper:
                VStack(spacing: 0) {
                    wallpaperColorSection
                    if model.wallpaperPreviewImage != nil {
                        Divider().padding(.horizontal, 12)
                        Toggle("預覽桌布", isOn: $model.showsWallpaper)
                            .colorInvoText(.control)
                            .frame(minHeight: 52)
                            .padding(.horizontal, 12)
                            .contentShape(Rectangle())
                            .onTapGesture { model.showsWallpaper.toggle() }
                            .tint(ColorInvoColor.switchTint)
                            .accessibilityIdentifier("showWallpaper")
                    }
                }
                .background(ColorInvoColor.surface, in: RoundedRectangle(cornerRadius: 20))
                wallpaperPaletteChoices
            case .custom:
                customColors
            }
            if !model.draftPalette.meetsCommercialGuidance {
                Text(LocalizedStringKey(model.draftPalette.standardMessage))
                    .font(.callout)
                    .foregroundStyle(ColorInvoColor.warning)
            }
            if paletteSource == .custom && !model.savedPalettes.isEmpty {
                Text("我的配色").font(.headline)
                paletteGrid(model.savedPalettes, source: .custom)
            }
        }
    }

    @ViewBuilder
    private var customColors: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            backgroundColorPicker
            barColorPicker
        }
    }

    @ViewBuilder
    private var bottomControls: some View {
        let custom = panel == .colors && paletteSource == .custom
        let showsSave = custom && model.currentSavedPalette == nil
        if custom, let saved = model.currentSavedPalette, selectedCard?.hasSameColors(as: saved) == true {
            HStack(spacing: 12) {
                Button { selectedCard = nil } label: {
                    Image(systemName: "xmark").frame(width: 48, height: 48)
                }
                .accessibilityLabel("完成")
                .accessibilityIdentifier("closePaletteActions")
                Spacer(minLength: 0)
                Button {
                    paletteName = saved.name
                    namingPalette = true
                } label: {
                    ViewThatFits(in: .horizontal) {
                        Label("重新命名", systemImage: "pencil")
                            .font(.body.weight(.semibold))
                            .padding(.horizontal, 16)
                            .fixedSize()
                        Image(systemName: "pencil").frame(width: 48)
                    }
                    .frame(minHeight: 48)
                }
                .accessibilityLabel("重新命名")
                .accessibilityValue(Text(verbatim: saved.name))
                .accessibilityIdentifier("renamePalette")
                Spacer(minLength: 0)
                Button(role: .destructive) { deletingPalette = true } label: {
                    Image(systemName: "trash").frame(width: 48, height: 48)
                }
                .accessibilityLabel("刪除配色")
                .accessibilityValue(Text(verbatim: saved.name))
                .accessibilityIdentifier("deletePalette")
            }
            .buttonStyle(PaletteActionStyle())
            .alert("刪除配色", isPresented: $deletingPalette) {
                Button("取消", role: .cancel) {}
                Button("刪除", role: .destructive) {
                    model.deleteCurrentPalette()
                    selectedCard = nil
                }
            } message: { Text(verbatim: saved.name) }
        } else {
            HStack(spacing: 12) {
                panelPicker
                if showsSave {
                    Button {
                        paletteName = ""
                        namingPalette = true
                    } label: {
                        Image(systemName: "bookmark").frame(width: 48, height: 48)
                    }
                    .buttonStyle(PaletteActionStyle())
                    .disabled(model.isAnalyzingWallpaper)
                    .accessibilityLabel("另存配色")
                    .accessibilityIdentifier("savePalette")
                    .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: showsSave)
        }
    }

    private var wallpaperColorSection: some View {
        PhotosPicker(
            selection: $model.wallpaperPickerItem,
            matching: .images,
            photoLibrary: .shared()
        ) {
            HStack(spacing: 12) {
                if let preview = model.wallpaperPreviewImage {
                    Image(uiImage: preview.image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: "photo.on.rectangle")
                        .font(.title2)
                        .frame(width: 48, height: 48)
                }
                Text(model.wallpaperPreviewImage == nil ? "匯入桌布" : "更換桌布")
                    .colorInvoText(.control)
                Spacer()
                Image(systemName: "chevron.right")
                    .accessibilityHidden(true)
            }
            .foregroundStyle(ColorInvoColor.primary)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.isAnalyzingWallpaper)
        .colorInvoDisabledState(model.isAnalyzingWallpaper)
        .accessibilityIdentifier("importWallpaperButton")
        .onChange(of: model.wallpaperPickerItem) { _, item in
            model.loadWallpaperPalettes(from: item)
        }
    }

    private var wallpaperPaletteChoices: some View {
        VStack(alignment: .leading, spacing: 8) {
            paletteStatus
            if model.hasWallpaperColors {
                Text("桌布配色").font(.headline)
                paletteGrid(model.wallpaperPalettes, source: .wallpaper)
            }
        }
    }

    private func paletteGrid(_ palettes: [BarcodePalette], source: PaletteSource) -> some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 1 : dynamicTypeSize > .large ? 2 : 3
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(Array(palettes.enumerated()), id: \.offset) { index, palette in
                let selected = palette.hasSameColors(as: model.draftPalette)
                let name = source == .custom ? Text(verbatim: palette.name)
                    : source == .featured ? Text(LocalizedStringKey(palette.name)) : Text("桌布配色 \(index + 1)")
                Button {
                    if source == .wallpaper { model.selectPalette(palette) }
                    else if !selected { model.applySavedPalette(palette) }
                    if source == .custom { selectedCard = palette }
                } label: {
                    VStack(spacing: 6) {
                        scaledWidgetArtwork(model.decoration, palette: palette)
                            .aspectRatio(329 / 155, contentMode: .fit)
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.black.opacity(0.12)))
                            .padding(4)
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? ColorInvoColor.text : .clear, lineWidth: 2))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                        name.font(.subheadline.weight(.medium))
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    }
                    .padding(4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(model.isAnalyzingWallpaper)
                .accessibilityLabel(name)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityValue(Text(verbatim: "\(palette.backgroundColor.hexString), \(palette.barColor.hexString)"))
                .accessibilityIdentifier("\(source.rawValue)PaletteOption.\(index)")
            }
        }
    }

    @ViewBuilder
    private var paletteStatus: some View {
        if model.isAnalyzingWallpaper {
            HStack(spacing: 8) {
                ProgressView()
                Text("正在分析桌布…").colorInvoText(.secondary)
            }
            .frame(minHeight: 44)
        } else if let wallpaperStatusText = model.wallpaperStatusText {
            Text(LocalizedStringKey(wallpaperStatusText))
                .colorInvoText(.secondary)
                .frame(minHeight: 44, alignment: .leading)
        }
    }

    private var backgroundColorPicker: some View {
        PaletteColorButton(title: "背景", identifier: "backgroundColorPicker",
                           color: model.draftPalette.backgroundColor, update: model.updateBackgroundColor)
    }

    private var barColorPicker: some View {
        PaletteColorButton(title: "條碼", identifier: "barColorPicker",
                           color: model.draftPalette.barColor, update: model.updateBarColor)
    }

    private var showsBarcodeValueBinding: Binding<Bool> {
        Binding(
            get: { model.showsBarcodeValue },
            set: { model.setShowsBarcodeValue($0) }
        )
    }

    private var widgetSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach([CarrierDecoration.cat, .wave, .none], id: \.self) { decoration in
                styleCard(decoration)
            }

            Toggle(isOn: showsBarcodeValueBinding) {
                Text("顯示載具號碼")
                    .colorInvoText(.control)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
            .onTapGesture { model.setShowsBarcodeValue(!model.showsBarcodeValue) }
            .tint(ColorInvoColor.switchTint)
            .accessibilityIdentifier("showsBarcodeValueToggle")
        }
    }

    private func styleCard(_ decoration: CarrierDecoration) -> some View {
        let isSelected = model.decoration == decoration
        return Button { model.setDecoration(decoration) } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 12) {
                        styleThumbnail(decoration)
                            .aspectRatio(329 / 155, contentMode: .fit)
                        styleCardLabel(decoration)
                    }
                } else {
                    HStack(spacing: 16) {
                        styleCardLabel(decoration)
                        styleThumbnail(decoration)
                            .frame(width: 144, height: 68)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(isSelected ? ColorInvoColor.text.opacity(0.09) : .clear,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(decoration.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("decorationOption.\(decoration.rawValue)")
    }

    private func styleCardLabel(_ decoration: CarrierDecoration) -> some View {
        Text(decoration.title)
            .font(.title3.weight(model.decoration == decoration ? .bold : .regular))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func styleThumbnail(_ decoration: CarrierDecoration) -> some View {
        scaledWidgetArtwork(decoration)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.black.opacity(0.10), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }

    private func widgetPreview(height: CGFloat) -> some View {
        scaledWidgetArtwork(model.decoration)
            .accessibilityIdentifier("carrierPreview")
            .shadow(color: .black.opacity(0.16), radius: 8, y: 4)
            .padding(height < 128 ? 8 : 20)
            .frame(height: height)
            .background { WallpaperPreviewBackground(preview: model.showsWallpaper ? model.wallpaperPreviewImage : nil) }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .allowsHitTesting(false)
    }

    private func scaledWidgetArtwork(_ decoration: CarrierDecoration, palette: BarcodePalette? = nil) -> some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 329, geometry.size.height / 155)
            CarrierWidgetContentView(
                carrierCode: sampleCode,
                palette: palette ?? model.draftPalette,
                showsWave: decoration.showsWave,
                showsBarcodeValue: model.showsBarcodeValue,
                showsCat: decoration.showsCat,
                emptyStateText: "輸入載具即可預覽"
            )
            .frame(width: 329, height: 155)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: 329 * scale, height: 155 * scale, alignment: .topLeading)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("手機條碼 \(model.previewCode)"))
    }

    @ViewBuilder
    private var widgetActions: some View {
        Button {
            model.revert()
            if !model.isValid { panel = .carrier }
        } label: {
            Image(systemName: "arrow.uturn.backward").frame(width: 44, height: 44)
        }
        .accessibilityLabel("還原修改")
        .accessibilityIdentifier("revertWidget")
        .disabled(model.isAnalyzingWallpaper)

        if model.canCreateSettings {
            Button("套用") { model.applyToWidget() }
                .buttonStyle(ApplyButtonStyle())
                .disabled(model.isAnalyzingWallpaper)
                .accessibilityIdentifier("applyWidget")
        }
    }
}

private struct PaletteColorButton: View {
    let title: LocalizedStringKey
    let identifier: String
    let color: RGBAColor
    let update: (Color) -> Void
    @State private var presented = false

    var body: some View {
        Button { presented = true } label: {
            HStack {
                Text(title).colorInvoText(.control)
                Spacer()
                Circle().fill(color.color)
                    .overlay(Circle().strokeBorder(ColorInvoColor.hairline, lineWidth: 1))
                    .frame(width: 28, height: 28)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 52)
            .background(ColorInvoColor.surface, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorInvoColor.hairline))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityValue(Text(verbatim: color.hexString))
        .sheet(isPresented: $presented) {
            PalettePicker(initialColor: color.color, update: update)
                .presentationDetents([.height(540), .large])
        }
    }
}

private struct PalettePicker: UIViewControllerRepresentable {
    let initialColor: Color
    let update: (Color) -> Void

    func makeUIViewController(context: Context) -> UIColorPickerViewController {
        let picker = UIColorPickerViewController()
        picker.supportsAlpha = false
        picker.selectedColor = UIColor(initialColor)
        picker.delegate = context.coordinator
        picker.view.accessibilityIdentifier = "paletteColorSheet"
        return picker
    }

    func updateUIViewController(_ picker: UIColorPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(update: update) }

    final class Coordinator: NSObject, UIColorPickerViewControllerDelegate {
        let update: (Color) -> Void
        init(update: @escaping (Color) -> Void) { self.update = update }

        func colorPickerViewController(_ viewController: UIColorPickerViewController,
                                       didSelect color: UIColor, continuously: Bool) {
            update(Color(uiColor: color))
        }
    }
}

private struct PaletteActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .foregroundStyle(ColorInvoColor.text)
            .contentShape(Capsule())
        label.floatingSurface(interactive: true)
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

private extension View {
    @ViewBuilder
    func floatingSurface(interactive: Bool = false) -> some View {
        if #available(iOS 26, *) {
            glassEffect(interactive ? .regular.interactive() : .regular, in: Capsule())
        } else {
            background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(ColorInvoColor.hairline))
        }
    }
}

private struct ApplyButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let fill = enabled ? ColorInvoColor.primary : ColorInvoColor.board
        let label = enabled ? ColorInvoColor.background : ColorInvoColor.muted
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(label)
            .padding(.horizontal, 16)
            .frame(minHeight: 36)
            .background(fill, in: Capsule())
            .overlay {
                if enabled && configuration.isPressed {
                    Capsule().fill(label.opacity(0.12))
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

private struct EditorLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold))
            .foregroundStyle(ColorInvoColor.primary)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

private enum Panel: String, CaseIterable {
    case carrier, style, colors

    var label: LocalizedStringKey {
        switch self {
        case .carrier: "載具"
        case .style: "樣式"
        case .colors: "配色"
        }
    }
}

private extension CarrierDecoration {
    var title: LocalizedStringKey {
        switch self {
        case .cat: "貓貓"
        case .wave: "顏料"
        case .none: "極簡"
        }
    }
}

private struct WallpaperPreviewBackground: View {
    let preview: WallpaperPreviewImage?

    var body: some View {
        // Paint within the preview bounds. A scaled-to-fill portrait image can
        // otherwise enlarge the accessibility frame over adjacent controls.
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            guard let image = preview?.image, image.size.width > 0, image.size.height > 0 else {
                context.fill(Path(bounds), with: .color(ColorInvoColor.board))
                var dots = Path()
                for y in stride(from: CGFloat(8), to: size.height, by: 16) {
                    for x in stride(from: CGFloat(8), to: size.width, by: 16) {
                        dots.addEllipse(in: CGRect(x: x, y: y, width: 2, height: 2))
                    }
                }
                context.fill(dots, with: .color(ColorInvoColor.text.opacity(0.13)))
                return
            }
            let scale = max(size.width / image.size.width, size.height / image.size.height)
            let width = image.size.width * scale
            let height = image.size.height * scale
            // Show the top widget row on portrait wallpapers. Keep landscape art centered.
            let verticalAnchor: CGFloat = image.size.height > image.size.width ? 0.1 : 0.5
            context.draw(Image(uiImage: image), in: CGRect(
                x: (size.width - width) / 2, y: (size.height - height) * verticalAnchor,
                width: width, height: height
            ))
        }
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
                .font(.system(.headline, design: .rounded, weight: .bold))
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
                .font(.system(.title2, design: .monospaced, weight: .bold))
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
    private static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }

    static let text = adaptive(0x1F1F29, 0xFAF9F6)
    static let primary = text
    static let background = adaptive(0xFAFAFA, 0x141417)
    static let surface = Color(uiColor: .secondarySystemGroupedBackground)
    static let board = adaptive(0xEDEDEF, 0x333338)
    static let primarySoft = adaptive(0xECECEF, 0x303034)
    static let hairline = adaptive(0xD9D9DE, 0x515156)
    static let muted = adaptive(0x5C5C63, 0xBDBDC5)
    static let switchTint = adaptive(0x1F1F29, 0x087F64)
    static let warning = adaptive(0xB04014, 0xFFAA83)
}

#Preview {
    ContentView()
}
