export interface Env {
  LIMITS: KVNamespace;
  DESK: DurableObjectNamespace;
  /** Workers AI: everything people send us is processed here (free daily allowance, not used for training). */
  AI?: { run(model: string, input: unknown): Promise<any> };
  WORKERS_AI_MODEL?: string;
  /** "gemini" lets public material (news, topic briefs) use Gemini's free service outside the EEA, UK and Switzerland. */
  PUBLIC_PROVIDER?: string;
  GEMINI_BEST_MODELS?: string;
  /** How long a slow model has before the next one starts beside it. */
  HEDGE_MS?: string;
  GEMINI_TTS_MODEL?: string;
  /** The part of Workers AI's free allowance (10,000 neurons a day) that briefs and news may use. */
  PUBLIC_NEURONS_DAILY?: string;
  /** How many bulletins are made each morning before anyone asks. */
  WARM_UP?: string;
  BRIEF_DAILY?: string;
  BRIEFS_ENABLED?: string;
  PROVIDER?: string;
  GEMINI_API_KEY?: string;
  GEMINI_MODEL?: string;
  OPENAI_BASE_URL?: string;
  OPENAI_API_KEY?: string;
  OPENAI_MODEL?: string;
  REVENUECAT_API_KEY?: string;
  YOUTUBE_ENABLED?: string;
  TRANSCRIPT_PROVIDER_URL?: string;
  TRANSCRIPT_PROVIDER_KEY?: string;
  FREE_DAILY?: string;
  PRO_DAILY?: string;
  FREE_ASK_DAILY?: string;
  PRO_ASK_DAILY?: string;
  IP_DAILY?: string;
  GLOBAL_DAILY?: string;
  SUPPORT_EMAIL?: string;
  /** The developer's site, with this app's privacy and support pages. Empty = they are served from here. */
  SITE_URL?: string;
  /** How long the better free models may think before they write: "low", "medium", "high"; empty = their own choice. */
  GEMINI_THINKING?: string;
  /** The good writers of briefs, in order. They write a second edition after the small model's. */
  GEMINI_LIVE_MODELS?: string;
  /** The same for the small model; empty = "minimal". */
  GEMINI_LITE_THINKING?: string;
  /** How freely the small model picks its words; empty = its own choice. */
  GEMINI_LITE_TEMPERATURE?: string;
}

/** An error whose `code` the app understands (see CloudErrorMapper in CloudContract.swift). */
export class ApiError extends Error {
  /** @param upstream what the service behind us answered, for the logs and the deploy check; never any content. */
  constructor(readonly status: number, readonly code: string, readonly upstream?: string) {
    super(code);
  }
}
