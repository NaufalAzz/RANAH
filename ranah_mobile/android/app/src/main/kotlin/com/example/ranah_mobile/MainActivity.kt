package com.example.ranah_mobile

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.app.Activity
import android.provider.ContactsContract
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingContact: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ranah/phone_dialer"
        ).setMethodCallHandler { call, result ->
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

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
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
}
