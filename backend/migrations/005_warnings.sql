CREATE TABLE warning_episodes (
    id UUID PRIMARY KEY,
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    rule TEXT NOT NULL CHECK (rule IN ('CURRENT_BELOW_SAFE','FORECAST_BELOW_SAFE','CASHFLOW_DETERIORATED')),
    opened_at TIMESTAMPTZ NOT NULL,
    evaluated_at TIMESTAMPTZ NOT NULL,
    resolved_at TIMESTAMPTZ,
    financial_revision BIGINT NOT NULL,
    evaluation_status TEXT NOT NULL CHECK (evaluation_status IN ('complete','needs_review')),
    basis JSONB NOT NULL,
    comparison JSONB,
    FOREIGN KEY (firebase_project_id,owner_uid) REFERENCES account_profiles(firebase_project_id,owner_uid)
);
CREATE UNIQUE INDEX warning_active_episode ON warning_episodes(firebase_project_id,owner_uid,rule)
    WHERE resolved_at IS NULL;
CREATE INDEX warning_owner_history ON warning_episodes(firebase_project_id,owner_uid,opened_at);
