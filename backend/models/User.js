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
    passwordResetCodeHash: { type: String },
    passwordResetExpiresAt: { type: Date },
    passwordChangedAt: { type: Date },

    role: {
      type: String,
      enum: ['client', 'psychologist', 'admin'],
      default: 'client',
      index: true,
    },

    phone: String,
    city: String,
    avatarUrl: String,
    specialty: { type: String, default: '' },
    experienceYears: { type: Number, default: 0 },
    about: { type: String, default: '' },
    certificates: [{ type: String }],
  },
  { timestamps: true }
);

export default mongoose.models.User || mongoose.model('User', userSchema);
