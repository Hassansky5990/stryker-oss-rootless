package com.strykeross.rootless

import com.strykeross.rootless.engine.RootlessEngineHost
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {

    private var engineHost: RootlessEngineHost? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        engineHost = RootlessEngineHost(this, flutterEngine.dartExecutor.binaryMessenger).also { it.register() }
    }
}
