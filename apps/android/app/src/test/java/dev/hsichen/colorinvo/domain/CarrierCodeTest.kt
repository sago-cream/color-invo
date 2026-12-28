package dev.hsichen.colorinvo.domain

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CarrierCodeTest {
    @Test fun normalizesCarrierInput() {
        assertEquals("/ABC1234", CarrierCode.fromSuffix(" abc1234 "))
    }

    @Test fun onlyAnOptionalLeadingSlashAndAsciiCaseAreNormalized() {
        assertEquals("/AB+-.12", CarrierCode.fromSuffix(" /ab+-.12 "))
        for (input in listOf("AB/C1234", "//ABC1234", "ABß123", "ABı1234")) {
            assertFalse(input, CarrierCode.isValid(CarrierCode.fromSuffix(input)))
        }
    }

    @Test fun acceptsTaiwanCarrierAlphabet() {
        assertTrue(CarrierCode.isValid("/A1+-.Z9"))
    }

    @Test fun doesNotSilentlyTruncateAPastedCarrier() {
        assertEquals("/ABC12345", CarrierCode.fromSuffix("ABC12345"))
        assertFalse(CarrierCode.isValid(CarrierCode.fromSuffix("ABC12345")))
    }

    @Test fun rejectsWrongLengthAndUnsupportedCharacters() {
        assertFalse(CarrierCode.isValid("/ABC123"))
        assertFalse(CarrierCode.isValid("/ABC_123"))
    }
}
