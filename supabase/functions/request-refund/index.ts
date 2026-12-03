// Supabase Edge Function: request-refund
// Memproses pengajuan refund pesanan oleh pembeli melalui Midtrans Refund API
// (untuk metode yang mendukung direct refund seperti GoPay/QRIS/Kartu) atau
// mencatatnya ke tabel `refund_requests` untuk peninjauan admin (mis. Virtual Account).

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

    const body = await req.json();
    const orderId = String(body.order_id ?? "").trim();
    const reason = String(body.reason ?? "").trim();

    if (!orderId || reason.length < 5) {
      return jsonResponse(
        { error: "ID pesanan dan alasan refund minimal 5 karakter wajib diisi." },
        400,
      );
    }

    const { data: order, error: orderErr } = await adminClient
      .from("orders")
      .select("id, buyer_id, total, status")
      .eq("id", orderId)
      .single();

    if (orderErr || !order) {
      return jsonResponse({ error: "Pesanan tidak ditemukan." }, 404);
    }
    if (order.buyer_id !== user.id) {
      return jsonResponse({ error: "Akses ditolak." }, 403);
    }
    if (order.status !== "paid" && order.status !== "processing") {
      return jsonResponse(
        {
          error:
            "Refund hanya dapat diajukan untuk pesanan yang sudah dibayar dan belum dikirim.",
        },
        400,
      );
    }

    const { data: payment } = await adminClient
      .from("payments")
      .select("*")
      .eq("order_id", order.id)
      .eq("status", "paid")
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();

    const nowIso = new Date().toISOString();
    let refundedDirectly = false;
    let gatewayResponse: Record<string, unknown> = {};

    // Coba direct refund via Midtrans API jika payment dan server key tersedia
    if (payment && midtransServerKey) {
      const coreBaseUrl = isProduction
        ? "https://api.midtrans.com"
        : "https://api.sandbox.midtrans.com";
      const authToken = btoa(`${midtransServerKey}:`);
      const refundKey = `DK-REF-${order.id.slice(0, 8)}-${Date.now()}`;

      try {
        const refundRes = await fetch(
          `${coreBaseUrl}/v2/${encodeURIComponent(payment.external_id)}/refund`,
          {
            method: "POST",
            headers: {
              "Content-Type": "application/json",
              Accept: "application/json",
              Authorization: `Basic ${authToken}`,
            },
            body: JSON.stringify({
              refund_key: refundKey,
              amount: payment.amount,
              reason: reason.slice(0, 200),
            }),
          },
        );
        gatewayResponse = await refundRes.json();
        const code = String(gatewayResponse.status_code ?? "");
        if (refundRes.ok && code.startsWith("2")) {
          refundedDirectly = true;
        }
      } catch (gwErr) {
        gatewayResponse = { error: String(gwErr) };
      }
    }

    if (refundedDirectly && payment) {
      await adminClient.from("refund_requests").insert({
        order_id: order.id,
        payment_id: payment.id,
        user_id: user.id,
        amount: order.total,
        reason,
        status: "completed",
        gateway_response: gatewayResponse,
      });

      await adminClient
        .from("payments")
        .update({ status: "refunded", updated_at: nowIso })
        .eq("id", payment.id);

      await adminClient
        .from("orders")
        .update({ status: "refunded", updated_at: nowIso })
        .eq("id", order.id);

      // Kembalikan stok produk
      const { data: orderItems } = await adminClient
        .from("order_items")
        .select("product_id, quantity")
        .eq("order_id", order.id);

      for (const item of orderItems ?? []) {
        if (item.product_id && item.quantity > 0) {
          await adminClient.rpc("decrement_stock", {
            p_product_id: item.product_id,
            p_quantity: -item.quantity,
          });
        }
      }

      return jsonResponse({
        status: "refunded",
        message: "Pengembalian dana berhasil diproses dan stok produk dikembalikan.",
      });
    }

    // Jika metode pembayaran (seperti VA) tidak mendukung direct refund otomatis,
    // catat pengajuan refund untuk peninjauan admin.
    await adminClient.from("refund_requests").insert({
      order_id: order.id,
      payment_id: payment?.id ?? null,
      user_id: user.id,
      amount: order.total,
      reason,
      status: "pending_review",
      gateway_response: gatewayResponse,
    });

    await adminClient
      .from("orders")
      .update({ status: "refund_requested", updated_at: nowIso })
      .eq("id", order.id);

    return jsonResponse({
      status: "refund_requested",
      message:
        "Pengajuan pengembalian dana berhasil dicatat dan sedang ditinjau oleh admin.",
    });
  } catch (err) {
    console.error("request-refund error:", err);
    return jsonResponse(
      { error: "Terjadi kesalahan saat memproses pengajuan refund." },
      500,
    );
  }
});
