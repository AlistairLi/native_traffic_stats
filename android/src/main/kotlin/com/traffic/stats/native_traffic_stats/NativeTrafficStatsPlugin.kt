package com.traffic.stats.native_traffic_stats

import android.app.usage.NetworkStats
import android.app.usage.NetworkStatsManager
import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.TrafficStats
import android.os.Build
import android.os.Process
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.util.Calendar
import kotlin.math.roundToLong

/** NativeTrafficStatsPlugin */
class NativeTrafficStatsPlugin : FlutterPlugin, MethodCallHandler {
    /// The MethodChannel that will the communication between Flutter and native Android
    ///
    /// This local reference serves to register the plugin with the Flutter Engine and unregister it
    /// when the Flutter Engine is detached from the Activity
    private lateinit var channel: MethodChannel
    private lateinit var applicationContext: Context

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = flutterPluginBinding.applicationContext
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, "native_traffic_stats")
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "getPlatformVersion" -> {
                result.success("Android ${android.os.Build.VERSION.RELEASE}")
            }

            "getTrafficStats" -> {
                result.success(getTrafficStats())
            }

            "getNetworkStatsReport" -> {
                result.success(getNetworkStatsReport(call))
            }

            else -> {
                result.notImplemented()
            }
        }
    }

    private fun getTrafficStats(): Map<String, Any?> {
        val uid = Process.myUid()
        val rxBytes = TrafficStats.getUidRxBytes(uid)
        val txBytes = TrafficStats.getUidTxBytes(uid)
        val isSupported = rxBytes != TrafficStats.UNSUPPORTED.toLong() &&
                txBytes != TrafficStats.UNSUPPORTED.toLong()

        return mapOf(
            "rxBytes" to if (isSupported) rxBytes else 0L,
            "txBytes" to if (isSupported) txBytes else 0L,
            "totalBytes" to if (isSupported) rxBytes + txBytes else 0L,
            "timestampMillis" to System.currentTimeMillis(),
            "supported" to isSupported,
            "uid" to uid,
            "networkStats" to getNetworkStats(uid)
        )
    }

    private fun getNetworkStats(uid: Int): Map<String, Any?> {
        val endTimeMillis = System.currentTimeMillis()
        val startTimeMillis = startOfTodayMillis()

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
            return unsupportedNetworkStats(
                uid = uid,
                startTimeMillis = startTimeMillis,
                endTimeMillis = endTimeMillis,
                error = "NetworkStatsManager current UID access requires Android 7.0 or later without Usage Access permission."
            )
        }

        return try {
            val networkStatsManager = applicationContext.getSystemService(
                Context.NETWORK_STATS_SERVICE
            ) as NetworkStatsManager
            val wifi = queryNetworkStatsBytes(
                networkStatsManager = networkStatsManager,
                networkType = ConnectivityManager.TYPE_WIFI,
                uid = uid,
                startTimeMillis = startTimeMillis,
                endTimeMillis = endTimeMillis
            )
            val mobile = queryNetworkStatsBytes(
                networkStatsManager = networkStatsManager,
                networkType = ConnectivityManager.TYPE_MOBILE,
                uid = uid,
                startTimeMillis = startTimeMillis,
                endTimeMillis = endTimeMillis
            )
            mapOf(
                "supported" to true,
                "startTimeMillis" to startTimeMillis,
                "endTimeMillis" to endTimeMillis,
                "uid" to uid,
                "wifi" to wifi.toMap(),
                "mobile" to mobile.toMap(),
                "total" to wifi.plus(mobile).toMap()
            )
        } catch (error: Throwable) {
            unsupportedNetworkStats(
                uid = uid,
                startTimeMillis = startTimeMillis,
                endTimeMillis = endTimeMillis,
                error = error.javaClass.simpleName + ": " + (error.message ?: "")
            )
        }
    }

    private fun getNetworkStatsReport(call: MethodCall): Map<String, Any?> {
        val uid = Process.myUid()
        val startTimeMillis = call.argument<Number>("startTimeMillis")?.toLong()
            ?: System.currentTimeMillis()
        val endTimeMillis = call.argument<Number>("endTimeMillis")?.toLong()
            ?: System.currentTimeMillis()
        val bucketDurationMillis = call.argument<Number>("bucketDurationMillis")?.toLong()
            ?: 60L * 60L * 1000L
        val safeBucketDurationMillis = bucketDurationMillis.coerceAtLeast(1L)
        val generatedAtMillis = System.currentTimeMillis()

        if (endTimeMillis <= startTimeMillis) {
            return unsupportedNetworkStatsReport(
                uid = uid,
                startTimeMillis = startTimeMillis,
                endTimeMillis = endTimeMillis,
                generatedAtMillis = generatedAtMillis,
                bucketDurationMillis = safeBucketDurationMillis,
                error = "endTimeMillis must be greater than startTimeMillis."
            )
        }

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
            return unsupportedNetworkStatsReport(
                uid = uid,
                startTimeMillis = startTimeMillis,
                endTimeMillis = endTimeMillis,
                generatedAtMillis = generatedAtMillis,
                bucketDurationMillis = safeBucketDurationMillis,
                error = "NetworkStatsManager current UID access requires Android 7.0 or later without Usage Access permission."
            )
        }

        return try {
            val networkStatsManager = applicationContext.getSystemService(
                Context.NETWORK_STATS_SERVICE
            ) as NetworkStatsManager
            val points = createNetworkStatsReportBuckets(
                startTimeMillis = startTimeMillis,
                endTimeMillis = endTimeMillis,
                bucketDurationMillis = safeBucketDurationMillis
            )
            val queryStartTimeMillis = paddedNetworkStatsQueryStartMillis(
                startTimeMillis = startTimeMillis,
                bucketDurationMillis = safeBucketDurationMillis
            )
            appendNetworkStatsToReportBuckets(
                points = points,
                networkStatsManager = networkStatsManager,
                networkType = ConnectivityManager.TYPE_WIFI,
                uid = uid,
                queryStartTimeMillis = queryStartTimeMillis,
                queryEndTimeMillis = endTimeMillis,
                reportStartTimeMillis = startTimeMillis,
                reportEndTimeMillis = endTimeMillis,
                isWifi = true
            )
            appendNetworkStatsToReportBuckets(
                points = points,
                networkStatsManager = networkStatsManager,
                networkType = ConnectivityManager.TYPE_MOBILE,
                uid = uid,
                queryStartTimeMillis = queryStartTimeMillis,
                queryEndTimeMillis = endTimeMillis,
                reportStartTimeMillis = startTimeMillis,
                reportEndTimeMillis = endTimeMillis,
                isWifi = false
            )
            val summary = NetworkStatsReportSummary.fromBuckets(points)

            mapOf(
                "supported" to true,
                "startTimeMillis" to startTimeMillis,
                "endTimeMillis" to endTimeMillis,
                "generatedAtMillis" to generatedAtMillis,
                "deviceTimeZoneOffsetMinutes" to currentTimeZoneOffsetMinutes(),
                "bucketDurationMillis" to safeBucketDurationMillis,
                "uid" to uid,
                "wifiRxBytes" to summary.wifiRxBytes,
                "wifiTxBytes" to summary.wifiTxBytes,
                "mobileRxBytes" to summary.mobileRxBytes,
                "mobileTxBytes" to summary.mobileTxBytes,
                "totalRxBytes" to summary.totalRxBytes(),
                "totalTxBytes" to summary.totalTxBytes(),
                "totalBytes" to summary.totalBytes(),
                "points" to points.map { it.toMap() }
            )
        } catch (error: Throwable) {
            unsupportedNetworkStatsReport(
                uid = uid,
                startTimeMillis = startTimeMillis,
                endTimeMillis = endTimeMillis,
                generatedAtMillis = generatedAtMillis,
                bucketDurationMillis = safeBucketDurationMillis,
                error = error.javaClass.simpleName + ": " + (error.message ?: "")
            )
        }
    }

    private fun createNetworkStatsReportBuckets(
        startTimeMillis: Long,
        endTimeMillis: Long,
        bucketDurationMillis: Long
    ): List<NetworkStatsReportBucket> {
        val buckets = mutableListOf<NetworkStatsReportBucket>()
        var bucketStartTimeMillis = startTimeMillis
        while (bucketStartTimeMillis < endTimeMillis) {
            val bucketEndTimeMillis = (bucketStartTimeMillis + bucketDurationMillis)
                .coerceAtMost(endTimeMillis)
            buckets.add(
                NetworkStatsReportBucket(
                    startTimeMillis = bucketStartTimeMillis,
                    endTimeMillis = bucketEndTimeMillis
                )
            )
            bucketStartTimeMillis = bucketEndTimeMillis
        }
        return buckets
    }

    private fun appendNetworkStatsToReportBuckets(
        points: List<NetworkStatsReportBucket>,
        networkStatsManager: NetworkStatsManager,
        networkType: Int,
        uid: Int,
        queryStartTimeMillis: Long,
        queryEndTimeMillis: Long,
        reportStartTimeMillis: Long,
        reportEndTimeMillis: Long,
        isWifi: Boolean
    ) {
        val bucket = NetworkStats.Bucket()
        val networkStats = networkStatsManager.queryDetailsForUid(
            networkType,
            null,
            queryStartTimeMillis,
            queryEndTimeMillis,
            uid
        )
        try {
            while (networkStats.hasNextBucket()) {
                networkStats.getNextBucket(bucket)
                appendBucketRange(
                    points = points,
                    reportStartTimeMillis = reportStartTimeMillis,
                    reportEndTimeMillis = reportEndTimeMillis,
                    bucketStartTimeMillis = bucket.startTimeStamp,
                    bucketEndTimeMillis = bucket.endTimeStamp,
                    rxBytes = bucket.rxBytes,
                    txBytes = bucket.txBytes,
                    isWifi = isWifi
                )
            }
        } finally {
            networkStats.close()
        }
    }

    private fun appendBucketRange(
        points: List<NetworkStatsReportBucket>,
        reportStartTimeMillis: Long,
        reportEndTimeMillis: Long,
        bucketStartTimeMillis: Long,
        bucketEndTimeMillis: Long,
        rxBytes: Long,
        txBytes: Long,
        isWifi: Boolean
    ) {
        val sourceDuration = bucketEndTimeMillis - bucketStartTimeMillis
        if (sourceDuration <= 0L || (rxBytes == 0L && txBytes == 0L)) {
            return
        }

        val clippedBucketStartTimeMillis = maxOf(bucketStartTimeMillis, reportStartTimeMillis)
        val clippedBucketEndTimeMillis = minOf(bucketEndTimeMillis, reportEndTimeMillis)
        val clippedDuration = clippedBucketEndTimeMillis - clippedBucketStartTimeMillis
        if (clippedDuration <= 0L) {
            return
        }

        val clippedRxBytes = proportionalBytes(
            bytes = rxBytes,
            numerator = clippedDuration,
            denominator = sourceDuration
        )
        val clippedTxBytes = proportionalBytes(
            bytes = txBytes,
            numerator = clippedDuration,
            denominator = sourceDuration
        )
        if (clippedRxBytes == 0L && clippedTxBytes == 0L) {
            return
        }

        var remainingRxBytes = clippedRxBytes
        var remainingTxBytes = clippedTxBytes
        val overlappedPoints = points.filter { point ->
            val overlapStart = maxOf(point.startTimeMillis, clippedBucketStartTimeMillis)
            val overlapEnd = minOf(point.endTimeMillis, clippedBucketEndTimeMillis)
            overlapEnd - overlapStart > 0L
        }

        if (overlappedPoints.isEmpty()) {
            return
        }

        for ((index, point) in overlappedPoints.withIndex()) {
            val overlapStart = maxOf(point.startTimeMillis, clippedBucketStartTimeMillis)
            val overlapEnd = minOf(point.endTimeMillis, clippedBucketEndTimeMillis)
            val overlapDuration = overlapEnd - overlapStart
            val isLast = index == overlappedPoints.lastIndex
            val rxPart = if (isLast) {
                remainingRxBytes
            } else {
                proportionalBytes(clippedRxBytes, overlapDuration, clippedDuration)
            }
            val txPart = if (isLast) {
                remainingTxBytes
            } else {
                proportionalBytes(clippedTxBytes, overlapDuration, clippedDuration)
            }
            remainingRxBytes -= rxPart
            remainingTxBytes -= txPart
            if (isWifi) {
                point.wifiRxBytes += rxPart
                point.wifiTxBytes += txPart
            } else {
                point.mobileRxBytes += rxPart
                point.mobileTxBytes += txPart
            }
        }
    }

    private fun proportionalBytes(bytes: Long, numerator: Long, denominator: Long): Long {
        if (bytes <= 0L || numerator <= 0L || denominator <= 0L) {
            return 0L
        }
        return (bytes.toDouble() * numerator.toDouble() / denominator.toDouble())
            .roundToLong()
            .coerceIn(0L, bytes)
    }

    private fun paddedNetworkStatsQueryStartMillis(
        startTimeMillis: Long,
        bucketDurationMillis: Long
    ): Long {
        val lookbackMillis = maxOf(bucketDurationMillis, 2L * 60L * 60L * 1000L)
        val paddedStartTimeMillis = (startTimeMillis - lookbackMillis).coerceAtLeast(0L)
        return Calendar.getInstance().apply {
            timeInMillis = paddedStartTimeMillis
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    private fun unsupportedNetworkStatsReport(
        uid: Int,
        startTimeMillis: Long,
        endTimeMillis: Long,
        generatedAtMillis: Long,
        bucketDurationMillis: Long,
        error: String
    ): Map<String, Any?> {
        return mapOf(
            "supported" to false,
            "startTimeMillis" to startTimeMillis,
            "endTimeMillis" to endTimeMillis,
            "generatedAtMillis" to generatedAtMillis,
            "deviceTimeZoneOffsetMinutes" to currentTimeZoneOffsetMinutes(),
            "bucketDurationMillis" to bucketDurationMillis,
            "uid" to uid,
            "points" to emptyList<Map<String, Any?>>(),
            "error" to error
        )
    }

    private fun currentTimeZoneOffsetMinutes(): Int {
        return java.util.TimeZone.getDefault().getOffset(System.currentTimeMillis()) / 60000
    }

    private fun queryNetworkStatsBytes(
        networkStatsManager: NetworkStatsManager,
        networkType: Int,
        uid: Int,
        startTimeMillis: Long,
        endTimeMillis: Long
    ): NetworkStatsBytes {
        val bucket = NetworkStats.Bucket()
        var rxBytes = 0L
        var txBytes = 0L
        var rxPackets = 0L
        var txPackets = 0L

        val networkStats = networkStatsManager.queryDetailsForUid(
            networkType,
            null,
            startTimeMillis,
            endTimeMillis,
            uid
        )
        try {
            while (networkStats.hasNextBucket()) {
                networkStats.getNextBucket(bucket)
                rxBytes += bucket.rxBytes
                txBytes += bucket.txBytes
                rxPackets += bucket.rxPackets
                txPackets += bucket.txPackets
            }
        } finally {
            networkStats.close()
        }

        return NetworkStatsBytes(
            rxBytes = rxBytes,
            txBytes = txBytes,
            rxPackets = rxPackets,
            txPackets = txPackets
        )
    }

    private fun unsupportedNetworkStats(
        uid: Int,
        startTimeMillis: Long,
        endTimeMillis: Long,
        error: String
    ): Map<String, Any?> {
        return mapOf(
            "supported" to false,
            "startTimeMillis" to startTimeMillis,
            "endTimeMillis" to endTimeMillis,
            "uid" to uid,
            "wifi" to NetworkStatsBytes.ZERO.toMap(),
            "mobile" to NetworkStatsBytes.ZERO.toMap(),
            "total" to NetworkStatsBytes.ZERO.toMap(),
            "error" to error
        )
    }

    private fun startOfTodayMillis(): Long {
        return Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    private data class NetworkStatsBytes(
        val rxBytes: Long,
        val txBytes: Long,
        val rxPackets: Long,
        val txPackets: Long
    ) {
        fun plus(other: NetworkStatsBytes): NetworkStatsBytes {
            return NetworkStatsBytes(
                rxBytes = rxBytes + other.rxBytes,
                txBytes = txBytes + other.txBytes,
                rxPackets = rxPackets + other.rxPackets,
                txPackets = txPackets + other.txPackets
            )
        }

        fun toMap(): Map<String, Long> {
            return mapOf(
                "rxBytes" to rxBytes,
                "txBytes" to txBytes,
                "rxPackets" to rxPackets,
                "txPackets" to txPackets,
                "totalBytes" to rxBytes + txBytes
            )
        }

        companion object {
            val ZERO = NetworkStatsBytes(
                rxBytes = 0L,
                txBytes = 0L,
                rxPackets = 0L,
                txPackets = 0L
            )
        }
    }

    private data class NetworkStatsReportBucket(
        val startTimeMillis: Long,
        val endTimeMillis: Long,
        var wifiRxBytes: Long = 0L,
        var wifiTxBytes: Long = 0L,
        var mobileRxBytes: Long = 0L,
        var mobileTxBytes: Long = 0L
    ) {
        fun toMap(): Map<String, Long> {
            return mapOf(
                "startTimeMillis" to startTimeMillis,
                "endTimeMillis" to endTimeMillis,
                "timestampMillis" to endTimeMillis,
                "wifiRxBytes" to wifiRxBytes,
                "wifiTxBytes" to wifiTxBytes,
                "wifiBytes" to wifiRxBytes + wifiTxBytes,
                "mobileRxBytes" to mobileRxBytes,
                "mobileTxBytes" to mobileTxBytes,
                "mobileBytes" to mobileRxBytes + mobileTxBytes,
                "totalRxBytes" to wifiRxBytes + mobileRxBytes,
                "totalTxBytes" to wifiTxBytes + mobileTxBytes,
                "totalBytes" to wifiRxBytes + wifiTxBytes + mobileRxBytes + mobileTxBytes
            )
        }
    }

    private data class NetworkStatsReportSummary(
        val wifiRxBytes: Long,
        val wifiTxBytes: Long,
        val mobileRxBytes: Long,
        val mobileTxBytes: Long
    ) {
        fun totalRxBytes(): Long = wifiRxBytes + mobileRxBytes

        fun totalTxBytes(): Long = wifiTxBytes + mobileTxBytes

        fun totalBytes(): Long = totalRxBytes() + totalTxBytes()

        companion object {
            fun fromBuckets(points: List<NetworkStatsReportBucket>): NetworkStatsReportSummary {
                var wifiRxBytes = 0L
                var wifiTxBytes = 0L
                var mobileRxBytes = 0L
                var mobileTxBytes = 0L
                for (point in points) {
                    wifiRxBytes += point.wifiRxBytes
                    wifiTxBytes += point.wifiTxBytes
                    mobileRxBytes += point.mobileRxBytes
                    mobileTxBytes += point.mobileTxBytes
                }
                return NetworkStatsReportSummary(
                    wifiRxBytes = wifiRxBytes,
                    wifiTxBytes = wifiTxBytes,
                    mobileRxBytes = mobileRxBytes,
                    mobileTxBytes = mobileTxBytes
                )
            }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }
}
