resource "google_compute_security_policy" "main" {
  name        = var.policy_name
  description = "OWASP Top 10 WAF + rate limiting for the platform API"
  project     = var.project_id

  # ── OWASP Top 10 rules (priorities 1000–1004) ────────────────────────────────
  # Sensitivity 1 = lowest false-positive rate. Increase to 2–4 incrementally
  # only after reviewing Cloud Armor deny logs for a full week at each level.

  rule {
    action      = "deny(403)"
    priority    = 1000
    description = "Block SQL injection (OWASP A03)"
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('sqli-v33-stable', {'sensitivity': 1})"
      }
    }
  }

  rule {
    action      = "deny(403)"
    priority    = 1001
    description = "Block cross-site scripting (OWASP A03)"
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('xss-v33-stable', {'sensitivity': 1})"
      }
    }
  }

  rule {
    action      = "deny(403)"
    priority    = 1002
    description = "Block local file inclusion (OWASP A05)"
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('lfi-v33-stable', {'sensitivity': 1})"
      }
    }
  }

  rule {
    action      = "deny(403)"
    priority    = 1003
    description = "Block remote code execution (OWASP A03)"
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('rce-v33-stable', {'sensitivity': 1})"
      }
    }
  }

  rule {
    action      = "deny(403)"
    priority    = 1004
    description = "Block vulnerability scanner probes"
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('scannerdetection-v33-stable', {'sensitivity': 1})"
      }
    }
  }

  # ── Rate limiting (priority 9000) ─────────────────────────────────────────────
  # 300 req/min per source IP. Exceeding this triggers a 5-minute ban.
  # This is a volumetric control — it does not replace per-user quota enforcement
  # at the application layer (Redis-backed throttler on individual routes).

  rule {
    action      = "rate_based_ban"
    priority    = 9000
    description = "Rate limit 300 req/min per IP; ban 5 minutes on exceed"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
    rate_limit_options {
      conform_action = "allow"
      exceed_action  = "deny(429)"
      enforce_on_key = "IP"
      rate_limit_threshold {
        count        = 300
        interval_sec = 60
      }
      ban_duration_sec = 300
    }
  }

  # ── Default allow ─────────────────────────────────────────────────────────────

  rule {
    action      = "allow"
    priority    = 2147483647
    description = "Default allow — pass all traffic not matched above"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
  }

  # ── Path-level bypass rules ───────────────────────────────────────────────────
  # Some application paths trigger OWASP false positives (e.g. analytics endpoints
  # with SQL-like query parameters, login endpoints with complex form data).
  # Add bypass rules here at priorities 499–505 (lower number = higher priority,
  # so these run before the OWASP rules at 1000+).
  #
  # Pattern for adding a bypass:
  #   rule {
  #     action   = "allow"
  #     priority = 500
  #     description = "Bypass OWASP FP: <path> triggers <rule> due to <reason>"
  #     match {
  #       expr { expression = "request.path.matches('/api/v1/your/path/.*')" }
  #     }
  #   }
  #
  # Review Cloud Armor deny logs monthly. Only add bypasses for confirmed FPs
  # with documented justification.
}
