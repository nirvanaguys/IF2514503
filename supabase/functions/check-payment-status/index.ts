// Supabase Edge Function: check-payment-status
// Memeriksa status pembayaran terkini langsung ke Midtrans Sandbox dari sisi server
// dan menyinkronkannya ke tabel `payments`, `orders`, atau `user_subscriptions`.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function mapMidtransStatus(
  transactionStatus: string,
  fraudStatus?: string,
): "pending" | "paid" | "failed" | "expired" | "cancelled" | "refunded" {
  switch (transactionStatus) {
    case "capture":
      if (fraudStatus === "challenge") return "pending";
      if (fraudStatus === "deny") return "failed";
      return "paid";
    case "settlement":
      return "paid";
    case "pending":
      return "pending";
    case "expire":
      return "expired";
    case "cancel":
      return "cancelled";
    case "deny":
    case "failure":
      return "failed";
    case "refund":
    case "partial_refund":
      return "refunded";
    default:
      return "pending";
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const midtransServerKey = Deno.env.get("MIDTRANS_SERVER_KEY") ?? "";
    const isProduction = Deno.env.get("MIDTRANS_IS_PRODUCTION") === "true";

    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return jsonResponse({ error: "Autentikasi diperlukan." }, 401);
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey);
    const jwt = authHeader.replace("Bearer ", "");
    const {
      data: { user },
      error: authError,
    } = await adminClient.auth.getUser(jwt);

    if (authError || !user) {
      return jsonResponse({ error: "Sesi pengguna tidak valid." }, 401);
    }

    const { payment_id } = await req.json();
    if (!payment_id) {
      return jsonResponse({ error: "payment_id wajib diisi." }, 400);
    }

    const { data: payment, error: pErr } = await adminClient
      .from("payments")
      .select("*")
      .eq("id", payment_id)
      .eq("user_id", user.id)
      .single();

    if (pErr || !payment) {
      return jsonResponse({ error: "Transaksi tidak ditemukan." }, 404);
    }

    if (!midtransServerKey) {
      return jsonResponse(
        {
          code: "PAYMENT_GATEWAY_NOT_CONFIGURED",
          payment,
          error:
            "Secret MIDTRANS_SERVER_KEY belum diatur di server sehingga verifikasi ke gateway belum dapat dijalankan.",
        },
        503,
      );
    }

    const coreBaseUrl = isProduction
      ? "https://api.midtrans.com"
      : "https://api.sandbox.midtrans.com";
    const authToken = btoa(`${midtransServerKey}:`);

    const statusRes = await fetch(
      `${coreBaseUrl}/v2/${encodeURIComponent(payment.external_id)}/status`,
      {
        headers: {
          Accept: "application/json",
          Authorization: `Basic ${authToken}`,
        },
      },
    );

    const statusPayload = await statusRes.json();
    if (!statusRes.ok) {
      return jsonResponse(
        { error: "Gagal mengambil status dari payment gateway.", payment },
        502,
      );
    }

    const mappedStatus = mapMidtransStatus(
      String(statusPayload.transaction_status ?? "pending"),
      statusPayload.fraud_status ? String(statusPayload.fraud_status) : undefined,
    );
    const nowIso = new Date().toISOString();

    const { data: updatedPayment } = await adminClient
      .from("payments")
      .update({
        status: mappedStatus,
        provider_transaction_id:
          (statusPayload.transaction_id as string) ??
          payment.provider_transaction_id,
        paid_at: mappedStatus === "paid" ? nowIso : payment.paid_at,
        updated_at: nowIso,
      })
      .eq("id", payment.id)
      .select()
      .single();

    if (payment.order_id && mappedStatus !== "pending") {
      const nextOrderStatus =
        mappedStatus === "paid"
          ? "paid"
          : mappedStatus === "expired"
            ? "expired"
            : mappedStatus === "failed"
              ? "payment_failed"
              : mappedStatus === "cancelled"
                ? "cancelled"
                : mappedStatus === "refunded"
                  ? "refunded"
                  : null;

      if (nextOrderStatus) {
        await adminClient
          .from("orders")
          .update({ status: nextOrderStatus, updated_at: nowIso })
          .eq("id", payment.order_id);
      }
    }

    if (payment.subscription_id && mappedStatus === "paid") {
      await adminClient
        .from("user_subscriptions")
        .update({ status: "replaced", updated_at: nowIso })
        .eq("user_id", payment.user_id)
        .eq("status", "active")
        .neq("id", payment.subscription_id);

      await adminClient
        .from("user_subscriptions")
        .update({
          status: "active",
          payment_reference: payment.external_id,
          updated_at: nowIso,
        })
        .eq("id", payment.subscription_id);
    }

    if (mappedStatus === "paid" && payment.status !== "paid") {
      const isSubscription = Boolean(payment.subscription_id);
      const notifType = isSubscription ? "subscription" : "order";
      const refId = payment.order_id ?? payment.subscription_id ?? payment.id;
      const { data: existingNotif } = await adminClient
        .from("notifications")
        .select("id")
        .eq("user_id", payment.user_id)
        .eq("reference_id", refId)
        .eq("type", notifType)
        .limit(1);

      if (!existingNotif || existingNotif.length === 0) {
        await adminClient.from("notifications").insert({
          user_id: payment.user_id,
          type: notifType,
          title: isSubscription ? "Langganan Aktif" : "Pembayaran Berhasil",
          body: isSubscription
            ? "Pembayaran langganan Anda berhasil diverifikasi. Paket kini aktif."
            : "Pembayaran pesanan Anda berhasil diverifikasi dan siap diproses.",
          reference_id: refId,
        });
      }
    }

    return jsonResponse({ payment: updatedPayment ?? payment });
  } catch (err) {
    console.error("check-payment-status error:", err);
    return jsonResponse(
      { error: "Gagal memeriksa status pembayaran." },
      500,
    );
  }
});
