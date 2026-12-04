package com.akseshabede.app

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONException
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

internal enum class SubscriptionVerificationResult {
    ACTIVATED,
    INVALID,
    RATE_LIMITED,
    NETWORK_ERROR,
    SERVICE_ERROR,
    NOT_CONFIGURED,
}

internal fun subscriptionVerificationResult(
    httpStatus: Int,
    responseStatus: String?,
): SubscriptionVerificationResult {
    if (httpStatus == 429 || responseStatus == "rate_limited") {
        return SubscriptionVerificationResult.RATE_LIMITED
    }
    if (httpStatus !in 200..299) {
        return SubscriptionVerificationResult.SERVICE_ERROR
    }
    return when (responseStatus) {
        "activated" -> SubscriptionVerificationResult.ACTIVATED
        "invalid" -> SubscriptionVerificationResult.INVALID
        else -> SubscriptionVerificationResult.SERVICE_ERROR
    }
}

internal suspend fun verifySubscriptionCode(
    code: String,
): SubscriptionVerificationResult {
    val baseUrl = BuildConfig.SUPABASE_URL.trimEnd('/')
    val publishableKey = BuildConfig.SUPABASE_PUBLISHABLE_KEY
    if (!baseUrl.startsWith("https://") || publishableKey.isBlank()) {
        return SubscriptionVerificationResult.NOT_CONFIGURED
    }

    return withContext(Dispatchers.IO) {
        var connection: HttpURLConnection? = null
        try {
            connection = URL("$baseUrl/functions/v1/verify-subscription")
                .openConnection() as HttpURLConnection
            connection.requestMethod = "POST"
            connection.connectTimeout = 10_000
            connection.readTimeout = 15_000
            connection.doOutput = true
            connection.setRequestProperty("apikey", publishableKey)
            connection.setRequestProperty("Content-Type", "application/json; charset=utf-8")
            connection.setRequestProperty("Accept", "application/json")
            connection.setRequestProperty("Connection", "close")
            connection.outputStream.use { output ->
                output.write(JSONObject().put("code", code).toString().toByteArray(Charsets.UTF_8))
            }

            val httpStatus = connection.responseCode
            val responseStream = if (httpStatus in 200..299) {
                connection.inputStream
            } else {
                connection.errorStream
            }
            val responseBody = responseStream
                ?.bufferedReader(Charsets.UTF_8)
                ?.use { it.readText() }
                .orEmpty()
            val responseStatus = try {
                JSONObject(responseBody).optString("status").takeIf { it.isNotBlank() }
            } catch (_: JSONException) {
                null
            }
            subscriptionVerificationResult(httpStatus, responseStatus)
        } catch (_: IOException) {
            SubscriptionVerificationResult.NETWORK_ERROR
        } finally {
            connection?.disconnect()
        }
    }
}
