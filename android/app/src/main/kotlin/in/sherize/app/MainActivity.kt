package `in`.sherize.app

import android.app.Activity
import android.content.Intent
import com.google.android.gms.common.api.ResolvableApiException
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.LocationSettingsRequest
import com.google.android.gms.location.Priority
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val CHANNEL = "in.sherize.app/location_settings"
        private const val LOCATION_SETTINGS_REQUEST = 4103
    }

    private var pendingLocationSettingsResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestLocationService" -> requestLocationService(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestLocationService(result: MethodChannel.Result) {
        if (pendingLocationSettingsResult != null) {
            result.success(false)
            return
        }

        val locationRequest = LocationRequest.Builder(
            Priority.PRIORITY_HIGH_ACCURACY,
            10_000L,
        ).build()
        val settingsRequest = LocationSettingsRequest.Builder()
            .addLocationRequest(locationRequest)
            .setAlwaysShow(true)
            .build()

        LocationServices.getSettingsClient(this)
            .checkLocationSettings(settingsRequest)
            .addOnSuccessListener { result.success(true) }
            .addOnFailureListener { error ->
                if (error !is ResolvableApiException) {
                    result.success(false)
                    return@addOnFailureListener
                }

                pendingLocationSettingsResult = result
                try {
                    error.startResolutionForResult(this, LOCATION_SETTINGS_REQUEST)
                } catch (_: Exception) {
                    pendingLocationSettingsResult = null
                    result.success(false)
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != LOCATION_SETTINGS_REQUEST) return

        pendingLocationSettingsResult?.success(resultCode == Activity.RESULT_OK)
        pendingLocationSettingsResult = null
    }
}
