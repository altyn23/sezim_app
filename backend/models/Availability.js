import mongoose from "mongoose";

const { Schema } = mongoose;

const availabilitySchema = new Schema(
  {
    psychologistId: { type: Schema.Types.ObjectId, ref: "User", required: true, index: true },
    dateKey: { type: String, required: true, index: true }, // YYYY-MM-DD in Asia/Qyzylorda
    start: { type: String, required: true }, // HH:mm
    end: { type: String, required: true }, // HH:mm
    format: { type: String, enum: ["online", "offline"], default: "online" },
    isActive: { type: Boolean, default: true },
  },
  { timestamps: true }
);

availabilitySchema.index(
  { psychologistId: 1, dateKey: 1, start: 1, end: 1, format: 1 },
  { unique: true }
);

const Availability =
  mongoose.models.Availability || mongoose.model("Availability", availabilitySchema);

export default Availability;
