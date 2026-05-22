import "dotenv/config";
import express from "express";
import cors from "cors";
import morgan from "morgan";
import mongoose from "mongoose";
import jwt from "jsonwebtoken";
import http from "http";
import { Server as SocketIOServer } from "socket.io";

import sosRoutes from "./routes/sos.js";
import userRoutes from "./routes/user.js";
import appointmentRoutes from "./routes/appointment.js";
import sessionChatRoutes from "./routes/session_chat.js";
import contentRoutes from "./routes/content.js";
import aiChatRoutes from "./routes/ai_chat.js";
import Appointment from "./models/Appointment.js";

const app = express();
const server = http.createServer(app);

const {
  PORT = 5050,
  MONGODB_URI,
  JWT_SECRET,
  CORS_ORIGIN,
} = process.env;

if (!MONGODB_URI) {
  console.error("MONGODB_URI is missing in .env");
  process.exit(1);
}

if (!JWT_SECRET) {
  console.error("JWT_SECRET is missing in .env");
  process.exit(1);
}

function corsOrigins() {
  return CORS_ORIGIN ? CORS_ORIGIN.split(",").map((s) => s.trim()).filter(Boolean) : true;
}

function canAccessAppointment(appt, userId) {
  const uid = String(userId || "");
  if (!uid) return false;
  return appt?.userId?.toString() === uid || appt?.psychologistId?.toString() === uid;
}

app.set("trust proxy", true);
app.use(
  cors({
    origin: corsOrigins(),
    credentials: true,
  })
);
app.use(express.json({ limit: "120mb" }));
app.use("/uploads", express.static("uploads"));
app.use(morgan("dev"));
mongoose.set("strictQuery", true);

const io = new SocketIOServer(server, {
  cors: {
    origin: corsOrigins(),
    methods: ["GET", "POST"],
    credentials: true,
  },
});

app.set("io", io);

io.use((socket, next) => {
  try {
    const raw =
      socket.handshake.auth?.token ||
      socket.handshake.headers?.authorization ||
      "";
    const token = String(raw).startsWith("Bearer ")
      ? String(raw).slice(7).trim()
      : String(raw).trim();

    if (!token) return next(new Error("NO_TOKEN"));

    const payload = jwt.verify(token, JWT_SECRET);
    socket.user = { id: payload.id, role: payload.role || "client" };
    socket.join(`user:${socket.user.id}`);
    if (socket.user.role === "psychologist") {
      socket.join(`psy:${socket.user.id}`);
    }

    next();
  } catch (_e) {
    next(new Error("BAD_TOKEN"));
  }
});

io.on("connection", (socket) => {
  socket.on("join", async ({ room } = {}, ack) => {
    try {
      const roomName = String(room || "").trim();
      const match = roomName.match(/^appointment:([a-fA-F0-9]{24})$/);
      if (!match) {
        if (typeof ack === "function") ack({ ok: false, message: "Invalid room" });
        return;
      }

      const appointmentId = match[1];
      const appt = await Appointment.findById(appointmentId).select("userId psychologistId").lean();
      if (!appt || !canAccessAppointment(appt, socket.user?.id)) {
        if (typeof ack === "function") ack({ ok: false, message: "Forbidden" });
        return;
      }

      socket.join(roomName);
      if (typeof ack === "function") ack({ ok: true });
    } catch (_e) {
      if (typeof ack === "function") ack({ ok: false, message: "Join failed" });
    }
  });
});

app.get("/", (_req, res) => res.json({ ok: true, name: "Sezim API" }));

app.use("/api", sosRoutes);
app.use("/api", userRoutes);
app.use("/api/appointment", appointmentRoutes);
app.use("/api/session-chat", sessionChatRoutes);
app.use("/api", contentRoutes);
app.use("/api/ai/chat", aiChatRoutes);

app.get("/api/health/ping", async (_req, res) => {
  try {
    const pong = await mongoose.connection.db.admin().ping();
    res.json({ api: true, db: pong?.ok === 1 });
  } catch (e) {
    res.status(500).json({ api: true, db: false, error: e.message });
  }
});

app.use((req, res) => {
  res.status(404).json({ ok: false, error: "Not found", path: req.originalUrl });
});

(async () => {
  try {
    await mongoose.connect(MONGODB_URI, { serverSelectionTimeoutMS: 10000 });
    console.log("MongoDB connected");
    server.listen(Number(PORT), "0.0.0.0", () => console.log(`API running on 0.0.0.0:${PORT}`));
  } catch (e) {
    console.error("Mongo connect error:", e.message);
    process.exit(1);
  }
})();
