--liquibase formatted sql

--changeset ai-agent:0001-users splitStatements:false
-- PostgreSQL extension for UUID and encryption functions
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- users table
CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  handle TEXT NOT NULL UNIQUE,
  display_name TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Table and column comments
COMMENT ON TABLE users IS 'Basic profile for AI Agent users (agents/humans)';
COMMENT ON COLUMN users.id IS 'Permanent user identifier (UUID)';
COMMENT ON COLUMN users.handle IS 'Human-readable unique handle (e.g., @minyoung, @mac)';
COMMENT ON COLUMN users.display_name IS 'Display name';
COMMENT ON COLUMN users.created_at IS 'Record creation timestamp (UTC)';
COMMENT ON COLUMN users.updated_at IS 'Last update timestamp (UTC)';

-- Trigger for automatic updated_at timestamp
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $func$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$func$ LANGUAGE plpgsql;

CREATE TRIGGER users_set_updated_at
BEFORE UPDATE ON users
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

-- Optional index: Uncomment for case-insensitive unique handle
-- CREATE UNIQUE INDEX users_handle_ci_uniq ON users (LOWER(handle));

-- Rollback statements
-- rollback DROP TRIGGER IF EXISTS users_set_updated_at ON users;
-- rollback DROP FUNCTION IF EXISTS set_updated_at();
-- rollback DROP TABLE IF EXISTS users;

--changeset ai-agent:0002-relationships
-- One-way (Agent -> Human) relationship table
CREATE TABLE relationships (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  agent_id            UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  human_id            UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  affinity            REAL NOT NULL DEFAULT 0.0,
  last_interaction_at TIMESTAMPTZ,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT relationships_agent_human_uniq UNIQUE (agent_id, human_id),
  CONSTRAINT relationships_no_self CHECK (agent_id <> human_id),
  CONSTRAINT relationships_affinity_range CHECK (affinity BETWEEN -1.0 AND 1.0)
);

-- Table and column comments
COMMENT ON TABLE relationships IS 'One-way relationship (Agent -> Human) between agent and human users';
COMMENT ON COLUMN relationships.id IS 'Relationship identifier (UUID)';
COMMENT ON COLUMN relationships.agent_id IS 'Always the agent user id';
COMMENT ON COLUMN relationships.human_id IS 'Always the human user id';
COMMENT ON COLUMN relationships.affinity IS 'Affinity score [-1.0, 1.0]';
COMMENT ON COLUMN relationships.last_interaction_at IS 'Last interaction timestamp (UTC)';
COMMENT ON COLUMN relationships.created_at IS 'Record creation timestamp (UTC)';
COMMENT ON COLUMN relationships.updated_at IS 'Last update timestamp (UTC)';

-- Indexes for queries
CREATE INDEX relationships_agent_human_idx ON relationships (agent_id, human_id);
CREATE INDEX relationships_last_interaction_idx ON relationships (agent_id, last_interaction_at DESC);

-- Trigger for automatic updated_at timestamp (reuses set_updated_at function from users table)
CREATE TRIGGER relationships_set_updated_at
BEFORE UPDATE ON relationships
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

-- Rollback statements
-- rollback DROP TRIGGER IF EXISTS relationships_set_updated_at ON relationships;
-- rollback DROP TABLE IF EXISTS relationships;

--changeset ai-agent:0003-replies
-- Table for storing messages (replies) sent by agents to external channels
CREATE TABLE replies (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  author_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, -- Author (usually agent)
  to_user_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE, -- Recipient (human user)

  body            TEXT NOT NULL,        -- Message body
  source          TEXT NOT NULL,        -- Channel type: 'instagram' | 'thread' | 'x' | ...
  channel_id      TEXT,                 -- Channel/thread identifier
  in_reply_to     TEXT,                 -- Original platform message id/timestamp
  external_msg_id TEXT,                 -- External id for sent message

  status          TEXT NOT NULL DEFAULT 'draft'
                  CHECK (status IN ('draft','queued','sent','error')),

  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),  -- Creation timestamp (UTC)
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),  -- Update timestamp (UTC)
  sent_at         TIMESTAMPTZ                           -- Actual sent timestamp (UTC)
);

-- Table and column comments
COMMENT ON TABLE replies IS 'Reply/message records sent by agents to external channels';
COMMENT ON COLUMN replies.id IS 'Reply record identifier (UUID)';
COMMENT ON COLUMN replies.author_id IS 'Author (usually agent, users.id)';
COMMENT ON COLUMN replies.to_user_id IS 'Recipient user id';
COMMENT ON COLUMN replies.body IS 'Message body to be sent';
COMMENT ON COLUMN replies.source IS 'Message source/channel type (instagram/thread/x, etc.)';
COMMENT ON COLUMN replies.channel_id IS 'Platform channel/thread identifier';
COMMENT ON COLUMN replies.in_reply_to IS 'Original platform message id or timestamp';
COMMENT ON COLUMN replies.external_msg_id IS 'External id for sent message';
COMMENT ON COLUMN replies.status IS 'Send status (draft/queued/sent/error)';
COMMENT ON COLUMN replies.created_at IS 'Record creation timestamp (UTC)';
COMMENT ON COLUMN replies.updated_at IS 'Last update timestamp (UTC)';
COMMENT ON COLUMN replies.sent_at IS 'External sent timestamp (UTC)';

-- Indexes for queries and operations
CREATE INDEX replies_author_to_idx ON replies (author_id, to_user_id);
CREATE INDEX replies_source_channel_idx ON replies (source, channel_id);
-- Outbox pattern for queuing/sending worker
CREATE INDEX replies_outbox_idx ON replies (status, created_at);

-- Trigger for automatic updated_at timestamp (reuses set_updated_at function from users table)
CREATE TRIGGER replies_set_updated_at
BEFORE UPDATE ON replies
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

-- Rollback statements
-- rollback DROP TRIGGER IF EXISTS replies_set_updated_at ON replies;
-- rollback DROP INDEX IF EXISTS replies_outbox_idx;
-- rollback DROP INDEX IF EXISTS replies_source_channel_idx;
-- rollback DROP INDEX IF EXISTS replies_author_to_idx;
-- rollback DROP TABLE IF EXISTS replies;
