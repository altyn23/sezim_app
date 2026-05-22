import express from "express";
import fs from "fs";
import path from "path";
import auth from "../middleware/auth.js";
import User from "../models/User.js";
import PsyContent from "../models/PsyContent.js";

const router = express.Router();

const uploadsRoot = path.resolve(process.cwd(), "uploads");
const uploadsVideoDir = path.join(uploadsRoot, "videos");
fs.mkdirSync(uploadsVideoDir, { recursive: true });

function extByMime(mimeType) {
  const map = {
    "video/mp4": ".mp4",
    "video/quicktime": ".mov",
    "video/webm": ".webm",
    "video/x-matroska": ".mkv",
    "video/x-msvideo": ".avi",
  };
  return map[mimeType] || ".mp4";
}

function baseUrl(req) {
  const configured = (process.env.PUBLIC_BASE_URL || "").trim();
  if (configured) return configured.replace(/\/+$/, "");
  return `${req.protocol}://${req.get("host")}`;
}

// Public list for all clients and psychologists
// GET /api/content?type=tip|day_message|video
router.get("/content", async (req, res) => {
  try {
    const type = (req.query.type || "").toString().trim();
    const limit = Math.min(Math.max(parseInt(req.query.limit || "100", 10), 1), 300);
    const query = {};

    if (type) {
      if (!["tip", "day_message", "video"].includes(type)) {
        return res.status(400).json({ message: "Invalid type" });
      }
      query.type = type;
    }

    const items = await PsyContent.find(query).sort({ createdAt: -1 }).limit(limit).lean();

    return res.json({
      ok: true,
      items: items.map((x) => ({
        id: x._id,
        psychologistId: x.psychologistId,
        psychologistName: x.psychologistName,
        type: x.type,
        title: x.title,
        text: x.text,
        videoUrl: x.videoUrl || "",
        videoOriginalName: x.videoOriginalName || "",
        createdAt: x.createdAt,
      })),
    });
  } catch (e) {
    console.error("content list error:", e);
    res.status(500).json({ message: "Server error" });
  }
});

// Create by psychologist only
// POST /api/content
// JSON:
// {
//   "type":"tip|day_message|video",
//   "title":"...",
//   "text":"...",
//   "videoBase64":"...",  // required for video
//   "videoName":"...",
//   "mimeType":"video/mp4"
// }
router.post("/content", auth, async (req, res) => {
  try {
    const user = await User.findById(req.user.id).select("_id role name email").lean();
    if (!user) return res.status(401).json({ message: "Unauthorized" });
    if (user.role !== "psychologist" && user.role !== "admin") {
      return res.status(403).json({ message: "Only psychologist can add content" });
    }

    const { type, title, text, videoBase64, videoName, mimeType } = req.body || {};

    if (!["tip", "day_message", "video"].includes(type)) {
      return res.status(400).json({ message: "Invalid type" });
    }
    if (!title || !String(title).trim()) {
      return res.status(400).json({ message: "Title is required" });
    }

    let videoUrl = "";
    let videoOriginalName = "";

    if (type === "video") {
      if (!videoBase64 || typeof videoBase64 !== "string") {
        return res.status(400).json({ message: "Video file is required" });
      }
      const rawBase64 = videoBase64.includes(",") ? videoBase64.split(",").pop() : videoBase64;
      const buffer = Buffer.from(rawBase64 || "", "base64");
      if (!buffer.length) {
        return res.status(400).json({ message: "Video payload is empty" });
      }
      if (buffer.length > 80 * 1024 * 1024) {
        return res.status(400).json({ message: "Video is too large (max 80MB)" });
      }

      const ext = path.extname(videoName || "").toLowerCase() || extByMime(mimeType);
      const filename = `${Date.now()}-${Math.round(Math.random() * 1e9)}${ext}`;
      fs.writeFileSync(path.join(uploadsVideoDir, filename), buffer);
      videoUrl = `${baseUrl(req)}/uploads/videos/${filename}`;
      videoOriginalName = (videoName || "").toString().trim();
    }

    const created = await PsyContent.create({
      psychologistId: user._id,
      psychologistName: user.name || user.email || "Psychologist",
      type,
      title: String(title).trim(),
      text: String(text || "").trim(),
      videoUrl,
      videoOriginalName,
    });

    res.status(201).json({
      ok: true,
      item: {
        id: created._id,
        psychologistId: created.psychologistId,
        psychologistName: created.psychologistName,
        type: created.type,
        title: created.title,
        text: created.text,
        videoUrl: created.videoUrl,
        videoOriginalName: created.videoOriginalName,
        createdAt: created.createdAt,
      },
    });
  } catch (e) {
    console.error("content create error:", e);
    res.status(500).json({ message: "Server error" });
  }
});

export default router;
