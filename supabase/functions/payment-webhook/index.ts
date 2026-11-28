// Supabase Edge Function: payment-webhook
// Menerima dan memverifikasi callback/webhook dari Midtrans Sandbox.
// Keamanan:
//   1. Verifikasi SHA-512 signature_key dengan MIDTRANS_SERVER_KEY (constant-time compare).
//   2. Idempotency melalui tabel `payment_webhook_events` agar event berulang tidak memproses ganda.
//   3. Pembaruan status order/subscription + pengembalian stok otomatis bila gagal/kedaluwarsa.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let result = 0;
  for (let i = 0; i < a.length; i++) {
    result |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return result === 0;
}

async function sha512Hex(input: string): Promise<string> {
  const encoded = new TextEncoder().encode(input);
  const hashBuffer = await crypto.subtle.digest("SHA-512", encoded);
  return Array.from(new Uint8Array(hashBuffer))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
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
  if (req.method !== "POST") {
    return new Response("Method Not Allowed", { status: 405 });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    // Midtrans versi baru memisahkan Signature Secret Key dari Server Key.
    // Gunakan MIDTRANS_SIGNATURE_SECRET_KEY jika tersedia, atau fallback ke MIDTRANS_SERVER_KEY.
    const midtransSignatureKey =
      Deno.env.get("MIDTRANS_SIGNATURE_SECRET_KEY") ||
      Deno.env.get("MIDTRANS_SERVER_KEY") ||
      "";

    if (!midtransSignatureKey) {
      return new Response(
        JSON.stringify({
          error:
            "MIDTRANS_SIGNATURE_SECRET_KEY atau MIDTRANS_SERVER_KEY belum dikonfigurasi.",
        }),
        { status: 503, headers: { "Content-Type": "application/json" } },
      );
    }

    const payload = await req.json();
    const externalId = String(payload.order_id ?? "");
    const statusCode = String(payload.status_code ?? "");
    const grossAmount = String(payload.gross_amount ?? "");
    const signatureKey = String(payload.signature_key ?? "");
    const transactionId = String(payload.transaction_id ?? "");
    const transactionStatus = String(payload.transaction_status ?? "");
    const fraudStatus = payload.fraud_status
      ? String(payload.fraud_status)
      : undefined;

    if (!externalId || !statusCode || !grossAmount || !signatureKey) {
      return new Response(JSON.stringify({ error: "Payload tidak lengkap." }), {
        status: 400,
        headers: { "Content-Type": "application/json" },
      });
    }

    // 1. Verifikasi signature SHA-512
    const expectedSignature = await sha512Hex(
      `${externalId}${statusCode}${grossAmount}${midtransSignatureKey}`,
    );
    const isSignatureValid = timingSafeEqual(
      signatureKey.toLowerCase(),
      expectedSignature.toLowerCase(),
    );

    const adminClient = createClient(supabaseUrl, serviceRoleKey);
    const eventKey = `midtrans:${externalId}:${transactionId}:${transactionStatus}`;

    if (!isSignatureValid) {
      await adminClient.from("payment_webhook_events").upsert(
        {
          provider: "midtrans",
          event_key: `invalid:${eventKey}:${Date.now()}`,
          external_id: externalId,
          event_status: transactionStatus,
          signature_verified: false,
          payload,
        },
        { onConflict: "event_key" },
      );
      return new Response(JSON.stringify({ error: "Signature tidak valid." }), {
        status: 401,
        headers: { "Content-Type": "application/json" },
      });
    }

    // 2. Idempotency check — jangan proses ulang event yang identik
    const { data: existingEvent } = await adminClient
      .from("payment_webhook_events")
      .select("id")
      .eq("event_key", eventKey)
      .maybeSingle();

    if (existingEvent) {
      return new Response(
        JSON.stringify({ ok: true, idempotent_skip: true }),
        { status: 200, headers: { "Content-Type": "application/json" } },
      );
    }

    // Catat event valid sebelum mutasi
    await adminClient.from("payment_webhook_events").insert({
      provider: "midtrans",
      event_key: eventKey,
      external_id: externalId,
      event_status: transactionStatus,
      signature_verified: true,
      payload,
    });

    // 3. Temukan record payment
    const { data: payment, error: paymentErr } = await adminClient
      .from("payments")
      .select("*")
      .eq("external_id", externalId)
      .maybeSingle();

    if (paymentErr || !payment) {
      return new Response(
        JSON.stringify({ error: "Transaksi pembayaran tidak ditemukan." }),
        { status: 404, headers: { "Content-Type": "application/json" } },
      );
    }

    const mappedStatus = mapMidtransStatus(transactionStatus, fraudStatus);
    const nowIso = new Date().toISOString();

    // Hindari menurunkan status yang sudah paid kecuali refund
    if (payment.status === "paid" && mappedStatus !== "refunded") {
      return new Response(
        JSON.stringify({ ok: true, status: "paid", unchanged: true }),
        { status: 200, headers: { "Content-Type": "application/json" } },
      );
    }

    await adminClient
      .from("payments")
      .update({
        status: mappedStatus,
        provider_transaction_id: transactionId || payment.provider_transaction_id,
        paid_at: mappedStatus === "paid" ? nowIso : payment.paid_at,
        updated_at: nowIso,
      })
      .eq("id", payment.id);

    // 4. Sinkronkan ke Order atau Subscription
    if (payment.order_id) {
      let nextOrderStatus: string | null = null;
      if (mappedStatus === "paid") nextOrderStatus = "paid";
      else if (mappedStatus === "expired") nextOrderStatus = "expired";
      else if (mappedStatus === "failed") nextOrderStatus = "payment_failed";
      else if (mappedStatus === "cancelled") nextOrderStatus = "cancelled";
      else if (mappedStatus === "refunded") nextOrderStatus = "refunded";

      if (nextOrderStatus) {
        const { data: currentOrder } = await adminClient
          .from("orders")
          .select("id, status")
          .eq("id", payment.order_id)
          .single();

        await adminClient
          .from("orders")
          .update({ status: nextOrderStatus, updated_at: nowIso })
          .eq("id", payment.order_id);

        // Kembalikan stok bila pesanan gagal/kedaluwarsa/dibatalkan dari pending_payment
        if (
          currentOrder?.status === "pending_payment" &&
          (nextOrderStatus === "expired" ||
            nextOrderStatus === "payment_failed" ||
            nextOrderStatus === "cancelled")
        ) {
          const { data: orderItems } = await adminClient
            .from("order_items")
            .select("product_id, quantity")
            .eq("order_id", payment.order_id);

          for (const item of orderItems ?? []) {
            if (item.product_id && item.quantity > 0) {
              await adminClient.rpc("decrement_stock", {
                p_product_id: item.product_id,
                p_quantity: -item.quantity,
              });
            }
          }
        }

        // Kirim notifikasi in-app ke pembeli
        const notifTitle =
          mappedStatus === "paid"
            ? "Pembayaran Berhasil"
            : mappedStatus === "expired"
              ? "Pembayaran Kedaluwarsa"
              : "Pembaruan Status Pembayaran";
        const notifBody =
          mappedStatus === "paid"
            ? `Pembayaran pesanan #${payment.order_id.slice(0, 8)} telah terverifikasi. Penjual akan segera memproses pesanan Anda.`
            : `Status pembayaran pesanan #${payment.order_id.slice(0, 8)} berubah menjadi ${mappedStatus}.`;

        await adminClient.from("notifications").insert({
          user_id: payment.user_id,
          type: "payment",
          title: notifTitle,
          body: notifBody,
          reference_id: payment.order_id,
        });
      }
    }

    if (payment.subscription_id) {
      if (mappedStatus === "paid") {
        // Nonaktifkan langganan aktif lama lalu aktifkan langganan baru yang terbayar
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
            payment_reference: externalId,
            updated_at: nowIso,
          })
          .eq("id", payment.subscription_id);

        await adminClient.from("notifications").insert({
          user_id: payment.user_id,
          type: "subscription",
          title: "DaunKu Premium Aktif",
          body: "Pembayaran langganan Premium Anda telah terverifikasi. Kuota diagnosis Anda telah diperbarui.",
          reference_id: payment.subscription_id,
        });
      } else if (
        mappedStatus === "failed" ||
        mappedStatus === "expired" ||
        mappedStatus === "cancelled"
      ) {
        await adminClient
          .from("user_subscriptions")
          .update({ status: mappedStatus, updated_at: nowIso })
          .eq("id", payment.subscription_id);
      }
    }

    return new Response(JSON.stringify({ ok: true, status: mappedStatus }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
  } catch (err) {
    console.error("payment-webhook error:", err);
    return new Response(
      JSON.stringify({ error: "Gagal memproses webhook pembayaran." }),
      { status: 500, headers: { "Content-Type": "application/json" } },
    );
  }
});
