package com.thezooom.oraclex_dart

import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import com.google.android.gms.ads.identifier.AdvertisingIdClient
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import kotlin.concurrent.thread

class OraclexDartPlugin : FlutterPlugin, MethodCallHandler {

    private lateinit var channel: MethodChannel
    private lateinit var adIdChannel: MethodChannel
    private lateinit var context: Context
    private val main = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)
        adIdChannel = MethodChannel(binding.binaryMessenger, AD_ID_CHANNEL_NAME)
        adIdChannel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "isPackageInstalled" -> handleIsPackageInstalled(call, result)
            "getAdvertisingId" -> handleGetAdvertisingId(result)
            else -> result.notImplemented()
        }
    }

    private fun handleIsPackageInstalled(call: MethodCall, result: Result) {
        val packageName = call.argument<String>("packageName")?.trim()
        if (packageName.isNullOrBlank()) {
            result.success(false)
            return
        }
        if (!packageName.contains('.')) {
            result.success(false)
            return
        }
        val installed = try {
            // 네이티브 SDK 는 getLaunchIntentForPackage 를 쓰지만, launcher activity 가
            // 없는 앱도 설치로 잡으려고 getPackageInfo 를 쓴다.
            // 매체사 앱 <queries> 에 없는 패키지는 Android 11+ 에서 미설치로 보인다.
            context.packageManager.getPackageInfo(packageName, 0)
            true
        } catch (e: PackageManager.NameNotFoundException) {
            false
        } catch (e: Throwable) {
            // 웹 콜백이 항상 boolean 을 받도록 어떤 예외도 false 로 답한다.
            false
        }
        result.success(installed)
    }

    /**
     * 광고 ID(GAID). getAdvertisingIdInfo 는 메인 스레드에서 부르면 예외라
     * 별도 스레드에서 읽고 메인 스레드에서 회신한다.
     * 실패는 채널 오류로 보내고, Dart 호출부가 zeros UUID 로 바꾼다.
     */
    private fun handleGetAdvertisingId(result: Result) {
        val ctx = context
        thread(name = "oraclex-ad-id") {
            try {
                val id = AdvertisingIdClient.getAdvertisingIdInfo(ctx).id
                main.post { result.success(id) }
            } catch (e: Exception) {
                main.post { result.error("readFailed", e.javaClass.simpleName, null) }
            }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        adIdChannel.setMethodCallHandler(null)
    }

    companion object {
        const val CHANNEL_NAME = "com.thezooom.oraclex_dart/install_checker"
        const val AD_ID_CHANNEL_NAME = "com.thezooom.oraclex_dart/advertising_id"
    }
}
