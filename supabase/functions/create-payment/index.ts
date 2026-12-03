// Supabase Edge Function: create-payment
// Membuat transaksi pembayaran pada Midtrans Sandbox secara aman di sisi server.
// Environment variables wajib (set via `supabase secrets set`):
//   - SUPABASE_URL (otomatis tersedia di Supabase)
//   - SUPABASE_SERVICE_ROLE_KEY (otomatis tersedia di Supabase)
//   - MIDTRANS_SERVER_KEY (Server Key Sandbox Midtrans, contoh: SB-Mid-server-xxxx)
//   - MIDTRANS_IS_PRODUCTION ('false' untuk sandbox)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface CreatePaymentRequest {
  target_type: "order" | "subscription";
  target_id: string; // order_id atau subscription_plan_id
  payment_method?:
    | "bca_va"
    | "bni_va"
    | "bri_va"
    | "permata_va"
    | "qris"
    | "gopay"
    | "snap";
}

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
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

    if (!midtransServerKey) {
      return jsonResponse(
        {
          code: "PAYMENT_GATEWAY_NOT_CONFIGURED",
          error:
            "Payment gateway sandbox belum dikonfigurasi di server. Pemilik proyek perlu mengatur secret MIDTRANS_SERVER_KEY pada Supabase Edge Functions.",
        },
        503,
      );
    }

    const body: CreatePaymentRequest = await req.json();
    const targetType = body.target_type;
    const targetId = body.target_id;
    const paymentMethod = body.payment_method ?? "bca_va";

    if (!targetType || !targetId) {
      return jsonResponse(
        { error: "Parameter target_type dan target_id wajib diisi." },
        400,
      );
    }

    let amount = 0;
    let orderId: string | null = null;
    let subscriptionId: string | null = null;
    let externalId = "";
    let itemName = "Transaksi DaunKu";

    if (targetType === "order") {
      // Validasi order dari DB — jangan pernah percaya nominal dari client
      const { data: order, error: orderErr } = await adminClient
        .from("orders")
        .select("id, buyer_id, total, status")
        .eq("id", targetId)
        .single();

      if (orderErr || !order) {
        return jsonResponse({ error: "Pesanan tidak ditemukan." }, 404);
      }
      if (order.buyer_id !== user.id) {
        return jsonResponse({ error: "Akses ditolak." }, 403);
      }
      if (order.status !== "pending_payment") {
        return jsonResponse(
          { error: `Pesanan tidak dapat dibayar (status: ${order.status}).` },
          400,
        );
      }

      // Cek apakah sudah ada payment pending yang belum kedaluwarsa (cegah duplikasi)
      const { data: existingPayment } = await adminClient
        .from("payments")
        .select("*")
        .eq("order_id", order.id)
        .eq("status", "pending")
        .gt("expires_at", new Date().toISOString())
        .order("created_at", { ascending: false })
        .limit(1)
        .maybeSingle();

      if (existingPayment) {
        return jsonResponse({ payment: existingPayment, reused: true });
      }

      amount = order.total;
      orderId = order.id;
      externalId = `DK-ORD-${order.id.slice(0, 8)}-${Date.now()}`;
      itemName = `Pesanan DaunKu #${order.id.slice(0, 8)}`;
    } else if (targetType === "subscription") {
      const { data: plan, error: planErr } = await adminClient
        .from("subscription_plans")
        .select("id, name, price, duration_days, is_active")
        .eq("id", targetId)
        .eq("is_active", true)
        .single();

      if (planErr || !plan) {
        return jsonResponse({ error: "Paket langganan tidak ditemukan." }, 404);
      }

      const now = new Date();
      const expiresAt = new Date(
        now.getTime() + plan.duration_days * 24 * 60 * 60 * 1000,
      );

      // Buat subscription berstatus pending_payment — hanya aktif lewat webhook terverifikasi!
      const { data: pendingSub, error: subErr } = await adminClient
        .from("user_subscriptions")
        .insert({
          user_id: user.id,
          plan_id: plan.id,
          status: "pending_payment",
          starts_at: now.toISOString(),
          expires_at: expiresAt.toISOString(),
        })
        .select()
        .single();

      if (subErr || !pendingSub) {
        return jsonResponse(
          { error: "Gagal membuat catatan langganan." },
          500,
        );
      }

      amount = plan.price;
      subscriptionId = pendingSub.id;
      externalId = `DK-SUB-${pendingSub.id.slice(0, 8)}-${Date.now()}`;
      itemName = `DaunKu Premium (${plan.name})`;
    } else {
      return jsonResponse({ error: "target_type tidak dikenali." }, 400);
    }

    const coreBaseUrl = isProduction
      ? "https://api.midtrans.com"
      : "https://api.sandbox.midtrans.com";
    const snapBaseUrl = isProduction
      ? "https://app.midtrans.com"
      : "https://app.sandbox.midtrans.com";
    const authToken = btoa(`${midtransServerKey}:`);

    let vaNumber: string | null = null;
    let qrString: string | null = null;
    let paymentUrl: string | null = null;
    let providerTransactionId: string | null = null;
    let rawGatewayResponse: Record<string, unknown> = {};
    const expiresAt = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();

    if (paymentMethod === "snap") {
      const snapRes = await fetch(`${snapBaseUrl}/snap/v1/transactions`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Accept: "application/json",
          Authorization: `Basic ${authToken}`,
        },
        body: JSON.stringify({
          transaction_details: {
            order_id: externalId,
            gross_amount: amount,
          },
          customer_details: {
            email: user.email,
          },
          item_details: [
            {
              id: targetId,
              price: amount,
              quantity: 1,
              name: itemName.slice(0, 50),
            },
          ],
        }),
      });

      rawGatewayResponse = await snapRes.json();
      if (!snapRes.ok) {
        return jsonResponse(
          {
            error: "Gagal membuat transaksi Snap di payment gateway.",
            gateway_status: snapRes.status,
          },
          502,
        );
      }

      paymentUrl = (rawGatewayResponse.redirect_url as string) ?? null;
      providerTransactionId = (rawGatewayResponse.token as string) ?? null;
    } else {
      const bankTransferMap: Record<string, string> = {
        bca_va: "bca",
        bni_va: "bni",
        bri_va: "bri",
        permata_va: "permata",
      };

      const chargePayload: Record<string, unknown> =
        paymentMethod === "qris"
          ? {
              payment_type: "qris",
              transaction_details: {
                order_id: externalId,
                gross_amount: amount,
              },
              customer_details: { email: user.email },
            }
          : paymentMethod === "gopay"
            ? {
                payment_type: "gopay",
                transaction_details: {
                  order_id: externalId,
                  gross_amount: amount,
                },
                customer_details: { email: user.email },
              }
            : {
                payment_type: "bank_transfer",
                transaction_details: {
                  order_id: externalId,
                  gross_amount: amount,
                },
                bank_transfer: {
                  bank: bankTransferMap[paymentMethod] ?? "bca",
                },
                customer_details: { email: user.email },
              };

      const chargeRes = await fetch(`${coreBaseUrl}/v2/charge`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Accept: "application/json",
          Authorization: `Basic ${authToken}`,
        },
        body: JSON.stringify(chargePayload),
      });

      rawGatewayResponse = await chargeRes.json();
      const statusCode = String(rawGatewayResponse.status_code ?? "");
      if (!chargeRes.ok || !statusCode.startsWith("2")) {
        return jsonResponse(
          {
            error: "Gagal membuat tagihan di payment gateway sandbox.",
            gateway_status: statusCode || chargeRes.status,
          },
          502,
        );
      }

      providerTransactionId =
        (rawGatewayResponse.transaction_id as string) ?? null;

      const vaNumbers = rawGatewayResponse.va_numbers as
        | Array<{ va_number?: string }>
        | undefined;
      if (vaNumbers && vaNumbers.length > 0) {
        vaNumber = vaNumbers[0].va_number ?? null;
      }
      if (!vaNumber && typeof rawGatewayResponse.permata_va_number === "string") {
        vaNumber = rawGatewayResponse.permata_va_number;
      }

      const actions = rawGatewayResponse.actions as
        | Array<{ name?: string; url?: string }>
        | undefined;
      if (actions) {
        const qrAction =
          actions.find((a) => a.name === "generate-qr-code") ??
          actions.find((a) => a.name === "deeplink-redirect");
        if (qrAction?.url) {
          paymentUrl = qrAction.url;
        }
      }
      qrString = (rawGatewayResponse.qr_string as string) ?? null;
    }

    const providerName = isProduction
      ? "midtrans_production"
      : "midtrans_sandbox";

    const { data: savedPayment, error: insertErr } = await adminClient
      .from("payments")
      .insert({
        user_id: user.id,
        order_id: orderId,
        subscription_id: subscriptionId,
        provider: providerName,
        payment_method: paymentMethod,
        external_id: externalId,
        provider_transaction_id: providerTransactionId,
        amount,
        currency: "IDR",
        status: "pending",
        payment_url: paymentUrl,
        va_number: vaNumber,
        qr_string: qrString,
        expires_at: expiresAt,
        raw_metadata: {
          gateway_status_code: rawGatewayResponse.status_code ?? null,
          transaction_status: rawGatewayResponse.transaction_status ?? "pending",
        },
      })
      .select()
      .single();

    if (insertErr || !savedPayment) {
      return jsonResponse(
        { error: "Gagal menyimpan data pembayaran ke database." },
        500,
      );
    }

    // Sinkronkan payment_reference ke orders jika target adalah order
    if (orderId) {
      await adminClient
        .from("orders")
        .update({
          payment_provider: providerName,
          payment_reference: vaNumber ?? externalId,
          updated_at: new Date().toISOString(),
        })
        .eq("id", orderId);
    }

    return jsonResponse({ payment: savedPayment, reused: false }, 201);
  } catch (err) {
    console.error("create-payment error:", err);
    return jsonResponse(
      { error: "Terjadi kesalahan internal saat membuat pembayaran." },
      500,
    );
  }
});
