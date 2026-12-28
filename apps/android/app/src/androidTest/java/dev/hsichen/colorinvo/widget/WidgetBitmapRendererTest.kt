package dev.hsichen.colorinvo.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.google.zxing.common.BitArray
import com.google.zxing.oned.Code39Reader
import dev.hsichen.colorinvo.data.CarrierSettings
import dev.hsichen.colorinvo.data.Decoration
import dev.hsichen.colorinvo.domain.BarcodePalette
import dev.hsichen.colorinvo.domain.RgbaColor
import dev.hsichen.colorinvo.domain.WallpaperPaletteGenerator
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class WidgetBitmapRendererTest {
    private val context get() = ApplicationProvider.getApplicationContext<Context>()

    @Test fun everyStyleDecodesAtDifferentWidgetSizesWithTextOnAndOff() {
        val palettes = listOf(BarcodePalette.Classic) + WallpaperPaletteGenerator.palettes(listOf(RgbaColor(0x70D6FF)))
        for ((width, height) in listOf(500 to 220, 658 to 310, 900 to 500)) {
            for (decoration in Decoration.entries) for (palette in palettes) for (showsValue in listOf(true, false)) {
                for (code in listOf("/ABC1234", "/A1+-.Z9")) {
                    val settings = CarrierSettings(code, palette, decoration = decoration, showsBarcodeValue = showsValue)
                    val bitmap = WidgetBitmapRenderer.render(context, settings, width, height)
                    val rowY = (height * if (decoration == Decoration.WAVE) 0.70 else 0.20).toInt()
                    assertEquals("$decoration at $width x $height", code, decode(bitmap, rowY))
                    // Scan band remains opaque and uses only the selected foreground/background colors.
                    for (x in 0 until width) assertTrue(bitmap.getPixel(x, rowY) in listOf(palette.barColor.argb, palette.backgroundColor.argb))
                    bitmap.recycle()
                }
            }
        }
    }

    @Test fun minimumWidthPreservesNarrowBarsAtLowDensity() {
        val settings = CarrierSettings("/+++++++", BarcodePalette.Classic, decoration = Decoration.NONE)
        for ((density, width) in listOf(0.75f to 188, 1f to 250, 2f to 500, 3f to 500)) {
            assertEquals(width, widgetPixels(250f, density))
            val bitmap = WidgetBitmapRenderer.render(context, settings, width, widgetPixels(110f, density))
            val row = (0 until width).map { Color.red(bitmap.getPixel(it, bitmap.height / 2)) < 128 }
            assertEquals(50, row.zipWithNext().count { (left, right) -> !left && right })
            assertFalse(row.first())
            assertFalse(row.last())
            bitmap.recycle()
        }
    }

    @Test fun legacyUnsafePaletteFallsBackOnlyInTheSavedWidget() {
        val unsafe = BarcodePalette("legacy", RgbaColor(0xFF0000), RgbaColor(0x222222))
        val settings = CarrierSettings("/ABC1234", unsafe, decoration = Decoration.NONE)
        val widget = WidgetBitmapRenderer.render(context, settings)
        assertEquals("/ABC1234", decode(widget, 62))
        val preview = androidx.core.graphics.createBitmap(658, 310)
        WidgetBitmapRenderer.draw(context, android.graphics.Canvas(preview), settings, 658f, 310f, preview = true)
        assertEquals(unsafe.backgroundColor.argb, preview.getPixel(0, 62))
        assertTrue(runCatching { decode(preview, 62) }.isFailure)
    }

    @Test fun paintUsesTheSelectedSourceColor() {
        val color = RgbaColor(0x70D6FF)
        val bitmap = WidgetBitmapRenderer.render(context, CarrierSettings("/ABC1234", decoration = Decoration.WAVE, waveColor = color))
        assertEquals(color.argb, bitmap.getPixel(120, 5))
    }

    @Test fun emptyAndInvalidWidgetsNeverShowASampleBarcode() {
        for (code in listOf("", "/ABC", "/ABC_123", "💛")) {
            val bitmap = WidgetBitmapRenderer.render(context, CarrierSettings(code))
            assertTrue(runCatching { decode(bitmap, 62) }.isFailure)
        }
    }

}

internal fun decode(bitmap: Bitmap, y: Int): String {
    val row = BitArray(bitmap.width)
    for (x in 0 until bitmap.width) if (Color.red(bitmap.getPixel(x, y)) < 128) row.set(x)
    return Code39Reader().decodeRow(y, row, null).text
}
