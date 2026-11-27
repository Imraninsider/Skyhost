import { onCall, HttpsError, onRequest } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import * as admin from "firebase-admin";
import * as crypto from "crypto";
const Razorpay = require("razorpay");

admin.initializeApp();

// Define secrets (Set these using: firebase functions:secrets:set NAME)
const razorpayKeyId = defineSecret("RAZORPAY_KEY_ID");
const razorpayKeySecret = defineSecret("RAZORPAY_KEY_SECRET");
const razorpayWebhookSecret = defineSecret("RAZORPAY_WEBHOOK_SECRET");

/**
 * Creates a Razorpay Order
 */
export const createRazorpayOrder = onCall({
  region: "us-central1",
  enforceAppCheck: false, // Explicitly disable App Check enforcement
  secrets: [razorpayKeyId, razorpayKeySecret]
}, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "User must be logged in.");

  const { accountId, planId } = request.data;

  const kid = razorpayKeyId.value();
  const ksec = razorpayKeySecret.value();

  console.log(`Using Key ID: ${kid.substring(0, 8)}... (Length: ${kid.length})`);
  console.log(`Using Key Secret: ${ksec.substring(0, 4)}... (Length: ${ksec.length})`);

  const razorpay = new Razorpay({
    key_id: kid,
    key_secret: ksec,
  });

  let amount = 99900; // Rs. 999.00
  if (planId === "monthly") amount = 9900;

  try {
    const order = await razorpay.orders.create({
      amount: amount,
      currency: "INR",
      receipt: `receipt_${accountId}_${Date.now()}`,
    });

    return {
      orderId: order.id,
      amount: order.amount,
      currency: order.currency,
    };
  } catch (error: any) {
    console.error("RAZORPAY ORDER ERROR:", error);
    throw new HttpsError("internal", error.message || "Failed to create Razorpay order");
  }
});

/**
 * Verifies a Razorpay Payment and activates Premium
 */
export const verifyRazorpayPayment = onCall({
  region: "us-central1",
  enforceAppCheck: false, // Explicitly disable App Check enforcement
  secrets: [razorpayKeySecret]
}, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "User must be logged in.");

  const { razorpay_order_id, razorpay_payment_id, razorpay_signature, accountId } = request.data;

  const body = razorpay_order_id + "|" + razorpay_payment_id;
  const expectedSignature = crypto
    .createHmac("sha256", razorpayKeySecret.value())
    .update(body.toString())
    .digest("hex");

  if (expectedSignature === razorpay_signature) {
    await admin.firestore().collection("accounts").doc(accountId).update({
      isPremium: true,
      premiumExpiryDate: admin.firestore.Timestamp.fromDate(
        new Date(new Date().setFullYear(new Date().getFullYear() + 1))
      ),
      lastPaymentId: razorpay_payment_id,
      premiumPlan: "annual",
    });
    return { success: true };
  } else {
    throw new HttpsError("invalid-argument", "Payment verification failed.");
  }
});

/**
 * Razorpay Webhook
 */
export const razorpayWebhook = onRequest({
  region: "us-central1",
  secrets: [razorpayWebhookSecret]
}, async (req, res) => {
  const signature = req.headers["x-razorpay-signature"] as string;
  const secret = razorpayWebhookSecret.value();

  const expectedSignature = crypto
    .createHmac("sha256", secret)
    .update(JSON.stringify(req.body))
    .digest("hex");

  if (signature !== expectedSignature) {
    res.status(400).send("Invalid signature");
    return;
  }

  const event = req.body.event;
  if (event === "payment.captured") {
    console.log("Payment Captured via Webhook:", req.body.payload.payment.entity.id);
  }

  res.status(200).send("ok");
});
