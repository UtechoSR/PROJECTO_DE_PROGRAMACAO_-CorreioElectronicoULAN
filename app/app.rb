require 'sinatra/base'
require 'sequel'
require 'bcrypt'
require 'json'
require 'securerandom'
require 'time'
require 'logger'
require 'ipaddr'
require_relative '../config/settings'
DB = if ENV['DATABASE_URL'] && !ENV['DATABASE_URL'].empty?
  Sequel.connect(ENV['DATABASE_URL'], timeout: 5000)
else
  Sequel.sqlite(CorreioSettings::DB_PATH, timeout: 5000)
end
DB.run('PRAGMA foreign_keys = ON')
require 'sequel/extensions/migration'
Sequel::Migrator.run(DB, File.expand_path('../db/migrations', __dir__))
require_relative 'models/profile'
require_relative 'models/account'
require_relative 'models/mailing_list'
require_relative 'models/message'
require_relative 'models/delivery'
require_relative 'services/permission_service'
require_relative 'services/delivery_service'
require_relative 'services/smtp_relay'
require_relative 'helpers/auth_helpers'

class CorreioULAN < Sinatra::Base
  set :sessions, expire_after: 3600
  set :session_secret, CorreioSettings::SESSION_SECRET
  set :host_authorization, permitted_hosts: [
    'localhost',
    '.trycloudflare.com',
    IPAddr.new('127.0.0.0/8'),
    IPAddr.new('10.0.0.0/8'),
    IPAddr.new('172.16.0.0/12'),
    IPAddr.new('192.168.0.0/16'),
    IPAddr.new('::1/128'),
    IPAddr.new('fc00::/7')
  ]
  set :views, File.expand_path('views', __dir__)
  set :public_folder, File.expand_path('../public', __dir__)
  set :show_exceptions, false
  helpers AuthHelpers
  before { headers 'X-Content-Type-Options' => 'nosniff', 'X-Frame-Options' => 'DENY', 'Referrer-Policy' => 'same-origin' }
  before do
    if !CorreioSettings::DEMO_ACCESS_CODE.empty? && !session[:demo_access] && request.path_info != '/demo-access'
      redirect '/demo-access'
    end
    public_path = %w[/ /login /register /demo-access].include?(request.path_info)
    require_login! unless public_path
    if %w[POST PUT PATCH DELETE].include?(request.request_method) && request.path_info != '/login'
      verify_csrf!
    end
  end

  get('/') { redirect current_user ? '/mailbox' : '/login' }
  get '/demo-access' do
    redirect '/login' if CorreioSettings::DEMO_ACCESS_CODE.empty?
    @error = nil
    erb :demo_access
  end
  post '/demo-access' do
    redirect '/login' if CorreioSettings::DEMO_ACCESS_CODE.empty?
    supplied = params[:access_code].to_s
    expected = CorreioSettings::DEMO_ACCESS_CODE
    if supplied.bytesize == expected.bytesize && Rack::Utils.secure_compare(supplied, expected)
      session.clear
      session[:demo_access] = true
      session[:csrf] = SecureRandom.hex(32)
      redirect '/login'
    else
      @error = 'Código de demonstração incorrecto.'
      erb :demo_access
    end
  end
  get '/login' do
    redirect '/mailbox' if current_user&.active
    preserve_demo_session! if session[:account_id]
    erb :login, layout: :layout
  end
  post '/login' do
    verify_csrf!
    account = Account.by_address(params[:address])
    if account&.active && BCrypt::Password.new(account.password_hash) == params[:password].to_s
      establish_session!(account.id)
      redirect '/mailbox'
    else
      preserve_demo_session!
      @error = 'Endereço ou palavra-passe incorrectos, ou conta inactiva.'
      erb :login
    end
  end
  get '/register' do
    redirect '/mailbox' if current_user&.active
    preserve_demo_session! if session[:account_id]
    @name = params[:name].to_s
    @local = params[:local].to_s
    erb :register
  end
  post '/register' do
    @name = params[:name].to_s.strip
    @local = params[:local].to_s.strip.downcase
    password = params[:password].to_s
    password_confirmation = params[:password_confirmation].to_s
    profile = Profile.first(domain: 'alunos.ulan.ao')

    if !profile
      @error = 'O perfil de Aluno não está configurado. Contacte a Secretaria.'
    elsif !@name.length.between?(2, 100) || !@local.match?(/\A[a-z0-9._-]{2,40}\z/)
      @error = 'Indique o seu nome e um utilizador válido (2 a 40 letras, números, ponto, hífen ou underscore).'
    elsif password.bytesize < 8 || password.bytesize > 72
      @error = 'A palavra-passe deve ter entre 8 e 72 bytes.'
    elsif password != password_confirmation
      @error = 'As palavras-passe não coincidem.'
    else
      address = "#{@local}@#{profile.domain}"
      if MailingList.by_address(address)
        @error = 'Esse endereço já está reservado.'
      else
        account = Account.create(
          name: @name,
          address: address,
          profile_id: profile.id,
          password_hash: BCrypt::Password.create(password),
          active: true
        )
        establish_session!(account.id)
        redirect '/mailbox'
      end
    end
    erb :register
  rescue Sequel::UniqueConstraintViolation
    @error = 'Esse utilizador já existe. Escolha outro nome de utilizador.'
    erb :register
  end
  post '/logout' do
    verify_csrf!
    session.clear
    redirect '/login'
  end

  get '/mailbox' do
    require_login!
    @folder = %w[inbox sent trash].include?(params[:folder]) ? params[:folder] : 'inbox'
    ds = Delivery.where(account_id: current_user.id, folder: @folder)
    ds = @folder == 'trash' ? ds.where(deleted: true) : ds.where(deleted: false)
    unless params[:q].to_s.strip.empty?
      q = "%#{params[:q].strip}%"
      matching_messages = DB[:messages]
        .join(:accounts, Sequel[:accounts][:id] => Sequel[:messages][:sender_id])
        .where(
          Sequel.ilike(Sequel[:messages][:subject], q) |
          Sequel.ilike(Sequel[:messages][:body], q) |
          Sequel.ilike(Sequel[:accounts][:address], q)
        )
        .select(Sequel[:messages][:id])
      ds = ds.where(message_id: matching_messages)
    end
    @deliveries = ds.order(Sequel.desc(Sequel[:deliveries][:id])).all
    erb :mailbox
  end
  get '/messages/:id' do
    require_login!
    @delivery = Delivery.where(id: params[:id].to_i, account_id: current_user.id, deleted: false).first
    halt 404, erb(:error, locals: { message: 'Mensagem não encontrada.' }) unless @delivery
    @delivery.update(read: true) if @delivery.folder == 'inbox' && !@delivery.read
    erb :message
  end
  post '/messages/:id/read' do
    require_login!
    delivery = Delivery.where(id: params[:id].to_i, account_id: current_user.id).first
    halt 404 unless delivery
    delivery.update(read: !delivery.read)
    redirect back
  end
  post '/messages/:id/delete' do
    require_login!
    delivery = Delivery.where(id: params[:id].to_i, account_id: current_user.id).first
    halt 404 unless delivery
    message_id = delivery.message_id
    if delivery.deleted
      delivery.delete
    else
      delivery.update(folder: 'trash', deleted: true)
    end
    Message.where(id: message_id).delete if Delivery.where(message_id: message_id).count.zero?
    redirect '/mailbox?folder=trash'
  end
  get '/compose' do
    require_login!
    @to = params[:to] || ''
    @subject = ''
    @body = ''
    @reply_to_id = nil
    if (base = Message[(params[:reply_to] || 0).to_i])
      halt 404, erb(:error, locals: { message: 'Mensagem não encontrada.' }) unless Delivery.where(message_id: base.id, account_id: current_user.id, deleted: false).count.positive?
      @to = base.sender.address
      @subject = base.subject.start_with?('Re:') ? base.subject : "Re: #{base.subject}"
      @body = "\n\n--- Mensagem original de #{base.sender.address} ---\n#{base.body}"
      @reply_to_id = base.id
    elsif (base = Message[(params[:forward] || 0).to_i])
      halt 404, erb(:error, locals: { message: 'Mensagem não encontrada.' }) unless Delivery.where(message_id: base.id, account_id: current_user.id, deleted: false).count.positive?
      @subject = "Fwd: #{base.subject}"
      @body = "\n\n--- Mensagem reencaminhada ---\nDe: #{base.sender.address}\nAssunto: #{base.subject}\n\n#{base.body}"
    end
    erb :compose
  end
  post '/messages' do
    require_login!
    recipients = params[:to].to_s.split(/[;,\s]+/).reject(&:empty?)
    begin
      if params[:reply_to_id].to_s.strip != '' && Delivery.where(message_id: params[:reply_to_id].to_i, account_id: current_user.id, deleted: false).count.zero?
        raise DeliveryService::DeliveryError, 'A mensagem original já não está disponível.'
      end
      msg = DeliveryService.deliver(sender: current_user, recipients: recipients, subject: params[:subject], body: params[:body], reply_to_id: params[:reply_to_id])
      SmtpRelay.deliver(msg, Delivery.where(message_id: msg.id, folder: 'inbox').all.map(&:account))
      redirect "/messages/#{Delivery.where(message_id: msg.id, account_id: current_user.id).first.id}"
    rescue DeliveryService::DeliveryError => e
      @error = e.message
      @to, @subject, @body = params[:to], params[:subject], params[:body]
      @reply_to_id = params[:reply_to_id]
      erb :compose
    end
  end

  get '/admin' do
    require_admin!
    @accounts = Account.order(:name).all
    @profiles = Profile.order(:name).all
    @lists = MailingList.order(:name).all
    erb :'admin/index'
  end
  post '/admin/accounts' do
    require_admin!
    name = params[:name].to_s.strip
    profile = Profile[params[:profile_id].to_i]
    local = params[:local].to_s.strip.downcase
    password = params[:password].to_s
    halt 422, 'Dados de conta inválidos.' unless profile && name.length.between?(2, 100) && local.match?(/\A[a-z0-9._-]{2,40}\z/) && password.bytesize <= 72
    address = "#{local}@#{profile.domain}"
    Account.create(name: name, address: address, profile_id: profile.id, password_hash: BCrypt::Password.create(params[:password].to_s.empty? ? CorreioSettings::DEMO_PASSWORD : params[:password]), active: true)
    redirect '/admin'
  rescue Sequel::UniqueConstraintViolation
    halt 422, 'Esse endereço já existe.'
  end
  post '/admin/accounts/:id/toggle' do
    require_admin!
    account = Account[params[:id].to_i] or halt 404
    account.update(active: !account.active)
    redirect '/admin'
  end
  post '/admin/lists' do
    require_admin!
    profile = Profile[params[:profile_id].to_i]
    local = params[:local].to_s.strip.downcase
    halt 422, 'Dados da lista inválidos.' unless profile && local.match?(/\A[a-z0-9._-]{2,40}\z/)
    list_name = params[:name].to_s.strip
    halt 422, 'Indique um nome válido para a lista.' unless list_name.length.between?(2, 100)
    list = DB.transaction do
      new_list = MailingList.create(name: list_name, address: "#{local}@#{profile.domain}", profile_id: profile.id, send_rule: params[:send_rule] == 'anyone' ? 'anyone' : 'staff', allowed_profile_ids: JSON.generate(Array(params[:allowed_profile_ids]).map(&:to_i)))
      replace_list_members(new_list, params[:member_ids])
      new_list
    end
    redirect '/admin'
  rescue Sequel::UniqueConstraintViolation
    halt 422, 'Esse endereço de lista já existe.'
  end
  post '/admin/lists/:id/members' do
    require_admin!
    list = MailingList[params[:id].to_i] or halt 404
    DB.transaction { replace_list_members(list, params[:member_ids]) }
    redirect '/admin'
  end

  def replace_list_members(list, member_ids)
    ids = Array(member_ids).filter_map { |value| Integer(value, 10) rescue nil }.uniq
    existing_ids = Account.where(id: ids).select_map(:id)
    DB[:memberships].where(mailing_list_id: list.id).delete
    existing_ids.each { |id| DB[:memberships].insert(mailing_list_id: list.id, account_id: id) }
  end

  def preserve_demo_session!
    demo_access = session[:demo_access]
    session.clear
    session[:demo_access] = true if demo_access && !CorreioSettings::DEMO_ACCESS_CODE.empty?
    session[:csrf] = SecureRandom.hex(32)
  end

  def establish_session!(account_id)
    preserve_demo_session!
    session[:account_id] = account_id
  end

  not_found { erb :error, locals: { message: 'A página pedida não existe.' } }
  error do
    status 500
    erb :error, locals: { message: 'Ocorreu um erro inesperado. Verifique os dados e tente novamente.' }
  end
end
