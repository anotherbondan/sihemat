CREATE TABLE confirmed_schedules (
    id UUID PRIMARY KEY,
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (firebase_project_id, owner_uid) REFERENCES account_profiles(firebase_project_id, owner_uid),
    UNIQUE (id, firebase_project_id, owner_uid)
);
CREATE TABLE schedule_versions (
    schedule_id UUID NOT NULL REFERENCES confirmed_schedules(id),
    effective_from DATE NOT NULL,
    effective_until DATE,
    rule JSONB NOT NULL,
    PRIMARY KEY (schedule_id, effective_from),
    CHECK (effective_until IS NULL OR effective_until >= effective_from)
);
CREATE TABLE occurrence_resolutions (
    schedule_id UUID NOT NULL REFERENCES confirmed_schedules(id),
    occurrence_on DATE NOT NULL,
    due_on DATE NOT NULL,
    closed BOOLEAN NOT NULL DEFAULT FALSE,
    reason VARCHAR(500) NOT NULL,
    PRIMARY KEY (schedule_id, occurrence_on)
);
CREATE TABLE occurrence_allocations (
    transaction_id UUID NOT NULL REFERENCES ledger_transactions(id),
    schedule_id UUID NOT NULL REFERENCES confirmed_schedules(id),
    occurrence_on DATE NOT NULL,
    amount NUMERIC(20,2) NOT NULL CHECK (amount > 0),
    PRIMARY KEY (transaction_id, schedule_id, occurrence_on)
);
CREATE TABLE planning_status (
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    kind TEXT NOT NULL CHECK (kind IN ('income','expense')),
    confirmed_through DATE NOT NULL,
    no_known_schedules BOOLEAN NOT NULL,
    unknown_details VARCHAR(500),
    PRIMARY KEY (firebase_project_id, owner_uid, kind),
    FOREIGN KEY (firebase_project_id, owner_uid) REFERENCES account_profiles(firebase_project_id, owner_uid)
);
CREATE INDEX schedules_owner ON confirmed_schedules(firebase_project_id, owner_uid, id);
