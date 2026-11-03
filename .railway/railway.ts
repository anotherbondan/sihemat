import {
  defineRailway, postgres, project, redis, service,
  type IntentServiceConfig,
} from "railway/iac";

// Dedicated HEBAT project only. Inspect the remote plan before applying:
// omitted resources in an existing project can be removed by IaC.
export default defineRailway((ctx) => {
  const region = "asia-southeast1-eqsg3a";
  const db = postgres("postgres", { region });
  const queue = redis("redis", { region });
  const common: IntentServiceConfig = {
    // Source intentionally omitted: upload this checkout from repository root.
    // This avoids requiring a GitHub app connection or automatic branch deploys.
    build: { builder: "DOCKERFILE", dockerfilePath: "Dockerfile" },
    start: "/opt/venv/bin/python -m app.launch",
    regions: { [region]: 1 },
    deploy: {
      // Railway normalizes the defaults (Serverless off / On Failure) to
      // omission. Restating them causes perpetual null-to-default plan diffs.
      restartPolicyMaxRetries: 3,
      overlapSeconds: 0,
      drainingSeconds: 30,
    },
    env: {
      APP_ENV: "participant",
      APP_TIMEZONE: "Asia/Jakarta",
      AUTH_MODE: "firebase",
      DATABASE_SCHEMA: "public",
      DATABASE_URL: db.env.DATABASE_URL,
      REDIS_URL: queue.env.REDIS_URL,
      FIREBASE_PROJECT_ID: ctx.shared.FIREBASE_PROJECT_ID,
      FIREBASE_ALLOWED_UIDS: ctx.shared.FIREBASE_ALLOWED_UIDS,
      FIREBASE_SERVICE_ACCOUNT_JSON: ctx.shared.FIREBASE_SERVICE_ACCOUNT_JSON,
      STUDY_NOTICE_VERSION: ctx.shared.STUDY_NOTICE_VERSION,
      STUDY_NOTICE: ctx.shared.STUDY_NOTICE,
      STUDY_CONTACT: ctx.shared.STUDY_CONTACT,
      STUDY_MATERIAL_RETENTION: ctx.shared.STUDY_MATERIAL_RETENTION,
      LLM_ADAPTER: "openrouter",
      OPENROUTER_API_KEY: ctx.shared.OPENROUTER_API_KEY,
      LLM_PRIMARY_MODEL: "google/gemini-2.5-flash-lite",
      LLM_PROVIDER: "google-ai-studio",
      LLM_PROVIDER_RESPONSE_NAME: "Google AI Studio",
      LLM_PROVIDER_RETENTION_DAYS: "55",
      LLM_CONTEXT_TOKENS: "1048576",
      LLM_INPUT_USD_PER_TOKEN: "0.0000001",
      LLM_OUTPUT_USD_PER_TOKEN: "0.0000004",
      LLM_MAX_OUTPUT_TOKENS: "2048",
      LLM_TIMEOUT_SECONDS: "10",
      LLM_PRIVACY_REVIEWED: "true",
      LLM_RATES_REVIEWED: "true",
      LLM_FALLBACK_MODEL: "deepseek/deepseek-v4-flash",
      LLM_FALLBACK_REVIEWED: "true",
      LLM_FALLBACK_CONTEXT_TOKENS: "1048576",
      LLM_FALLBACK_INPUT_USD_PER_TOKEN: "0.00000009",
      LLM_FALLBACK_OUTPUT_USD_PER_TOKEN: "0.00000018",
      STT_ADAPTER: "fake",
      PUSH_ADAPTER: "fcm",
    },
  };
  const api = service("api", {
    ...common,
    env: { ...common.env, SERVICE_ROLE: "api", PORT: "8000" },
    preDeploy: "/opt/venv/bin/python -m app.migrate",
    healthcheck: "/api/v1/health/ready",
    healthcheckTimeout: 120,
  });
  const worker = service("worker", {
    ...common,
    env: { ...common.env, SERVICE_ROLE: "worker" },
    preDeploy: "/opt/venv/bin/python -m app.launch check",
  });
  // Stop the existing Beat deployment before uploading a replacement. One replica
  // and zero overlapSeconds alone do not guarantee zero overlap during startup.
  const beat = service("beat", {
    ...common,
    env: { ...common.env, SERVICE_ROLE: "beat" },
    preDeploy: "/opt/venv/bin/python -m app.launch check",
  });
  // Public domain is generated for API only after a successful first deployment.
  return project("hebat-uat", { resources: [db, queue, api, worker, beat] });
});
