"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.razorpayWebhook = exports.verifyRazorpayPayment = exports.createRazorpayOrder = void 0;
const https_1 = require("firebase-functions/v2/https");
const params_1 = require("firebase-functions/params");
const admin = require("firebase-admin");
const crypto = require("crypto");
const Razorpay = require("razorpay");
admin.initializeApp();
// Define secrets (Set these using: firebase functions:secrets:set NAME)
const razorpayKeyId = (0, params_1.defineSecret)("RAZORPAY_KEY_ID");
const razorpayKeySecret = (0, params_1.defineSecret)("RAZORPAY_KEY_SECRET");
const razorpayWebhookSecret = (0, params_1.defineSecret)("RAZORPAY_WEBHOOK_SECRET");
/**
 * Creates a Razorpay Order
 */
exports.createRazorpayOrder = (0, https_1.onCall)({
    region: "us-central1",
    enforceAppCheck: false, // Explicitly disable App Check enforcement
    secrets: [razorpayKeyId, razorpayKeySecret]
}, async (request) => {
    if (!request.auth)
        throw new https_1.HttpsError("unauthenticated", "User must be logged in.");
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
    if (planId === "monthly")
        amount = 9900;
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
    }
    catch (error) {
        console.error("RAZORPAY ORDER ERROR:", error);
        throw new https_1.HttpsError("internal", error.message || "Failed to create Razorpay order");
    }
});
/**
 * Verifies a Razorpay Payment and activates Premium
 */
exports.verifyRazorpayPayment = (0, https_1.onCall)({
    region: "us-central1",
    enforceAppCheck: false, // Explicitly disable App Check enforcement
    secrets: [razorpayKeySecret]
}, async (request) => {
    if (!request.auth)
        throw new https_1.HttpsError("unauthenticated", "User must be logged in.");
    const { razorpay_order_id, razorpay_payment_id, razorpay_signature, accountId } = request.data;
    const body = razorpay_order_id + "|" + razorpay_payment_id;
    const expectedSignature = crypto
        .createHmac("sha256", razorpayKeySecret.value())
        .update(body.toString())
        .digest("hex");
    if (expectedSignature === razorpay_signature) {
        await admin.firestore().collection("accounts").doc(accountId).update({
            isPremium: true,
            premiumExpiryDate: admin.firestore.Timestamp.fromDate(new Date(new Date().setFullYear(new Date().getFullYear() + 1))),
            lastPaymentId: razorpay_payment_id,
            premiumPlan: "annual",
        });
        return { success: true };
    }
    else {
        throw new https_1.HttpsError("invalid-argument", "Payment verification failed.");
    }
});
/**
 * Razorpay Webhook
 */
exports.razorpayWebhook = (0, https_1.onRequest)({
    region: "us-central1",
    secrets: [razorpayWebhookSecret]
}, async (req, res) => {
    const signature = req.headers["x-razorpay-signature"];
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
//# sourceMappingURL=index.js.map