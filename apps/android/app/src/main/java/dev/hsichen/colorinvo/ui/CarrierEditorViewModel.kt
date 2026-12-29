package dev.hsichen.colorinvo.ui

import android.app.Application
import android.graphics.Bitmap
import android.net.Uri
import androidx.compose.runtime.mutableStateOf
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import dev.hsichen.colorinvo.data.CarrierRepository
import dev.hsichen.colorinvo.data.CarrierSettings
import dev.hsichen.colorinvo.data.Decoration
import dev.hsichen.colorinvo.data.LocalCarrierRepository
import dev.hsichen.colorinvo.domain.BarcodePalette
import dev.hsichen.colorinvo.domain.CarrierCode
import dev.hsichen.colorinvo.domain.RgbaColor
import dev.hsichen.colorinvo.domain.WallpaperPaletteGenerator
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.FlowPreview
import kotlinx.coroutines.Job
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.debounce
import kotlinx.coroutines.flow.receiveAsFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

data class CarrierEditorState(
    val settings: CarrierSettings,
    val savedSettings: CarrierSettings = settings,
    val wallpaperPalettes: List<BarcodePalette> = emptyList(),
    val wallpaperPreview: Bitmap? = null,
    val isAnalyzingWallpaper: Boolean = false,
    val wallpaperError: Boolean = false,
    val restoring: Boolean = false,
    val writing: Boolean = false,
    val refreshPending: Boolean = false,
    val saveError: Boolean = false,
) {
    val carrierSuffix get() = settings.carrierCode.removePrefix("/")
    val carrierIsValid get() = CarrierCode.isValid(settings.carrierCode)
    val isSaving get() = settings.canSync && (writing || refreshPending || settings != savedSettings) && !saveError
    val widgetIsReady get() = settings.canSync && !isSaving && !saveError
    val selectedPaletteIndex get() = wallpaperPalettes.indexOfFirst { it.hasSameColors(settings.wallpaperBasePalette) }
    val canResetPalette get() = settings.wallpaperBasePalette?.let { !it.hasSameColors(settings.palette) } == true
}

class CarrierEditorViewModel(
    application: Application,
    private val repository: CarrierRepository,
) : AndroidViewModel(application) {
    constructor(application: Application) : this(application, LocalCarrierRepository(application))

    private companion object {
        val storeMutex = Mutex()
        var closingWriter: Job? = null
    }

    private val saveRequests = Channel<CarrierSettings?>(Channel.CONFLATED)
    private var wallpaperJob: Job? = null
    private var wallpaperRequest = 0
    private var paletteRevision = 0
    val state = mutableStateOf(repository.load().let { CarrierEditorState(it, refreshPending = repository.refreshPending, wallpaperPalettes = WallpaperPaletteGenerator.palettes(it.dominantColors)) })

    private val writer = startSaving()

    // Closing the channel flushes the last debounced edit even if a refresh is suspended.
    override fun onCleared() {
        closingWriter = writer
        saveRequests.close()
    }

    @OptIn(FlowPreview::class)
    private fun startSaving() = CoroutineScope(Dispatchers.Main.immediate).launch {
        // A replacement editor can open while the previous editor is draining.
        val previous = closingWriter
        if (previous != null && !previous.isCompleted) {
            state.value = state.value.copy(restoring = true, writing = true)
            previous.join()
            val saved = repository.load()
            state.value = state.value.copy(
                restoring = false,
                settings = saved,
                savedSettings = saved,
                refreshPending = repository.refreshPending,
                writing = false,
                wallpaperPalettes = WallpaperPaletteGenerator.palettes(saved.dominantColors),
            )
        }
        if (state.value.refreshPending && state.value.settings == state.value.savedSettings) scheduleSave()
        saveRequests.receiveAsFlow().debounce(350).collect { settings ->
            if (settings == null) return@collect
            storeMutex.withLock { write(settings) }
        }
    }

    private suspend fun write(settings: CarrierSettings) {
        val changed = settings != repository.load()
        if (!changed && !state.value.refreshPending && !repository.refreshPending) {
            state.value = state.value.copy(savedSettings = settings)
            return
        }
        state.value = state.value.copy(writing = true, saveError = false)
        try {
            if (changed) {
                check(repository.save(settings))
                state.value = state.value.copy(savedSettings = settings, refreshPending = true)
            }
            repository.updateWidgets()
            state.value = state.value.copy(refreshPending = false)
        } catch (_: Exception) {
            state.value = state.value.copy(saveError = state.value.settings == settings)
        } finally {
            state.value = state.value.copy(writing = false)
        }
    }

    init {
        viewModelScope.launch {
            val preview = repository.loadPreview()
            if (wallpaperRequest == 0) state.value = state.value.copy(wallpaperPreview = preview)
        }
    }

    fun updateCarrierSuffix(value: String) = updateSettings { copy(carrierCode = CarrierCode.fromSuffix(value)) }

    fun updateBarColor(value: String) {
        RgbaColor.parse(value)?.let { color ->
            paletteRevision++
            updateSettings { copy(palette = palette.copy(name = "自訂", barColor = color)) }
        }
    }

    fun updateBackgroundColor(value: String) {
        RgbaColor.parse(value)?.let { color ->
            paletteRevision++
            updateSettings { copy(palette = palette.copy(name = "自訂", backgroundColor = color)) }
        }
    }

    fun selectPalette(palette: BarcodePalette) {
        paletteRevision++
        updateSettings {
            val index = state.value.wallpaperPalettes.indexOf(palette)
            copy(palette = palette, wallpaperBasePalette = palette, waveColor = dominantColors.getOrNull(index) ?: dominantColors.firstOrNull())
        }
    }

    fun resetPaletteToWallpaper() {
        val base = state.value.settings.wallpaperBasePalette ?: return
        paletteRevision++
        updateSettings { copy(palette = base) }
    }

    fun setDecoration(decoration: Decoration) = updateSettings { copy(decoration = decoration) }
    fun setShowsBarcodeValue(value: Boolean) = updateSettings { copy(showsBarcodeValue = value) }

    fun loadWallpaper(uri: Uri) {
        if (state.value.restoring) return
        wallpaperJob?.cancel()
        val request = ++wallpaperRequest
        val revision = paletteRevision
        state.value = state.value.copy(isAnalyzingWallpaper = true, wallpaperError = false)
        wallpaperJob = viewModelScope.launch {
            try {
                val result = repository.analyze(uri)
                if (request != wallpaperRequest) return@launch
                if (result == null) {
                    state.value = state.value.copy(isAnalyzingWallpaper = false, wallpaperError = true)
                    return@launch
                }
                repository.savePreview(result.preview)
                if (request != wallpaperRequest) return@launch
                val palettes = WallpaperPaletteGenerator.palettes(result.colors)
                state.value = state.value.copy(
                    settings = state.value.settings.copy(
                        dominantColors = result.colors,
                        palette = if (revision == paletteRevision) palettes.first() else state.value.settings.palette,
                        wallpaperBasePalette = palettes.first(),
                        waveColor = result.colors.first(),
                    ),
                    wallpaperPreview = result.preview,
                    wallpaperPalettes = palettes,
                    isAnalyzingWallpaper = false,
                )
                scheduleSave()
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                if (request == wallpaperRequest) state.value = state.value.copy(isAnalyzingWallpaper = false, wallpaperError = true)
            }
        }
    }

    private fun updateSettings(transform: CarrierSettings.() -> CarrierSettings) {
        if (state.value.restoring) return
        val settings = state.value.settings.transform()
        if (settings == state.value.settings) return
        state.value = state.value.copy(settings = settings)
        scheduleSave()
    }

    private fun scheduleSave() {
        state.value = state.value.copy(saveError = false)
        saveRequests.trySend(state.value.settings.takeIf { it.canSync })
    }
}
