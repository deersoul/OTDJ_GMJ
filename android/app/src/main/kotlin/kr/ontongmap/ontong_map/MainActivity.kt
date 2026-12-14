package kr.ontongmap.ontong_map

import android.os.SystemClock
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var firstBackAt: Long? = null
    private var exitHint: Toast? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kr.ontongmap/navigation")
            .setMethodCallHandler { call, result ->
                if (call.method == "backAtHome") {
                    val now = SystemClock.elapsedRealtime()
                    val first = firstBackAt
                    if (first != null && now - first <= 2000L) {
                        exitHint?.cancel()
                        finish()
                    } else {
                        firstBackAt = now
                        exitHint?.cancel()
                        exitHint = Toast.makeText(this, "뒤로가기를 한 번 더 누르면 종료됩니다.", Toast.LENGTH_SHORT)
                        exitHint?.show()
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onPause() {
        firstBackAt = null
        exitHint?.cancel()
        super.onPause()
    }
}
