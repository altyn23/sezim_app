import mongoose from "mongoose";

const { Schema } = mongoose;

const appointmentSchema = new Schema(
  {
    // кто записался (клиент)
    userId: { type: Schema.Types.ObjectId, ref: "User", required: true },

    // к кому записались (психолог)
    psychologistId: { type: Schema.Types.ObjectId, ref: "User", required: true },

    dateTime: { type: Date, required: true, index: true },

    format: { type: String, enum: ["online", "offline"], default: "online" },

    issues: [{ type: String }],

    status: {
      type: String,
      enum: ["pending", "confirmed", "cancelled", "done"],
      default: "pending",
      index: true,
    },

    // Jitsi
    roomName: { type: String },
    jitsiLink: { type: String },
  },
  { timestamps: true }
);

// ✅ защита от двойного бронирования одного и того же времени у одного психолога
appointmentSchema.index(
  { psychologistId: 1, dateTime: 1 },
  { unique: true, partialFilterExpression: { status: { $in: ["pending", "confirmed"] } } }
);

const Appointment = mongoose.models.Appointment || mongoose.model("Appointment", appointmentSchema);

export default Appointment;
