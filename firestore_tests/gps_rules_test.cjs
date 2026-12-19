const fs = require("fs");
const path = require("path");
const {
  initializeTestEnvironment
} = require("@firebase/rules-unit-testing");
const {
  doc,
  writeBatch,
  serverTimestamp
} = require("firebase/firestore");

async function main() {
  const projectId = "bus-eka-190d4";
  const uid = "RORLpqLMaXMHFvjplvjX0SHu7E53";
  const tripId = "local-gps-test";

  const env = await initializeTestEnvironment({
    projectId,
    firestore: {
      host: "127.0.0.1",
      port: 8080,
      rules: fs.readFileSync(
        path.join(__dirname, "..", "firestore.rules"),
        "utf8"
      )
    }
  });

  try {
    // Seed test documents without applying security rules.
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();

      await db.doc(`conductors/${uid}`).set({
        approved: true,
        busNumber: "Demo Bus 01",
        routeId: "kandy-digana"
      });

      await db.doc(`trips/${tripId}`).set({
        conductorId: uid,
        busNumber: "Demo Bus 01",
        routeId: "kandy-digana",
        status: "active",
        startedAt: new Date(),
        latitude: 7.2800000,
        longitude: 80.7200000,
        accuracy: 15,
        locationUpdatedAt: new Date(),
        endedAt: null
      });
    });

    // Simulate an authenticated conductor.
    const db = env.authenticatedContext(uid).firestore();

    const batch = db.batch();

    batch.update(db.doc(`trips/${tripId}`), {
      latitude: 7.2831529,
      longitude: 80.7204917,
      accuracy: 10,
      locationUpdatedAt: serverTimestamp()
    });

    batch.set(db.doc(`public_buses/${tripId}`), {
      conductorId: uid,
      busNumber: "Demo Bus 01",
      routeId: "kandy-digana",
      status: "active",
      latitude: 7.2831529,
      longitude: 80.7204917,
      locationUpdatedAt: serverTimestamp()
    });

    await batch.commit();

    console.log("RESULT: GPS BATCH ALLOWED");
  } catch (error) {
    console.log("RESULT: GPS BATCH DENIED");
    console.log("CODE:", error.code);
    console.log("MESSAGE:", error.message);
  } finally {
    await env.cleanup();
  }
}

main().catch(console.error);
