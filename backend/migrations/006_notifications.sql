ALTER TABLE warning_episodes ADD CONSTRAINT warning_owner_identity UNIQUE(id,firebase_project_id,owner_uid);
CREATE TABLE warning_preferences (
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    revision BIGINT NOT NULL CHECK (revision > 0),
    push_enabled BOOLEAN NOT NULL,
    enabled_types TEXT[] NOT NULL,
    PRIMARY KEY(firebase_project_id,owner_uid),
    FOREIGN KEY(firebase_project_id,owner_uid) REFERENCES account_profiles(firebase_project_id,owner_uid)
);
CREATE TABLE push_devices (
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    id UUID NOT NULL,
    revision BIGINT NOT NULL CHECK (revision > 0),
    permission TEXT NOT NULL CHECK(permission IN ('unknown','denied','revoked','permitted')),
    token TEXT,
    token_hash TEXT UNIQUE,
    updated_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY(firebase_project_id,owner_uid,id),
    FOREIGN KEY(firebase_project_id,owner_uid) REFERENCES account_profiles(firebase_project_id,owner_uid),
    CHECK ((permission='permitted' AND token IS NOT NULL AND token_hash IS NOT NULL)
        OR (token IS NULL AND token_hash IS NULL))
);
CREATE TABLE push_outbox (
    id UUID PRIMARY KEY,
    warning_id UUID NOT NULL UNIQUE,
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    rule TEXT NOT NULL,
    financial_revision BIGINT NOT NULL,
    state TEXT NOT NULL CHECK(state IN ('pending','claimed','cancelled','simulated','sent','uncertain')),
    available_at TIMESTAMPTZ NOT NULL,
    attempted_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    FOREIGN KEY(firebase_project_id,owner_uid) REFERENCES account_profiles(firebase_project_id,owner_uid),
    FOREIGN KEY(warning_id,firebase_project_id,owner_uid) REFERENCES warning_episodes(id,firebase_project_id,owner_uid)
);
CREATE INDEX push_pending ON push_outbox(available_at,id) WHERE state='pending';
CREATE INDEX push_cooldown ON push_outbox(firebase_project_id,owner_uid,rule,attempted_at);
CREATE TABLE warning_daily_runs (
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    evaluated_on DATE NOT NULL,
    PRIMARY KEY(firebase_project_id,owner_uid),
    FOREIGN KEY(firebase_project_id,owner_uid) REFERENCES account_profiles(firebase_project_id,owner_uid)
);
