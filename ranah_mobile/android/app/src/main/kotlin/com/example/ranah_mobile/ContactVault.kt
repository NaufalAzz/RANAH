package com.example.ranah_mobile

import android.app.Activity
import android.app.KeyguardManager
import android.content.Intent
import android.os.SystemClock
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import android.util.Base64
import android.view.WindowManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.KeyStore
import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class ContactVault(private val activity: Activity) {
    private val policy = activity.getSharedPreferences("ranah.contacts.policy", Activity.MODE_PRIVATE)
    private val keyguard = activity.getSystemService(KeyguardManager::class.java)
    private var authenticatedUntil = 0L
    private var pending: MethodChannel.Result? = null
    fun isLocked(): Boolean = policy.getBoolean("enabled", false) &&
        (SystemClock.elapsedRealtime() >= authenticatedUntil || keyguard.isDeviceLocked)
    fun lock() { authenticatedUntil = 0L }
    fun secureWindow() {
        if (policy.getBoolean("enabled", false)) activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        else activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }
    private fun key(create: Boolean): SecretKey {
        val alias = "${activity.packageName}.contacts.aes.v1"
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(alias, null) as? SecretKey)?.let { return it }
        check(create) { "Contact key unavailable" }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256).build())
        }.generateKey()
    }
    private fun file(namespace: String): AtomicFile {
        require(namespace.startsWith("ranah.contacts.v1."))
        val hash = MessageDigest.getInstance("SHA-256").digest(namespace.toByteArray()).joinToString("") { "%02x".format(it) }
        return AtomicFile(File(activity.noBackupFilesDir, "contacts-$hash.v1"))
    }
    fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "status" -> result.success(mapOf("enabled" to policy.getBoolean("enabled", false),
                    "locked" to isLocked(), "supported" to keyguard.isDeviceSecure))
                "lock" -> { lock(); result.success(null) }
                "authenticate" -> {
                    if (pending != null) { result.error("AUTH_BUSY", "Konfirmasi perangkat masih terbuka.", null); return }
                    if (!keyguard.isDeviceSecure) { result.success(false); return }
                    val intent = keyguard.createConfirmDeviceCredentialIntent("Buka kontak RANAH", "Konfirmasi kunci perangkat untuk mengakses kontak tambahan.")
                    if (intent == null) { result.success(false); return }
                    pending = result
                    try { activity.startActivityForResult(intent, 4201) }
                    catch (_: Exception) { pending = null; result.success(false) }
                }
                "setProtection" -> {
                    if (SystemClock.elapsedRealtime() >= authenticatedUntil) { result.error("LOCKED", "Buka perlindungan terlebih dahulu.", null); return }
                    if (!policy.edit().putBoolean("enabled", call.argument<Boolean>("enabled") == true).commit()) throw IllegalStateException()
                    secureWindow()
                    result.success(null)
                }
                "read", "write" -> {
                    if (isLocked()) { result.error("LOCKED", "Kontak tambahan terkunci.", null); return }
                    val namespace = call.argument<String>("key") ?: throw IllegalArgumentException()
                    val file = file(namespace)
                    val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                    if (call.method == "read") {
                        if (!file.baseFile.exists() && !File(file.baseFile.path + ".bak").exists()) { result.success(null); return }
                        val parts = String(file.readFully(), Charsets.UTF_8).split(':')
                        require(parts.size == 2)
                        cipher.init(Cipher.DECRYPT_MODE, key(create = false), GCMParameterSpec(128, Base64.decode(parts[0], Base64.NO_WRAP)))
                        cipher.updateAAD(namespace.toByteArray(Charsets.UTF_8))
                        result.success(String(cipher.doFinal(Base64.decode(parts[1], Base64.NO_WRAP)), Charsets.UTF_8))
                    } else {
                        val value = call.argument<String>("value") ?: throw IllegalArgumentException()
                        cipher.init(Cipher.ENCRYPT_MODE, key(create = true))
                        cipher.updateAAD(namespace.toByteArray(Charsets.UTF_8))
                        val bytes = (Base64.encodeToString(cipher.iv, Base64.NO_WRAP) + ":" +
                            Base64.encodeToString(cipher.doFinal(value.toByteArray(Charsets.UTF_8)), Base64.NO_WRAP)).toByteArray(Charsets.UTF_8)
                        val stream = file.startWrite()
                        try { stream.write(bytes); file.finishWrite(stream) }
                        catch (error: Exception) { file.failWrite(stream); throw error }
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            result.error("VAULT_UNAVAILABLE", "Penyimpanan kontak terlindung belum dapat dibuka. Data lama dipertahankan.", null)
        }
    }
    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != 4201) return false
        val result = pending ?: return true
        pending = null
        val approved = resultCode == Activity.RESULT_OK
        authenticatedUntil = if (approved) SystemClock.elapsedRealtime() + 120000 else 0L
        result.success(approved)
        return true
    }
}
