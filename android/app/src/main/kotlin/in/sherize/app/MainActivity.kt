package `in`.sherize.app

import android.app.Activity
import android.content.Intent
import com.facebook.FacebookSdk
import com.facebook.appevents.AppEventsLogger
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
        private const val META_ATTRIBUTION_CHANNEL = "in.sherize.app/meta_attribution"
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
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            META_ATTRIBUTION_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setAttributionConsent" -> setAttributionConsent(call, result)
                else -> result.notImplemented()
            }
        }
    }

    private fun setAttributionConsent(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result,
    ) {
        val granted = call.argument<Boolean>("granted")
        if (granted == null) {
            result.error("invalid_argument", "A consent value is required.", null)
            return
        }
        if (granted && getString(R.string.facebook_client_token).isBlank()) {
            result.error(
                "meta_token_missing",
                "Meta attribution is not configured on this build.",
                null,
            )
            return
        }

        try {
            if (!granted && !FacebookSdk.isInitialized()) {
                // Fresh decline: the provider is removed, so Meta has not
                // initialized and there is nothing to revoke in this process.
                result.success(null)
                return
            }

            if (granted) {
                // Keep auto-init disabled. The SDK provider is removed and this
                // is the only point that initializes the SDK, after consent.
                if (!FacebookSdk.isInitialized()) {
                    FacebookSdk.sdkInitialize(applicationContext)
                }
                FacebookSdk.setAdvertiserIDCollectionEnabled(true)
                AppEventsLogger.setFlushBehavior(AppEventsLogger.FlushBehavior.AUTO)
                // sdkInitialize registers lifecycle tracking when this saved
                // flag is already true. Avoid registering it a second time on
                // restored consent, while still activating it on first allow.
                if (!FacebookSdk.getAutoLogAppEventsEnabled()) {
                    FacebookSdk.setAutoLogAppEventsEnabled(true)
                }
                FacebookSdk.fullyInitialize()
            } else {
                // Stop queued events from being automatically flushed after
                // the user withdraws. The SDK offers no public queue-clear API.
                AppEventsLogger.setFlushBehavior(
                    AppEventsLogger.FlushBehavior.EXPLICIT_ONLY,
                )
                FacebookSdk.setAutoLogAppEventsEnabled(false)
                FacebookSdk.setAdvertiserIDCollectionEnabled(false)
                FacebookSdk.setAutoInitEnabled(false)
            }
            result.success(null)
        } catch (error: Exception) {
            // An initialization failure must not leave automatic collection on.
            try {
                AppEventsLogger.setFlushBehavior(
                    AppEventsLogger.FlushBehavior.EXPLICIT_ONLY,
                )
                FacebookSdk.setAutoLogAppEventsEnabled(false)
                FacebookSdk.setAdvertiserIDCollectionEnabled(false)
                FacebookSdk.setAutoInitEnabled(false)
            } catch (_: Exception) {
                // The manifest remains fail-closed if the SDK cannot be reset.
            }
            result.error("meta_sdk_configuration_failed", error.message, null)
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
