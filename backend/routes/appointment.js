import express from "express";
import Appointment from "../models/Appointment.js";
import Availability from "../models/Availability.js";
import { DateTime } from "luxon";
import auth from "../middleware/auth.js";

const router = express.Router();

const TZ = process.env.APP_TIME_ZONE || "Asia/Almaty";
const STEP_MIN = 60;

function isObjectIdLike(v) {
  return typeof v === "string" && /^[a-fA-F0-9]{24}$/.test(v);
}

function canAccessAppointment(appt, user) {
  const uid = user?.id?.toString();
  if (!uid) return false;

  const userId = appt.userId?.toString();
  const psyId = appt.psychologistId?.toString();
  return uid === userId || uid === psyId;
}

function dayRangeTZ(dateStr) {
  const startLocal = DateTime.fromISO(dateStr, { zone: TZ }).startOf("day");
  if (!startLocal.isValid) return null;

  const endLocal = startLocal.plus({ days: 1 });
  return {
    startUTC: startLocal.toUTC().toJSDate(),
    endUTC: endLocal.toUTC().toJSDate(),
  };
}

function hmToMinutes(hm) {
  const [h, m] = String(hm || "").split(":").map((x) => Number(x));
  if (!Number.isFinite(h) || !Number.isFinite(m)) return NaN;
  return h * 60 + m;
}

function minutesToHm(total) {
  const h = Math.floor(total / 60)
    .toString()
    .padStart(2, "0");
  const m = (total % 60).toString().padStart(2, "0");
  return `${h}:${m}`;
}

function normalizeFormat(value) {
  const formatLower = String(value || "")
    .trim()
    .toLowerCase();

  if (formatLower === "онлайн" || formatLower === "online") return "online";
  if (formatLower === "офлайн" || formatLower === "offline") return "offline";
  return "online";
}

function buildSlotsFromAvailability(dateStr, blocks) {
  const slots = [];

  for (const block of blocks) {
    const startMins = hmToMinutes(block.start);
    const endMins = hmToMinutes(block.end);
    if (!Number.isFinite(startMins) || !Number.isFinite(endMins) || startMins >= endMins) continue;

    for (let m = startMins; m + STEP_MIN <= endMins; m += STEP_MIN) {
      const hm = minutesToHm(m);
      const local = DateTime.fromISO(`${dateStr}T${hm}`, { zone: TZ });
      if (local.isValid) {
        slots.push({
          isoUtc: local.toUTC().toISO({ suppressMilliseconds: false }),
          hm,
          endHm: minutesToHm(m + STEP_MIN),
          format: block.format || "online",
          blockStart: block.start,
          blockEnd: block.end,
        });
      }
    }
  }

  return slots;
}

function isWithinAvailability(dateTimeUtc, dateKey, availability) {
  const local = DateTime.fromJSDate(dateTimeUtc, { zone: "utc" }).setZone(TZ);
  const localDateKey = local.toFormat("yyyy-MM-dd");
  if (localDateKey !== dateKey) return false;

  const localHm = local.toFormat("HH:mm");
  const localMinutes = hmToMinutes(localHm);
  const startMinutes = hmToMinutes(availability.start);
  const endMinutes = hmToMinutes(availability.end);

  if (!Number.isFinite(localMinutes) || !Number.isFinite(startMinutes) || !Number.isFinite(endMinutes)) {
    return false;
  }

  return localMinutes >= startMinutes && localMinutes + STEP_MIN <= endMinutes;
}

router.get("/availability/my", auth, async (req, res) => {
  try {
    const date = String(req.query.date || "").trim();

    const query = {
      psychologistId: req.user.id,
      isActive: true,
    };
    if (date) query.dateKey = date;

    const items = await Availability.find(query).sort({ dateKey: 1, start: 1 }).lean();
    res.json({ ok: true, tz: TZ, items });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

router.post("/availability", auth, async (req, res) => {
  try {
    const role = req.user?.role;
    if (role !== "psychologist" && role !== "admin") {
      return res.status(403).json({ message: "Only psychologist can edit availability" });
    }

    const dateKey = String(req.body?.dateKey || "").trim();
    const start = String(req.body?.start || "").trim();
    const end = String(req.body?.end || "").trim();
    const format = normalizeFormat(req.body?.format || "online");

    if (!/^\d{4}-\d{2}-\d{2}$/.test(dateKey)) {
      return res.status(400).json({ message: "dateKey is required (YYYY-MM-DD)" });
    }

    const startMins = hmToMinutes(start);
    const endMins = hmToMinutes(end);
    if (!Number.isFinite(startMins) || !Number.isFinite(endMins) || startMins >= endMins) {
      return res.status(400).json({ message: "Invalid start/end time" });
    }

    const created = await Availability.create({
      psychologistId: req.user.id,
      dateKey,
      start,
      end,
      format,
      isActive: true,
    });

    res.status(201).json({ ok: true, item: created });
  } catch (e) {
    if (e?.code === 11000) {
      return res.status(409).json({ message: "This availability slot already exists" });
    }
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

router.delete("/availability/:id", auth, async (req, res) => {
  try {
    const role = req.user?.role;
    if (role !== "psychologist" && role !== "admin") {
      return res.status(403).json({ message: "Only psychologist can edit availability" });
    }

    const item = await Availability.findById(req.params.id);
    if (!item) return res.status(404).json({ message: "Not found" });

    if (item.psychologistId?.toString() !== req.user.id && role !== "admin") {
      return res.status(403).json({ message: "Forbidden" });
    }

    await item.deleteOne();
    res.json({ ok: true });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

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

router.get("/mine", auth, async (req, res) => {
  try {
    const items = await Appointment.find({ userId: req.user.id })
      .populate("psychologistId", "name email phone city avatarUrl")
      .sort({ dateTime: -1 })
      .lean();

    res.json({ ok: true, items });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

router.get("/available", async (req, res) => {
  try {
    const date = String(req.query.date || "").trim();
    const psychologistId = String(req.query.psychologistId || "").trim();

    if (!date) return res.status(400).json({ message: "date is required (YYYY-MM-DD)" });
    if (!psychologistId || !isObjectIdLike(psychologistId)) {
      return res.status(400).json({ message: "psychologistId is required" });
    }

    const range = dayRangeTZ(date);
    if (!range) return res.status(400).json({ message: "Invalid date format. Use YYYY-MM-DD" });

    const blocks = await Availability.find({
      psychologistId,
      dateKey: date,
      isActive: true,
    })
      .select("start end format")
      .lean();

    if (!blocks.length) {
      return res.json({
        ok: true,
        tz: TZ,
        date,
        psychologistId,
        totalSlots: 0,
        busyCount: 0,
        available: [],
        availableLocal: [],
        times: [],
      });
    }

    const allSlots = buildSlotsFromAvailability(date, blocks);
    const allIso = allSlots.map((s) => s.isoUtc);

    const busyDocs = await Appointment.find({
      psychologistId,
      dateTime: { $gte: range.startUTC, $lt: range.endUTC },
      status: { $in: ["pending", "confirmed"] },
    })
      .select("dateTime")
      .lean();

    const busySet = new Set(busyDocs.map((a) => new Date(a.dateTime).toISOString()));

    const availableSlots = allSlots.filter((s) => !busySet.has(s.isoUtc));

    res.json({
      ok: true,
      tz: TZ,
      date,
      psychologistId,
      totalSlots: allIso.length,
      busyCount: busyDocs.length,
      available: availableSlots.map((s) => s.isoUtc),
      availableLocal: availableSlots.map((s) =>
        DateTime.fromISO(s.isoUtc, { zone: "utc" }).setZone(TZ).toFormat("dd.LL.yyyy HH:mm")
      ),
      times: availableSlots.map((s) => s.hm),
      slots: availableSlots.map((s) => ({
        isoUtc: s.isoUtc,
        start: s.hm,
        end: s.endHm,
        format: s.format,
        blockStart: s.blockStart,
        blockEnd: s.blockEnd,
        label: `${s.hm}-${s.endHm}`,
      })),
    });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

router.get("/", auth, async (req, res) => {
  try {
    if (req.user?.role !== "admin") {
      return res.status(403).json({ message: "Forbidden" });
    }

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

router.get("/:id", auth, async (req, res) => {
  try {
    const appt = await Appointment.findById(req.params.id)
      .populate("userId", "name email phone")
      .populate("psychologistId", "name email phone city avatarUrl")
      .lean();

    if (!appt) return res.status(404).json({ message: "Not found" });
    if (!canAccessAppointment(appt, req.user)) return res.status(403).json({ message: "Forbidden" });

    res.json({ ok: true, appointment: appt });
  } catch (e) {
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

router.post("/", auth, async (req, res) => {
  try {
    const { date_time, format, issues, psychologist_id } = req.body || {};

    if (!date_time) return res.status(400).json({ message: "date_time is required" });
    if (!format) return res.status(400).json({ message: "format is required" });

    if (!psychologist_id || !isObjectIdLike(String(psychologist_id))) {
      return res.status(400).json({ message: "psychologist_id is required" });
    }

    const normalizedFormat = normalizeFormat(format);
    const normalizedIssues = Array.isArray(issues) ? issues : issues ? [String(issues)] : [];

    const dt = new Date(date_time);
    if (Number.isNaN(dt.getTime())) {
      return res.status(400).json({ message: "Invalid date_time" });
    }

    const local = DateTime.fromJSDate(dt, { zone: "utc" }).setZone(TZ);
    const dateKey = local.toFormat("yyyy-MM-dd");

    const blocks = await Availability.find({
      psychologistId: String(psychologist_id),
      dateKey,
      format: normalizedFormat,
      isActive: true,
    }).lean();

    const allowedByAvailability = blocks.some((block) => isWithinAvailability(dt, dateKey, block));
    if (!allowedByAvailability) {
      return res.status(409).json({ message: "Slot is not available by psychologist schedule" });
    }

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

    appointment.roomName = appointment.roomName || `sezim-${appointment._id}`;
    appointment.jitsiLink = appointment.jitsiLink || `https://meet.jit.si/${appointment.roomName}`;
    await appointment.save();

    res.status(201).json({ ok: true, appointment });
  } catch (e) {
    if (e?.code === 11000) return res.status(409).json({ message: "Slot already booked" });
    res.status(500).json({ message: "Server error", error: e.message });
  }
});

router.patch("/:id/cancel", auth, async (req, res) => {
  try {
    const appt = await Appointment.findById(req.params.id);
    if (!appt) return res.status(404).json({ message: "Not found" });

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

router.post("/:id/jitsi", auth, async (req, res) => {
  try {
    const appt = await Appointment.findById(req.params.id);
    if (!appt) return res.status(404).json({ message: "Not found" });

    const allowed =
      appt.userId?.toString() === req.user.id || appt.psychologistId?.toString() === req.user.id;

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
