package com.campus.campus_mobile

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannels()
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return

        val manager = getSystemService(NotificationManager::class.java)

        val channels = listOf(
            Triple("messages", R.string.channel_messages to R.string.channel_messages_description, NotificationManager.IMPORTANCE_HIGH),
            Triple("connections", R.string.channel_connections to R.string.channel_connections_description, NotificationManager.IMPORTANCE_DEFAULT),
            Triple("sessions", R.string.channel_sessions to R.string.channel_sessions_description, NotificationManager.IMPORTANCE_DEFAULT),
            Triple("reminders", R.string.channel_reminders to R.string.channel_reminders_description, NotificationManager.IMPORTANCE_HIGH),
        )

        for ((id, text, importance) in channels) {
            val channel = NotificationChannel(id, getString(text.first), importance)
            channel.description = getString(text.second)
            manager.createNotificationChannel(channel)
        }
    }
}
