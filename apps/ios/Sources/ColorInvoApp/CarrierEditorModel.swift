import Foundation
import PhotosUI
import SwiftUI
import UIKit
import WidgetKit

@MainActor
final class CarrierEditorModel: ObservableObject {

    @Published private(set) var draftCode = ""
    @Published private(set) var draftPalette: BarcodePalette = .classic
    @Published private(set) var wallpaperBasePalette: BarcodePalette?
    @Published private(set) var savedSettings: CarrierSettings = .empty
    @Published var wallpaperPickerItem: PhotosPickerItem?
    @Published private(set) var wallpaperPreviewImage: WallpaperPreviewImage?
    @Published private(set) var wallpaperPalettes: [BarcodePalette] = []
    @Published private(set) var wallpaperDominantColors: [RGBAColor] = []
    @Published private(set) var waveColor: RGBAColor?
    @Published private(set) var wallpaperStatusText: String?
    @Published private(set) var isAnalyzingWallpaper = false
    @Published private(set) var decoration: CarrierDecoration = .cat
    @Published private(set) var showsBarcodeValue = true

    @Published var showsWallpaper = !UserDefaults.standard.bool(forKey: "hideWallpaper") {
        didSet { UserDefaults.standard.set(!showsWallpaper, forKey: "hideWallpaper") }
    }

    @Published private(set) var savedPalettes: [BarcodePalette] = {
        guard let data = UserDefaults.standard.data(forKey: "savedPalettes") else { return [] }
        return (try? JSONDecoder().decode([BarcodePalette].self, from: data)) ?? []
    }()

    var currentSavedPalette: BarcodePalette? {
        savedPalettes.first { $0.hasSameColors(as: draftPalette) }
    }

    func savePalette(named name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var palette = draftPalette
        palette.name = trimmed
        if let index = savedPalettes.firstIndex(where: { $0.hasSameColors(as: palette) }) {
            savedPalettes[index] = palette
        } else {
            savedPalettes.insert(palette, at: 0)
        }
        persistPalettes()
    }

    func deleteCurrentPalette() {
        savedPalettes.removeAll { $0.hasSameColors(as: draftPalette) }
        persistPalettes()
    }

    private func persistPalettes() {
        guard let data = try? JSONEncoder().encode(savedPalettes) else { return }
        UserDefaults.standard.set(data, forKey: "savedPalettes")
    }

    func applySavedPalette(_ palette: BarcodePalette) {
        updatePalette(BarcodePalette(name: "自訂", barColor: palette.barColor, backgroundColor: palette.backgroundColor))
    }

    private var importedColors: [RGBAColor] = []
    private let pipeline: CarrierAppPipeline
    private var wallpaperTask: Task<Void, Never>?
    private var wallpaperRequestID = UUID()
    private var hasLoadedInitialState = false
    private var isLoadingInitialState = false
    private var paletteRevision = 0

    init(pipeline: CarrierAppPipeline = CarrierAppPipeline()) {
        self.pipeline = pipeline
    }

    deinit {
        wallpaperTask?.cancel()
    }

    var normalizedCode: String {
        CarrierCode.normalize(draftCode)
    }

    var previewCode: String {
        normalizedCode.isEmpty ? "/ABC1234" : normalizedCode
    }

    var isValid: Bool {
        CarrierCode.isValid(normalizedCode)
    }

    var canCreateSettings: Bool {
        isValid && draftPalette.meetsCommercialGuidance
    }

    var draftSettings: CarrierSettings {
        CarrierSettings(
            carrierCode: normalizedCode,
            palette: draftPalette,
            wallpaperBasePalette: wallpaperBasePalette,
            wallpaperDominantColors: wallpaperDominantColors,
            waveColor: waveColor,
            decoration: decoration,
            showsBarcodeValue: showsBarcodeValue
        )
    }

    func waveColor(for palette: BarcodePalette?) -> RGBAColor? {
        if let palette, let index = wallpaperPalettes.firstIndex(of: palette) {
            return importedColors.indices.contains(index) ? importedColors[index] : importedColors.first
        }
        return waveColor
    }

    var canResetWallpaperPalette: Bool {
        guard let wallpaperBasePalette else {
            return false
        }

        return !draftPalette.hasSameColors(as: wallpaperBasePalette)
    }

    var hasWallpaperColors: Bool {
        !wallpaperPalettes.isEmpty
    }

    var carrierSuffix: String {
        let code = CarrierCode.normalize(draftCode)
        guard code.hasPrefix("/") else {
            return code
        }

        return String(code.dropFirst())
    }

    var hasCarrierError: Bool {
        carrierSuffix.count > 7 || carrierSuffix.range(of: #"[^0-9A-Z+.-]"#, options: .regularExpression) != nil
    }

    func start() async {
        guard !hasLoadedInitialState, !isLoadingInitialState else {
            return
        }

        isLoadingInitialState = true
        defer {
            isLoadingInitialState = false
        }

        let snapshot = await pipeline.loadInitialSnapshot()
        guard !Task.isCancelled else {
            return
        }

        apply(snapshot)
        if !ColorInvoRuntime.showcaseDataEnabled,
           let data = UserDefaults.standard.data(forKey: "editorDraft"),
           let draft = try? JSONDecoder().decode(CarrierSettings.self, from: data) {
            restore(draft)
        }
        hasLoadedInitialState = true
    }

    func updateCarrierSuffix(_ newValue: String) {
        let suffix = CarrierCode.normalize(newValue)
            .replacingOccurrences(of: "/", with: "")
        let nextCode = suffix.isEmpty ? "" : "/\(suffix)"
        guard draftCode != nextCode else {
            return
        }

        draftCode = nextCode
    }

    func selectPalette(_ palette: BarcodePalette) {
        guard wallpaperBasePalette != palette || draftPalette != palette else {
            return
        }

        wallpaperBasePalette = palette
        draftPalette = palette
        wallpaperDominantColors = importedColors
        waveColor = waveColor(for: palette)
        paletteRevision += 1
    }

    func resetPaletteToWallpaper() {
        guard let wallpaperBasePalette, draftPalette != wallpaperBasePalette else {
            return
        }

        draftPalette = wallpaperBasePalette
        paletteRevision += 1
    }

    func useClassicPalette() {
        updatePalette(.classic)
    }

    func updateBackgroundColor(_ color: Color) {
        updatePalette(draftPalette.replacing(backgroundColor: RGBAColor(color: color)))
    }

    func updateBarColor(_ color: Color) {
        updatePalette(draftPalette.replacing(barColor: RGBAColor(color: color)))
    }

    func setShowsBarcodeValue(_ showsBarcodeValue: Bool) {
        guard self.showsBarcodeValue != showsBarcodeValue else {
            return
        }

        self.showsBarcodeValue = showsBarcodeValue
    }

    func setDecoration(_ decoration: CarrierDecoration) {
        guard self.decoration != decoration else {
            return
        }

        self.decoration = decoration
    }

    func loadWallpaperPalettes(from item: PhotosPickerItem?) {
        wallpaperTask?.cancel()
        wallpaperRequestID = UUID()
        let requestID = wallpaperRequestID
        let paletteRevisionAtStart = paletteRevision

        guard let item else {
            isAnalyzingWallpaper = false
            return
        }

        isAnalyzingWallpaper = true
        wallpaperStatusText = nil

        wallpaperTask = Task { [weak self, pipeline] in
            do {
                guard
                    let data = try await item.loadTransferable(type: Data.self)
                else {
                    await self?.showWallpaperFailure(requestID: requestID)
                    return
                }

                guard !Task.isCancelled else {
                    return
                }

                guard let result = await pipeline.processWallpaperData(data) else {
                    await self?.showWallpaperFailure(requestID: requestID)
                    return
                }

                guard !Task.isCancelled else {
                    return
                }

                await self?.applyWallpaperResult(
                    result,
                    requestID: requestID,
                    paletteRevisionAtStart: paletteRevisionAtStart
                )
            } catch is CancellationError {
                return
            } catch {
                await self?.showWallpaperFailure(requestID: requestID)
            }
        }
    }

    private func apply(_ snapshot: CarrierEditorSnapshot) {
        let inferredBasePalette = snapshot.settings.wallpaperBasePalette
            ?? snapshot.wallpaperPalettes.first(where: { $0 == snapshot.settings.palette })
            ?? (snapshot.settings.wallpaperDominantColors.isEmpty
                ? nil
                : snapshot.wallpaperPalettes.first)
        var normalizedSettings = snapshot.settings
        normalizedSettings.wallpaperBasePalette = inferredBasePalette
        if let selectedPaletteIndex = inferredBasePalette.flatMap({
            snapshot.wallpaperPalettes.firstIndex(of: $0)
        }), snapshot.settings.wallpaperDominantColors.indices.contains(selectedPaletteIndex) {
            normalizedSettings.waveColor = snapshot.settings.wallpaperDominantColors[selectedPaletteIndex]
        }

        savedSettings = normalizedSettings
        draftCode = normalizedSettings.carrierCode
        draftPalette = normalizedSettings.palette
        wallpaperBasePalette = inferredBasePalette
        paletteRevision = 0
        wallpaperDominantColors = normalizedSettings.wallpaperDominantColors
        waveColor = normalizedSettings.waveColor
        decoration = normalizedSettings.decoration
        showsBarcodeValue = normalizedSettings.showsBarcodeValue
        wallpaperPreviewImage = snapshot.previewImage
        importedColors = snapshot.importedColors
        wallpaperPalettes = snapshot.wallpaperPalettes
        wallpaperStatusText = nil
        isAnalyzingWallpaper = false
    }

    private func updatePalette(_ palette: BarcodePalette) {
        guard draftPalette != palette else {
            return
        }

        draftPalette = palette
        paletteRevision += 1
    }

    var hasEdits: Bool {
        draftCode != savedSettings.carrierCode || !draftPalette.hasSameColors(as: savedSettings.palette)
            || decoration != savedSettings.decoration || showsBarcodeValue != savedSettings.showsBarcodeValue
            || waveColor != savedSettings.waveColor
    }

    func revert() {
        guard !isAnalyzingWallpaper else { return }
        restore(savedSettings)
        persistDraft()
    }

    func persistDraft() {
        guard hasLoadedInitialState, !ColorInvoRuntime.showcaseDataEnabled else { return }
        let data = hasEdits ? try? JSONEncoder().encode(draftSettings) : nil
        UserDefaults.standard.set(data, forKey: "editorDraft")
    }

    private func restore(_ settings: CarrierSettings) {
        draftCode = settings.carrierCode
        draftPalette = settings.palette
        decoration = settings.decoration
        showsBarcodeValue = settings.showsBarcodeValue
        waveColor = settings.waveColor
        wallpaperBasePalette = settings.wallpaperBasePalette
        wallpaperDominantColors = settings.wallpaperDominantColors
        paletteRevision += 1
    }

    func applyToWidget() {
        guard !isAnalyzingWallpaper, hasEdits, canCreateSettings else { return }
        savedSettings = draftSettings
        guard !ColorInvoRuntime.showcaseDataEnabled else { return }
        CarrierStore.save(savedSettings)
        persistDraft()
        WidgetCenter.shared.reloadTimelines(ofKind: CarrierWidgetKind.colorInvo)
    }

    private func applyWallpaperResult(
        _ result: WallpaperPipelineResult,
        requestID: UUID,
        paletteRevisionAtStart: Int
    ) {
        guard wallpaperRequestID == requestID else {
            return
        }

        showsWallpaper = true
        wallpaperPreviewImage = result.previewImage
        importedColors = result.sourceColors
        if let data = try? JSONEncoder().encode(importedColors) {
            UserDefaults.standard.set(data, forKey: "importedWallpaperColors")
        }
        wallpaperDominantColors = result.sourceColors
        wallpaperPalettes = result.palettes
        waveColor = result.sourceColors.first
        wallpaperStatusText = nil
        isAnalyzingWallpaper = false

        if let firstPalette = result.palettes.first {
            wallpaperBasePalette = firstPalette

            if paletteRevision == paletteRevisionAtStart {
                draftPalette = firstPalette
            }
        }

    }

    private func showWallpaperFailure(requestID: UUID) {
        guard wallpaperRequestID == requestID else {
            return
        }

        wallpaperStatusText = "無法讀取圖片"
        isAnalyzingWallpaper = false
    }
}

struct CarrierEditorSnapshot: Sendable {
    let settings: CarrierSettings
    let importedColors: [RGBAColor]
    let previewImage: WallpaperPreviewImage?
    let wallpaperPalettes: [BarcodePalette]
}

struct WallpaperPipelineResult: Sendable {
    let previewImage: WallpaperPreviewImage?
    let sourceColors: [RGBAColor]
    let palettes: [BarcodePalette]
}

actor CarrierAppPipeline {
    func loadInitialSnapshot() -> CarrierEditorSnapshot {
        let usesShowcaseData = ColorInvoRuntime.showcaseDataEnabled
        var settings = usesShowcaseData ? CarrierSettings.showcase : CarrierStore.load()
        if let showcaseDecoration = ColorInvoRuntime.showcaseDecoration {
            settings.decoration = showcaseDecoration
        }
        if let showcaseColorVariant = ColorInvoRuntime.showcaseColorVariant {
            settings.palette = showcaseColorVariant.palette
            settings.wallpaperBasePalette = showcaseColorVariant.palette
            settings.wallpaperDominantColors = showcaseColorVariant.sourceColors
            settings.waveColor = showcaseColorVariant.waveColor
        }
        let previewImage = usesShowcaseData
            ? WallpaperPreviewStore.showcaseImage()
            : WallpaperPreviewStore.load()
        let storedColors = UserDefaults.standard.data(forKey: "importedWallpaperColors")
            .flatMap { try? JSONDecoder().decode([RGBAColor].self, from: $0) }
        let importedColors = usesShowcaseData ? settings.wallpaperDominantColors : storedColors ?? settings.wallpaperDominantColors
        let palettes = usesShowcaseData
            ? BarcodePalette.showcaseOptions
            : WallpaperPaletteGenerator.palettes(from: importedColors)

        return CarrierEditorSnapshot(
            settings: settings,
            importedColors: importedColors,
            previewImage: previewImage,
            wallpaperPalettes: palettes
        )
    }

    func processWallpaperData(_ data: Data) -> WallpaperPipelineResult? {
        guard let analysis = WallpaperImageAnalyzer.analyze(data) else {
            return nil
        }

        return WallpaperPipelineResult(
            previewImage: WallpaperPreviewStore.savePreviewData(analysis.previewData),
            sourceColors: analysis.sourceColors,
            palettes: analysis.palettes
        )
    }

}
