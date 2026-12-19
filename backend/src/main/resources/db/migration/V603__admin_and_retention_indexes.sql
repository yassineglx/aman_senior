-- V603: Indexes for exponential delivery retries, privacy-blind admin audit queries, and 365-day CNDP retention purge
CREATE INDEX idx_notifications_retry ON notifications (delivery_status, next_retry_at);
CREATE INDEX idx_notifications_created_at ON notifications (created_at);
CREATE INDEX idx_audit_logs_action_created ON audit_logs (action, created_at DESC);
CREATE INDEX idx_outbound_fallbacks_created_at ON outbound_fallback_messages (created_at);
