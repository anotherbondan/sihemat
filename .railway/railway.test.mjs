import assert from "node:assert/strict";
import test from "node:test";
import { createRailwayContext, project } from "railway/iac";
import definition from "./railway.ts";

test("participant topology keeps backing services private and startup fail-closed", async () => {
  const stack = await definition(createRailwayContext({ environment: "production" }), project);
  assert.equal(stack.resources.length, 5);
  const byName = Object.fromEntries(stack.resources.map((item) => [item.name, item]));
  assert.equal(byName.postgres.engine, "postgres");
  assert.equal(byName.redis.engine, "redis");
  for (const role of ["api", "worker", "beat"]) {
    const item = byName[role];
    assert.equal(item.build.builder, "DOCKERFILE");
    assert.deepEqual(item.deploy.multiRegionConfig,
      { "asia-southeast1-eqsg3a": { numReplicas: 1 } });
    assert.notEqual(item.deploy.sleepApplication, true);
    assert.equal(item.deploy.restartPolicyMaxRetries, 3);
    assert.equal(item.deploy.startCommand, "/opt/venv/bin/python -m app.launch");
    assert.equal(item.variables.SERVICE_ROLE.value, role);
    assert.equal(item.variables.APP_ENV.value, "participant");
    assert.equal(item.variables.AUTH_MODE.value, "firebase");
    assert.equal(item.variables.LLM_ADAPTER.value, "openrouter");
    assert.equal(item.variables.LLM_PROVIDER.value, "google-ai-studio");
    assert.equal(item.variables.LLM_PROVIDER_RETENTION_DAYS.value, "55");
    assert.equal(item.variables.LLM_BUDGET_USD, undefined);
    assert.equal(item.variables.LLM_OWNER_DAILY_USD, undefined);
    assert.equal(item.variables.LLM_REQUEST_CAP_USD, undefined);
    assert.equal(item.variables.LLM_FALLBACK_MODEL.value, "deepseek/deepseek-v4-flash");
    assert.equal(item.variables.LLM_FALLBACK_REVIEWED.value, "true");
    assert.deepEqual(item.variables.OPENROUTER_API_KEY,
      { type: "sharedReference", name: "OPENROUTER_API_KEY" });
    assert.equal(item.variables.PUSH_ADAPTER.value, "fcm");
    assert.deepEqual(item.variables.DATABASE_URL,
      { type: "reference", resource: "database.postgres", output: "DATABASE_URL" });
    assert.deepEqual(item.variables.REDIS_URL,
      { type: "reference", resource: "database.redis", output: "REDIS_URL" });
    assert.deepEqual(item.variables.FIREBASE_SERVICE_ACCOUNT_JSON,
      { type: "sharedReference", name: "FIREBASE_SERVICE_ACCOUNT_JSON" });
    assert.equal(item.networking, undefined);
    assert.equal(item.source, undefined);
  }
  assert.equal(byName.api.deploy.healthcheckPath, "/api/v1/health/ready");
  assert.deepEqual(byName.api.deploy.preDeployCommand, ["/opt/venv/bin/python -m app.migrate"]);
  for (const role of ["worker", "beat"]) {
    assert.deepEqual(byName[role].deploy.preDeployCommand,
      ["/opt/venv/bin/python -m app.launch check"]);
  }
});
