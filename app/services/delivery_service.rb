class DeliveryService
  class DeliveryError < StandardError; end
  def self.deliver(sender:, recipients:, subject:, body:, reply_to_id: nil)
    raise DeliveryError, 'Indique pelo menos um destinatário.' if recipients.empty?
    raise DeliveryError, 'A mensagem não pode estar vazia.' if body.to_s.strip.empty?
    targets = []
    recipients.each do |address|
      if (account = Account.by_address(address))
        raise DeliveryError, "Não tem permissão para enviar a #{address}." unless PermissionService.allowed?(sender, account)
        targets << account
      elsif (list = MailingList.by_address(address))
        raise DeliveryError, "Não tem permissão para escrever à lista #{address}." unless PermissionService.allowed_list?(sender, list)
        targets.concat(list.members.select(&:active))
      else
        raise DeliveryError, "Destinatário não encontrado: #{address}."
      end
    end
    targets = targets.uniq(&:id).select(&:active).reject { |a| a.id == sender.id }
    raise DeliveryError, 'A lista não tem destinatários activos.' if targets.empty?
    DB.transaction do
      msg = Message.create(sender_id: sender.id, subject: subject.to_s.strip[0, 250], body: body.to_s, reply_to_id: reply_to_id.to_s.to_i.nonzero?, sent_at: Time.now)
      targets.each { |a| Delivery.create(message_id: msg.id, account_id: a.id, folder: 'inbox', read: false, deleted: false) }
      Delivery.create(message_id: msg.id, account_id: sender.id, folder: 'sent', read: true, deleted: false)
      msg
    end
  end
end
