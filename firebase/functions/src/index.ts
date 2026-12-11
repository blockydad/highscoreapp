/**
 * Game Rooms Cloud Functions.
 *
 * Every change to rooms, members, invite codes and player names goes
 * through these callables, so the security rules can keep those
 * collections read-only for clients. The one trigger sends "beat your
 * score" pushes.
 *
 * Data model (see docs in the design doc):
 *   users/{uid}                      { name, pushTokens[], lastPush{roomId: ts} }
 *   rooms/{roomId}                   { name, color, ownerId, code, memberIds[], createdAt }
 *   rooms/{roomId}/members/{uid}     { name, role, joinedAt }
 *   rooms/{roomId}/scores/{id}       written by clients, checked by rules
 *   invites/{code}                   { roomId }
 */
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import {
  FieldValue,
  Firestore,
  Timestamp,
  getFirestore,
} from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { defineBoolean } from "firebase-functions/params";
import { CallableRequest, HttpsError, onCall } from "firebase-functions/v2/https";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { setGlobalOptions } from "firebase-functions/v2";

initializeApp();
const db: Firestore = getFirestore();

setGlobalOptions({ region: "us-central1", maxInstances: 10 });

export const LIMITS = {
  maxMembers: 25,
  maxRoomsPerPlayer: 10,
  maxRoomName: 30,
  maxPlayerName: 10,
  codeLength: 6,
  pushGapMs: 10 * 60 * 1000,
};

const CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
const COLORS = [0xff7fe3ff, 0xffffb86b, 0xffb6f09c, 0xffff8fb1, 0xffc9a7ff, 0xfff5f0dc];

/**
 * Premium check. The app's subscriptions run through RevenueCat (or the
 * beta test store), which the server can't see yet. Until the app logs in
 * to RevenueCat with the Firebase uid and this calls RevenueCat's REST API,
 * the check is off and Premium is enforced in the app. Set
 * REQUIRE_PREMIUM=true once that is wired up.
 */
const REQUIRE_PREMIUM = defineBoolean("REQUIRE_PREMIUM", { default: false });

async function assertPremium(uid: string): Promise<void> {
  if (!REQUIRE_PREMIUM.value()) return;
  // TODO(game-rooms): verify the "premium" entitlement for uid via RevenueCat.
  throw new HttpsError("permission-denied", `Premium check not set up for ${uid}.`);
}

function uidOf(req: CallableRequest): string {
  const uid = req.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
  return uid;
}

function str(v: unknown, field: string, max: number): string {
  if (typeof v !== "string") throw new HttpsError("invalid-argument", `${field} is missing.`);
  const s = v.trim();
  if (!s || s.length > max) {
    throw new HttpsError("invalid-argument", `${field} must be 1 to ${max} characters.`);
  }
  return s;
}

function newCode(): string {
  let c = "";
  for (let i = 0; i < LIMITS.codeLength; i++) {
    c += CODE_ALPHABET[Math.floor(Math.random() * CODE_ALPHABET.length)];
  }
  return c;
}

async function playerName(uid: string): Promise<string> {
  const name = (await db.doc(`users/${uid}`).get()).get("name");
  if (typeof name !== "string" || !name) {
    throw new HttpsError("failed-precondition", "Pick your room name first.");
  }
  return name;
}

async function roomCount(uid: string): Promise<number> {
  const q = await db.collection("rooms").where("memberIds", "array-contains", uid).count().get();
  return q.data().count;
}

/** Reserves an unused invite code for roomId inside a transaction. */
async function reserveCode(roomId: string): Promise<string> {
  for (let attempt = 0; attempt < 8; attempt++) {
    const code = newCode();
    try {
      await db.doc(`invites/${code}`).create({ roomId, createdAt: FieldValue.serverTimestamp() });
      return code;
    } catch {
      // Taken; try another.
    }
  }
  throw new HttpsError("resource-exhausted", "Could not make an invite code. Try again.");
}

export const setPlayerName = onCall(async (req) => {
  const uid = uidOf(req);
  const name = str(req.data?.name, "Name", LIMITS.maxPlayerName).toUpperCase();
  if (!/^[A-Z0-9 ]+$/.test(name)) {
    throw new HttpsError("invalid-argument", "Use letters, numbers and spaces only.");
  }
  await db.doc(`users/${uid}`).set({ name }, { merge: true });
  const rooms = await db.collection("rooms").where("memberIds", "array-contains", uid).get();
  const batch = db.batch();
  for (const r of rooms.docs) batch.update(r.ref.collection("members").doc(uid), { name });
  await batch.commit();
  return { name };
});

/** Name plate font and effect ids the app knows how to draw. */
const PLATE_FONTS = ["righteous", "pressstart", "bungee", "monoton", "audiowide",
  "orbitron", "shrikhand", "pacifico", "blackops", "silkscreen", "russo"];
const PLATE_EFFECTS = ["plain", "outline", "gradient", "glow", "chrome"];

function plateOf(data: Record<string, unknown> | undefined) {
  const plateFont = data?.plateFont ?? "righteous";
  const plateEffect = data?.plateEffect ?? "plain";
  if (typeof plateFont !== "string" || !PLATE_FONTS.includes(plateFont)) {
    throw new HttpsError("invalid-argument", "Unknown font.");
  }
  if (typeof plateEffect !== "string" || !PLATE_EFFECTS.includes(plateEffect)) {
    throw new HttpsError("invalid-argument", "Unknown effect.");
  }
  return { plateFont, plateEffect };
}

export const createRoom = onCall(async (req) => {
  const uid = uidOf(req);
  await assertPremium(uid);
  const name = str(req.data?.name, "Room name", LIMITS.maxRoomName);
  const color = Number(req.data?.color);
  if (!COLORS.includes(color)) throw new HttpsError("invalid-argument", "Unknown color.");
  const plate = plateOf(req.data);
  const owner = await playerName(uid);
  if ((await roomCount(uid)) >= LIMITS.maxRoomsPerPlayer) {
    throw new HttpsError(
      "resource-exhausted",
      `You're in ${LIMITS.maxRoomsPerPlayer} rooms, the most allowed.`,
    );
  }
  const room = db.collection("rooms").doc();
  const code = await reserveCode(room.id);
  const batch = db.batch();
  batch.set(room, {
    name,
    color,
    ...plate,
    ownerId: uid,
    code,
    memberIds: [uid],
    createdAt: FieldValue.serverTimestamp(),
  });
  batch.set(room.collection("members").doc(uid), {
    name: owner,
    role: "owner",
    joinedAt: FieldValue.serverTimestamp(),
  });
  await batch.commit();
  return { roomId: room.id, code };
});

export const joinRoom = onCall(async (req) => {
  const uid = uidOf(req);
  await assertPremium(uid);
  const code = str(req.data?.code, "Code", LIMITS.codeLength).toUpperCase();
  const invite = await db.doc(`invites/${code}`).get();
  const roomId = invite.get("roomId");
  if (typeof roomId !== "string") {
    throw new HttpsError("not-found", "That code didn't match a room.");
  }
  const name = await playerName(uid);
  if ((await roomCount(uid)) >= LIMITS.maxRoomsPerPlayer) {
    throw new HttpsError(
      "resource-exhausted",
      `You're in ${LIMITS.maxRoomsPerPlayer} rooms, the most allowed.`,
    );
  }
  const roomRef = db.doc(`rooms/${roomId}`);
  await db.runTransaction(async (tx) => {
    const room = await tx.get(roomRef);
    if (!room.exists || room.get("code") !== code) {
      throw new HttpsError("not-found", "That code didn't match a room.");
    }
    const ids: string[] = room.get("memberIds");
    if (ids.includes(uid)) return;
    if (ids.length >= LIMITS.maxMembers) throw new HttpsError("resource-exhausted", "That room is full.");
    tx.update(roomRef, { memberIds: FieldValue.arrayUnion(uid) });
    tx.set(roomRef.collection("members").doc(uid), {
      name,
      role: "member",
      joinedAt: FieldValue.serverTimestamp(),
    });
  });
  return { roomId };
});

async function ownedRoom(uid: string, roomId: unknown) {
  if (typeof roomId !== "string" || !roomId) throw new HttpsError("invalid-argument", "No room.");
  const room = await db.doc(`rooms/${roomId}`).get();
  if (!room.exists) throw new HttpsError("not-found", "That room doesn't exist anymore.");
  if (room.get("ownerId") !== uid) throw new HttpsError("permission-denied", "Only the owner can do that.");
  return room;
}

/** Owner only: rename a room or change its marquee color. */
export const updateRoom = onCall(async (req) => {
  const uid = uidOf(req);
  const room = await ownedRoom(uid, req.data?.roomId);
  const name = str(req.data?.name, "Room name", LIMITS.maxRoomName);
  const color = Number(req.data?.color);
  if (!COLORS.includes(color)) throw new HttpsError("invalid-argument", "Unknown color.");
  await room.ref.update({ name, color, ...plateOf(req.data) });
  return {};
});

export const resetRoomCode = onCall(async (req) => {
  const uid = uidOf(req);
  const room = await ownedRoom(uid, req.data?.roomId);
  const code = await reserveCode(room.id);
  await room.ref.update({ code });
  await db.doc(`invites/${room.get("code")}`).delete();
  return { code };
});

/**
 * Takes uid out of a room with their shared scores. Hands ownership to the
 * longest-standing member, or deletes the room when nobody is left.
 */
export async function removeFromRoom(roomId: string, uid: string): Promise<void> {
  const roomRef = db.doc(`rooms/${roomId}`);
  const scores = await roomRef.collection("scores").where("uid", "==", uid).get();
  await Promise.all(scores.docs.map((d) => d.ref.delete()));
  await roomRef.collection("members").doc(uid).delete();
  const room = await roomRef.get();
  if (!room.exists) return;
  const ids: string[] = (room.get("memberIds") as string[]).filter((m) => m !== uid);
  if (ids.length === 0) {
    await db.recursiveDelete(roomRef);
    await db.doc(`invites/${room.get("code")}`).delete();
    return;
  }
  const update: Record<string, unknown> = { memberIds: FieldValue.arrayRemove(uid) };
  if (room.get("ownerId") === uid) {
    const next = await roomRef.collection("members").orderBy("joinedAt").limit(1).get();
    const heir = next.docs[0];
    if (heir) {
      update.ownerId = heir.id;
      await heir.ref.update({ role: "owner" });
    }
  }
  await roomRef.update(update);
}

export const leaveRoom = onCall(async (req) => {
  const uid = uidOf(req);
  const roomId = req.data?.roomId;
  if (typeof roomId !== "string") throw new HttpsError("invalid-argument", "No room.");
  const room = await db.doc(`rooms/${roomId}`).get();
  const others = ((room.get("memberIds") as string[] | undefined) ?? []).filter((m) => m !== uid);
  if (room.exists && room.get("ownerId") === uid && others.length > 0) {
    throw new HttpsError(
      "failed-precondition",
      "Transfer ownership or delete the room before leaving.",
    );
  }
  await removeFromRoom(roomId, uid);
  return {};
});

/** Sends one notification to each of [uids]' phones. Best effort. */
async function pushTo(uids: string[], title: string, body: string, roomId?: string) {
  for (const uid of uids) {
    const userRef = db.doc(`users/${uid}`);
    const tokens: string[] = (await userRef.get()).get("pushTokens") ?? [];
    if (tokens.length === 0) continue;
    try {
      const res = await getMessaging().sendEachForMulticast({
        tokens,
        notification: { title, body },
        data: roomId ? { roomId } : {},
        android: { notification: { channelId: "game_rooms" } },
      });
      const dead = res.responses
        .map((r, i) => (!r.success &&
          r.error?.code === "messaging/registration-token-not-registered" ? tokens[i] : null))
        .filter((t): t is string => t !== null);
      if (dead.length) await userRef.update({ pushTokens: FieldValue.arrayRemove(...dead) });
    } catch (e) {
      console.warn("push failed", uid, e);
    }
  }
}

/**
 * Owner only: hands the room to another member, then leaves it. The new
 * owner and everyone else are told.
 */
export const transferAndLeave = onCall(async (req) => {
  const uid = uidOf(req);
  const room = await ownedRoom(uid, req.data?.roomId);
  const heir = req.data?.newOwner;
  const ids: string[] = room.get("memberIds");
  if (typeof heir !== "string" || heir === uid || !ids.includes(heir)) {
    throw new HttpsError("invalid-argument", "Pick a member of this room.");
  }
  const members = room.ref.collection("members");
  const [oldName, newName] = await Promise.all([
    members.doc(uid).get().then((d) => d.get("name") ?? "The owner"),
    members.doc(heir).get().then((d) => d.get("name") ?? "A member"),
  ]);
  const batch = db.batch();
  batch.update(room.ref, { ownerId: heir });
  batch.update(members.doc(heir), { role: "owner" });
  batch.update(members.doc(uid), { role: "member" });
  await batch.commit();
  await removeFromRoom(room.id, uid);
  const roomName: string = room.get("name");
  await pushTo([heir], `You're now the owner of ${roomName}`,
    `${oldName} handed you the room and left.`, room.id);
  await pushTo(ids.filter((m) => m !== uid && m !== heir), `${roomName} has a new owner`,
    `${oldName} left and handed the room to ${newName}.`, room.id);
  return {};
});

/**
 * Owner only: deletes the room and everything shared in it. Members' own
 * journals are untouched, and each member is told so.
 */
export const deleteRoom = onCall(async (req) => {
  const uid = uidOf(req);
  const room = await ownedRoom(uid, req.data?.roomId);
  const others = (room.get("memberIds") as string[]).filter((m) => m !== uid);
  const owner = (await room.ref.collection("members").doc(uid).get()).get("name") ?? "The owner";
  const roomName: string = room.get("name");
  await db.recursiveDelete(room.ref);
  await db.doc(`invites/${room.get("code")}`).delete();
  await pushTo(others, `${owner} deleted ${roomName}`,
    "Your scores are still safe in your own Game Journal.");
  return {};
});

export const removeMember = onCall(async (req) => {
  const uid = uidOf(req);
  const room = await ownedRoom(uid, req.data?.roomId);
  const target = req.data?.uid;
  if (typeof target !== "string" || target === uid) {
    throw new HttpsError("invalid-argument", "Pick someone else to remove.");
  }
  await removeFromRoom(room.id, target);
  return {};
});

/**
 * Deletes everything Game Rooms holds for the caller, then their sign-in.
 * Rooms the caller still owns are deleted for everyone (the app first
 * offers to hand them over), and their members are told who deleted them.
 */
export const deleteAccount = onCall(async (req) => {
  const uid = uidOf(req);
  const rooms = await db.collection("rooms").where("memberIds", "array-contains", uid).get();
  for (const r of rooms.docs) {
    const others = (r.get("memberIds") as string[]).filter((m) => m !== uid);
    if (r.get("ownerId") === uid && others.length > 0) {
      const owner = (await r.ref.collection("members").doc(uid).get()).get("name") ?? "The owner";
      const roomName: string = r.get("name");
      await db.recursiveDelete(r.ref);
      await db.doc(`invites/${r.get("code")}`).delete();
      await pushTo(others, `${owner} deleted ${roomName}`,
        `${owner} deleted their Game Rooms account, which deleted this room. ` +
        "Your scores are still safe in your own Game Journal.");
    } else {
      await removeFromRoom(r.id, uid);
    }
  }
  await db.doc(`users/${uid}`).delete();
  await getAuth().deleteUser(uid);
  return {};
});

function boardKey(d: FirebaseFirestore.DocumentData): string {
  return `${d.gameKey}|${d.mode ?? ""}|${d.difficulty ?? ""}`;
}

/**
 * "Dana beat your Joust score": when a shared score passes another
 * member's best on the same board, and that member can see the score,
 * push to them. At most one push per member per room every 10 minutes.
 */
export const onScoreShared = onDocumentCreated("rooms/{roomId}/scores/{scoreId}", async (event) => {
  const score = event.data?.data();
  if (!score) return;
  const roomId = event.params.roomId;
  const roomRef = db.doc(`rooms/${roomId}`);
  const room = await roomRef.get();
  if (!room.exists) return;
  const audience: string[] = score.audience ?? [];
  const everyone = audience.includes("*");
  const key = boardKey(score);

  const same = await roomRef.collection("scores").where("gameKey", "==", score.gameKey).get();
  const best = new Map<string, number>();
  let sharerPrevious = -1;
  for (const d of same.docs) {
    if (d.id === event.params.scoreId) continue;
    const s = d.data();
    if (boardKey(s) !== key) continue;
    if (s.uid === score.uid) {
      sharerPrevious = Math.max(sharerPrevious, s.score);
    } else {
      best.set(s.uid, Math.max(best.get(s.uid) ?? -1, s.score));
    }
  }
  const beaten = [...best.entries()]
    .filter(([uid, theirs]) =>
      (everyone || audience.includes(uid)) && score.score > theirs && sharerPrevious <= theirs)
    .map(([uid, theirs]) => ({ uid, theirs }));
  if (beaten.length === 0) return;

  const sharer = (await roomRef.collection("members").doc(score.uid).get()).get("name") ?? "Someone";
  const roomName: string = room.get("name");
  const now = Date.now();
  for (const { uid, theirs } of beaten) {
    const userRef = db.doc(`users/${uid}`);
    const user = await userRef.get();
    const tokens: string[] = user.get("pushTokens") ?? [];
    const last: Timestamp | undefined = user.get(`lastPush.${roomId}`);
    if (tokens.length === 0 || (last && now - last.toMillis() < LIMITS.pushGapMs)) continue;
    const res = await getMessaging().sendEachForMulticast({
      tokens,
      notification: {
        title: `${sharer} beat your ${score.gameTitle} score`,
        body: `${score.score.toLocaleString("en-US")} vs your ${theirs.toLocaleString("en-US")} in ${roomName}`,
      },
      data: { roomId },
      android: { notification: { channelId: "game_rooms", tag: `room-${roomId}` } },
    });
    const dead = res.responses
      .map((r, i) => (!r.success &&
        r.error?.code === "messaging/registration-token-not-registered" ? tokens[i] : null))
      .filter((t): t is string => t !== null);
    await userRef.update({
      [`lastPush.${roomId}`]: Timestamp.fromMillis(now),
      ...(dead.length ? { pushTokens: FieldValue.arrayRemove(...dead) } : {}),
    });
  }
});
