import "dotenv/config";
import express from "express";
import cors from "cors";
import morgan from "morgan";
import mongoose from "mongoose";
import bcrypt from "bcryptjs";
import jwt from "jsonwebtoken";
import fetch from "node-fetch";
import http from "http";
import { Server as SocketIOServer } from "socket.io";

import sosRoutes from "./routes/sos.js";
import userRoutes from "./routes/user.js";
import appointmentRoutes from "./routes/appointment.js";
import sessionChatRoutes from "./routes/session_chat.js";

// ✅ ВАЖНО: используй ОДИН auth middleware везде
// Если у тебя уже есть middleware/auth.js — лучше импортировать его здесь тоже.
// Но сейчас у тебя auth лежит в ./middleware.js. Оставляю так.
import { auth } from "./middleware.js";

const app = express();
const server = http.createServer(app);

const {
  PORT = 5050,
  MONGODB_URI,
  JWT_SECRET,
  JWT_EXPIRES_IN = "7d",
  CORS_ORIGIN,
  GEMINI_API_KEY,
  GEMINI_MODEL = "gemini-2.5-flash",
} = process.env;

if (!MONGODB_URI) {
  console.error("❌ MONGODB_URI is missing in .env");
  process.exit(1);
}
if (!JWT_SECRET) {
  console.error("❌ JWT_SECRET is missing in .env");
  process.exit(1);
}

app.set("trust proxy", true);
app.use(
  cors({
    origin: CORS_ORIGIN ? CORS_ORIGIN.split(",").map((s) => s.trim()) : true,
    credentials: true,
  })
);
app.use(express.json({ limit: "1mb" }));
app.use(morgan("dev"));
mongoose.set("strictQuery", true);

/**
 * ✅ SOCKET.IO (для уведомлений и realtime)
 */
const io = new SocketIOServer(server, {
  cors: {
    origin: CORS_ORIGIN ? CORS_ORIGIN.split(",").map((s) => s.trim()) : true,
    methods: ["GET", "POST"],
    credentials: true,
  },
});

// Делаем io доступным в роутерах: req.app.get('io')
app.set("io", io);

// Auth для сокета (по JWT)
io.use((socket, next) => {
  try {
    const token =
      socket.handshake.auth?.token ||
      socket.handshake.headers?.authorization?.replace("Bearer ", "");

    if (!token) return next(new Error("NO_TOKEN"));

    const payload = jwt.verify(token, JWT_SECRET);
    socket.user = { id: payload.id, role: payload.role || "client" };

    // ✅ Психолог/клиент получают свою комнату
    socket.join(`user:${socket.user.id}`);
    if (socket.user.role === "psychologist") {
      socket.join(`psy:${socket.user.id}`);
    }

    next();
  } catch (e) {
    next(new Error("BAD_TOKEN"));
  }
});

io.on("connection", (socket) => {
  // можно логировать
  // console.log("socket connected:", socket.user);

  // универсальная комната для чатов (потом)
  socket.on("join", ({ room }) => {
    if (room) socket.join(room);
  });

  socket.on("disconnect", () => {
    // console.log("socket disconnected:", socket.user?.id);
  });
});

/**
 * ✅ User schema (лучше вынести в models/User.js, но пока оставлю)
 */
const userSchema = new mongoose.Schema(
  {
    name: { type: String, trim: true },
    email: { type: String, required: true, unique: true, lowercase: true, trim: true, index: true },
    passwordHash: { type: String, required: true },
    phone: String,
    city: String,
    avatarUrl: String,
    // ✅ добавим роль (иначе психолог/клиент не отличить нормально)
    role: { type: String, enum: ["client", "psychologist", "admin"], default: "client" },
  },
  { timestamps: true }
);

const User = mongoose.models.User || mongoose.model("User", userSchema);

// ✅ добавляем role в токен
const sign = (user) =>
  jwt.sign({ id: user._id, email: user.email, role: user.role || "client" }, JWT_SECRET, {
    expiresIn: JWT_EXPIRES_IN,
  });

/**
 * ROUTES
 */
app.get("/", (_req, res) => res.json({ ok: true, name: "Sezim API" }));

app.use("/api", sosRoutes);
app.use("/api", userRoutes);
app.use("/api/appointment", appointmentRoutes);
app.use("/api/session-chat", sessionChatRoutes);

app.get("/api/health/ping", async (_req, res) => {
  try {
    const pong = await mongoose.connection.db.admin().ping();
    res.json({ api: true, db: pong?.ok === 1 });
  } catch (e) {
    res.status(500).json({ api: true, db: false, error: e.message });
  }
});

/**
 * AUTH
 */
app.post("/api/auth/register", async (req, res) => {
  try {
    let { name, email, password, role } = req.body || {};
    email = (email || "").toLowerCase().trim();
    role = (role || "client").toString().trim();

    if (!email || !password) return res.status(400).json({ message: "Missing fields" });

    // ✅ защита: разрешаем только known roles
    if (!["client", "psychologist", "admin"].includes(role)) role = "client";

    const exists = await User.findOne({ email }).lean();
    if (exists) return res.status(409).json({ message: "Email already used" });

    const passwordHash = await bcrypt.hash(password, 12);
    const user = await User.create({ name, email, passwordHash, role });

    res.status(201).json({
      token: sign(user),
      user: {
        id: user._id,
        name: user.name,
        email: user.email,
        role: user.role,
        avatarUrl: user.avatarUrl || "",
      },
    });
  } catch (e) {
    if (e?.code === 11000) return res.status(409).json({ message: "Email already used" });
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

app.post("/api/auth/login", async (req, res) => {
  try {
    let { email, password } = req.body || {};
    email = (email || "").toLowerCase().trim();

    const user = await User.findOne({ email });
    if (!user) return res.status(401).json({ message: "Invalid credentials" });

    const ok = await bcrypt.compare(password || "", user.passwordHash);
    if (!ok) return res.status(401).json({ message: "Invalid credentials" });

    res.json({
      token: sign(user),
      user: {
        id: user._id,
        name: user.name,
        email: user.email,
        role: user.role,
        avatarUrl: user.avatarUrl || "",
      },
    });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

app.get("/api/user/me", auth, async (req, res) => {
  try {
    const user = await User.findById(req.user.id)
      .select("_id name email phone city avatarUrl role")
      .lean();
    if (!user) return res.status(404).json({ message: "User not found" });

    res.json({
      id: user._id,
      name: user.name,
      email: user.email,
      phone: user.phone,
      city: user.city,
      role: user.role,
      avatarUrl: user.avatarUrl || "",
    });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

/**
 * AI CHAT
 */
app.post("/api/ai/chat", async (req, res) => {
  try {
    if (!GEMINI_API_KEY) {
      return res.status(503).json({ reply: "GEMINI_API_KEY табылмады. AI жұмыс істемейді." });
    }
    const { message } = req.body || {};
    if (!message || !message.trim()) {
      return res.status(400).json({ reply: "Хабарлама бос болмауы керек." });
    }

    const systemPrompt = `
Сен — Sezim AI көмекшісісің.
Әйелдердің құқықтары, психологиялық қолдау, тұрмыстық зорлық-зомбылықтан қорғау туралы түсіндіресің.
Сен:
• қауіпсіз кеңес бересің
• жағдайға қарапайым тілмен түсіндіресің
• нақты диагноз қоймайсың
• қауіпті жағдайда мамандарға жүгінуді ұсынасың
• дөрекілік, агрессия, зиянды ұсыныстар бермейсің
`;

    const body = {
      contents: [{ role: "user", parts: [{ text: `${systemPrompt}\n\nПайдаланушының сұрағы: ${message}` }] }],
    };

    const geminiUrl = `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent?key=${GEMINI_API_KEY}`;
    const response = await fetch(geminiUrl, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
    });

    const data = await response.json();
    const reply = data?.candidates?.[0]?.content?.parts?.[0]?.text || "Қазір жауап бере алмадым.";
    res.json({ reply });
  } catch (e) {
    res.status(500).json({ reply: "Сервер қателігі. Кейінірек қайталап көріңіз." });
  }
});

app.use((req, res) => {
  res.status(404).json({ ok: false, error: "Not found", path: req.originalUrl });
});

(async () => {
  try {
    await mongoose.connect(MONGODB_URI, { serverSelectionTimeoutMS: 10000 });
    console.log("✅ MongoDB connected");
    server.listen(Number(PORT), "0.0.0.0", () => console.log(`✅ API running on 0.0.0.0:${PORT}`));
  } catch (e) {
    console.error("❌ Mongo connect error:", e.message);
    process.exit(1);
  }
})();
