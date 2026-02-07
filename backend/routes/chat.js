import express from "express";
import fetch from "node-fetch";

const router = express.Router();

const GEMINI_KEY = process.env.GEMINI_API_KEY;
const GEMINI_MODEL = process.env.GEMINI_MODEL || "gemini-2.5-flash";

if (!GEMINI_KEY) {
  console.warn("⚠️ GEMINI_API_KEY not found — AI chat will not work");
}

router.post("/send", async (req, res) => {
  try {
    if (!GEMINI_KEY) {
      return res.status(503).json({
        reply: "Кешіріңіз, AI қазір жұмыс істемейді. GEMINI_API_KEY орнатылмаған."
      });
    }

    const { message } = req.body;

    if (!message || !message.trim()) {
      return res.status(400).json({
        reply: "Сұрақ бос болмауы керек."
      });
    }

    const systemPrompt = `
Сен — Sezim AI психологиялық және құқықтық көмекшісісің. 
Әйелдердің құқықтары, қауіпсіздік, эмоционалдық қолдау туралы көмектесесің.
Диагноз қоймайсың, қауіпті жағдайларда мамандарға жүгінуді ұсынасың.
`;

    const body = {
      contents: [
        { role: "system", parts: [{ text: systemPrompt }] },
        { role: "user", parts: [{ text: message }] }
      ]
    };

    const url = `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent?key=${GEMINI_KEY}`;

    const response = await fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body)
    });

    const data = await response.json();

    const reply =
      data?.candidates?.[0]?.content?.parts?.[0]?.text ||
      "Кешіріңіз, жауап қалыптастыру мүмкін болмады.";

    return res.json({ reply });

  } catch (err) {
    console.error("Gemini chat error:", err);
    return res.status(500).json({
      reply: "Сервер қателігі. Кейінірек қайталап көріңіз."
    });
  }
});

export default router;
