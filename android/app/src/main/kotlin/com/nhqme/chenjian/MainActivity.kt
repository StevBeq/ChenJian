package com.nhqme.chenjian

import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import android.os.PersistableBundle
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.nhqme.chenjian/security"
    private val keyAlias = "chenjian_hw_keystore_v1"

    private fun getOrCreateHardwareKey(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = ks.getEntry(keyAlias, null) as? KeyStore.SecretKeyEntry
        if (existing != null) return existing.secretKey

        val keyGen = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            "AndroidKeyStore"
        )
        val spec = KeyGenParameterSpec.Builder(
            keyAlias,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        keyGen.init(spec)
        return keyGen.generateKey()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "setSecureScreen" -> {
                            val enabled = call.argument<Boolean>("enabled") ?: false
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            }
                            result.success(true)
                        }
                        "copySensitive" -> {
                            val text = call.argument<String>("text") ?: ""
                            val label = call.argument<String>("label") ?: "ChenJian Secret"
                            val clipboard =
                                getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                            val clip = ClipData.newPlainText(label, text)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                clip.description.extras = PersistableBundle().apply {
                                    putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
                                }
                            }
                            clipboard.setPrimaryClip(clip)
                            result.success(true)
                        }
                        "sealBytes" -> {
                            val plain = call.argument<ByteArray>("data")
                                ?: return@setMethodCallHandler result.error(
                                    "INVALID_ARGS", "Missing data", null
                                )
                            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                            cipher.init(Cipher.ENCRYPT_MODE, getOrCreateHardwareKey())
                            val iv = cipher.iv
                            val enc = cipher.doFinal(plain)
                            val combined = ByteArray(1 + iv.size + enc.size)
                            combined[0] = iv.size.toByte()
                            System.arraycopy(iv, 0, combined, 1, iv.size)
                            System.arraycopy(enc, 0, combined, 1 + iv.size, enc.size)
                            result.success(combined)
                        }
                        "unsealBytes" -> {
                            val combined = call.argument<ByteArray>("data")
                                ?: return@setMethodCallHandler result.error(
                                    "INVALID_ARGS", "Missing data", null
                                )
                            val ivLen = combined[0].toInt() and 0xFF
                            val iv = combined.copyOfRange(1, 1 + ivLen)
                            val enc = combined.copyOfRange(1 + ivLen, combined.size)
                            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                            cipher.init(
                                Cipher.DECRYPT_MODE,
                                getOrCreateHardwareKey(),
                                GCMParameterSpec(128, iv)
                            )
                            result.success(cipher.doFinal(enc))
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("SECURITY_ERROR", e.message, null)
                }
            }
    }
}
