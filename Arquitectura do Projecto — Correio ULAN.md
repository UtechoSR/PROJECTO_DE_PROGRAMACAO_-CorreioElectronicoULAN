# Arquitectura do Projecto — Correio ULAN

Dec 15, 2026 · @Utecho Simão Raúl

## 1. Tecnologias

O sistema usa uma pilha Ruby mínima: um micro-framework, uma base de dados em ficheiro e nenhum serviço externo obrigatório. No Ubuntu 26.04, `scripts/setup.sh` instala as dependências empacotadas pelo sistema sem depender do RubyGems.org; depois da instalação, a aplicação funciona em localhost sem Internet. Descrição funcional completa na Descrição do Sistema (versão 2).

| Camada | Tecnologia | Versão mínima | Função |
| --- | --- | --- | --- |
| Linguagem | Ruby | 3.3 | Toda a lógica da aplicação |
| Framework web | Sinatra | 4.x | Rotas, sessões, renderização |
| Servidor de aplicação | Puma | 6.x | Servir a aplicação em localhost e na rede local |
| Base de dados | SQLite | 3.x | Persistência num único ficheiro |
| Acesso a dados | Sequel | 5.x | Modelos, consultas e migrações |
| Templates | ERB | incluído no Ruby | Páginas HTML com layout ULAN |
| Estilos | CSS próprio | n/a | Paleta e logótipo da Universidade Lueji A'nkonde |
| Palavras-passe | bcrypt | 3.x | Hash das credenciais |
| Envio SMTP (opcional) | gem `mail` + Mailpit | Mailpit 1.x | Demonstração de SMTP real em localhost |
| Testes | Minitest + Rack::Test | incluído / 2.x | Testes de modelos e de rotas |

Os números são versões mínimas recomendadas; confirme a versão instalada com `ruby -v` e `bundle list`.

## 2. Arquitectura

*Diagrama: navegador local ou na LAN, Sinatra e SQLite (arquitectura em camadas · 4 componentes, 1 opcional)*

O pedido entra pelo navegador neste computador ou noutro dispositivo na mesma LAN, passa pelo middleware e pelas rotas, e os serviços aplicam permissões e entrega. O Puma escuta na rede local; quando o UFW já está activo, o instalador permite a porta 9292 apenas à sub-rede privada detectada. Só os modelos falam com o SQLite. O Mailpit, a tracejado, é opcional.

## 3. Estrutura de directórios

O código separa rotas, serviços e modelos, de modo que as regras de permissão e de entrega ficam num único sítio, testáveis sem HTTP. Ficheiros e classes usam nomes em inglês, que é a convenção Ruby; a interface e as mensagens ao utilizador ficam em português.

```text
correio-ulan/
├── Gemfile
├── Gemfile.lock
├── Rakefile                  # tarefas: db:migrate, db:seed, test
├── config.ru                 # ponto de entrada Rack
├── README.md
├── .gitignore                # ignora db/*.sqlite3 e .env
├── config/
│   └── settings.rb           # ambiente, caminho da BD, perfis iniciais
├── app/
│   ├── app.rb                # aplicação Sinatra, sessões, middleware
│   ├── helpers/
│   │   └── auth_helpers.rb   # utilizador actual, login obrigatório
│   ├── routes/
│   │   ├── auth.rb           # login e logout
│   │   ├── mailbox.rb        # pastas, leitura, pesquisa, lixeira
│   │   ├── compose.rb        # compor, responder, reencaminhar
│   │   └── admin.rb          # contas e listas (secretaria)
│   ├── services/
│   │   ├── permission_service.rb   # quem pode escrever a quem
│   │   ├── delivery_service.rb     # resolver destinatários e entregar
│   │   └── smtp_relay.rb           # cópia para o Mailpit (opcional)
│   ├── models/
│   │   ├── profile.rb
│   │   ├── account.rb
│   │   ├── mailing_list.rb
│   │   ├── message.rb
│   │   └── delivery.rb
│   └── views/
│       ├── layout.erb
│       ├── login.erb
│       ├── mailbox.erb
│       ├── message.erb
│       ├── compose.erb
│       └── admin/
├── public/
│   ├── css/ulan.css          # paleta ULAN
│   └── img/logo-ulan.svg
├── db/
│   ├── migrations/           # um ficheiro por tabela
│   ├── seeds.rb              # contas e mensagens de demonstração
│   └── correio.sqlite3       # gerado, fora do Git
├── test/
│   ├── test_helper.rb
│   ├── models/
│   ├── services/
│   └── routes/
└── docs/
    └── descricao-do-sistema.md
```

As tabelas da Descrição do Sistema correspondem aos modelos assim: `perfis` → `Profile`, `contas` → `Account`, `listas` e `membros_lista` → `MailingList`, `mensagens` → `Message`, `entregas` → `Delivery`.

## 4. Dependências

São sete gems de produção, uma opcional, e as restantes só em desenvolvimento e testes. A protecção CSRF e XSS vem do `rack-protection`, que já é instalado com o Sinatra.

| Gem | Grupo | Para que serve |
| --- | --- | --- |
| `sinatra` | Produção | Framework web (inclui `rack-protection`) |
| `puma` | Produção | Servidor de aplicação |
| `rackup` | Produção | Comando `rackup` com Rack 3 |
| `sequel` | Produção | Modelos, consultas e migrações |
| `sqlite3` | Produção | Driver da base de dados |
| `bcrypt` | Produção | Hash das palavras-passe |
| `mail` | Opcional | Envio SMTP para o Mailpit |
| `rake` | Desenvolvimento, teste | Tarefas de migração, seed e testes |
| `minitest` | Teste | Framework de testes |
| `rack-test` | Teste | Simular pedidos HTTP nos testes |

```ruby
source 'https://rubygems.org'

ruby '>= 3.3'

gem 'sinatra', '~> 4.0'
gem 'puma',    '~> 6.0'
gem 'rackup'
gem 'sequel',  '~> 5.0'
gem 'sqlite3', '>= 1.7', '< 3'
gem 'bcrypt',  '~> 3.1'

gem 'mail', require: false   # só para o modo Mailpit

group :development, :test do
  gem 'rake'
end

group :test do
  gem 'minitest'
  gem 'rack-test'
end
```

**Dependências externas ao Ruby:** apenas a biblioteca SQLite do sistema (já presente em Linux e macOS; em Windows vem incluída na gem) e, no modo opcional, o binário do Mailpit.
A imagem mostra exactamente os quatro blocos que ficaram por escrever no fim do documento **Arquitectura do Projecto — Correio ULAN.md**. Abaixo está a elaboração desses quatro pontos, alinhada com a estrutura de ficheiros, as gems e as regras funcionais do sistema.

  

## 5. Rotas principais da aplicação

As rotas estão divididas por responsabilidade em `app/routes/`, mantendo os controladores finos e delegando validações e entrega para `app/services/`. Todas as rotas privadas exigem sessão autenticada via `auth_helpers.rb`, e as rotas de escrita validam token CSRF (`rack-protection`).

  

|**Método**|**Caminho**|**Ficheiro**|**Função**|**Acesso / Validação**|
|---|---|---|---|---|
|`GET`|`/login`|`app/routes/auth.rb`|Exibe o formulário de autenticação com identidade ULAN|Público|
|`GET` / `POST`|`/register`|`app/routes/auth.rb`|Regista uma conta de Aluno e inicia sessão|Público; domínio e perfil fixos|
|`POST`|`/login`|`app/routes/auth.rb`|Autentica conta com `bcrypt` e inicia sessão|Conta activa|
|`POST`|`/logout`|`app/routes/auth.rb`|Encerra e invalida a sessão activa|Autenticado|
|`GET`|`/` ou `/mailbox`|`app/routes/mailbox.rb`|Lista mensagens por pasta (`inbox`, `sent`, `trash`) e pesquisa|Autenticado|
|`GET`|`/messages/:id`|`app/routes/mailbox.rb`|Lê a mensagem completa e marca como lida|Dono da entrega|
|`POST`|`/messages/:id/read`|`app/routes/mailbox.rb`|Alterna estado lida / não lida|Dono da entrega|
|`POST`|`/messages/:id/delete`|`app/routes/mailbox.rb`|Move para a Lixeira ou apaga em definitivo se já estiver na Lixeira|Dono da entrega|
|`GET`|`/compose`|`app/routes/compose.rb`|Abre formulário de composição, resposta (`reply_to`) ou reencaminhamento|Autenticado|
|`POST`|`/messages`|`app/routes/compose.rb`|Valida permissões, entrega internamente e envia cópia opcional ao Mailpit|`PermissionService` + `DeliveryService`|
|`GET`|`/admin`|`app/routes/admin.rb`|Painel de contas (activar/desactivar/criar) e listas de distribuição|Perfil autorizado (ex.: Secretaria)|
|`POST`|`/admin/accounts`|`app/routes/admin.rb`|Cria nova conta associada ao domínio do perfil|Perfil autorizado|
|`POST`|`/admin/accounts/:id/toggle`|`app/routes/admin.rb`|Activa ou desactiva uma conta|Perfil autorizado|
|`POST`|`/admin/lists` e `/admin/lists/:id/members`|`app/routes/admin.rb`|Cria listas de distribuição e gere membros|Perfil autorizado|

## 6. Fluxo de desenvolvimento: ambiente, comandos, testes, Git

O ambiente é local, sem serviços externos obrigatórios e pensado para funcionar mesmo sem ligação à Internet.

  

- **Preparação inicial**
    
    - Confirmar versões com `ruby -v` (`>= 3.3`) e `bundle -v`.
        
    - No Ubuntu, executar `./scripts/setup.sh`; o script instala Ruby/Bundler e as bibliotecas Ruby do arquivo oficial, migra a base de dados e inicia a aplicação para acesso local e LAN.
        
    - Em execuções seguintes, iniciar com `./scripts/run.sh`. Para outro ambiente que tenha acesso ao RubyGems.org, `bundle install` continua disponível como alternativa.
        
- **Execução diária em desenvolvimento**
    
    - Manter o servidor iniciado por `./scripts/setup.sh` ou `./scripts/run.sh`; parar com `Ctrl+C`. O Puma escuta em `127.0.0.1:9292` e no IPv4 privado da interface LAN detectada; usar o IP mostrado no terminal a partir de outro dispositivo.
        
    - Se usar o modo SMTP opcional, iniciar o binário do Mailpit em `localhost:1025` e activar o envio em `config/settings.rb` / `app/services/smtp_relay.rb`.
        
    - Para reposição rápida durante ensaios ou demonstração, reexecutar o script de seed (`db/seeds.rb`) sobre uma base limpa.
        
- **Testes**
    
    - Quando as dependências de teste forem instaladas, executar `rake test` (Minitest + `Rack::Test`).
        
- **Git e ficheiros ignorados**
    
    - Manter `.gitignore` configurado para excluir `db/*.sqlite3` (gerada localmente) e ficheiros `.env` ou configurações locais sensíveis.
        
    - Fazer commits pequenos por funcionalidade ou fase do plano de implementação, mantendo `db/migrations/` e `db/seeds.rb` versionados.
        

## 7. Fluxo de execução: ciclo de um pedido e envio de mensagem

### Ciclo de um pedido HTTP e entrega interna

Plaintext

```
Navegador (HTML/ERB + CSS ULAN)
   │
   ▼  HTTP (sessão + CSRF)
app/app.rb + app/helpers/auth_helpers.rb
   │
   ▼
app/routes/*.rb  (auth | mailbox | compose | admin)
   │
   ├── leitura / pastas / pesquisa / lixeira ──► app/models/* (Sequel) ──► db/correio.sqlite3
   │
   └── envio de mensagem:
          1. PermissionService  ──► valida remetente, perfil e regra da lista
          2. DeliveryService    ──► resolve destinatários, grava 1 registo em `mensagens`
                                   e cria linhas em `entregas` (destinatários + Enviados)
          3. SmtpRelay (opcional) ──► envia cópia para Mailpit (localhost:1025)
```

### Detalhe do envio de mensagem

1. **Autenticação e entrada:** O utilizador autenticado submete o formulário de composição/resposta/reencaminhamento; a rota extrai remetente da sessão, destinatário(s), assunto e corpo.
    
2. **Validação de permissões (`PermissionService`):** Verifica se a conta está activa, se o perfil do remetente pode enviar para o perfil/endereço de destino e se cumpre a regra de envio da lista de distribuição (quando o destino é uma lista). Se falhar, interrompe antes de gravar e devolve erro claro na interface.
    
3. **Resolução e persistência (`DeliveryService`):** Expande listas em contas concretas, regista a mensagem uma única vez na tabela `mensagens` e cria uma linha por destinatário na pasta de entrada (marcada como não lida) mais uma linha na pasta de enviados do remetente na tabela `entregas`.
    
4. **Relay opcional (`SmtpRelay`):** Quando activado, encaminha uma cópia de demonstração via gem `mail` para o Mailpit local em `localhost:1025`, sem afectar a entrega interna nem exigir Internet.
    

## 8. Testes e qualidade

A estratégia de qualidade foca-se nas regras críticas de negócio e segurança sem exigir navegador real ou rede externa:

  

- **Testes de modelos (`test/models/`):** Validam restrições de unicidade (endereço de contas e listas), associações entre perfis, contas, listas, membros, mensagens e entregas, além do hash seguro com `bcrypt`.
    
- **Testes de serviços (`test/services/`):** Cobrem o núcleo lógico sem HTTP — `PermissionService` (bloqueio de envio a listas restritas, permissão entre perfis, contas inactivas) e `DeliveryService` (entrega única em `mensagens`, criação correcta de registos em `entregas` para destinatários e remetente, eliminação isolada por utilizador).
    
- **Testes de rotas (`test/routes/`):** Usam `Rack::Test` para verificar redireccionamentos sem login, fluxo de login/logout, leitura, marcação como lida/não lida, pesquisa, movimento para lixeira / exclusão definitiva e bloqueio de CSRF.
    
- **Critérios de qualidade:** Todas as consultas via `Sequel` parametrizadas, escape de HTML nas views ERB para mitigar XSS, verificação de posse da mensagem em cada operação e suíte verde antes de qualquer demonstração.
    

Queres que eu integre estas quatro secções num único ficheiro Markdown pronto a colar ou que ajuste algum detalhe específico da estrutura de rotas ou testes?