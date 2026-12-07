// Security rules tests. Run with: npm run test:rules (needs Java for the
// Firestore emulator). Each test seeds data with rules off, then checks
// what a signed-in player can and can't do.
import { readFileSync } from "node:fs";
import { after, before, beforeEach, test } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  addDoc, collection, deleteDoc, doc, getDoc, getDocs, query,
  serverTimestamp, setDoc, updateDoc, where,
} from "firebase/firestore";

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-attract-mode",
    firestore: { rules: readFileSync(new URL("../../firestore.rules", import.meta.url), "utf8") },
  });
});

after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "rooms/r1"), {
      name: "Club", color: 1, ownerId: "dana", code: "K7Q2XD", memberIds: ["dana", "josh", "mike"],
    });
    await setDoc(doc(db, "rooms/r1/members/dana"), { name: "DANA", role: "owner" });
    await setDoc(doc(db, "rooms/r1/scores/all"), {
      uid: "dana", gameKey: "atari-2600:joust", gameTitle: "Joust", systemName: "Atari 2600",
      score: 24100, achievedOn: "2026-12-06", audience: ["*", "dana"],
    });
    await setDoc(doc(db, "rooms/r1/scores/mikeOnly"), {
      uid: "dana", gameKey: "atari-2600:joust", gameTitle: "Joust", systemName: "Atari 2600",
      score: 30000, achievedOn: "2026-12-06", audience: ["mike", "dana"],
    });
    await setDoc(doc(db, "users/josh"), { name: "JOSH", pushTokens: [] });
    await setDoc(doc(db, "invites/K7Q2XD"), { roomId: "r1" });
  });
});

const score = (uid, extra = {}) => ({
  uid, gameKey: "atari-2600:joust", gameTitle: "Joust", systemName: "Atari 2600",
  systemKey: "atari-2600", score: 21850, achievedOn: "2026-12-06", mode: "Game 1",
  difficulty: "A", artFile: "Joust (USA).png", audience: ["*", uid],
  createdAt: serverTimestamp(), ...extra,
});

const as = (uid) => env.authenticatedContext(uid).firestore();

test("members read their rooms; others can't", async () => {
  await assertSucceeds(getDoc(doc(as("josh"), "rooms/r1")));
  await assertFails(getDoc(doc(as("stranger"), "rooms/r1")));
  await assertSucceeds(getDocs(query(collection(as("josh"), "rooms"),
    where("memberIds", "array-contains", "josh"))));
});

test("scores are visible only to their audience", async () => {
  await assertSucceeds(getDoc(doc(as("josh"), "rooms/r1/scores/all")));
  await assertFails(getDoc(doc(as("josh"), "rooms/r1/scores/mikeOnly")));
  await assertSucceeds(getDoc(doc(as("mike"), "rooms/r1/scores/mikeOnly")));
  await assertSucceeds(getDocs(query(collection(as("josh"), "rooms/r1/scores"),
    where("audience", "array-contains-any", ["josh", "*"]))));
  await assertFails(getDocs(collection(as("josh"), "rooms/r1/scores")));
});

test("members can share a valid score", async () => {
  await assertSucceeds(addDoc(collection(as("josh"), "rooms/r1/scores"), score("josh")));
});

test("shares carrying images or extra fields are rejected", async () => {
  const c = collection(as("josh"), "rooms/r1/scores");
  await assertFails(addDoc(c, score("josh", { photo: "data:image/png;base64,AAAA" })));
  await assertFails(addDoc(c, score("josh", { screenshotPath: "/data/x.jpg" })));
  await assertFails(addDoc(c, score("josh", { artFile: "https://evil.example/x.png" })));
  await assertFails(addDoc(c, score("josh", { artFile: "../../user/photo.png" })));
  await assertFails(addDoc(c, score("josh", { artFile: "data:image/png;base64,AAAA.png" })));
  await assertFails(addDoc(c, score("josh", { gameTitle: "x".repeat(500) })));
});

test("no sharing as someone else, or into a room you're not in", async () => {
  await assertFails(addDoc(collection(as("josh"), "rooms/r1/scores"), score("dana")));
  await assertFails(addDoc(collection(as("stranger"), "rooms/r1/scores"), score("stranger")));
});

test("only the sharer deletes a score, and nobody edits one", async () => {
  await assertFails(deleteDoc(doc(as("josh"), "rooms/r1/scores/all")));
  await assertSucceeds(deleteDoc(doc(as("dana"), "rooms/r1/scores/all")));
  await assertFails(updateDoc(doc(as("mike"), "rooms/r1/scores/mikeOnly"), { score: 1 }));
});

test("clients can't change rooms, members, invites or names", async () => {
  await assertFails(updateDoc(doc(as("josh"), "rooms/r1"), { name: "Mine now" }));
  // Even the owner renames or recolors only through the updateRoom function,
  // which checks ownership on the server.
  await assertFails(updateDoc(doc(as("dana"), "rooms/r1"), { name: "New name", color: 1 }));
  await assertFails(setDoc(doc(as("josh"), "rooms/r1/members/josh"), { name: "J", role: "owner" }));
  await assertFails(getDoc(doc(as("josh"), "invites/K7Q2XD")));
  await assertFails(updateDoc(doc(as("josh"), "users/josh"), { name: "HACKER" }));
});

test("players manage only their own push tokens", async () => {
  await assertSucceeds(updateDoc(doc(as("josh"), "users/josh"), { pushTokens: ["t1"] }));
  await assertFails(getDoc(doc(as("dana"), "users/josh")));
  await assertFails(updateDoc(doc(as("dana"), "users/josh"), { pushTokens: [] }));
});
