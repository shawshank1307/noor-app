import * as admin from "firebase-admin";
import { onDocumentCreated, onDocumentUpdated } from "firebase-functions/v2/firestore";

admin.initializeApp();

interface MemberInfo {
  uid?: string;
  displayName?: string;
  fcmToken?: string;
  platform?: string;
}

interface PairDoc {
  memberUids?: string[];
  members?: Record<string, MemberInfo>;
}

interface MomentDoc {
  senderUid?: string;
  senderName?: string;
  imageUrl?: string;
  caption?: string;
  type?: string;
  likedBy?: string[];
  createdAt?: admin.firestore.Timestamp;
}

/**
 * Dispatches an instant push to the partner whenever a new message, photo, or drawing arrives.
 * - Android receives a high-priority data-only message so Flutter's background
 *   isolate updates the Glance widget even when the app is terminated.
 * - iOS receives an APNs alert with `mutable-content: 1` and `content-available: 1`
 *   so `NotificationService` caches the photo/message into `group.com.noor.app`
 *   and calls `WidgetCenter.shared.reloadTimelines`.
 */
export const onMomentCreated = onDocumentCreated(
  "pairs/{pairId}/moments/{momentId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const { pairId, momentId } = event.params;
    const moment = snap.data() as MomentDoc;
    const senderUid = moment.senderUid ?? "";
    if (!senderUid) return;

    const pairSnap = await admin.firestore().doc(`pairs/${pairId}`).get();
    const pair = pairSnap.data() as PairDoc | undefined;
    if (!pair?.memberUids || pair.memberUids.length !== 2) return;

    const partnerUid = pair.memberUids.find((uid) => uid !== senderUid);
    if (!partnerUid) return;

    const partnerMember = pair.members?.[partnerUid];
    let fcmToken = partnerMember?.fcmToken;
    let platform = partnerMember?.platform;

    if (!fcmToken) {
      const userSnap = await admin.firestore().doc(`users/${partnerUid}`).get();
      fcmToken = userSnap.data()?.fcmToken as string | undefined;
      platform = (userSnap.data()?.platform as string | undefined) ?? platform;
    }

    if (!fcmToken) return;

    const senderName = (moment.senderName ?? "Partner").trim() || "Partner";
    const caption = (moment.caption ?? "").trim();
    const imageUrl = moment.imageUrl ?? "";
    const momentType = moment.type ?? "photo";
    const createdAtMs = moment.createdAt
      ? moment.createdAt.toMillis()
      : Date.now();

    const dataPayload: Record<string, string> = {
      type: "new_moment",
      momentType,
      pairId,
      momentId,
      imageUrl,
      caption,
      senderName,
      createdAtMs: String(createdAtMs),
    };

    const titleText =
      momentType === "text" ? senderName : `${senderName} sent you a moment`;
    const bodyText = caption || "Tap to open Noor or check your widget.";

    const message: admin.messaging.Message =
      platform === "ios"
        ? {
            token: fcmToken,
            data: dataPayload,
            notification: {
              title: titleText,
              body: bodyText,
            },
            apns: {
              headers: {
                "apns-priority": "10",
              },
              payload: {
                aps: {
                  alert: {
                    title: titleText,
                    body: bodyText,
                  },
                  sound: "default",
                  "mutable-content": 1,
                  "content-available": 1,
                },
              },
            },
          }
        : {
            token: fcmToken,
            data: dataPayload,
            android: {
              priority: "high",
              ttl: 3600 * 1000,
            },
          };

    try {
      await admin.messaging().send(message);
    } catch (err: unknown) {
      const code = (err as { code?: string })?.code;
      if (
        code === "messaging/registration-token-not-registered" ||
        code === "messaging/invalid-registration-token"
      ) {
        await admin.firestore().doc(`users/${partnerUid}`).set(
          { fcmToken: admin.firestore.FieldValue.delete() },
          { merge: true }
        );
      }
    }
  }
);

/**
 * Notifies the sender gently when their partner taps heart on a moment.
 */
export const onMomentReaction = onDocumentUpdated(
  "pairs/{pairId}/moments/{momentId}",
  async (event) => {
    const before = event.data?.before.data() as MomentDoc | undefined;
    const after = event.data?.after.data() as MomentDoc | undefined;
    if (!before || !after) return;

    const senderUid = after.senderUid ?? "";
    const prevLikes = new Set(before.likedBy ?? []);
    const nextLikes = after.likedBy ?? [];
    const newlyAddedPartner = nextLikes.find(
      (uid) => uid !== senderUid && !prevLikes.has(uid)
    );
    if (!newlyAddedPartner || !senderUid) return;

    const { pairId, momentId } = event.params;
    const pairSnap = await admin.firestore().doc(`pairs/${pairId}`).get();
    const pair = pairSnap.data() as PairDoc | undefined;
    const senderInfo = pair?.members?.[senderUid];
    const partnerInfo = pair?.members?.[newlyAddedPartner];

    let fcmToken = senderInfo?.fcmToken;
    if (!fcmToken) {
      const userSnap = await admin.firestore().doc(`users/${senderUid}`).get();
      fcmToken = userSnap.data()?.fcmToken as string | undefined;
    }
    if (!fcmToken) return;

    const partnerName = partnerInfo?.displayName?.trim() || "Partner";

    try {
      await admin.messaging().send({
        token: fcmToken,
        notification: {
          title: `${partnerName} loved your moment`,
          body: after.caption || "Open Noor to view.",
        },
        data: {
          type: "moment_reaction",
          pairId,
          momentId,
        },
        android: {
          priority: "normal",
          notification: {
            channelId: "noor_moments",
          },
        },
      });
    } catch (_) {
      // Ignore stale tokens during reactions.
    }
  }
);
