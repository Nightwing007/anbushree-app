package com.example.mobile

import android.os.Handler
import android.os.Looper
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

class MainActivity : FlutterActivity() {
	private val channelName = "anbushree/volume_sos"
	private var eventSink: EventChannel.EventSink? = null
	private val handler = Handler(Looper.getMainLooper())

	private var isVolumePressed = false
	private var pressStartTimestamp = 0L
	private var lastTriggerTimestamp = 0L

	private val holdDurationMs = 2000L
	private val cooldownMs = 8000L

	private val triggerCheck = object : Runnable {
		override fun run() {
			if (!isVolumePressed) {
				return
			}

			val now = System.currentTimeMillis()
			val heldTime = now - pressStartTimestamp
			val cooldownElapsed = now - lastTriggerTimestamp

			if (heldTime >= holdDurationMs && cooldownElapsed >= cooldownMs) {
				lastTriggerTimestamp = now
				isVolumePressed = false
				eventSink?.success("triggered")
				return
			}

			handler.postDelayed(this, 100)
		}
	}

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)

		EventChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
			.setStreamHandler(
				object : EventChannel.StreamHandler {
					override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
						eventSink = events
					}

					override fun onCancel(arguments: Any?) {
						eventSink = null
					}
				}
			)
	}

	override fun dispatchKeyEvent(event: KeyEvent): Boolean {
		val isVolumeKey = event.keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
			event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN

		if (isVolumeKey) {
			when (event.action) {
				KeyEvent.ACTION_DOWN -> {
					if (event.repeatCount == 0 && !isVolumePressed) {
						isVolumePressed = true
						pressStartTimestamp = System.currentTimeMillis()
						handler.removeCallbacks(triggerCheck)
						handler.post(triggerCheck)
					}
				}

				KeyEvent.ACTION_UP -> {
					isVolumePressed = false
					handler.removeCallbacks(triggerCheck)
				}
			}
		}

		return super.dispatchKeyEvent(event)
	}

	override fun onDestroy() {
		handler.removeCallbacks(triggerCheck)
		eventSink = null
		super.onDestroy()
	}
}
