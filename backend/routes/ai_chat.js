import express from "express";
import fetch from "node-fetch";
import OpenAI from "openai";
import auth from "../middleware/auth.js";
import AiChatMessage from "../models/AiChatMessage.js";

const router = express.Router();

const GEMINI_API_KEY = process.env.GEMINI_API_KEY || "";
const GEMINI_MODEL = process.env.GEMINI_MODEL || "gemini-2.5-flash";
const OPENAI_API_KEY = process.env.OPENAI_API_KEY || "";
const OPENAI_MODEL = process.env.OPENAI_MODEL || "gpt-4o-mini";
const openai = OPENAI_API_KEY ? new OpenAI({ apiKey: OPENAI_API_KEY }) : null;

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

function localFallback(message) {
  const text = message.toLowerCase();
  if (text.includes("ұрып") || text.includes("соқ") || text.includes("зорлық") || text.includes("насили")) {
    return "Егер қазір қауіп төніп тұрса, бірден 112 немесе 102 нөміріне хабарлас. Қауіпсіз жерге шығуға тырыс, сенімді адамға орналасқан жеріңді жібер. Жарақат болса, дәрігерге көрініп, фото/құжат сияқты дәлелдерді сақта. Мен жағдайды ретімен түсінуге көмектесе аламын: қазір сен қауіпсіз жердесің бе?";
  }
  if (text.includes("қорқ") || text.includes("угроз") || text.includes("қорқы")) {
    return "Қорқытуға жеңіл қарауға болмайды. Хабарламаларды, қоңырау жазбаларын, скриншоттарды сақта. Егер қауіп нақты болса, 102-ге хабарлас және жалғыз қалмауға тырыс. Маған қысқаша айтшы: қауіп кімнен және қазір ол адам жақын жерде ме?";
  }
  if (text.includes("заң") || text.includes("құқық") || text.includes("статья")) {
    return "Құқық бойынша жалпы бағыт: зорлық, қорқыту, ұрып-соғу, қинау, жыныстық зорлық және қудалау заңмен қаралады. Дәлелдерді сақтап, полицияға арыз беруге және қажет болса дағдарыс орталығына жүгінуге болады. Нақты бапты айту үшін жағдайды қысқаша сипаттап берші.";
  }
  return "Мен сені тыңдап тұрмын. Жағдайыңды қысқаша жаз: не болды, қазір қауіп бар ма, сен жалғызсың ба? Егер өміріңе немесе денсаулығыңа қауіп төніп тұрса, бірден 112 немесе 102 нөміріне хабарлас.";
}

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

    if (openai) {
      try {
        const history = await AiChatMessage.find({ userId: req.user.id })
          .sort({ createdAt: -1 })
          .limit(16)
          .lean();

        const messages = [
          { role: "system", content: SYSTEM_PROMPT },
          ...history.reverse().map((x) => ({
            role: x.role === "assistant" ? "assistant" : "user",
            content: x.text,
          })),
        ];

        const completion = await openai.chat.completions.create({
          model: OPENAI_MODEL,
          messages,
          temperature: 0.4,
        });

        const reply =
          completion.choices?.[0]?.message?.content?.trim() ||
          "Қазір жауап бере алмадым. Кейінірек қайталап көріңіз.";

        const aiMsg = await AiChatMessage.create({
          userId: req.user.id,
          role: "assistant",
          text: reply,
        });

        return res.json({ ok: true, provider: "openai", reply, userMsg, aiMsg });
      } catch (e) {
        console.warn("OpenAI chat failed, falling back:", e?.status || e?.message || e);
      }
    }

    if (!GEMINI_API_KEY) {
      const fallbackText = localFallback(message);
      const aiMsg = await AiChatMessage.create({
        userId: req.user.id,
        role: "assistant",
        text: fallbackText,
      });
      return res.json({ ok: true, fallback: true, reply: fallbackText, userMsg, aiMsg });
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

    if (!response.ok) {
      console.warn("Gemini chat failed, falling back:", response.status);
      const fallbackText = localFallback(message);
      const aiMsg = await AiChatMessage.create({
        userId: req.user.id,
        role: "assistant",
        text: fallbackText,
      });
      return res.json({ ok: true, fallback: true, reply: fallbackText, userMsg, aiMsg });
    }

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
