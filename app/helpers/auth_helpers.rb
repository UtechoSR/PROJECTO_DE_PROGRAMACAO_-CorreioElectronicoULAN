module AuthHelpers
  def current_user
    @current_user ||= Account[session[:account_id]] if session[:account_id]
  end
  def require_login!
    redirect '/login' unless current_user&.active
  end
  def require_admin!
    require_login!
    halt 403, erb(:error, locals: { message: 'Acesso reservado à Secretaria e à Direcção.' }) unless PermissionService.is_staff?(current_user)
  end
  def csrf_token
    session[:csrf] ||= SecureRandom.hex(32)
  end
  def verify_csrf!
    halt 403, 'Pedido inválido (CSRF).' unless Rack::Utils.secure_compare(session[:csrf].to_s, params['csrf'].to_s)
  end
  def h(value) = Rack::Utils.escape_html(value.to_s)
  def csrf_field = %(<input type="hidden" name="csrf" value="#{h(csrf_token)}">)
end
