require_relative '../app/app' unless defined?(DB)
profiles = [
  { name: 'Aluno', domain: 'alunos.ulan.ao', send_to: [] },
  { name: 'Professor', domain: 'professores.ulan.ao', send_to: ['*'] },
  { name: 'Secretaria', domain: 'secretaria.ulan.ao', send_to: ['*'] },
  { name: 'Direcção', domain: 'direccao.ulan.ao', send_to: ['*'] }
]
profiles.each do |p|
  profile = Profile.find_or_create(name: p[:name]) { |x| x.domain = p[:domain]; x.send_to = JSON.generate(p[:send_to]); x.list_access = 'member' }
  profile.update(domain: p[:domain], send_to: JSON.generate(p[:send_to]))
end
ids = Profile.all.to_h { |p| [p.name, p.id] }
Profile[ids['Aluno']].update(send_to: JSON.generate([ids['Aluno'], ids['Professor'], ids['Secretaria']]))
accounts = [
  ['Ana Aluna', 'ana', 'Aluno'], ['Paulo Silva', 'prof.silva', 'Professor'],
  ['Secretaria Geral', 'geral', 'Secretaria'], ['Direcção ULAN', 'director', 'Direcção']
]
accounts.each do |name, local, role|
  address = "#{local}@#{Profile[ids[role]].domain}"
  password_hash = BCrypt::Password.create(CorreioSettings::DEMO_PASSWORD)
  account = Account.find_or_create(address: address) do |a|
    a.name = name; a.profile_id = ids[role]
    a.password_hash = password_hash
    a.active = true
  end
  account.update(name: name, profile_id: ids[role], password_hash: password_hash, active: true)
end
list_address = "turma-eng1@#{Profile[ids['Aluno']].domain}"
list = MailingList.find_or_create(address: list_address) do |l|
  l.name = 'Turma Engenharia 1'; l.profile_id = ids['Aluno']; l.send_rule = 'staff'
  l.allowed_profile_ids = JSON.generate([ids['Professor']])
end
list.update(name: 'Turma Engenharia 1', profile_id: ids['Aluno'], send_rule: 'staff', allowed_profile_ids: JSON.generate([ids['Professor']]))
[Account.by_address("ana@#{Profile[ids['Aluno']].domain}"), Account.by_address("prof.silva@#{Profile[ids['Professor']].domain}")].compact.each do |account|
  membership = DB[:memberships].where(mailing_list_id: list.id, account_id: account.id)
  DB[:memberships].insert(mailing_list_id: list.id, account_id: account.id) if membership.count.zero?
end
puts "Dados de demonstração prontos. Palavra-passe: #{CorreioSettings::DEMO_PASSWORD}"
