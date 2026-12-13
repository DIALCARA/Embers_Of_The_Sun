package com.dialcara.services;

import androidx.annotation.NonNull;

import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;

/**
 * Con el juego CERRADO o en segundo plano, Android muestra los push solo.
 * Con el juego ABIERTO llegan aquí y hay que mostrarlos a mano.
 */
public class PushService extends FirebaseMessagingService {
    @Override
    public void onMessageReceived(@NonNull RemoteMessage message) {
        RemoteMessage.Notification n = message.getNotification();
        if (n != null) {
            Notifier.show(this, (int) (System.currentTimeMillis() % 100000) + 1000,
                    n.getTitle() == null ? "" : n.getTitle(), n.getBody() == null ? "" : n.getBody());
        }
    }

    @Override
    public void onNewToken(@NonNull String token) {
        // Los avisos se envían por temas: no hace falta guardar el token en ningún servidor.
    }
}
