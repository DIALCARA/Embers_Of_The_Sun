package com.dialcara.services;

import android.Manifest;
import android.annotation.SuppressLint;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;

import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;
import androidx.core.content.ContextCompat;

/** Muestra notificaciones (locales y push con el juego abierto) en el canal del juego. */
final class Notifier {
    static final String CHANNEL_ID = "dialcara_general";

    private Notifier() {
    }

    /** El nombre lo pone el juego (traducido); si el canal ya existe, solo se actualiza el nombre. */
    static void ensureChannel(Context c, String name) {
        if (Build.VERSION.SDK_INT < 26) return;
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (nm == null) return;
        NotificationChannel existing = nm.getNotificationChannel(CHANNEL_ID);
        String label = name == null || name.isEmpty()
                ? (existing != null ? existing.getName().toString() : "Avisos") : name;
        nm.createNotificationChannel(new NotificationChannel(CHANNEL_ID, label, NotificationManager.IMPORTANCE_DEFAULT));
    }

    @SuppressLint("MissingPermission")
    static void show(Context c, int id, String title, String body) {
        if (Build.VERSION.SDK_INT >= 33
                && ContextCompat.checkSelfPermission(c, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED) {
            return;
        }
        ensureChannel(c, null);
        Intent launch = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        PendingIntent open = launch == null ? null : PendingIntent.getActivity(c, id, launch,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        NotificationCompat.Builder b = new NotificationCompat.Builder(c, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_dialcara)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(new NotificationCompat.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .setPriority(NotificationCompat.PRIORITY_DEFAULT);
        if (open != null) b.setContentIntent(open);
        NotificationManagerCompat.from(c).notify(id, b.build());
    }
}
