import express from 'express';
import mongoose from 'mongoose';
import auth from '../middleware/auth.js';
import Appointment from '../models/Appointment.js';
import ChatMessage from '../models/ChatMessage.js';
import User from '../models/User.js';

const router = express.Router();

async function getUserRole(userId) {
  const u = await User.findById(userId).select('role').lean();
  return u?.role || 'client';
}
router.get('/:appointmentId', auth, async (req, res) => {
  try {
    const { appointmentId } = req.params;
    if (!mongoose.isValidObjectId(appointmentId)) {
      return res.status(400).json({ message: 'Invalid appointmentId' });
    }

    const appt = await Appointment.findById(appointmentId).lean();
    if (!appt) return res.status(404).json({ message: 'Appointment not found' });

    const messages = await ChatMessage.find({ appointmentId })
      .sort({ createdAt: 1 })
      .lean();

    return res.json({
      ok: true,
      appointmentId,
      jitsiLink: appt.jitsiLink || null,
      roomName: appt.roomName || null,
      messages,
    });
  } catch (e) {
    console.error(e);
    return res.status(500).json({ message: 'Server error' });
  }
});

router.post('/:appointmentId', auth, async (req, res) => {
  try {
    const { appointmentId } = req.params;
    const { text } = req.body || {};

    if (!mongoose.isValidObjectId(appointmentId)) {
      return res.status(400).json({ message: 'Invalid appointmentId' });
    }
    const t = String(text || '').trim();
    if (!t) return res.status(400).json({ message: 'text is required' });

    const appt = await Appointment.findById(appointmentId).lean();
    if (!appt) return res.status(404).json({ message: 'Appointment not found' });

    const role = req.user.role || (await getUserRole(req.user.id));

    const msg = await ChatMessage.create({
      appointmentId,
      senderId: req.user.id,
      senderRole: role,
      text: t,
    });

    return res.status(201).json({ ok: true, message: msg });
  } catch (e) {
    console.error(e);
    return res.status(500).json({ message: 'Server error' });
  }
});

router.post('/:appointmentId/jitsi', auth, async (req, res) => {
  try {
    const { appointmentId } = req.params;
    if (!mongoose.isValidObjectId(appointmentId)) {
      return res.status(400).json({ message: 'Invalid appointmentId' });
    }

    const role = req.user.role || (await getUserRole(req.user.id));
    if (role !== 'psychologist' && role !== 'admin') {
      return res.status(403).json({ message: 'Only psychologist can create Jitsi link' });
    }

    const appt = await Appointment.findById(appointmentId);
    if (!appt) return res.status(404).json({ message: 'Appointment not found' });

    const room = appt.roomName || `sezim-${appt._id}`;
    appt.roomName = room;
    appt.jitsiLink = `https://meet.jit.si/${room}`;
    await appt.save();

    await ChatMessage.create({
      appointmentId,
      senderId: req.user.id,
      senderRole: role,
      text: `Бейнеқоңырау сілтемесі: ${appt.jitsiLink}`,
    });

    return res.json({ ok: true, jitsiLink: appt.jitsiLink, roomName: appt.roomName });
  } catch (e) {
    console.error(e);
    return res.status(500).json({ message: 'Server error' });
  }
});

export default router;