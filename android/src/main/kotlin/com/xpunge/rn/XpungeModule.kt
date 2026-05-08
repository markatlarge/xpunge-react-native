package com.xpunge.rn

import com.facebook.react.bridge.*
import java.util.concurrent.Executors

class XpungeModule(reactContext: ReactApplicationContext) :
    ReactContextBaseJavaModule(reactContext) {

    override fun getName() = "XpungeRN"

    private val detector = XpungeDetector(reactContext)
    private val executor = Executors.newSingleThreadExecutor()

    @ReactMethod
    fun initialize(apiKey: String, promise: Promise) {
        executor.execute {
            try {
                detector.initialize(apiKey)
                promise.resolve(null)
            } catch (e: Exception) {
                promise.reject("INIT_ERROR", e.message, e)
            }
        }
    }

    @ReactMethod
    fun analyzeImage(base64: String, promise: Promise) {
        executor.execute {
            try {
                val bytes = android.util.Base64.decode(base64, android.util.Base64.DEFAULT)
                val results = detector.analyzeImage(bytes)
                promise.resolve(toWritableArray(results))
            } catch (e: Exception) {
                promise.reject("DETECTION_ERROR", e.message, e)
            }
        }
    }

    @ReactMethod
    fun analyzeFile(filePath: String, promise: Promise) {
        executor.execute {
            try {
                val results = detector.analyzeFile(filePath)
                promise.resolve(toWritableArray(results))
            } catch (e: Exception) {
                promise.reject("DETECTION_ERROR", e.message, e)
            }
        }
    }

    override fun invalidate() {
        super.invalidate()
        detector.dispose()
        executor.shutdown()
    }

    private fun toWritableArray(detections: List<Map<String, Any>>): WritableArray {
        val arr = Arguments.createArray()
        for (det in detections) {
            val map = Arguments.createMap()
            map.putString("label",      det["label"] as String)
            map.putDouble("confidence", det["confidence"] as Double)
            map.putDouble("x",          det["x"] as Double)
            map.putDouble("y",          det["y"] as Double)
            map.putDouble("width",      det["width"] as Double)
            map.putDouble("height",     det["height"] as Double)
            arr.pushMap(map)
        }
        return arr
    }
}
