ALTER TABLE account_profiles
    ADD COLUMN opening_balance NUMERIC(20,2),
    ADD COLUMN opening_at TIMESTAMPTZ,
    ADD COLUMN safe_balance NUMERIC(20,2) CHECK (safe_balance >= 0),
    ADD CONSTRAINT opening_pair CHECK ((opening_balance IS NULL) = (opening_at IS NULL));

CREATE TABLE ledger_transactions (
    id UUID PRIMARY KEY,
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    amount NUMERIC(20,2) NOT NULL CHECK (amount > 0),
    kind TEXT NOT NULL CHECK (kind IN ('income', 'expense')),
    occurred_at TIMESTAMPTZ NOT NULL,
    category VARCHAR(80),
    note VARCHAR(500),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMPTZ,
    FOREIGN KEY (firebase_project_id, owner_uid)
        REFERENCES account_profiles(firebase_project_id, owner_uid)
);
CREATE INDEX ledger_owner_time ON ledger_transactions
    (firebase_project_id, owner_uid, occurred_at DESC, id DESC) WHERE deleted_at IS NULL;

CREATE TABLE financial_receipts (
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    operation_key VARCHAR(128) NOT NULL,
    operation TEXT NOT NULL,
    body_hash TEXT NOT NULL,
    result JSONB NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (firebase_project_id, owner_uid, operation_key),
    FOREIGN KEY (firebase_project_id, owner_uid)
        REFERENCES account_profiles(firebase_project_id, owner_uid)
);
