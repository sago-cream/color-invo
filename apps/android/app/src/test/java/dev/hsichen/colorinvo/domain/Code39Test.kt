package dev.hsichen.colorinvo.domain

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class Code39Test {
    @Test fun includesStartAndStopSymbols() {
        val (bars, width) = Code39.bars("/ABC1234")
        assertEquals(179, width)
        assertEquals(50, bars.size)
        val guard = listOf(0 to 1, 4 to 1, 6 to 3, 10 to 3, 14 to 1)
        for (start in listOf(10, 154)) {
            assertEquals(guard, bars.filter { it.startsAt in start until start + 15 }
                .map { (it.startsAt - start) to it.width })
        }
        assertEquals(10, bars.first().startsAt)
        assertEquals(10, width - bars.last().startsAt - bars.last().width)
    }

    @Test fun invalidInputNeverProducesAPartialBarcodeOrCrashes() {
        listOf("_", "ABC💛", "A*B", "").forEach {
            val (bars, width) = Code39.bars(it)
            assertTrue(bars.isEmpty())
            assertEquals(0, width)
        }
    }
}
