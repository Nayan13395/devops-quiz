package com.nayan.devops

import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterActivity() {
	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)
		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "devops_quiz/festival_launcher")
			.setMethodCallHandler { call, result ->
				if (call.method != "schedule") {
					result.notImplemented()
				} else {
					try {
						val changes = JSONObject(call.arguments as Map<*, *>).toString()
						getSharedPreferences("festival_launcher", MODE_PRIVATE).edit()
							.putString("changes", changes).apply()
						FestivalIconReceiver.refresh(this)
						result.success(null)
					} catch (error: Exception) {
						result.error("schedule", error.message, null)
					}
				}
			}
		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "devops_quiz/game_vibration")
			.setMethodCallHandler { call, result ->
				if (call.method != "vibrate") {
					result.notImplemented()
					return@setMethodCallHandler
				}

				try {
					val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
						(getSystemService(VibratorManager::class.java)).defaultVibrator
					} else {
						@Suppress("DEPRECATION")
						getSystemService(VIBRATOR_SERVICE) as Vibrator
					}

					if (!vibrator.hasVibrator()) {
						result.success(false)
						return@setMethodCallHandler
					}

					if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
						vibrator.vibrate(
							VibrationEffect.createOneShot(
								100,
								VibrationEffect.DEFAULT_AMPLITUDE,
							),
						)
					} else {
						@Suppress("DEPRECATION")
						vibrator.vibrate(100)
					}
					result.success(true)
				} catch (error: Exception) {
					result.error("vibration_failed", error.message, null)
				}
			}
	}
}
