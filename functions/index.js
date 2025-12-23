// Cloud Functions v4 syntax
const { onDocumentCreated, onDocumentUpdated } = require("firebase-functions/v2/firestore");
const { onRequest } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const logger = require("firebase-functions/logger");

admin.initializeApp();
const db = admin.firestore();

// ---------------------------
//  Send notification on ride request
// ---------------------------
exports.sendRideRequestNotification = onDocumentCreated(
  "rideRequests/{requestId}",
  async (event) => {
    const data = event.data.data();
    const driverId = data.driverId;

    const driverDoc = await db.collection("users").doc(driverId).get();
    const token = driverDoc.get("fcmToken");

    if (!token) {
      logger.warn("Driver has no FCM token");
      return;
    }

    await admin.messaging().send({
      token,
      notification: {
        title: "New Ride Request",
        body: `${data.source} → ${data.destination}`,
      },
      data: {
        type: "ride_request",
        rideId: data.rideId,
      },
    });

    logger.info("Ride request notification sent to driver");
  }
);

// ---------------------------
//  Send chat message notification
// ---------------------------
exports.sendChatNotification = onDocumentCreated(
  "chats/{chatId}/messages/{msgId}",
  async (event) => {
    const data = event.data.data();
    const chatId = event.params.chatId;
    const sender = data.senderId;

    const chatDoc = await db.collection("chats").doc(chatId).get();
    const participants = chatDoc.get("participants");

    for (const uid of participants) {
      if (uid === sender) continue;

      const userDoc = await db.collection("users").doc(uid).get();
      const token = userDoc.get("fcmToken");
      if (!token) continue;

      await admin.messaging().send({
        token,
        notification: {
          title: "New Message",
          body: data.text,
        },
        data: {
          type: "chat",
          chatId: chatId,
        },
      });
    }

    logger.info("Chat message notification sent.");
  }
);
