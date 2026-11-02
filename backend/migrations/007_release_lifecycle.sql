-- Provider accounting contains identifiers and exact costs, never prompt payloads.
CREATE TABLE provider_budget (
    scope TEXT PRIMARY KEY,
    disabled BOOLEAN NOT NULL DEFAULT FALSE,
    retired_spend NUMERIC(30,12) NOT NULL DEFAULT 0 CHECK (retired_spend >= 0)
);
INSERT INTO provider_budget(scope) VALUES ('openrouter');
CREATE TABLE provider_reservations (
    id UUID PRIMARY KEY,
    scope TEXT NOT NULL REFERENCES provider_budget(scope),
    owner_hash TEXT NOT NULL,
    reserved_on DATE NOT NULL,
    maximum NUMERIC(30,12) NOT NULL CHECK (maximum > 0),
    actual NUMERIC(30,12) CHECK (actual >= 0),
    state TEXT NOT NULL CHECK (state IN ('reserved','uncertain','settled')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMPTZ NOT NULL,
    settled_at TIMESTAMPTZ
);
CREATE INDEX reservation_owner_day ON provider_reservations(owner_hash,reserved_on);
CREATE TABLE account_deletions (
    owner_hash TEXT PRIMARY KEY,
    requested_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    identity_project TEXT,
    identity_uid TEXT,
    identity_removed_at TIMESTAMPTZ,
    CHECK ((identity_project IS NULL) = (identity_uid IS NULL))
);
CREATE TABLE participant_consents (
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    notice_version TEXT NOT NULL,
    accepted_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(firebase_project_id,owner_uid,notice_version),
    FOREIGN KEY(firebase_project_id,owner_uid) REFERENCES account_profiles(firebase_project_id,owner_uid)
);
CREATE TABLE study_lifecycle (
    firebase_project_id TEXT PRIMARY KEY,
    research_completed_at TIMESTAMPTZ NOT NULL,
    purge_after TIMESTAMPTZ NOT NULL
);
