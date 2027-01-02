package io.github.devnirob.sshmanager

import android.app.*
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager

class SessionService : Service() {
    private val channel = "active_sessions"
    private val handler = Handler(Looper.getMainLooper())
    private var count = 0
    private val lock by lazy {
        getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "SSHManager:Interactive")
            .apply { setReferenceCounted(false) }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(channel, "Active sessions", NotificationManager.IMPORTANCE_LOW)
            )
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        count = intent?.getIntExtra("count", count) ?: 0
        if (count <= 0) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (intent?.action == "toggleLock") {
            handler.removeCallbacksAndMessages(null)
            if (lock.isHeld) {
                lock.release()
            } else {
                val duration = 60 * 60 * 1000L
                lock.acquire(duration)
                handler.postDelayed({ if (lock.isHeld) lock.release(); showStatus() }, duration)
            }
        }
        showStatus()
        return START_NOT_STICKY
    }

    @Suppress("DEPRECATION")
    private fun showStatus() {
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val open = PendingIntent.getActivity(this, 0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP), flags)
        val toggle = PendingIntent.getService(this, 1,
            Intent(this, SessionService::class.java).setAction("toggleLock"), flags)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channel)
            else Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        val title = if (count == 1) "1 active session" else "$count active sessions"
        val notification = builder.setSmallIcon(R.drawable.ic_session)
            .setContentTitle("SSH Manager · $title")
            .setContentText(if (lock.isHeld) "Wake lock active · Tap to return" else "Tap to return to your sessions")
            .setContentIntent(open)
            .setCategory(Notification.CATEGORY_SERVICE)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setShowWhen(false).setOngoing(true).setOnlyAlertOnce(true)
            .addAction(0, if (lock.isHeld) "Release wake lock" else "Wake lock · 1 hour", toggle)
            .build()
        startForeground(240, notification)
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        if (lock.isHeld) lock.release()
        super.onDestroy()
    }
}
