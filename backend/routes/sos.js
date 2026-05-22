import express from "express";
import nodemailer from "nodemailer";
import User from "../models/User.js";
import { optionalAuth } from "../middleware/auth.js";

const router = express.Router();

const {
  SMTP_HOST = "smtp.mail.ru",
  SMTP_PORT = "465",
  SMTP_USER,
  SMTP_PASS,
  SOS_TO,
} = process.env;

console.log("SMTP CONFIG:", {
  host: SMTP_HOST,
  port: SMTP_PORT,
  hasUser: !!SMTP_USER,
  hasPass: !!SMTP_PASS,
  to: SOS_TO,
});

const transporter = nodemailer.createTransport({
  host: SMTP_HOST,
  port: Number(SMTP_PORT),
  secure: Number(SMTP_PORT) === 465,
  auth: { user: SMTP_USER, pass: SMTP_PASS },
});

router.post("/sos", optionalAuth, async (req, res) => {
  try {
    if (!SMTP_USER || !SMTP_PASS || !SOS_TO) {
      throw new Error("SMTP_USER, SMTP_PASS или SOS_TO отсутствуют в .env");
    }

    const userId = req.user?.id;
    let userInfo = {
      email: "—",
      name: "—",
      phone: "—",
      city: "—",
    };

    if (userId) {
      const user = await User.findById(userId).lean();
      if (user) {
        userInfo = {
          email: user.email || "—",
          name: user.name || "—",
          phone: user.phone || "—",
          city: user.city || "—",
        };
      }
    }

    const {
      type,
      comment,
      message,
      lat,
      lng,
      accuracy,
      ts,
      userName,
      userEmail,
      userPhone,
      userCity,
    } = req.body || {};

    userInfo = {
      email: userInfo.email !== "—" ? userInfo.email : userEmail || "—",
      name: userInfo.name !== "—" ? userInfo.name : userName || "—",
      phone: userInfo.phone !== "—" ? userInfo.phone : userPhone || "—",
      city: userInfo.city !== "—" ? userInfo.city : userCity || "—",
    };

    const text = String(comment || message || "").trim();

    const human = (
      { police: "Полиция", mchs: "МЧС", ambulance: "Скорая", sos: "SOS" }[type] ||
      "Не указано"
    );

    const formattedTime =
      ts
        ? new Date(ts).toLocaleString("ru-RU", { timeZone: "Asia/Almaty" })
        : new Date().toLocaleString("ru-RU", { timeZone: "Asia/Almaty" });

    const rows = [
      "🚨 SOS сигнал от приложения Sezim",
      "",
      "Данные аккаунта:",
      `• Email: ${userInfo.email}`,
      `• Имя: ${userInfo.name}`,
      `• Телефон: ${userInfo.phone}`,
      `• Город: ${userInfo.city}`,
      "",
      "Сообщение пользователя:",
      text || "—",
      "",
      `Тип происшествия: ${human}`,
      `Время: ${formattedTime}`,
      "",
    ];

    if (lat && lng) {
      rows.push(`Координаты: ${lat}, ${lng}`);
      if (accuracy) rows.push(`Точность: ${accuracy} м`);
      rows.push(
        `Карта: https://www.google.com/maps/search/?api=1&query=${lat},${lng}`
      );
    }

    await transporter.sendMail({
      from: SMTP_USER,
      to: SOS_TO,
      subject: `🚨 Срочно! SOS сигнал (Sezim App)`,
      text: rows.join("\n"),
    });

    res.json({ ok: true });
  } catch (e) {
    console.error("SOS ERROR:", e);

    res.status(500).json({
      ok: false,
      error: e.message,
    });
  }
});

export default router;
