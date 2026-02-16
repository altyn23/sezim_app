import express from "express";
import fetch from "node-fetch";
import auth from "../middleware/auth.js";
import AiChatMessage from "../models/AiChatMessage.js";

const router = express.Router();

const GEMINI_API_KEY = process.env.GEMINI_API_KEY || "";
const GEMINI_MODEL = process.env.GEMINI_MODEL || "gemini-2.5-flash";

const SYSTEM_PROMPT = `
Сен — Sezim AI көмекшісісің.
Әйелдердің құқықтары, психологиялық қолдау, тұрмыстық зорлық-зомбылықтан қорғау туралы түсіндіресің.
Сен:
• қауіпсіз кеңес бересің
• жағдайға қарапайым тілмен түсіндіресің
• нақты диагноз қоймайсың
• қауіпті жағдайда мамандарға жүгінуді ұсынасың
• дөрекілік, агрессия, зиянды ұсыныстар бермейсің
`;

router.get("/", auth, async (req, res) => {
  try {
    const messages = await AiChatMessage.find({ userId: req.user.id })
      .sort({ createdAt: 1 })
      .limit(500)
      .lean();

    return res.json({ ok: true, items: messages });
  } catch (e) {
    return res.status(500).json({ ok: false, message: "Server error" });
  }
});

router.post("/", auth, async (req, res) => {
  try {
    const message = String(req.body?.message || "").trim();
    if (!message) {
      return res.status(400).json({ ok: false, message: "message is required" });
    }

    const userMsg = await AiChatMessage.create({
      userId: req.user.id,
      role: "user",
      text: message,
    });

    if (!GEMINI_API_KEY) {
      const fallbackText = "AI уақытша қолжетімсіз. Кейінірек қайталап көріңіз.";
      const aiMsg = await AiChatMessage.create({
        userId: req.user.id,
        role: "assistant",
        text: fallbackText,
      });
      return res.status(503).json({ ok: false, reply: fallbackText, userMsg, aiMsg });
    }

    const body = {
      contents: [{ role: "user", parts: [{ text: `${SYSTEM_PROMPT}\n\nПайдаланушы: ${message}` }] }],
    };

    const geminiUrl = `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent?key=${GEMINI_API_KEY}`;
    const response = await fetch(geminiUrl, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
    });

    const data = await response.json();
    const reply =
      data?.candidates?.[0]?.content?.parts?.[0]?.text ||
      "Қазір жауап бере алмадым. Кейінірек қайталап көріңіз.";

    const aiMsg = await AiChatMessage.create({
      userId: req.user.id,
      role: "assistant",
      text: reply,
    });

    return res.json({ ok: true, reply, userMsg, aiMsg });
  } catch (_e) {
    return res.status(500).json({ ok: false, message: "Server error" });
  }
});

export default router;
