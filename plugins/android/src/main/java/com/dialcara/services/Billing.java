package com.dialcara.services;

import android.app.Activity;

import androidx.annotation.NonNull;

import com.android.billingclient.api.AcknowledgePurchaseParams;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.ConsumeParams;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.PurchasesUpdatedListener;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Google Play Billing. El juego (core/play_store.gd) decide qué entregar; aquí solo se habla con Play:
 *  - start(inapp, subs): conecta, pide precios (billing_products) y lo ya comprado (billing_owned).
 *  - buy(id): abre la compra de Play; el resultado llega por billing_purchased / billing_failed.
 *  - consume(token) / acknowledge(token): cerrar la compra (si no, Play la devuelve a los 3 días).
 */
class Billing implements PurchasesUpdatedListener {
    interface Emitter {
        void emit(String signal, Object... args);
    }

    private final Activity activity;
    private final Emitter out;
    private BillingClient client;
    private final Map<String, ProductDetails> details = new HashMap<>();
    private String[] inapp = new String[0];
    private String[] subs = new String[0];
    private String buying = "";

    Billing(Activity activity, Emitter out) {
        this.activity = activity;
        this.out = out;
    }

    void start(String[] inappIds, String[] subsIds) {
        inapp = inappIds;
        subs = subsIds;
        if (client == null) {
            client = BillingClient.newBuilder(activity)
                    .setListener(this)
                    .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
                    .enableAutoServiceReconnection()
                    .build();
        }
        if (client.isReady()) {
            refresh();
            return;
        }
        client.startConnection(new BillingClientStateListener() {
            @Override
            public void onBillingSetupFinished(@NonNull BillingResult r) {
                if (r.getResponseCode() == BillingClient.BillingResponseCode.OK) {
                    refresh();
                } else {
                    out.emit("billing_unavailable", r.getResponseCode() + ": " + r.getDebugMessage());
                }
            }

            @Override
            public void onBillingServiceDisconnected() {
            }
        });
    }

    /** Precios y compras ya hechas (al empezar y al volver al juego). */
    void refresh() {
        if (client == null || !client.isReady()) return;
        query(inapp, BillingClient.ProductType.INAPP);
        query(subs, BillingClient.ProductType.SUBS);
        owned();
    }

    private void query(String[] ids, String type) {
        if (ids.length == 0) return;
        List<QueryProductDetailsParams.Product> list = new ArrayList<>();
        for (String id : ids) {
            list.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id).setProductType(type).build());
        }
        QueryProductDetailsParams params = QueryProductDetailsParams.newBuilder().setProductList(list).build();
        client.queryProductDetailsAsync(params, (r, result) -> {
            JSONObject prices = new JSONObject();
            try {
                for (ProductDetails d : result.getProductDetailsList()) {
                    details.put(d.getProductId(), d);
                    prices.put(d.getProductId(), price(d));
                }
            } catch (Exception ignored) {
            }
            out.emit("billing_products", prices.toString());
        });
    }

    private static String price(ProductDetails d) {
        ProductDetails.OneTimePurchaseOfferDetails one = d.getOneTimePurchaseOfferDetails();
        if (one != null) return one.getFormattedPrice();
        List<ProductDetails.SubscriptionOfferDetails> offers = d.getSubscriptionOfferDetails();
        if (offers != null && !offers.isEmpty()) {
            List<ProductDetails.PricingPhase> phases = offers.get(0).getPricingPhases().getPricingPhaseList();
            if (!phases.isEmpty()) return phases.get(phases.size() - 1).getFormattedPrice();
        }
        return "";
    }

    private void owned() {
        final JSONArray all = new JSONArray();
        final int[] pending = {2};
        for (String type : new String[]{BillingClient.ProductType.INAPP, BillingClient.ProductType.SUBS}) {
            client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(type).build(), (r, purchases) -> {
                synchronized (all) {
                    for (Purchase p : purchases) {
                        if (p.getPurchaseState() == Purchase.PurchaseState.PURCHASED) all.put(json(p));
                    }
                    pending[0]--;
                    if (pending[0] == 0) out.emit("billing_owned", all.toString());
                }
            });
        }
    }

    private static JSONObject json(Purchase p) {
        JSONObject o = new JSONObject();
        try {
            o.put("ids", new JSONArray(p.getProducts()));
            o.put("token", p.getPurchaseToken());
            o.put("acknowledged", p.isAcknowledged());
            o.put("order", p.getOrderId() == null ? "" : p.getOrderId());
        } catch (Exception ignored) {
        }
        return o;
    }

    boolean hasProduct(String id) {
        return details.containsKey(id);
    }

    void buy(String id) {
        ProductDetails d = details.get(id);
        if (client == null || !client.isReady() || d == null) {
            out.emit("billing_failed", id, "not_ready");
            return;
        }
        BillingFlowParams.ProductDetailsParams.Builder pb = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(d);
        List<ProductDetails.SubscriptionOfferDetails> offers = d.getSubscriptionOfferDetails();
        if (offers != null && !offers.isEmpty()) pb.setOfferToken(offers.get(0).getOfferToken());
        List<BillingFlowParams.ProductDetailsParams> list = new ArrayList<>();
        list.add(pb.build());
        buying = id;
        activity.runOnUiThread(() -> {
            BillingResult r = client.launchBillingFlow(activity, BillingFlowParams.newBuilder().setProductDetailsParamsList(list).build());
            if (r.getResponseCode() != BillingClient.BillingResponseCode.OK) {
                out.emit("billing_failed", id, code(r.getResponseCode()));
            }
        });
    }

    @Override
    public void onPurchasesUpdated(@NonNull BillingResult r, List<Purchase> purchases) {
        int c = r.getResponseCode();
        if (c == BillingClient.BillingResponseCode.OK && purchases != null) {
            for (Purchase p : purchases) {
                if (p.getPurchaseState() == Purchase.PurchaseState.PURCHASED) {
                    out.emit("billing_purchased", json(p).toString());
                } else if (p.getPurchaseState() == Purchase.PurchaseState.PENDING) {
                    out.emit("billing_failed", p.getProducts().isEmpty() ? buying : p.getProducts().get(0), "pending");
                }
            }
        } else if (c == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED) {
            owned();  // ya lo tenía: que el juego lo recupere
        } else {
            out.emit("billing_failed", buying, code(c));
        }
    }

    void consume(String token) {
        if (client == null) return;
        client.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build(),
                (r, t) -> out.emit("billing_closed", token, r.getResponseCode() == BillingClient.BillingResponseCode.OK));
    }

    void acknowledge(String token) {
        if (client == null) return;
        client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build(),
                r -> out.emit("billing_closed", token, r.getResponseCode() == BillingClient.BillingResponseCode.OK));
    }

    private static String code(int c) {
        switch (c) {
            case BillingClient.BillingResponseCode.USER_CANCELED: return "cancelled";
            case BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED: return "owned";
            case BillingClient.BillingResponseCode.ITEM_UNAVAILABLE: return "unavailable";
            case BillingClient.BillingResponseCode.SERVICE_UNAVAILABLE:
            case BillingClient.BillingResponseCode.NETWORK_ERROR: return "network";
            default: return "error_" + c;
        }
    }
}
