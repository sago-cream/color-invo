package dev.hsichen.colorinvo.domain

object CarrierCode {
    private val pattern = Regex("^/[0-9A-Z+\\-.]{7}$")

    fun normalize(rawValue: String): String = buildString {
        for (character in rawValue.trim()) {
            append(if (character in 'a'..'z') character.uppercaseChar() else character)
        }
    }

    fun fromSuffix(rawValue: String): String {
        val suffix = normalize(rawValue).removePrefix("/")
        return if (suffix.isEmpty()) "" else "/$suffix"
    }

    fun isValid(rawValue: String): Boolean = pattern.matches(normalize(rawValue))
}
