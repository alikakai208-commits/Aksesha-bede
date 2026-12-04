package com.akseshabede.app

import org.junit.Assert.assertEquals
import org.junit.Test

class SubscriptionCodeStatusTest {
    @Test
    fun acceptsEightCharactersStartingWithLowercaseXs() {
        assertEquals(SubscriptionCodeStatus.READY, subscriptionCodeStatus("xs123456"))
    }

    @Test
    fun requiresLowercaseXsPrefix() {
        assertEquals(SubscriptionCodeStatus.WRONG_PREFIX, subscriptionCodeStatus("XS123456"))
    }

    @Test
    fun requiresExactlyEightCharacters() {
        assertEquals(SubscriptionCodeStatus.TOO_SHORT, subscriptionCodeStatus("xs12345"))
        assertEquals(SubscriptionCodeStatus.TOO_LONG, subscriptionCodeStatus("xs1234567"))
    }

    @Test
    fun requiresAsciiLettersOrDigitsAfterPrefix() {
        assertEquals(SubscriptionCodeStatus.INVALID_CHARACTERS, subscriptionCodeStatus("xs12-456"))
        assertEquals(SubscriptionCodeStatus.INVALID_CHARACTERS, subscriptionCodeStatus("xs۱۲۳۴۵۶"))
        assertEquals(SubscriptionCodeStatus.READY, subscriptionCodeStatus("xsab12cd"))
    }

    @Test
    fun requiresAnInternetCapableValidatedNetwork() {
        assertEquals(false, hasValidatedInternet(internetCapability = false, validated = false))
        assertEquals(false, hasValidatedInternet(internetCapability = true, validated = false))
        assertEquals(false, hasValidatedInternet(internetCapability = false, validated = true))
        assertEquals(true, hasValidatedInternet(internetCapability = true, validated = true))
    }

    @Test
    fun mapsServerResponsesToActivationOutcomes() {
        assertEquals(
            SubscriptionVerificationResult.ACTIVATED,
            subscriptionVerificationResult(200, "activated"),
        )
        assertEquals(
            SubscriptionVerificationResult.INVALID,
            subscriptionVerificationResult(200, "invalid"),
        )
        assertEquals(
            SubscriptionVerificationResult.RATE_LIMITED,
            subscriptionVerificationResult(429, "rate_limited"),
        )
        assertEquals(
            SubscriptionVerificationResult.SERVICE_ERROR,
            subscriptionVerificationResult(503, "unavailable"),
        )
    }
}
