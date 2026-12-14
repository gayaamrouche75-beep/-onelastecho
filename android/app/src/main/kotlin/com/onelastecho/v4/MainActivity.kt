package com.onelastecho.v4

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import javax.net.ssl.HttpsURLConnection

class MainActivity : FlutterActivity() {
    private val updateChannelName = "com.onelastecho.v4/app_updates"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            updateChannelName,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "shareInvite" -> shareInvite(result)
                "installUpdate" -> {
                    val url = call.argument<String>("url")
                    val version = call.argument<String>("version")
                    if (url == null || version == null) {
                        result.error("invalid_update", "Missing update URL or version.", null)
                    } else {
                        installUpdate(url, version, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun packageVersionCode(info: PackageInfo): Long =
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        info.longVersionCode
    } else {
        info.versionCode.toLong()
    }

    private fun shareInvite(result: MethodChannel.Result) {
        val inviteUrl = "https://studio-5553771360-90dbe.web.app/"
        val shareIntent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(
                Intent.EXTRA_TEXT,
                "Rejoins la communauté de Gaya Amrouche et découvre Sweatcoin ! $inviteUrl",
            )
        }
        try {
            startActivity(Intent.createChooser(shareIntent, "Inviter avec une application"))
            result.success(null)
        } catch (error: Exception) {
            result.error("share_failed", error.localizedMessage, null)
        }
    }

    private fun installUpdate(
        downloadUrl: String,
        expectedVersion: String,
        result: MethodChannel.Result,
    ) {
        val source = Uri.parse(downloadUrl)
        if (
            source.scheme != "https" ||
            source.host != "github.com" ||
            !source.path.orEmpty().startsWith(
                "/gayaamrouche75-beep/-onelastecho/releases/download/",
            ) ||
            !source.path.orEmpty().endsWith("/gaya-amrouche.apk")
        ) {
            result.error("invalid_update_url", "The update URL is not trusted.", null)
            return
        }

        if (
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            try {
                startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:$packageName"),
                    ),
                )
                result.success("permission_required")
            } catch (error: Exception) {
                result.error("permission_settings_failed", error.localizedMessage, null)
            }
            return
        }

        Thread {
            var connection: HttpsURLConnection? = null
            try {
                var currentUrl = URL(downloadUrl)
                for (redirectCount in 0..5) {
                    if (!isTrustedUpdateHost(Uri.parse(currentUrl.toString()))) {
                        throw IllegalStateException("The update redirect is not trusted.")
                    }
                    val candidate =
                        (currentUrl.openConnection() as HttpsURLConnection).apply {
                            connectTimeout = 15_000
                            readTimeout = 30_000
                            instanceFollowRedirects = false
                            setRequestProperty("User-Agent", "GayaAmrouche-Android")
                        }
                    connection = candidate
                    val status = candidate.responseCode
                    if (status in 300..399) {
                        if (redirectCount == 5) {
                            throw IllegalStateException("Too many update redirects.")
                        }
                        val location = candidate.getHeaderField("Location")
                            ?: throw IllegalStateException("The update redirect is invalid.")
                        currentUrl = URL(currentUrl, location)
                        candidate.disconnect()
                        connection = null
                        continue
                    }
                    if (status != HttpURLConnection.HTTP_OK) {
                        throw IllegalStateException(
                            "The update download failed with HTTP $status.",
                        )
                    }
                    break
                }
                val downloadConnection = connection
                    ?: throw IllegalStateException("The update download could not be verified.")

                val updateDirectory = File(cacheDir, "updates")
                if (!updateDirectory.exists() && !updateDirectory.mkdirs()) {
                    throw IllegalStateException("Could not create the update cache.")
                }
                val apkFile = File(updateDirectory, "gaya-amrouche.apk")
                downloadConnection.inputStream.use { input ->
                    apkFile.outputStream().use { output ->
                        val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                        var totalBytes = 0L
                        while (true) {
                            val bytesRead = input.read(buffer)
                            if (bytesRead < 0) break
                            totalBytes += bytesRead
                            if (totalBytes > 250L * 1024 * 1024) {
                                throw IllegalStateException("The update APK is too large.")
                            }
                            output.write(buffer, 0, bytesRead)
                        }
                        if (totalBytes == 0L) {
                            throw IllegalStateException("The update APK is empty.")
                        }
                    }
                }

                val apkInfo = packageInfoFromArchive(apkFile)
                    ?: throw IllegalStateException("The downloaded file is not a valid APK.")
                val installedInfo = packageInfoForCurrentApp()
                if (
                    apkInfo.packageName != packageName ||
                    apkInfo.versionName != expectedVersion ||
                    packageVersionCode(apkInfo) <= packageVersionCode(installedInfo)
                ) {
                    throw IllegalStateException("The APK package or version does not match.")
                }
                val downloadedCertificates = signingCertificates(apkInfo)
                val installedCertificates = signingCertificates(installedInfo)
                if (
                    downloadedCertificates.isEmpty() ||
                    installedCertificates.isEmpty() ||
                    downloadedCertificates != installedCertificates
                ) {
                    throw IllegalStateException(
                        "This update was not signed with the app's original signing key.",
                    )
                }

                val apkUri = FileProvider.getUriForFile(
                    this,
                    "$packageName.updates",
                    apkFile,
                )
                val installIntent = Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(apkUri, "application/vnd.android.package-archive")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                runOnUiThread {
                    try {
                        startActivity(installIntent)
                        result.success("installer_opened")
                    } catch (error: Exception) {
                        result.error("installer_failed", error.localizedMessage, null)
                    }
                }
            } catch (error: Exception) {
                runOnUiThread {
                    result.error(
                        "update_failed",
                        error.localizedMessage ?: "The update could not be installed.",
                        null,
                    )
                }
            } finally {
                connection?.disconnect()
            }
        }.start()
    }

    private fun isTrustedUpdateHost(uri: Uri): Boolean =
        uri.scheme == "https" &&
            (uri.host == "github.com" ||
                uri.host == "release-assets.githubusercontent.com")

    @Suppress("DEPRECATION")
    private fun packageInfoForCurrentApp(): PackageInfo {
        val flags = signingInfoFlags()
        return packageManager.getPackageInfo(packageName, flags)
    }

    @Suppress("DEPRECATION")
    private fun packageInfoFromArchive(file: File): PackageInfo? {
        val flags = signingInfoFlags()
        return packageManager.getPackageArchiveInfo(file.absolutePath, flags)
    }

    private fun signingInfoFlags(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES
        }

    @Suppress("DEPRECATION")
    private fun signingCertificates(info: PackageInfo): Set<String> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners
                ?.map { it.toCharsString() }
                ?.toSet()
                .orEmpty()
        } else {
            info.signatures
                ?.map { it.toCharsString() }
                ?.toSet()
                .orEmpty()
        }
    }
}
