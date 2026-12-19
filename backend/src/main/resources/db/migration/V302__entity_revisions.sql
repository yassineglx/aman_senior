-- V302: LWW conflict revision snapshots (RF-2.6, AES-256-GCM encrypted, disjoint V300 range)
CREATE TABLE entity_revisions (
    id UUID NOT NULL,
    entity_type VARCHAR(24) NOT NULL CHECK (entity_type IN ('MEDICATION', 'APPOINTMENT')),
    entity_id UUID NOT NULL,
    senior_id UUID NOT NULL,
    version BIGINT NOT NULL,
    snapshot_json_enc TEXT NOT NULL,
    displaced_by UUID NOT NULL,
    reason VARCHAR(40) NOT NULL,
    effective_client_updated_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (id)
);

CREATE INDEX idx_entity_revisions_lookup ON entity_revisions (entity_type, entity_id, created_at DESC);
CREATE INDEX idx_entity_revisions_senior ON entity_revisions (senior_id, created_at DESC);
