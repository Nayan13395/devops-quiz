package com.nayan.devops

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
	}
}
