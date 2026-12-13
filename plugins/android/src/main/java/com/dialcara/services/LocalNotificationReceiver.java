package com.dialcara.services;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** Lo despierta AlarmManager a la hora programada y muestra el aviso. */
public class LocalNotificationReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        int id = intent.getIntExtra("id", 0);
        AlarmStore.forget(context, id);  // ya sonó: no hay que reprogramarlo tras reiniciar
        Notifier.show(context, id, intent.getStringExtra("title"), intent.getStringExtra("body"));
    }
}
