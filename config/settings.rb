module CorreioSettings
  APP_NAME = "Correio Electrónico ULAN"
  DB_PATH = ENV.fetch('DATABASE_PATH', File.expand_path('../db/correio.sqlite3', __dir__))
  SESSION_SECRET = ENV.fetch('SESSION_SECRET', 'CorreioULAN-local-demo-session-secret-change-this-before-sharing-2026-12')
  raise 'SESSION_SECRET deve ter pelo menos 64 bytes.' if SESSION_SECRET.bytesize < 64
  DEMO_PASSWORD = ENV.fetch('DEMO_PASSWORD', 'ulan123')
  DEMO_ACCESS_CODE = ENV.fetch('CORREIO_DEMO_ACCESS_CODE', '')
  SMTP_ENABLED = ENV.fetch('SMTP_ENABLED', 'false') == 'true'
  SMTP_HOST = ENV.fetch('SMTP_HOST', '127.0.0.1')
  SMTP_PORT = ENV.fetch('SMTP_PORT', '1025').to_i
end
