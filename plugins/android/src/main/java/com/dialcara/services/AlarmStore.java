package com.dialcara.services;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;

/**
 * Avisos locales programados. Se guardan (SharedPreferences) para volver a programarlos si el móvil
 * se reinicia (BootReceiver): Android borra las alarmas al apagarse.
 * Se usa setAndAllowWhileIdle: suena aunque el móvil esté en reposo (Doze), sin pedir el permiso de
 * alarmas exactas (puede retrasarse unos minutos, que para estos avisos da igual).
 */
final class AlarmStore {
    private static final String PREFS = "dialcara_alarms";

    private AlarmStore() {
    }

    static void schedule(Context c, int id, String title, String body, long triggerAtMillis) {
        AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending(c, id, title, body));
        prefs(c).edit()
                .putLong(id + ".at", triggerAtMillis)
                .putString(id + ".title", title)
                .putString(id + ".body", body)
                .apply();
    }

    static void cancel(Context c, int id) {
        AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        PendingIntent pi = PendingIntent.getBroadcast(c, id, new Intent(c, LocalNotificationReceiver.class),
                PendingIntent.FLAG_NO_CREATE | PendingIntent.FLAG_IMMUTABLE);
        if (am != null && pi != null) {
            am.cancel(pi);
            pi.cancel();
        }
        forget(c, id);
    }

    static void forget(Context c, int id) {
        prefs(c).edit().remove(id + ".at").remove(id + ".title").remove(id + ".body").apply();
    }

    /** Tras reiniciar: vuelve a programar los avisos pendientes (los vencidos salen enseguida). */
    static void restore(Context c) {
        SharedPreferences p = prefs(c);
        long now = System.currentTimeMillis();
        for (String key : p.getAll().keySet()) {
            if (!key.endsWith(".at")) continue;
            int id;
            try {
                id = Integer.parseInt(key.substring(0, key.length() - 3));
            } catch (NumberFormatException e) {
                continue;
            }
            long at = Math.max(now + 60_000L, p.getLong(key, now));
            schedule(c, id, p.getString(id + ".title", ""), p.getString(id + ".body", ""), at);
        }
    }

    private static PendingIntent pending(Context c, int id, String title, String body) {
        Intent i = new Intent(c, LocalNotificationReceiver.class)
                .putExtra("id", id).putExtra("title", title).putExtra("body", body);
        return PendingIntent.getBroadcast(c, id, i, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    private static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }
}
