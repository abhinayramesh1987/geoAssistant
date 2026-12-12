package `in`.coder.managemobile.manage_mobile

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.WifiInfo
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.app.PendingIntent
import android.content.SharedPreferences
import android.provider.Settings
import androidx.core.app.NotificationCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var bluetoothInUse = false
    private val bluetoothReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            bluetoothInUse = intent?.action == BluetoothDevice.ACTION_ACL_CONNECTED
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val filter = IntentFilter().apply {
            addAction(BluetoothDevice.ACTION_ACL_CONNECTED)
            addAction(BluetoothDevice.ACTION_ACL_DISCONNECTED)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(bluetoothReceiver, filter, RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(bluetoothReceiver, filter)
        }
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        noticeChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "read" -> result.success(readSnapshot())
                "applyRinger" -> result.success(applyRinger(call.argument<String>("mode")))
                "openWifiPanel" -> {
                    startActivity(Intent(Settings.Panel.ACTION_WIFI))
                    result.success(null)
                }
                "openNotificationPolicy" -> {
                    startActivity(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                    result.success(null)
                }
                "showNotice" -> {
                    showNotice(
                        call.argument<String>("title"),
                        call.argument<String>("body"),
                        call.argument<Boolean>("headsUp") == true,
                        call.argument<String>("step") ?: "none",
                        call.argument<String>("label") ?: "Open",
                        call.argument<String>("noticeId") ?: "",
                    )
                    result.success(null)
                }
                "consumeNoticeTap" -> result.success(consumeNoticeTap())
                "requestNotices" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 41)
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        unregisterReceiver(bluetoothReceiver)
        super.onDestroy()
    }

    private fun readSnapshot(): Map<String, Any?> {
        val notifications = getSystemService(NotificationManager::class.java)
        val canSilence = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            notifications.isNotificationPolicyAccessGranted
        } else {
            true
        }
        val connectivity = getSystemService(ConnectivityManager::class.java)
        val capabilities = connectivity.getNetworkCapabilities(connectivity.activeNetwork)
        val wifi = capabilities?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        val info = capabilities?.transportInfo as? WifiInfo
        val bssid = cleanBssid(info?.bssid)
        val ssid = info?.ssid?.trim('"')?.takeIf { it.isNotBlank() && it != "<unknown ssid>" }
        return mapOf(
            "canToggleWifi" to false,
            "canToggleBluetooth" to false,
            "canSetSilent" to canSilence,
            "offersPanels" to true,
            "canRequestSilent" to true,
            "wifiAssociated" to (wifi && bssid != null),
            "bssid" to bssid,
            "ssid" to ssid,
            "bluetoothInUse" to (bluetoothInUse && BluetoothAdapter.getDefaultAdapter()?.isEnabled == true),
        )
    }

    private fun applyRinger(mode: String?): Boolean {
        val notifications = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !notifications.isNotificationPolicyAccessGranted) {
            return false
        }
        val audio = getSystemService(AudioManager::class.java)
        when (mode) {
            "silent" -> {
                notifications.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_NONE)
                audio.ringerMode = AudioManager.RINGER_MODE_SILENT
            }
            "vibrate" -> {
                notifications.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
                audio.ringerMode = AudioManager.RINGER_MODE_VIBRATE
            }
            else -> {
                notifications.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
                audio.ringerMode = AudioManager.RINGER_MODE_NORMAL
            }
        }
        return true
    }

    private fun showNotice(title: String?, body: String?, headsUp: Boolean, step: String, label: String, noticeId: String) {
        val notifications = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val importance = if (headsUp) NotificationManager.IMPORTANCE_HIGH else NotificationManager.IMPORTANCE_LOW
            notifications.createNotificationChannel(NotificationChannel(NOTICE_CHANNEL, "Place notices", importance))
        }
        val builder = NotificationCompat.Builder(this, NOTICE_CHANNEL)
            .setSmallIcon(android.R.drawable.ic_lock_silent_mode)
            .setContentTitle(title ?: "Manage")
            .setContentText(body ?: "")
            .setAutoCancel(true)
            .setPriority(if (headsUp) NotificationCompat.PRIORITY_HIGH else NotificationCompat.PRIORITY_LOW)
        if (step == "wifi" || step == "silentPermission") {
            val open = stepIntent(step, noticeId)
            builder.setContentIntent(open)
            builder.addAction(0, label, open)
        }
        notifications.notify((title ?: "notice").hashCode(), builder.build())
    }

    private fun stepIntent(step: String, noticeId: String): PendingIntent {
        val intent = Intent(this, NoticeStepReceiver::class.java).apply {
            action = ACTION_STEP
            putExtra(EXTRA_STEP, step)
            putExtra(EXTRA_NOTICE, noticeId)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(this, step.hashCode(), intent, flags)
    }

    private fun consumeNoticeTap(): String? {
        val prefs = noticePrefs()
        val id = prefs.getString(KEY_NOTICE, null)
        if (id != null) prefs.edit().remove(KEY_NOTICE).apply()
        return id
    }

    private fun noticePrefs(): SharedPreferences = getSharedPreferences(PREFS, MODE_PRIVATE)

    private fun cleanBssid(value: String?): String? {
        if (value.isNullOrBlank() || value == "02:00:00:00:00:00") return null
        return value
    }

    companion object {
        private const val CHANNEL = "in.coder.managemobile/device"
        private const val NOTICE_CHANNEL = "place.notices"
        const val ACTION_STEP = "in.coder.managemobile.NOTICE_STEP"
        const val EXTRA_STEP = "step"
        const val EXTRA_NOTICE = "noticeId"
        const val PREFS = "manage.notices"
        const val KEY_NOTICE = "tappedNoticeId"
        private var noticeChannel: MethodChannel? = null

        fun deliverTap(noticeId: String?) {
            if (noticeId.isNullOrBlank()) return
            val channel = noticeChannel ?: return
            Handler(Looper.getMainLooper()).post {
                channel.invokeMethod("noticeTapped", noticeId)
            }
        }
    }
}

class NoticeStepReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val step = intent.getStringExtra(MainActivity.EXTRA_STEP) ?: return
        val noticeId = intent.getStringExtra(MainActivity.EXTRA_NOTICE)
        val panel = when (step) {
            "wifi" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                Intent(Settings.Panel.ACTION_WIFI)
            } else {
                Intent(Settings.ACTION_WIFI_SETTINGS)
            }
            "silentPermission" -> Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
            else -> return
        }
        panel.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(panel)
        if (!noticeId.isNullOrBlank()) {
            context.getSharedPreferences(MainActivity.PREFS, Context.MODE_PRIVATE)
                .edit()
                .putString(MainActivity.KEY_NOTICE, noticeId)
                .apply()
            MainActivity.deliverTap(noticeId)
        }
    }
}
