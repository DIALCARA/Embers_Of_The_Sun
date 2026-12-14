package com.dialcara.services;

import android.Manifest;
import android.app.Activity;
import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.CancellationSignal;

import androidx.annotation.NonNull;

import androidx.core.app.ActivityCompat;
import androidx.core.app.NotificationManagerCompat;
import androidx.core.content.ContextCompat;
import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;

import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;
import com.google.firebase.messaging.FirebaseMessaging;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Set;

/**
 * Puente entre Godot y los servicios de Android que el juego no puede usar por REST:
 *  - Inicio de sesión con Google (Credential Manager): devuelve un ID token de Google que el juego
 *    canjea en Firebase Auth por REST (core/cloud.gd).
 *  - Notificaciones push (Firebase Cloud Messaging): temas a los que se suscribe el móvil.
 *  - Notificaciones locales programadas (AlarmManager), sin servidor.
 *  - Compras de Google Play (Billing.java) y anuncios de AdMob con su consentimiento (Ads.java).
 * En Godot: Engine.get_singleton("DialcaraServices").
 */
public class DialcaraServices extends GodotPlugin {
    private static final int PERMISSION_REQUEST = 7301;
    private Billing billing;
    private Ads ads;

    public DialcaraServices(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "DialcaraServices";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new java.util.HashSet<>();
        s.add(new SignalInfo("google_signed_in", String.class, String.class, String.class));
        s.add(new SignalInfo("google_failed", String.class));
        s.add(new SignalInfo("push_token", String.class));
        s.add(new SignalInfo("notification_permission", Boolean.class));
        // Compras (Billing.java)
        s.add(new SignalInfo("billing_products", String.class));
        s.add(new SignalInfo("billing_owned", String.class));
        s.add(new SignalInfo("billing_purchased", String.class));
        s.add(new SignalInfo("billing_failed", String.class, String.class));
        s.add(new SignalInfo("billing_closed", String.class, Boolean.class));
        s.add(new SignalInfo("billing_unavailable", String.class));
        // Anuncios (Ads.java)
        s.add(new SignalInfo("ads_ready"));
        s.add(new SignalInfo("ad_rewarded"));
        s.add(new SignalInfo("ad_closed", Boolean.class));
        s.add(new SignalInfo("ad_failed", String.class));
        return s;
    }

    private void emit(String signal, Object... args) {
        runOnRenderThread(() -> emitSignal(signal, args));
    }

    // --- Google ---------------------------------------------------------------

    /** Muestra el selector de cuentas de Google. Responde con google_signed_in(token, email, nombre) o google_failed(motivo). */
    @UsedByGodot
    public void googleSignIn() {
        Activity a = getActivity();
        if (a == null) {
            emit("google_failed", "no_activity");
            return;
        }
        a.runOnUiThread(() -> {
            try {
                GetSignInWithGoogleOption option =
                        new GetSignInWithGoogleOption.Builder(a.getString(R.string.default_web_client_id)).build();
                GetCredentialRequest request = new GetCredentialRequest.Builder().addCredentialOption(option).build();
                CredentialManager.Companion.create(a).getCredentialAsync(a, request, new CancellationSignal(),
                        ContextCompat.getMainExecutor(a),
                        new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                            @Override
                            public void onResult(GetCredentialResponse response) {
                                Credential c = response.getCredential();
                                if (c instanceof CustomCredential
                                        && GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(c.getType())) {
                                    GoogleIdTokenCredential g = GoogleIdTokenCredential.createFrom(c.getData());
                                    String name = g.getDisplayName() == null ? "" : g.getDisplayName();
                                    emit("google_signed_in", g.getIdToken(), g.getId(), name);
                                } else {
                                    emit("google_failed", "unexpected_credential");
                                }
                            }

                            @Override
                            public void onError(@NonNull GetCredentialException e) {
                                emit("google_failed", e instanceof GetCredentialCancellationException
                                        ? "cancelled" : e.getClass().getSimpleName() + ": " + e.getMessage());
                            }
                        });
            } catch (Exception e) {
                emit("google_failed", e.getClass().getSimpleName() + ": " + e.getMessage());
            }
        });
    }

    // --- Compras (Google Play Billing) -------------------------------------------

    @UsedByGodot
    public void billingStart(String[] inapp, String[] subs) {
        Activity a = getActivity();
        if (a == null) return;
        if (billing == null) billing = new Billing(a, this::emit);
        billing.start(inapp, subs);
    }

    @UsedByGodot
    public boolean billingHas(String productId) {
        return billing != null && billing.hasProduct(productId);
    }

    @UsedByGodot
    public void billingBuy(String productId) {
        if (billing == null) {
            emit("billing_failed", productId, "not_ready");
            return;
        }
        billing.buy(productId);
    }

    @UsedByGodot
    public void billingConsume(String token) {
        if (billing != null) billing.consume(token);
    }

    @UsedByGodot
    public void billingAcknowledge(String token) {
        if (billing != null) billing.acknowledge(token);
    }

    @Override
    public void onMainResume() {
        super.onMainResume();
        if (billing != null) billing.refresh();  // compras hechas fuera del juego (pendientes, canjes)
    }

    // --- Anuncios (AdMob) ---------------------------------------------------------

    @UsedByGodot
    public void adsInit(String rewardedUnit, String interstitialUnit) {
        Activity a = getActivity();
        if (a == null) return;
        if (ads == null) ads = new Ads(a, this::emit);
        ads.init(rewardedUnit, interstitialUnit);
    }

    @UsedByGodot
    public boolean adsRewardedReady() {
        return ads != null && ads.rewardedReady();
    }

    @UsedByGodot
    public void adsShowRewarded() {
        if (ads == null) {
            emit("ad_failed", "not_ready");
            return;
        }
        ads.showRewarded();
    }

    @UsedByGodot
    public void adsShowInterstitial() {
        if (ads != null) ads.showInterstitial();
    }

    @UsedByGodot
    public boolean adsPrivacyRequired() {
        return ads != null && ads.privacyOptionsRequired();
    }

    @UsedByGodot
    public void adsShowPrivacy() {
        if (ads != null) ads.showPrivacyOptions();
    }

    // --- Push (FCM) -----------------------------------------------------------

    /** Crea el canal de avisos, se suscribe a los temas y devuelve el token por push_token. */
    @UsedByGodot
    public void pushInit(String channelName, String[] topics) {
        Activity a = getActivity();
        if (a == null) return;
        Notifier.ensureChannel(a, channelName);
        try {
            FirebaseMessaging fm = FirebaseMessaging.getInstance();
            fm.setAutoInitEnabled(true);
            for (String t : topics) fm.subscribeToTopic(t);
            fm.getToken().addOnCompleteListener(task ->
                    emit("push_token", task.isSuccessful() && task.getResult() != null ? task.getResult() : ""));
        } catch (Exception e) {
            emit("push_token", "");
        }
    }

    @UsedByGodot
    public void pushUnsubscribe(String[] topics) {
        try {
            FirebaseMessaging fm = FirebaseMessaging.getInstance();
            for (String t : topics) fm.unsubscribeFromTopic(t);
        } catch (Exception ignored) {
        }
    }

    // --- Permiso de notificaciones -------------------------------------------

    @UsedByGodot
    public boolean hasNotificationPermission() {
        Activity a = getActivity();
        if (a == null) return false;
        if (Build.VERSION.SDK_INT >= 33
                && ContextCompat.checkSelfPermission(a, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED) {
            return false;
        }
        return NotificationManagerCompat.from(a).areNotificationsEnabled();
    }

    /** Muestra el diálogo del sistema (Android 13+). Responde con notification_permission(concedido). */
    @UsedByGodot
    public void requestNotificationPermission() {
        Activity a = getActivity();
        if (a == null) return;
        if (Build.VERSION.SDK_INT >= 33) {
            ActivityCompat.requestPermissions(a, new String[]{Manifest.permission.POST_NOTIFICATIONS}, PERMISSION_REQUEST);
        } else {
            emit("notification_permission", hasNotificationPermission());
        }
    }

    @Override
    public void onMainRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        if (requestCode == PERMISSION_REQUEST) {
            emit("notification_permission", grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED);
        }
    }

    // --- Notificaciones locales ------------------------------------------------

    /** Programa un aviso dentro de delaySeconds (aproximado: Android puede retrasarlo unos minutos). */
    @UsedByGodot
    public void scheduleLocal(int id, String title, String body, int delaySeconds) {
        Activity a = getActivity();
        if (a == null) return;
        AlarmStore.schedule(a, id, title, body, System.currentTimeMillis() + Math.max(1, delaySeconds) * 1000L);
    }

    /** Muestra un aviso ya (para comprobar que el móvil deja mostrar avisos del juego). */
    @UsedByGodot
    public void notifyNow(int id, String title, String body) {
        Activity a = getActivity();
        if (a == null) return;
        Notifier.show(a, id, title, body);
    }

    @UsedByGodot
    public void cancelLocal(int id) {
        Activity a = getActivity();
        if (a == null) return;
        AlarmStore.cancel(a, id);
        NotificationManagerCompat.from(a).cancel(id);
    }

    // --- Fabricantes que bloquean los avisos (Xiaomi y similares) ----------------

    /** Xiaomi/Redmi/POCO, Huawei, Oppo, Vivo, Realme, OnePlus...: sin "inicio automático",
     *  el sistema no deja que el juego se despierte para mostrar un aviso con el juego cerrado. */
    @UsedByGodot
    public boolean needsAutostart() {
        String m = (Build.MANUFACTURER + " " + Build.BRAND).toLowerCase();
        for (String k : new String[]{"xiaomi", "redmi", "poco", "huawei", "honor", "oppo", "vivo", "realme", "oneplus", "meizu", "asus", "letv"}) {
            if (m.contains(k)) return true;
        }
        return false;
    }

    /** Abre la pantalla del fabricante para permitir el inicio automático (o, si no existe, la de la app). */
    @UsedByGodot
    public void openAutostartSettings() {
        Activity a = getActivity();
        if (a == null) return;
        String[][] targets = {
                {"com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"},
                {"com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"},
                {"com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"},
                {"com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"},
                {"com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"},
                {"com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"},
                {"com.oneplus.security", "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity"},
        };
        for (String[] t : targets) {
            try {
                Intent i = new Intent().setComponent(new android.content.ComponentName(t[0], t[1]))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                if (i.resolveActivity(a.getPackageManager()) != null) {
                    a.startActivity(i);
                    return;
                }
            } catch (Exception ignored) {
            }
        }
        try {
            Intent i = new Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    android.net.Uri.fromParts("package", a.getPackageName(), null)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            a.startActivity(i);
        } catch (Exception ignored) {
        }
    }
}
