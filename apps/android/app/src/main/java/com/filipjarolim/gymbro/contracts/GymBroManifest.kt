package com.filipjarolim.gymbro.contracts

/**
 * GENERATED from packages/contracts/metadata.json — run `node packages/contracts/scripts/generate-manifests.mjs`.
 */
object GymBroManifest {
    const val schemaVersion = 1
    const val productName = "GymBro"
    const val bundleIdentifier = "com.filipjarolim.GymBro"
    const val applicationId = "com.filipjarolim.gymbro"
    const val appGroupIdentifier = "group.com.filipjarolim.gymbro"

    const val minIOS = "26.0"
    const val minAndroid = "26"
    const val minAPIVersion = "1.0.0"
    val supportedAPIVersions: List<String> = listOf("1.0.0")

    const val defaultAPIBaseURL = "https://web-one-opal-24.vercel.app"

    object APIRoute {
        const val health = "/api/health"
        const val config = "/api/v1/config"
        const val compatibility = "/api/v1/compatibility"
        const val authSession = "/api/v1/auth/session"
        const val googleStart = "/api/v1/auth/google/start"
        const val googleCallback = "/api/v1/auth/google/callback"
        const val googleFinish = "/api/v1/auth/google/finish"
        const val me = "/api/v1/me"
        const val entitlements = "/api/v1/entitlements"
        const val appleSubscriptionVerify = "/api/v1/subscriptions/apple/verify"
        const val socialOverview = "/api/v1/social/overview"
        const val socialInvites = "/api/v1/social/invites"
        const val socialInviteRedeem = "/api/v1/social/invites/redeem"
        const val socialActivities = "/api/v1/social/activities"
        const val socialConversations = "/api/v1/social/conversations"
        const val foodSearch = "/api/v1/food/search"

        fun socialLink(id: String): String =
            "/api/v1/social/links/${id.lowercase()}"

        fun socialMessages(id: String): String =
            "/api/v1/social/conversations/${id.lowercase()}/messages"
    }

    object Product {
        const val proMonthly = "com.filipjarolim.GymBro.pro.monthly"
        const val proYearly = "com.filipjarolim.GymBro.pro.yearly"
        val all: List<String> = listOf(proMonthly, proYearly)
    }
}
