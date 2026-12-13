package com.dialcara.services;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** Al encender el móvil, vuelve a programar los avisos locales (Android los borra al apagarse). */
public class BootReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        String action = intent.getAction();
        if (Intent.ACTION_BOOT_COMPLETED.equals(action) || "android.intent.action.QUICKBOOT_POWERON".equals(action)
                || Intent.ACTION_MY_PACKAGE_REPLACED.equals(action)) {
            AlarmStore.restore(context);
        }
    }
}
