import { member } from "@/lib/route";
import { startMoment } from "@/lib/service";

export const POST = member((s, input) => startMoment(s, input));
