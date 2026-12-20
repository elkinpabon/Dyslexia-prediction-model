package ec.espe.edu.dyslexia_app

import android.content.ActivityNotFoundException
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

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dyslexia_app/apk_installer")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "install" -> result.success(
                            install(call.argument<String>("path"), call.argument<Int>("versionCode"))
                        )
                        "canInstall" -> result.success(canInstall())
                        "settings" -> {
                            openInstallSettings()
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: IllegalArgumentException) {
                    result.error("INVALID_APK", error.message, null)
                } catch (_: Exception) {
                    result.error("INSTALL_UNAVAILABLE", "Android no pudo abrir la instalación.", null)
                }
            }
    }

    private fun canInstall(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O || packageManager.canRequestPackageInstalls()

    private fun openInstallSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                startActivity(Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName"),
                ))
                return
            } catch (_: ActivityNotFoundException) {
                // Algunos fabricantes no exponen la pantalla directa por paquete.
            }
        }
        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
    }

    @Suppress("DEPRECATION")
    private fun install(rawPath: String?, expectedVersion: Int?): Boolean {
        require(rawPath != null && expectedVersion != null) { "No se encontró el APK descargado." }
        val file = File(rawPath).canonicalFile
        val updateDir = File(cacheDir, "updates").canonicalFile
        require(file.parentFile == updateDir && file.name == "dyslexia-$expectedVersion.apk" && file.isFile) {
            "El archivo no corresponde a una actualización."
        }
        val signingFlag = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }
        val installed = packageManager.getPackageInfo(packageName, signingFlag)
        val update = packageManager.getPackageArchiveInfo(file.path, signingFlag)
        require(update != null && update.packageName == packageName &&
                versionOf(update) == expectedVersion.toLong() && versionOf(update) > versionOf(installed)) {
            "El archivo no es una versión compatible de DyslexiaApp."
        }
        val installedSigners = signersOf(installed)
        require(installedSigners.isNotEmpty() && signersOf(update) == installedSigners) {
            "La actualización no tiene la misma firma que la app instalada."
        }
        if (!canInstall()) {
            return false
        }
        val uri = FileProvider.getUriForFile(this, "$packageName.apk_updates", file)
        startActivity(Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
        return true
    }

    @Suppress("DEPRECATION")
    private fun versionOf(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode else info.versionCode.toLong()

    @Suppress("DEPRECATION")
    private fun signersOf(info: PackageInfo): Set<android.content.pm.Signature> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners?.toSet().orEmpty()
        } else {
            info.signatures?.toSet().orEmpty()
        }
}
