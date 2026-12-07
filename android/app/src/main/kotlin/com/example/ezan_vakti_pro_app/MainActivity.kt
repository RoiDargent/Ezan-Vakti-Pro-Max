package com.example.ezan_vakti_pro_app

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Build
import android.os.SystemClock
import android.widget.RemoteViews
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.res.Configuration

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.ezanvakti/notification"
    private val NOTIF_ID = 1001

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestNotificationPermission" -> {
                        requestNotificationPermission()
                        result.success(null)
                    }
                    "showPrayerNotification" -> {
                        val location = call.argument<String>("location") ?: ""
                        val nextLabel = call.argument<String>("nextLabel") ?: ""
                        val nextName = call.argument<String>("nextName") ?: ""
                        val nextTime = call.argument<String>("nextTime") ?: ""
                        val remainingMs = call.argument<Number>("remainingMs")?.toLong() ?: 0L
                        val times = call.argument<List<String>>("times") ?: emptyList()
                        val activeIndex = call.argument<Int>("activeIndex") ?: -1

                        showPrayerNotification(
                            location, nextLabel, nextName, nextTime,
                            remainingMs, times, activeIndex
                        )
                        result.success(null)
                    }
                    "cancelPrayerNotification" -> {
                        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        manager.cancel(NOTIF_ID)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestNotificationPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED
            ) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    100
                )
            }
        }
    }

    private fun fillTimes(views: RemoteViews, times: List<String>, activeIndex: Int, textColor: Int) {
        val lblIds = intArrayOf(R.id.lbl_0, R.id.lbl_1, R.id.lbl_2, R.id.lbl_3, R.id.lbl_4, R.id.lbl_5, R.id.lbl_6)
        val timeIds = intArrayOf(R.id.time_0, R.id.time_1, R.id.time_2, R.id.time_3, R.id.time_4, R.id.time_5, R.id.time_6)
        val activeColor = Color.parseColor("#E65100")

        for (i in 0 until 7) {
            if (i < times.size) {
                views.setTextViewText(timeIds[i], times[i])
            }
            val c = if (i == activeIndex) activeColor else textColor
            views.setTextColor(lblIds[i], c)
            views.setTextColor(timeIds[i], c)
        }
    }

    private fun showPrayerNotification(
        location: String,
        nextLabel: String,
        nextName: String,
        nextTime: String,
        remainingMs: Long,
        times: List<String>,
        activeIndex: Int
    ) {
        // İzin yoksa sessizce çık (izin penceresi sadece Ayarlar'dan açılır)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
            != PackageManager.PERMISSION_GRANTED
        ) {
            return
        }

        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = "prayer_times_persistent_v3"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Namaz Vakitleri (Sabit)",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                setShowBadge(false)
                setSound(null, null)
                enableVibration(false)
            }
            manager.createNotificationChannel(channel)
        }

        // Koyu/açık temaya göre yazı rengi
        val night = (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
                Configuration.UI_MODE_NIGHT_YES
        val textColor = if (night) Color.WHITE else Color.parseColor("#212121")

        // Açılmış (büyük) görünüm: üst satır + 7 vakit
        val big = RemoteViews(packageName, R.layout.notification_prayer)
        big.setTextViewText(R.id.tv_location, location)
        big.setTextColor(R.id.tv_location, textColor)
        big.setTextViewText(R.id.tv_next_label, "$nextLabel ")
        big.setTextColor(R.id.tv_next_label, textColor)
        big.setTextColor(R.id.tv_countdown, textColor)

        val targetTime = SystemClock.elapsedRealtime() + remainingMs
        big.setChronometer(R.id.tv_countdown, targetTime, "%s", true)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            big.setChronometerCountDown(R.id.tv_countdown, true)
        }
        fillTimes(big, times, activeIndex, textColor)

        // Kapalı görünümdeki "7 saat 9 dk kaldı." yazısı
        val totalMin = (remainingMs / 60000).toInt()
        val remainingText = when {
            totalMin >= 60 -> "${totalMin / 60} saat ${totalMin % 60} dk kaldı."
            totalMin >= 1 -> "$totalMin dk kaldı."
            else -> "1 dakikadan az kaldı."
        }

        val intent = packageManager.getLaunchIntentForPackage(packageName)
        val pendingIntent = PendingIntent.getActivity(
            this, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(R.drawable.ic_stat_mosque)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setContentTitle(location)
            .setContentText(remainingText)
            .setSubText("$nextName:$nextTime")
            .setCustomBigContentView(big)
            // Üst başlıktaki geri sayım (görseldeki "9:20:28")
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setWhen(System.currentTimeMillis() + remainingMs)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(pendingIntent)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .build()

        manager.notify(NOTIF_ID, notification)
    }
}