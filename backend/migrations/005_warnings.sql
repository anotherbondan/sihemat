ALTER TABLE account_profiles
    ADD COLUMN warning_preferences JSONB NOT NULL DEFAULT '{"enabled_types":["CURRENT_BELOW_SAFE","FORECAST_BELOW_SAFE","CASHFLOW_DETERIORATED"],"push_opt_in":false}'::jsonb;

CREATE TABLE warning_episodes (
    id UUID PRIMARY KEY,
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    rule VARCHAR(64) NOT NULL,
    status VARCHAR(16) NOT NULL CHECK (status IN ('active','resolved')),
    first_detected_at TIMESTAMPTZ NOT NULL,
    last_detected_at TIMESTAMPTZ NOT NULL,
    resolved_at TIMESTAMPTZ,
    financial_revision BIGINT NOT NULL CHECK (financial_revision >= 0),
    details JSONB NOT NULL,
    basis JSONB NOT NULL,
    FOREIGN KEY (firebase_project_id, owner_uid)
        REFERENCES account_profiles(firebase_project_id, owner_uid)
);
CREATE UNIQUE INDEX warning_active_owner_rule
    ON warning_episodes(firebase_project_id, owner_uid, rule) WHERE status = 'active';
CREATE INDEX warning_owner_time ON warning_episodes(firebase_project_id, owner_uid, last_detected_at DESC);

CREATE TABLE warning_outbox (
    id UUID PRIMARY KEY,
    episode_id UUID NOT NULL REFERENCES warning_episodes(id),
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    status VARCHAR(16) NOT NULL CHECK (status IN ('pending','claimed','sent','cancelled')),
    not_before TIMESTAMPTZ NOT NULL,
    attempts INTEGER NOT NULL DEFAULT 0 CHECK (attempts >= 0),
    claimed_until TIMESTAMPTZ,
    last_error VARCHAR(500),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    sent_at TIMESTAMPTZ,
    FOREIGN KEY (firebase_project_id, owner_uid)
        REFERENCES account_profiles(firebase_project_id, owner_uid),
    UNIQUE (episode_id)
);
CREATE INDEX warning_outbox_due ON warning_outbox(status, not_before);
