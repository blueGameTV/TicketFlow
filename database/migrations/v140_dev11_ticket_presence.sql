-- TicketFlow v1.4.0 / DEV11 — présence temporaire des onglets
-- Migration additive, relançable en recette.
CREATE TABLE IF NOT EXISTS ticket_view_presence (
    ticket_id BIGINT UNSIGNED NOT NULL,
    user_id INT UNSIGNED NOT NULL,
    tab_token CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    last_seen_at DATETIME(6) NOT NULL,
    PRIMARY KEY (ticket_id, user_id, tab_token),
    KEY idx_ticket_presence_seen (ticket_id, last_seen_at),
    CONSTRAINT fk_ticket_presence_ticket FOREIGN KEY (ticket_id) REFERENCES tickets(id) ON DELETE CASCADE,
    CONSTRAINT fk_ticket_presence_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
