// backend/routes/appointment.js
import express from "express";
import Appointment from "../models/Appointment.js";
import { DateTime } from "luxon";
import auth from "../middleware/auth.js";

const router = express.Router();

const TZ = "Asia/Qyzylorda";
const START_HOUR = 9;
const END_HOUR = 18;
const STEP_MIN = 60;

// строим слоты 09:00-18:00 по TZ, отдаём ISO UTC
function buildDaySlotsTZ(dateStr) {
  const day = DateTime.fromISO(dateStr, { zone: TZ });
  if (!day.isValid) return [];

  const start = day.set({ hour: START_HOUR, minute: 0, second: 0, millisecond: 0 });
  const end = day.set({ hour: END_HOUR, minute: 0, second: 0, millisecond: 0 });

  const slots = [];
  for (let t = start; t < end; t = t.plus({ minutes: STEP_MIN })) {
    slots.push(t.toUTC().toISO({ suppressMilliseconds: false }));
  }
  return slots;
}

// границы дня в TZ -> в UTC даты для Mongo
function dayRangeTZ(dateStr) {
  const startLocal = DateTime.fromISO(dateStr, { zone: TZ }).startOf("day");
  if (!startLocal.isValid) return null;

  const endLocal = startLocal.plus({ days: 1 });

  return {
    startUTC: startLocal.toUTC().toJSDate(),
    endUTC: endLocal.toUTC().toJSDate(),
  };
}

function isObjectIdLike(v) {
  return typeof v === "string" && /^[a-fA-F0-9]{24}$/.test(v);
}

// простая проверка доступа: клиент видит свои, психолог — свои
function canAccessAppointment(appt, user) {
  const uid = user?.id?.toString();
  if (!uid) return false;

  const userId = appt.userId?.toString();
  const psyId = appt.psychologistId?.toString();
  return uid === userId || uid === psyId;
}

/**
 * GET /api/appointment/my
 * Психолог: только его записи + имена клиентов
 */
router.get("/my", auth, async (req, res) => {
  try {
    const items = await Appointment.find({
      psychologistId: req.user.id,
      status: { $in: ["pending", "confirmed"] },
    })
      .populate("userId", "name email phone")
      .sort({ dateTime: 1 })
      .lean();

    res.json({ ok: true, items });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

/**
 * GET /api/appointment/mine
 * Клиент: только его записи
 */
router.get("/mine", auth, async (req, res) => {
  try {
    const items = await Appointment.find({ userId: req.user.id })
      .populate("psychologistId", "name email phone")
      .sort({ dateTime: -1 })
      .lean();

    res.json({ ok: true, items });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

/**
 * GET /api/appointment/available?date=YYYY-MM-DD&psychologistId=...
 * Слоты на дату (по конкретному психологу)
 */
router.get("/available", async (req, res) => {
  try {
    const date = String(req.query.date || "").trim();
    const psychologistId = String(req.query.psychologistId || "").trim();

    if (!date) return res.status(400).json({ message: "date is required (YYYY-MM-DD)" });

    const range = dayRangeTZ(date);
    if (!range) return res.status(400).json({ message: "Invalid date format. Use YYYY-MM-DD" });

    if (psychologistId && !isObjectIdLike(psychologistId)) {
      return res.status(400).json({ message: "Invalid psychologistId" });
    }

    const allSlots = buildDaySlotsTZ(date);

    const query = {
      dateTime: { $gte: range.startUTC, $lt: range.endUTC },
      status: { $in: ["pending", "confirmed"] },
    };

    if (psychologistId) query.psychologistId = psychologistId;

    const busyDocs = await Appointment.find(query).select("dateTime").lean();
    const busySet = new Set(busyDocs.map((a) => new Date(a.dateTime).toISOString()));

    const available = allSlots.filter((iso) => !busySet.has(iso));
    const availableLocal = available.map((iso) =>
      DateTime.fromISO(iso, { zone: "utc" }).setZone(TZ).toFormat("dd.LL.yyyy HH:mm")
    );

    res.json({
      ok: true,
      tz: TZ,
      date,
      psychologistId: psychologistId || null,
      totalSlots: allSlots.length,
      busyCount: busyDocs.length,
      available,
      availableLocal,
    });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

/**
 * GET /api/appointment
 * Общий список (по дате и/или психологу)
 */
router.get("/", async (req, res) => {
  try {
    const date = String(req.query.date || "").trim();
    const psychologistId = String(req.query.psychologistId || "").trim();

    const query = {};
    if (date) {
      const range = dayRangeTZ(date);
      if (!range) return res.status(400).json({ message: "Invalid date format. Use YYYY-MM-DD" });
      query.dateTime = { $gte: range.startUTC, $lt: range.endUTC };
    }

    if (psychologistId) {
      if (!isObjectIdLike(psychologistId)) {
        return res.status(400).json({ message: "Invalid psychologistId" });
      }
      query.psychologistId = psychologistId;
    }

    const items = await Appointment.find(query).sort({ dateTime: 1 }).lean();
    res.json({ ok: true, tz: TZ, date: date || null, psychologistId: psychologistId || null, items });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

/**
 * GET /api/appointment/:id
 * Получить одну запись (для клиента/психолога)
 */
router.get("/:id", auth, async (req, res) => {
  try {
    const appt = await Appointment.findById(req.params.id)
      .populate("userId", "name email phone")
      .populate("psychologistId", "name email phone")
      .lean();

    if (!appt) return res.status(404).json({ message: "Not found" });
    if (!canAccessAppointment(appt, req.user)) return res.status(403).json({ message: "Forbidden" });

    res.json({ ok: true, appointment: appt });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

/**
 * POST /api/appointment
 * Создание записи клиентом:
 * body: { date_time, format, issues, psychologist_id }
 *
 * ✅ Важно: тут делаем проверку занятости слота.
 */
router.post("/", auth, async (req, res) => {
  try {
    const { date_time, format, issues, psychologist_id } = req.body || {};

    if (!date_time) return res.status(400).json({ message: "date_time is required" });
    if (!format) return res.status(400).json({ message: "format is required" });

    if (!psychologist_id || !isObjectIdLike(String(psychologist_id))) {
      return res.status(400).json({ message: "psychologist_id is required" });
    }

    const formatLower = String(format).trim().toLowerCase();
    const normalizedFormat =
      formatLower === "онлайн" || formatLower === "online"
        ? "online"
        : formatLower === "офлайн" || formatLower === "offline"
        ? "offline"
        : "online";

    const normalizedIssues = Array.isArray(issues) ? issues : issues ? [String(issues)] : [];

    const dt = new Date(date_time);
    if (Number.isNaN(dt.getTime())) {
      return res.status(400).json({ message: "Invalid date_time" });
    }

    // ✅ Защита слота: проверка занятости у этого психолога на это время
    const already = await Appointment.findOne({
      psychologistId: String(psychologist_id),
      dateTime: dt,
      status: { $in: ["pending", "confirmed"] },
    })
      .select("_id")
      .lean();

    if (already) {
      return res.status(409).json({ message: "Slot already booked" });
    }

    const appointment = await Appointment.create({
      userId: req.user.id,
      psychologistId: String(psychologist_id),
      dateTime: dt,
      format: normalizedFormat,
      issues: normalizedIssues,
      status: "pending",
    });

    // roomName + jitsiLink
    appointment.roomName = appointment.roomName || `sezim-${appointment._id}`;
    appointment.jitsiLink = appointment.jitsiLink || `https://meet.jit.si/${appointment.roomName}`;
    await appointment.save();

    res.status(201).json({ ok: true, appointment });
  } catch (e) {
    if (e?.code === 11000) return res.status(409).json({ message: "Slot already booked" });
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

/**
 * PATCH /api/appointment/:id/cancel
 * Клиент отменяет свою запись -> статус cancelled
 */
router.patch("/:id/cancel", auth, async (req, res) => {
  try {
    const appt = await Appointment.findById(req.params.id);
    if (!appt) return res.status(404).json({ message: "Not found" });

    // только клиент-владелец записи
    if (appt.userId?.toString() !== req.user.id) {
      return res.status(403).json({ message: "Forbidden" });
    }

    if (!["pending", "confirmed"].includes(appt.status)) {
      return res.status(400).json({ message: "Cannot cancel this appointment" });
    }

    appt.status = "cancelled";
    await appt.save();

    res.json({ ok: true });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

/**
 * POST /api/appointment/:id/jitsi
 * Создать/вернуть ссылку Jitsi (психолог или участники встречи)
 */
router.post("/:id/jitsi", auth, async (req, res) => {
  try {
    const appt = await Appointment.findById(req.params.id);
    if (!appt) return res.status(404).json({ message: "Not found" });

    const allowed =
      appt.userId?.toString() === req.user.id ||
      appt.psychologistId?.toString() === req.user.id;

    if (!allowed) return res.status(403).json({ message: "Forbidden" });

    appt.roomName = appt.roomName || `sezim-${appt._id}`;
    appt.jitsiLink = appt.jitsiLink || `https://meet.jit.si/${appt.roomName}`;
    await appt.save();

    res.json({ ok: true, jitsiLink: appt.jitsiLink, roomName: appt.roomName });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

export default router;
