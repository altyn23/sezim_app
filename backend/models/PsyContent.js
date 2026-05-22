import mongoose from "mongoose";

const { Schema } = mongoose;

const psyContentSchema = new Schema(
  {
    psychologistId: {
      type: Schema.Types.ObjectId,
      ref: "User",
      required: true,
      index: true,
    },
    psychologistName: {
      type: String,
      default: "",
      trim: true,
    },
    type: {
      type: String,
      enum: ["tip", "day_message", "video"],
      required: true,
      index: true,
    },
    title: {
      type: String,
      required: true,
      trim: true,
      maxlength: 200,
    },
    text: {
      type: String,
      default: "",
      trim: true,
      maxlength: 5000,
    },
    videoUrl: {
      type: String,
      default: "",
      trim: true,
    },
    videoOriginalName: {
      type: String,
      default: "",
      trim: true,
    },
  },
  { timestamps: true }
);

psyContentSchema.index({ type: 1, createdAt: -1 });

const PsyContent =
  mongoose.models.PsyContent || mongoose.model("PsyContent", psyContentSchema);

export default PsyContent;
