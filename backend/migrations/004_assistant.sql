ALTER TABLE ledger_transactions
    ADD COLUMN income_source VARCHAR(120),
    ADD COLUMN essentiality TEXT CHECK (essentiality IN ('mandatory','flexible','unspecified'));

CREATE TABLE assistant_conversations (
    id UUID PRIMARY KEY,
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    title VARCHAR(80) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMPTZ,
    UNIQUE (id, firebase_project_id, owner_uid),
    FOREIGN KEY (firebase_project_id,owner_uid) REFERENCES account_profiles(firebase_project_id,owner_uid)
);
CREATE INDEX conversations_owner ON assistant_conversations(firebase_project_id,owner_uid,id)
    WHERE deleted_at IS NULL;

CREATE TABLE assistant_messages (
    id UUID PRIMARY KEY,
    position BIGINT GENERATED ALWAYS AS IDENTITY UNIQUE,
    conversation_id UUID NOT NULL,
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    role TEXT NOT NULL CHECK (role IN ('user','assistant')),
    content VARCHAR(4000) NOT NULL,
    state TEXT NOT NULL CHECK (state IN ('processing','ready','unavailable')),
    reference_at TIMESTAMPTZ NOT NULL,
    base_financial_revision BIGINT NOT NULL,
    insight JSONB,
    provider_metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    FOREIGN KEY (conversation_id,firebase_project_id,owner_uid)
        REFERENCES assistant_conversations(id,firebase_project_id,owner_uid)
);
CREATE INDEX messages_owner ON assistant_messages(firebase_project_id,owner_uid,conversation_id,position DESC);

CREATE TABLE transaction_drafts (
    id UUID PRIMARY KEY,
    conversation_id UUID NOT NULL,
    message_id UUID NOT NULL REFERENCES assistant_messages(id),
    firebase_project_id TEXT NOT NULL,
    owner_uid VARCHAR(128) NOT NULL,
    proposal JSONB NOT NULL,
    occurred_at TIMESTAMPTZ,
    time_source TEXT NOT NULL,
    draft_version INTEGER NOT NULL DEFAULT 1 CHECK (draft_version > 0),
    base_financial_revision BIGINT NOT NULL,
    reference_at TIMESTAMPTZ NOT NULL,
    timezone TEXT NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    reviewed BOOLEAN NOT NULL DEFAULT FALSE,
    confirmed_transaction_id UUID UNIQUE REFERENCES ledger_transactions(id),
    FOREIGN KEY (conversation_id,firebase_project_id,owner_uid)
        REFERENCES assistant_conversations(id,firebase_project_id,owner_uid)
);
CREATE INDEX drafts_owner ON transaction_drafts(firebase_project_id,owner_uid,conversation_id,id);
