import mongoose from 'mongoose';

const userSchema = new mongoose.Schema(
  {
    name: { type: String, trim: true },

    email: {
      type: String,
      required: true,
      unique: true,
      lowercase: true,
      trim: true,
      index: true,
    },

    passwordHash: { type: String, required: true },

    role: {
      type: String,
      enum: ['client', 'psychologist', 'admin'],
      default: 'client',
      index: true,
    },

    phone: String,
    city: String,
    avatarUrl: String,
  },
  { timestamps: true }
);

export default mongoose.models.User || mongoose.model('User', userSchema);