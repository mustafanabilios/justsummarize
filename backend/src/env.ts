export interface Env {
  LIMITS: KVNamespace;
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
}

/** An error whose `code` the app understands (see CloudErrorMapper in CloudContract.swift). */
export class ApiError extends Error {
  constructor(readonly status: number, readonly code: string) {
    super(code);
  }
}
