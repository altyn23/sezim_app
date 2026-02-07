import mongoose from 'mongoose';

const chatMessageSchema = new mongoose.Schema(
  {
    appointmentId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Appointment',
      required: true,
      index: true,
    },
    senderId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    senderRole: {
      type: String,
      enum: ['client', 'psychologist', 'admin'],
      default: 'client',
    },
    text: { type: String, required: true, trim: true },
  },
  { timestamps: true }
);

export default mongoose.model('ChatMessage', chatMessageSchema);