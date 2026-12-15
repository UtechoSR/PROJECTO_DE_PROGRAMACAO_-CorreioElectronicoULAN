class SmtpRelay
  def self.deliver(message, recipients)
    return unless CorreioSettings::SMTP_ENABLED
    require 'mail'
    Mail.defaults { delivery_method :smtp, address: CorreioSettings::SMTP_HOST, port: CorreioSettings::SMTP_PORT }
    Mail.deliver do
      from message.sender.address
      to recipients.map(&:address)
      subject message.subject
      body message.body
    end
  rescue LoadError, StandardError => e
    warn "Relay SMTP indisponível: #{e.message}"
  end
end
