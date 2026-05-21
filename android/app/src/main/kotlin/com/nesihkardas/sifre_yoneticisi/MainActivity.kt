package com.nesihkardas.sifre_yoneticisi

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import android.view.autofill.AutofillManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val CHANNEL = "com.nesihkardas.sifre_yoneticisi/autofill"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // FLAG_SECURE - Ekran görüntüsü almak için geçici olarak devre dışı
        // Rapor için ekran görüntüleri aldıktan sonra aşağıdaki satırları aktif edin:
        // window.setFlags(
        //     WindowManager.LayoutParams.FLAG_SECURE,
        //     WindowManager.LayoutParams.FLAG_SECURE
        // )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isAutofillServiceEnabled" -> {
                    result.success(isAutofillServiceEnabled())
                }
                "openAutofillSettings" -> {
                    openAutofillSettings()
                    result.success(true)
                }
                "isAutofillSupported" -> {
                    result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                }
                else -> result.notImplemented()
            }
        }

        // Handle autofill save intent
        handleAutofillIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleAutofillIntent(intent)
    }

    private fun handleAutofillIntent(intent: Intent?) {
        if (intent == null) return

        if (intent.getBooleanExtra("autofill_save", false)) {
            val username = intent.getStringExtra("autofill_username") ?: ""
            val password = intent.getStringExtra("autofill_password") ?: ""
            val domain = intent.getStringExtra("autofill_domain") ?: ""

            // Send to Flutter via method channel
            flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
                MethodChannel(messenger, CHANNEL).invokeMethod(
                    "onAutofillSave",
                    mapOf(
                        "username" to username,
                        "password" to password,
                        "domain" to domain
                    )
                )
            }
        }
    }

    private fun isAutofillServiceEnabled(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val autofillManager = getSystemService(AutofillManager::class.java)
        return autofillManager?.hasEnabledAutofillServices() == true
    }

    private fun openAutofillSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val intent = Intent(Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE).apply {
                data = android.net.Uri.parse("package:$packageName")
            }
            try {
                startActivity(intent)
            } catch (e: Exception) {
                // Fallback to general autofill settings
                try {
                    startActivity(Intent(Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE))
                } catch (e2: Exception) {
                    // Last resort: open general settings
                    startActivity(Intent(Settings.ACTION_SETTINGS))
                }
            }
        }
    }
}
