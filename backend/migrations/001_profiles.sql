CREATE TABLE account_profiles (
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL CHECK (length(owner_uid) > 0),
    timezone TEXT NOT NULL,
    financial_revision BIGINT NOT NULL DEFAULT 0 CHECK (financial_revision >= 0),
    onboarding_complete BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (firebase_project_id, owner_uid)
);
