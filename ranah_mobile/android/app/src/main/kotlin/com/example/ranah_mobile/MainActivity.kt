package com.example.ranah_mobile

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.app.Activity
import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.telephony.PhoneNumberUtils
import android.telephony.TelephonyManager
import android.provider.ContactsContract
import android.provider.Settings
import android.speech.SpeechRecognizer
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var contactVault: ContactVault? = null
    private var pendingContact: MethodChannel.Result? = null
    private var pendingPermission: MethodChannel.Result? = null
    private val submittedRequests = mutableSetOf<String>()
    private val callPrefs by lazy { getSharedPreferences("ranah.voice.calls", MODE_PRIVATE) }

    private fun supportsCalls(): Boolean {
        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_TELEPHONY)) return false
        return try {
            val telephony = getSystemService(TelephonyManager::class.java)
            val voiceCapable = if (Build.VERSION.SDK_INT >= 35) telephony.isDeviceVoiceCapable else telephony.isVoiceCapable
            voiceCapable && Intent(Intent.ACTION_CALL, Uri.fromParts("tel", "081234567890", null)).resolveActivity(packageManager) != null
        } catch (_: Exception) { false }
    }

    private fun permissionStatus(): String {
        if (checkSelfPermission(Manifest.permission.CALL_PHONE) == PackageManager.PERMISSION_GRANTED) return "granted"
        return if (callPrefs.getBoolean("asked", false) && !shouldShowRequestPermissionRationale(Manifest.permission.CALL_PHONE)) "permanentlyDenied" else "denied"
    }

    private fun callDirect(number: String, personal: Boolean, requestId: String?, result: MethodChannel.Result) {
        if (contactVault?.isLocked() != false) { result.success("locked"); return }
        if (requestId.isNullOrBlank()) { result.error("INVALID_REQUEST", "Konfirmasi tidak valid.", null); return }
        if (!submittedRequests.add(requestId)) { result.success("uncertain"); return }
        if (!personal || !Regex("^(?:[0-9]{8,15}|\\+[1-9][0-9]{7,14})$").matches(number) ||
            Regex("^([0-9])\\1+$").matches(number.replace("+", "")) ||
            !callPrefs.getBoolean("enabled", false) || !supportsCalls() || permissionStatus() != "granted") {
            result.success("safeFallback"); return
        }
        val emergency = try {
            if (Build.VERSION.SDK_INT >= 29) getSystemService(TelephonyManager::class.java).isEmergencyNumber(number)
            else PhoneNumberUtils.isEmergencyNumber(number)
        } catch (_: Exception) { true }
        if (emergency) { result.success("safeFallback"); return }
        try {
            startActivity(Intent(Intent.ACTION_CALL, Uri.fromParts("tel", number, null)))
            result.success("submitted")
        } catch (_: ActivityNotFoundException) {
            result.success("safeFallback")
        } catch (_: SecurityException) {
            result.success("safeFallback")
        } catch (_: Exception) {
            // An unexpected failure may occur after the OS accepted the intent.
            result.success("uncertain")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ranah/speech_support")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "status" -> result.success(mapOf("available" to SpeechRecognizer.isRecognitionAvailable(this),
                            "microphoneGranted" to (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED)))
                        "openAppSettings", "openVoiceSettings" -> {
                            val intent = if (call.method == "openAppSettings")
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                            else Intent(Settings.ACTION_VOICE_INPUT_SETTINGS)
                            startActivity(intent)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("SPEECH_SETTINGS_UNAVAILABLE", "Pengaturan suara belum dapat dibuka. Buka melalui Pengaturan Android.", null)
                }
            }
        contactVault = ContactVault(this).also { it.secureWindow() }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ranah/contact_vault")
            .setMethodCallHandler { call, result -> contactVault!!.handle(call, result) }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ranah/phone_dialer"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "callStatus" -> {
                    result.success(mapOf("enabled" to callPrefs.getBoolean("enabled", false),
                        "supported" to supportsCalls(), "permission" to permissionStatus()))
                    return@setMethodCallHandler
                }
                "setDirectEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") == true
                    if (enabled && (!supportsCalls() || permissionStatus() != "granted")) {
                        result.error("NOT_ALLOWED", "Izin telepon belum tersedia.", null)
                    } else if (!callPrefs.edit().putBoolean("enabled", enabled).commit()) {
                        result.error("SAVE_FAILED", "Pengaturan belum tersimpan.", null)
                    } else result.success(null)
                    return@setMethodCallHandler
                }
                "requestCallPermission" -> {
                    if (!supportsCalls() || permissionStatus() == "granted" || permissionStatus() == "permanentlyDenied") {
                        result.success(if (supportsCalls()) permissionStatus() else "unavailable")
                    } else if (pendingPermission != null) {
                        result.error("PERMISSION_BUSY", "Permintaan izin masih terbuka.", null)
                    } else {
                        pendingPermission = result
                        requestPermissions(arrayOf(Manifest.permission.CALL_PHONE), 4102)
                    }
                    return@setMethodCallHandler
                }
                "callDirect" -> {
                    callDirect(call.argument<String>("number") ?: "", call.argument<Boolean>("personal") == true,
                        call.argument<String>("requestId"), result)
                    return@setMethodCallHandler
                }
            }
            if (call.method == "pickContact") {
                if (pendingContact != null) {
                    result.error("PICKER_BUSY", "Pemilih kontak masih terbuka.", null)
                    return@setMethodCallHandler
                }
                try {
                    pendingContact = result
                    startActivityForResult(Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI), 4101)
                } catch (error: ActivityNotFoundException) {
                    pendingContact = null
                    result.error("PICKER_UNAVAILABLE", "Pemilih kontak tidak tersedia.", null)
                }
                return@setMethodCallHandler
            }
            if (call.method != "openDialer") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val input = call.argument<String>("number")?.trim()
            val number = input?.replace(Regex("[\\s().-]"), "")
            if (input == null || !Regex("^[+0-9\\s().-]+$").matches(input) ||
                number == null || !Regex("^(?:[0-9]{3,15}|\\+[1-9][0-9]{7,14})$").matches(number)) {
                result.error("INVALID_NUMBER", "Nomor telepon tidak valid.", null)
                return@setMethodCallHandler
            }

            try {
                val intent = Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", number, null))
                startActivity(intent)
                result.success(true)
            } catch (error: ActivityNotFoundException) {
                result.error("DIALER_UNAVAILABLE", "Aplikasi Telepon tidak tersedia.", null)
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 4102) return
        val result = pendingPermission ?: return
        pendingPermission = null
        callPrefs.edit().putBoolean("asked", true).commit()
        result.success(permissionStatus())
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (contactVault?.onActivityResult(requestCode, resultCode) == true) return
        if (requestCode != 4101) return
        val result = pendingContact ?: return
        pendingContact = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        try {
            contentResolver.query(uri, arrayOf(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                ContactsContract.CommonDataKinds.Phone.NUMBER), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    result.success(mapOf("name" to cursor.getString(0), "number" to cursor.getString(1)))
                    return
                }
            }
            result.success(null)
        } catch (error: SecurityException) {
            result.error("CONTACT_PERMISSION", "Kontak yang dipilih tidak dapat dibaca.", null)
        }
    }

    override fun onStop() {
        contactVault?.lock()
        super.onStop()
    }
}
