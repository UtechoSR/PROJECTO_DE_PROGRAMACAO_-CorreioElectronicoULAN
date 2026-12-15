class PermissionService
  def self.allowed?(sender, recipient)
    return false unless sender&.active && recipient&.active
    allowed_ids = JSON.parse(sender.profile.send_to || '[]')
    allowed_ids.include?('*') || allowed_ids.include?(recipient.profile_id)
  end

  def self.allowed_list?(sender, list)
    return false unless sender&.active
    member = DB[:memberships].where(mailing_list_id: list.id, account_id: sender.id).count.positive?
    case list.send_rule
    when 'anyone' then true
    when 'members' then member
    when 'staff' then is_staff?(sender) || JSON.parse(list.allowed_profile_ids || '[]').include?(sender.profile_id)
    else false
    end
  end

  def self.is_staff?(account)
    role = account&.profile&.name.to_s.downcase.unicode_normalize(:nfkd).gsub(/\p{Mn}/, '')
    %w[secretaria direccao].include?(role)
  end
end
