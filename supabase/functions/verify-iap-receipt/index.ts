const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

interface VerifyRequestBody {
  platform?: string;
  product_id?: string;
  receipt_data?: string;
  store_transaction_id?: string;
  idempotency_key?: string;
}

interface VerificationOutcome {
  verified: boolean;
  environment: "production" | "sandbox" | "sandbox_mock";
  payload: Record<string, unknown>;
  reason?: string;
}

interface GoogleServiceAccount {
  client_email: string;
  private_key: string;
}

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": "application/json; charset=utf-8",
    },
  });
}

function base64UrlEncodeBytes(bytes: Uint8Array): string {
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
}

function base64UrlEncodeString(input: string): string {
  return base64UrlEncodeBytes(new TextEncoder().encode(input));
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const clean = pem
    .replaceAll(/-----[A-Z0-9 ]+-----/g, "")
    .replaceAll(/\s+/g, "");
  const binary = atob(clean);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes.buffer;
}

async function fetchGooglePlayAccessToken(
  serviceAccount: GoogleServiceAccount,
): Promise<string> {
  const nowSec = Math.floor(Date.now() / 1000);
  const header = base64UrlEncodeString(
    JSON.stringify({ alg: "RS256", typ: "JWT" }),
  );
  const claims = base64UrlEncodeString(
    JSON.stringify({
      iss: serviceAccount.client_email,
      scope: "https://www.googleapis.com/auth/androidpublisher",
      aud: "https://oauth2.googleapis.com/token",
      iat: nowSec,
      exp: nowSec + 3600,
    }),
  );
  const unsignedJwt = `${header}.${claims}`;

  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(serviceAccount.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );

  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    cryptoKey,
    new TextEncoder().encode(unsignedJwt),
  );
  const signedJwt = `${unsignedJwt}.${base64UrlEncodeBytes(new Uint8Array(signature))}`;

  const tokenRes = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: signedJwt,
    }),
  });

  if (!tokenRes.ok) {
    const errText = await tokenRes.text();
    throw new Error(`Google OAuth token exchange failed: ${errText}`);
  }

  const tokenJson = (await tokenRes.json()) as { access_token?: string };
  if (!tokenJson.access_token) {
    throw new Error("Google OAuth token missing from response");
  }
  return tokenJson.access_token;
}

async function verifyAndroidReceipt(
  packageName: string,
  productId: string,
  purchaseToken: string,
): Promise<VerificationOutcome> {
  const rawCreds = Deno.env.get("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON") ?? "";
  if (rawCreds.trim().length === 0) {
    return {
      verified: false,
      environment: "production",
      payload: {},
      reason: "GOOGLE_PLAY_SERVICE_ACCOUNT_JSON secret is not configured",
    };
  }

  const serviceAccount = JSON.parse(rawCreds) as GoogleServiceAccount;
  const accessToken = await fetchGooglePlayAccessToken(serviceAccount);

  const url =
    `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${
      encodeURIComponent(packageName)
    }/purchases/products/${encodeURIComponent(productId)}/tokens/${
      encodeURIComponent(purchaseToken)
    }`;

  const res = await fetch(url, {
    headers: { Authorization: `Bearer ${accessToken}` },
  });

  const data = (await res.json()) as Record<string, unknown>;
  if (!res.ok) {
    return {
      verified: false,
      environment: "production",
      payload: data,
      reason: `Google Play verification rejected with HTTP ${res.status}`,
    };
  }

  // purchaseState: 0 = Purchased, 1 = Canceled, 2 = Pending
  const purchaseState = Number(data["purchaseState"] ?? -1);
  if (purchaseState !== 0) {
    return {
      verified: false,
      environment: "production",
      payload: data,
      reason: `Invalid Google Play purchaseState=${purchaseState}`,
    };
  }

  const purchaseType = Number(data["purchaseType"] ?? -1);
  return {
    verified: true,
    environment: purchaseType === 0 ? "sandbox" : "production",
    payload: {
      orderId: data["orderId"] ?? null,
      purchaseState,
      consumptionState: data["consumptionState"] ?? null,
      acknowledgementState: data["acknowledgementState"] ?? null,
    },
  };
}

async function callAppleVerifyEndpoint(
  endpoint: string,
  receiptData: string,
  sharedSecret: string,
): Promise<Record<string, unknown>> {
  const res = await fetch(endpoint, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      "receipt-data": receiptData,
      password: sharedSecret,
      "exclude-old-transactions": true,
    }),
  });
  return (await res.json()) as Record<string, unknown>;
}

async function verifyAppleReceipt(
  productId: string,
  storeTxId: string,
  receiptData: string,
): Promise<VerificationOutcome> {
  const sharedSecret = Deno.env.get("APPLE_SHARED_SECRET") ?? "";
  if (sharedSecret.trim().length === 0) {
    return {
      verified: false,
      environment: "production",
      payload: {},
      reason: "APPLE_SHARED_SECRET is not configured",
    };
  }

  let env: "production" | "sandbox" = "production";
  let appleRes = await callAppleVerifyEndpoint(
    "https://buy.itunes.apple.com/verifyReceipt",
    receiptData,
    sharedSecret,
  );

  // Status 21007 means a sandbox receipt was submitted to production URL.
  if (Number(appleRes["status"] ?? -1) === 21007) {
    env = "sandbox";
    appleRes = await callAppleVerifyEndpoint(
      "https://sandbox.itunes.apple.com/verifyReceipt",
      receiptData,
      sharedSecret,
    );
  }

  const status = Number(appleRes["status"] ?? -1);
  if (status !== 0) {
    return {
      verified: false,
      environment: env,
      payload: { status },
      reason: `Apple verifyReceipt failed with status ${status}`,
    };
  }

  const receiptObj = (appleRes["receipt"] ?? {}) as Record<string, unknown>;
  const inAppList = Array.isArray(receiptObj["in_app"])
    ? (receiptObj["in_app"] as Array<Record<string, unknown>>)
    : [];
  const latestList = Array.isArray(appleRes["latest_receipt_info"])
    ? (appleRes["latest_receipt_info"] as Array<Record<string, unknown>>)
    : [];

  const matched = [...inAppList, ...latestList].find((entry) => {
    const entryProd = String(entry["product_id"] ?? "");
    const entryTx = String(entry["transaction_id"] ?? "");
    return entryProd === productId &&
      (entryTx === storeTxId || storeTxId.length === 0 || inAppList.length > 0);
  });

  if (!matched) {
    return {
      verified: false,
      environment: env,
      payload: { status, matched: false },
      reason: "Apple receipt does not contain matching product_id",
    };
  }

  return {
    verified: true,
    environment: env,
    payload: {
      status,
      bundle_id: receiptObj["bundle_id"] ?? null,
      product_id: matched["product_id"] ?? productId,
      transaction_id: matched["transaction_id"] ?? storeTxId,
    },
  };
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (supabaseUrl.trim().length === 0 || serviceRoleKey.trim().length === 0) {
    return jsonResponse(
      { error: "Supabase runtime environment secrets are missing" },
      500,
    );
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader.startsWith("Bearer ")) {
    return jsonResponse({ error: "Missing bearer token" }, 401);
  }

  try {
    const authRes = await fetch(`${supabaseUrl}/auth/v1/user`, {
      method: "GET",
      headers: {
        apikey: serviceRoleKey,
        Authorization: authHeader,
      },
    });
    if (!authRes.ok) {
      return jsonResponse({ error: "Invalid or expired user session" }, 401);
    }

    const authUser = (await authRes.json()) as { id?: string };
    const userId = (authUser.id ?? "").trim();
    if (userId.length === 0) {
      return jsonResponse({ error: "Authenticated user id missing" }, 401);
    }

    const body = (await req.json()) as VerifyRequestBody;
    const platform = String(body.platform ?? "").trim().toLowerCase();
    const productId = String(body.product_id ?? "").trim();
    const receiptData = String(body.receipt_data ?? "").trim();
    const storeTxId = String(body.store_transaction_id ?? "").trim();
    const idempotencyKey = String(body.idempotency_key ?? "").trim();

    if (platform !== "android" && platform !== "ios") {
      return jsonResponse({ error: "platform must be android or ios" }, 400);
    }
    if (!productId || !receiptData || !storeTxId || !idempotencyKey) {
      return jsonResponse(
        {
          error:
            "product_id, receipt_data, store_transaction_id, and idempotency_key are required",
        },
        400,
      );
    }

    const allowSandboxMock = Deno.env.get("IAP_ALLOW_SANDBOX_MOCK") === "true";
    let outcome: VerificationOutcome;

    if (allowSandboxMock && receiptData.startsWith("kom_sandbox_test_")) {
      outcome = {
        verified: true,
        environment: "sandbox_mock",
        payload: {
          mode: "sandbox_mock",
          product_id: productId,
          store_transaction_id: storeTxId,
        },
      };
    } else if (platform === "android") {
      const packageName =
        Deno.env.get("ANDROID_PACKAGE_NAME") ?? "com.kom.kom";
      outcome = await verifyAndroidReceipt(packageName, productId, receiptData);
    } else {
      outcome = await verifyAppleReceipt(productId, storeTxId, receiptData);
    }

    if (!outcome.verified) {
      return jsonResponse(
        {
          verified: false,
          error: outcome.reason ?? "Receipt verification failed",
          details: outcome.payload,
        },
        402,
      );
    }

    const rpcRes = await fetch(
      `${supabaseUrl}/rest/v1/rpc/credit_verified_iap_purchase`,
      {
        method: "POST",
        headers: {
          apikey: serviceRoleKey,
          Authorization: `Bearer ${serviceRoleKey}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          p_user_id: userId,
          p_product_id: productId,
          p_platform: platform,
          p_store_transaction_id: storeTxId,
          p_idempotency_key: idempotencyKey,
          p_environment: outcome.environment,
          p_verification_payload: outcome.payload,
        }),
      },
    );

    const rpcPayload = await rpcRes.json();
    if (!rpcRes.ok) {
      return jsonResponse(
        {
          verified: false,
          error: rpcPayload?.message ?? "Failed to credit verified bullion",
        },
        400,
      );
    }

    return jsonResponse(rpcPayload, 200);
  } catch (err) {
    const message = err instanceof Error ? err.message : "Unexpected error";
    return jsonResponse({ error: message }, 500);
  }
});
